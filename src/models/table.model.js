'use strict';

const { pool } = require('../config/db');

// ── AREAS ───────────────────────────────────────────────────────────

let areaMaxStaffEnsured = false;
const ensureAreaMaxStaffColumn = async () => {
  if (areaMaxStaffEnsured) return;
  try {
    const [cols] = await pool.execute(`SHOW COLUMNS FROM area LIKE 'MaxStaff'`);
    if (cols.length === 0) {
      await pool.execute(`ALTER TABLE area ADD COLUMN MaxStaff INT NOT NULL DEFAULT 4`);
    }
    areaMaxStaffEnsured = true;
  } catch (err) {
    console.error('[AREA] ensureAreaMaxStaffColumn error:', err.message);
  }
};

const findAllAreas = async (restaurantId = 1) => {
  await ensureAreaMaxStaffColumn();
  const [rows] = await pool.execute(
    `SELECT a.AreaID, a.Name, a.Description, a.AreaType, COALESCE(a.MaxStaff, 4) AS MaxStaff, a.IsActive,
            (SELECT COUNT(*) FROM room r WHERE r.AreaID = a.AreaID AND r.IsActive = 1) AS RoomCount,
            (SELECT COUNT(*) FROM \`table\` t WHERE t.AreaID = a.AreaID AND t.IsActive = 1) AS TableCount
     FROM area a
     WHERE COALESCE(a.RestaurantID, 1) = ? AND COALESCE(a.IsActive, 1) = 1
     ORDER BY a.AreaID ASC`,
    [restaurantId]
  );
  return rows;
};

const findAreaById = async (areaId) => {
  await ensureAreaMaxStaffColumn();
  const [rows] = await pool.execute(`SELECT * FROM area WHERE AreaID = ? LIMIT 1`, [areaId]);
  return rows[0] || null;
};

const createArea = async ({ restaurantId = 1, name, description = null, areaType = 'NORMAL', maxStaff = 4 }) => {
  await ensureAreaMaxStaffColumn();
  const [cols] = await pool.execute(`SHOW COLUMNS FROM area LIKE 'BranchID'`);
  if (cols.length > 0) {
    const [result] = await pool.execute(
      `INSERT INTO area (RestaurantID, BranchID, Name, Description, AreaType, MaxStaff, IsActive) VALUES (?, 1, ?, ?, ?, ?, 1)`,
      [restaurantId, name, description, areaType, maxStaff]
    );
    return result.insertId;
  }
  const [result] = await pool.execute(
    `INSERT INTO area (RestaurantID, Name, Description, AreaType, MaxStaff, IsActive) VALUES (?, ?, ?, ?, ?, 1)`,
    [restaurantId, name, description, areaType, maxStaff]
  );
  return result.insertId;
};

const updateArea = async (areaId, { name, description, areaType, maxStaff = 4, isActive }) => {
  await ensureAreaMaxStaffColumn();
  await pool.execute(
    `UPDATE area SET Name = ?, Description = ?, AreaType = ?, MaxStaff = ?, IsActive = ? WHERE AreaID = ?`,
    [name, description || null, areaType || 'NORMAL', maxStaff, isActive, areaId]
  );
};

const deleteArea = async (areaId) => {
  const [tbls] = await pool.execute(`SELECT COUNT(*) AS cnt FROM \`table\` WHERE AreaID = ?`, [areaId]);
  const [rms] = await pool.execute(`SELECT COUNT(*) AS cnt FROM room WHERE AreaID = ?`, [areaId]);
  if (tbls[0].cnt > 0 || rms[0].cnt > 0) {
    return { canHardDelete: false };
  }
  await pool.execute(`DELETE FROM area WHERE AreaID = ?`, [areaId]);
  return { canHardDelete: true };
};

// ── ROOMS ───────────────────────────────────────────────────────────

const findAllRooms = async (areaId = null) => {
  const params = [];
  let sql = `SELECT r.RoomID, r.AreaID, a.Name AS AreaName, r.Name, r.Description, r.Capacity, r.IsActive,
                    (SELECT COUNT(*) FROM \`table\` t WHERE t.RoomID = r.RoomID AND t.IsActive = 1) AS TableCount
             FROM room r
             INNER JOIN area a ON r.AreaID = a.AreaID`;
  if (areaId) {
    sql += ` WHERE r.AreaID = ?`;
    params.push(areaId);
  }
  sql += ` ORDER BY a.AreaID ASC, r.RoomID ASC`;
  const [rows] = await pool.execute(sql, params);
  return rows;
};

const findRoomById = async (roomId) => {
  const [rows] = await pool.execute(`SELECT * FROM room WHERE RoomID = ? LIMIT 1`, [roomId]);
  return rows[0] || null;
};

const createRoom = async ({ areaId, name, description = null, capacity = 10 }) => {
  const [result] = await pool.execute(
    `INSERT INTO room (AreaID, Name, Description, Capacity, IsActive) VALUES (?, ?, ?, ?, 1)`,
    [areaId, name, description, capacity]
  );
  return result.insertId;
};

const updateRoom = async (roomId, { areaId, name, description, capacity, isActive }) => {
  await pool.execute(
    `UPDATE room SET AreaID = ?, Name = ?, Description = ?, Capacity = ?, IsActive = ? WHERE RoomID = ?`,
    [areaId, name, description || null, capacity, isActive, roomId]
  );
};

const deleteRoom = async (roomId) => {
  const [tbls] = await pool.execute(`SELECT COUNT(*) AS cnt FROM \`table\` WHERE RoomID = ?`, [roomId]);
  if (tbls[0].cnt > 0) return { canHardDelete: false };
  await pool.execute(`DELETE FROM room WHERE RoomID = ?`, [roomId]);
  return { canHardDelete: true };
};

