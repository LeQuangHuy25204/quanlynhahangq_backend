'use strict';

const fs = require('fs');
const path = require('path');
require('dotenv').config({ path: path.resolve(__dirname, '../.env') });
const mysql = require('mysql2/promise');
const { dbConfig } = require('../src/config/db');

/**
 * Khôi phục Database từ file backup .sql.
 * Bắt buộc truyền cờ --confirm để tránh ghi đè nhầm dữ liệu Production.
 */
const restoreDatabase = async (sqlFilePath, { confirm = false } = {}) => {
  if (!confirm) {
    throw new Error('Thao tác khôi phục có thể ghi đè dữ liệu hiện tại. Vui lòng truyền thêm cờ --confirm.');
  }
  const absPath = path.resolve(sqlFilePath);
  if (!fs.existsSync(absPath)) {
    throw new Error(`Không tìm thấy file backup: ${absPath}`);
  }

  const sql = fs.readFileSync(absPath, 'utf8');
  const conn = await mysql.createConnection({
    ...dbConfig,
    multipleStatements: true,
  });

  try {
    await conn.query('SELECT 1');
    console.log(`[RESTORE] Đang khôi phục từ ${absPath} vào DB "${dbConfig.database}"...`);
    await conn.query('SET FOREIGN_KEY_CHECKS = 0;');
    await conn.query(sql);
    await conn.query('SET FOREIGN_KEY_CHECKS = 1;');
    console.log(`[RESTORE] ✅ Khôi phục hoàn tất vào DB "${dbConfig.database}"!`);
  } finally {
    await conn.end();
  }
};

if (require.main === module) {
  const args = process.argv.slice(2);
  const confirm = args.includes('--confirm');
  const fileArg = args.find((a) => !a.startsWith('--'));
  if (!fileArg) {
    console.error('Cách dùng: node sql/restore_db.js <duong_dan_file_backup.sql> --confirm');
    process.exit(1);
  }
  restoreDatabase(fileArg, { confirm })
    .then(() => process.exit(0))
    .catch((err) => {
      console.error('[RESTORE] ❌ Lỗi khôi phục:', err.message);
      process.exit(1);
    });
}

module.exports = { restoreDatabase };
