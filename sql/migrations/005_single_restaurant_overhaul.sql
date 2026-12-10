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
INSERT IGNORE INTO `area` (`RestaurantID`, `Name`, `Description`, `AreaType`, `IsActive`) VALUES
(1, 'Khu vực thường', 'Khu vực sảnh chính phục vụ khách lẻ và nhóm nhỏ', 'NORMAL', 1),
(1, 'Khu VIP', 'Khu vực riêng tư yên tĩnh có phòng lạnh riêng', 'VIP', 1),
(1, 'Khu sân vườn', 'Không gian thoáng mát ngoài trời', 'GARDEN', 1);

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

