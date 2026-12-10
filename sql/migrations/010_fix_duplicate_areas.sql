-- =============================================================================
-- DỌN DẸP TRIỆT ĐỂ CÁC KHU VỰC TRÙNG LẶP (GIỮ ĐÚNG 3 KHU VỰC CHUẨN)
-- =============================================================================

SET @keep_normal = (
  SELECT a.AreaID FROM area a
  WHERE a.Name = 'Khu vực thường'
  ORDER BY (SELECT COUNT(*) FROM `table` t WHERE t.AreaID = a.AreaID AND t.IsActive = 1) DESC, a.AreaID ASC
  LIMIT 1
);

SET @keep_vip = (
  SELECT a.AreaID FROM area a
  WHERE a.Name = 'Khu VIP'
  ORDER BY (SELECT COUNT(*) FROM `table` t WHERE t.AreaID = a.AreaID AND t.IsActive = 1) DESC, a.AreaID ASC
  LIMIT 1
);

SET @keep_garden = (
  SELECT a.AreaID FROM area a
  WHERE a.Name IN ('Sân Vườn', 'Khu sân vườn')
  ORDER BY (SELECT COUNT(*) FROM `table` t WHERE t.AreaID = a.AreaID AND t.IsActive = 1) DESC, a.AreaID ASC
  LIMIT 1
);

-- Đảm bảo 3 khu vực giữ lại luôn Active
UPDATE area SET IsActive = 1 WHERE AreaID IN (@keep_normal, @keep_vip, @keep_garden);

-- Chuyển lịch phân công nhân viên nếu lỡ trỏ vào các bản sao trùng
UPDATE staff_shift_registration ssr
INNER JOIN area a ON ssr.AssignedAreaID = a.AreaID
SET ssr.AssignedAreaID = CASE
  WHEN a.Name = 'Khu vực thường' THEN @keep_normal
  WHEN a.Name = 'Khu VIP' THEN @keep_vip
  WHEN a.Name IN ('Sân Vườn', 'Khu sân vườn') THEN @keep_garden
  ELSE ssr.AssignedAreaID
END;

-- Chuyển phòng từ các khu VIP trùng sang @keep_vip nếu chưa trùng tên
UPDATE room r
INNER JOIN area a ON r.AreaID = a.AreaID
SET r.AreaID = @keep_vip
WHERE @keep_vip IS NOT NULL
  AND a.Name = 'Khu VIP'
  AND a.AreaID != @keep_vip
  AND NOT EXISTS (SELECT 1 FROM (SELECT Name FROM room WHERE AreaID = @keep_vip) tmp WHERE tmp.Name = r.Name);

-- Ẩn toàn bộ các khu vực khác ngoài 3 khu vực chuẩn
UPDATE area
SET IsActive = 0
WHERE AreaID NOT IN (COALESCE(@keep_normal, 0), COALESCE(@keep_vip, 0), COALESCE(@keep_garden, 0));

-- Xóa cứng các khu vực trùng rỗng không có bàn/phòng/lịch phân công nào trỏ tới
DELETE a FROM area a
WHERE a.IsActive = 0
  AND NOT EXISTS (SELECT 1 FROM `table` t WHERE t.AreaID = a.AreaID)
  AND NOT EXISTS (SELECT 1 FROM room r WHERE r.AreaID = a.AreaID)
  AND NOT EXISTS (SELECT 1 FROM staff_shift_registration ssr WHERE ssr.AssignedAreaID = a.AreaID);