// ── TABLES ──────────────────────────────────────────────────────────

const findAllTablesWithActiveSession = async () => {
  const [rows] = await pool.execute(
    `SELECT
       t.TableID, t.Name, t.QRCode, t.IsActive, t.AreaID, t.RoomID,
       COALESCE(t.Capacity, 4) AS Capacity,
       COALESCE(t.TableStatus, 0) AS TableStatus,
       a.Name AS AreaName, a.AreaType,
       r.Name AS RoomName,
       s.SessionID, s.Status AS SessionStatus, s.JoinCode, s.GuestCount, s.StartTime, s.CreatedAt,
       COALESCE(s.NeedStaffSupport, 0) AS NeedStaffSupport, s.SupportNote,
       TIMESTAMPDIFF(SECOND, s.CreatedAt, NOW()) AS WaitElapsedSeconds,
       (SELECT COUNT(*) FROM session_table st WHERE st.SessionID = s.SessionID AND st.ReleasedAt IS NULL) AS MergedTableCount,
       (SELECT COALESCE(SUM(ol.LineTotal), 0)
        FROM orderline ol
        INNER JOIN \`order\` o ON ol.OrderID = o.OrderID
        WHERE o.SessionID = s.SessionID AND ol.Status != 3 AND o.Status != 2) AS TotalAmount,
       (SELECT COUNT(*)
        FROM orderline ol
        INNER JOIN \`order\` o ON ol.OrderID = o.OrderID
        WHERE o.SessionID = s.SessionID AND ol.Status IN (0, 2) AND ol.Note LIKE '%[YC_HUY]%') AS CancelRequestCount,
       (SELECT CASE
          WHEN SUM(CASE WHEN ol.Status = 0 THEN 1 ELSE 0 END) > 0 THEN 0
          WHEN SUM(CASE WHEN ol.Status = 1 THEN 1 ELSE 0 END) > 0 THEN 1
          WHEN SUM(CASE WHEN ol.Status = 2 THEN 1 ELSE 0 END) > 0 THEN 2
          WHEN SUM(CASE WHEN ol.Status = 4 THEN 1 ELSE 0 END) > 0 THEN 4
          WHEN SUM(CASE WHEN ol.Status = 5 THEN 1 ELSE 0 END) > 0 THEN 5
          WHEN SUM(CASE WHEN ol.Status = 6 THEN 1 ELSE 0 END) > 0 THEN 6
          ELSE NULL
        END
        FROM orderline ol
        INNER JOIN \`order\` o ON ol.OrderID = o.OrderID
        WHERE o.SessionID = s.SessionID AND ol.Status != 3 AND o.Status != 2) AS LatestOrderStatus
     FROM \`table\` t
     INNER JOIN area a ON t.AreaID = a.AreaID
     LEFT JOIN room r ON t.RoomID = r.RoomID
     LEFT JOIN session_table st_act ON st_act.TableID = t.TableID AND st_act.ReleasedAt IS NULL
     LEFT JOIN session s ON s.SessionID = COALESCE(
       st_act.SessionID,
       (SELECT s2.SessionID FROM session s2 WHERE s2.TableID = t.TableID AND s2.Status IN (0, 1) LIMIT 1)
     ) AND s.Status IN (0, 1)
     WHERE COALESCE(a.IsActive, 1) = 1
     ORDER BY a.AreaID ASC, COALESCE(r.RoomID, 0) ASC, t.Name ASC`
  );
  return rows;
};

const findTableById = async (tableId) => {
  const [rows] = await pool.execute(
    `SELECT t.*, a.Name AS AreaName, r.Name AS RoomName
     FROM \`table\` t
     INNER JOIN area a ON t.AreaID = a.AreaID
     LEFT JOIN room r ON t.RoomID = r.RoomID
     WHERE t.TableID = ? LIMIT 1`,
    [tableId]
  );
  return rows[0] || null;
};

const createTable = async ({ areaId, roomId = null, name, capacity = 4, qrCode }) => {
  const [result] = await pool.execute(
    `INSERT INTO \`table\` (AreaID, RoomID, Name, Capacity, QRCode, TableStatus, IsActive)
     VALUES (?, ?, ?, ?, ?, 0, 1)`,
    [areaId, roomId || null, name, capacity, qrCode]
  );
  return result.insertId;
};

const updateTable = async (tableId, { areaId, roomId, name, capacity, qrCode, isActive, tableStatus }) => {
  await pool.execute(
    `UPDATE \`table\`
     SET AreaID = ?, RoomID = ?, Name = ?, Capacity = ?, QRCode = ?, IsActive = ?, TableStatus = ?
     WHERE TableID = ?`,
    [areaId, roomId || null, name, capacity, qrCode, isActive, tableStatus ?? 0, tableId]
  );
};

const deleteTable = async (tableId) => {
  const [ses] = await pool.execute(`SELECT COUNT(*) AS cnt FROM session WHERE TableID = ?`, [tableId]);
  if (ses[0].cnt > 0) return { canHardDelete: false };
  await pool.execute(`DELETE FROM \`table\` WHERE TableID = ?`, [tableId]);
  return { canHardDelete: true };
};

module.exports = {
  findAllAreas,
  findAreaById,
  createArea,
  updateArea,
  deleteArea,
  findAllRooms,
  findRoomById,
  createRoom,
  updateRoom,
  deleteRoom,
  findAllTablesWithActiveSession,
  findTableById,
  createTable,
  updateTable,
  deleteTable,
};
