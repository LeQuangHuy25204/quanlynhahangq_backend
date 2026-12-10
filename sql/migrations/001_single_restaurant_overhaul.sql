-- =============================================================================
-- HỆ THỐNG QUẢN LÝ NHÀ HÀNG LẨU NƯỚNG BBQ HUY BẢO (MÔ HÌNH 1 NHÀ HÀNG)
-- File: database_migration.sql
-- Mô tả: Chuyển đổi an toàn từ CSDL chuỗi chi nhánh cũ sang mô hình 1 nhà hàng
--        (Không xóa dữ liệu giao dịch/đơn hàng/hóa đơn hiện có)
-- =============================================================================

SET NAMES utf8mb4;
SET @db = DATABASE();

-- 1. Bổ sung BussinessStartHour, VATRate, ServiceFeeRate vào bảng `restaurant`
SET @has_res_vat = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='restaurant' AND COLUMN_NAME='VATRate');
SET @sql = IF(@has_res_vat = 0,
  'ALTER TABLE `restaurant` ADD COLUMN `BussinessStartHour` time NOT NULL DEFAULT ''10:00:00'' AFTER `TaxCode`, ADD COLUMN `VATRate` decimal(5,2) NOT NULL DEFAULT 8.00 AFTER `BussinessStartHour`, ADD COLUMN `ServiceFeeRate` decimal(5,2) NOT NULL DEFAULT 5.00 AFTER `VATRate`',
  'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- Đồng bộ VATRate, ServiceFeeRate từ chi nhánh đầu tiên nếu bảng `branch` tồn tại
SET @has_branch_tbl = (SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=@db AND TABLE_NAME='branch');
SET @sql = IF(@has_branch_tbl > 0,
  'UPDATE `restaurant` r JOIN `branch` b ON b.RestaurantID = r.RestaurantID SET r.BussinessStartHour = b.BussinessStartHour, r.VATRate = b.VATRate, r.ServiceFeeRate = b.ServiceFeeRate, r.Name = ''BBQ HUY BẢO'' WHERE b.BranchID = (SELECT MIN(BranchID) FROM (SELECT BranchID FROM `branch`) tmp)',
  'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @has_closing = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='restaurant' AND COLUMN_NAME='ClosingHour');
SET @sql = IF(@has_closing=0, 'ALTER TABLE `restaurant` ADD COLUMN `ClosingHour` time NOT NULL DEFAULT ''01:00:00'' AFTER `BussinessStartHour`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @has_kclose = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='restaurant' AND COLUMN_NAME='KitchenCloseHour');
SET @sql = IF(@has_kclose=0, 'ALTER TABLE `restaurant` ADD COLUMN `KitchenCloseHour` time NOT NULL DEFAULT ''23:00:00'' AFTER `ClosingHour`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

ALTER TABLE `restaurant` MODIFY COLUMN `Logo` mediumtext DEFAULT NULL;

-- 2. Tạo bảng `room`
CREATE TABLE IF NOT EXISTS `room` (
  `RoomID` bigint(20) NOT NULL AUTO_INCREMENT,
  `AreaID` bigint(20) NOT NULL,
  `Name` varchar(255) NOT NULL,
  `Description` varchar(500) DEFAULT NULL,
  `Capacity` int(11) NOT NULL DEFAULT 10,
  `IsActive` tinyint(4) NOT NULL DEFAULT 1,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`RoomID`),
  UNIQUE KEY `UQ_Room_Name` (`AreaID`, `Name`),
  CONSTRAINT `FK_Room_Area` FOREIGN KEY (`AreaID`) REFERENCES `area` (`AreaID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. Nâng cấp bảng `area` (thêm RestaurantID, Description, AreaType; bỏ phụ thuộc BranchID)
SET @has_area_res = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='area' AND COLUMN_NAME='RestaurantID');
SET @sql = IF(@has_area_res = 0,
  'ALTER TABLE `area` ADD COLUMN `RestaurantID` bigint(20) NOT NULL DEFAULT 1 AFTER `AreaID`, ADD COLUMN `Description` varchar(500) DEFAULT NULL AFTER `Name`, ADD COLUMN `AreaType` varchar(50) NOT NULL DEFAULT ''NORMAL'' AFTER `Description`',
  'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- 4. Nâng cấp bảng `table` (thêm RoomID, Capacity, TableStatus)
SET @has_tbl_room = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='table' AND COLUMN_NAME='RoomID');
SET @sql = IF(@has_tbl_room = 0,
  'ALTER TABLE `table` ADD COLUMN `RoomID` bigint(20) DEFAULT NULL AFTER `AreaID`, ADD COLUMN `Capacity` int(11) NOT NULL DEFAULT 4 AFTER `Name`, ADD COLUMN `TableStatus` tinyint(4) NOT NULL DEFAULT 0 AFTER `QRCode`',
  'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- 5. Cập nhật `role` (thêm Kitchen, đổi tên RestaurantAdmin thành Quản lý nhà hàng, vô hiệu hóa BranchManager)
INSERT INTO `role` (`RoleCode`, `RoleName`, `Description`, `IsActive`)
SELECT 'Kitchen', 'Nhân viên bếp', 'Nhận đơn chế biến, cập nhật tiến độ món, theo dõi và yêu cầu nhập nguyên liệu', 1
WHERE NOT EXISTS (SELECT 1 FROM `role` WHERE `RoleCode` = 'Kitchen');

UPDATE `role` SET `RoleName` = 'Quản lý nhà hàng', `IsActive` = 1 WHERE `RoleCode` = 'RestaurantAdmin';

-- Chuyển nhân viên đang giữ BranchManager sang RestaurantAdmin hoặc Waiter nếu cần giữ quyền đăng nhập
UPDATE `staff` s
INNER JOIN `role` r_old ON s.RoleID = r_old.RoleID AND r_old.RoleCode = 'BranchManager'
INNER JOIN `role` r_new ON r_new.RoleCode = 'RestaurantAdmin'
SET s.RoleID = r_new.RoleID;

UPDATE `role` SET `IsActive` = 0 WHERE `RoleCode` = 'BranchManager';

-- 6. Bổ sung RestaurantID cho `staff`
SET @has_staff_res = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='staff' AND COLUMN_NAME='RestaurantID');
SET @sql = IF(@has_staff_res = 0,
  'ALTER TABLE `staff` ADD COLUMN `RestaurantID` bigint(20) NOT NULL DEFAULT 1 AFTER `StaffID`',
  'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- 7. Nâng cấp `menuitem` (thêm IsAvailable, StockQuantity, LowStockThreshold, OutOfStockReason; gộp từ branchmenuoverride)
SET @has_mi_avail = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='menuitem' AND COLUMN_NAME='IsAvailable');
SET @sql = IF(@has_mi_avail = 0,
  'ALTER TABLE `menuitem` ADD COLUMN `IsAvailable` tinyint(4) NOT NULL DEFAULT 1 AFTER `IsActive`, ADD COLUMN `StockQuantity` decimal(10,3) DEFAULT NULL AFTER `IsAvailable`, ADD COLUMN `LowStockThreshold` decimal(10,3) NOT NULL DEFAULT 5.000 AFTER `StockQuantity`, ADD COLUMN `OutOfStockReason` varchar(255) DEFAULT NULL AFTER `IsWeightBased`, ADD COLUMN `OutOfStockUpdatedBy` bigint(20) DEFAULT NULL AFTER `OutOfStockReason`, ADD COLUMN `OutOfStockUpdatedAt` datetime DEFAULT NULL AFTER `OutOfStockUpdatedBy`',
  'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @has_bmo = (SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=@db AND TABLE_NAME='branchmenuoverride');
SET @sql = IF(@has_bmo > 0,
  'UPDATE `menuitem` m INNER JOIN `branchmenuoverride` bmo ON m.MenuItemID = bmo.MenuItemID AND bmo.BranchID = 1 SET m.BasePrice = COALESCE(bmo.OverridePrice, m.BasePrice), m.IsAvailable = bmo.IsAvailable, m.StockQuantity = bmo.StockQuantity, m.LowStockThreshold = COALESCE(bmo.LowStockThreshold, 5.000)',
  'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- 8. Nâng cấp `session`, `order`, `orderline`, `invoiceline`, `invoice`
SET @has_ses_merged = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='session' AND COLUMN_NAME='MergedIntoSessionID');
SET @sql = IF(@has_ses_merged = 0,
  'ALTER TABLE `session` ADD COLUMN `NeedStaffSupport` tinyint(4) NOT NULL DEFAULT 0 AFTER `GuestCount`, ADD COLUMN `SupportNote` varchar(255) DEFAULT NULL AFTER `NeedStaffSupport`, ADD COLUMN `MergedIntoSessionID` bigint(20) DEFAULT NULL AFTER `SupportNote`',
  'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @has_ord_src = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='order' AND COLUMN_NAME='SourceTableID');
SET @sql = IF(@has_ord_src = 0,
  'ALTER TABLE `order` ADD COLUMN `SourceTableID` bigint(20) DEFAULT NULL AFTER `SessionID`',
  'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @has_ol_base = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='orderline' AND COLUMN_NAME='BaseUnitPrice');
SET @sql = IF(@has_ol_base = 0,
  'ALTER TABLE `orderline` ADD COLUMN `BaseUnitPrice` decimal(18,2) NOT NULL DEFAULT 0.00 AFTER `Quantity`, ADD COLUMN `OptionsTotalPrice` decimal(18,2) NOT NULL DEFAULT 0.00 AFTER `BaseUnitPrice`, ADD COLUMN `HandledByStaffID` bigint(20) DEFAULT NULL AFTER `Status`',
  'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

UPDATE `orderline` SET `BaseUnitPrice` = `UnitPrice` WHERE `BaseUnitPrice` = 0 AND `UnitPrice` > 0;

SET @has_il_opt = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='invoiceline' AND COLUMN_NAME='OptionsSnapshot');
SET @sql = IF(@has_il_opt = 0,
  'ALTER TABLE `invoiceline` ADD COLUMN `OptionsSnapshot` text DEFAULT NULL AFTER `ItemNameSnapshot`',
  'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @has_inv_res = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='invoice' AND COLUMN_NAME='RestaurantID');
SET @sql = IF(@has_inv_res = 0,
  'ALTER TABLE `invoice` ADD COLUMN `RestaurantID` bigint(20) NOT NULL DEFAULT 1 AFTER `SessionID`',
  'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- 8b. Cho phép BranchID NULL DEFAULT NULL ở các bảng cũ để không lỗi INSERT khi vận hành 1 nhà hàng
SET @c = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='area' AND COLUMN_NAME='BranchID');
SET @sql = IF(@c > 0, 'ALTER TABLE `area` MODIFY COLUMN `BranchID` bigint(20) NULL DEFAULT NULL', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @c = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='staff' AND COLUMN_NAME='BranchID');
SET @sql = IF(@c > 0, 'ALTER TABLE `staff` MODIFY COLUMN `BranchID` bigint(20) NULL DEFAULT NULL', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @c = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='invoice' AND COLUMN_NAME='BranchID');
SET @sql = IF(@c > 0, 'ALTER TABLE `invoice` MODIFY COLUMN `BranchID` bigint(20) NULL DEFAULT NULL', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @c = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='promotion' AND COLUMN_NAME='BranchID');
SET @sql = IF(@c > 0, 'ALTER TABLE `promotion` MODIFY COLUMN `BranchID` bigint(20) NULL DEFAULT NULL', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @c = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='activitylog' AND COLUMN_NAME='BranchID');
SET @sql = IF(@c > 0, 'ALTER TABLE `activitylog` MODIFY COLUMN `BranchID` bigint(20) NULL DEFAULT NULL', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @c = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='menuitem' AND COLUMN_NAME='BranchID');
SET @sql = IF(@c > 0, 'ALTER TABLE `menuitem` MODIFY COLUMN `BranchID` bigint(20) NULL DEFAULT NULL', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- 9. Bổ sung các bảng mới (Option, Chuyển/Gộp/Tách bàn, Chấm công Wi-Fi, Kho nguyên liệu, Dụng cụ, Thông báo)
CREATE TABLE IF NOT EXISTS `option_group` (
  `OptionGroupID` bigint(20) NOT NULL AUTO_INCREMENT,
  `RestaurantID` bigint(20) NOT NULL DEFAULT 1,
  `Name` varchar(150) NOT NULL,
  `SelectionType` enum('SINGLE','MULTIPLE') NOT NULL DEFAULT 'SINGLE',
  `IsRequired` tinyint(4) NOT NULL DEFAULT 0,
  `MinSelect` int(11) NOT NULL DEFAULT 0,
  `MaxSelect` int(11) NOT NULL DEFAULT 1,
  `IsActive` tinyint(4) NOT NULL DEFAULT 1,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`OptionGroupID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `option_value` (
  `OptionValueID` bigint(20) NOT NULL AUTO_INCREMENT,
  `OptionGroupID` bigint(20) NOT NULL,
  `Name` varchar(150) NOT NULL,
  `ExtraPrice` decimal(18,2) NOT NULL DEFAULT 0.00,
  `IsActive` tinyint(4) NOT NULL DEFAULT 1,
  `SortOrder` int(11) NOT NULL DEFAULT 0,
  PRIMARY KEY (`OptionValueID`),
  KEY `FK_OptionValue_Group` (`OptionGroupID`),
  CONSTRAINT `FK_OptionValue_Group` FOREIGN KEY (`OptionGroupID`) REFERENCES `option_group` (`OptionGroupID`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `menuitem_option_group` (
  `MenuItemID` bigint(20) NOT NULL,
  `OptionGroupID` bigint(20) NOT NULL,
  `SortOrder` int(11) NOT NULL DEFAULT 0,
  PRIMARY KEY (`MenuItemID`, `OptionGroupID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `orderline_option` (
  `OrderLineOptionID` bigint(20) NOT NULL AUTO_INCREMENT,
  `OrderLineID` bigint(20) NOT NULL,
  `OptionGroupID` bigint(20) DEFAULT NULL,
  `OptionValueID` bigint(20) DEFAULT NULL,
  `OptionGroupNameSnapshot` varchar(150) NOT NULL,
  `OptionValueNameSnapshot` varchar(150) NOT NULL,
  `ExtraPriceSnapshot` decimal(18,2) NOT NULL DEFAULT 0.00,
  PRIMARY KEY (`OrderLineOptionID`),
  KEY `FK_OLO_OrderLine` (`OrderLineID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `session_table` (
  `SessionTableID` bigint(20) NOT NULL AUTO_INCREMENT,
  `SessionID` bigint(20) NOT NULL,
  `TableID` bigint(20) NOT NULL,
  `RoleType` enum('PRIMARY','MERGED') NOT NULL DEFAULT 'PRIMARY',
  `JoinedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `ReleasedAt` datetime DEFAULT NULL,
  PRIMARY KEY (`SessionTableID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `table_transfer_history` (
  `TransferID` bigint(20) NOT NULL AUTO_INCREMENT,
  `SessionID` bigint(20) NOT NULL,
  `FromTableID` bigint(20) NOT NULL,
  `ToTableID` bigint(20) NOT NULL,
  `StaffID` bigint(20) NOT NULL,
  `Reason` varchar(500) DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`TransferID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `table_merge_history` (
  `MergeID` bigint(20) NOT NULL AUTO_INCREMENT,
  `TargetSessionID` bigint(20) NOT NULL,
  `SourceSessionID` bigint(20) NOT NULL,
  `SourceTableID` bigint(20) NOT NULL,
  `TargetTableID` bigint(20) NOT NULL,
  `StaffID` bigint(20) NOT NULL,
  `MovedOrderCount` int(11) NOT NULL DEFAULT 0,
  `Reason` varchar(500) DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`MergeID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `table_split_history` (
  `SplitID` bigint(20) NOT NULL AUTO_INCREMENT,
  `SourceSessionID` bigint(20) NOT NULL,
  `TargetSessionID` bigint(20) NOT NULL,
  `SourceTableID` bigint(20) NOT NULL,
  `TargetTableID` bigint(20) NOT NULL,
  `StaffID` bigint(20) NOT NULL,
  `MovedLineSummary` json DEFAULT NULL,
  `Reason` varchar(500) DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`SplitID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `restaurant_wifi_ip` (
  `WifiIPID` bigint(20) NOT NULL AUTO_INCREMENT,
  `RestaurantID` bigint(20) NOT NULL DEFAULT 1,
  `Label` varchar(150) NOT NULL,
  `IPAddress` varchar(45) NOT NULL,
  `IsActive` tinyint(4) NOT NULL DEFAULT 1,
  `CreatedBy` bigint(20) DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`WifiIPID`),
  UNIQUE KEY `UQ_WifiIP_Address` (`RestaurantID`, `IPAddress`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `attendance` (
  `AttendanceID` bigint(20) NOT NULL AUTO_INCREMENT,
  `StaffID` bigint(20) NOT NULL,
  `WorkDate` date NOT NULL,
  `CheckInTime` datetime NOT NULL,
  `CheckOutTime` datetime DEFAULT NULL,
  `TotalMinutes` int(11) NOT NULL DEFAULT 0,
  `CheckInIP` varchar(45) DEFAULT NULL,
  `CheckOutIP` varchar(45) DEFAULT NULL,
  `Status` enum('PENDING','CONFIRMED','REJECTED','NEEDS_ADJUSTMENT','ADJUSTED') NOT NULL DEFAULT 'PENDING',
  `Note` varchar(500) DEFAULT NULL,
  `ReviewedBy` bigint(20) DEFAULT NULL,
  `ReviewedAt` datetime DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`AttendanceID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `attendance_history` (
  `HistoryID` bigint(20) NOT NULL AUTO_INCREMENT,
  `AttendanceID` bigint(20) NOT NULL,
  `ChangedBy` bigint(20) NOT NULL,
  `Action` varchar(50) NOT NULL,
  `Reason` varchar(500) NOT NULL,
  `OldValue` json DEFAULT NULL,
  `NewValue` json DEFAULT NULL,
  `IPAddress` varchar(45) DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`HistoryID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `unit` (
  `UnitID` bigint(20) NOT NULL AUTO_INCREMENT,
  `Code` varchar(30) NOT NULL,
  `Name` varchar(100) NOT NULL,
  `BaseUnitCode` varchar(30) NOT NULL,
  `ConversionFactor` decimal(12,4) NOT NULL DEFAULT 1.0000,
  PRIMARY KEY (`UnitID`),
  UNIQUE KEY `UQ_Unit_Code` (`Code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `ingredient_category` (
  `IngredientCategoryID` bigint(20) NOT NULL AUTO_INCREMENT,
  `Name` varchar(150) NOT NULL,
  `Description` varchar(500) DEFAULT NULL,
  PRIMARY KEY (`IngredientCategoryID`),
  UNIQUE KEY `UQ_IngCat_Name` (`Name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `ingredient` (
  `IngredientID` bigint(20) NOT NULL AUTO_INCREMENT,
  `CategoryID` bigint(20) NOT NULL,
  `UnitID` bigint(20) NOT NULL,
  `Code` varchar(50) NOT NULL,
  `Name` varchar(255) NOT NULL,
  `ActualStock` decimal(12,3) NOT NULL DEFAULT 0.000,
  `ReservedStock` decimal(12,3) NOT NULL DEFAULT 0.000,
  `MinStock` decimal(12,3) NOT NULL DEFAULT 5.000,
  `CostPerUnit` decimal(18,2) NOT NULL DEFAULT 0.00,
  `ExpiryDate` date DEFAULT NULL,
  `IsActive` tinyint(4) NOT NULL DEFAULT 1,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`IngredientID`),
  UNIQUE KEY `UQ_Ingredient_Code` (`Code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `recipe` (
  `RecipeID` bigint(20) NOT NULL AUTO_INCREMENT,
  `MenuItemID` bigint(20) NOT NULL,
  `Note` varchar(500) DEFAULT NULL,
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`RecipeID`),
  UNIQUE KEY `UQ_Recipe_MenuItem` (`MenuItemID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `recipe_ingredient` (
  `RecipeIngredientID` bigint(20) NOT NULL AUTO_INCREMENT,
  `RecipeID` bigint(20) NOT NULL,
  `IngredientID` bigint(20) NOT NULL,
  `OptionValueID` bigint(20) DEFAULT NULL,
  `QuantityRequired` decimal(12,3) NOT NULL,
  `UnitID` bigint(20) NOT NULL,
  PRIMARY KEY (`RecipeIngredientID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `inventory_transaction` (
  `TransactionID` bigint(20) NOT NULL AUTO_INCREMENT,
  `IngredientID` bigint(20) NOT NULL,
  `TransactionType` enum('IMPORT','EXPORT','RESERVE','RELEASE_RESERVE','CONSUME','ADJUST') NOT NULL,
  `Quantity` decimal(12,3) NOT NULL,
  `BeforeActualStock` decimal(12,3) NOT NULL,
  `AfterActualStock` decimal(12,3) NOT NULL,
  `BeforeReservedStock` decimal(12,3) NOT NULL,
  `AfterReservedStock` decimal(12,3) NOT NULL,
  `ReferenceType` varchar(50) DEFAULT NULL,
  `ReferenceID` bigint(20) DEFAULT NULL,
  `StaffID` bigint(20) DEFAULT NULL,
  `Note` varchar(500) DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`TransactionID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `purchase_request` (
  `RequestID` bigint(20) NOT NULL AUTO_INCREMENT,
  `RequestCode` varchar(50) NOT NULL,
  `RequestedBy` bigint(20) NOT NULL,
  `Status` enum('PENDING','APPROVED','REJECTED','IMPORTING','COMPLETED') NOT NULL DEFAULT 'PENDING',
  `Reason` varchar(500) NOT NULL,
  `ReviewedBy` bigint(20) DEFAULT NULL,
  `ReviewedAt` datetime DEFAULT NULL,
  `ReviewNote` varchar(500) DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`RequestID`),
  UNIQUE KEY `UQ_PR_Code` (`RequestCode`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `purchase_request_detail` (
  `DetailID` bigint(20) NOT NULL AUTO_INCREMENT,
  `RequestID` bigint(20) NOT NULL,
  `IngredientID` bigint(20) NOT NULL,
  `CurrentStockSnapshot` decimal(12,3) NOT NULL DEFAULT 0.000,
  `RequestedQuantity` decimal(12,3) NOT NULL,
  `ApprovedQuantity` decimal(12,3) DEFAULT NULL,
  `UnitID` bigint(20) NOT NULL,
  `Note` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`DetailID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `stock_receipt` (
  `ReceiptID` bigint(20) NOT NULL AUTO_INCREMENT,
  `ReceiptCode` varchar(50) NOT NULL,
  `PurchaseRequestID` bigint(20) DEFAULT NULL,
  `CreatedBy` bigint(20) NOT NULL,
  `SupplierName` varchar(255) DEFAULT NULL,
  `TotalCost` decimal(18,2) NOT NULL DEFAULT 0.00,
  `Note` varchar(500) DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`ReceiptID`),
  UNIQUE KEY `UQ_SR_Code` (`ReceiptCode`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `stock_receipt_detail` (
  `DetailID` bigint(20) NOT NULL AUTO_INCREMENT,
  `ReceiptID` bigint(20) NOT NULL,
  `IngredientID` bigint(20) NOT NULL,
  `Quantity` decimal(12,3) NOT NULL,
  `UnitCost` decimal(18,2) NOT NULL DEFAULT 0.00,
  `ExpiryDate` date DEFAULT NULL,
  PRIMARY KEY (`DetailID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `asset_category` (
  `AssetCategoryID` bigint(20) NOT NULL AUTO_INCREMENT,
  `GroupType` enum('SERVICE','KITCHEN','EQUIPMENT') NOT NULL,
  `Name` varchar(150) NOT NULL,
  `Description` varchar(500) DEFAULT NULL,
  PRIMARY KEY (`AssetCategoryID`),
  UNIQUE KEY `UQ_AssetCat_Name` (`Name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `restaurant_asset` (
  `AssetID` bigint(20) NOT NULL AUTO_INCREMENT,
  `CategoryID` bigint(20) NOT NULL,
  `AssetCode` varchar(50) NOT NULL,
  `Name` varchar(255) NOT NULL,
  `Unit` varchar(50) NOT NULL DEFAULT 'Cái',
  `TotalQuantity` int(11) NOT NULL DEFAULT 0,
  `AvailableQuantity` int(11) NOT NULL DEFAULT 0,
  `BrokenQuantity` int(11) NOT NULL DEFAULT 0,
  `Status` enum('GOOD','MAINTENANCE','DAMAGED','DISPOSED') NOT NULL DEFAULT 'GOOD',
  `PurchaseDate` date DEFAULT NULL,
  `UnitValue` decimal(18,2) NOT NULL DEFAULT 0.00,
  `LocationAreaID` bigint(20) DEFAULT NULL,
  `Note` varchar(500) DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`AssetID`),
  UNIQUE KEY `UQ_Asset_Code` (`AssetCode`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `asset_transaction` (
  `AssetTxID` bigint(20) NOT NULL AUTO_INCREMENT,
  `AssetID` bigint(20) NOT NULL,
  `TxType` enum('IMPORT','ALLOCATE','RETURN','DAMAGE','LOST','AUDIT_ADJUST') NOT NULL,
  `Quantity` int(11) NOT NULL,
  `StaffID` bigint(20) NOT NULL,
  `LocationNote` varchar(255) DEFAULT NULL,
  `Note` varchar(500) DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`AssetTxID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `asset_maintenance` (
  `MaintenanceID` bigint(20) NOT NULL AUTO_INCREMENT,
  `AssetID` bigint(20) NOT NULL,
  `Quantity` int(11) NOT NULL DEFAULT 1,
  `IssueDescription` varchar(500) NOT NULL,
  `Cost` decimal(18,2) NOT NULL DEFAULT 0.00,
  `Status` enum('OPEN','IN_PROGRESS','COMPLETED') NOT NULL DEFAULT 'OPEN',
  `ReportedBy` bigint(20) NOT NULL,
  `CompletedAt` datetime DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`MaintenanceID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `notification` (
  `NotificationID` bigint(20) NOT NULL AUTO_INCREMENT,
  `TargetRole` varchar(30) DEFAULT NULL,
  `TargetStaffID` bigint(20) DEFAULT NULL,
  `Type` varchar(50) NOT NULL,
  `Title` varchar(255) NOT NULL,
  `Message` varchar(500) NOT NULL,
  `ReferenceType` varchar(50) DEFAULT NULL,
  `ReferenceID` bigint(20) DEFAULT NULL,
  `IsRead` tinyint(4) NOT NULL DEFAULT 0,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`NotificationID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;


-- =============================================================================
-- BỔ SUNG DỮ LIỆU MẪU AN TOÀN (INSERT IGNORE)
-- =============================================================================
-- =============================================================================
-- HỆ THỐNG QUẢN LÝ NHÀ HÀNG LẨU NƯỚNG BBQ HUY BẢO (MÔ HÌNH 1 NHÀ HÀNG)
-- File: database_seed.sql
-- Mô tả: Dữ liệu mẫu phong phú cho toàn bộ các phân hệ (an toàn, không ghi đè dữ liệu cũ)
-- Mật khẩu mặc định các tài khoản mẫu: 123456
-- =============================================================================

SET NAMES utf8mb4;

-- 1. Nhà hàng trung tâm
INSERT IGNORE INTO `restaurant` (`RestaurantID`, `Name`, `Description`, `Address`, `Phone`, `TaxCode`, `BussinessStartHour`, `VATRate`, `ServiceFeeRate`, `Status`)
VALUES (1, 'BBQ HUY BẢO', 'Chuỗi nhà hàng lẩu nướng BBQ & Hải sản tươi sống', '123 Trần Hưng Đạo, Quận 1, TP.HCM', '0901234567', '0312345678', '10:00:00', 8.00, 5.00, 1);

-- 2. Vai trò (4 vai trò nội bộ)
INSERT IGNORE INTO `role` (`RoleCode`, `RoleName`, `Description`, `IsActive`) VALUES
('RestaurantAdmin', 'Quản lý nhà hàng', 'Toàn quyền cấu hình nhà hàng, khu vực/phòng/bàn, thực đơn, kho, chấm công và báo cáo', 1),
('Waiter', 'Nhân viên phục vụ', 'Quản lý sơ đồ bàn, mở/đóng bàn, nhận đơn, chuyển/gộp/tách bàn, chấm công', 1),
('Cashier', 'Thu ngân', 'Xem phiên bàn, tính tiền, áp khuyến mãi, thanh toán và xuất hóa đơn', 1),
('Kitchen', 'Nhân viên bếp', 'Nhận đơn chế biến, cập nhật trạng thái món, theo dõi và yêu cầu nhập nguyên liệu', 1);

-- 3. Nhân sự mẫu (mật khẩu: 123456)
INSERT INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Nguyễn Quản Lý', '0988888888', 'admin@bbqhuybao.vn', 'admin1', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'RestaurantAdmin'
  AND NOT EXISTS (SELECT 1 FROM `staff` WHERE `Username` = 'admin1');

INSERT INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Hoàng Phục Vụ 1', '0988888884', 'pv1@bbqhuybao.vn', 'waiter1', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Waiter'
  AND NOT EXISTS (SELECT 1 FROM `staff` WHERE `Username` = 'waiter1');

INSERT INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Trần Phục Vụ 2', '0988888885', 'pv2@bbqhuybao.vn', 'waiter2', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Waiter'
  AND NOT EXISTS (SELECT 1 FROM `staff` WHERE `Username` = 'waiter2');

INSERT INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Phạm Thu Ngân 1', '0988888883', 'tn1@bbqhuybao.vn', 'cashier1', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Cashier'
  AND NOT EXISTS (SELECT 1 FROM `staff` WHERE `Username` = 'cashier1');

INSERT INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Lê Bếp Trưởng', '0988888886', 'bep1@bbqhuybao.vn', 'kitchen1', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Kitchen'
  AND NOT EXISTS (SELECT 1 FROM `staff` WHERE `Username` = 'kitchen1');

-- 4. IP Wi-Fi chấm công hợp lệ mẫu
INSERT IGNORE INTO `restaurant_wifi_ip` (`RestaurantID`, `Label`, `IPAddress`, `IsActive`) VALUES
(1, 'Localhost Phát triển (IPv4)', '127.0.0.1', 1),
(1, 'Localhost Phát triển (IPv6)', '::1', 1),
(1, 'Modem Wi-Fi Chính Tầng 1', '113.161.72.100', 1);

-- 5. Khu vực, Phòng & Bàn
INSERT INTO `area` (`RestaurantID`, `Name`, `Description`, `AreaType`, `IsActive`)
SELECT 1, 'Khu vực thường', 'Khu vực sảnh chính phục vụ lẩu nướng tiêu chuẩn', 'NORMAL', 1 WHERE NOT EXISTS (SELECT 1 FROM `area` WHERE `Name` = 'Khu vực thường');
INSERT INTO `area` (`RestaurantID`, `Name`, `Description`, `AreaType`, `IsActive`)
SELECT 1, 'Khu VIP', 'Khu vực phòng riêng yên tĩnh có máy lạnh', 'VIP', 1 WHERE NOT EXISTS (SELECT 1 FROM `area` WHERE `Name` = 'Khu VIP');
INSERT INTO `area` (`RestaurantID`, `Name`, `Description`, `AreaType`, `IsActive`)
SELECT 1, 'Sân Vườn', 'Khu vực ngoài trời thoáng mát', 'OUTDOOR', 1 WHERE NOT EXISTS (SELECT 1 FROM `area` WHERE `Name` IN ('Sân Vườn', 'Khu sân vườn'));

INSERT IGNORE INTO `room` (`AreaID`, `Name`, `Description`, `Capacity`, `IsActive`)
SELECT AreaID, 'Phòng VIP 01', 'Phòng riêng máy lạnh, sức chứa 12 khách', 12, 1 FROM `area` WHERE Name = 'Khu VIP' LIMIT 1;

INSERT IGNORE INTO `room` (`AreaID`, `Name`, `Description`, `Capacity`, `IsActive`)
SELECT AreaID, 'Phòng VIP 02', 'Phòng tiệc gia đình, sức chứa 16 khách', 16, 1 FROM `area` WHERE Name = 'Khu VIP' LIMIT 1;

INSERT IGNORE INTO `table` (`AreaID`, `RoomID`, `Name`, `Capacity`, `QRCode`, `TableStatus`, `IsActive`)
SELECT a.AreaID, NULL, 'Bàn 01', 4, 'table_qr_01', 0, 1 FROM `area` a WHERE a.Name = 'Khu vực thường' LIMIT 1;
INSERT IGNORE INTO `table` (`AreaID`, `RoomID`, `Name`, `Capacity`, `QRCode`, `TableStatus`, `IsActive`)
SELECT a.AreaID, NULL, 'Bàn 02', 4, 'table_qr_02', 0, 1 FROM `area` a WHERE a.Name = 'Khu vực thường' LIMIT 1;
INSERT IGNORE INTO `table` (`AreaID`, `RoomID`, `Name`, `Capacity`, `QRCode`, `TableStatus`, `IsActive`)
SELECT a.AreaID, NULL, 'Bàn 03', 6, 'table_qr_03', 0, 1 FROM `area` a WHERE a.Name = 'Khu vực thường' LIMIT 1;
INSERT IGNORE INTO `table` (`AreaID`, `RoomID`, `Name`, `Capacity`, `QRCode`, `TableStatus`, `IsActive`)
SELECT a.AreaID, r.RoomID, 'Bàn VIP 01', 8, 'table_qr_vip01', 0, 1
FROM `area` a INNER JOIN `room` r ON r.AreaID = a.AreaID AND r.Name = 'Phòng VIP 01' LIMIT 1;
INSERT IGNORE INTO `table` (`AreaID`, `RoomID`, `Name`, `Capacity`, `QRCode`, `TableStatus`, `IsActive`)
SELECT a.AreaID, NULL, 'Bàn Sân Vườn 01', 6, 'table_qr_sv01', 0, 1 FROM `area` a WHERE a.Name = 'Khu sân vườn' LIMIT 1;

-- 6. Nhóm tùy chọn & Biến thể món ăn (Size, Mức cay, Topping, Đồ ăn kèm)
INSERT IGNORE INTO `option_group` (`OptionGroupID`, `RestaurantID`, `Name`, `SelectionType`, `IsRequired`, `MinSelect`, `MaxSelect`, `IsActive`) VALUES
(1, 1, 'Size', 'SINGLE', 1, 1, 1, 1),
(2, 1, 'Mức độ cay', 'SINGLE', 0, 0, 1, 1),
(3, 1, 'Topping thêm', 'MULTIPLE', 0, 0, 3, 1),
(4, 1, 'Đồ ăn kèm', 'MULTIPLE', 0, 0, 3, 1);

INSERT IGNORE INTO `option_value` (`OptionValueID`, `OptionGroupID`, `Name`, `ExtraPrice`, `IsActive`, `SortOrder`) VALUES
(1, 1, 'Size S (Tiêu chuẩn)', 0.00, 1, 1),
(2, 1, 'Size M (Vừa)', 30000.00, 1, 2),
(3, 1, 'Size L (Lớn)', 60000.00, 1, 3),
(4, 2, 'Không cay', 0.00, 1, 1),
(5, 2, 'Cay ít', 0.00, 1, 2),
(6, 2, 'Cay vừa', 0.00, 1, 3),
(7, 2, 'Cay nhiều', 0.00, 1, 4),
(8, 3, 'Phô mai kéo sợi', 15000.00, 1, 1),
(9, 3, 'Trứng gà tươi', 10000.00, 1, 2),
(10, 3, 'Nấm kim châm thêm', 12000.00, 1, 3),
(11, 4, 'Kim chi cải thảo', 0.00, 1, 1),
(12, 4, 'Rau cuốn tổng hợp', 0.00, 1, 2),
(13, 4, 'Khoai tây chiên', 15000.00, 1, 3);

-- Gán các nhóm tùy chọn vào các món nướng/lẩu hiện có (nếu có)
INSERT IGNORE INTO `menuitem_option_group` (`MenuItemID`, `OptionGroupID`, `SortOrder`)
SELECT m.MenuItemID, og.OptionGroupID, og.OptionGroupID
FROM `menuitem` m
CROSS JOIN `option_group` og
WHERE m.IsWeightBased = 0 AND m.IsActive = 1 AND m.CategoryID IN (SELECT CategoryID FROM `category` WHERE Name LIKE '%Thịt%' OR Name LIKE '%Hải sản%' OR Name LIKE '%Lẩu%');

-- 7. Đơn vị tính, Danh mục nguyên liệu & Kho nguyên liệu
INSERT IGNORE INTO `unit` (`UnitID`, `Code`, `Name`, `BaseUnitCode`, `ConversionFactor`) VALUES
(1, 'g', 'Gram', 'g', 1.0000),
(2, 'kg', 'Kilogram', 'g', 1000.0000),
(3, 'ml', 'Mililít', 'ml', 1.0000),
(4, 'l', 'Lít', 'ml', 1000.0000),
(5, 'phan', 'Phần', 'phan', 1.0000),
(6, 'lon', 'Lon/Chai', 'lon', 1.0000);

INSERT IGNORE INTO `ingredient_category` (`IngredientCategoryID`, `Name`, `Description`) VALUES
(1, 'Thịt tươi sống', 'Thịt bò Mỹ, thịt heo nhập khẩu'),
(2, 'Hải sản', 'Tôm, mực, bạch tuộc, cá hồi, hàu'),
(3, 'Rau & Nấm', 'Rau cuốn, nấm kim châm, rau ăn lẩu'),
(4, 'Gia vị & Nước sốt', 'Nước lẩu Thái, sốt ướp BBQ, phô mai'),
(5, 'Đồ uống đóng lon', 'Nước ngọt, bia các loại');

INSERT IGNORE INTO `ingredient` (`IngredientID`, `CategoryID`, `UnitID`, `Code`, `Name`, `ActualStock`, `ReservedStock`, `MinStock`, `CostPerUnit`, `ExpiryDate`, `IsActive`) VALUES
(1, 1, 1, 'NL-BO-BACI', 'Thịt ba chỉ bò Mỹ', 15000.000, 0.000, 3000.000, 280.00, DATE_ADD(CURDATE(), INTERVAL 14 DAY), 1),
(2, 2, 1, 'NL-HS-TOM', 'Tôm càng xanh tươi', 8000.000, 0.000, 2000.000, 350.00, DATE_ADD(CURDATE(), INTERVAL 5 DAY), 1),
(3, 2, 1, 'NL-HS-MUC', 'Mực lá đại dương', 7500.000, 0.000, 1500.000, 320.00, DATE_ADD(CURDATE(), INTERVAL 5 DAY), 1),
(4, 3, 1, 'NL-RAU-CUON', 'Rau cuốn & xà lách', 10000.000, 0.000, 2000.000, 45.00, DATE_ADD(CURDATE(), INTERVAL 3 DAY), 1),
(5, 3, 1, 'NL-NAM-KC', 'Nấm kim châm Hàn Quốc', 6000.000, 0.000, 1000.000, 80.00, DATE_ADD(CURDATE(), INTERVAL 7 DAY), 1),
(6, 4, 3, 'NL-SOT-BBQ', 'Nước sốt BBQ đặc biệt', 12000.000, 0.000, 2000.000, 120.00, DATE_ADD(CURDATE(), INTERVAL 60 DAY), 1),
(7, 4, 3, 'NL-LAU-THAI', 'Nước cốt lẩu Thái Tomyum', 20000.000, 0.000, 4000.000, 95.00, DATE_ADD(CURDATE(), INTERVAL 30 DAY), 1),
(8, 4, 1, 'NL-PHOMAI', 'Phô mai Mozzarella', 4000.000, 0.000, 800.000, 260.00, DATE_ADD(CURDATE(), INTERVAL 21 DAY), 1);

-- 8. Dụng cụ & Tài sản nhà hàng (Tách biệt với nguyên liệu)
INSERT IGNORE INTO `asset_category` (`AssetCategoryID`, `GroupType`, `Name`, `Description`) VALUES
(1, 'SERVICE', 'Dụng cụ bàn ăn', 'Bát, đĩa, đũa, ly, kẹp gắp phục vụ khách'),
(2, 'KITCHEN', 'Dụng cụ bếp', 'Nồi lẩu, chảo, dao thớt, khay inox, hộp bảo quản'),
(3, 'EQUIPMENT', 'Thiết bị điện & POS', 'Bếp từ âm bàn, máy hút khói, tủ đông, máy POS, máy in');

INSERT IGNORE INTO `restaurant_asset` (`AssetID`, `CategoryID`, `AssetCode`, `Name`, `Unit`, `TotalQuantity`, `AvailableQuantity`, `BrokenQuantity`, `Status`, `PurchaseDate`, `UnitValue`) VALUES
(1, 1, 'DC-DIA-01', 'Đĩa sứ trắng BBQ 25cm', 'Cái', 120, 116, 4, 'GOOD', '2026-08-20', 45000.00),
(2, 1, 'DC-KEP-01', 'Kẹp gắp inox nướng thịt', 'Cái', 60, 58, 2, 'GOOD', '2026-08-20', 35000.00),
(3, 2, 'DC-NOI-01', 'Nồi lẩu 2 ngăn inox', 'Cái', 30, 29, 1, 'GOOD', '2026-08-20', 320000.00),
(4, 3, 'TB-BEP-01', 'Bếp từ âm bàn công suất lớn', 'Chiếc', 20, 19, 1, 'GOOD', '2026-08-20', 2500000.00),
(5, 3, 'TB-IN-01', 'Máy in nhiệt phiếu bếp Xprinter', 'Chiếc', 3, 3, 0, 'GOOD', '2026-08-20', 1800000.00);


-- =============================================================================
-- CHUYỂN ĐỔI & CHUẨN HÓA TOÀN BỘ DỮ LIỆU CŨ SANG MÔ HÌNH 1 NHÀ HÀNG (BBQ HUY BẢO)
-- File: 006_cleanup_legacy_branch_data.sql
-- =============================================================================

SET NAMES utf8mb4;

-- 1. Chuẩn hóa thông tin nhà hàng duy nhất
UPDATE `restaurant`
SET `Name` = 'BBQ HUY BẢO',
    `Description` = 'Nhà hàng Lẩu & Nướng BBQ HUY BẢO — Phục vụ nhiều khu vực, phòng VIP và gọi món QR tại bàn',
    `Status` = 1
WHERE `RestaurantID` = 1;

-- 2. Chuẩn hóa khu vực (Area) & Phòng (Room)
SET @db = DATABASE();
SET @c = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='area' AND COLUMN_NAME='IsActive');
SET @sql = IF(@c = 0, 'ALTER TABLE `area` ADD COLUMN `IsActive` tinyint(4) NOT NULL DEFAULT 1', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @c = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='recipe' AND COLUMN_NAME='IsActive');
SET @sql = IF(@c = 0, 'ALTER TABLE `recipe` ADD COLUMN `IsActive` tinyint(4) NOT NULL DEFAULT 1', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

UPDATE `area`
SET `RestaurantID` = 1,
    `AreaType` = CASE
      WHEN LOWER(`Name`) LIKE '%vip%' THEN 'VIP'
      WHEN LOWER(`Name`) LIKE '%vườn%' OR LOWER(`Name`) LIKE '%ngoài trời%' THEN 'OUTDOOR'
      ELSE 'NORMAL'
    END,
    `IsActive` = 1;

-- Tạo Phòng VIP 01 nếu có khu VIP mà chưa có phòng
INSERT IGNORE INTO `room` (`AreaID`, `Name`, `Description`, `Capacity`, `IsActive`)
SELECT a.AreaID, 'Phòng VIP 01', 'Phòng VIP riêng tư máy lạnh', 12, 1
FROM `area` a
WHERE LOWER(a.Name) LIKE '%vip%'
  AND NOT EXISTS (SELECT 1 FROM `room` r WHERE r.AreaID = a.AreaID AND r.Name = 'Phòng VIP 01')
LIMIT 1;

-- Gắn các bàn VIP vào Phòng VIP 01 nếu chưa có RoomID
UPDATE `table` t
INNER JOIN `room` r ON r.Name = 'Phòng VIP 01'
SET t.`RoomID` = r.`RoomID`
WHERE t.`RoomID` IS NULL AND LOWER(t.`Name`) LIKE '%vip%';

-- 3. Chuẩn hóa nhân viên (bỏ tên chi nhánh Q1/Q3, đưa hết về RestaurantID = 1)
UPDATE `staff` SET `RestaurantID` = 1;

UPDATE `staff`
SET `FullName` = TRIM(REPLACE(REPLACE(REPLACE(REPLACE(`FullName`, ' Q1', ''), ' Q3', ''), ' Chi nhánh 1', ''), ' Chi nhánh 2', ''))
WHERE `FullName` LIKE '%Q1%' OR `FullName` LIKE '%Q3%' OR `FullName` LIKE '%Chi nhánh%';

-- Đảm bảo tài khoản kitchen1 (Bếp) tồn tại
INSERT IGNORE INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Đầu Bếp Chính', '0901000004', 'kitchen@bbqhuybao.vn', 'kitchen1', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Kitchen'
LIMIT 1;

-- 4. Chuẩn hóa Thực đơn (MenuItem) & Gắn biến thể (OptionGroup)
UPDATE `menuitem`
SET `RestaurantID` = 1,
    `IsAvailable` = CASE WHEN `StockQuantity` IS NOT NULL AND `StockQuantity` <= 0 THEN 0 ELSE 1 END
WHERE `IsActive` = 1;

-- Gắn nhóm tùy chọn (Size, Mức độ cay, Topping, Đồ ăn kèm) cho tất cả món Thịt / Hải sản / Lẩu chưa gắn
INSERT IGNORE INTO `menuitem_option_group` (`MenuItemID`, `OptionGroupID`, `SortOrder`)
SELECT m.MenuItemID, og.OptionGroupID, og.OptionGroupID
FROM `menuitem` m
INNER JOIN `category` c ON m.CategoryID = c.CategoryID
CROSS JOIN `option_group` og
WHERE og.OptionGroupID IN (1, 2, 3, 4)
  AND (
    LOWER(c.Name) LIKE '%thịt%' OR
    LOWER(c.Name) LIKE '%nướng%' OR
    LOWER(c.Name) LIKE '%hải sản%' OR
    LOWER(c.Name) LIKE '%lẩu%'
  );

-- 5. Tạo công thức định lượng (Recipe) mẫu cho các món thịt bò / hải sản nếu chưa có
INSERT IGNORE INTO `recipe` (`MenuItemID`, `Note`, `IsActive`)
SELECT m.MenuItemID, CONCAT('Định lượng chuẩn cho món ', m.Name), 1
FROM `menuitem` m
WHERE LOWER(m.Name) LIKE '%ba chỉ bò%' OR LOWER(m.Name) LIKE '%gầu bò%' OR LOWER(m.Name) LIKE '%bạch tuộc%' OR LOWER(m.Name) LIKE '%lẩu%';

INSERT IGNORE INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`)
SELECT r.RecipeID, i.IngredientID, NULL, 0.200, i.UnitID
FROM `recipe` r
INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID
INNER JOIN `ingredient` i ON i.Code = 'NL_BO_MY'
WHERE (LOWER(m.Name) LIKE '%ba chỉ bò%' OR LOWER(m.Name) LIKE '%gầu bò%')
  AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID);

INSERT IGNORE INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`)
SELECT r.RecipeID, i.IngredientID, NULL, 0.250, i.UnitID
FROM `recipe` r
INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID
INNER JOIN `ingredient` i ON i.Code = 'NL_HAI_SAN'
WHERE LOWER(m.Name) LIKE '%bạch tuộc%'
  AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID);

-- 6. Chuẩn hóa Khuyến mãi (bỏ từ khóa chi nhánh/toàn chuỗi)
UPDATE `promotion`
SET `RestaurantID` = 1,
    `Description` = TRIM(REPLACE(REPLACE(`Description`, 'toàn chuỗi', 'toàn nhà hàng'), 'chi nhánh', 'nhà hàng'))
WHERE `Description` IS NOT NULL;

-- 7. Chuẩn hóa ActivityLog
UPDATE `activitylog` SET `RestaurantID` = 1;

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

INSERT INTO `work_shift` (`Code`, `Name`, `StartTime`, `EndTime`, `RoleScope`, `Description`, `IsActive`) VALUES
('CA_BEP_TOI', 'Ca Bếp Chuẩn Bị & Cao Điểm (16:00 - 23:00)', '16:00:00', '23:00:00', 'Kitchen', 'Đến sớm 1h sơ chế thịt, nấu nước lẩu trước giờ mở cửa 17:00 và đóng bếp lúc 23:00', 1),
('CA_BEP_PT', 'Ca Phụ Bếp Cao Điểm (17:30 - 22:30)', '17:30:00', '22:30:00', 'Kitchen', 'Tăng cường cắt thái, lên khay thịt/rau và vệ sinh bếp khung giờ vàng', 1),
('CA_PV_TOI', 'Ca Phục Vụ / Thu Ngân Tối (16:30 - 22:30)', '16:30:00', '22:30:00', 'Service', 'Setup bàn, vỉ nướng, quỹ đầu ca trước 17:00 và phục vụ cao điểm tối', 1),
('CA_PV_KHUYA', 'Ca Phục Vụ / Thu Ngân Khuya (22:00 - 01:00)', '22:00:00', '01:00:00', 'Service', 'Giao ca 22:00, phục vụ bàn ăn khuya sau khi đóng bếp, chốt Z-report & đóng quán 01:00', 1),
('CA_FULL_TOI', 'Ca Full-time Tối – Đóng Quán (17:00 - 01:00)', '17:00:00', '01:00:00', 'Service', 'Làm trọn 8 tiếng từ lúc mở cửa 17:00 tới khi đóng quán 01:00 sáng', 1)
ON DUPLICATE KEY UPDATE
  `Name` = VALUES(`Name`),
  `StartTime` = VALUES(`StartTime`),
  `EndTime` = VALUES(`EndTime`),
  `RoleScope` = VALUES(`RoleScope`),
  `Description` = VALUES(`Description`),
  `IsActive` = 1;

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

-- =============================================================================
-- PHÂN CHIA LẠI 6 DANH MỤC THỰC ĐƠN & BỔ SUNG MÓN / COMBO ƯU ĐÃI HẤP DẪN
-- File: 008_restructure_menu_categories_and_combos.sql
-- =============================================================================

SET NAMES utf8mb4;
SET @db = DATABASE();

-- 0. Đảm bảo bảng category có cột IsActive
SET @c = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='category' AND COLUMN_NAME='IsActive');
SET @sql = IF(@c = 0, 'ALTER TABLE `category` ADD COLUMN `IsActive` tinyint(4) NOT NULL DEFAULT 1', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- 1. Đổi tên danh mục "Thịt nướng" -> "Đồ nướng" (nếu tồn tại)
UPDATE `category`
SET `Name` = 'Đồ nướng',
    `Description` = 'Các món thịt bò Mỹ/Úc, thịt heo và hải sản nướng than hoa / đá nóng'
WHERE `Name` IN ('Thịt nướng', 'Đồ nướng') AND `RestaurantID` = 1;

-- 2. Đảm bảo có đủ 6 danh mục chuẩn
INSERT INTO `category` (`RestaurantID`, `Name`, `Description`, `IsActive`)
SELECT 1, 'Đồ nướng', 'Các món thịt bò, thịt heo và hải sản nướng đặc biệt', 1
WHERE NOT EXISTS (SELECT 1 FROM `category` WHERE `Name` = 'Đồ nướng');

INSERT INTO `category` (`RestaurantID`, `Name`, `Description`, `IsActive`)
SELECT 1, 'Lẩu', 'Các loại nồi lẩu đậm đà hương vị Thái, Nấm, Kim Chi', 1
WHERE NOT EXISTS (SELECT 1 FROM `category` WHERE `Name` = 'Lẩu');

INSERT INTO `category` (`RestaurantID`, `Name`, `Description`, `IsActive`)
SELECT 1, 'Đồ ăn kèm lẩu thêm', 'Rau, nấm, mì, đậu hũ và topping nhúng lẩu gọi thêm', 1
WHERE NOT EXISTS (SELECT 1 FROM `category` WHERE `Name` = 'Đồ ăn kèm lẩu thêm');

INSERT INTO `category` (`RestaurantID`, `Name`, `Description`, `IsActive`)
SELECT 1, 'Món ăn chế biến sẵn', 'Cơm trộn, miến xào, khai vị nóng giòn phục vụ ngay', 1
WHERE NOT EXISTS (SELECT 1 FROM `category` WHERE `Name` = 'Món ăn chế biến sẵn');

UPDATE `category`
SET `Name` = 'Nước uống',
    `Description` = 'Nước ngọt, bia lạnh, trà trái cây và nước ép giải nhiệt'
WHERE `Name` IN ('Đồ uống', 'Đồ uống & Giải khát', 'Nước uống') AND `RestaurantID` = 1;

INSERT INTO `category` (`RestaurantID`, `Name`, `Description`, `IsActive`)
SELECT 1, 'Nước uống', 'Nước ngọt, bia lạnh, trà trái cây và nước ép giải nhiệt', 1
WHERE NOT EXISTS (SELECT 1 FROM `category` WHERE `Name` = 'Nước uống');

INSERT INTO `category` (`RestaurantID`, `Name`, `Description`, `IsActive`)
SELECT 1, 'Combo ưu đãi', 'Các set combo lẩu nướng tiết kiệm cho nhóm bạn và gia đình', 1
WHERE NOT EXISTS (SELECT 1 FROM `category` WHERE `Name` = 'Combo ưu đãi');

-- 3. Lấy ID của 6 danh mục
SET @cat_nuong = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Đồ nướng' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_lau = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Lẩu' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_kem_lau = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Đồ ăn kèm lẩu thêm' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_che_bien = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Món ăn chế biến sẵn' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_nuoc = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Nước uống' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_combo = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Combo ưu đãi' ORDER BY `CategoryID` ASC LIMIT 1);

-- 4. Điều chuyển các món cũ vào đúng 6 danh mục
-- Hải sản nướng -> Đồ nướng
UPDATE `menuitem` m
INNER JOIN `category` c ON m.CategoryID = c.CategoryID
SET m.CategoryID = @cat_nuong
WHERE c.Name LIKE '%Hải sản%';

-- Món có chữ "Lẩu" -> Lẩu
UPDATE `menuitem`
SET `CategoryID` = @cat_lau
WHERE LOWER(`Name`) LIKE '%lẩu%' AND `CategoryID` != @cat_combo;

-- Món có chữ "Combo" -> Combo ưu đãi
UPDATE `menuitem`
SET `CategoryID` = @cat_combo
WHERE LOWER(`Name`) LIKE '%combo%';

-- Món nước -> Nước uống
UPDATE `menuitem`
SET `CategoryID` = @cat_nuoc
WHERE LOWER(`Name`) LIKE '%coca%' OR LOWER(`Name`) LIKE '%pepsi%' OR LOWER(`Name`) LIKE '%bia%'
   OR LOWER(`Name`) LIKE '%trà%' OR LOWER(`Name`) LIKE '%nước%' OR LOWER(`Name`) LIKE '%soda%'
   OR LOWER(`Name`) LIKE '%sprite%' OR LOWER(`Name`) LIKE '%7up%';

-- Món ăn sẵn (cơm, miến, salad, khoai tây, kim chi, tokbokki) -> Món ăn chế biến sẵn
UPDATE `menuitem`
SET `CategoryID` = @cat_che_bien
WHERE LOWER(`Name`) LIKE '%cơm%' OR LOWER(`Name`) LIKE '%miến%' OR LOWER(`Name`) LIKE '%salad%'
   OR LOWER(`Name`) LIKE '%khoai tây%' OR LOWER(`Name`) LIKE '%tokbokki%' OR LOWER(`Name`) LIKE '%chân gà%';

-- 5. Bổ sung thêm món hấp dẫn cho từng danh mục (chỉ thêm nếu chưa có tên trùng)
-- Lẩu
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_lau, 'Lẩu Thái Tomyum Hải Sản Chua Cay', 'Nồi', 'Nước dùng Tomyum đậm đà kèm tôm sú, mực tươi, nghêu và bò Mỹ', 320000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_lau, 'Lẩu Nấm Thảo Mộc Bò Mỹ', 'Nồi', 'Nước hầm xương thanh ngọt kết hợp 5 loại nấm quý và ba chỉ bò Mỹ', 310000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Lẩu Nấm Thảo Mộc Bò Mỹ');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_lau, 'Lẩu Kim Chi Bò Ba Chỉ Cay Nồng', 'Nồi', 'Chuẩn vị Hàn Quốc với kim chi lâu năm, đậu hũ non và thịt bò Mỹ', 295000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Lẩu Kim Chi Bò Ba Chỉ Cay Nồng');

-- Đồ ăn kèm lẩu thêm
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_lau, 'Đĩa Nấm Tổng Hợp Nhúng Lẩu', 'Đĩa', 'Nấm kim châm, nấm đùi gà, nấm bào ngư và nấm hương tươi', 55000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Đĩa Nấm Tổng Hợp Nhúng Lẩu');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_lau, 'Rau Xanh & Cải Thảo Nhúng Lẩu', 'Đĩa', 'Cải thảo, cải ngọt, rau muống và ngò gai sạch tươi', 35000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Rau Xanh & Cải Thảo Nhúng Lẩu');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_lau, 'Mì Udon Nhật & Bún Tươi', 'Phần', 'Sợi mì Udon dai ngon chuyên dụng ăn kèm nước lẩu', 25000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Mì Udon Nhật & Bún Tươi');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_lau, 'Đậu Hũ Non & Váng Đậu Chiên Giòn', 'Đĩa', 'Combo đậu hũ non mềm mịn và váng đậu cuộn giòn', 40000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Đậu Hũ Non & Váng Đậu Chiên Giòn');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_lau, 'Bò Viên Gân & Xúc Xích Phô Mai', 'Đĩa', 'Topping viên thả lẩu dai giòn tan chảy phô mai', 65000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Bò Viên Gân & Xúc Xích Phô Mai');

-- Món ăn chế biến sẵn
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_che_bien, 'Cơm Trộn Thố Đá Bò Bằm Hàn Quốc', 'Thố', 'Cơm dẻo nóng giòn đáy thố cùng bò bằm, trứng lòng đào và sốt Gochujang', 85000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Cơm Trộn Thố Đá Bò Bằm Hàn Quốc');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_che_bien, 'Miến Xào Bò Nấm Hương Kiểu Hàn', 'Đĩa', 'Miến khoai lang xào thơm nức với thịt bò thái sợi và rau củ', 95000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Miến Xào Bò Nấm Hương Kiểu Hàn');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_che_bien, 'Khoai Tây Chiên Lắc Phô Mai Tuyết', 'Đĩa', 'Khoai tây chiên giòn rụm phủ bột phô mai mặn ngọt béo ngậy', 49000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Khoai Tây Chiên Lắc Phô Mai Tuyết');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_che_bien, 'Salad Cá Ngừ Trộn Dầu Giấm Mè', 'Đĩa', 'Rau xà lách giòn mát trộn cá ngừ đại dương và sốt mè rang', 69000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Salad Cá Ngừ Trộn Dầu Giấm Mè');

-- Combo ưu đãi (tên hấp dẫn)
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_combo, 'Combo Nướng Ngập Tràn (2–3 Người)', 'Set', 'Ba chỉ bò Mỹ cuộn nấm, dẻ sườn bò Galbi, lòng non sốt cay, kim chi & rau cuốn', 499000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Combo Nướng Ngập Tràn (2–3 Người)');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_combo, 'Combo Lẩu Nướng Sum Vầy (4–5 Người)', 'Set', 'Đại tiệc bò Mỹ thượng hạng, hải sản nướng sa tế + 1 Nồi Lẩu Thái & đĩa rau nấm', 899000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Combo Lẩu Nướng Sum Vầy (4–5 Người)');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_combo, 'Combo Đại Tiệc Wagyu Thượng Hạng', 'Set', 'Lõi vai bò Wagyu Nhật, thăn nội bò Úc, hàu nướng phô mai, bạch tuộc & Lẩu 2 ngăn', 1299000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Combo Đại Tiệc Wagyu Thượng Hạng');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_combo, 'Combo Đêm Khuya Chill Hết Nấc', 'Set', 'Set thịt nướng nhanh + 2 lon bia/nước ngọt giải nhiệt (ưu đãi khung giờ khuya)', 399000.00, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Combo Đêm Khuya Chill Hết Nấc');

-- 6. Ẩn các danh mục cũ không còn món nào (ví dụ Hải sản nướng sau khi đã chuyển sang Đồ nướng)
UPDATE `category` c
SET c.`IsActive` = 0
WHERE c.`CategoryID` NOT IN (@cat_nuong, @cat_lau, @cat_kem_lau, @cat_che_bien, @cat_nuoc, @cat_combo)
  AND NOT EXISTS (SELECT 1 FROM `menuitem` m WHERE m.CategoryID = c.CategoryID);


-- =============================================================================
-- GỘP CÁC KHU VỰC TRÙNG LẶP TỪ LAYOUT CŨ (GIỮ 3 KHU VỰC CHUẨN)
-- =============================================================================
SET @area_normal = (SELECT AreaID FROM area WHERE Name = 'Khu vực thường' ORDER BY AreaID ASC LIMIT 1);
SET @area_vip = (SELECT AreaID FROM area WHERE Name = 'Khu VIP' ORDER BY AreaID ASC LIMIT 1);
SET @area_garden = (SELECT AreaID FROM area WHERE Name IN ('Sân Vườn', 'Khu sân vườn') ORDER BY AreaID ASC LIMIT 1);

UPDATE area SET Name = 'Sân Vườn', AreaType = 'OUTDOOR', IsActive = 1 WHERE AreaID = @area_garden;

-- Chuyển bàn không bị trùng tên từ 'Tầng Trệt - Sảnh' sang 'Khu vực thường'
UPDATE `table` t INNER JOIN area a ON t.AreaID = a.AreaID
SET t.AreaID = @area_normal
WHERE @area_normal IS NOT NULL AND a.Name = 'Tầng Trệt - Sảnh' AND a.AreaID != @area_normal
  AND NOT EXISTS (SELECT 1 FROM (SELECT Name FROM `table` WHERE AreaID = @area_normal) tmp WHERE tmp.Name = t.Name);

-- Chuyển bàn không bị trùng tên từ 'Tầng 1 - VIP' sang 'Khu VIP'
UPDATE `table` t INNER JOIN area a ON t.AreaID = a.AreaID
SET t.AreaID = @area_vip
WHERE @area_vip IS NOT NULL AND a.Name = 'Tầng 1 - VIP' AND a.AreaID != @area_vip
  AND NOT EXISTS (SELECT 1 FROM (SELECT Name FROM `table` WHERE AreaID = @area_vip) tmp WHERE tmp.Name = t.Name);

UPDATE room r INNER JOIN area a ON r.AreaID = a.AreaID
SET r.AreaID = @area_vip
WHERE @area_vip IS NOT NULL AND a.Name = 'Tầng 1 - VIP' AND a.AreaID != @area_vip
  AND NOT EXISTS (SELECT 1 FROM (SELECT Name FROM room WHERE AreaID = @area_vip) tmp WHERE tmp.Name = r.Name);

-- Chuyển bàn không bị trùng tên từ 'Khu sân vườn' / 'Sân Vườn' trùng sang @area_garden
UPDATE `table` t INNER JOIN area a ON t.AreaID = a.AreaID
SET t.AreaID = @area_garden
WHERE @area_garden IS NOT NULL AND a.Name IN ('Sân Vườn', 'Khu sân vườn') AND a.AreaID != @area_garden
  AND NOT EXISTS (SELECT 1 FROM (SELECT Name FROM `table` WHERE AreaID = @area_garden) tmp WHERE tmp.Name = t.Name);

-- Chuyển lịch phân công nhân viên nếu có trỏ tới khu vực cũ
UPDATE staff_shift_registration ssr INNER JOIN area a ON ssr.AssignedAreaID = a.AreaID
SET ssr.AssignedAreaID = CASE
  WHEN a.Name = 'Tầng Trệt - Sảnh' THEN COALESCE(@area_normal, ssr.AssignedAreaID)
  WHEN a.Name = 'Tầng 1 - VIP' THEN COALESCE(@area_vip, ssr.AssignedAreaID)
  WHEN a.Name IN ('Sân Vườn', 'Khu sân vườn') THEN COALESCE(@area_garden, ssr.AssignedAreaID)
  ELSE ssr.AssignedAreaID
END;

-- Ẩn các khu vực cũ & các bàn trùng còn sót trong khu vực cũ
UPDATE `table` t INNER JOIN area a ON t.AreaID = a.AreaID
SET t.IsActive = 0
WHERE a.AreaID NOT IN (COALESCE(@area_normal, 0), COALESCE(@area_vip, 0), COALESCE(@area_garden, 0))
  AND a.Name IN ('Tầng Trệt - Sảnh', 'Tầng 1 - VIP', 'Khu sân vườn', 'Sân Vườn');

UPDATE area SET IsActive = 0
WHERE AreaID NOT IN (COALESCE(@area_normal, 0), COALESCE(@area_vip, 0), COALESCE(@area_garden, 0))
  AND Name IN ('Tầng Trệt - Sảnh', 'Tầng 1 - VIP', 'Khu sân vườn', 'Sân Vườn');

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

-- =============================================================================
-- CẬP NHẬT ẢNH THỰC ĐƠN CHO CÁC MÓN LẨU, ĐỒ ĂN KÈM, MÓN CHẾ BIẾN SẴN & COMBO
-- =============================================================================
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1775480617686-405e19721d88?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND (`url_Image` IS NULL OR `url_Image` = '');
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1783615293107-54bae420c690?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Lẩu Nấm Thảo Mộc Bò Mỹ' AND (`url_Image` IS NULL OR `url_Image` = '');
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1784429611794-aecb6ebaef48?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Lẩu Kim Chi Bò Ba Chỉ Cay Nồng' AND (`url_Image` IS NULL OR `url_Image` = '');
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1761545832874-02e1d41dc649?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Đĩa Nấm Tổng Hợp Nhúng Lẩu' AND (`url_Image` IS NULL OR `url_Image` = '');
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1536147116438-62679a5e01f2?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Rau Xanh & Cải Thảo Nhúng Lẩu' AND (`url_Image` IS NULL OR `url_Image` = '');
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1770966666348-24cfe92e8779?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Mì Udon Nhật & Bún Tươi' AND (`url_Image` IS NULL OR `url_Image` = '');
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1680991172715-4074203a40d3?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Đậu Hũ Non & Váng Đậu Chiên Giòn' AND (`url_Image` IS NULL OR `url_Image` = '');
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1632071773782-f68ef6109422?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Bò Viên Gân & Xúc Xích Phô Mai' AND (`url_Image` IS NULL OR `url_Image` = '');
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1775883376447-655984a514bd?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Cơm Trộn Thố Đá Bò Bằm Hàn Quốc' AND (`url_Image` IS NULL OR `url_Image` = '');
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1635685296916-95acaf58471f?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Miến Xào Bò Nấm Hương Kiểu Hàn' AND (`url_Image` IS NULL OR `url_Image` = '');
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1736631912965-d84c4f5daac8?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Khoai Tây Chiên Lắc Phô Mai Tuyết' AND (`url_Image` IS NULL OR `url_Image` = '');
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1546793665-c74683f339c1?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Salad Cá Ngừ Trộn Dầu Giấm Mè' AND (`url_Image` IS NULL OR `url_Image` = '');
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1708388065161-b3635dd26fe6?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Combo Nướng Ngập Tràn (2–3 Người)' AND (`url_Image` IS NULL OR `url_Image` = '');
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1708388064550-114198577f27?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Combo Lẩu Nướng Sum Vầy (4–5 Người)' AND (`url_Image` IS NULL OR `url_Image` = '');
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1708388464881-f3572ed23515?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Combo Đại Tiệc Wagyu Thượng Hạng' AND (`url_Image` IS NULL OR `url_Image` = '');
UPDATE `menuitem` SET `url_Image` = 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?w=500&auto=format&fit=crop&q=60' WHERE `Name` = 'Combo Đêm Khuya Chill Hết Nấc' AND (`url_Image` IS NULL OR `url_Image` = '');

-- =============================================================================
-- Migration 002: Hệ thống Multi-Tag cho món ăn & Bổ sung 26 món mới (Tổng 73 món)
-- =============================================================================

CREATE TABLE IF NOT EXISTS `menu_tag` (
  `TagID` int NOT NULL AUTO_INCREMENT,
  `RestaurantID` int NOT NULL DEFAULT 1,
  `Name` varchar(80) COLLATE utf8mb4_unicode_ci NOT NULL,
  `Slug` varchar(80) COLLATE utf8mb4_unicode_ci NOT NULL,
  `Color` varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'orange',
  `IsActive` tinyint(1) NOT NULL DEFAULT 1,
  PRIMARY KEY (`TagID`),
  UNIQUE KEY `uk_menu_tag_slug` (`RestaurantID`, `Slug`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `menuitem_tag` (
  `MenuItemID` bigint(20) NOT NULL,
  `TagID` int NOT NULL,
  PRIMARY KEY (`MenuItemID`, `TagID`),
  KEY `idx_menuitem_tag_tag` (`TagID`),
  CONSTRAINT `fk_menuitem_tag_item` FOREIGN KEY (`MenuItemID`) REFERENCES `menuitem` (`MenuItemID`) ON DELETE CASCADE,
  CONSTRAINT `fk_menuitem_tag_tag` FOREIGN KEY (`TagID`) REFERENCES `menu_tag` (`TagID`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2. Đồng bộ lại danh mục cho các món cần chỉnh
SET @cat_nuong = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Đồ nướng' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_nuoc = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Nước uống' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_lau = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Lẩu' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_kem_lau = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Đồ ăn kèm lẩu thêm' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_che_bien = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Món ăn chế biến sẵn' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_combo = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Combo ưu đãi' ORDER BY `CategoryID` ASC LIMIT 1);

UPDATE `menuitem` SET `CategoryID` = @cat_kem_lau
WHERE @cat_kem_lau IS NOT NULL AND `Name` IN ('Đĩa Nấm Tổng Hợp Nhúng Lẩu', 'Rau Xanh & Cải Thảo Nhúng Lẩu');

UPDATE `menuitem` SET `CategoryID` = @cat_combo
WHERE @cat_combo IS NOT NULL AND `Name` IN (
  'Combo Nướng Ngập Tràn (2–3 Người)',
  'Combo Lẩu Nướng Sum Vầy (4–5 Người)',
  'Combo Đại Tiệc Wagyu Thượng Hạng',
  'Combo Đêm Khuya Chill Hết Nấc'
);

-- 3. Bổ sung 26 món mới trải đều 6 danh mục (kèm ảnh Unsplash đã kiểm chứng)
-- Đồ nướng (+6)
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong, 'Nạc Vai Bò Mỹ Ướp Sốt Tiêu Đen', 'Đĩa', 'Nạc vai bò Mỹ thái lát dày vừa ăn, ướp sốt tiêu đen thơm nồng', 195000.00, 'https://images.unsplash.com/photo-1546964124-0cce460f38ef?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Nạc Vai Bò Mỹ Ướp Sốt Tiêu Đen');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong, 'Sườn Non Bò Mỹ Không Xương', 'Đĩa', 'Sườn non rút xương vân mỡ đều đặn, nướng than hoa mềm tan', 325000.00, 'https://images.unsplash.com/photo-1544025162-d76694265947?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Sườn Non Bò Mỹ Không Xương');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong, 'Ba Chỉ Heo Iberico Nướng Giòn', 'Đĩa', 'Thịt ba chỉ heo Iberico béo ngậy, nướng xém cạnh chấm muối ớt xanh', 185000.00, 'https://images.unsplash.com/photo-1787402574684-5fdf4831cd6a?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Ba Chỉ Heo Iberico Nướng Giòn');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong, 'Nầm Bò Nướng Chao Đỏ', 'Đĩa', 'Nầm bò giòn sần sật ướp chao đỏ đậm đà, ăn kèm đậu bắp nướng', 149000.00, 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Nầm Bò Nướng Chao Đỏ');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong, 'Tôm Sú Nướng Phô Mai Bơ Tỏi', 'Đĩa', 'Tôm sú tươi size lớn phết bơ tỏi và phủ phô mai Mozzarella kéo sợi', 215000.00, 'https://images.unsplash.com/photo-1565680018434-b513d5e5fd47?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Tôm Sú Nướng Phô Mai Bơ Tỏi');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong, 'Chân Gà Rút Xương Nướng Muối Ớt', 'Đĩa', 'Chân gà rút xương ướp muối ớt hiểm cay nồng, nướng giòn sần sật', 115000.00, 'https://images.unsplash.com/photo-1529193591184-b1d58069ecdd?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Chân Gà Rút Xương Nướng Muối Ớt');

-- Lẩu (+3)
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_lau, 'Lẩu Bò Nhúng Giấm Thanh Mát', 'Nồi', 'Nước dùng giấm gạo thanh chua dịu, kèm bắp bò hoa và bánh tráng cuốn', 285000.00, 'https://images.unsplash.com/photo-1783615293107-54bae420c690?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Lẩu Bò Nhúng Giấm Thanh Mát');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_lau, 'Lẩu Riêu Cua Bắp Bò Sườn Sụn', 'Nồi', 'Riêu cua đồng béo ngậy kết hợp bắp bò Mỹ, sườn sụn giòn và đậu hũ chiên', 335000.00, 'https://images.unsplash.com/photo-1775480617686-405e19721d88?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Lẩu Riêu Cua Bắp Bò Sườn Sụn');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_lau, 'Lẩu Tứ Xuyên Hai Ngăn Cay Tê', 'Nồi', 'Nồi lẩu 2 ngăn: một bên cay tê hoa tiêu Tứ Xuyên, một bên hầm xương thanh ngọt', 345000.00, 'https://images.unsplash.com/photo-1784429611794-aecb6ebaef48?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Lẩu Tứ Xuyên Hai Ngăn Cay Tê');

-- Đồ ăn kèm lẩu thêm (+5)
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_lau, 'Thanh Cua Nhật & Chả Cá Surimi', 'Đĩa', 'Thanh cua tuyết Nhật Bản kết hợp chả cá dai ngon nhúng lẩu', 65000.00, 'https://images.unsplash.com/photo-1615141982883-c7ad0e69fd62?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Thanh Cua Nhật & Chả Cá Surimi');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_lau, 'Sườn Sụn Non Nhúng Lẩu', 'Đĩa', 'Sườn sụn heo tươi thái miếng vừa ăn, nhúng lẩu giòn sần sật', 95000.00, 'https://images.unsplash.com/photo-1504973960431-1c467e159aa4?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Sườn Sụn Non Nhúng Lẩu');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_lau, 'Bắp Bò Hoa Thái Mỏng Nhúng Lẩu', 'Đĩa', 'Bắp bò hoa giòn ngọt thái lát mỏng nhúng lẩu 5 giây chín tới', 135000.00, 'https://images.unsplash.com/photo-1600891964599-f61ba0e24092?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Bắp Bò Hoa Thái Mỏng Nhúng Lẩu');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_lau, 'Ngô Ngọt & Khoai Môn Lệ Phố', 'Đĩa', 'Bắp Mỹ ngọt cắt khoanh cùng khoai môn bùi béo thả lẩu', 45000.00, 'https://images.unsplash.com/photo-1523949538449-87dd068b65e6?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Ngô Ngọt & Khoai Môn Lệ Phố');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_lau, 'Viên Thả Lẩu Thập Cẩm 5 Vị', 'Đĩa', 'Tổng hợp viên thả lẩu nhân trứng nhím, phô mai tan chảy và bò viên', 79000.00, 'https://images.unsplash.com/photo-1632071773782-f68ef6109422?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Viên Thả Lẩu Thập Cẩm 5 Vị');

-- Món ăn chế biến sẵn (+5)
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_che_bien, 'Bánh Gạo Cay Tokbokki Phô Mai', 'Đĩa', 'Bánh gạo Hàn Quốc dẻo dai sốt gochujang cay ngọt phủ phô mai', 75000.00, 'https://images.unsplash.com/photo-1775883376447-655984a514bd?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Bánh Gạo Cay Tokbokki Phô Mai');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_che_bien, 'Há Cảo Tôm Thịt Chiên Giòn Kiểu Nhật', 'Đĩa', 'Gyoza nhân tôm thịt mọng nước áp chảo giòn rụm chấm xì dầu gừng', 69000.00, 'https://images.unsplash.com/photo-1534422298391-e4f8c172dddb?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Há Cảo Tôm Thịt Chiên Giòn Kiểu Nhật');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_che_bien, 'Cánh Gà Chiên Mắm Tỏi Giòn Rụm', 'Đĩa', 'Cánh gà chiên vàng giòn áo sốt nước mắm tỏi ớt đậm đà', 109000.00, 'https://images.unsplash.com/photo-1532550907401-a500c9a57435?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Cánh Gà Chiên Mắm Tỏi Giòn Rụm');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_che_bien, 'Kim Chi Cải Thảo & Củ Cải Muối', 'Đĩa', 'Kim chi cải thảo muối chuẩn vị Hàn ăn kèm thịt nướng giải ngấy', 35000.00, 'https://images.unsplash.com/photo-1775889325280-ed7a5ad4dfa2?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Kim Chi Cải Thảo & Củ Cải Muối');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_che_bien, 'Bánh Xèo Hải Sản Hàn Quốc', 'Đĩa', 'Bánh xèo bột giòn nhân mực, tôm tươi và hành lá chiên vàng', 119000.00, 'https://images.unsplash.com/photo-1565680018434-b513d5e5fd47?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Bánh Xèo Hải Sản Hàn Quốc');

-- Nước uống (+4)
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuoc, 'Trà Chanh Dây Nhiệt Đới', 'Ly', 'Trà ô long thanh mát kết hợp chanh dây tươi chua ngọt giải nhiệt', 45000.00, 'https://images.unsplash.com/photo-1574179038422-dea3b6287e39?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Trà Chanh Dây Nhiệt Đới');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuoc, 'Trà Vải Hoa Hồng Mát Lạnh', 'Ly', 'Trà đen ủ lạnh thơm hương hoa hồng kèm trái vải ngâm giòn ngọt', 49000.00, 'https://images.unsplash.com/photo-1556679343-c7306c1976bc?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Trà Vải Hoa Hồng Mát Lạnh');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuoc, 'Soda Việt Quất Bạc Hà', 'Ly', 'Soda sảng khoái hòa quyện mứt việt quất và lá bạc hà tươi', 45000.00, 'https://images.unsplash.com/photo-1513558161293-cdaf765ed2fd?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Soda Việt Quất Bạc Hà');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuoc, 'Nước Ép Dứa Táo Tươi', 'Ly', 'Nước ép trái cây nguyên chất giúp thanh lọc và tiêu hóa tốt sau tiệc nướng', 52000.00, 'https://images.unsplash.com/photo-1589733955941-5eeaf752f6dd?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Nước Ép Dứa Táo Tươi');

-- Combo ưu đãi (+3)
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_combo, 'Combo Gia Đình Hạnh Phúc (6 Người)', 'Set', 'Thịt bò Mỹ 4 loại + Hải sản nướng + 1 Nồi lẩu Thái + Rau nấm & 6 nước ngọt', 1199000.00, 'https://images.unsplash.com/photo-1708388064550-114198577f27?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Combo Gia Đình Hạnh Phúc (6 Người)');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_combo, 'Combo Hải Sản Nướng Biển Xanh', 'Set', 'Tôm càng xanh, bạch tuộc sa tế, hàu nướng phô mai, mực lá & sò điệp', 689000.00, 'https://images.unsplash.com/photo-1599487488170-d11ec9c172f0?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Combo Hải Sản Nướng Biển Xanh');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_combo, 'Combo Cặp Đôi Lãng Mạn (2 Người)', 'Set', 'Ba chỉ bò Mỹ, thăn nội bò Úc, salad cá ngừ, khoai tây chiên & 2 ly trà trái cây', 449000.00, 'https://images.unsplash.com/photo-1708388065161-b3635dd26fe6?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Combo Cặp Đôi Lãng Mạn (2 Người)');

-- =============================================================================
-- Migration 003: Bỏ hệ thống tag riêng, hỗ trợ 1 món thuộc nhiều Danh mục
-- =============================================================================

DROP TABLE IF EXISTS `menuitem_tag`;
DROP TABLE IF EXISTS `menu_tag`;

CREATE TABLE IF NOT EXISTS `menuitem_category` (
  `MenuItemID` bigint(20) NOT NULL,
  `CategoryID` bigint(20) NOT NULL,
  PRIMARY KEY (`MenuItemID`, `CategoryID`),
  KEY `idx_menuitem_category_cat` (`CategoryID`),
  CONSTRAINT `fk_menuitem_category_item` FOREIGN KEY (`MenuItemID`) REFERENCES `menuitem` (`MenuItemID`) ON DELETE CASCADE,
  CONSTRAINT `fk_menuitem_category_cat` FOREIGN KEY (`CategoryID`) REFERENCES `category` (`CategoryID`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Đồng bộ danh mục chính của tất cả món vào bảng nhiều-nhiều
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`)
SELECT `MenuItemID`, `CategoryID` FROM `menuitem`;

-- Gắn thêm danh mục phụ hợp lý cho một số món tiêu biểu (1 món thuộc nhiều danh mục)
SET @cat_nuong = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Đồ nướng' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_lau = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Lẩu' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_kem_lau = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Đồ ăn kèm lẩu thêm' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_combo = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Combo ưu đãi' ORDER BY `CategoryID` ASC LIMIT 1);

-- Các Combo lẩu nướng hiển thị cả ở Combo ưu đãi, Đồ nướng / Lẩu
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`)
SELECT `MenuItemID`, @cat_nuong FROM `menuitem`
WHERE @cat_nuong IS NOT NULL AND `Name` IN (
  'Combo Nướng Ngập Tràn (2–3 Người)',
  'Combo Lẩu Nướng Sum Vầy (4–5 Người)',
  'Combo Đại Tiệc Wagyu Thượng Hạng',
  'Combo Đêm Khuya Chill Hết Nấc',
  'Combo Gia Đình Hạnh Phúc (6 Người)',
  'Combo Hải Sản Nướng Biển Xanh',
  'Combo Cặp Đôi Lãng Mạn (2 Người)'
);

INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`)
SELECT `MenuItemID`, @cat_lau FROM `menuitem`
WHERE @cat_lau IS NOT NULL AND `Name` IN (
  'Combo Lẩu Nướng Sum Vầy (4–5 Người)',
  'Combo Gia Đình Hạnh Phúc (6 Người)'
);

-- Một số món thịt/nấm/rau vừa nhúng lẩu vừa nướng được
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`)
SELECT `MenuItemID`, @cat_nuong FROM `menuitem`
WHERE @cat_nuong IS NOT NULL AND `Name` IN (
  'Đĩa Nấm Tổng Hợp Nhúng Lẩu',
  'Sườn Sụn Non Nhúng Lẩu',
  'Bắp Bò Hoa Thái Mỏng Nhúng Lẩu'
);

-- =============================================================================
-- Migration 004: Bổ sung tài khoản Nhân viên bếp (kitchen2, kitchen3, kitchen4)
-- Mật khẩu mặc định: 123456
-- =============================================================================

INSERT INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Trần Phụ Bếp 1', '0988888871', 'bep2@bbqhuybao.vn', 'kitchen2', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Kitchen'
  AND NOT EXISTS (SELECT 1 FROM `staff` WHERE `Username` = 'kitchen2');

INSERT INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Nguyễn Phụ Bếp 2', '0988888872', 'bep3@bbqhuybao.vn', 'kitchen3', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Kitchen'
  AND NOT EXISTS (SELECT 1 FROM `staff` WHERE `Username` = 'kitchen3');

INSERT INTO `staff` (`RestaurantID`, `RoleID`, `FullName`, `Phone`, `Email`, `Username`, `PasswordHash`, `Status`)
SELECT 1, r.RoleID, 'Phạm Bếp Nướng', '0988888873', 'bep4@bbqhuybao.vn', 'kitchen4', '$2a$12$MUGJHeXwTHjCburR48lLkeaTmjb7t2xvu96DYXsim3c7x/V0Uw5Cu', 1
FROM `role` r WHERE r.RoleCode = 'Kitchen'
  AND NOT EXISTS (SELECT 1 FROM `staff` WHERE `Username` = 'kitchen4');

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

-- =============================================================================
-- ĐỒNG BỘ ĐẦY ĐỦ NGUYÊN LIỆU TRONG KHO CHO TOÀN BỘ 73 MÓN
-- =============================================================================
INSERT INTO `ingredient` (`CategoryID`, `UnitID`, `Code`, `Name`, `ActualStock`, `ReservedStock`, `MinStock`, `CostPerUnit`, `IsActive`)
SELECT v.CategoryID, v.UnitID, v.Code, v.Name, v.ActualStock, 0.000, v.MinStock, v.CostPerUnit, 1
FROM (
  SELECT 1 AS CategoryID, 1 AS UnitID, 'NL-BO-GAU' AS Code, 'Gầu bò Mỹ tươi' AS Name, 12000.000 AS ActualStock, 2000.000 AS MinStock, 290.00 AS CostPerUnit
  UNION ALL SELECT 1, 1, 'NL-BO-THN', 'Thăn nội bò Úc', 10000.000, 2000.000, 450.00
  UNION ALL SELECT 1, 1, 'NL-BO-NV', 'Nạc vai bò Mỹ', 12000.000, 2000.000, 280.00
  UNION ALL SELECT 1, 1, 'NL-BO-SN', 'Sườn non bò Mỹ không xương', 12000.000, 2500.000, 420.00
  UNION ALL SELECT 1, 1, 'NL-BO-NAM', 'Nầm bò tươi làm sạch', 10000.000, 2000.000, 210.00
  UNION ALL SELECT 1, 1, 'NL-BO-BAP', 'Bắp bò hoa thái mỏng', 12000.000, 2000.000, 270.00
  UNION ALL SELECT 1, 1, 'NL-HEO-IBR', 'Ba chỉ heo Iberico', 10000.000, 2000.000, 290.00
  UNION ALL SELECT 1, 1, 'NL-HEO-MA', 'Má heo tươi', 10000.000, 2000.000, 190.00
  UNION ALL SELECT 1, 1, 'NL-HEO-SUN', 'Sườn sụn heo non', 12000.000, 2000.000, 180.00
  UNION ALL SELECT 1, 1, 'NL-GA-CHAN', 'Chân gà rút xương', 10000.000, 2000.000, 150.00
  UNION ALL SELECT 1, 1, 'NL-GA-CANH', 'Cánh gà tươi', 10000.000, 2000.000, 130.00
  UNION ALL SELECT 2, 1, 'NL-HS-BTUOC', 'Bạch tuộc đại dương', 12000.000, 2000.000, 240.00
  UNION ALL SELECT 2, 1, 'NL-HS-CAHOI', 'Phi lê cá hồi Na Uy', 15000.000, 3000.000, 480.00
  UNION ALL SELECT 2, 1, 'NL-HS-HAU', 'Hàu sữa Pháp tươi', 15000.000, 3000.000, 160.00
  UNION ALL SELECT 2, 1, 'NL-HS-SODIEP', 'Sò điệp Nhật', 10000.000, 2000.000, 310.00
  UNION ALL SELECT 2, 1, 'NL-HS-TOMSU', 'Tôm sú tươi size lớn', 12000.000, 2000.000, 330.00
  UNION ALL SELECT 2, 1, 'NL-HS-CANGU', 'Cá ngừ đại dương cắt lát', 8000.000, 1500.000, 280.00
  UNION ALL SELECT 3, 1, 'NL-RAU-CAI', 'Cải thảo & rau nhúng lẩu', 15000.000, 3000.000, 40.00
  UNION ALL SELECT 3, 1, 'NL-UDON', 'Mì Udon Nhật & bún tươi', 15000.000, 3000.000, 55.00
  UNION ALL SELECT 3, 1, 'NL-DAUHU', 'Đậu hũ non & váng đậu', 12000.000, 2000.000, 50.00
  UNION ALL SELECT 3, 1, 'NL-VIEN-LAU', 'Bò viên, xúc xích & viên thả lẩu', 15000.000, 3000.000, 140.00
  UNION ALL SELECT 3, 1, 'NL-SURIMI', 'Thanh cua Nhật & chả cá Surimi', 10000.000, 2000.000, 160.00
  UNION ALL SELECT 3, 1, 'NL-NGO-KHOAI', 'Ngô ngọt & khoai môn', 12000.000, 2000.000, 45.00
  UNION ALL SELECT 3, 1, 'NL-GAO-HAN', 'Gạo dẻo Hàn Quốc', 12000.000, 2000.000, 45.00
  UNION ALL SELECT 3, 1, 'NL-MIEN-HAN', 'Miến khoai lang Hàn Quốc', 10000.000, 2000.000, 85.00
  UNION ALL SELECT 3, 1, 'NL-KHOAI-TAY', 'Khoai tây cọng đông lạnh', 15000.000, 3000.000, 65.00
  UNION ALL SELECT 3, 1, 'NL-TOKBOKKI', 'Bánh gạo Tokbokki', 12000.000, 2000.000, 75.00
  UNION ALL SELECT 3, 1, 'NL-HACAO', 'Há cảo tôm thịt Gyoza', 10000.000, 2000.000, 120.00
  UNION ALL SELECT 3, 1, 'NL-BOT-BANHXEO', 'Bột bánh xèo Hàn Quốc', 10000.000, 2000.000, 60.00
  UNION ALL SELECT 4, 3, 'NL-LAU-NAM', 'Nước cốt lẩu Nấm Thảo Mộc', 30000.000, 5000.000, 90.00
  UNION ALL SELECT 4, 3, 'NL-LAU-KIMCHI', 'Nước cốt lẩu Kim Chi', 30000.000, 5000.000, 90.00
  UNION ALL SELECT 4, 3, 'NL-LAU-GIAM', 'Nước dùng lẩu bò nhúng giấm', 30000.000, 5000.000, 80.00
  UNION ALL SELECT 4, 3, 'NL-LAU-RIEUCUA', 'Cốt lẩu Riêu Cua đồng', 30000.000, 5000.000, 110.00
  UNION ALL SELECT 4, 3, 'NL-LAU-TUXUYEN', 'Cốt lẩu Tứ Xuyên 2 ngăn', 30000.000, 5000.000, 115.00
  UNION ALL SELECT 5, 6, 'NL-DU-PEPSI', 'Pepsi Black lon 330ml', 180.000, 30.000, 12000.00
  UNION ALL SELECT 5, 6, 'NL-DU-SPRITE', 'Sprite lon 330ml', 180.000, 30.000, 12000.00
  UNION ALL SELECT 5, 6, 'NL-DU-HEINEKEN', 'Bia Heineken Silver lon', 180.000, 30.000, 22000.00
  UNION ALL SELECT 5, 6, 'NL-DU-IPA', 'Bia thủ công IPA chai', 150.000, 24.000, 35000.00
  UNION ALL SELECT 5, 6, 'NL-DU-SOJU-DAU', 'Soju Chamisul Dâu chai', 120.000, 20.000, 55000.00
  UNION ALL SELECT 5, 6, 'NL-DU-SOJU-TT', 'Soju Chum Churum chai', 120.000, 20.000, 50000.00
  UNION ALL SELECT 5, 6, 'NL-DU-CHOYA', 'Rượu mơ Choya chai', 100.000, 15.000, 95000.00
  UNION ALL SELECT 5, 6, 'NL-DU-MAKGEOLLI', 'Rượu gạo Makgeolli chai', 100.000, 15.000, 65000.00
  UNION ALL SELECT 5, 6, 'NL-DU-DASANI', 'Nước khoáng Dasani chai', 240.000, 40.000, 8000.00
  UNION ALL SELECT 5, 3, 'NL-DU-TRATRAICAY', 'Cốt trà & syrup trái cây pha chế', 40000.000, 5000.000, 60.00
) v
WHERE NOT EXISTS (SELECT 1 FROM `ingredient` i WHERE i.Code = v.Code);

-- =============================================================================
-- ĐỒNG BỘ ĐỊNH LƯỢNG NGUYÊN LIỆU (RECIPE) CHO TOÀN BỘ 73 MÓN
-- =============================================================================
INSERT INTO `recipe` (`MenuItemID`, `Note`) SELECT m.MenuItemID, CONCAT('Định lượng chuẩn cho ', m.Name) FROM `menuitem` m WHERE NOT EXISTS (SELECT 1 FROM `recipe` r WHERE r.MenuItemID = m.MenuItemID);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 180.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Ba chỉ bò Mỹ cuộn nấm kim châm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 60.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-NAM-KC' WHERE m.Name = 'Ba chỉ bò Mỹ cuộn nấm kim châm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 30.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Ba chỉ bò Mỹ cuộn nấm kim châm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 180.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_BA_CHI_HEO' WHERE m.Name = 'Ba chỉ heo cuộn nấm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 60.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-NAM-KC' WHERE m.Name = 'Ba chỉ heo cuộn nấm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 25.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Ba chỉ heo cuộn nấm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 250.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Bò Tảng Mỹ nướng đá' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 35.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Bò Tảng Mỹ nướng đá' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 220.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_DE_SUON' WHERE m.Name = 'Dẻ sườn bò Mỹ sốt Galbi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 40.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Dẻ sườn bò Mỹ sốt Galbi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_WAGYU' WHERE m.Name = 'Lõi vai bò Wagyu sốt tiêu đen' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 30.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Lõi vai bò Wagyu sốt tiêu đen' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-THN' WHERE m.Name = 'Thăn nội bò Úc sốt bơ tỏi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 30.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Thăn nội bò Úc sốt bơ tỏi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-GAU' WHERE m.Name = 'Gầu bò Mỹ sốt tare' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 30.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Gầu bò Mỹ sốt tare' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HEO-SUN' WHERE m.Name = 'Sườn sụn heo sốt cay Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 35.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Sườn sụn heo sốt cay Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HEO-MA' WHERE m.Name = 'Má heo nướng muối ớt xanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 30.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_SOT_MUOI_OT' WHERE m.Name = 'Má heo nướng muối ớt xanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 180.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_LONG_NON' WHERE m.Name = 'Lòng non heo nướng giòn sốt cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 30.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Lòng non heo nướng giòn sốt cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-NV' WHERE m.Name = 'Nạc Vai Bò Mỹ Ướp Sốt Tiêu Đen' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 30.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Nạc Vai Bò Mỹ Ướp Sốt Tiêu Đen' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 220.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-SN' WHERE m.Name = 'Sườn Non Bò Mỹ Không Xương' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 35.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Sườn Non Bò Mỹ Không Xương' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HEO-IBR' WHERE m.Name = 'Ba Chỉ Heo Iberico Nướng Giòn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 25.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_SOT_MUOI_OT' WHERE m.Name = 'Ba Chỉ Heo Iberico Nướng Giòn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-NAM' WHERE m.Name = 'Nầm Bò Nướng Chao Đỏ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 30.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Nầm Bò Nướng Chao Đỏ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-GA-CHAN' WHERE m.Name = 'Chân Gà Rút Xương Nướng Muối Ớt' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 30.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_SOT_MUOI_OT' WHERE m.Name = 'Chân Gà Rút Xương Nướng Muối Ớt' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 500.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-MUC' WHERE m.Name = 'Mực lá khổng lồ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 40.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_SOT_MUOI_OT' WHERE m.Name = 'Mực lá khổng lồ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 220.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-TOM' WHERE m.Name = 'Tôm càng xanh nướng muối ớt' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 30.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_SOT_MUOI_OT' WHERE m.Name = 'Tôm càng xanh nướng muối ớt' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 220.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-TOMSU' WHERE m.Name = 'Tôm Sú Nướng Phô Mai Bơ Tỏi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 40.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-PHOMAI' WHERE m.Name = 'Tôm Sú Nướng Phô Mai Bơ Tỏi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 220.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-BTUOC' WHERE m.Name = 'Bạch tuộc nướng sa tế cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 30.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Bạch tuộc nướng sa tế cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 250.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-HAU' WHERE m.Name = 'Hàu sữa nướng phô mai kéo sợi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 50.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-PHOMAI' WHERE m.Name = 'Hàu sữa nướng phô mai kéo sợi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 500.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-CAHOI' WHERE m.Name = 'Cá hồi Na Uy nướng bơ chanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 30.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_SOT_MUOI_OT' WHERE m.Name = 'Cá hồi Na Uy nướng bơ chanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 220.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-SODIEP' WHERE m.Name = 'Sò điệp Nhật nướng mỡ hành' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 20.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Sò điệp Nhật nướng mỡ hành' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 500.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-THAI' WHERE m.Name = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 100.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-TOM' WHERE m.Name = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 100.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-MUC' WHERE m.Name = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 500.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-NAM' WHERE m.Name = 'Lẩu Nấm Thảo Mộc Bò Mỹ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 150.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Lẩu Nấm Thảo Mộc Bò Mỹ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 80.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_NAM_DUI_GA' WHERE m.Name = 'Lẩu Nấm Thảo Mộc Bò Mỹ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 500.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-KIMCHI' WHERE m.Name = 'Lẩu Kim Chi Bò Ba Chỉ Cay Nồng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 150.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_KIM_CHI' WHERE m.Name = 'Lẩu Kim Chi Bò Ba Chỉ Cay Nồng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 150.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Lẩu Kim Chi Bò Ba Chỉ Cay Nồng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 500.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-GIAM' WHERE m.Name = 'Lẩu Bò Nhúng Giấm Thanh Mát' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BAP' WHERE m.Name = 'Lẩu Bò Nhúng Giấm Thanh Mát' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 100.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-RAU-CUON' WHERE m.Name = 'Lẩu Bò Nhúng Giấm Thanh Mát' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 500.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-RIEUCUA' WHERE m.Name = 'Lẩu Riêu Cua Bắp Bò Sườn Sụn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 150.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BAP' WHERE m.Name = 'Lẩu Riêu Cua Bắp Bò Sườn Sụn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 150.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HEO-SUN' WHERE m.Name = 'Lẩu Riêu Cua Bắp Bò Sườn Sụn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 500.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-TUXUYEN' WHERE m.Name = 'Lẩu Tứ Xuyên Hai Ngăn Cay Tê' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 150.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Lẩu Tứ Xuyên Hai Ngăn Cay Tê' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 120.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-VIEN-LAU' WHERE m.Name = 'Lẩu Tứ Xuyên Hai Ngăn Cay Tê' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 100.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-NAM-KC' WHERE m.Name = 'Đĩa Nấm Tổng Hợp Nhúng Lẩu' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 120.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_NAM_DUI_GA' WHERE m.Name = 'Đĩa Nấm Tổng Hợp Nhúng Lẩu' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 250.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-RAU-CAI' WHERE m.Name = 'Rau Xanh & Cải Thảo Nhúng Lẩu' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-UDON' WHERE m.Name = 'Mì Udon Nhật & Bún Tươi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DAUHU' WHERE m.Name = 'Đậu Hũ Non & Váng Đậu Chiên Giòn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-VIEN-LAU' WHERE m.Name = 'Bò Viên Gân & Xúc Xích Phô Mai' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 180.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SURIMI' WHERE m.Name = 'Thanh Cua Nhật & Chả Cá Surimi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HEO-SUN' WHERE m.Name = 'Sườn Sụn Non Nhúng Lẩu' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BAP' WHERE m.Name = 'Bắp Bò Hoa Thái Mỏng Nhúng Lẩu' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 220.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-NGO-KHOAI' WHERE m.Name = 'Ngô Ngọt & Khoai Môn Lệ Phố' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 220.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-VIEN-LAU' WHERE m.Name = 'Viên Thả Lẩu Thập Cẩm 5 Vị' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-GAO-HAN' WHERE m.Name = 'Cơm Trộn Thố Đá Bò Bằm Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 100.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Cơm Trộn Thố Đá Bò Bằm Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 50.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_KIM_CHI' WHERE m.Name = 'Cơm Trộn Thố Đá Bò Bằm Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 150.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-MIEN-HAN' WHERE m.Name = 'Miến Xào Bò Nấm Hương Kiểu Hàn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 100.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-NV' WHERE m.Name = 'Miến Xào Bò Nấm Hương Kiểu Hàn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 50.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_NAM_DUI_GA' WHERE m.Name = 'Miến Xào Bò Nấm Hương Kiểu Hàn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-KHOAI-TAY' WHERE m.Name = 'Khoai Tây Chiên Lắc Phô Mai Tuyết' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 30.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-PHOMAI' WHERE m.Name = 'Khoai Tây Chiên Lắc Phô Mai Tuyết' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 100.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-CANGU' WHERE m.Name = 'Salad Cá Ngừ Trộn Dầu Giấm Mè' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 150.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-RAU-CUON' WHERE m.Name = 'Salad Cá Ngừ Trộn Dầu Giấm Mè' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-TOKBOKKI' WHERE m.Name = 'Bánh Gạo Cay Tokbokki Phô Mai' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 40.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-PHOMAI' WHERE m.Name = 'Bánh Gạo Cay Tokbokki Phô Mai' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 180.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HACAO' WHERE m.Name = 'Há Cảo Tôm Thịt Chiên Giòn Kiểu Nhật' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 220.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-GA-CANH' WHERE m.Name = 'Cánh Gà Chiên Mắm Tỏi Giòn Rụm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 30.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Cánh Gà Chiên Mắm Tỏi Giòn Rụm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 180.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_KIM_CHI' WHERE m.Name = 'Kim Chi Cải Thảo & Củ Cải Muối' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 150.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BOT-BANHXEO' WHERE m.Name = 'Bánh Xèo Hải Sản Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 80.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-MUC' WHERE m.Name = 'Bánh Xèo Hải Sản Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 80.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-TOM' WHERE m.Name = 'Bánh Xèo Hải Sản Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 1.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_COCA_LON' WHERE m.Name = 'Coca Cola' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 1.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-PEPSI' WHERE m.Name = 'Pepsi Black Chanh Không Calo' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 1.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-SPRITE' WHERE m.Name = 'Sprite Chanh Bạc Hà ướp lạnh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 1.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_BIA_TIGER' WHERE m.Name = 'Bia Tiger Bạc ướp lạnh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 1.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-HEINEKEN' WHERE m.Name = 'Bia Heineken Silver' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 1.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-IPA' WHERE m.Name = 'Bia thủ công IPA Hoppy BBQ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 1.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-SOJU-DAU' WHERE m.Name = 'Soju Chamisul vị dâu tây' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 1.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-SOJU-TT' WHERE m.Name = 'Soju Chum Churum truyền thống' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 1.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-CHOYA' WHERE m.Name = 'Rượu mơ Choya Nhật Bản' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 1.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-MAKGEOLLI' WHERE m.Name = 'Rượu gạo Makgeolli men sống' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 1.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-DASANI' WHERE m.Name = 'Nước khoáng thiên nhiên Dasani' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 250.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Trà đào cam sả hạt chia' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 250.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Trà mận Hà Nội đá xay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 250.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Trà ổi hồng chanh dây' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 250.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Nước ép dưa hấu nguyên chất' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 250.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Trà Chanh Dây Nhiệt Đới' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 250.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Trà Vải Hoa Hồng Mát Lạnh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 250.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Soda Việt Quất Bạc Hà' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 250.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Nước Ép Dứa Táo Tươi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 300.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Combo Nướng Ngập Tràn (2–3 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 250.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_DE_SUON' WHERE m.Name = 'Combo Nướng Ngập Tràn (2–3 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_LONG_NON' WHERE m.Name = 'Combo Nướng Ngập Tràn (2–3 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 150.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_KIM_CHI' WHERE m.Name = 'Combo Nướng Ngập Tràn (2–3 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 400.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Combo Lẩu Nướng Sum Vầy (4–5 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 300.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_DE_SUON' WHERE m.Name = 'Combo Lẩu Nướng Sum Vầy (4–5 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-TOM' WHERE m.Name = 'Combo Lẩu Nướng Sum Vầy (4–5 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 600.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-THAI' WHERE m.Name = 'Combo Lẩu Nướng Sum Vầy (4–5 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 350.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_WAGYU' WHERE m.Name = 'Combo Đại Tiệc Wagyu Thượng Hạng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 300.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-THN' WHERE m.Name = 'Combo Đại Tiệc Wagyu Thượng Hạng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 300.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-HAU' WHERE m.Name = 'Combo Đại Tiệc Wagyu Thượng Hạng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 600.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-TUXUYEN' WHERE m.Name = 'Combo Đại Tiệc Wagyu Thượng Hạng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Combo Đêm Khuya Chill Hết Nấc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HEO-MA' WHERE m.Name = 'Combo Đêm Khuya Chill Hết Nấc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-GA-CHAN' WHERE m.Name = 'Combo Đêm Khuya Chill Hết Nấc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 2.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_BIA_TIGER' WHERE m.Name = 'Combo Đêm Khuya Chill Hết Nấc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 400.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Combo Gia Đình Hạnh Phúc (6 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 400.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_DE_SUON' WHERE m.Name = 'Combo Gia Đình Hạnh Phúc (6 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 300.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-TOM' WHERE m.Name = 'Combo Gia Đình Hạnh Phúc (6 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 800.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-THAI' WHERE m.Name = 'Combo Gia Đình Hạnh Phúc (6 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 6.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL_COCA_LON' WHERE m.Name = 'Combo Gia Đình Hạnh Phúc (6 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 300.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-TOM' WHERE m.Name = 'Combo Hải Sản Nướng Biển Xanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 250.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-BTUOC' WHERE m.Name = 'Combo Hải Sản Nướng Biển Xanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 300.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-MUC' WHERE m.Name = 'Combo Hải Sản Nướng Biển Xanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 300.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-HS-HAU' WHERE m.Name = 'Combo Hải Sản Nướng Biển Xanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Combo Cặp Đôi Lãng Mạn (2 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 200.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-BO-THN' WHERE m.Name = 'Combo Cặp Đôi Lãng Mạn (2 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 150.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-KHOAI-TAY' WHERE m.Name = 'Combo Cặp Đôi Lãng Mạn (2 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`RecipeID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitID`) SELECT r.RecipeID, i.IngredientID, NULL, 500.000, i.UnitID FROM `recipe` r INNER JOIN `menuitem` m ON r.MenuItemID = m.MenuItemID INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Combo Cặp Đôi Lãng Mạn (2 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.RecipeID = r.RecipeID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);

-- =============================================================================
-- ĐỒNG BỘ ĐẦY ĐỦ NGUYÊN LIỆU TRONG KHO CHO TOÀN BỘ 73 MÓN
-- =============================================================================
INSERT INTO `ingredient` (`CategoryID`, `UnitID`, `Code`, `Name`, `ActualStock`, `ReservedStock`, `MinStock`, `CostPerUnit`, `IsActive`)
SELECT v.CategoryID, v.UnitID, v.Code, v.Name, v.ActualStock, 0.000, v.MinStock, v.CostPerUnit, 1
FROM (
  SELECT 1 AS CategoryID, 1 AS UnitID, 'NL-BO-GAU' AS Code, 'Gầu bò Mỹ tươi' AS Name, 12000.000 AS ActualStock, 2000.000 AS MinStock, 290.00 AS CostPerUnit
  UNION ALL SELECT 1, 1, 'NL-BO-THN', 'Thăn nội bò Úc', 10000.000, 2000.000, 450.00
  UNION ALL SELECT 1, 1, 'NL-BO-NV', 'Nạc vai bò Mỹ', 12000.000, 2000.000, 280.00
  UNION ALL SELECT 1, 1, 'NL-BO-SN', 'Sườn non bò Mỹ không xương', 12000.000, 2500.000, 420.00
  UNION ALL SELECT 1, 1, 'NL-BO-NAM', 'Nầm bò tươi làm sạch', 10000.000, 2000.000, 210.00
  UNION ALL SELECT 1, 1, 'NL-BO-BAP', 'Bắp bò hoa thái mỏng', 12000.000, 2000.000, 270.00
  UNION ALL SELECT 1, 1, 'NL-HEO-IBR', 'Ba chỉ heo Iberico', 10000.000, 2000.000, 290.00
  UNION ALL SELECT 1, 1, 'NL-HEO-MA', 'Má heo tươi', 10000.000, 2000.000, 190.00
  UNION ALL SELECT 1, 1, 'NL-HEO-SUN', 'Sườn sụn heo non', 12000.000, 2000.000, 180.00
  UNION ALL SELECT 1, 1, 'NL-GA-CHAN', 'Chân gà rút xương', 10000.000, 2000.000, 150.00
  UNION ALL SELECT 1, 1, 'NL-GA-CANH', 'Cánh gà tươi', 10000.000, 2000.000, 130.00
  UNION ALL SELECT 2, 1, 'NL-HS-BTUOC', 'Bạch tuộc đại dương', 12000.000, 2000.000, 240.00
  UNION ALL SELECT 2, 1, 'NL-HS-CAHOI', 'Phi lê cá hồi Na Uy', 15000.000, 3000.000, 480.00
  UNION ALL SELECT 2, 1, 'NL-HS-HAU', 'Hàu sữa Pháp tươi', 15000.000, 3000.000, 160.00
  UNION ALL SELECT 2, 1, 'NL-HS-SODIEP', 'Sò điệp Nhật', 10000.000, 2000.000, 310.00
  UNION ALL SELECT 2, 1, 'NL-HS-TOMSU', 'Tôm sú tươi size lớn', 12000.000, 2000.000, 330.00
  UNION ALL SELECT 2, 1, 'NL-HS-CANGU', 'Cá ngừ đại dương cắt lát', 8000.000, 1500.000, 280.00
  UNION ALL SELECT 3, 1, 'NL-RAU-CAI', 'Cải thảo & rau nhúng lẩu', 15000.000, 3000.000, 40.00
  UNION ALL SELECT 3, 1, 'NL-UDON', 'Mì Udon Nhật & bún tươi', 15000.000, 3000.000, 55.00
  UNION ALL SELECT 3, 1, 'NL-DAUHU', 'Đậu hũ non & váng đậu', 12000.000, 2000.000, 50.00
  UNION ALL SELECT 3, 1, 'NL-VIEN-LAU', 'Bò viên, xúc xích & viên thả lẩu', 15000.000, 3000.000, 140.00
  UNION ALL SELECT 3, 1, 'NL-SURIMI', 'Thanh cua Nhật & chả cá Surimi', 10000.000, 2000.000, 160.00
  UNION ALL SELECT 3, 1, 'NL-NGO-KHOAI', 'Ngô ngọt & khoai môn', 12000.000, 2000.000, 45.00
  UNION ALL SELECT 3, 1, 'NL-GAO-HAN', 'Gạo dẻo Hàn Quốc', 12000.000, 2000.000, 45.00
  UNION ALL SELECT 3, 1, 'NL-MIEN-HAN', 'Miến khoai lang Hàn Quốc', 10000.000, 2000.000, 85.00
  UNION ALL SELECT 3, 1, 'NL-KHOAI-TAY', 'Khoai tây cọng đông lạnh', 15000.000, 3000.000, 65.00
  UNION ALL SELECT 3, 1, 'NL-TOKBOKKI', 'Bánh gạo Tokbokki', 12000.000, 2000.000, 75.00
  UNION ALL SELECT 3, 1, 'NL-HACAO', 'Há cảo tôm thịt Gyoza', 10000.000, 2000.000, 120.00
  UNION ALL SELECT 3, 1, 'NL-BOT-BANHXEO', 'Bột bánh xèo Hàn Quốc', 10000.000, 2000.000, 60.00
  UNION ALL SELECT 4, 3, 'NL-LAU-NAM', 'Nước cốt lẩu Nấm Thảo Mộc', 30000.000, 5000.000, 90.00
  UNION ALL SELECT 4, 3, 'NL-LAU-KIMCHI', 'Nước cốt lẩu Kim Chi', 30000.000, 5000.000, 90.00
  UNION ALL SELECT 4, 3, 'NL-LAU-GIAM', 'Nước dùng lẩu bò nhúng giấm', 30000.000, 5000.000, 80.00
  UNION ALL SELECT 4, 3, 'NL-LAU-RIEUCUA', 'Cốt lẩu Riêu Cua đồng', 30000.000, 5000.000, 110.00
  UNION ALL SELECT 4, 3, 'NL-LAU-TUXUYEN', 'Cốt lẩu Tứ Xuyên 2 ngăn', 30000.000, 5000.000, 115.00
  UNION ALL SELECT 5, 6, 'NL-DU-PEPSI', 'Pepsi Black lon 330ml', 180.000, 30.000, 12000.00
  UNION ALL SELECT 5, 6, 'NL-DU-SPRITE', 'Sprite lon 330ml', 180.000, 30.000, 12000.00
  UNION ALL SELECT 5, 6, 'NL-DU-HEINEKEN', 'Bia Heineken Silver lon', 180.000, 30.000, 22000.00
  UNION ALL SELECT 5, 6, 'NL-DU-IPA', 'Bia thủ công IPA chai', 150.000, 24.000, 35000.00
  UNION ALL SELECT 5, 6, 'NL-DU-SOJU-DAU', 'Soju Chamisul Dâu chai', 120.000, 20.000, 55000.00
  UNION ALL SELECT 5, 6, 'NL-DU-SOJU-TT', 'Soju Chum Churum chai', 120.000, 20.000, 50000.00
  UNION ALL SELECT 5, 6, 'NL-DU-CHOYA', 'Rượu mơ Choya chai', 100.000, 15.000, 95000.00
  UNION ALL SELECT 5, 6, 'NL-DU-MAKGEOLLI', 'Rượu gạo Makgeolli chai', 100.000, 15.000, 65000.00
  UNION ALL SELECT 5, 6, 'NL-DU-DASANI', 'Nước khoáng Dasani chai', 240.000, 40.000, 8000.00
  UNION ALL SELECT 5, 3, 'NL-DU-TRATRAICAY', 'Cốt trà & syrup trái cây pha chế', 40000.000, 5000.000, 60.00
) v
WHERE NOT EXISTS (SELECT 1 FROM `ingredient` i WHERE i.Code = v.Code);

-- =============================================================================
-- BẢNG CÔNG THỨC & ĐIỀU CHỈNH TÍNH LƯƠNG THEO CHẤM CÔNG
-- =============================================================================
CREATE TABLE IF NOT EXISTS `payroll_rule` (
  `RuleID` int NOT NULL AUTO_INCREMENT,
  `RestaurantID` int NOT NULL DEFAULT 1,
  `RoleCode` varchar(30) COLLATE utf8mb4_unicode_ci NOT NULL,
  `HourlyRate` decimal(12,2) NOT NULL DEFAULT 35000.00,
  `AllowancePerShift` decimal(12,2) NOT NULL DEFAULT 25000.00,
  `StandardDailyHours` decimal(4,2) NOT NULL DEFAULT 7.00,
  `OvertimeMultiplier` decimal(4,2) NOT NULL DEFAULT 1.50,
  `UpdatedBy` bigint(20) DEFAULT NULL,
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`RuleID`),
  UNIQUE KEY `uk_payroll_rule_role` (`RestaurantID`, `RoleCode`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `staff_payroll_adjustment` (
  `AdjustmentID` bigint(20) NOT NULL AUTO_INCREMENT,
  `StaffID` bigint(20) NOT NULL,
  `YearMonth` varchar(7) COLLATE utf8mb4_unicode_ci NOT NULL,
  `CustomHourlyRate` decimal(12,2) DEFAULT NULL,
  `Bonus` decimal(12,2) NOT NULL DEFAULT 0.00,
  `Deduction` decimal(12,2) NOT NULL DEFAULT 0.00,
  `Note` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `Status` varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'DRAFT',
  `UpdatedBy` bigint(20) DEFAULT NULL,
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`AdjustmentID`),
  UNIQUE KEY `uk_staff_payroll_month` (`StaffID`, `YearMonth`),
  CONSTRAINT `fk_payroll_adj_staff` FOREIGN KEY (`StaffID`) REFERENCES `staff` (`StaffID`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO `payroll_rule` (`RestaurantID`, `RoleCode`, `HourlyRate`, `AllowancePerShift`, `StandardDailyHours`, `OvertimeMultiplier`) VALUES
(1, 'Waiter', 35000.00, 25000.00, 6.00, 1.50),
(1, 'Cashier', 40000.00, 25000.00, 6.00, 1.50),
(1, 'Kitchen', 45000.00, 30000.00, 7.00, 1.50),
(1, 'RestaurantAdmin', 70000.00, 50000.00, 8.00, 1.50);


CREATE TABLE IF NOT EXISTS `supplier` (
  `SupplierID` int NOT NULL AUTO_INCREMENT,
  `RestaurantID` int NOT NULL DEFAULT 1,
  `Name` varchar(150) COLLATE utf8mb4_unicode_ci NOT NULL,
  `Phone` varchar(30) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `Email` varchar(120) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `Address` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `CategoryNote` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `IsActive` tinyint(1) NOT NULL DEFAULT 1,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`SupplierID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO `supplier` (`SupplierID`, `RestaurantID`, `Name`, `Phone`, `Email`, `Address`, `CategoryNote`, `IsActive`) VALUES
(1, 1, 'Công ty Thực phẩm Bò Mỹ An Phát', '0901223344', 'anphat.beef@bbqsupplier.vn', 'KCN Tân Bình, TP.HCM', 'Thịt bò Mỹ/Úc, thịt heo Iberico', 1),
(2, 1, 'Hải Sản Tươi Sống Biển Đông', '0903556677', 'haisan@biendong.vn', 'Chợ Bình Điền, Quận 8, TP.HCM', 'Tôm càng, mực lá, bạch tuộc, hàu, cá hồi', 1),
(3, 1, 'Nông Sản Đà Lạt Xanh', '0912889900', 'sales@dalatxanh.vn', 'Quận Thủ Đức, TP.HCM', 'Rau cuốn, cải thảo, nấm kim châm, nấm đùi gà', 1),
(4, 1, 'Đại Lý Đồ Uống & Gia Vị Sài Gòn', '0987654321', 'giaohang@saigondrink.vn', 'Quận 5, TP.HCM', 'Bia, nước ngọt, rượu Soju, nước cốt lẩu & gia vị', 1);

CREATE TABLE IF NOT EXISTS `cashier_shift` (
  `CashierShiftID` bigint(20) NOT NULL AUTO_INCREMENT,
  `RestaurantID` int NOT NULL DEFAULT 1,
  `OpenedBy` bigint(20) NOT NULL,
  `ClosedBy` bigint(20) DEFAULT NULL,
  `OpenedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `ClosedAt` datetime DEFAULT NULL,
  `OpeningCash` decimal(12,2) NOT NULL DEFAULT 0.00,
  `ExpectedCash` decimal(12,2) NOT NULL DEFAULT 0.00,
  `ExpectedBank` decimal(12,2) NOT NULL DEFAULT 0.00,
  `ExpectedCard` decimal(12,2) NOT NULL DEFAULT 0.00,
  `ExpectedVNPay` decimal(12,2) NOT NULL DEFAULT 0.00,
  `ActualCash` decimal(12,2) DEFAULT NULL,
  `CashVariance` decimal(12,2) DEFAULT NULL,
  `TotalOrders` int NOT NULL DEFAULT 0,
  `Status` enum('OPEN','CLOSED') NOT NULL DEFAULT 'OPEN',
  `Note` varchar(500) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  PRIMARY KEY (`CashierShiftID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SET @has_pref_promo = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='session' AND COLUMN_NAME='PreferredPromotionID');
SET @sql = IF(@has_pref_promo=0, 'ALTER TABLE `session` ADD COLUMN `PreferredPromotionID` bigint(20) DEFAULT NULL', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;
