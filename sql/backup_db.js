'use strict';

const fs = require('fs');
const path = require('path');
require('dotenv').config({ path: path.resolve(__dirname, '../.env') });
const mysql = require('mysql2/promise');
const { dbConfig } = require('../src/config/db');

const BACKUP_DIR = path.join(__dirname, 'backups');

const escapeValue = (conn, val) => {
  if (val === null || val === undefined) return 'NULL';
  if (val instanceof Date) {
    const iso = val.toISOString().slice(0, 19).replace('T', ' ');
    return conn.escape(iso);
  }
  return conn.escape(val);
};

/**
 * Backup toàn bộ bảng và dữ liệu của Database cấu hình (dbConfig) ra file .sql an toàn.
 */
const backupDatabase = async ({ outDir = BACKUP_DIR } = {}) => {
  const conn = await mysql.createConnection(dbConfig);
  try {
    await conn.query('SELECT 1');
    const [tables] = await conn.query('SHOW FULL TABLES WHERE Table_type = "BASE TABLE"');
    const tableNames = tables.map((r) => Object.values(r)[0]);

    const now = new Date();
    const stamp = now.toISOString().replace(/[-:]/g, '').replace('T', '_').slice(0, 15);
    fs.mkdirSync(outDir, { recursive: true });
    const outFile = path.join(outDir, `backup_${dbConfig.database}_${stamp}.sql`);

    const chunks = [
      `-- Backup Database: ${dbConfig.database}`,
      `-- Created At: ${now.toISOString()}`,
      'SET FOREIGN_KEY_CHECKS = 0;',
      'SET NAMES utf8mb4;',
      '',
    ];

    for (const tbl of tableNames) {
      const [createRows] = await conn.query(`SHOW CREATE TABLE \`${tbl}\``);
      const createSql = createRows[0]?.['Create Table'];
      if (createSql) {
        chunks.push(`DROP TABLE IF EXISTS \`${tbl}\`;`);
        chunks.push(`${createSql};`);
      }

      const [rows] = await conn.query(`SELECT * FROM \`${tbl}\``);
      if (rows.length > 0) {
        const cols = Object.keys(rows[0]).map((c) => `\`${c}\``).join(', ');
        const valuesList = rows.map(
          (row) => `(${Object.values(row).map((v) => escapeValue(conn, v)).join(', ')})`
        );
        chunks.push(`INSERT INTO \`${tbl}\` (${cols}) VALUES\n${valuesList.join(',\n')};`);
      }
      chunks.push('');
    }

    chunks.push('SET FOREIGN_KEY_CHECKS = 1;');
    fs.writeFileSync(outFile, chunks.join('\n'), 'utf8');
    console.log(`[BACKUP] ✅ Đã sao lưu ${tableNames.length} bảng ra: ${outFile}`);
    return outFile;
  } finally {
    await conn.end();
  }
};

if (require.main === module) {
  backupDatabase()
    .then(() => process.exit(0))
    .catch((err) => {
      console.error('[BACKUP] ❌ Lỗi sao lưu:', err.message);
      process.exit(1);
    });
}

module.exports = { backupDatabase };
