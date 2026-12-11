-- =============================================================================
-- HỆ THỐNG QUẢN LÝ NHÀ HÀNG LẨU NƯỚNG BBQ HUY BẢO (MÔ HÌNH 1 NHÀ HÀNG)
-- File: database_schema.sql
-- Mô tả: Cấu trúc cơ sở dữ liệu MySQL 8.0 hoàn chỉnh (khởi tạo mới từ đầu)
-- =============================================================================

CREATE DATABASE IF NOT EXISTS `quanlynhahang`
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;
USE `quanlynhahang`;

SET NAMES utf8mb4;
SET time_zone = '+07:00';

-- -----------------------------------------------------------------------------
-- 1. NHÓM NHÀ HÀNG, KHU VỰC, PHÒNG & BÀN
-- -----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS `restaurant` (
  `RestaurantID` bigint(20) NOT NULL AUTO_INCREMENT,
  `Name` varchar(255) NOT NULL,
  `Logo` mediumtext DEFAULT NULL,
  `Description` longtext DEFAULT NULL,
  `Address` varchar(500) NOT NULL,
  `Phone` varchar(20) NOT NULL,
  `TaxCode` varchar(30) NOT NULL,
  `BussinessStartHour` time NOT NULL DEFAULT '17:00:00',
  `ClosingHour` time NOT NULL DEFAULT '01:00:00',
  `KitchenCloseHour` time NOT NULL DEFAULT '23:00:00',
  `VATRate` decimal(5,2) NOT NULL DEFAULT 8.00,
  `ServiceFeeRate` decimal(5,2) NOT NULL DEFAULT 5.00,
  `Status` tinyint(4) NOT NULL DEFAULT 1,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`RestaurantID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `area` (
  `AreaID` bigint(20) NOT NULL AUTO_INCREMENT,
  `RestaurantID` bigint(20) NOT NULL DEFAULT 1,
  `Name` varchar(255) NOT NULL,
  `Description` varchar(500) DEFAULT NULL,
  `AreaType` varchar(50) NOT NULL DEFAULT 'NORMAL' COMMENT 'NORMAL | VIP | GARDEN | OUTDOOR | PRIVATE_ROOM | FLOOR',
  `IsActive` tinyint(4) NOT NULL DEFAULT 1,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`AreaID`),
  UNIQUE KEY `UQ_Area_Name` (`RestaurantID`, `Name`),
  CONSTRAINT `FK_Area_Restaurant` FOREIGN KEY (`RestaurantID`) REFERENCES `restaurant` (`RestaurantID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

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

CREATE TABLE IF NOT EXISTS `table` (
  `TableID` bigint(20) NOT NULL AUTO_INCREMENT,
  `AreaID` bigint(20) NOT NULL,
  `RoomID` bigint(20) DEFAULT NULL COMMENT 'NULL nếu bàn nằm trực tiếp trong khu vực',
  `Name` varchar(100) NOT NULL,
  `Capacity` int(11) NOT NULL DEFAULT 4,
  `QRCode` varchar(255) NOT NULL,
  `TableStatus` tinyint(4) NOT NULL DEFAULT 0 COMMENT '0: Trống, 1: Đang phục vụ, 2: Bảo trì/Khóa',
  `IsActive` tinyint(4) NOT NULL DEFAULT 1,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`TableID`),
  UNIQUE KEY `UQ_Table_Name` (`AreaID`, `Name`),
  UNIQUE KEY `UQ_Table_QRCode` (`QRCode`),
  KEY `FK_Table_Room` (`RoomID`),
  CONSTRAINT `FK_Table_Area` FOREIGN KEY (`AreaID`) REFERENCES `area` (`AreaID`),
  CONSTRAINT `FK_Table_Room` FOREIGN KEY (`RoomID`) REFERENCES `room` (`RoomID`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 2. NHÓM NHÂN VIÊN, PHÂN QUYỀN & CHẤM CÔNG WI-FI IP
-- -----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS `role` (
  `RoleID` bigint(20) NOT NULL AUTO_INCREMENT,
  `RoleCode` varchar(50) NOT NULL,
  `RoleName` varchar(100) NOT NULL,
  `Description` longtext DEFAULT NULL,
  `IsActive` tinyint(4) NOT NULL DEFAULT 1,
  PRIMARY KEY (`RoleID`),
  UNIQUE KEY `UQ_Role_RoleCode` (`RoleCode`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `staff` (
  `StaffID` bigint(20) NOT NULL AUTO_INCREMENT,
  `RestaurantID` bigint(20) NOT NULL DEFAULT 1,
  `RoleID` bigint(20) NOT NULL,
  `FullName` varchar(255) NOT NULL,
  `Phone` varchar(20) NOT NULL,
  `Email` varchar(255) DEFAULT NULL,
  `Username` varchar(100) NOT NULL,
  `PasswordHash` varchar(255) NOT NULL,
  `Status` tinyint(4) NOT NULL DEFAULT 1,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`StaffID`),
  UNIQUE KEY `UQ_Staff_Username` (`Username`),
  KEY `FK_Staff_Role` (`RoleID`),
  KEY `FK_Staff_Restaurant` (`RestaurantID`),
  CONSTRAINT `FK_Staff_Restaurant` FOREIGN KEY (`RestaurantID`) REFERENCES `restaurant` (`RestaurantID`),
  CONSTRAINT `FK_Staff_Role` FOREIGN KEY (`RoleID`) REFERENCES `role` (`RoleID`)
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
  UNIQUE KEY `UQ_WifiIP_Address` (`RestaurantID`, `IPAddress`),
  KEY `FK_WifiIP_Staff` (`CreatedBy`),
  CONSTRAINT `FK_WifiIP_Restaurant` FOREIGN KEY (`RestaurantID`) REFERENCES `restaurant` (`RestaurantID`),
  CONSTRAINT `FK_WifiIP_Staff` FOREIGN KEY (`CreatedBy`) REFERENCES `staff` (`StaffID`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `attendance` (
  `AttendanceID` bigint(20) NOT NULL AUTO_INCREMENT,
  `StaffID` bigint(20) NOT NULL,
  `AssignedAreaID` bigint(20) DEFAULT NULL,
  `ShiftID` bigint(20) DEFAULT NULL,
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
  PRIMARY KEY (`AttendanceID`),
  KEY `idx_attendance_staff_date` (`StaffID`, `WorkDate`),
  KEY `idx_attendance_status` (`Status`, `WorkDate`),
  CONSTRAINT `FK_Attendance_Staff` FOREIGN KEY (`StaffID`) REFERENCES `staff` (`StaffID`),
  CONSTRAINT `FK_Attendance_Reviewer` FOREIGN KEY (`ReviewedBy`) REFERENCES `staff` (`StaffID`) ON DELETE SET NULL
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
  PRIMARY KEY (`HistoryID`),
  KEY `FK_AttHist_Attendance` (`AttendanceID`),
  KEY `FK_AttHist_Staff` (`ChangedBy`),
  CONSTRAINT `FK_AttHist_Attendance` FOREIGN KEY (`AttendanceID`) REFERENCES `attendance` (`AttendanceID`) ON DELETE CASCADE,
  CONSTRAINT `FK_AttHist_Staff` FOREIGN KEY (`ChangedBy`) REFERENCES `staff` (`StaffID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 3. NHÓM THỰC ĐƠN & BIẾN THỂ MÓN ĂN (OPTION GROUP / OPTION VALUE)
-- -----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS `category` (
  `CategoryID` bigint(20) NOT NULL AUTO_INCREMENT,
  `RestaurantID` bigint(20) NOT NULL DEFAULT 1,
  `Name` varchar(255) NOT NULL,
  `Description` varchar(500) DEFAULT NULL,
  `IsActive` tinyint(4) NOT NULL DEFAULT 1,
  PRIMARY KEY (`CategoryID`),
  UNIQUE KEY `UQ_Category` (`RestaurantID`, `Name`),
  CONSTRAINT `FK_Category_Restaurant` FOREIGN KEY (`RestaurantID`) REFERENCES `restaurant` (`RestaurantID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `menuitem` (
  `MenuItemID` bigint(20) NOT NULL AUTO_INCREMENT,
  `RestaurantID` bigint(20) NOT NULL DEFAULT 1,
  `CategoryID` bigint(20) NOT NULL,
  `Name` varchar(255) NOT NULL,
  `Unit` varchar(50) NOT NULL DEFAULT 'Phần',
  `Description` longtext DEFAULT NULL,
  `BasePrice` decimal(18,2) NOT NULL,
  `url_Image` varchar(500) DEFAULT NULL,
  `IsActive` tinyint(4) NOT NULL DEFAULT 1,
  `IsAvailable` tinyint(4) NOT NULL DEFAULT 1,
  `StockQuantity` decimal(10,3) DEFAULT NULL COMMENT 'NULL: kiểm tra theo định lượng/không giới hạn',
  `LowStockThreshold` decimal(10,3) NOT NULL DEFAULT 5.000,
  `IsWeightBased` tinyint(4) NOT NULL DEFAULT 0,
  `OutOfStockReason` varchar(255) DEFAULT NULL,
  `OutOfStockUpdatedBy` bigint(20) DEFAULT NULL,
  `OutOfStockUpdatedAt` datetime DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`MenuItemID`),
  UNIQUE KEY `UQ_MenuItem` (`RestaurantID`, `Name`),
  KEY `FK_MenuItem_Category` (`CategoryID`),
  CONSTRAINT `FK_MenuItem_Restaurant` FOREIGN KEY (`RestaurantID`) REFERENCES `restaurant` (`RestaurantID`),
  CONSTRAINT `FK_MenuItem_Category` FOREIGN KEY (`CategoryID`) REFERENCES `category` (`CategoryID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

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
  PRIMARY KEY (`OptionGroupID`),
  CONSTRAINT `FK_OptionGroup_Restaurant` FOREIGN KEY (`RestaurantID`) REFERENCES `restaurant` (`RestaurantID`)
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
  PRIMARY KEY (`MenuItemID`, `OptionGroupID`),
  KEY `FK_MIOG_OptionGroup` (`OptionGroupID`),
  CONSTRAINT `FK_MIOG_MenuItem` FOREIGN KEY (`MenuItemID`) REFERENCES `menuitem` (`MenuItemID`) ON DELETE CASCADE,
  CONSTRAINT `FK_MIOG_OptionGroup` FOREIGN KEY (`OptionGroupID`) REFERENCES `option_group` (`OptionGroupID`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 4. NHÓM PHIÊN BÀN, CHUYỂN/GỘP/TÁCH BÀN & ORDER
-- -----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS `session` (
  `SessionID` bigint(20) NOT NULL AUTO_INCREMENT,
  `TableID` bigint(20) NOT NULL,
  `SessionToken` varchar(255) NOT NULL,
  `JoinCode` varchar(20) NOT NULL,
  `Status` tinyint(4) NOT NULL DEFAULT 0 COMMENT '0: Chờ mở bàn, 1: Đang phục vụ, 2: Đã đóng',
  `GuestCount` int(11) NOT NULL DEFAULT 2,
  `NeedStaffSupport` tinyint(4) NOT NULL DEFAULT 0,
  `SupportNote` varchar(255) DEFAULT NULL,
  `MergedIntoSessionID` bigint(20) DEFAULT NULL,
  `PreferredPromotionID` bigint(20) DEFAULT NULL,
  `StartTime` datetime NOT NULL DEFAULT current_timestamp(),
  `EndTime` datetime DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`SessionID`),
  UNIQUE KEY `UQ_Session_SessionToken` (`SessionToken`),
  UNIQUE KEY `UQ_Session_JoinCode` (`JoinCode`),
  KEY `FK_Session_Table` (`TableID`),
  KEY `idx_session_status_created` (`Status`, `CreatedAt`),
  CONSTRAINT `FK_Session_Table` FOREIGN KEY (`TableID`) REFERENCES `table` (`TableID`),
  CONSTRAINT `FK_Session_Merged` FOREIGN KEY (`MergedIntoSessionID`) REFERENCES `session` (`SessionID`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `session_table` (
  `SessionTableID` bigint(20) NOT NULL AUTO_INCREMENT,
  `SessionID` bigint(20) NOT NULL,
  `TableID` bigint(20) NOT NULL,
  `RoleType` enum('PRIMARY','MERGED') NOT NULL DEFAULT 'PRIMARY',
  `JoinedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `ReleasedAt` datetime DEFAULT NULL,
  PRIMARY KEY (`SessionTableID`),
  KEY `FK_SessionTable_Session` (`SessionID`),
  KEY `FK_SessionTable_Table` (`TableID`),
  CONSTRAINT `FK_SessionTable_Session` FOREIGN KEY (`SessionID`) REFERENCES `session` (`SessionID`) ON DELETE CASCADE,
  CONSTRAINT `FK_SessionTable_Table` FOREIGN KEY (`TableID`) REFERENCES `table` (`TableID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `sessionparticipant` (
  `ParticipantID` bigint(20) NOT NULL AUTO_INCREMENT,
  `SessionID` bigint(20) NOT NULL,
  `JoinedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `Status` tinyint(4) NOT NULL DEFAULT 1,
  `GuestName` varchar(100) NOT NULL,
  PRIMARY KEY (`ParticipantID`),
  KEY `FK_SessionParticipant_Session` (`SessionID`),
  CONSTRAINT `FK_SessionParticipant_Session` FOREIGN KEY (`SessionID`) REFERENCES `session` (`SessionID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `table_transfer_history` (
  `TransferID` bigint(20) NOT NULL AUTO_INCREMENT,
  `SessionID` bigint(20) NOT NULL,
  `FromTableID` bigint(20) NOT NULL,
  `ToTableID` bigint(20) NOT NULL,
  `StaffID` bigint(20) NOT NULL,
  `Reason` varchar(500) DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`TransferID`),
  CONSTRAINT `FK_Transfer_Session` FOREIGN KEY (`SessionID`) REFERENCES `session` (`SessionID`),
  CONSTRAINT `FK_Transfer_FromTable` FOREIGN KEY (`FromTableID`) REFERENCES `table` (`TableID`),
  CONSTRAINT `FK_Transfer_ToTable` FOREIGN KEY (`ToTableID`) REFERENCES `table` (`TableID`),
  CONSTRAINT `FK_Transfer_Staff` FOREIGN KEY (`StaffID`) REFERENCES `staff` (`StaffID`)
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
  PRIMARY KEY (`MergeID`),
  CONSTRAINT `FK_Merge_TargetSession` FOREIGN KEY (`TargetSessionID`) REFERENCES `session` (`SessionID`),
  CONSTRAINT `FK_Merge_SourceSession` FOREIGN KEY (`SourceSessionID`) REFERENCES `session` (`SessionID`),
  CONSTRAINT `FK_Merge_Staff` FOREIGN KEY (`StaffID`) REFERENCES `staff` (`StaffID`)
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
  PRIMARY KEY (`SplitID`),
  CONSTRAINT `FK_Split_SourceSession` FOREIGN KEY (`SourceSessionID`) REFERENCES `session` (`SessionID`),
  CONSTRAINT `FK_Split_TargetSession` FOREIGN KEY (`TargetSessionID`) REFERENCES `session` (`SessionID`),
  CONSTRAINT `FK_Split_Staff` FOREIGN KEY (`StaffID`) REFERENCES `staff` (`StaffID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `promotion` (
  `PromotionID` bigint(20) NOT NULL AUTO_INCREMENT,
  `RestaurantID` bigint(20) NOT NULL DEFAULT 1,
  `Name` varchar(255) NOT NULL,
  `Description` varchar(500) DEFAULT NULL,
  `ApplyLevel` enum('INVOICE','MENU_ITEM','CATEGORY') NOT NULL DEFAULT 'INVOICE',
  `DiscountType` varchar(20) NOT NULL,
  `DiscountValue` decimal(18,2) NOT NULL,
  `TargetCategoryID` bigint(20) DEFAULT NULL,
  `MinOrderAmount` decimal(18,2) NOT NULL DEFAULT 0.00,
  `MinItemQuantity` int(11) NOT NULL DEFAULT 1,
  `MaxDiscountAmount` decimal(18,2) DEFAULT NULL,
  `StartDate` datetime NOT NULL,
  `EndDate` datetime NOT NULL,
  `IsActive` tinyint(4) NOT NULL DEFAULT 1,
  `MaxUsage` int(11) DEFAULT NULL,
  `UsedCount` int(11) NOT NULL DEFAULT 0,
  `Version` int(11) NOT NULL DEFAULT 0,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`PromotionID`),
  KEY `FK_Promotion_Restaurant` (`RestaurantID`),
  KEY `FK_Promotion_Category` (`TargetCategoryID`),
  CONSTRAINT `FK_Promotion_Restaurant` FOREIGN KEY (`RestaurantID`) REFERENCES `restaurant` (`RestaurantID`),
  CONSTRAINT `FK_Promotion_Category` FOREIGN KEY (`TargetCategoryID`) REFERENCES `category` (`CategoryID`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `promotion_menuitem` (
  `PromotionID` bigint(20) NOT NULL,
  `MenuItemID` bigint(20) NOT NULL,
  PRIMARY KEY (`PromotionID`, `MenuItemID`),
  CONSTRAINT `FK_PromoMap_Promo` FOREIGN KEY (`PromotionID`) REFERENCES `promotion` (`PromotionID`) ON DELETE CASCADE,
  CONSTRAINT `FK_PromoMap_Item` FOREIGN KEY (`MenuItemID`) REFERENCES `menuitem` (`MenuItemID`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `order` (
  `OrderID` bigint(20) NOT NULL AUTO_INCREMENT,
  `SessionID` bigint(20) NOT NULL,
  `SourceTableID` bigint(20) DEFAULT NULL COMMENT 'Bàn gốc tạo order (dùng khi gộp bàn để truy vết)',
  `ParticipantID` bigint(20) NOT NULL,
  `OrderNumber` varchar(50) NOT NULL,
  `CreatedByStaffID` bigint(20) DEFAULT NULL,
  `Status` tinyint(4) NOT NULL DEFAULT 0 COMMENT '0: Chờ xác nhận, 1: Đã xác nhận, 2: Đã hủy, 3: Chờ thanh toán',
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`OrderID`),
  KEY `FK_Order_Session` (`SessionID`),
  KEY `FK_Order_Participant` (`ParticipantID`),
  KEY `FK_Order_Staff` (`CreatedByStaffID`),
  CONSTRAINT `FK_Order_Session` FOREIGN KEY (`SessionID`) REFERENCES `session` (`SessionID`),
  CONSTRAINT `FK_Order_Participant` FOREIGN KEY (`ParticipantID`) REFERENCES `sessionparticipant` (`ParticipantID`),
  CONSTRAINT `FK_Order_Staff` FOREIGN KEY (`CreatedByStaffID`) REFERENCES `staff` (`StaffID`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `orderline` (
  `OrderLineID` bigint(20) NOT NULL AUTO_INCREMENT,
  `OrderID` bigint(20) NOT NULL,
  `MenuItemID` bigint(20) NOT NULL,
  `PromotionID` bigint(20) DEFAULT NULL,
  `Quantity` decimal(10,3) NOT NULL,
  `BaseUnitPrice` decimal(18,2) NOT NULL DEFAULT 0.00,
  `OptionsTotalPrice` decimal(18,2) NOT NULL DEFAULT 0.00,
  `UnitPrice` decimal(18,2) NOT NULL COMMENT 'Giá cuối = BaseUnitPrice + OptionsTotalPrice (Snapshot)',
  `LineTotal` decimal(18,2) NOT NULL,
  `DiscountApplied` decimal(18,2) NOT NULL DEFAULT 0.00,
  `Note` varchar(500) DEFAULT NULL,
  `Status` tinyint(4) NOT NULL DEFAULT 0 COMMENT '0: Chờ XN, 1: Chờ cân, 2: Đã tiếp nhận, 3: Đã hủy, 4: Đang chế biến, 5: Hoàn thành, 6: Đã phục vụ',
  `HandledByStaffID` bigint(20) DEFAULT NULL,
  `CancelledAt` datetime DEFAULT NULL,
  `CancelledBy` bigint(20) DEFAULT NULL,
  `CancelReason` varchar(500) DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`OrderLineID`),
  KEY `FK_OrderLine_Order` (`OrderID`),
  KEY `FK_OrderLine_MenuItem` (`MenuItemID`),
  KEY `FK_OrderLine_Promotion` (`PromotionID`),
  CONSTRAINT `FK_OrderLine_Order` FOREIGN KEY (`OrderID`) REFERENCES `order` (`OrderID`),
  CONSTRAINT `FK_OrderLine_MenuItem` FOREIGN KEY (`MenuItemID`) REFERENCES `menuitem` (`MenuItemID`),
  CONSTRAINT `FK_OrderLine_Promotion` FOREIGN KEY (`PromotionID`) REFERENCES `promotion` (`PromotionID`) ON DELETE SET NULL,
  CONSTRAINT `FK_OrderLine_CancelledStaff` FOREIGN KEY (`CancelledBy`) REFERENCES `staff` (`StaffID`) ON DELETE SET NULL,
  CONSTRAINT `FK_OrderLine_HandledStaff` FOREIGN KEY (`HandledByStaffID`) REFERENCES `staff` (`StaffID`) ON DELETE SET NULL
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
  KEY `FK_OLO_OrderLine` (`OrderLineID`),
  CONSTRAINT `FK_OLO_OrderLine` FOREIGN KEY (`OrderLineID`) REFERENCES `orderline` (`OrderLineID`) ON DELETE CASCADE,
  CONSTRAINT `FK_OLO_Group` FOREIGN KEY (`OptionGroupID`) REFERENCES `option_group` (`OptionGroupID`) ON DELETE SET NULL,
  CONSTRAINT `FK_OLO_Value` FOREIGN KEY (`OptionValueID`) REFERENCES `option_value` (`OptionValueID`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 5. NHÓM HÓA ĐƠN & THANH TOÁN
-- -----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS `invoice` (
  `InvoiceID` bigint(20) NOT NULL AUTO_INCREMENT,
  `SessionID` bigint(20) NOT NULL,
  `RestaurantID` bigint(20) NOT NULL DEFAULT 1,
  `PromotionID` bigint(20) DEFAULT NULL,
  `InvoiceNumber` varchar(50) NOT NULL,
  `InvoiceDate` datetime NOT NULL DEFAULT current_timestamp(),
  `SubTotal` decimal(18,2) NOT NULL,
  `VATAmount` decimal(18,2) NOT NULL,
  `ServiceFeeAmount` decimal(18,2) NOT NULL,
  `DiscountAmount` decimal(18,2) NOT NULL DEFAULT 0.00,
  `TotalAmount` decimal(18,2) NOT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`InvoiceID`),
  UNIQUE KEY `UQ_Invoice_SessionID` (`SessionID`),
  UNIQUE KEY `UQ_Invoice_InvoiceNumber` (`InvoiceNumber`),
  KEY `FK_Invoice_Promotion` (`PromotionID`),
  CONSTRAINT `FK_Invoice_Session` FOREIGN KEY (`SessionID`) REFERENCES `session` (`SessionID`),
  CONSTRAINT `FK_Invoice_Restaurant` FOREIGN KEY (`RestaurantID`) REFERENCES `restaurant` (`RestaurantID`),
  CONSTRAINT `FK_Invoice_Promotion` FOREIGN KEY (`PromotionID`) REFERENCES `promotion` (`PromotionID`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `invoiceline` (
  `InvoiceLineID` bigint(20) NOT NULL AUTO_INCREMENT,
  `InvoiceID` bigint(20) NOT NULL,
  `OrderLineID` bigint(20) NOT NULL,
  `ItemNameSnapshot` varchar(255) NOT NULL,
  `OptionsSnapshot` text DEFAULT NULL,
  `Quantity` decimal(10,3) NOT NULL,
  `UnitPrice` decimal(18,2) NOT NULL,
  `Amount` decimal(18,2) NOT NULL,
  PRIMARY KEY (`InvoiceLineID`),
  UNIQUE KEY `UQ_InvoiceLine` (`InvoiceID`, `OrderLineID`),
  CONSTRAINT `FK_InvoiceLine_Invoice` FOREIGN KEY (`InvoiceID`) REFERENCES `invoice` (`InvoiceID`),
  CONSTRAINT `FK_InvoiceLine_OrderLine` FOREIGN KEY (`OrderLineID`) REFERENCES `orderline` (`OrderLineID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `payment` (
  `PaymentID` bigint(20) NOT NULL AUTO_INCREMENT,
  `InvoiceID` bigint(20) NOT NULL,
  `Amount` decimal(18,2) NOT NULL,
  `PaymentMethod` varchar(50) NOT NULL,
  `Status` tinyint(4) NOT NULL,
  `TransactionNo` varchar(255) DEFAULT NULL,
  `PaidAt` datetime DEFAULT NULL,
  `Note` varchar(500) DEFAULT NULL,
  PRIMARY KEY (`PaymentID`),
  UNIQUE KEY `UQ_Payment_Invoice` (`InvoiceID`),
  CONSTRAINT `FK_Payment_Invoice` FOREIGN KEY (`InvoiceID`) REFERENCES `invoice` (`InvoiceID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 6. NHÓM KHO NGUYÊN LIỆU, ĐỊNH LƯỢNG (RECIPE) & YÊU CẦU NHẬP KHO
-- -----------------------------------------------------------------------------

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
  UNIQUE KEY `UQ_Ingredient_Code` (`Code`),
  KEY `FK_Ing_Cat` (`CategoryID`),
  KEY `FK_Ing_Unit` (`UnitID`),
  CONSTRAINT `CHK_Ing_NonNeg` CHECK (`ActualStock` >= 0 AND `ReservedStock` >= 0),
  CONSTRAINT `FK_Ing_Cat` FOREIGN KEY (`CategoryID`) REFERENCES `ingredient_category` (`IngredientCategoryID`),
  CONSTRAINT `FK_Ing_Unit` FOREIGN KEY (`UnitID`) REFERENCES `unit` (`UnitID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `recipe` (
  `RecipeID` bigint(20) NOT NULL AUTO_INCREMENT,
  `MenuItemID` bigint(20) NOT NULL,
  `Note` varchar(500) DEFAULT NULL,
  `UpdatedAt` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`RecipeID`),
  UNIQUE KEY `UQ_Recipe_MenuItem` (`MenuItemID`),
  CONSTRAINT `FK_Recipe_MenuItem` FOREIGN KEY (`MenuItemID`) REFERENCES `menuitem` (`MenuItemID`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `recipe_ingredient` (
  `RecipeIngredientID` bigint(20) NOT NULL AUTO_INCREMENT,
  `RecipeID` bigint(20) NOT NULL,
  `IngredientID` bigint(20) NOT NULL,
  `OptionValueID` bigint(20) DEFAULT NULL COMMENT 'NULL: công thức gốc; NOT NULL: định lượng riêng theo option/size/topping',
  `QuantityRequired` decimal(12,3) NOT NULL,
  `UnitID` bigint(20) NOT NULL,
  PRIMARY KEY (`RecipeIngredientID`),
  KEY `FK_RI_Recipe` (`RecipeID`),
  KEY `FK_RI_Ingredient` (`IngredientID`),
  KEY `FK_RI_OptionValue` (`OptionValueID`),
  CONSTRAINT `FK_RI_Recipe` FOREIGN KEY (`RecipeID`) REFERENCES `recipe` (`RecipeID`) ON DELETE CASCADE,
  CONSTRAINT `FK_RI_Ingredient` FOREIGN KEY (`IngredientID`) REFERENCES `ingredient` (`IngredientID`),
  CONSTRAINT `FK_RI_OptionValue` FOREIGN KEY (`OptionValueID`) REFERENCES `option_value` (`OptionValueID`) ON DELETE CASCADE,
  CONSTRAINT `FK_RI_Unit` FOREIGN KEY (`UnitID`) REFERENCES `unit` (`UnitID`)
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
  PRIMARY KEY (`TransactionID`),
  KEY `idx_invtx_ing_time` (`IngredientID`, `CreatedAt`),
  CONSTRAINT `FK_InvTx_Ing` FOREIGN KEY (`IngredientID`) REFERENCES `ingredient` (`IngredientID`),
  CONSTRAINT `FK_InvTx_Staff` FOREIGN KEY (`StaffID`) REFERENCES `staff` (`StaffID`) ON DELETE SET NULL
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
  UNIQUE KEY `UQ_PR_Code` (`RequestCode`),
  CONSTRAINT `FK_PR_ReqStaff` FOREIGN KEY (`RequestedBy`) REFERENCES `staff` (`StaffID`),
  CONSTRAINT `FK_PR_RevStaff` FOREIGN KEY (`ReviewedBy`) REFERENCES `staff` (`StaffID`) ON DELETE SET NULL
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
  PRIMARY KEY (`DetailID`),
  CONSTRAINT `FK_PRD_Req` FOREIGN KEY (`RequestID`) REFERENCES `purchase_request` (`RequestID`) ON DELETE CASCADE,
  CONSTRAINT `FK_PRD_Ing` FOREIGN KEY (`IngredientID`) REFERENCES `ingredient` (`IngredientID`),
  CONSTRAINT `FK_PRD_Unit` FOREIGN KEY (`UnitID`) REFERENCES `unit` (`UnitID`)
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
  UNIQUE KEY `UQ_SR_Code` (`ReceiptCode`),
  CONSTRAINT `FK_SR_PR` FOREIGN KEY (`PurchaseRequestID`) REFERENCES `purchase_request` (`RequestID`) ON DELETE SET NULL,
  CONSTRAINT `FK_SR_Staff` FOREIGN KEY (`CreatedBy`) REFERENCES `staff` (`StaffID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `stock_receipt_detail` (
  `DetailID` bigint(20) NOT NULL AUTO_INCREMENT,
  `ReceiptID` bigint(20) NOT NULL,
  `IngredientID` bigint(20) NOT NULL,
  `Quantity` decimal(12,3) NOT NULL,
  `UnitCost` decimal(18,2) NOT NULL DEFAULT 0.00,
  `ExpiryDate` date DEFAULT NULL,
  PRIMARY KEY (`DetailID`),
  CONSTRAINT `FK_SRD_Receipt` FOREIGN KEY (`ReceiptID`) REFERENCES `stock_receipt` (`ReceiptID`) ON DELETE CASCADE,
  CONSTRAINT `FK_SRD_Ing` FOREIGN KEY (`IngredientID`) REFERENCES `ingredient` (`IngredientID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 7. NHÓM DỤNG CỤ & TÀI SẢN NHÀ HÀNG (TÁCH BIỆT VỚI NGUYÊN LIỆU)
-- -----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS `asset_category` (
  `AssetCategoryID` bigint(20) NOT NULL AUTO_INCREMENT,
  `GroupType` enum('SERVICE','KITCHEN','EQUIPMENT') NOT NULL COMMENT 'SERVICE: Dụng cụ phục vụ, KITCHEN: Dụng cụ bếp, EQUIPMENT: Thiết bị',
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
  UNIQUE KEY `UQ_Asset_Code` (`AssetCode`),
  CONSTRAINT `FK_Asset_Cat` FOREIGN KEY (`CategoryID`) REFERENCES `asset_category` (`AssetCategoryID`),
  CONSTRAINT `FK_Asset_Area` FOREIGN KEY (`LocationAreaID`) REFERENCES `area` (`AreaID`) ON DELETE SET NULL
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
  PRIMARY KEY (`AssetTxID`),
  CONSTRAINT `FK_AssetTx_Asset` FOREIGN KEY (`AssetID`) REFERENCES `restaurant_asset` (`AssetID`) ON DELETE CASCADE,
  CONSTRAINT `FK_AssetTx_Staff` FOREIGN KEY (`StaffID`) REFERENCES `staff` (`StaffID`)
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
  PRIMARY KEY (`MaintenanceID`),
  CONSTRAINT `FK_AssetMaint_Asset` FOREIGN KEY (`AssetID`) REFERENCES `restaurant_asset` (`AssetID`) ON DELETE CASCADE,
  CONSTRAINT `FK_AssetMaint_Staff` FOREIGN KEY (`ReportedBy`) REFERENCES `staff` (`StaffID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 8. NHÓM THÔNG BÁO & NHẬT KÝ HOẠT ĐỘNG
-- -----------------------------------------------------------------------------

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
  PRIMARY KEY (`NotificationID`),
  KEY `idx_notif_role_read` (`TargetRole`, `IsRead`, `CreatedAt`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `activitylog` (
  `LogID` bigint(20) NOT NULL AUTO_INCREMENT,
  `RestaurantID` bigint(20) NOT NULL DEFAULT 1,
  `StaffID` bigint(20) DEFAULT NULL,
  `ActorType` varchar(30) NOT NULL COMMENT 'RestaurantAdmin | Waiter | Cashier | Kitchen | Guest | System',
  `ActorName` varchar(255) NOT NULL,
  `EntityType` varchar(50) NOT NULL,
  `EntityID` bigint(20) DEFAULT NULL,
  `Action` varchar(100) NOT NULL,
  `Severity` varchar(20) NOT NULL DEFAULT 'INFO',
  `Description` varchar(500) NOT NULL,
  `OldValue` json DEFAULT NULL,
  `NewValue` json DEFAULT NULL,
  `IPAddress` varchar(45) DEFAULT NULL,
  `Timestamp` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`LogID`),
  KEY `idx_activitylog_restaurant_time` (`RestaurantID`, `Timestamp`),
  KEY `idx_activitylog_actor` (`ActorType`, `Timestamp`),
  KEY `idx_activitylog_staff` (`StaffID`, `Timestamp`),
  KEY `idx_activitylog_entity` (`EntityType`, `EntityID`),
  CONSTRAINT `FK_ActivityLog_Restaurant` FOREIGN KEY (`RestaurantID`) REFERENCES `restaurant` (`RestaurantID`) ON DELETE CASCADE,
  CONSTRAINT `FK_ActivityLog_Staff` FOREIGN KEY (`StaffID`) REFERENCES `staff` (`StaffID`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 10. CA LÀM VIỆC & ĐĂNG KÝ LỊCH LÀM THEO KHU VỰC
-- -----------------------------------------------------------------------------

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


-- =============================================================================
-- DỮ LIỆU MẪU KHỞI TẠO (SEED DATA)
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
