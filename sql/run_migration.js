'use strict';

const fs = require('fs');
const path = require('path');
require('dotenv').config({ path: path.resolve(__dirname, '../.env') });
const mysql = require('mysql2/promise');
const { dbConfig } = require('../src/config/db');

const MIGRATIONS_DIR = path.join(__dirname, 'migrations');
const MAIN_SQL_FILE = path.join(__dirname, 'quanlynhahang.sql');

const ENSURE_MIGRATIONS_TABLE_SQL = `
  CREATE TABLE IF NOT EXISTS \`schema_migrations\` (
    \`MigrationName\` varchar(255) NOT NULL,
    \`AppliedAt\` datetime NOT NULL DEFAULT current_timestamp(),
    PRIMARY KEY (\`MigrationName\`)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
`;

/**
 * Chạy file SQL khởi tạo/nâng cấp (ưu tiên thư mục migrations nếu có,
 * mặc định dùng file hợp nhất duy nhất sql/quanlynhahang.sql).
 * Lưu lịch sử vào bảng schema_migrations để tránh chạy lặp seed sau khi admin đã sửa/xóa dữ liệu.
 */
const runMigrations = async ({ force = false, createConnection = mysql.createConnection } = {}) => {
  const targets = [];
  if (fs.existsSync(MIGRATIONS_DIR)) {
    const dirFiles = fs.readdirSync(MIGRATIONS_DIR).filter((f) => f.endsWith('.sql')).sort();
    for (const f of dirFiles) {
      targets.push({ key: f, fullPath: path.join(MIGRATIONS_DIR, f) });
    }
  } else if (fs.existsSync(MAIN_SQL_FILE)) {
    targets.push({ key: 'quanlynhahang.sql', fullPath: MAIN_SQL_FILE });
  }

  if (targets.length === 0) {
    console.log('[MIGRATION] ℹ️ Không có file SQL nào cần áp dụng.');
    return { applied: [], skipped: [] };
  }

  const conn = await createConnection({
    ...dbConfig,
    multipleStatements: true,
  });

  const applied = [];
  const skipped = [];

  try {
    await conn.query(ENSURE_MIGRATIONS_TABLE_SQL);
    const [rows] = await conn.query('SELECT `MigrationName` FROM `schema_migrations`');
    const alreadyApplied = new Set(rows.map((r) => r.MigrationName));

    for (const target of targets) {
      if (!force && alreadyApplied.has(target.key)) {
        skipped.push(target.key);
        continue;
      }

      let sql = fs.readFileSync(target.fullPath, 'utf8');
      // Ensure SQL runs inside the configured dbConfig.database (e.g. 'railway' on Railway Cloud)
      sql = sql
        .replace(/CREATE\s+DATABASE\s+IF\s+NOT\s+EXISTS\s+`?quanlynhahang`?[\s\S]*?;/gi, '')
        .replace(/USE\s+`?quanlynhahang`?\s*;/gi, '');
      console.log(`[MIGRATION] Đang kiểm tra & chạy ${target.key} vào DB "${dbConfig.database}"...`);
      await conn.query(sql);
      await conn.query(ENSURE_MIGRATIONS_TABLE_SQL);
      await conn.query(
        'INSERT INTO `schema_migrations` (`MigrationName`) VALUES (?) ON DUPLICATE KEY UPDATE `AppliedAt` = CURRENT_TIMESTAMP()',
        [target.key]
      );
      applied.push(target.key);
      console.log(`[MIGRATION] ✅ Hoàn tất ${target.key}!`);
    }

    if (applied.length === 0) {
      console.log(`[MIGRATION] ✅ Dữ liệu migration đã cập nhật (${skipped.length} file đã áp dụng trước đó).`);
    }

    return { applied, skipped };
  } finally {
    await conn.end();
  }
};

if (require.main === module) {
  const force = process.argv.includes('--force');
  runMigrations({ force })
    .then(() => process.exit(0))
    .catch((err) => {
      console.error('[MIGRATION] ❌ Lỗi migration:', err.message);
      process.exit(1);
    });
}

module.exports = { runMigrations };
