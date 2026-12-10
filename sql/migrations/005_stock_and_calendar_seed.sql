-- =============================================================================
-- Migration 005: Đồng bộ số lượng tồn cho toàn bộ 73 món & Seed lịch ca nhiều ngày trong tháng
-- =============================================================================

SET @cat_nuong = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Đồ nướng' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_nuoc = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Nước uống' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_lau = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Lẩu' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_kem_lau = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Đồ ăn kèm lẩu thêm' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_che_bien = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Món ăn chế biến sẵn' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_combo = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Combo ưu đãi' ORDER BY `CategoryID` ASC LIMIT 1);

-- 1. Đồng bộ số lượng tồn cho tất cả 73 món (không còn món nào "Không giới hạn")
UPDATE `menuitem` SET `StockQuantity` = 15, `LowStockThreshold` = 3
WHERE `IsWeightBased` = 1;

UPDATE `menuitem` SET `StockQuantity` = 50, `LowStockThreshold` = 10
WHERE `CategoryID` = @cat_nuong AND `IsWeightBased` = 0;

UPDATE `menuitem` SET `StockQuantity` = 90, `LowStockThreshold` = 15
WHERE `CategoryID` = @cat_nuoc;

UPDATE `menuitem` SET `StockQuantity` = 30, `LowStockThreshold` = 5
WHERE `CategoryID` = @cat_lau;

UPDATE `menuitem` SET `StockQuantity` = 50, `LowStockThreshold` = 10
WHERE `CategoryID` = @cat_kem_lau;

UPDATE `menuitem` SET `StockQuantity` = 40, `LowStockThreshold` = 8
WHERE `CategoryID` = @cat_che_bien;

UPDATE `menuitem` SET `StockQuantity` = 20, `LowStockThreshold` = 4
WHERE `CategoryID` = @cat_combo;

-- Dự phòng nếu còn món nào chưa có StockQuantity
UPDATE `menuitem` SET `StockQuantity` = 40, `LowStockThreshold` = 8
WHERE `StockQuantity` IS NULL;

-- 2. Seed thêm lịch đăng ký ca làm việc rải đều các ngày trong tháng 12/2026
SET @shift_main = (SELECT `ShiftID` FROM `work_shift` ORDER BY `ShiftID` ASC LIMIT 1);
SET @shift_late = (SELECT `ShiftID` FROM `work_shift` ORDER BY `ShiftID` DESC LIMIT 1);
SET @area_normal = (SELECT `AreaID` FROM `area` WHERE `Name` = 'Khu vực thường' AND `IsActive` = 1 LIMIT 1);
SET @area_vip = (SELECT `AreaID` FROM `area` WHERE `Name` = 'Khu VIP' AND `IsActive` = 1 LIMIT 1);
SET @area_garden = (SELECT `AreaID` FROM `area` WHERE `Name` IN ('Sân Vườn', 'Khu sân vườn') AND `IsActive` = 1 LIMIT 1);

-- Ngày 11/12/2026
INSERT INTO `staff_shift_registration` (`StaffID`, `ShiftID`, `WorkDate`, `AssignedAreaID`, `Status`, `Note`)
SELECT s.StaffID, @shift_main, '2026-12-11', COALESCE(@area_normal, 1), 'APPROVED', 'Ca tối chính'
FROM `staff` s WHERE s.Username IN ('waiter1', 'waiter3', 'kitchen1', 'cashier1')
  AND @shift_main IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM `staff_shift_registration` r WHERE r.StaffID = s.StaffID AND r.WorkDate = '2026-12-11' AND r.ShiftID = @shift_main);

INSERT INTO `staff_shift_registration` (`StaffID`, `ShiftID`, `WorkDate`, `AssignedAreaID`, `Status`, `Note`)
SELECT s.StaffID, @shift_late, '2026-12-11', COALESCE(@area_garden, 1), 'PENDING', 'Đăng ký ca khuya'
FROM `staff` s WHERE s.Username IN ('waiter4', 'kitchen2')
  AND @shift_late IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM `staff_shift_registration` r WHERE r.StaffID = s.StaffID AND r.WorkDate = '2026-12-11' AND r.ShiftID = @shift_late);

-- Ngày 12/12/2026 (Cuối tuần đông khách)
INSERT INTO `staff_shift_registration` (`StaffID`, `ShiftID`, `WorkDate`, `AssignedAreaID`, `Status`, `Note`)
SELECT s.StaffID, @shift_main, '2026-12-12', COALESCE(@area_vip, 1), 'APPROVED', 'Tăng cường cuối tuần'
FROM `staff` s WHERE s.Username IN ('waiter2', 'waiter5', 'waiter6', 'kitchen1', 'kitchen3', 'cashier1')
  AND @shift_main IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM `staff_shift_registration` r WHERE r.StaffID = s.StaffID AND r.WorkDate = '2026-12-12' AND r.ShiftID = @shift_main);

INSERT INTO `staff_shift_registration` (`StaffID`, `ShiftID`, `WorkDate`, `AssignedAreaID`, `Status`, `Note`)
SELECT s.StaffID, @shift_late, '2026-12-12', COALESCE(@area_normal, 1), 'PENDING', 'Đăng ký ca khuya cuối tuần'
FROM `staff` s WHERE s.Username IN ('waiter7', 'kitchen4')
  AND @shift_late IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM `staff_shift_registration` r WHERE r.StaffID = s.StaffID AND r.WorkDate = '2026-12-12' AND r.ShiftID = @shift_late);

-- Ngày 13/12/2026
INSERT INTO `staff_shift_registration` (`StaffID`, `ShiftID`, `WorkDate`, `AssignedAreaID`, `Status`, `Note`)
SELECT s.StaffID, @shift_main, '2026-12-13', COALESCE(@area_garden, 1), 'APPROVED', 'Ca Chủ nhật'
FROM `staff` s WHERE s.Username IN ('waiter1', 'waiter8', 'kitchen2', 'kitchen4', 'cashier1')
  AND @shift_main IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM `staff_shift_registration` r WHERE r.StaffID = s.StaffID AND r.WorkDate = '2026-12-13' AND r.ShiftID = @shift_main);

-- Ngày 14/12/2026 & 15/12/2026
INSERT INTO `staff_shift_registration` (`StaffID`, `ShiftID`, `WorkDate`, `AssignedAreaID`, `Status`, `Note`)
SELECT s.StaffID, @shift_main, '2026-12-14', COALESCE(@area_normal, 1), 'PENDING', 'Đăng ký lịch tuần mới'
FROM `staff` s WHERE s.Username IN ('waiter3', 'waiter9', 'kitchen1', 'kitchen3')
  AND @shift_main IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM `staff_shift_registration` r WHERE r.StaffID = s.StaffID AND r.WorkDate = '2026-12-14' AND r.ShiftID = @shift_main);

INSERT INTO `staff_shift_registration` (`StaffID`, `ShiftID`, `WorkDate`, `AssignedAreaID`, `Status`, `Note`)
SELECT s.StaffID, @shift_main, '2026-12-15', COALESCE(@area_vip, 1), 'APPROVED', 'Ca tối giữa tuần'
FROM `staff` s WHERE s.Username IN ('waiter2', 'waiter4', 'kitchen2', 'cashier1')
  AND @shift_main IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM `staff_shift_registration` r WHERE r.StaffID = s.StaffID AND r.WorkDate = '2026-12-15' AND r.ShiftID = @shift_main);
