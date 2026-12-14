'use strict';

const { pool } = require('../config/db');

const findTableByQRCode = async (qrCode) => {
  const [rows] = await pool.execute(
    `SELECT
       t.TableID,
       t.Name AS TableName,
       t.IsActive,
       t.TableStatus,
       a.AreaID,
       a.Name AS AreaName,
       r.RoomID,
       r.Name AS RoomName,
       COALESCE(a.RestaurantID, 1) AS RestaurantID
     FROM \`table\` t
     INNER JOIN area a ON t.AreaID = a.AreaID
     LEFT JOIN room r ON t.RoomID = r.RoomID
     WHERE t.QRCode = ?
     LIMIT 1`,
    [qrCode]
  );
  return rows[0] || null;
};

const findActiveSessionByTableId = async (tableId) => {
  const [rows] = await pool.execute(
    `SELECT s.SessionID, s.SessionToken, s.JoinCode, s.Status, s.GuestCount, s.StartTime, s.CreatedAt
     FROM session s
     LEFT JOIN session_table st ON st.SessionID = s.SessionID AND st.ReleasedAt IS NULL AND st.TableID = ?
     WHERE (s.TableID = ? OR st.TableID = ?)
       AND s.Status IN (0, 1)
     ORDER BY s.StartTime DESC
     LIMIT 1`,
    [tableId, tableId, tableId]
  );
  return rows[0] || null;
};

const createSession = async ({ tableId, sessionToken, joinCode, status, guestCount = 2 }, conn = pool) => {
  const [result] = await conn.execute(
    `INSERT INTO session (TableID, SessionToken, JoinCode, Status, GuestCount)
     VALUES (?, ?, ?, ?, ?)`,
    [tableId, sessionToken, joinCode, status, guestCount]
  );
  const sessionId = result.insertId;
  await conn.execute(
    `INSERT INTO session_table (SessionID, TableID, RoleType) VALUES (?, ?, 'PRIMARY')`,
    [sessionId, tableId]
  );
  if (status === 1) {
    await conn.execute(`UPDATE \`table\` SET TableStatus = 1 WHERE TableID = ?`, [tableId]);
  }
  return sessionId;
};

const findSessionByToken = async (sessionToken) => {
  const [rows] = await pool.execute(
    `SELECT s.SessionID, s.SessionToken, s.TableID, s.Status, s.JoinCode, s.GuestCount,
            s.StartTime, s.EndTime, s.CreatedAt, s.MergedIntoSessionID,
            t.Name AS TableName, a.AreaID, a.Name AS AreaName,
            COALESCE(a.RestaurantID, 1) AS RestaurantID
     FROM session s
     INNER JOIN \`table\` t ON s.TableID = t.TableID
     INNER JOIN area a ON t.AreaID = a.AreaID
     WHERE s.SessionToken = ?`,
    [sessionToken]
  );
  return rows[0] || null;
};

const findSessionByJoinCode = async (joinCode) => {
  const [rows] = await pool.execute(
    `SELECT s.SessionID, s.SessionToken, s.TableID, s.Status, s.JoinCode, s.GuestCount,
            s.StartTime, s.EndTime, s.CreatedAt,
            t.Name AS TableName, a.AreaID, a.Name AS AreaName,
            COALESCE(a.RestaurantID, 1) AS RestaurantID
     FROM session s
     INNER JOIN \`table\` t ON s.TableID = t.TableID
     INNER JOIN area a ON t.AreaID = a.AreaID
     WHERE s.JoinCode = ?
     ORDER BY s.SessionID DESC
     LIMIT 1`,
    [joinCode]
  );
  return rows[0] || null;
};

