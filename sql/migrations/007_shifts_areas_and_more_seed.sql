-- =============================================================================
-- BỔ SUNG LỊCH ĐĂNG KÝ CA LÀM (17H-23H BẾP, PHỤC VỤ TỚI 01H), PHÂN CÔNG KHU VỰC,
-- THÊM 8 NHÂN VIÊN PHỤC VỤ, BIẾN THỂ MÓN, THIẾT BỊ VÀ TỒN KHO NGUYÊN LIỆU
-- File: 007_shifts_areas_and_more_seed.sql
-- =============================================================================

SET NAMES utf8mb4;
SET @db = DATABASE();

-- 1. Cập nhật khung giờ hoạt động đặc trưng nhà hàng lẩu nướng (17:00 - 01:00, đóng bếp 23:00)
SET @c = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='restaurant' AND COLUMN_NAME='BusinessEndHour');
SET @sql = IF(@c = 0, 'ALTER TABLE `restaurant` ADD COLUMN `BusinessEndHour` time NOT NULL DEFAULT ''01:00:00'' AFTER `BussinessStartHour`, ADD COLUMN `KitchenCloseHour` time NOT NULL DEFAULT ''23:00:00'' AFTER `BusinessEndHour`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

UPDATE `restaurant`
SET `BussinessStartHour` = '17:00:00',
    `BusinessEndHour` = '01:00:00',
    `KitchenCloseHour` = '23:00:00'
WHERE `RestaurantID` = 1;

-- 2. Bảng khung ca làm việc (work_shift)
CREATE TABLE IF NOT EXISTS `work_shift` (
  `ShiftID` bigint(20) NOT NULL AUTO_INCREMENT,
  `Code` varchar(50) NOT NULL,
  `Name` varchar(150) NOT NULL,
  `StartTime` time NOT NULL,
  `EndTime` time NOT NULL,
  `RoleScope` enum('ALL','Kitchen','Service') NOT NULL DEFAULT 'ALL',
  `Description` varchar(255) DEFAULT NULL,
  `IsActive` tinyint(4) NOT NULL DEFAULT 1,
  PRIMARY KEY (`ShiftID`),
  UNIQUE KEY `UQ_WorkShift_Code` (`Code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO `work_shift` (`Code`, `Name`, `StartTime`, `EndTime`, `RoleScope`, `Description`, `IsActive`) VALUES
('CA_BEP_TOI', 'Ca Bếp Tối (17:00 - 23:00)', '17:00:00', '23:00:00', 'Kitchen', 'Chế biến món lẩu nướng, đóng bếp lúc 23:00', 1),
('CA_PV_TOI', 'Ca Phục vụ / Thu ngân Tối (17:00 - 23:00)', '17:00:00', '23:00:00', 'Service', 'Phục vụ bàn và thu ngân khung giờ cao điểm tối', 1),
('CA_PV_KHUYA', 'Ca Phục vụ Khuya (22:30 - 01:00)', '22:30:00', '01:00:00', 'Service', 'Phục vụ khách dùng bữa muộn sau khi đóng bếp tới 1h sáng', 1),
('CA_FULL_TOI', 'Ca Full-time Tối-Khuya (17:00 - 01:00)', '17:00:00', '01:00:00', 'ALL', 'Ca xuyên suốt từ mở cửa 17h tới đóng cửa 1h sáng', 1);

-- 3. Bảng đăng ký lịch làm & phân công khu vực (staff_shift_registration)
CREATE TABLE IF NOT EXISTS `staff_shift_registration` (
  `RegistrationID` bigint(20) NOT NULL AUTO_INCREMENT,
  `StaffID` bigint(20) NOT NULL,
  `ShiftID` bigint(20) NOT NULL,
  `WorkDate` date NOT NULL,
  `AssignedAreaID` bigint(20) DEFAULT NULL,
  `Status` enum('PENDING','APPROVED','REJECTED') NOT NULL DEFAULT 'PENDING',
  `Note` varchar(255) DEFAULT NULL,
  `ReviewedBy` bigint(20) DEFAULT NULL,
  `ReviewedAt` datetime DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`RegistrationID`),
  UNIQUE KEY `UQ_Staff_Shift_Date` (`StaffID`, `ShiftID`, `WorkDate`),
  KEY `FK_SSR_Staff` (`StaffID`),
  KEY `FK_SSR_Shift` (`ShiftID`),
  KEY `FK_SSR_Area` (`AssignedAreaID`),
  CONSTRAINT `FK_SSR_Staff` FOREIGN KEY (`StaffID`) REFERENCES `staff` (`StaffID`),
  CONSTRAINT `FK_SSR_Shift` FOREIGN KEY (`ShiftID`) REFERENCES `work_shift` (`ShiftID`),
  CONSTRAINT `FK_SSR_Area` FOREIGN KEY (`AssignedAreaID`) REFERENCES `area` (`AreaID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 4. Bổ sung AssignedAreaID và ShiftID vào bảng attendance
SET @c = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='attendance' AND COLUMN_NAME='AssignedAreaID');
SET @sql = IF(@c = 0, 'ALTER TABLE `attendance` ADD COLUMN `AssignedAreaID` bigint(20) DEFAULT NULL AFTER `StaffID`, ADD COLUMN `ShiftID` bigint(20) DEFAULT NULL AFTER `AssignedAreaID`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- 5. Thêm 8 nhân viên phục vụ (waiter2 -> waiter9, mật khẩu mặc định: 123456)
INSERT IGNORE INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Trần Minh Tuấn', '0902000002', 'waiter2@bbqhuybao.vn', 'waiter2', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Waiter' LIMIT 1;

INSERT IGNORE INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Lê Thị Lan', '0902000003', 'waiter3@bbqhuybao.vn', 'waiter3', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Waiter' LIMIT 1;

INSERT IGNORE INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Phạm Hoàng Nam', '0902000004', 'waiter4@bbqhuybao.vn', 'waiter4', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Waiter' LIMIT 1;

INSERT IGNORE INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Võ Ngọc Hân', '0902000005', 'waiter5@bbqhuybao.vn', 'waiter5', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Waiter' LIMIT 1;

INSERT IGNORE INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Đặng Quốc Bảo', '0902000006', 'waiter6@bbqhuybao.vn', 'waiter6', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Waiter' LIMIT 1;

INSERT IGNORE INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Huỳnh Thị Mai', '0902000007', 'waiter7@bbqhuybao.vn', 'waiter7', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Waiter' LIMIT 1;

INSERT IGNORE INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Bùi Anh Khoa', '0902000008', 'waiter8@bbqhuybao.vn', 'waiter8', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Waiter' LIMIT 1;

INSERT IGNORE INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Ngô Thanh Thảo', '0902000009', 'waiter9@bbqhuybao.vn', 'waiter9', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Waiter' LIMIT 1;

-- Seed mẫu lịch phân công cho ngày hôm nay để Quản lý thấy ngay
INSERT IGNORE INTO `staff_shift_registration` (`StaffID`, `ShiftID`, `WorkDate`, `AssignedAreaID`, `Status`, `Note`)
SELECT s.StaffID, ws.ShiftID, CURDATE(), (SELECT MIN(AreaID) FROM `area`), 'APPROVED', 'Phân công ca tối khu vực sảnh chính'
FROM `staff` s
INNER JOIN `work_shift` ws ON ws.Code = 'CA_PV_TOI'
WHERE s.Username IN ('waiter2', 'waiter3', 'waiter4')
LIMIT 3;

INSERT IGNORE INTO `staff_shift_registration` (`StaffID`, `ShiftID`, `WorkDate`, `AssignedAreaID`, `Status`, `Note`)
SELECT s.StaffID, ws.ShiftID, CURDATE(), NULL, 'PENDING', 'Đăng ký làm ca khuya tới 1h sáng'
FROM `staff` s
INNER JOIN `work_shift` ws ON ws.Code = 'CA_PV_KHUYA'
WHERE s.Username IN ('waiter5', 'waiter6')
LIMIT 2;

-- 6. Bổ sung thêm Biến thể & Tùy chọn thực đơn (Nước lẩu, Sốt chấm, Độ chín)
INSERT IGNORE INTO `option_group` (`OptionGroupID`, `RestaurantID`, `Name`, `SelectionType`, `IsRequired`, `MinSelect`, `MaxSelect`, `IsActive`) VALUES
(5, 1, 'Chọn nước lẩu', 'SINGLE', 1, 1, 1, 1),
(6, 1, 'Sốt chấm ăn kèm', 'MULTIPLE', 0, 0, 2, 1),
(7, 1, 'Độ chín thịt nướng', 'SINGLE', 0, 0, 1, 1);

INSERT IGNORE INTO `option_value` (`OptionValueID`, `OptionGroupID`, `Name`, `ExtraPrice`, `IsActive`, `SortOrder`) VALUES
(51, 5, 'Nước lẩu Thái Tomyum', 0.00, 1, 1),
(52, 5, 'Nước lẩu Nấm Thảo Mộc', 0.00, 1, 2),
(53, 5, 'Nước lẩu Kim Chi Bò Cay', 20000.00, 1, 3),
(54, 5, 'Nồi lẩu 2 ngăn (Thái + Nấm)', 35000.00, 1, 4),
(61, 6, 'Sốt muối ớt xanh Nha Trang', 0.00, 1, 1),
(62, 6, 'Sốt BBQ mè rang Nhật Bản', 5000.00, 1, 2),
(63, 6, 'Sốt chao đỏ đặc biệt', 5000.00, 1, 3),
(71, 7, 'Tái vừa (Medium Rare)', 0.00, 1, 1),
(72, 7, 'Chín vừa (Medium)', 0.00, 1, 2),
(73, 7, 'Chín kỹ (Well Done)', 0.00, 1, 3);

-- Gắn thêm Nước lẩu cho các món Lẩu, và Sốt chấm + Độ chín cho món Thịt nướng
INSERT IGNORE INTO `menuitem_option_group` (`MenuItemID`, `OptionGroupID`, `SortOrder`)
SELECT m.MenuItemID, 5, 5 FROM `menuitem` m WHERE LOWER(m.Name) LIKE '%lẩu%';

INSERT IGNORE INTO `menuitem_option_group` (`MenuItemID`, `OptionGroupID`, `SortOrder`)
SELECT m.MenuItemID, 6, 6 FROM `menuitem` m INNER JOIN `category` c ON m.CategoryID = c.CategoryID
WHERE LOWER(c.Name) LIKE '%thịt%' OR LOWER(c.Name) LIKE '%hải sản%';

INSERT IGNORE INTO `menuitem_option_group` (`MenuItemID`, `OptionGroupID`, `SortOrder`)
SELECT m.MenuItemID, 7, 7 FROM `menuitem` m WHERE LOWER(m.Name) LIKE '%bò%' OR LOWER(m.Name) LIKE '%wagyu%';

-- 7. Bổ sung thêm Nguyên liệu tồn kho (ingredient)
INSERT IGNORE INTO `ingredient` (`IngredientID`, `CategoryID`, `UnitID`, `Code`, `Name`, `ActualStock`, `ReservedStock`, `MinStock`, `CostPerUnit`, `ExpiryDate`, `IsActive`) VALUES
(9, 1, 1, 'NL_WAGYU', 'Lõi vai bò Wagyu Nhật', 8000.000, 0.000, 2000.000, 950.00, DATE_ADD(CURDATE(), INTERVAL 7 DAY), 1),
(10, 1, 1, 'NL_DE_SUON', 'Dẻ sườn bò Mỹ rút xương', 12000.000, 0.000, 3000.000, 340.00, DATE_ADD(CURDATE(), INTERVAL 6 DAY), 1),
(11, 1, 1, 'NL_BA_CHI_HEO', 'Ba chỉ heo tươi', 10000.000, 0.000, 2500.000, 145.00, DATE_ADD(CURDATE(), INTERVAL 4 DAY), 1),
(12, 1, 1, 'NL_LONG_NON', 'Lòng non heo làm sạch', 6000.000, 0.000, 1500.000, 160.00, DATE_ADD(CURDATE(), INTERVAL 2 DAY), 1),
(13, 3, 1, 'NL_NAM_DUI_GA', 'Nấm đùi gà tươi', 5000.000, 0.000, 1000.000, 85.00, DATE_ADD(CURDATE(), INTERVAL 3 DAY), 1),
(14, 3, 1, 'NL_KIM_CHI', 'Kim chi cải thảo Hàn Quốc', 14000.000, 0.000, 3000.000, 65.00, DATE_ADD(CURDATE(), INTERVAL 14 DAY), 1),
(15, 4, 3, 'NL_SOT_MUOI_OT', 'Sốt muối ớt xanh đóng chai', 5000.000, 0.000, 1000.000, 90.00, DATE_ADD(CURDATE(), INTERVAL 30 DAY), 1),
(16, 5, 6, 'NL_COCA_LON', 'Coca-Cola lon 330ml', 240.000, 0.000, 48.000, 9500.00, DATE_ADD(CURDATE(), INTERVAL 180 DAY), 1),
(17, 5, 6, 'NL_BIA_TIGER', 'Bia Tiger Crystal lon', 192.000, 0.000, 36.000, 16500.00, DATE_ADD(CURDATE(), INTERVAL 180 DAY), 1);

-- 8. Bổ sung thêm Dụng cụ & Thiết bị nhà hàng (restaurant_asset)
INSERT IGNORE INTO `restaurant_asset` (`AssetID`, `CategoryID`, `AssetCode`, `Name`, `Unit`, `TotalQuantity`, `AvailableQuantity`, `BrokenQuantity`, `Status`, `PurchaseDate`, `UnitValue`) VALUES
(6, 2, 'DC_VI_NUONG', 'Vỉ nướng inox 304 chống dính', 'Cái', 80, 76, 4, 'GOOD', '2026-01-15', 140000.00),
(7, 3, 'TB_HUT_KHOI', 'Chụp hút khói âm bàn BBQ', 'Bộ', 24, 24, 0, 'GOOD', '2026-01-10', 2200000.00),
(8, 3, 'TB_TU_DONG', 'Tủ đông công nghiệp 6 cánh', 'Cái', 2, 2, 0, 'GOOD', '2026-01-05', 28000000.00),
(9, 3, 'TB_POS_QUAY', 'Máy POS cảm ứng 2 màn hình', 'Bộ', 2, 2, 0, 'GOOD', '2026-01-10', 11500000.00),
(10, 1, 'DC_CHEN_CHAM', 'Chén nước chấm 2 ngăn sứ trắng', 'Cái', 200, 195, 5, 'GOOD', '2026-01-20', 18000.00),
(11, 1, 'DC_LY_THUY_TINH', 'Ly thủy tinh uống bia/nước ngọt', 'Cái', 160, 152, 8, 'GOOD', '2026-01-20', 28000.00),
(12, 1, 'DC_BINH_TRA', 'Bình giữ nhiệt trà đá 2L', 'Cái', 30, 30, 0, 'GOOD', '2026-01-25', 165000.00),
(13, 2, 'DC_DAO_THOT', 'Bộ dao thớt inox bếp chế biến', 'Bộ', 10, 10, 0, 'GOOD', '2026-01-15', 850000.00);