const findSessionById = async (sessionId, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT s.SessionID, s.SessionToken, s.TableID, s.Status, s.JoinCode, s.GuestCount,
            s.StartTime, s.EndTime, s.CreatedAt, s.MergedIntoSessionID,
            t.Name AS TableName, a.AreaID, a.Name AS AreaName,
            COALESCE(a.RestaurantID, 1) AS RestaurantID
     FROM session s
     INNER JOIN \`table\` t ON s.TableID = t.TableID
     INNER JOIN area a ON t.AreaID = a.AreaID
     WHERE s.SessionID = ?`,
    [sessionId]
  );
  return rows[0] || null;
};

const addParticipant = async ({ sessionId, guestName }, conn = pool) => {
  const [result] = await conn.execute(
    `INSERT INTO sessionparticipant (SessionID, GuestName, Status) VALUES (?, ?, 1)`,
    [sessionId, guestName]
  );
  return result.insertId;
};

const findParticipantByName = async (sessionId, guestName, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT * FROM sessionparticipant WHERE SessionID = ? AND GuestName = ? LIMIT 1`,
    [sessionId, guestName]
  );
  return rows[0] || null;
};

const getSessionParticipants = async (sessionId) => {
  const [rows] = await pool.execute(
    `SELECT ParticipantID, GuestName, JoinedAt
     FROM sessionparticipant
     WHERE SessionID = ? AND Status = 1 AND GuestName NOT LIKE 'NV: %'
     ORDER BY ParticipantID ASC`,
    [sessionId]
  );
  return rows;
};

const supportRequestsMemory = new Map();

const createSupportRequest = async (sessionId, reasonText = 'Khách gọi nhân viên hỗ trợ tại bàn') => {
  const note = String(reasonText || 'Cần nhân viên hỗ trợ').replace(/^\[HO_TRO\]\s*/i, '').trim().slice(0, 100);
  const key = Number(sessionId);
  supportRequestsMemory.set(key, { sessionId: key, note, requestedAt: new Date().toISOString() });
  await pool.execute(`UPDATE session SET NeedStaffSupport = 1, SupportNote = ? WHERE SessionID = ?`, [note, key]).catch(() => {});
  return { requestId: key, note };
};

const clearSupportRequest = async (sessionId) => {
  const key = Number(sessionId);
  const existed = supportRequestsMemory.delete(key);
  await pool.execute(`UPDATE session SET NeedStaffSupport = 0, SupportNote = NULL WHERE SessionID = ?`, [key]).catch(() => {});
  return existed ? 1 : 0;
};

const getSupportRequest = (sessionId) => {
  return supportRequestsMemory.get(Number(sessionId)) || null;
};

const updateSessionStatus = async (sessionId, status, conn = pool) => {
  const [result] = await conn.execute(
    `UPDATE session
     SET Status = ?,
         StartTime = CASE WHEN Status = 0 AND ? = 1 THEN NOW() ELSE StartTime END,
         EndTime = CASE WHEN ? = 2 THEN COALESCE(EndTime, NOW()) ELSE EndTime END
     WHERE SessionID = ?
       AND (
         ? <> 2
         OR EXISTS (
           SELECT 1 FROM invoice i
           INNER JOIN payment p ON p.InvoiceID = i.InvoiceID
           WHERE i.SessionID = session.SessionID AND p.Status = 1
         )
         OR NOT EXISTS (
           SELECT 1 FROM \`order\` o
           INNER JOIN orderline ol ON ol.OrderID = o.OrderID
           WHERE o.SessionID = session.SessionID AND ol.Status <> 3
         )
       )`,
    [status, status, status, sessionId, status]
  );

  if (result.affectedRows > 0) {
    if (status === 1) {
      await conn.execute(
        `UPDATE \`table\` t
         INNER JOIN session s ON s.TableID = t.TableID
         SET t.TableStatus = 1
         WHERE s.SessionID = ?`,
        [sessionId]
      );
    } else if (status === 2) {
      await conn.execute(
        `UPDATE session_table SET ReleasedAt = COALESCE(ReleasedAt, NOW()) WHERE SessionID = ?`,
        [sessionId]
      );
      await conn.execute(
        `UPDATE \`table\` t
         LEFT JOIN session_table st ON st.TableID = t.TableID AND st.ReleasedAt IS NULL
         SET t.TableStatus = 0
         WHERE t.TableID IN (SELECT TableID FROM session_table WHERE SessionID = ?)
           AND st.SessionTableID IS NULL`,
        [sessionId]
      );
      await conn.execute(
        `UPDATE \`table\` t
         INNER JOIN session s ON s.TableID = t.TableID
         SET t.TableStatus = 0
         WHERE s.SessionID = ?`,
        [sessionId]
      );
    }
  }
  return result.affectedRows;
};

const findExpiredWaitingSessions = async (timeoutSeconds = 300, { tableId = null, sessionId = null } = {}, conn = pool) => {
  let sql = `
    SELECT s.SessionID, s.SessionToken, s.TableID, s.GuestCount, s.StartTime, s.CreatedAt,
           t.Name AS TableName, COALESCE(a.RestaurantID, 1) AS RestaurantID,
           TIMESTAMPDIFF(SECOND, s.CreatedAt, NOW()) AS ElapsedSeconds
    FROM session s
    INNER JOIN \`table\` t ON s.TableID = t.TableID
    INNER JOIN area a ON t.AreaID = a.AreaID
    WHERE s.Status = 0
      AND TIMESTAMPDIFF(SECOND, s.CreatedAt, NOW()) >= ?
      AND NOT EXISTS (
        SELECT 1 FROM \`order\` o
        INNER JOIN orderline ol ON ol.OrderID = o.OrderID
        WHERE o.SessionID = s.SessionID AND ol.Status <> 3
      )
  `;
  const params = [timeoutSeconds];
  if (tableId) { sql += ' AND s.TableID = ?'; params.push(tableId); }
  if (sessionId) { sql += ' AND s.SessionID = ?'; params.push(sessionId); }
  sql += ' ORDER BY s.SessionID ASC';
  const [rows] = await conn.execute(sql, params);
  return rows;
};

const autoCloseWaitingSessionById = async (sessionId, timeoutSeconds = 300, conn = pool) => {
  const [result] = await conn.execute(
    `UPDATE session
     SET Status = 2, EndTime = COALESCE(EndTime, NOW())
     WHERE SessionID = ?
       AND Status = 0
       AND TIMESTAMPDIFF(SECOND, CreatedAt, NOW()) >= ?
       AND NOT EXISTS (
         SELECT 1 FROM \`order\` o
         INNER JOIN orderline ol ON ol.OrderID = o.OrderID
         WHERE o.SessionID = session.SessionID AND ol.Status <> 3
       )`,
    [sessionId, timeoutSeconds]
  );
  if (result.affectedRows === 1) {
    await conn.execute(`UPDATE session_table SET ReleasedAt = NOW() WHERE SessionID = ?`, [sessionId]);
    await conn.execute(
      `UPDATE \`table\` t INNER JOIN session s ON s.TableID = t.TableID SET t.TableStatus = 0 WHERE s.SessionID = ?`,
      [sessionId]
    );
  }
  return result.affectedRows;
};

const updateGuestCount = async (sessionId, guestCount) => {
  const [result] = await pool.execute(`UPDATE session SET GuestCount = ? WHERE SessionID = ?`, [guestCount, sessionId]);
  return result.affectedRows;
};

module.exports = {
  findTableByQRCode,
  findActiveSessionByTableId,
  createSession,
  findSessionByToken,
  findSessionByJoinCode,
  addParticipant,
  findParticipantByName,
  getSessionParticipants,
  createSupportRequest,
  clearSupportRequest,
  getSupportRequest,
  findSessionById,
  updateSessionStatus,
  updateGuestCount,
  findExpiredWaitingSessions,
  autoCloseWaitingSessionById,
};
