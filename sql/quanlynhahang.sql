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
  `MinStaffPerDay` int NOT NULL DEFAULT 5,
  `MaxStaffPerDay` int NOT NULL DEFAULT 12,
  `MinDaysPerWeek` int NOT NULL DEFAULT 4,
  `ShiftRegMondayOnly` tinyint(1) NOT NULL DEFAULT 1,
  `ShiftRegOpenStart` varchar(5) NOT NULL DEFAULT '06:00',
  `ShiftRegOpenEnd` varchar(5) NOT NULL DEFAULT '12:00',
  `ShiftRegForceOpen` tinyint(1) NOT NULL DEFAULT 0,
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
  `MaxStaff` int(11) NOT NULL DEFAULT 4 COMMENT 'Số nhân viên phục vụ/thu ngân tối đa trong 1 ca tại khu vực',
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
  `LateMinutes` int(11) NOT NULL DEFAULT 0,
  `EarlyLeaveMinutes` int(11) NOT NULL DEFAULT 0,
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

CREATE TABLE IF NOT EXISTS `table_operation_history` (
  `OperationID` bigint(20) NOT NULL AUTO_INCREMENT,
  `OperationType` enum('TRANSFER','MERGE') NOT NULL,
  `SourceSessionID` bigint(20) NOT NULL,
  `TargetSessionID` bigint(20) DEFAULT NULL,
  `FromTableID` bigint(20) NOT NULL,
  `ToTableID` bigint(20) NOT NULL,
  `StaffID` bigint(20) NOT NULL,
  `MovedOrderCount` int(11) NOT NULL DEFAULT 0,
  `Details` json DEFAULT NULL,
  `Reason` varchar(500) DEFAULT NULL,
  `CreatedAt` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`OperationID`),
  KEY `idx_table_op_type_time` (`OperationType`, `CreatedAt`),
  CONSTRAINT `FK_TableOp_SourceSession` FOREIGN KEY (`SourceSessionID`) REFERENCES `session` (`SessionID`),
  CONSTRAINT `FK_TableOp_TargetSession` FOREIGN KEY (`TargetSessionID`) REFERENCES `session` (`SessionID`),
  CONSTRAINT `FK_TableOp_FromTable` FOREIGN KEY (`FromTableID`) REFERENCES `table` (`TableID`),
  CONSTRAINT `FK_TableOp_ToTable` FOREIGN KEY (`ToTableID`) REFERENCES `table` (`TableID`),
  CONSTRAINT `FK_TableOp_Staff` FOREIGN KEY (`StaffID`) REFERENCES `staff` (`StaffID`)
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

CREATE TABLE IF NOT EXISTS `ingredient` (
  `IngredientID` bigint(20) NOT NULL AUTO_INCREMENT,
  `CategoryName` varchar(100) NOT NULL DEFAULT 'Thịt tươi sống',
  `UnitCode` varchar(20) NOT NULL DEFAULT 'g',
  `UnitName` varchar(50) NOT NULL DEFAULT 'Gram',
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
  KEY `idx_ing_cat` (`CategoryName`),
  CONSTRAINT `CHK_Ing_NonNeg` CHECK (`ActualStock` >= 0 AND `ReservedStock` >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `recipe_ingredient` (
  `RecipeIngredientID` bigint(20) NOT NULL AUTO_INCREMENT,
  `MenuItemID` bigint(20) NOT NULL,
  `IngredientID` bigint(20) NOT NULL,
  `OptionValueID` bigint(20) DEFAULT NULL COMMENT 'NULL: công thức gốc; NOT NULL: định lượng riêng theo option/size/topping',
  `QuantityRequired` decimal(12,3) NOT NULL,
  `UnitCode` varchar(20) NOT NULL DEFAULT 'g',
  PRIMARY KEY (`RecipeIngredientID`),
  KEY `FK_RI_MenuItem` (`MenuItemID`),
  KEY `FK_RI_Ingredient` (`IngredientID`),
  KEY `FK_RI_OptionValue` (`OptionValueID`),
  CONSTRAINT `FK_RI_MenuItem` FOREIGN KEY (`MenuItemID`) REFERENCES `menuitem` (`MenuItemID`) ON DELETE CASCADE,
  CONSTRAINT `FK_RI_Ingredient` FOREIGN KEY (`IngredientID`) REFERENCES `ingredient` (`IngredientID`),
  CONSTRAINT `FK_RI_OptionValue` FOREIGN KEY (`OptionValueID`) REFERENCES `option_value` (`OptionValueID`) ON DELETE CASCADE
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
  `UnitCode` varchar(20) NOT NULL DEFAULT 'g',
  `Note` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`DetailID`),
  CONSTRAINT `FK_PRD_Req` FOREIGN KEY (`RequestID`) REFERENCES `purchase_request` (`RequestID`) ON DELETE CASCADE,
  CONSTRAINT `FK_PRD_Ing` FOREIGN KEY (`IngredientID`) REFERENCES `ingredient` (`IngredientID`)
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

CREATE TABLE IF NOT EXISTS `restaurant_asset` (
  `AssetID` bigint(20) NOT NULL AUTO_INCREMENT,
  `CategoryName` varchar(100) NOT NULL DEFAULT 'Dụng cụ phục vụ',
  `GroupType` varchar(50) NOT NULL DEFAULT 'SERVING_TOOL',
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
  `Status` enum('PENDING','APPROVED','REJECTED','CANCEL_REQUESTED') NOT NULL DEFAULT 'PENDING',
  `Note` varchar(255) DEFAULT NULL,
  `CancelReason` varchar(255) DEFAULT NULL,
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
VALUES (1, 'BBQ HUY BẢO', 'Nhà hàng lẩu nướng BBQ & Hải sản tươi sống', '123 Trần Hưng Đạo, Quận 1, TP.HCM', '0901234567', '0312345678', '10:00:00', 8.00, 5.00, 1);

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

-- 7. Kho nguyên liệu
INSERT IGNORE INTO `ingredient` (`IngredientID`, `CategoryName`, `UnitCode`, `UnitName`, `Code`, `Name`, `ActualStock`, `ReservedStock`, `MinStock`, `CostPerUnit`, `ExpiryDate`, `IsActive`) VALUES
(1, 'Thịt tươi sống', 'g', 'Gram', 'NL-BO-BACI', 'Thịt ba chỉ bò Mỹ', 15000.000, 0.000, 3000.000, 280.00, DATE_ADD(CURDATE(), INTERVAL 14 DAY), 1),
(2, 'Hải sản', 'g', 'Gram', 'NL-HS-TOM', 'Tôm càng xanh tươi', 8000.000, 0.000, 2000.000, 350.00, DATE_ADD(CURDATE(), INTERVAL 5 DAY), 1),
(3, 'Hải sản', 'g', 'Gram', 'NL-HS-MUC', 'Mực lá đại dương', 7500.000, 0.000, 1500.000, 320.00, DATE_ADD(CURDATE(), INTERVAL 5 DAY), 1),
(4, 'Rau & Nấm', 'g', 'Gram', 'NL-RAU-CUON', 'Rau cuốn & xà lách', 10000.000, 0.000, 2000.000, 45.00, DATE_ADD(CURDATE(), INTERVAL 3 DAY), 1),
(5, 'Rau & Nấm', 'g', 'Gram', 'NL-NAM-KC', 'Nấm kim châm Hàn Quốc', 6000.000, 0.000, 1000.000, 80.00, DATE_ADD(CURDATE(), INTERVAL 7 DAY), 1),
(6, 'Gia vị & Nước sốt', 'ml', 'Mililít', 'NL-SOT-BBQ', 'Nước sốt BBQ đặc biệt', 12000.000, 0.000, 2000.000, 120.00, DATE_ADD(CURDATE(), INTERVAL 60 DAY), 1),
(7, 'Gia vị & Nước sốt', 'ml', 'Mililít', 'NL-LAU-THAI', 'Nước cốt lẩu Thái Tomyum', 20000.000, 0.000, 4000.000, 95.00, DATE_ADD(CURDATE(), INTERVAL 30 DAY), 1),
(8, 'Gia vị & Nước sốt', 'g', 'Gram', 'NL-PHOMAI', 'Phô mai Mozzarella', 4000.000, 0.000, 800.000, 260.00, DATE_ADD(CURDATE(), INTERVAL 21 DAY), 1);

-- 8. Dụng cụ & Tài sản nhà hàng (Tách biệt với nguyên liệu)
INSERT IGNORE INTO `restaurant_asset` (`AssetID`, `CategoryName`, `GroupType`, `AssetCode`, `Name`, `Unit`, `TotalQuantity`, `AvailableQuantity`, `BrokenQuantity`, `Status`, `PurchaseDate`, `UnitValue`) VALUES
(1, 'Dụng cụ phục vụ', 'SERVING_TOOL', 'DC-DIA-01', 'Đĩa sứ trắng BBQ 25cm', 'Cái', 120, 116, 4, 'GOOD', '2026-08-20', 45000.00),
(2, 'Dụng cụ phục vụ', 'SERVING_TOOL', 'DC-KEP-01', 'Kẹp gắp inox nướng thịt', 'Cái', 60, 58, 2, 'GOOD', '2026-08-20', 35000.00),
(3, 'Dụng cụ bếp', 'KITCHEN_TOOL', 'DC-NOI-01', 'Nồi lẩu 2 ngăn inox', 'Cái', 30, 29, 1, 'GOOD', '2026-08-20', 320000.00),
(4, 'Thiết bị nhà hàng', 'EQUIPMENT', 'TB-BEP-01', 'Bếp từ âm bàn công suất lớn', 'Chiếc', 20, 19, 1, 'GOOD', '2026-08-20', 2500000.00),
(5, 'Thiết bị nhà hàng', 'EQUIPMENT', 'TB-IN-01', 'Máy in nhiệt phiếu bếp Xprinter', 'Chiếc', 3, 3, 0, 'GOOD', '2026-08-20', 1800000.00);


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
-- Migration 002: Đồng bộ danh mục & Bổ sung 26 món mới (Tổng 73 món)
-- =============================================================================

-- 1. Khởi tạo 6 danh mục thực đơn chuẩn (an toàn, không ghi đè dữ liệu cũ)
INSERT IGNORE INTO `category` (`RestaurantID`, `Name`, `Description`, `IsActive`) VALUES
(1, 'Đồ nướng', 'Các món thịt bò, thịt heo, hải sản nướng than hoa', 1),
(1, 'Nước uống', 'Nước ngọt, bia, rượu Soju và trà trái cây giải nhiệt', 1),
(1, 'Lẩu', 'Các loại nước lẩu đặc trưng và set lẩu', 1),
(1, 'Đồ ăn kèm lẩu thêm', 'Nấm, rau xanh, mì udon, đậu hũ và viên nhúng lẩu', 1),
(1, 'Món ăn chế biến sẵn', 'Cơm trộn, miến xào, salad và đồ ăn nhẹ', 1),
(1, 'Combo ưu đãi', 'Các set combo tiết kiệm dành cho cặp đôi, nhóm bạn và gia đình', 1);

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
INSERT INTO `ingredient` (`CategoryName`, `UnitCode`, `UnitName`, `Code`, `Name`, `ActualStock`, `ReservedStock`, `MinStock`, `CostPerUnit`, `IsActive`)
SELECT CASE v.CategoryID WHEN 1 THEN 'Thịt tươi sống' WHEN 2 THEN 'Hải sản' WHEN 3 THEN 'Rau & Nấm' WHEN 4 THEN 'Gia vị & Nước sốt' ELSE 'Đồ uống đóng lon' END,
       CASE v.UnitID WHEN 1 THEN 'g' WHEN 3 THEN 'ml' ELSE 'lon' END,
       CASE v.UnitID WHEN 1 THEN 'Gram' WHEN 3 THEN 'Mililít' ELSE 'Lon / Chai' END,
       v.Code, v.Name, v.ActualStock, 0.000, v.MinStock, v.CostPerUnit, 1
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
-- ĐỒNG BỘ ĐỊNH LƯỢNG NGUYÊN LIỆU (RECIPE_INGREDIENT) CHO TOÀN BỘ 73 MÓN
-- =============================================================================
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 180.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Ba chỉ bò Mỹ cuộn nấm kim châm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 60.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-NAM-KC' WHERE m.Name = 'Ba chỉ bò Mỹ cuộn nấm kim châm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 30.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Ba chỉ bò Mỹ cuộn nấm kim châm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 180.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_BA_CHI_HEO' WHERE m.Name = 'Ba chỉ heo cuộn nấm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 60.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-NAM-KC' WHERE m.Name = 'Ba chỉ heo cuộn nấm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 25.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Ba chỉ heo cuộn nấm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 250.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Bò Tảng Mỹ nướng đá' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 35.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Bò Tảng Mỹ nướng đá' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 220.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_DE_SUON' WHERE m.Name = 'Dẻ sườn bò Mỹ sốt Galbi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 40.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Dẻ sườn bò Mỹ sốt Galbi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_WAGYU' WHERE m.Name = 'Lõi vai bò Wagyu sốt tiêu đen' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 30.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Lõi vai bò Wagyu sốt tiêu đen' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-THN' WHERE m.Name = 'Thăn nội bò Úc sốt bơ tỏi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 30.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Thăn nội bò Úc sốt bơ tỏi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-GAU' WHERE m.Name = 'Gầu bò Mỹ sốt tare' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 30.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Gầu bò Mỹ sốt tare' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HEO-SUN' WHERE m.Name = 'Sườn sụn heo sốt cay Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 35.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Sườn sụn heo sốt cay Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HEO-MA' WHERE m.Name = 'Má heo nướng muối ớt xanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 30.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_SOT_MUOI_OT' WHERE m.Name = 'Má heo nướng muối ớt xanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 180.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_LONG_NON' WHERE m.Name = 'Lòng non heo nướng giòn sốt cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 30.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Lòng non heo nướng giòn sốt cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-NV' WHERE m.Name = 'Nạc Vai Bò Mỹ Ướp Sốt Tiêu Đen' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 30.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Nạc Vai Bò Mỹ Ướp Sốt Tiêu Đen' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 220.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-SN' WHERE m.Name = 'Sườn Non Bò Mỹ Không Xương' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 35.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Sườn Non Bò Mỹ Không Xương' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HEO-IBR' WHERE m.Name = 'Ba Chỉ Heo Iberico Nướng Giòn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 25.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_SOT_MUOI_OT' WHERE m.Name = 'Ba Chỉ Heo Iberico Nướng Giòn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-NAM' WHERE m.Name = 'Nầm Bò Nướng Chao Đỏ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 30.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Nầm Bò Nướng Chao Đỏ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-GA-CHAN' WHERE m.Name = 'Chân Gà Rút Xương Nướng Muối Ớt' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 30.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_SOT_MUOI_OT' WHERE m.Name = 'Chân Gà Rút Xương Nướng Muối Ớt' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 500.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-MUC' WHERE m.Name = 'Mực lá khổng lồ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 40.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_SOT_MUOI_OT' WHERE m.Name = 'Mực lá khổng lồ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 220.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-TOM' WHERE m.Name = 'Tôm càng xanh nướng muối ớt' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 30.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_SOT_MUOI_OT' WHERE m.Name = 'Tôm càng xanh nướng muối ớt' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 220.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-TOMSU' WHERE m.Name = 'Tôm Sú Nướng Phô Mai Bơ Tỏi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 40.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-PHOMAI' WHERE m.Name = 'Tôm Sú Nướng Phô Mai Bơ Tỏi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 220.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-BTUOC' WHERE m.Name = 'Bạch tuộc nướng sa tế cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 30.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Bạch tuộc nướng sa tế cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 250.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-HAU' WHERE m.Name = 'Hàu sữa nướng phô mai kéo sợi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 50.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-PHOMAI' WHERE m.Name = 'Hàu sữa nướng phô mai kéo sợi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 500.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-CAHOI' WHERE m.Name = 'Cá hồi Na Uy nướng bơ chanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 30.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_SOT_MUOI_OT' WHERE m.Name = 'Cá hồi Na Uy nướng bơ chanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 220.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-SODIEP' WHERE m.Name = 'Sò điệp Nhật nướng mỡ hành' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 20.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Sò điệp Nhật nướng mỡ hành' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 500.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-THAI' WHERE m.Name = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 100.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-TOM' WHERE m.Name = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 100.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-MUC' WHERE m.Name = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 500.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-NAM' WHERE m.Name = 'Lẩu Nấm Thảo Mộc Bò Mỹ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 150.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Lẩu Nấm Thảo Mộc Bò Mỹ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 80.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_NAM_DUI_GA' WHERE m.Name = 'Lẩu Nấm Thảo Mộc Bò Mỹ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 500.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-KIMCHI' WHERE m.Name = 'Lẩu Kim Chi Bò Ba Chỉ Cay Nồng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 150.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_KIM_CHI' WHERE m.Name = 'Lẩu Kim Chi Bò Ba Chỉ Cay Nồng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 150.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Lẩu Kim Chi Bò Ba Chỉ Cay Nồng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 500.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-GIAM' WHERE m.Name = 'Lẩu Bò Nhúng Giấm Thanh Mát' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BAP' WHERE m.Name = 'Lẩu Bò Nhúng Giấm Thanh Mát' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 100.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-RAU-CUON' WHERE m.Name = 'Lẩu Bò Nhúng Giấm Thanh Mát' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 500.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-RIEUCUA' WHERE m.Name = 'Lẩu Riêu Cua Bắp Bò Sườn Sụn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 150.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BAP' WHERE m.Name = 'Lẩu Riêu Cua Bắp Bò Sườn Sụn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 150.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HEO-SUN' WHERE m.Name = 'Lẩu Riêu Cua Bắp Bò Sườn Sụn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 500.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-TUXUYEN' WHERE m.Name = 'Lẩu Tứ Xuyên Hai Ngăn Cay Tê' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 150.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Lẩu Tứ Xuyên Hai Ngăn Cay Tê' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 120.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-VIEN-LAU' WHERE m.Name = 'Lẩu Tứ Xuyên Hai Ngăn Cay Tê' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 100.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-NAM-KC' WHERE m.Name = 'Đĩa Nấm Tổng Hợp Nhúng Lẩu' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 120.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_NAM_DUI_GA' WHERE m.Name = 'Đĩa Nấm Tổng Hợp Nhúng Lẩu' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 250.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-RAU-CAI' WHERE m.Name = 'Rau Xanh & Cải Thảo Nhúng Lẩu' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-UDON' WHERE m.Name = 'Mì Udon Nhật & Bún Tươi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DAUHU' WHERE m.Name = 'Đậu Hũ Non & Váng Đậu Chiên Giòn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-VIEN-LAU' WHERE m.Name = 'Bò Viên Gân & Xúc Xích Phô Mai' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 180.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SURIMI' WHERE m.Name = 'Thanh Cua Nhật & Chả Cá Surimi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HEO-SUN' WHERE m.Name = 'Sườn Sụn Non Nhúng Lẩu' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BAP' WHERE m.Name = 'Bắp Bò Hoa Thái Mỏng Nhúng Lẩu' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 220.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-NGO-KHOAI' WHERE m.Name = 'Ngô Ngọt & Khoai Môn Lệ Phố' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 220.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-VIEN-LAU' WHERE m.Name = 'Viên Thả Lẩu Thập Cẩm 5 Vị' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-GAO-HAN' WHERE m.Name = 'Cơm Trộn Thố Đá Bò Bằm Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 100.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Cơm Trộn Thố Đá Bò Bằm Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 50.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_KIM_CHI' WHERE m.Name = 'Cơm Trộn Thố Đá Bò Bằm Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 150.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-MIEN-HAN' WHERE m.Name = 'Miến Xào Bò Nấm Hương Kiểu Hàn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 100.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-NV' WHERE m.Name = 'Miến Xào Bò Nấm Hương Kiểu Hàn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 50.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_NAM_DUI_GA' WHERE m.Name = 'Miến Xào Bò Nấm Hương Kiểu Hàn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-KHOAI-TAY' WHERE m.Name = 'Khoai Tây Chiên Lắc Phô Mai Tuyết' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 30.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-PHOMAI' WHERE m.Name = 'Khoai Tây Chiên Lắc Phô Mai Tuyết' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 100.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-CANGU' WHERE m.Name = 'Salad Cá Ngừ Trộn Dầu Giấm Mè' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 150.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-RAU-CUON' WHERE m.Name = 'Salad Cá Ngừ Trộn Dầu Giấm Mè' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-TOKBOKKI' WHERE m.Name = 'Bánh Gạo Cay Tokbokki Phô Mai' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 40.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-PHOMAI' WHERE m.Name = 'Bánh Gạo Cay Tokbokki Phô Mai' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 180.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HACAO' WHERE m.Name = 'Há Cảo Tôm Thịt Chiên Giòn Kiểu Nhật' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 220.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-GA-CANH' WHERE m.Name = 'Cánh Gà Chiên Mắm Tỏi Giòn Rụm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 30.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-SOT-BBQ' WHERE m.Name = 'Cánh Gà Chiên Mắm Tỏi Giòn Rụm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 180.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_KIM_CHI' WHERE m.Name = 'Kim Chi Cải Thảo & Củ Cải Muối' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 150.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BOT-BANHXEO' WHERE m.Name = 'Bánh Xèo Hải Sản Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 80.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-MUC' WHERE m.Name = 'Bánh Xèo Hải Sản Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 80.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-TOM' WHERE m.Name = 'Bánh Xèo Hải Sản Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 1.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_COCA_LON' WHERE m.Name = 'Coca Cola' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 1.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-PEPSI' WHERE m.Name = 'Pepsi Black Chanh Không Calo' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 1.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-SPRITE' WHERE m.Name = 'Sprite Chanh Bạc Hà ướp lạnh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 1.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_BIA_TIGER' WHERE m.Name = 'Bia Tiger Bạc ướp lạnh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 1.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-HEINEKEN' WHERE m.Name = 'Bia Heineken Silver' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 1.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-IPA' WHERE m.Name = 'Bia thủ công IPA Hoppy BBQ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 1.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-SOJU-DAU' WHERE m.Name = 'Soju Chamisul vị dâu tây' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 1.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-SOJU-TT' WHERE m.Name = 'Soju Chum Churum truyền thống' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 1.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-CHOYA' WHERE m.Name = 'Rượu mơ Choya Nhật Bản' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 1.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-MAKGEOLLI' WHERE m.Name = 'Rượu gạo Makgeolli men sống' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 1.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-DASANI' WHERE m.Name = 'Nước khoáng thiên nhiên Dasani' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 250.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Trà đào cam sả hạt chia' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 250.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Trà mận Hà Nội đá xay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 250.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Trà ổi hồng chanh dây' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 250.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Nước ép dưa hấu nguyên chất' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 250.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Trà Chanh Dây Nhiệt Đới' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 250.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Trà Vải Hoa Hồng Mát Lạnh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 250.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Soda Việt Quất Bạc Hà' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 250.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Nước Ép Dứa Táo Tươi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 300.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Combo Nướng Ngập Tràn (2–3 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 250.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_DE_SUON' WHERE m.Name = 'Combo Nướng Ngập Tràn (2–3 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_LONG_NON' WHERE m.Name = 'Combo Nướng Ngập Tràn (2–3 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 150.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_KIM_CHI' WHERE m.Name = 'Combo Nướng Ngập Tràn (2–3 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 400.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Combo Lẩu Nướng Sum Vầy (4–5 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 300.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_DE_SUON' WHERE m.Name = 'Combo Lẩu Nướng Sum Vầy (4–5 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-TOM' WHERE m.Name = 'Combo Lẩu Nướng Sum Vầy (4–5 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 600.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-THAI' WHERE m.Name = 'Combo Lẩu Nướng Sum Vầy (4–5 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 350.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_WAGYU' WHERE m.Name = 'Combo Đại Tiệc Wagyu Thượng Hạng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 300.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-THN' WHERE m.Name = 'Combo Đại Tiệc Wagyu Thượng Hạng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 300.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-HAU' WHERE m.Name = 'Combo Đại Tiệc Wagyu Thượng Hạng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 600.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-TUXUYEN' WHERE m.Name = 'Combo Đại Tiệc Wagyu Thượng Hạng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Combo Đêm Khuya Chill Hết Nấc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HEO-MA' WHERE m.Name = 'Combo Đêm Khuya Chill Hết Nấc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-GA-CHAN' WHERE m.Name = 'Combo Đêm Khuya Chill Hết Nấc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 2.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_BIA_TIGER' WHERE m.Name = 'Combo Đêm Khuya Chill Hết Nấc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 400.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Combo Gia Đình Hạnh Phúc (6 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 400.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_DE_SUON' WHERE m.Name = 'Combo Gia Đình Hạnh Phúc (6 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 300.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-TOM' WHERE m.Name = 'Combo Gia Đình Hạnh Phúc (6 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 800.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-LAU-THAI' WHERE m.Name = 'Combo Gia Đình Hạnh Phúc (6 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 6.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL_COCA_LON' WHERE m.Name = 'Combo Gia Đình Hạnh Phúc (6 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 300.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-TOM' WHERE m.Name = 'Combo Hải Sản Nướng Biển Xanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 250.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-BTUOC' WHERE m.Name = 'Combo Hải Sản Nướng Biển Xanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 300.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-MUC' WHERE m.Name = 'Combo Hải Sản Nướng Biển Xanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 300.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-HS-HAU' WHERE m.Name = 'Combo Hải Sản Nướng Biển Xanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-BACI' WHERE m.Name = 'Combo Cặp Đôi Lãng Mạn (2 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 200.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-BO-THN' WHERE m.Name = 'Combo Cặp Đôi Lãng Mạn (2 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 150.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-KHOAI-TAY' WHERE m.Name = 'Combo Cặp Đôi Lãng Mạn (2 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.MenuItemID, i.IngredientID, NULL, 500.000, i.UnitCode FROM `menuitem` m INNER JOIN `ingredient` i ON i.Code = 'NL-DU-TRATRAICAY' WHERE m.Name = 'Combo Cặp Đôi Lãng Mạn (2 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.MenuItemID = m.MenuItemID AND ri.IngredientID = i.IngredientID AND ri.OptionValueID IS NULL);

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

-- -----------------------------------------------------------------------------
-- 12. BỔ SUNG MÓN MỚI VÀO THỰC ĐƠN & DỮ LIỆU HÓA ĐƠN MẪU (IDEMPOTENT)
-- -----------------------------------------------------------------------------

SET @cat_nuong_ext = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Đồ nướng' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_lau_ext   = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Lẩu' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_nuoc_ext  = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Nước uống' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_combo_ext = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Combo ưu đãi' ORDER BY `CategoryID` ASC LIMIT 1);

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_ext, 'Bò Wagyu Úc Nướng Đá', 'Đĩa', 'Thịt bò Wagyu Úc vân mỡ cẩm thạch nướng trên đá núi lửa giữ trọn vị ngọt', 395000.00, 'https://images.unsplash.com/photo-1544025162-d76694265947?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Bò Wagyu Úc Nướng Đá');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_ext, 'Tôm Hùm Baby Nướng Phô Mai', 'Phần', 'Tôm hùm baby tươi sống nướng phô mai Mozzarella béo ngậy thơm lừng', 345000.00, 'https://images.unsplash.com/photo-1565680018434-b513d5e5fd47?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Tôm Hùm Baby Nướng Phô Mai');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_lau_ext, 'Lẩu Nấm Thiên Nhiên Đặc Biệt', 'Nồi', 'Nước dùng hầm xương thanh ngọt kết hợp 6 loại nấm quý thiên nhiên', 295000.00, 'https://images.unsplash.com/photo-1547592166-23ac45744acd?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Lẩu Nấm Thiên Nhiên Đặc Biệt');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuoc_ext, 'Trà Đào Cam Sả Giải Nhiệt', 'Ly', 'Trà đào thanh mát kết hợp cam vàng và hương sả giải ngấy đồ nướng', 45000.00, 'https://images.unsplash.com/photo-1556679343-c7306c1976bc?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Trà Đào Cam Sả Giải Nhiệt');

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_combo_ext, 'Combo Tiệc Sinh Nhật (8 Người)', 'Set', 'Định lượng: 400g Ba chỉ bò Mỹ + 400g Sườn non bò + 300g Tôm sú + 1 Nồi lẩu Thái + 8 Coca lon', 1590000.00, 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Combo Tiệc Sinh Nhật (8 Người)');

INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`)
SELECT m.`MenuItemID`, m.`CategoryID`
FROM `menuitem` m
WHERE m.`Name` IN (
  'Bò Wagyu Úc Nướng Đá',
  'Tôm Hùm Baby Nướng Phô Mai',
  'Lẩu Nấm Thiên Nhiên Đặc Biệt',
  'Trà Đào Cam Sả Giải Nhiệt',
  'Combo Tiệc Sinh Nhật (8 Người)'
);

-- Khuyến mãi mẫu
INSERT IGNORE INTO `promotion`
  (`PromotionID`, `RestaurantID`, `Name`, `Description`, `ApplyLevel`, `DiscountType`, `DiscountValue`,
   `MinOrderAmount`, `MinItemQuantity`, `StartDate`, `EndDate`, `IsActive`, `UsedCount`)
VALUES
  (1, 1, 'Giảm 10% Hóa đơn từ 500K', 'Áp dụng cho bàn có tổng tạm tính từ 500.000đ', 'INVOICE', 'PERCENT', 10.00, 500000.00, 1, '2026-12-01 00:00:00', '2026-12-31 23:59:59', 1, 4),
  (2, 1, 'Ưu đãi Tiệc Nướng -50K', 'Giảm trực tiếp 50.000đ cho hóa đơn từ 800.000đ', 'INVOICE', 'FIXED', 50000.00, 800000.00, 1, '2026-12-01 00:00:00', '2026-12-31 23:59:59', 1, 2);

-- Dữ liệu hóa đơn mẫu lưu sẵn trong SQL (chỉ chèn nếu chưa có hóa đơn INV-202612-0001)
SET @seed_tbl1 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1);
SET @seed_tbl2 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 1);
SET @seed_staff = (SELECT `StaffID` FROM `staff` WHERE `Status` = 1 ORDER BY `StaffID` ASC LIMIT 1);
SET @seed_mi1 = (SELECT `MenuItemID` FROM `menuitem` WHERE `Name` = 'Bò Wagyu Úc Nướng Đá' LIMIT 1);
SET @seed_mi2 = (SELECT `MenuItemID` FROM `menuitem` WHERE `Name` = 'Lẩu Nấm Thiên Nhiên Đặc Biệt' LIMIT 1);
SET @seed_mi3 = (SELECT `MenuItemID` FROM `menuitem` WHERE `Name` = 'Trà Đào Cam Sả Giải Nhiệt' LIMIT 1);

INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`)
SELECT COALESCE(@seed_tbl1, 1), 'sql_seed_ses_202612_01', 'SQL001', 2, 4, '2026-12-15 19:00:00', '2026-12-15 20:30:00', '2026-12-15 19:00:00'
WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0013');

SET @sql_ses1 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'sql_seed_ses_202612_01' LIMIT 1);

INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`)
SELECT @sql_ses1, '2026-12-15 19:00:00', 1, 'Khách bàn SQL001'
WHERE @sql_ses1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @sql_ses1);

SET @sql_part1 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @sql_ses1 LIMIT 1);

INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`)
SELECT @sql_ses1, COALESCE(@seed_tbl1, 1), @sql_part1, 'ORD-202612-013', @seed_staff, 1, '2026-12-15 19:05:00'
WHERE @sql_ses1 IS NOT NULL AND @sql_part1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202612-013');

SET @sql_ord1 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202612-013' LIMIT 1);

INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`)
SELECT @sql_ord1, @seed_mi1, 2, 395000.00, 0.00, 395000.00, 790000.00, 6, @seed_staff, '2026-12-15 19:05:00'
WHERE @sql_ord1 IS NOT NULL AND @seed_mi1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` WHERE `OrderID` = @sql_ord1 AND `MenuItemID` = @seed_mi1);

INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`)
SELECT @sql_ord1, @seed_mi2, 1, 295000.00, 0.00, 295000.00, 295000.00, 6, @seed_staff, '2026-12-15 19:05:00'
WHERE @sql_ord1 IS NOT NULL AND @seed_mi2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` WHERE `OrderID` = @sql_ord1 AND `MenuItemID` = @seed_mi2);

INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`)
SELECT @sql_ord1, @seed_mi3, 4, 45000.00, 0.00, 45000.00, 180000.00, 6, @seed_staff, '2026-12-15 19:05:00'
WHERE @sql_ord1 IS NOT NULL AND @seed_mi3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` WHERE `OrderID` = @sql_ord1 AND `MenuItemID` = @seed_mi3);

INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`)
SELECT @sql_ses1, 1, 1, 'INV-202612-0013', '2026-12-15 20:30:00', 1265000.00, 101200.00, 63250.00, 126500.00, 1302950.00, '2026-12-15 20:30:00'
WHERE @sql_ses1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0013');

SET @sql_inv1 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0013' LIMIT 1);

INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`)
SELECT @sql_inv1, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal`
FROM `orderline` ol
INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID`
WHERE @sql_inv1 IS NOT NULL AND ol.`OrderID` = @sql_ord1
  AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @sql_inv1 AND il.`OrderLineID` = ol.`OrderLineID`);

INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`)
SELECT @sql_inv1, 1302950.00, 'VNPAY', 1, 'VNPAY_SQL_0013', '2026-12-15 20:30:00', 'Thanh toán VNPay mẫu - INV-202612-0013'
WHERE @sql_inv1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @sql_inv1);

-- -----------------------------------------------------------------------------
-- 13. BỔ SUNG 50 MÓN THỰC ĐƠN MỚI & 30 HÓA ĐƠN LỊCH SỬ 3 THÁNG TRƯỚC (09-11/2026)
-- -----------------------------------------------------------------------------

SET @cat_nuong_13   = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Đồ nướng' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_lau_13     = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Lẩu' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_kem_13     = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Đồ ăn kèm lẩu thêm' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_chebien_13 = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Món ăn chế biến sẵn' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_nuoc_13    = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Nước uống' ORDER BY `CategoryID` ASC LIMIT 1);
SET @cat_combo_13   = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Combo ưu đãi' ORDER BY `CategoryID` ASC LIMIT 1);

INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_13, 'Dẻ Sườn Bò Mỹ Nướng Mật Ong', 'Đĩa', 'Dẻ sườn bò Mỹ tẩm mật ong rừng nướng thơm lừng mềm ngọt', 245000.00, 'https://images.unsplash.com/photo-1544025162-d76694265947?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Dẻ Sườn Bò Mỹ Nướng Mật Ong');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Dẻ Sườn Bò Mỹ Nướng Mật Ong';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 180.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-BO-BACI' WHERE m.`Name` = 'Dẻ Sườn Bò Mỹ Nướng Mật Ong' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_13, 'Thăn Nội Bò Úc Sốt Tiêu Xanh', 'Đĩa', 'Thăn nội bò Úc mềm tan ăn kèm sốt tiêu xanh cay nhẹ', 289000.00, 'https://images.unsplash.com/photo-1546964124-0cce460f38ef?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Thăn Nội Bò Úc Sốt Tiêu Xanh');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Thăn Nội Bò Úc Sốt Tiêu Xanh';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 180.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-BO-BACI' WHERE m.`Name` = 'Thăn Nội Bò Úc Sốt Tiêu Xanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_13, 'Lưỡi Bò Mỹ Nướng Muối Ớt', 'Đĩa', 'Lưỡi bò thái mỏng giòn sần sật ướp muối ớt xiêm xanh', 175000.00, 'https://images.unsplash.com/photo-1544025162-d76694265947?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Lưỡi Bò Mỹ Nướng Muối Ớt');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Lưỡi Bò Mỹ Nướng Muối Ớt';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 160.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-BO-BACI' WHERE m.`Name` = 'Lưỡi Bò Mỹ Nướng Muối Ớt' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_13, 'Bò Cuộn Phô Mai Mozzarella', 'Đĩa', 'Ba chỉ bò Mỹ cuộn phô mai kéo sợi béo ngậy khi nướng', 169000.00, 'https://images.unsplash.com/photo-1544025162-d76694265947?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Bò Cuộn Phô Mai Mozzarella');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Bò Cuộn Phô Mai Mozzarella';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 60.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-PHOMAI' WHERE m.`Name` = 'Bò Cuộn Phô Mai Mozzarella' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_13, 'Sườn Heo Non Nướng Sốt BBQ Khói', 'Đĩa', 'Sườn non heo tẩm sốt BBQ hun khói đậm vị', 165000.00, 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Sườn Heo Non Nướng Sốt BBQ Khói');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Sườn Heo Non Nướng Sốt BBQ Khói';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 40.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-SOT-BBQ' WHERE m.`Name` = 'Sườn Heo Non Nướng Sốt BBQ Khói' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_13, 'Nạc Nọng Heo Nướng Giòn Sốt Me', 'Đĩa', 'Thịt nọng heo vân mỡ đều, nướng giòn chấm sốt me chua ngọt', 179000.00, 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Nạc Nọng Heo Nướng Giòn Sốt Me');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Nạc Nọng Heo Nướng Giòn Sốt Me';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 40.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-SOT-BBQ' WHERE m.`Name` = 'Nạc Nọng Heo Nướng Giòn Sốt Me' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_13, 'Cánh Gà Giữa Nướng Mật Ong Cay', 'Đĩa', '6 chiếc cánh gà giữa nướng vàng ươm áo sốt mật ong cay', 115000.00, 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Cánh Gà Giữa Nướng Mật Ong Cay');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Cánh Gà Giữa Nướng Mật Ong Cay';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 35.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-SOT-BBQ' WHERE m.`Name` = 'Cánh Gà Giữa Nướng Mật Ong Cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_13, 'Mề Gà Nướng Sa Tế Tỏi Ớt', 'Đĩa', 'Mề gà làm sạch ướp sa tế tỏi ớt nướng giòn sần sật', 89000.00, 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Mề Gà Nướng Sa Tế Tỏi Ớt');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Mề Gà Nướng Sa Tế Tỏi Ớt';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 30.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-SOT-BBQ' WHERE m.`Name` = 'Mề Gà Nướng Sa Tế Tỏi Ớt' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_13, 'Tôm Sú Nướng Muối Ớt Tây Ninh', 'Đĩa', 'Tôm sú tươi size lớn nướng muối ớt đỏ thơm cay', 215000.00, 'https://images.unsplash.com/photo-1565680018434-b513d5e5fd47?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Tôm Sú Nướng Muối Ớt Tây Ninh');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Tôm Sú Nướng Muối Ớt Tây Ninh';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 220.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-HS-TOM' WHERE m.`Name` = 'Tôm Sú Nướng Muối Ớt Tây Ninh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_13, 'Mực Ống Nhồi Thịt Nướng Sốt Cay', 'Đĩa', 'Mực ống tươi nhồi thịt băm nấm hương nướng sốt cay Hàn Quốc', 199000.00, 'https://images.unsplash.com/photo-1565680018434-b513d5e5fd47?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Mực Ống Nhồi Thịt Nướng Sốt Cay');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Mực Ống Nhồi Thịt Nướng Sốt Cay';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 200.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-HS-MUC' WHERE m.`Name` = 'Mực Ống Nhồi Thịt Nướng Sốt Cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_13, 'Hàu Sữa Pháp Nướng Mỡ Hành Đậu Phộng', 'Đĩa', '6 con hàu sữa béo ngậy nướng mỡ hành thơm lừng', 139000.00, 'https://images.unsplash.com/photo-1565680018434-b513d5e5fd47?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Hàu Sữa Pháp Nướng Mỡ Hành Đậu Phộng');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Hàu Sữa Pháp Nướng Mỡ Hành Đậu Phộng';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 150.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-HS-MUC' WHERE m.`Name` = 'Hàu Sữa Pháp Nướng Mỡ Hành Đậu Phộng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_13, 'Bạch Tuộc Baby Nướng Muối Ớt Xanh', 'Đĩa', 'Bạch tuộc baby nguyên con giòn ngọt nướng than hoa', 179000.00, 'https://images.unsplash.com/photo-1565680018434-b513d5e5fd47?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Bạch Tuộc Baby Nướng Muối Ớt Xanh');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Bạch Tuộc Baby Nướng Muối Ớt Xanh';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 180.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-HS-MUC' WHERE m.`Name` = 'Bạch Tuộc Baby Nướng Muối Ớt Xanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_13, 'Cồi Sò Điệp Nhật Nướng Bơ Tỏi', 'Đĩa', 'Cồi sò điệp tươi nướng bơ tỏi thơm béo khó cưỡng', 229000.00, 'https://images.unsplash.com/photo-1565680018434-b513d5e5fd47?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Cồi Sò Điệp Nhật Nướng Bơ Tỏi');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Cồi Sò Điệp Nhật Nướng Bơ Tỏi';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 160.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-HS-TOM' WHERE m.`Name` = 'Cồi Sò Điệp Nhật Nướng Bơ Tỏi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuong_13, 'Ba Chỉ Cuộn Đậu Bắp Nướng BBQ', 'Đĩa', 'Ba chỉ bò cuộn đậu bắp xanh giòn chấm sốt BBQ', 135000.00, 'https://images.unsplash.com/photo-1544025162-d76694265947?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Ba Chỉ Cuộn Đậu Bắp Nướng BBQ');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Ba Chỉ Cuộn Đậu Bắp Nướng BBQ';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 140.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-BO-BACI' WHERE m.`Name` = 'Ba Chỉ Cuộn Đậu Bắp Nướng BBQ' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_lau_13, 'Lẩu Thái Tomyum Hải Sản Chua Cay', 'Nồi', 'Nước lẩu Tomyum cốt dừa chanh sả đậm đà chuẩn vị Thái', 279000.00, 'https://images.unsplash.com/photo-1547592166-23ac45744acd?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 500.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-LAU-THAI' WHERE m.`Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_lau_13, 'Lẩu Kim Chi Bò Mỹ Hàn Quốc', 'Nồi', 'Nước dùng kim chi lên men tự nhiên cay nồng ấm bụng', 269000.00, 'https://images.unsplash.com/photo-1547592166-23ac45744acd?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Lẩu Kim Chi Bò Mỹ Hàn Quốc');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Lẩu Kim Chi Bò Mỹ Hàn Quốc';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 450.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-LAU-THAI' WHERE m.`Name` = 'Lẩu Kim Chi Bò Mỹ Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_lau_13, 'Lẩu Tứ Xuyên Hai Ngăn Đặc Biệt', 'Nồi', '1 ngăn cay tê Tứ Xuyên + 1 ngăn xương hầm thanh ngọt', 315000.00, 'https://images.unsplash.com/photo-1547592166-23ac45744acd?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Lẩu Tứ Xuyên Hai Ngăn Đặc Biệt');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Lẩu Tứ Xuyên Hai Ngăn Đặc Biệt';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 500.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-LAU-THAI' WHERE m.`Name` = 'Lẩu Tứ Xuyên Hai Ngăn Đặc Biệt' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_lau_13, 'Lẩu Bò Nhúng Dấm Chua Thanh', 'Nồi', 'Nước dấm gạo thơm hành tây dứa chua thanh nhúng bò Mỹ', 255000.00, 'https://images.unsplash.com/photo-1547592166-23ac45744acd?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Lẩu Bò Nhúng Dấm Chua Thanh');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Lẩu Bò Nhúng Dấm Chua Thanh';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 200.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-BO-BACI' WHERE m.`Name` = 'Lẩu Bò Nhúng Dấm Chua Thanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_lau_13, 'Lẩu Gà Lá É Đà Lạt Nồi Lớn', 'Nồi', 'Gà ta nấu lá é thơm nồng cay nhẹ vị tiêu xanh', 289000.00, 'https://images.unsplash.com/photo-1547592166-23ac45744acd?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Lẩu Gà Lá É Đà Lạt Nồi Lớn');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Lẩu Gà Lá É Đà Lạt Nồi Lớn';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 150.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-NAM-KC' WHERE m.`Name` = 'Lẩu Gà Lá É Đà Lạt Nồi Lớn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_lau_13, 'Lẩu Cá Kèo Lá Giang Miền Tây', 'Nồi', 'Nước lẩu lá giang chua dịu ăn kèm cá kèo tươi và rau đắng', 275000.00, 'https://images.unsplash.com/photo-1547592166-23ac45744acd?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Lẩu Cá Kèo Lá Giang Miền Tây');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Lẩu Cá Kèo Lá Giang Miền Tây';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 150.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-RAU-CUON' WHERE m.`Name` = 'Lẩu Cá Kèo Lá Giang Miền Tây' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_lau_13, 'Lẩu Xương Ống Tủy Bò Thảo Mộc', 'Nồi', 'Nước dùng ninh từ xương ống bò 12 giờ cùng táo đỏ kỳ tử', 299000.00, 'https://images.unsplash.com/photo-1547592166-23ac45744acd?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Lẩu Xương Ống Tủy Bò Thảo Mộc');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Lẩu Xương Ống Tủy Bò Thảo Mộc';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 150.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-NAM-KC' WHERE m.`Name` = 'Lẩu Xương Ống Tủy Bò Thảo Mộc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_13, 'Nấm Đùi Gà Thái Lát Nhúng Lẩu', 'Đĩa', 'Nấm đùi gà tươi giòn ngọt thái lát vừa ăn', 49000.00, 'https://images.unsplash.com/photo-1540420773420-3366772f4999?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Nấm Đùi Gà Thái Lát Nhúng Lẩu');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Nấm Đùi Gà Thái Lát Nhúng Lẩu';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 150.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-NAM-KC' WHERE m.`Name` = 'Nấm Đùi Gà Thái Lát Nhúng Lẩu' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_13, 'Nấm Bào Ngư Trắng Tươi', 'Đĩa', 'Nấm bào ngư trắng sạch giòn ngọt thanh mát', 45000.00, 'https://images.unsplash.com/photo-1540420773420-3366772f4999?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Nấm Bào Ngư Trắng Tươi');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Nấm Bào Ngư Trắng Tươi';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 150.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-NAM-KC' WHERE m.`Name` = 'Nấm Bào Ngư Trắng Tươi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_13, 'Bó Xôi & Cải Ngọt Nhúng Lẩu', 'Đĩa', 'Rau cải ngọt và rau bó xôi tươi xanh rửa sạch', 39000.00, 'https://images.unsplash.com/photo-1540420773420-3366772f4999?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Bó Xôi & Cải Ngọt Nhúng Lẩu');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Bó Xôi & Cải Ngọt Nhúng Lẩu';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 180.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-RAU-CUON' WHERE m.`Name` = 'Bó Xôi & Cải Ngọt Nhúng Lẩu' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_13, 'Đậu Hũ Non & Đậu Hũ Phô Mai', 'Đĩa', 'Đậu hũ non mềm mịn kết hợp viên đậu hũ nhân phô mai', 55000.00, 'https://images.unsplash.com/photo-1540420773420-3366772f4999?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Đậu Hũ Non & Đậu Hũ Phô Mai');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Đậu Hũ Non & Đậu Hũ Phô Mai';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 60.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-PHOMAI' WHERE m.`Name` = 'Đậu Hũ Non & Đậu Hũ Phô Mai' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_13, 'Mì Udon Tươi Nhật Bản', 'Phần', 'Sợi mì Udon dai mềm chuẩn Nhật dùng nhúng lẩu', 35000.00, 'https://images.unsplash.com/photo-1563379926898-05f4575a45d8?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Mì Udon Tươi Nhật Bản');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Mì Udon Tươi Nhật Bản';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 100.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-LAU-THAI' WHERE m.`Name` = 'Mì Udon Tươi Nhật Bản' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_13, 'Miến Khoai Lang Hàn Quốc Nhúng Lẩu', 'Phần', 'Sợi miến khoai lang dai sần sật không bị nát', 39000.00, 'https://images.unsplash.com/photo-1563379926898-05f4575a45d8?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Miến Khoai Lang Hàn Quốc Nhúng Lẩu');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Miến Khoai Lang Hàn Quốc Nhúng Lẩu';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 100.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-LAU-THAI' WHERE m.`Name` = 'Miến Khoai Lang Hàn Quốc Nhúng Lẩu' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_13, 'Viên Thả Lẩu Thập Cẩm 5 Vị', 'Đĩa', 'Bò viên, tôm viên, cá viên, thanh cua, đậu hũ hải sản', 79000.00, 'https://images.unsplash.com/photo-1565680018434-b513d5e5fd47?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Viên Thả Lẩu Thập Cẩm 5 Vị');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Viên Thả Lẩu Thập Cẩm 5 Vị';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 120.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-HS-TOM' WHERE m.`Name` = 'Viên Thả Lẩu Thập Cẩm 5 Vị' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_13, 'Váng Đậu Cuộn Chiên Giòn Nhúng Lẩu', 'Đĩa', 'Váng đậu giòn rụm nhúng lẩu 3 giây thấm đẫm nước dùng', 45000.00, 'https://images.unsplash.com/photo-1563379926898-05f4575a45d8?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Váng Đậu Cuộn Chiên Giòn Nhúng Lẩu');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Váng Đậu Cuộn Chiên Giòn Nhúng Lẩu';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 80.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-LAU-THAI' WHERE m.`Name` = 'Váng Đậu Cuộn Chiên Giòn Nhúng Lẩu' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_13, 'Bắp Mỹ Ngọt Cắt Khoanh', 'Đĩa', 'Bắp Mỹ vàng ngọt tự nhiên giúp ngọt nước lẩu', 35000.00, 'https://images.unsplash.com/photo-1540420773420-3366772f4999?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Bắp Mỹ Ngọt Cắt Khoanh');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Bắp Mỹ Ngọt Cắt Khoanh';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 150.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-RAU-CUON' WHERE m.`Name` = 'Bắp Mỹ Ngọt Cắt Khoanh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_kem_13, 'Chả Cá Xoắn Hàn Quốc Odeng', 'Phần', '4 xiên chả cá Odeng chuẩn vị đường phố Seoul', 65000.00, 'https://images.unsplash.com/photo-1563379926898-05f4575a45d8?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Chả Cá Xoắn Hàn Quốc Odeng');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Chả Cá Xoắn Hàn Quốc Odeng';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 100.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-HS-MUC' WHERE m.`Name` = 'Chả Cá Xoắn Hàn Quốc Odeng' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_chebien_13, 'Cơm Trộn Thố Đá Bò Bằm Hàn Quốc', 'Thố', 'Cơm dẻo trộn bò bằm, trứng lòng đào, kim chi và sốt Gochujang', 95000.00, 'https://images.unsplash.com/photo-1563379926898-05f4575a45d8?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Cơm Trộn Thố Đá Bò Bằm Hàn Quốc');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Cơm Trộn Thố Đá Bò Bằm Hàn Quốc';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 100.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-BO-BACI' WHERE m.`Name` = 'Cơm Trộn Thố Đá Bò Bằm Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_chebien_13, 'Miến Xào Hải Sản Bò Mỹ Thập Cẩm', 'Đĩa', 'Miến dai xào cùng tôm mực và rau củ thơm nức', 109000.00, 'https://images.unsplash.com/photo-1563379926898-05f4575a45d8?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Miến Xào Hải Sản Bò Mỹ Thập Cẩm');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Miến Xào Hải Sản Bò Mỹ Thập Cẩm';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 100.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-HS-TOM' WHERE m.`Name` = 'Miến Xào Hải Sản Bò Mỹ Thập Cẩm' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_chebien_13, 'Tokbokki Phô Mai Cay Kéo Sợi', 'Phần', 'Bánh gạo Hàn Quốc nấu sốt cay phủ phô mai Mozzarella đút lò', 89000.00, 'https://images.unsplash.com/photo-1563379926898-05f4575a45d8?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Tokbokki Phô Mai Cay Kéo Sợi');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Tokbokki Phô Mai Cay Kéo Sợi';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 80.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-PHOMAI' WHERE m.`Name` = 'Tokbokki Phô Mai Cay Kéo Sợi' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_chebien_13, 'Salad Cá Ngừ Sốt Mè Rang', 'Đĩa', 'Xà lách giòn, cà chua bi, cá ngừ và sốt mè rang Nhật Bản', 79000.00, 'https://images.unsplash.com/photo-1540420773420-3366772f4999?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Salad Cá Ngừ Sốt Mè Rang');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Salad Cá Ngừ Sốt Mè Rang';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 150.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-RAU-CUON' WHERE m.`Name` = 'Salad Cá Ngừ Sốt Mè Rang' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_chebien_13, 'Khoai Tây Chiên Lắc Phô Mai Trứng Muối', 'Đĩa', 'Khoai tây chiên giòn rụm phủ bột phô mai trứng muối béo mặn', 59000.00, 'https://images.unsplash.com/photo-1563379926898-05f4575a45d8?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Khoai Tây Chiên Lắc Phô Mai Trứng Muối');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Khoai Tây Chiên Lắc Phô Mai Trứng Muối';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 50.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-PHOMAI' WHERE m.`Name` = 'Khoai Tây Chiên Lắc Phô Mai Trứng Muối' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_chebien_13, 'Kim Chi Cải Thảo Tự Muối Đĩa Lớn', 'Đĩa', 'Kim chi giòn chua cay vừa vị ăn kèm thịt nướng chống ngấy', 35000.00, 'https://images.unsplash.com/photo-1540420773420-3366772f4999?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Kim Chi Cải Thảo Tự Muối Đĩa Lớn');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Kim Chi Cải Thảo Tự Muối Đĩa Lớn';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 120.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-RAU-CUON' WHERE m.`Name` = 'Kim Chi Cải Thảo Tự Muối Đĩa Lớn' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_chebien_13, 'Cánh Gà Chiên Nước Mắm Tỏi Ớt', 'Đĩa', 'Cánh gà chiên giòn rụm áo nước mắm tỏi ớt mặn ngọt', 99000.00, 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Cánh Gà Chiên Nước Mắm Tỏi Ớt');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Cánh Gà Chiên Nước Mắm Tỏi Ớt';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 30.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-SOT-BBQ' WHERE m.`Name` = 'Cánh Gà Chiên Nước Mắm Tỏi Ớt' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_chebien_13, 'Bánh Xèo Hải Sản Hàn Quốc', 'Cái', 'Bánh xèo giòn rìa nhân tôm mực hành lá chấm tương ớt', 115000.00, 'https://images.unsplash.com/photo-1563379926898-05f4575a45d8?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Bánh Xèo Hải Sản Hàn Quốc');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Bánh Xèo Hải Sản Hàn Quốc';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 100.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-HS-MUC' WHERE m.`Name` = 'Bánh Xèo Hải Sản Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuoc_13, 'Trà Vải Hoa Hồng Thanh Mát', 'Ly', 'Trà đen ủ lạnh cùng vải thiều ngâm và hương hoa hồng dịu nhẹ', 45000.00, 'https://images.unsplash.com/photo-1556679343-c7306c1976bc?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Trà Vải Hoa Hồng Thanh Mát');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Trà Vải Hoa Hồng Thanh Mát';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 20.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-RAU-CUON' WHERE m.`Name` = 'Trà Vải Hoa Hồng Thanh Mát' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuoc_13, 'Soda Chanh Dây Bạc Hà', 'Ly', 'Soda mát lạnh sảng khoái vị chanh dây chua ngọt', 42000.00, 'https://images.unsplash.com/photo-1556679343-c7306c1976bc?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Soda Chanh Dây Bạc Hà');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Soda Chanh Dây Bạc Hà';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 20.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-RAU-CUON' WHERE m.`Name` = 'Soda Chanh Dây Bạc Hà' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuoc_13, 'Nước Ép Dưa Hấu Tươi Nguyên Chất', 'Ly', 'Dưa hấu tươi ép lạnh không đường giữ trọn vị ngọt tự nhiên', 48000.00, 'https://images.unsplash.com/photo-1556679343-c7306c1976bc?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Nước Ép Dưa Hấu Tươi Nguyên Chất');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Nước Ép Dưa Hấu Tươi Nguyên Chất';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 20.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-RAU-CUON' WHERE m.`Name` = 'Nước Ép Dưa Hấu Tươi Nguyên Chất' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuoc_13, 'Bia Tiger Bạc Ướp Lạnh', 'Lon', 'Bia Tiger Crystal ướp lạnh sâu uống cực đã cùng đồ nướng', 32000.00, 'https://images.unsplash.com/photo-1556679343-c7306c1976bc?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Bia Tiger Bạc Ướp Lạnh');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Bia Tiger Bạc Ướp Lạnh';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 10.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-RAU-CUON' WHERE m.`Name` = 'Bia Tiger Bạc Ướp Lạnh' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuoc_13, 'Rượu Soju Vị Đào Hàn Quốc', 'Chai', 'Soju Chum Churum vị đào dịu nhẹ 12 độ', 85000.00, 'https://images.unsplash.com/photo-1556679343-c7306c1976bc?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Rượu Soju Vị Đào Hàn Quốc');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Rượu Soju Vị Đào Hàn Quốc';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 10.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-RAU-CUON' WHERE m.`Name` = 'Rượu Soju Vị Đào Hàn Quốc' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuoc_13, 'Bình Nước Sâm Mía Lau Giải Nhiệt', 'Bình', 'Bình lớn 1.2L dùng chung cho nhóm 4-6 người', 65000.00, 'https://images.unsplash.com/photo-1556679343-c7306c1976bc?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Bình Nước Sâm Mía Lau Giải Nhiệt');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Bình Nước Sâm Mía Lau Giải Nhiệt';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 20.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-RAU-CUON' WHERE m.`Name` = 'Bình Nước Sâm Mía Lau Giải Nhiệt' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_nuoc_13, 'Trà Chanh Giã Tay Quảng Châu', 'Ly', 'Chanh vàng thơm nồng giã tay kết hợp trà lài thanh mát', 45000.00, 'https://images.unsplash.com/photo-1556679343-c7306c1976bc?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Trà Chanh Giã Tay Quảng Châu');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Trà Chanh Giã Tay Quảng Châu';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 20.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-RAU-CUON' WHERE m.`Name` = 'Trà Chanh Giã Tay Quảng Châu' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_combo_13, 'Combo Nướng Tình Nhân (2 Người)', 'Set', 'Định lượng: 200g Ba chỉ bò + 200g Nạc vai bò + 150g Tôm sú + 1 Salad + 2 Trà đào', 489000.00, 'https://images.unsplash.com/photo-1544025162-d76694265947?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Combo Nướng Tình Nhân (2 Người)');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Combo Nướng Tình Nhân (2 Người)';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 200.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-BO-BACI' WHERE m.`Name` = 'Combo Nướng Tình Nhân (2 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_combo_13, 'Combo Lẩu Nướng Bạn Bè (4 Người)', 'Set', 'Định lượng: 350g Ba chỉ bò + 300g Sườn heo BBQ + 250g Mực lá + 1 Nồi lẩu Thái + 4 Nước ngọt', 899000.00, 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Combo Lẩu Nướng Bạn Bè (4 Người)');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Combo Lẩu Nướng Bạn Bè (4 Người)';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 350.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-BO-BACI' WHERE m.`Name` = 'Combo Lẩu Nướng Bạn Bè (4 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_combo_13, 'Combo Đại Tiệc Hải Sản Biển (4–5 Người)', 'Set', 'Định lượng: 300g Tôm sú + 300g Mực ống + 6 Hàu nướng + 250g Bạch tuộc + 1 Lẩu Tomyum', 990000.00, 'https://images.unsplash.com/photo-1565680018434-b513d5e5fd47?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Combo Đại Tiệc Hải Sản Biển (4–5 Người)');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Combo Đại Tiệc Hải Sản Biển (4–5 Người)';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 300.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-HS-TOM' WHERE m.`Name` = 'Combo Đại Tiệc Hải Sản Biển (4–5 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);
INSERT INTO `menuitem` (`RestaurantID`, `CategoryID`, `Name`, `Unit`, `Description`, `BasePrice`, `url_Image`, `IsActive`, `IsAvailable`)
SELECT 1, @cat_combo_13, 'Combo Văn Phòng No Nê (3 Người)', 'Set', 'Định lượng: 300g Ba chỉ bò + 200g Cánh gà nướng + 1 Cơm trộn thố đá + 1 Lẩu kim chi nhỏ', 649000.00, 'https://images.unsplash.com/photo-1544025162-d76694265947?w=500&auto=format&fit=crop&q=60', 1, 1
WHERE NOT EXISTS (SELECT 1 FROM `menuitem` WHERE `Name` = 'Combo Văn Phòng No Nê (3 Người)');
INSERT IGNORE INTO `menuitem_category` (`MenuItemID`, `CategoryID`) SELECT `MenuItemID`, `CategoryID` FROM `menuitem` WHERE `Name` = 'Combo Văn Phòng No Nê (3 Người)';
INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`) SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 300.000, i.`UnitCode` FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-BO-BACI' WHERE m.`Name` = 'Combo Văn Phòng No Nê (3 Người)' AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`IngredientID` = i.`IngredientID` AND ri.`OptionValueID` IS NULL);

SET @hist_staff = (SELECT `StaffID` FROM `staff` WHERE `Status` = 1 ORDER BY `StaffID` ASC LIMIT 1);
SET @htbl_1 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_1, 1), 'hist_ses_202609_01', 'HS260901', 2, 3, '2026-09-02 18:30:00', '2026-09-02 19:45:00', '2026-09-02 18:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0001');
SET @hses_1 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202609_01' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_1, '2026-09-02 18:30:00', 1, 'Khách HS260901' WHERE @hses_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_1);
SET @hpart_1 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_1 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_1, COALESCE(@htbl_1, 1), @hpart_1, 'ORD-202609-001', @hist_staff, 1, '2026-09-02 18:30:00' WHERE @hses_1 IS NOT NULL AND @hpart_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202609-001');
SET @hord_1 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202609-001' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_1, m.`MenuItemID`, 2, 289000.00, 0.00, 289000.00, 578000.00, 6, @hist_staff, '2026-09-02 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Thăn Nội Bò Úc Sốt Tiêu Xanh' AND @hord_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_1 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_1, m.`MenuItemID`, 2, 215000.00, 0.00, 215000.00, 430000.00, 6, @hist_staff, '2026-09-02 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Tôm Sú Nướng Muối Ớt Tây Ninh' AND @hord_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_1 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_1, m.`MenuItemID`, 6, 32000.00, 0.00, 32000.00, 192000.00, 6, @hist_staff, '2026-09-02 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Bia Tiger Bạc Ướp Lạnh' AND @hord_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_1 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_1, 1, 1, 'INV-202609-0001', '2026-09-02 19:45:00', 1200000.00, 96000.00, 60000.00, 120000.00, 1236000.00, '2026-09-02 19:45:00' WHERE @hses_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0001');
SET @hinv_1 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0001' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_1, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_1 IS NOT NULL AND ol.`OrderID` = @hord_1 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_1 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_1, 1236000.00, 'VNPAY', 1, 'VNPAY_HIST_202609_1', '2026-09-02 19:45:00', 'Thanh toán VNPAY - INV-202609-0001' WHERE @hinv_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_1);
SET @htbl_2 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 2);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_2, 1), 'hist_ses_202609_02', 'HS260902', 2, 4, '2026-09-05 19:30:00', '2026-09-05 20:45:00', '2026-09-05 19:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0002');
SET @hses_2 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202609_02' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_2, '2026-09-05 19:30:00', 1, 'Khách HS260902' WHERE @hses_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_2);
SET @hpart_2 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_2 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_2, COALESCE(@htbl_2, 1), @hpart_2, 'ORD-202609-002', @hist_staff, 1, '2026-09-05 19:30:00' WHERE @hses_2 IS NOT NULL AND @hpart_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202609-002');
SET @hord_2 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202609-002' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_2, m.`MenuItemID`, 1, 899000.00, 0.00, 899000.00, 899000.00, 6, @hist_staff, '2026-09-05 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Lẩu Nướng Bạn Bè (4 Người)' AND @hord_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_2 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_2, m.`MenuItemID`, 2, 89000.00, 0.00, 89000.00, 178000.00, 6, @hist_staff, '2026-09-05 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Tokbokki Phô Mai Cay Kéo Sợi' AND @hord_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_2 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_2, m.`MenuItemID`, 4, 42000.00, 0.00, 42000.00, 168000.00, 6, @hist_staff, '2026-09-05 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Soda Chanh Dây Bạc Hà' AND @hord_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_2 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_2, 1, NULL, 'INV-202609-0002', '2026-09-05 20:45:00', 1245000.00, 99600.00, 62250.00, 0.00, 1406850.00, '2026-09-05 20:45:00' WHERE @hses_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0002');
SET @hinv_2 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0002' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_2, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_2 IS NOT NULL AND ol.`OrderID` = @hord_2 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_2 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_2, 1406850.00, 'VIETQR', 1, 'VIETQR_HIST_202609_2', '2026-09-05 20:45:00', 'Thanh toán VIETQR - INV-202609-0002' WHERE @hinv_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_2);
SET @htbl_3 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 3);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_3, 1), 'hist_ses_202609_03', 'HS260903', 2, 5, '2026-09-08 20:30:00', '2026-09-08 21:45:00', '2026-09-08 20:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0003');
SET @hses_3 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202609_03' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_3, '2026-09-08 20:30:00', 1, 'Khách HS260903' WHERE @hses_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_3);
SET @hpart_3 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_3 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_3, COALESCE(@htbl_3, 1), @hpart_3, 'ORD-202609-003', @hist_staff, 1, '2026-09-08 20:30:00' WHERE @hses_3 IS NOT NULL AND @hpart_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202609-003');
SET @hord_3 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202609-003' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_3, m.`MenuItemID`, 2, 395000.00, 0.00, 395000.00, 790000.00, 6, @hist_staff, '2026-09-08 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Bò Wagyu Úc Nướng Đá' AND @hord_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_3 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_3, m.`MenuItemID`, 1, 315000.00, 0.00, 315000.00, 315000.00, 6, @hist_staff, '2026-09-08 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Tứ Xuyên Hai Ngăn Đặc Biệt' AND @hord_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_3 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_3, m.`MenuItemID`, 2, 85000.00, 0.00, 85000.00, 170000.00, 6, @hist_staff, '2026-09-08 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Rượu Soju Vị Đào Hàn Quốc' AND @hord_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_3 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_3, 1, NULL, 'INV-202609-0003', '2026-09-08 21:45:00', 1275000.00, 102000.00, 63750.00, 0.00, 1440750.00, '2026-09-08 21:45:00' WHERE @hses_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0003');
SET @hinv_3 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0003' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_3, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_3 IS NOT NULL AND ol.`OrderID` = @hord_3 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_3 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_3, 1440750.00, 'CASH', 1, NULL, '2026-09-08 21:45:00', 'Thanh toán CASH - INV-202609-0003' WHERE @hinv_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_3);
SET @htbl_4 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 4);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_4, 1), 'hist_ses_202609_04', 'HS260904', 2, 6, '2026-09-11 18:30:00', '2026-09-11 19:45:00', '2026-09-11 18:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0004');
SET @hses_4 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202609_04' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_4, '2026-09-11 18:30:00', 1, 'Khách HS260904' WHERE @hses_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_4);
SET @hpart_4 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_4 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_4, COALESCE(@htbl_4, 1), @hpart_4, 'ORD-202609-004', @hist_staff, 1, '2026-09-11 18:30:00' WHERE @hses_4 IS NOT NULL AND @hpart_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202609-004');
SET @hord_4 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202609-004' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_4, m.`MenuItemID`, 3, 165000.00, 0.00, 165000.00, 495000.00, 6, @hist_staff, '2026-09-11 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Sườn Heo Non Nướng Sốt BBQ Khói' AND @hord_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_4 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_4, m.`MenuItemID`, 2, 199000.00, 0.00, 199000.00, 398000.00, 6, @hist_staff, '2026-09-11 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Mực Ống Nhồi Thịt Nướng Sốt Cay' AND @hord_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_4 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_4, m.`MenuItemID`, 2, 49000.00, 0.00, 49000.00, 98000.00, 6, @hist_staff, '2026-09-11 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Nấm Đùi Gà Thái Lát Nhúng Lẩu' AND @hord_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_4 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_4, 1, 1, 'INV-202609-0004', '2026-09-11 19:45:00', 991000.00, 79280.00, 49550.00, 99100.00, 1020730.00, '2026-09-11 19:45:00' WHERE @hses_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0004');
SET @hinv_4 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0004' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_4, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_4 IS NOT NULL AND ol.`OrderID` = @hord_4 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_4 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_4, 1020730.00, 'VNPAY', 1, 'VNPAY_HIST_202609_4', '2026-09-11 19:45:00', 'Thanh toán VNPAY - INV-202609-0004' WHERE @hinv_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_4);
SET @htbl_5 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 5);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_5, 1), 'hist_ses_202609_05', 'HS260905', 2, 7, '2026-09-14 19:30:00', '2026-09-14 20:45:00', '2026-09-14 19:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0005');
SET @hses_5 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202609_05' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_5, '2026-09-14 19:30:00', 1, 'Khách HS260905' WHERE @hses_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_5);
SET @hpart_5 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_5 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_5, COALESCE(@htbl_5, 1), @hpart_5, 'ORD-202609-005', @hist_staff, 1, '2026-09-14 19:30:00' WHERE @hses_5 IS NOT NULL AND @hpart_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202609-005');
SET @hord_5 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202609-005' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_5, m.`MenuItemID`, 2, 245000.00, 0.00, 245000.00, 490000.00, 6, @hist_staff, '2026-09-14 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Dẻ Sườn Bò Mỹ Nướng Mật Ong' AND @hord_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_5 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_5, m.`MenuItemID`, 1, 279000.00, 0.00, 279000.00, 279000.00, 6, @hist_staff, '2026-09-14 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND @hord_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_5 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_5, m.`MenuItemID`, 4, 45000.00, 0.00, 45000.00, 180000.00, 6, @hist_staff, '2026-09-14 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Trà Vải Hoa Hồng Thanh Mát' AND @hord_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_5 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_5, 1, NULL, 'INV-202609-0005', '2026-09-14 20:45:00', 949000.00, 75920.00, 47450.00, 0.00, 1072370.00, '2026-09-14 20:45:00' WHERE @hses_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0005');
SET @hinv_5 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0005' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_5, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_5 IS NOT NULL AND ol.`OrderID` = @hord_5 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_5 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_5, 1072370.00, 'VIETQR', 1, 'VIETQR_HIST_202609_5', '2026-09-14 20:45:00', 'Thanh toán VIETQR - INV-202609-0005' WHERE @hinv_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_5);
SET @htbl_6 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 0);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_6, 1), 'hist_ses_202609_06', 'HS260906', 2, 3, '2026-09-17 20:30:00', '2026-09-17 21:45:00', '2026-09-17 20:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0006');
SET @hses_6 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202609_06' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_6, '2026-09-17 20:30:00', 1, 'Khách HS260906' WHERE @hses_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_6);
SET @hpart_6 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_6 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_6, COALESCE(@htbl_6, 1), @hpart_6, 'ORD-202609-006', @hist_staff, 1, '2026-09-17 20:30:00' WHERE @hses_6 IS NOT NULL AND @hpart_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202609-006');
SET @hord_6 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202609-006' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_6, m.`MenuItemID`, 2, 289000.00, 0.00, 289000.00, 578000.00, 6, @hist_staff, '2026-09-17 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Thăn Nội Bò Úc Sốt Tiêu Xanh' AND @hord_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_6 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_6, m.`MenuItemID`, 2, 215000.00, 0.00, 215000.00, 430000.00, 6, @hist_staff, '2026-09-17 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Tôm Sú Nướng Muối Ớt Tây Ninh' AND @hord_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_6 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_6, m.`MenuItemID`, 6, 32000.00, 0.00, 32000.00, 192000.00, 6, @hist_staff, '2026-09-17 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Bia Tiger Bạc Ướp Lạnh' AND @hord_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_6 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_6, 1, 2, 'INV-202609-0006', '2026-09-17 21:45:00', 1200000.00, 96000.00, 60000.00, 50000.00, 1306000.00, '2026-09-17 21:45:00' WHERE @hses_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0006');
SET @hinv_6 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0006' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_6, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_6 IS NOT NULL AND ol.`OrderID` = @hord_6 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_6 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_6, 1306000.00, 'CASH', 1, NULL, '2026-09-17 21:45:00', 'Thanh toán CASH - INV-202609-0006' WHERE @hinv_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_6);
SET @htbl_7 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_7, 1), 'hist_ses_202609_07', 'HS260907', 2, 4, '2026-09-20 18:30:00', '2026-09-20 19:45:00', '2026-09-20 18:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0007');
SET @hses_7 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202609_07' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_7, '2026-09-20 18:30:00', 1, 'Khách HS260907' WHERE @hses_7 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_7);
SET @hpart_7 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_7 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_7, COALESCE(@htbl_7, 1), @hpart_7, 'ORD-202609-007', @hist_staff, 1, '2026-09-20 18:30:00' WHERE @hses_7 IS NOT NULL AND @hpart_7 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202609-007');
SET @hord_7 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202609-007' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_7, m.`MenuItemID`, 1, 899000.00, 0.00, 899000.00, 899000.00, 6, @hist_staff, '2026-09-20 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Lẩu Nướng Bạn Bè (4 Người)' AND @hord_7 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_7 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_7, m.`MenuItemID`, 2, 89000.00, 0.00, 89000.00, 178000.00, 6, @hist_staff, '2026-09-20 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Tokbokki Phô Mai Cay Kéo Sợi' AND @hord_7 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_7 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_7, m.`MenuItemID`, 4, 42000.00, 0.00, 42000.00, 168000.00, 6, @hist_staff, '2026-09-20 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Soda Chanh Dây Bạc Hà' AND @hord_7 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_7 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_7, 1, 1, 'INV-202609-0007', '2026-09-20 19:45:00', 1245000.00, 99600.00, 62250.00, 124500.00, 1282350.00, '2026-09-20 19:45:00' WHERE @hses_7 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0007');
SET @hinv_7 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0007' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_7, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_7 IS NOT NULL AND ol.`OrderID` = @hord_7 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_7 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_7, 1282350.00, 'VNPAY', 1, 'VNPAY_HIST_202609_7', '2026-09-20 19:45:00', 'Thanh toán VNPAY - INV-202609-0007' WHERE @hinv_7 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_7);
SET @htbl_8 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 2);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_8, 1), 'hist_ses_202609_08', 'HS260908', 2, 5, '2026-09-23 19:30:00', '2026-09-23 20:45:00', '2026-09-23 19:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0008');
SET @hses_8 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202609_08' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_8, '2026-09-23 19:30:00', 1, 'Khách HS260908' WHERE @hses_8 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_8);
SET @hpart_8 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_8 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_8, COALESCE(@htbl_8, 1), @hpart_8, 'ORD-202609-008', @hist_staff, 1, '2026-09-23 19:30:00' WHERE @hses_8 IS NOT NULL AND @hpart_8 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202609-008');
SET @hord_8 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202609-008' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_8, m.`MenuItemID`, 2, 395000.00, 0.00, 395000.00, 790000.00, 6, @hist_staff, '2026-09-23 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Bò Wagyu Úc Nướng Đá' AND @hord_8 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_8 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_8, m.`MenuItemID`, 1, 315000.00, 0.00, 315000.00, 315000.00, 6, @hist_staff, '2026-09-23 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Tứ Xuyên Hai Ngăn Đặc Biệt' AND @hord_8 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_8 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_8, m.`MenuItemID`, 2, 85000.00, 0.00, 85000.00, 170000.00, 6, @hist_staff, '2026-09-23 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Rượu Soju Vị Đào Hàn Quốc' AND @hord_8 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_8 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_8, 1, NULL, 'INV-202609-0008', '2026-09-23 20:45:00', 1275000.00, 102000.00, 63750.00, 0.00, 1440750.00, '2026-09-23 20:45:00' WHERE @hses_8 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0008');
SET @hinv_8 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0008' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_8, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_8 IS NOT NULL AND ol.`OrderID` = @hord_8 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_8 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_8, 1440750.00, 'VIETQR', 1, 'VIETQR_HIST_202609_8', '2026-09-23 20:45:00', 'Thanh toán VIETQR - INV-202609-0008' WHERE @hinv_8 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_8);
SET @htbl_9 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 3);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_9, 1), 'hist_ses_202609_09', 'HS260909', 2, 6, '2026-09-26 20:30:00', '2026-09-26 21:45:00', '2026-09-26 20:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0009');
SET @hses_9 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202609_09' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_9, '2026-09-26 20:30:00', 1, 'Khách HS260909' WHERE @hses_9 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_9);
SET @hpart_9 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_9 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_9, COALESCE(@htbl_9, 1), @hpart_9, 'ORD-202609-009', @hist_staff, 1, '2026-09-26 20:30:00' WHERE @hses_9 IS NOT NULL AND @hpart_9 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202609-009');
SET @hord_9 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202609-009' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_9, m.`MenuItemID`, 3, 165000.00, 0.00, 165000.00, 495000.00, 6, @hist_staff, '2026-09-26 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Sườn Heo Non Nướng Sốt BBQ Khói' AND @hord_9 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_9 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_9, m.`MenuItemID`, 2, 199000.00, 0.00, 199000.00, 398000.00, 6, @hist_staff, '2026-09-26 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Mực Ống Nhồi Thịt Nướng Sốt Cay' AND @hord_9 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_9 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_9, m.`MenuItemID`, 2, 49000.00, 0.00, 49000.00, 98000.00, 6, @hist_staff, '2026-09-26 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Nấm Đùi Gà Thái Lát Nhúng Lẩu' AND @hord_9 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_9 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_9, 1, NULL, 'INV-202609-0009', '2026-09-26 21:45:00', 991000.00, 79280.00, 49550.00, 0.00, 1119830.00, '2026-09-26 21:45:00' WHERE @hses_9 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0009');
SET @hinv_9 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0009' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_9, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_9 IS NOT NULL AND ol.`OrderID` = @hord_9 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_9 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_9, 1119830.00, 'CASH', 1, NULL, '2026-09-26 21:45:00', 'Thanh toán CASH - INV-202609-0009' WHERE @hinv_9 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_9);
SET @htbl_10 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 4);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_10, 1), 'hist_ses_202609_10', 'HS260910', 2, 7, '2026-09-29 18:30:00', '2026-09-29 19:45:00', '2026-09-29 18:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0010');
SET @hses_10 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202609_10' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_10, '2026-09-29 18:30:00', 1, 'Khách HS260910' WHERE @hses_10 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_10);
SET @hpart_10 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_10 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_10, COALESCE(@htbl_10, 1), @hpart_10, 'ORD-202609-010', @hist_staff, 1, '2026-09-29 18:30:00' WHERE @hses_10 IS NOT NULL AND @hpart_10 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202609-010');
SET @hord_10 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202609-010' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_10, m.`MenuItemID`, 2, 245000.00, 0.00, 245000.00, 490000.00, 6, @hist_staff, '2026-09-29 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Dẻ Sườn Bò Mỹ Nướng Mật Ong' AND @hord_10 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_10 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_10, m.`MenuItemID`, 1, 279000.00, 0.00, 279000.00, 279000.00, 6, @hist_staff, '2026-09-29 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND @hord_10 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_10 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_10, m.`MenuItemID`, 4, 45000.00, 0.00, 45000.00, 180000.00, 6, @hist_staff, '2026-09-29 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Trà Vải Hoa Hồng Thanh Mát' AND @hord_10 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_10 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_10, 1, 1, 'INV-202609-0010', '2026-09-29 19:45:00', 949000.00, 75920.00, 47450.00, 94900.00, 977470.00, '2026-09-29 19:45:00' WHERE @hses_10 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0010');
SET @hinv_10 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202609-0010' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_10, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_10 IS NOT NULL AND ol.`OrderID` = @hord_10 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_10 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_10, 977470.00, 'VNPAY', 1, 'VNPAY_HIST_202609_10', '2026-09-29 19:45:00', 'Thanh toán VNPAY - INV-202609-0010' WHERE @hinv_10 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_10);
INSERT INTO `inventory_transaction` (`IngredientID`, `TransactionType`, `Quantity`, `BeforeActualStock`, `AfterActualStock`, `BeforeReservedStock`, `AfterReservedStock`, `ReferenceType`, `StaffID`, `Note`, `CreatedAt`) SELECT i.`IngredientID`, 'CONSUME', ROUND(3200000 / GREATEST(i.`CostPerUnit`, 1)), i.`ActualStock`, i.`ActualStock`, i.`ReservedStock`, i.`ReservedStock`, 'ORDER_SERVE', @hist_staff, 'Xuất kho chế biến tháng 2026-09', '2026-09-20 21:00:00' FROM `ingredient` i WHERE i.`Code` = 'NL-BO-BACI' AND NOT EXISTS (SELECT 1 FROM `inventory_transaction` t WHERE t.`Note` = 'Xuất kho chế biến tháng 2026-09');
INSERT INTO `inventory_transaction` (`IngredientID`, `TransactionType`, `Quantity`, `BeforeActualStock`, `AfterActualStock`, `BeforeReservedStock`, `AfterReservedStock`, `ReferenceType`, `StaffID`, `Note`, `CreatedAt`) SELECT i.`IngredientID`, 'EXPORT', ROUND(120000 / GREATEST(i.`CostPerUnit`, 1)), i.`ActualStock`, i.`ActualStock`, i.`ReservedStock`, i.`ReservedStock`, 'WASTAGE', @hist_staff, '[Hao hụt] Kiểm kê kho tháng 2026-09', '2026-09-20 21:00:00' FROM `ingredient` i WHERE i.`Code` = 'NL-RAU-CUON' AND NOT EXISTS (SELECT 1 FROM `inventory_transaction` t WHERE t.`Note` = '[Hao hụt] Kiểm kê kho tháng 2026-09');
SET @htbl_11 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 5);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_11, 1), 'hist_ses_202610_01', 'HS261001', 2, 3, '2026-10-01 18:30:00', '2026-10-01 19:45:00', '2026-10-01 18:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0001');
SET @hses_11 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202610_01' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_11, '2026-10-01 18:30:00', 1, 'Khách HS261001' WHERE @hses_11 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_11);
SET @hpart_11 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_11 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_11, COALESCE(@htbl_11, 1), @hpart_11, 'ORD-202610-001', @hist_staff, 1, '2026-10-01 18:30:00' WHERE @hses_11 IS NOT NULL AND @hpart_11 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-001');
SET @hord_11 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-001' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_11, m.`MenuItemID`, 2, 289000.00, 0.00, 289000.00, 578000.00, 6, @hist_staff, '2026-10-01 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Thăn Nội Bò Úc Sốt Tiêu Xanh' AND @hord_11 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_11 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_11, m.`MenuItemID`, 2, 215000.00, 0.00, 215000.00, 430000.00, 6, @hist_staff, '2026-10-01 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Tôm Sú Nướng Muối Ớt Tây Ninh' AND @hord_11 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_11 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_11, m.`MenuItemID`, 6, 32000.00, 0.00, 32000.00, 192000.00, 6, @hist_staff, '2026-10-01 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Bia Tiger Bạc Ướp Lạnh' AND @hord_11 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_11 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_11, 1, 1, 'INV-202610-0001', '2026-10-01 19:45:00', 1200000.00, 96000.00, 60000.00, 120000.00, 1236000.00, '2026-10-01 19:45:00' WHERE @hses_11 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0001');
SET @hinv_11 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0001' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_11, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_11 IS NOT NULL AND ol.`OrderID` = @hord_11 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_11 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_11, 1236000.00, 'VIETQR', 1, 'VIETQR_HIST_202610_1', '2026-10-01 19:45:00', 'Thanh toán VIETQR - INV-202610-0001' WHERE @hinv_11 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_11);
SET @htbl_12 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 0);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_12, 1), 'hist_ses_202610_02', 'HS261002', 2, 4, '2026-10-04 19:30:00', '2026-10-04 20:45:00', '2026-10-04 19:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0002');
SET @hses_12 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202610_02' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_12, '2026-10-04 19:30:00', 1, 'Khách HS261002' WHERE @hses_12 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_12);
SET @hpart_12 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_12 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_12, COALESCE(@htbl_12, 1), @hpart_12, 'ORD-202610-002', @hist_staff, 1, '2026-10-04 19:30:00' WHERE @hses_12 IS NOT NULL AND @hpart_12 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-002');
SET @hord_12 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-002' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_12, m.`MenuItemID`, 1, 899000.00, 0.00, 899000.00, 899000.00, 6, @hist_staff, '2026-10-04 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Lẩu Nướng Bạn Bè (4 Người)' AND @hord_12 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_12 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_12, m.`MenuItemID`, 2, 89000.00, 0.00, 89000.00, 178000.00, 6, @hist_staff, '2026-10-04 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Tokbokki Phô Mai Cay Kéo Sợi' AND @hord_12 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_12 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_12, m.`MenuItemID`, 4, 42000.00, 0.00, 42000.00, 168000.00, 6, @hist_staff, '2026-10-04 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Soda Chanh Dây Bạc Hà' AND @hord_12 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_12 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_12, 1, NULL, 'INV-202610-0002', '2026-10-04 20:45:00', 1245000.00, 99600.00, 62250.00, 0.00, 1406850.00, '2026-10-04 20:45:00' WHERE @hses_12 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0002');
SET @hinv_12 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0002' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_12, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_12 IS NOT NULL AND ol.`OrderID` = @hord_12 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_12 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_12, 1406850.00, 'CASH', 1, NULL, '2026-10-04 20:45:00', 'Thanh toán CASH - INV-202610-0002' WHERE @hinv_12 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_12);
SET @htbl_13 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_13, 1), 'hist_ses_202610_03', 'HS261003', 2, 5, '2026-10-07 20:30:00', '2026-10-07 21:45:00', '2026-10-07 20:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0003');
SET @hses_13 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202610_03' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_13, '2026-10-07 20:30:00', 1, 'Khách HS261003' WHERE @hses_13 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_13);
SET @hpart_13 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_13 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_13, COALESCE(@htbl_13, 1), @hpart_13, 'ORD-202610-003', @hist_staff, 1, '2026-10-07 20:30:00' WHERE @hses_13 IS NOT NULL AND @hpart_13 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-003');
SET @hord_13 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-003' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_13, m.`MenuItemID`, 2, 395000.00, 0.00, 395000.00, 790000.00, 6, @hist_staff, '2026-10-07 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Bò Wagyu Úc Nướng Đá' AND @hord_13 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_13 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_13, m.`MenuItemID`, 1, 315000.00, 0.00, 315000.00, 315000.00, 6, @hist_staff, '2026-10-07 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Tứ Xuyên Hai Ngăn Đặc Biệt' AND @hord_13 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_13 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_13, m.`MenuItemID`, 2, 85000.00, 0.00, 85000.00, 170000.00, 6, @hist_staff, '2026-10-07 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Rượu Soju Vị Đào Hàn Quốc' AND @hord_13 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_13 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_13, 1, NULL, 'INV-202610-0003', '2026-10-07 21:45:00', 1275000.00, 102000.00, 63750.00, 0.00, 1440750.00, '2026-10-07 21:45:00' WHERE @hses_13 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0003');
SET @hinv_13 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0003' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_13, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_13 IS NOT NULL AND ol.`OrderID` = @hord_13 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_13 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_13, 1440750.00, 'VNPAY', 1, 'VNPAY_HIST_202610_3', '2026-10-07 21:45:00', 'Thanh toán VNPAY - INV-202610-0003' WHERE @hinv_13 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_13);
SET @htbl_14 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 2);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_14, 1), 'hist_ses_202610_04', 'HS261004', 2, 6, '2026-10-10 18:30:00', '2026-10-10 19:45:00', '2026-10-10 18:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0004');
SET @hses_14 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202610_04' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_14, '2026-10-10 18:30:00', 1, 'Khách HS261004' WHERE @hses_14 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_14);
SET @hpart_14 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_14 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_14, COALESCE(@htbl_14, 1), @hpart_14, 'ORD-202610-004', @hist_staff, 1, '2026-10-10 18:30:00' WHERE @hses_14 IS NOT NULL AND @hpart_14 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-004');
SET @hord_14 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-004' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_14, m.`MenuItemID`, 3, 165000.00, 0.00, 165000.00, 495000.00, 6, @hist_staff, '2026-10-10 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Sườn Heo Non Nướng Sốt BBQ Khói' AND @hord_14 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_14 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_14, m.`MenuItemID`, 2, 199000.00, 0.00, 199000.00, 398000.00, 6, @hist_staff, '2026-10-10 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Mực Ống Nhồi Thịt Nướng Sốt Cay' AND @hord_14 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_14 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_14, m.`MenuItemID`, 2, 49000.00, 0.00, 49000.00, 98000.00, 6, @hist_staff, '2026-10-10 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Nấm Đùi Gà Thái Lát Nhúng Lẩu' AND @hord_14 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_14 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_14, 1, 1, 'INV-202610-0004', '2026-10-10 19:45:00', 991000.00, 79280.00, 49550.00, 99100.00, 1020730.00, '2026-10-10 19:45:00' WHERE @hses_14 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0004');
SET @hinv_14 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0004' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_14, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_14 IS NOT NULL AND ol.`OrderID` = @hord_14 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_14 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_14, 1020730.00, 'VIETQR', 1, 'VIETQR_HIST_202610_4', '2026-10-10 19:45:00', 'Thanh toán VIETQR - INV-202610-0004' WHERE @hinv_14 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_14);
SET @htbl_15 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 3);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_15, 1), 'hist_ses_202610_05', 'HS261005', 2, 7, '2026-10-13 19:30:00', '2026-10-13 20:45:00', '2026-10-13 19:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0005');
SET @hses_15 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202610_05' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_15, '2026-10-13 19:30:00', 1, 'Khách HS261005' WHERE @hses_15 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_15);
SET @hpart_15 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_15 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_15, COALESCE(@htbl_15, 1), @hpart_15, 'ORD-202610-005', @hist_staff, 1, '2026-10-13 19:30:00' WHERE @hses_15 IS NOT NULL AND @hpart_15 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-005');
SET @hord_15 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-005' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_15, m.`MenuItemID`, 2, 245000.00, 0.00, 245000.00, 490000.00, 6, @hist_staff, '2026-10-13 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Dẻ Sườn Bò Mỹ Nướng Mật Ong' AND @hord_15 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_15 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_15, m.`MenuItemID`, 1, 279000.00, 0.00, 279000.00, 279000.00, 6, @hist_staff, '2026-10-13 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND @hord_15 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_15 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_15, m.`MenuItemID`, 4, 45000.00, 0.00, 45000.00, 180000.00, 6, @hist_staff, '2026-10-13 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Trà Vải Hoa Hồng Thanh Mát' AND @hord_15 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_15 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_15, 1, NULL, 'INV-202610-0005', '2026-10-13 20:45:00', 949000.00, 75920.00, 47450.00, 0.00, 1072370.00, '2026-10-13 20:45:00' WHERE @hses_15 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0005');
SET @hinv_15 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0005' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_15, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_15 IS NOT NULL AND ol.`OrderID` = @hord_15 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_15 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_15, 1072370.00, 'CASH', 1, NULL, '2026-10-13 20:45:00', 'Thanh toán CASH - INV-202610-0005' WHERE @hinv_15 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_15);
SET @htbl_16 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 4);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_16, 1), 'hist_ses_202610_06', 'HS261006', 2, 3, '2026-10-16 20:30:00', '2026-10-16 21:45:00', '2026-10-16 20:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0006');
SET @hses_16 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202610_06' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_16, '2026-10-16 20:30:00', 1, 'Khách HS261006' WHERE @hses_16 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_16);
SET @hpart_16 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_16 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_16, COALESCE(@htbl_16, 1), @hpart_16, 'ORD-202610-006', @hist_staff, 1, '2026-10-16 20:30:00' WHERE @hses_16 IS NOT NULL AND @hpart_16 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-006');
SET @hord_16 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-006' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_16, m.`MenuItemID`, 2, 289000.00, 0.00, 289000.00, 578000.00, 6, @hist_staff, '2026-10-16 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Thăn Nội Bò Úc Sốt Tiêu Xanh' AND @hord_16 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_16 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_16, m.`MenuItemID`, 2, 215000.00, 0.00, 215000.00, 430000.00, 6, @hist_staff, '2026-10-16 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Tôm Sú Nướng Muối Ớt Tây Ninh' AND @hord_16 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_16 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_16, m.`MenuItemID`, 6, 32000.00, 0.00, 32000.00, 192000.00, 6, @hist_staff, '2026-10-16 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Bia Tiger Bạc Ướp Lạnh' AND @hord_16 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_16 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_16, 1, 2, 'INV-202610-0006', '2026-10-16 21:45:00', 1200000.00, 96000.00, 60000.00, 50000.00, 1306000.00, '2026-10-16 21:45:00' WHERE @hses_16 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0006');
SET @hinv_16 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0006' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_16, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_16 IS NOT NULL AND ol.`OrderID` = @hord_16 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_16 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_16, 1306000.00, 'VNPAY', 1, 'VNPAY_HIST_202610_6', '2026-10-16 21:45:00', 'Thanh toán VNPAY - INV-202610-0006' WHERE @hinv_16 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_16);
SET @htbl_17 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 5);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_17, 1), 'hist_ses_202610_07', 'HS261007', 2, 4, '2026-10-19 18:30:00', '2026-10-19 19:45:00', '2026-10-19 18:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0007');
SET @hses_17 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202610_07' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_17, '2026-10-19 18:30:00', 1, 'Khách HS261007' WHERE @hses_17 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_17);
SET @hpart_17 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_17 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_17, COALESCE(@htbl_17, 1), @hpart_17, 'ORD-202610-007', @hist_staff, 1, '2026-10-19 18:30:00' WHERE @hses_17 IS NOT NULL AND @hpart_17 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-007');
SET @hord_17 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-007' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_17, m.`MenuItemID`, 1, 899000.00, 0.00, 899000.00, 899000.00, 6, @hist_staff, '2026-10-19 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Lẩu Nướng Bạn Bè (4 Người)' AND @hord_17 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_17 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_17, m.`MenuItemID`, 2, 89000.00, 0.00, 89000.00, 178000.00, 6, @hist_staff, '2026-10-19 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Tokbokki Phô Mai Cay Kéo Sợi' AND @hord_17 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_17 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_17, m.`MenuItemID`, 4, 42000.00, 0.00, 42000.00, 168000.00, 6, @hist_staff, '2026-10-19 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Soda Chanh Dây Bạc Hà' AND @hord_17 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_17 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_17, 1, 1, 'INV-202610-0007', '2026-10-19 19:45:00', 1245000.00, 99600.00, 62250.00, 124500.00, 1282350.00, '2026-10-19 19:45:00' WHERE @hses_17 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0007');
SET @hinv_17 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0007' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_17, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_17 IS NOT NULL AND ol.`OrderID` = @hord_17 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_17 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_17, 1282350.00, 'VIETQR', 1, 'VIETQR_HIST_202610_7', '2026-10-19 19:45:00', 'Thanh toán VIETQR - INV-202610-0007' WHERE @hinv_17 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_17);
SET @htbl_18 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 0);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_18, 1), 'hist_ses_202610_08', 'HS261008', 2, 5, '2026-10-22 19:30:00', '2026-10-22 20:45:00', '2026-10-22 19:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0008');
SET @hses_18 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202610_08' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_18, '2026-10-22 19:30:00', 1, 'Khách HS261008' WHERE @hses_18 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_18);
SET @hpart_18 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_18 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_18, COALESCE(@htbl_18, 1), @hpart_18, 'ORD-202610-008', @hist_staff, 1, '2026-10-22 19:30:00' WHERE @hses_18 IS NOT NULL AND @hpart_18 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-008');
SET @hord_18 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-008' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_18, m.`MenuItemID`, 2, 395000.00, 0.00, 395000.00, 790000.00, 6, @hist_staff, '2026-10-22 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Bò Wagyu Úc Nướng Đá' AND @hord_18 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_18 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_18, m.`MenuItemID`, 1, 315000.00, 0.00, 315000.00, 315000.00, 6, @hist_staff, '2026-10-22 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Tứ Xuyên Hai Ngăn Đặc Biệt' AND @hord_18 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_18 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_18, m.`MenuItemID`, 2, 85000.00, 0.00, 85000.00, 170000.00, 6, @hist_staff, '2026-10-22 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Rượu Soju Vị Đào Hàn Quốc' AND @hord_18 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_18 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_18, 1, NULL, 'INV-202610-0008', '2026-10-22 20:45:00', 1275000.00, 102000.00, 63750.00, 0.00, 1440750.00, '2026-10-22 20:45:00' WHERE @hses_18 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0008');
SET @hinv_18 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0008' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_18, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_18 IS NOT NULL AND ol.`OrderID` = @hord_18 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_18 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_18, 1440750.00, 'CASH', 1, NULL, '2026-10-22 20:45:00', 'Thanh toán CASH - INV-202610-0008' WHERE @hinv_18 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_18);
SET @htbl_19 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_19, 1), 'hist_ses_202610_09', 'HS261009', 2, 6, '2026-10-25 20:30:00', '2026-10-25 21:45:00', '2026-10-25 20:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0009');
SET @hses_19 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202610_09' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_19, '2026-10-25 20:30:00', 1, 'Khách HS261009' WHERE @hses_19 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_19);
SET @hpart_19 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_19 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_19, COALESCE(@htbl_19, 1), @hpart_19, 'ORD-202610-009', @hist_staff, 1, '2026-10-25 20:30:00' WHERE @hses_19 IS NOT NULL AND @hpart_19 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-009');
SET @hord_19 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-009' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_19, m.`MenuItemID`, 3, 165000.00, 0.00, 165000.00, 495000.00, 6, @hist_staff, '2026-10-25 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Sườn Heo Non Nướng Sốt BBQ Khói' AND @hord_19 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_19 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_19, m.`MenuItemID`, 2, 199000.00, 0.00, 199000.00, 398000.00, 6, @hist_staff, '2026-10-25 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Mực Ống Nhồi Thịt Nướng Sốt Cay' AND @hord_19 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_19 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_19, m.`MenuItemID`, 2, 49000.00, 0.00, 49000.00, 98000.00, 6, @hist_staff, '2026-10-25 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Nấm Đùi Gà Thái Lát Nhúng Lẩu' AND @hord_19 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_19 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_19, 1, NULL, 'INV-202610-0009', '2026-10-25 21:45:00', 991000.00, 79280.00, 49550.00, 0.00, 1119830.00, '2026-10-25 21:45:00' WHERE @hses_19 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0009');
SET @hinv_19 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0009' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_19, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_19 IS NOT NULL AND ol.`OrderID` = @hord_19 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_19 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_19, 1119830.00, 'VNPAY', 1, 'VNPAY_HIST_202610_9', '2026-10-25 21:45:00', 'Thanh toán VNPAY - INV-202610-0009' WHERE @hinv_19 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_19);
SET @htbl_20 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 2);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_20, 1), 'hist_ses_202610_10', 'HS261010', 2, 7, '2026-10-28 18:30:00', '2026-10-28 19:45:00', '2026-10-28 18:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0010');
SET @hses_20 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202610_10' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_20, '2026-10-28 18:30:00', 1, 'Khách HS261010' WHERE @hses_20 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_20);
SET @hpart_20 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_20 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_20, COALESCE(@htbl_20, 1), @hpart_20, 'ORD-202610-010', @hist_staff, 1, '2026-10-28 18:30:00' WHERE @hses_20 IS NOT NULL AND @hpart_20 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-010');
SET @hord_20 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-010' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_20, m.`MenuItemID`, 2, 245000.00, 0.00, 245000.00, 490000.00, 6, @hist_staff, '2026-10-28 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Dẻ Sườn Bò Mỹ Nướng Mật Ong' AND @hord_20 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_20 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_20, m.`MenuItemID`, 1, 279000.00, 0.00, 279000.00, 279000.00, 6, @hist_staff, '2026-10-28 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND @hord_20 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_20 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_20, m.`MenuItemID`, 4, 45000.00, 0.00, 45000.00, 180000.00, 6, @hist_staff, '2026-10-28 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Trà Vải Hoa Hồng Thanh Mát' AND @hord_20 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_20 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_20, 1, 1, 'INV-202610-0010', '2026-10-28 19:45:00', 949000.00, 75920.00, 47450.00, 94900.00, 977470.00, '2026-10-28 19:45:00' WHERE @hses_20 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0010');
SET @hinv_20 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-0010' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_20, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_20 IS NOT NULL AND ol.`OrderID` = @hord_20 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_20 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_20, 977470.00, 'VIETQR', 1, 'VIETQR_HIST_202610_10', '2026-10-28 19:45:00', 'Thanh toán VIETQR - INV-202610-0010' WHERE @hinv_20 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_20);
INSERT INTO `inventory_transaction` (`IngredientID`, `TransactionType`, `Quantity`, `BeforeActualStock`, `AfterActualStock`, `BeforeReservedStock`, `AfterReservedStock`, `ReferenceType`, `StaffID`, `Note`, `CreatedAt`) SELECT i.`IngredientID`, 'CONSUME', ROUND(3200000 / GREATEST(i.`CostPerUnit`, 1)), i.`ActualStock`, i.`ActualStock`, i.`ReservedStock`, i.`ReservedStock`, 'ORDER_SERVE', @hist_staff, 'Xuất kho chế biến tháng 2026-10', '2026-10-20 21:00:00' FROM `ingredient` i WHERE i.`Code` = 'NL-BO-BACI' AND NOT EXISTS (SELECT 1 FROM `inventory_transaction` t WHERE t.`Note` = 'Xuất kho chế biến tháng 2026-10');
INSERT INTO `inventory_transaction` (`IngredientID`, `TransactionType`, `Quantity`, `BeforeActualStock`, `AfterActualStock`, `BeforeReservedStock`, `AfterReservedStock`, `ReferenceType`, `StaffID`, `Note`, `CreatedAt`) SELECT i.`IngredientID`, 'EXPORT', ROUND(120000 / GREATEST(i.`CostPerUnit`, 1)), i.`ActualStock`, i.`ActualStock`, i.`ReservedStock`, i.`ReservedStock`, 'WASTAGE', @hist_staff, '[Hao hụt] Kiểm kê kho tháng 2026-10', '2026-10-20 21:00:00' FROM `ingredient` i WHERE i.`Code` = 'NL-RAU-CUON' AND NOT EXISTS (SELECT 1 FROM `inventory_transaction` t WHERE t.`Note` = '[Hao hụt] Kiểm kê kho tháng 2026-10');
SET @htbl_21 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 3);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_21, 1), 'hist_ses_202611_01', 'HS261101', 2, 3, '2026-11-02 18:30:00', '2026-11-02 19:45:00', '2026-11-02 18:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0001');
SET @hses_21 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202611_01' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_21, '2026-11-02 18:30:00', 1, 'Khách HS261101' WHERE @hses_21 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_21);
SET @hpart_21 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_21 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_21, COALESCE(@htbl_21, 1), @hpart_21, 'ORD-202611-001', @hist_staff, 1, '2026-11-02 18:30:00' WHERE @hses_21 IS NOT NULL AND @hpart_21 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-001');
SET @hord_21 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-001' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_21, m.`MenuItemID`, 2, 289000.00, 0.00, 289000.00, 578000.00, 6, @hist_staff, '2026-11-02 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Thăn Nội Bò Úc Sốt Tiêu Xanh' AND @hord_21 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_21 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_21, m.`MenuItemID`, 2, 215000.00, 0.00, 215000.00, 430000.00, 6, @hist_staff, '2026-11-02 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Tôm Sú Nướng Muối Ớt Tây Ninh' AND @hord_21 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_21 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_21, m.`MenuItemID`, 6, 32000.00, 0.00, 32000.00, 192000.00, 6, @hist_staff, '2026-11-02 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Bia Tiger Bạc Ướp Lạnh' AND @hord_21 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_21 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_21, 1, 1, 'INV-202611-0001', '2026-11-02 19:45:00', 1200000.00, 96000.00, 60000.00, 120000.00, 1236000.00, '2026-11-02 19:45:00' WHERE @hses_21 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0001');
SET @hinv_21 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0001' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_21, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_21 IS NOT NULL AND ol.`OrderID` = @hord_21 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_21 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_21, 1236000.00, 'CASH', 1, NULL, '2026-11-02 19:45:00', 'Thanh toán CASH - INV-202611-0001' WHERE @hinv_21 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_21);
SET @htbl_22 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 4);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_22, 1), 'hist_ses_202611_02', 'HS261102', 2, 4, '2026-11-05 19:30:00', '2026-11-05 20:45:00', '2026-11-05 19:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0002');
SET @hses_22 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202611_02' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_22, '2026-11-05 19:30:00', 1, 'Khách HS261102' WHERE @hses_22 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_22);
SET @hpart_22 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_22 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_22, COALESCE(@htbl_22, 1), @hpart_22, 'ORD-202611-002', @hist_staff, 1, '2026-11-05 19:30:00' WHERE @hses_22 IS NOT NULL AND @hpart_22 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-002');
SET @hord_22 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-002' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_22, m.`MenuItemID`, 1, 899000.00, 0.00, 899000.00, 899000.00, 6, @hist_staff, '2026-11-05 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Lẩu Nướng Bạn Bè (4 Người)' AND @hord_22 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_22 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_22, m.`MenuItemID`, 2, 89000.00, 0.00, 89000.00, 178000.00, 6, @hist_staff, '2026-11-05 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Tokbokki Phô Mai Cay Kéo Sợi' AND @hord_22 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_22 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_22, m.`MenuItemID`, 4, 42000.00, 0.00, 42000.00, 168000.00, 6, @hist_staff, '2026-11-05 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Soda Chanh Dây Bạc Hà' AND @hord_22 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_22 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_22, 1, NULL, 'INV-202611-0002', '2026-11-05 20:45:00', 1245000.00, 99600.00, 62250.00, 0.00, 1406850.00, '2026-11-05 20:45:00' WHERE @hses_22 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0002');
SET @hinv_22 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0002' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_22, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_22 IS NOT NULL AND ol.`OrderID` = @hord_22 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_22 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_22, 1406850.00, 'VNPAY', 1, 'VNPAY_HIST_202611_2', '2026-11-05 20:45:00', 'Thanh toán VNPAY - INV-202611-0002' WHERE @hinv_22 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_22);
SET @htbl_23 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 5);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_23, 1), 'hist_ses_202611_03', 'HS261103', 2, 5, '2026-11-08 20:30:00', '2026-11-08 21:45:00', '2026-11-08 20:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0003');
SET @hses_23 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202611_03' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_23, '2026-11-08 20:30:00', 1, 'Khách HS261103' WHERE @hses_23 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_23);
SET @hpart_23 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_23 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_23, COALESCE(@htbl_23, 1), @hpart_23, 'ORD-202611-003', @hist_staff, 1, '2026-11-08 20:30:00' WHERE @hses_23 IS NOT NULL AND @hpart_23 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-003');
SET @hord_23 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-003' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_23, m.`MenuItemID`, 2, 395000.00, 0.00, 395000.00, 790000.00, 6, @hist_staff, '2026-11-08 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Bò Wagyu Úc Nướng Đá' AND @hord_23 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_23 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_23, m.`MenuItemID`, 1, 315000.00, 0.00, 315000.00, 315000.00, 6, @hist_staff, '2026-11-08 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Tứ Xuyên Hai Ngăn Đặc Biệt' AND @hord_23 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_23 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_23, m.`MenuItemID`, 2, 85000.00, 0.00, 85000.00, 170000.00, 6, @hist_staff, '2026-11-08 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Rượu Soju Vị Đào Hàn Quốc' AND @hord_23 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_23 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_23, 1, NULL, 'INV-202611-0003', '2026-11-08 21:45:00', 1275000.00, 102000.00, 63750.00, 0.00, 1440750.00, '2026-11-08 21:45:00' WHERE @hses_23 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0003');
SET @hinv_23 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0003' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_23, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_23 IS NOT NULL AND ol.`OrderID` = @hord_23 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_23 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_23, 1440750.00, 'VIETQR', 1, 'VIETQR_HIST_202611_3', '2026-11-08 21:45:00', 'Thanh toán VIETQR - INV-202611-0003' WHERE @hinv_23 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_23);
SET @htbl_24 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 0);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_24, 1), 'hist_ses_202611_04', 'HS261104', 2, 6, '2026-11-11 18:30:00', '2026-11-11 19:45:00', '2026-11-11 18:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0004');
SET @hses_24 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202611_04' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_24, '2026-11-11 18:30:00', 1, 'Khách HS261104' WHERE @hses_24 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_24);
SET @hpart_24 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_24 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_24, COALESCE(@htbl_24, 1), @hpart_24, 'ORD-202611-004', @hist_staff, 1, '2026-11-11 18:30:00' WHERE @hses_24 IS NOT NULL AND @hpart_24 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-004');
SET @hord_24 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-004' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_24, m.`MenuItemID`, 3, 165000.00, 0.00, 165000.00, 495000.00, 6, @hist_staff, '2026-11-11 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Sườn Heo Non Nướng Sốt BBQ Khói' AND @hord_24 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_24 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_24, m.`MenuItemID`, 2, 199000.00, 0.00, 199000.00, 398000.00, 6, @hist_staff, '2026-11-11 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Mực Ống Nhồi Thịt Nướng Sốt Cay' AND @hord_24 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_24 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_24, m.`MenuItemID`, 2, 49000.00, 0.00, 49000.00, 98000.00, 6, @hist_staff, '2026-11-11 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Nấm Đùi Gà Thái Lát Nhúng Lẩu' AND @hord_24 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_24 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_24, 1, 1, 'INV-202611-0004', '2026-11-11 19:45:00', 991000.00, 79280.00, 49550.00, 99100.00, 1020730.00, '2026-11-11 19:45:00' WHERE @hses_24 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0004');
SET @hinv_24 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0004' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_24, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_24 IS NOT NULL AND ol.`OrderID` = @hord_24 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_24 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_24, 1020730.00, 'CASH', 1, NULL, '2026-11-11 19:45:00', 'Thanh toán CASH - INV-202611-0004' WHERE @hinv_24 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_24);
SET @htbl_25 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_25, 1), 'hist_ses_202611_05', 'HS261105', 2, 7, '2026-11-14 19:30:00', '2026-11-14 20:45:00', '2026-11-14 19:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0005');
SET @hses_25 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202611_05' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_25, '2026-11-14 19:30:00', 1, 'Khách HS261105' WHERE @hses_25 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_25);
SET @hpart_25 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_25 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_25, COALESCE(@htbl_25, 1), @hpart_25, 'ORD-202611-005', @hist_staff, 1, '2026-11-14 19:30:00' WHERE @hses_25 IS NOT NULL AND @hpart_25 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-005');
SET @hord_25 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-005' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_25, m.`MenuItemID`, 2, 245000.00, 0.00, 245000.00, 490000.00, 6, @hist_staff, '2026-11-14 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Dẻ Sườn Bò Mỹ Nướng Mật Ong' AND @hord_25 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_25 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_25, m.`MenuItemID`, 1, 279000.00, 0.00, 279000.00, 279000.00, 6, @hist_staff, '2026-11-14 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND @hord_25 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_25 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_25, m.`MenuItemID`, 4, 45000.00, 0.00, 45000.00, 180000.00, 6, @hist_staff, '2026-11-14 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Trà Vải Hoa Hồng Thanh Mát' AND @hord_25 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_25 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_25, 1, NULL, 'INV-202611-0005', '2026-11-14 20:45:00', 949000.00, 75920.00, 47450.00, 0.00, 1072370.00, '2026-11-14 20:45:00' WHERE @hses_25 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0005');
SET @hinv_25 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0005' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_25, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_25 IS NOT NULL AND ol.`OrderID` = @hord_25 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_25 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_25, 1072370.00, 'VNPAY', 1, 'VNPAY_HIST_202611_5', '2026-11-14 20:45:00', 'Thanh toán VNPAY - INV-202611-0005' WHERE @hinv_25 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_25);
SET @htbl_26 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 2);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_26, 1), 'hist_ses_202611_06', 'HS261106', 2, 3, '2026-11-17 20:30:00', '2026-11-17 21:45:00', '2026-11-17 20:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0006');
SET @hses_26 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202611_06' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_26, '2026-11-17 20:30:00', 1, 'Khách HS261106' WHERE @hses_26 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_26);
SET @hpart_26 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_26 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_26, COALESCE(@htbl_26, 1), @hpart_26, 'ORD-202611-006', @hist_staff, 1, '2026-11-17 20:30:00' WHERE @hses_26 IS NOT NULL AND @hpart_26 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-006');
SET @hord_26 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-006' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_26, m.`MenuItemID`, 2, 289000.00, 0.00, 289000.00, 578000.00, 6, @hist_staff, '2026-11-17 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Thăn Nội Bò Úc Sốt Tiêu Xanh' AND @hord_26 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_26 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_26, m.`MenuItemID`, 2, 215000.00, 0.00, 215000.00, 430000.00, 6, @hist_staff, '2026-11-17 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Tôm Sú Nướng Muối Ớt Tây Ninh' AND @hord_26 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_26 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_26, m.`MenuItemID`, 6, 32000.00, 0.00, 32000.00, 192000.00, 6, @hist_staff, '2026-11-17 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Bia Tiger Bạc Ướp Lạnh' AND @hord_26 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_26 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_26, 1, 2, 'INV-202611-0006', '2026-11-17 21:45:00', 1200000.00, 96000.00, 60000.00, 50000.00, 1306000.00, '2026-11-17 21:45:00' WHERE @hses_26 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0006');
SET @hinv_26 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0006' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_26, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_26 IS NOT NULL AND ol.`OrderID` = @hord_26 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_26 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_26, 1306000.00, 'VIETQR', 1, 'VIETQR_HIST_202611_6', '2026-11-17 21:45:00', 'Thanh toán VIETQR - INV-202611-0006' WHERE @hinv_26 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_26);
SET @htbl_27 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 3);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_27, 1), 'hist_ses_202611_07', 'HS261107', 2, 4, '2026-11-20 18:30:00', '2026-11-20 19:45:00', '2026-11-20 18:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0007');
SET @hses_27 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202611_07' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_27, '2026-11-20 18:30:00', 1, 'Khách HS261107' WHERE @hses_27 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_27);
SET @hpart_27 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_27 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_27, COALESCE(@htbl_27, 1), @hpart_27, 'ORD-202611-007', @hist_staff, 1, '2026-11-20 18:30:00' WHERE @hses_27 IS NOT NULL AND @hpart_27 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-007');
SET @hord_27 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-007' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_27, m.`MenuItemID`, 1, 899000.00, 0.00, 899000.00, 899000.00, 6, @hist_staff, '2026-11-20 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Lẩu Nướng Bạn Bè (4 Người)' AND @hord_27 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_27 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_27, m.`MenuItemID`, 2, 89000.00, 0.00, 89000.00, 178000.00, 6, @hist_staff, '2026-11-20 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Tokbokki Phô Mai Cay Kéo Sợi' AND @hord_27 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_27 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_27, m.`MenuItemID`, 4, 42000.00, 0.00, 42000.00, 168000.00, 6, @hist_staff, '2026-11-20 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Soda Chanh Dây Bạc Hà' AND @hord_27 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_27 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_27, 1, 1, 'INV-202611-0007', '2026-11-20 19:45:00', 1245000.00, 99600.00, 62250.00, 124500.00, 1282350.00, '2026-11-20 19:45:00' WHERE @hses_27 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0007');
SET @hinv_27 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0007' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_27, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_27 IS NOT NULL AND ol.`OrderID` = @hord_27 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_27 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_27, 1282350.00, 'CASH', 1, NULL, '2026-11-20 19:45:00', 'Thanh toán CASH - INV-202611-0007' WHERE @hinv_27 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_27);
SET @htbl_28 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 4);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_28, 1), 'hist_ses_202611_08', 'HS261108', 2, 5, '2026-11-23 19:30:00', '2026-11-23 20:45:00', '2026-11-23 19:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0008');
SET @hses_28 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202611_08' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_28, '2026-11-23 19:30:00', 1, 'Khách HS261108' WHERE @hses_28 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_28);
SET @hpart_28 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_28 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_28, COALESCE(@htbl_28, 1), @hpart_28, 'ORD-202611-008', @hist_staff, 1, '2026-11-23 19:30:00' WHERE @hses_28 IS NOT NULL AND @hpart_28 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-008');
SET @hord_28 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-008' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_28, m.`MenuItemID`, 2, 395000.00, 0.00, 395000.00, 790000.00, 6, @hist_staff, '2026-11-23 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Bò Wagyu Úc Nướng Đá' AND @hord_28 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_28 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_28, m.`MenuItemID`, 1, 315000.00, 0.00, 315000.00, 315000.00, 6, @hist_staff, '2026-11-23 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Tứ Xuyên Hai Ngăn Đặc Biệt' AND @hord_28 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_28 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_28, m.`MenuItemID`, 2, 85000.00, 0.00, 85000.00, 170000.00, 6, @hist_staff, '2026-11-23 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Rượu Soju Vị Đào Hàn Quốc' AND @hord_28 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_28 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_28, 1, NULL, 'INV-202611-0008', '2026-11-23 20:45:00', 1275000.00, 102000.00, 63750.00, 0.00, 1440750.00, '2026-11-23 20:45:00' WHERE @hses_28 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0008');
SET @hinv_28 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0008' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_28, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_28 IS NOT NULL AND ol.`OrderID` = @hord_28 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_28 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_28, 1440750.00, 'VNPAY', 1, 'VNPAY_HIST_202611_8', '2026-11-23 20:45:00', 'Thanh toán VNPAY - INV-202611-0008' WHERE @hinv_28 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_28);
SET @htbl_29 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 5);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_29, 1), 'hist_ses_202611_09', 'HS261109', 2, 6, '2026-11-26 20:30:00', '2026-11-26 21:45:00', '2026-11-26 20:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0009');
SET @hses_29 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202611_09' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_29, '2026-11-26 20:30:00', 1, 'Khách HS261109' WHERE @hses_29 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_29);
SET @hpart_29 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_29 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_29, COALESCE(@htbl_29, 1), @hpart_29, 'ORD-202611-009', @hist_staff, 1, '2026-11-26 20:30:00' WHERE @hses_29 IS NOT NULL AND @hpart_29 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-009');
SET @hord_29 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-009' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_29, m.`MenuItemID`, 3, 165000.00, 0.00, 165000.00, 495000.00, 6, @hist_staff, '2026-11-26 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Sườn Heo Non Nướng Sốt BBQ Khói' AND @hord_29 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_29 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_29, m.`MenuItemID`, 2, 199000.00, 0.00, 199000.00, 398000.00, 6, @hist_staff, '2026-11-26 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Mực Ống Nhồi Thịt Nướng Sốt Cay' AND @hord_29 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_29 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_29, m.`MenuItemID`, 2, 49000.00, 0.00, 49000.00, 98000.00, 6, @hist_staff, '2026-11-26 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Nấm Đùi Gà Thái Lát Nhúng Lẩu' AND @hord_29 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_29 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_29, 1, NULL, 'INV-202611-0009', '2026-11-26 21:45:00', 991000.00, 79280.00, 49550.00, 0.00, 1119830.00, '2026-11-26 21:45:00' WHERE @hses_29 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0009');
SET @hinv_29 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0009' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_29, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_29 IS NOT NULL AND ol.`OrderID` = @hord_29 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_29 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_29, 1119830.00, 'VIETQR', 1, 'VIETQR_HIST_202611_9', '2026-11-26 21:45:00', 'Thanh toán VIETQR - INV-202611-0009' WHERE @hinv_29 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_29);
SET @htbl_30 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 0);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@htbl_30, 1), 'hist_ses_202611_10', 'HS261110', 2, 7, '2026-11-29 18:30:00', '2026-11-29 19:45:00', '2026-11-29 18:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0010');
SET @hses_30 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'hist_ses_202611_10' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @hses_30, '2026-11-29 18:30:00', 1, 'Khách HS261110' WHERE @hses_30 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @hses_30);
SET @hpart_30 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @hses_30 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @hses_30, COALESCE(@htbl_30, 1), @hpart_30, 'ORD-202611-010', @hist_staff, 1, '2026-11-29 18:30:00' WHERE @hses_30 IS NOT NULL AND @hpart_30 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-010');
SET @hord_30 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-010' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_30, m.`MenuItemID`, 2, 245000.00, 0.00, 245000.00, 490000.00, 6, @hist_staff, '2026-11-29 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Dẻ Sườn Bò Mỹ Nướng Mật Ong' AND @hord_30 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_30 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_30, m.`MenuItemID`, 1, 279000.00, 0.00, 279000.00, 279000.00, 6, @hist_staff, '2026-11-29 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND @hord_30 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_30 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @hord_30, m.`MenuItemID`, 4, 45000.00, 0.00, 45000.00, 180000.00, 6, @hist_staff, '2026-11-29 18:30:00' FROM `menuitem` m WHERE m.`Name` = 'Trà Vải Hoa Hồng Thanh Mát' AND @hord_30 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @hord_30 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @hses_30, 1, 1, 'INV-202611-0010', '2026-11-29 19:45:00', 949000.00, 75920.00, 47450.00, 94900.00, 977470.00, '2026-11-29 19:45:00' WHERE @hses_30 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0010');
SET @hinv_30 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0010' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @hinv_30, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @hinv_30 IS NOT NULL AND ol.`OrderID` = @hord_30 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @hinv_30 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @hinv_30, 977470.00, 'CASH', 1, NULL, '2026-11-29 19:45:00', 'Thanh toán CASH - INV-202611-0010' WHERE @hinv_30 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @hinv_30);
INSERT INTO `inventory_transaction` (`IngredientID`, `TransactionType`, `Quantity`, `BeforeActualStock`, `AfterActualStock`, `BeforeReservedStock`, `AfterReservedStock`, `ReferenceType`, `StaffID`, `Note`, `CreatedAt`) SELECT i.`IngredientID`, 'CONSUME', ROUND(3200000 / GREATEST(i.`CostPerUnit`, 1)), i.`ActualStock`, i.`ActualStock`, i.`ReservedStock`, i.`ReservedStock`, 'ORDER_SERVE', @hist_staff, 'Xuất kho chế biến tháng 2026-11', '2026-11-20 21:00:00' FROM `ingredient` i WHERE i.`Code` = 'NL-BO-BACI' AND NOT EXISTS (SELECT 1 FROM `inventory_transaction` t WHERE t.`Note` = 'Xuất kho chế biến tháng 2026-11');
INSERT INTO `inventory_transaction` (`IngredientID`, `TransactionType`, `Quantity`, `BeforeActualStock`, `AfterActualStock`, `BeforeReservedStock`, `AfterReservedStock`, `ReferenceType`, `StaffID`, `Note`, `CreatedAt`) SELECT i.`IngredientID`, 'EXPORT', ROUND(120000 / GREATEST(i.`CostPerUnit`, 1)), i.`ActualStock`, i.`ActualStock`, i.`ReservedStock`, i.`ReservedStock`, 'WASTAGE', @hist_staff, '[Hao hụt] Kiểm kê kho tháng 2026-11', '2026-11-20 21:00:00' FROM `ingredient` i WHERE i.`Code` = 'NL-RAU-CUON' AND NOT EXISTS (SELECT 1 FROM `inventory_transaction` t WHERE t.`Note` = '[Hao hụt] Kiểm kê kho tháng 2026-11');

-- -----------------------------------------------------------------------------
-- 14. ĐỒNG BỘ TỒN KHO MÓN THEO NGUYÊN LIỆU, THÊM KHUYẾN MÃI & HÓA ĐƠN ÁP DỤNG
-- -----------------------------------------------------------------------------

SET @cat_nuong_14 = (SELECT `CategoryID` FROM `category` WHERE `Name` = 'Đồ nướng' ORDER BY `CategoryID` ASC LIMIT 1);
SET @pstaff_14 = (SELECT `StaffID` FROM `staff` WHERE `Status` = 1 ORDER BY `StaffID` ASC LIMIT 1);

-- 14.1 Đồng bộ StockQuantity cho các món chưa có số lượng theo đúng lượng nguyên liệu khả dụng trong kho
UPDATE `menuitem` m
INNER JOIN (
  SELECT ri.`MenuItemID`,
         LEAST(999, FLOOR(MIN(GREATEST(0, i.`ActualStock` - i.`ReservedStock`) / ri.`QuantityRequired`))) AS calc_stock
  FROM `recipe_ingredient` ri
  INNER JOIN `ingredient` i ON i.`IngredientID` = ri.`IngredientID`
  WHERE ri.`OptionValueID` IS NULL AND ri.`QuantityRequired` > 0
  GROUP BY ri.`MenuItemID`
) calc ON calc.`MenuItemID` = m.`MenuItemID`
SET m.`StockQuantity` = calc.calc_stock
WHERE m.`StockQuantity` IS NULL;

-- 14.2 Bổ sung 3 chương trình khuyến mãi mới (ID 3, 4, 5)
INSERT IGNORE INTO `promotion`
  (`PromotionID`, `RestaurantID`, `Name`, `Description`, `ApplyLevel`, `DiscountType`, `DiscountValue`,
   `TargetCategoryID`, `MinOrderAmount`, `MinItemQuantity`, `StartDate`, `EndDate`, `IsActive`, `UsedCount`)
VALUES
  (3, 1, 'Ưu đãi Cuối Tuần Giảm 15%', 'Giảm 15% tổng hóa đơn từ 1.000.000đ trở lên', 'INVOICE', 'PERCENT', 15.00, NULL, 1000000.00, 1, '2026-09-01 00:00:00', '2026-12-31 23:59:59', 1, 2),
  (4, 1, 'Giảm 100K Tiệc Lẩu & Nướng', 'Giảm trực tiếp 100.000đ cho hóa đơn từ 1.500.000đ', 'INVOICE', 'FIXED', 100000.00, NULL, 1500000.00, 1, '2026-09-01 00:00:00', '2026-12-31 23:59:59', 1, 2),
  (5, 1, 'Ưu đãi Đồ Nướng Giảm 12%', 'Giảm 12% nhóm món Đồ nướng cho hóa đơn từ 400.000đ', 'CATEGORY', 'PERCENT', 12.00, @cat_nuong_14, 400000.00, 1, '2026-09-01 00:00:00', '2026-12-31 23:59:59', 1, 2);

SET @ptbl_1 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 2);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@ptbl_1, 1), 'promo_ses_202611_11', 'PM1111', 2, 5, '2026-11-28 19:30:00', '2026-11-28 21:00:00', '2026-11-28 19:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0011');
SET @pses_1 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'promo_ses_202611_11' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @pses_1, '2026-11-28 19:30:00', 1, 'Khách PM1111' WHERE @pses_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @pses_1);
SET @ppart_1 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @pses_1 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @pses_1, COALESCE(@ptbl_1, 1), @ppart_1, 'ORD-202611-011', @pstaff_14, 1, '2026-11-28 19:30:00' WHERE @pses_1 IS NOT NULL AND @ppart_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-011');
SET @pord_1 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-011' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_1, m.`MenuItemID`, 2, 395000.00, 0.00, 395000.00, 790000.00, 6, @pstaff_14, '2026-11-28 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Bò Wagyu Úc Nướng Đá' AND @pord_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_1 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_1, m.`MenuItemID`, 2, 345000.00, 0.00, 345000.00, 690000.00, 6, @pstaff_14, '2026-11-28 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Tôm Hùm Baby Nướng Phô Mai' AND @pord_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_1 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_1, m.`MenuItemID`, 4, 45000.00, 0.00, 45000.00, 180000.00, 6, @pstaff_14, '2026-11-28 19:30:00' FROM `menuitem` m WHERE m.`Name` = 'Trà Đào Cam Sả Giải Nhiệt' AND @pord_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_1 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @pses_1, 1, 3, 'INV-202611-0011', '2026-11-28 21:00:00', 1660000.00, 132800.00, 83000.00, 249000.00, 1626800.00, '2026-11-28 21:00:00' WHERE @pses_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0011');
SET @pinv_1 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0011' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @pinv_1, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @pinv_1 IS NOT NULL AND ol.`OrderID` = @pord_1 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @pinv_1 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @pinv_1, 1626800.00, 'VNPAY', 1, 'VNPAY_PROMO_INV-202611-0011', '2026-11-28 21:00:00', 'Thanh toán VNPAY - INV-202611-0011' WHERE @pinv_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @pinv_1);
SET @ptbl_2 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 3);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@ptbl_2, 1), 'promo_ses_202611_12', 'PM1112', 2, 4, '2026-11-30 20:00:00', '2026-11-30 21:20:00', '2026-11-30 20:00:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0012');
SET @pses_2 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'promo_ses_202611_12' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @pses_2, '2026-11-30 20:00:00', 1, 'Khách PM1112' WHERE @pses_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @pses_2);
SET @ppart_2 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @pses_2 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @pses_2, COALESCE(@ptbl_2, 1), @ppart_2, 'ORD-202611-012', @pstaff_14, 1, '2026-11-30 20:00:00' WHERE @pses_2 IS NOT NULL AND @ppart_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-012');
SET @pord_2 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-012' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_2, m.`MenuItemID`, 2, 245000.00, 0.00, 245000.00, 490000.00, 6, @pstaff_14, '2026-11-30 20:00:00' FROM `menuitem` m WHERE m.`Name` = 'Dẻ Sườn Bò Mỹ Nướng Mật Ong' AND @pord_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_2 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_2, m.`MenuItemID`, 2, 289000.00, 0.00, 289000.00, 578000.00, 6, @pstaff_14, '2026-11-30 20:00:00' FROM `menuitem` m WHERE m.`Name` = 'Thăn Nội Bò Úc Sốt Tiêu Xanh' AND @pord_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_2 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_2, m.`MenuItemID`, 2, 32000.00, 0.00, 32000.00, 64000.00, 6, @pstaff_14, '2026-11-30 20:00:00' FROM `menuitem` m WHERE m.`Name` = 'Bia Tiger Bạc Ướp Lạnh' AND @pord_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_2 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @pses_2, 1, 5, 'INV-202611-0012', '2026-11-30 21:20:00', 1132000.00, 90560.00, 56600.00, 128160.00, 1151000.00, '2026-11-30 21:20:00' WHERE @pses_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0012');
SET @pinv_2 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-0012' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @pinv_2, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @pinv_2 IS NOT NULL AND ol.`OrderID` = @pord_2 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @pinv_2 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @pinv_2, 1151000.00, 'CASH', 1, NULL, '2026-11-30 21:20:00', 'Thanh toán CASH - INV-202611-0012' WHERE @pinv_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @pinv_2);
SET @ptbl_3 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 4);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@ptbl_3, 1), 'promo_ses_202612_14', 'PM1214', 2, 8, '2026-12-04 19:15:00', '2026-12-04 21:00:00', '2026-12-04 19:15:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0014');
SET @pses_3 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'promo_ses_202612_14' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @pses_3, '2026-12-04 19:15:00', 1, 'Khách PM1214' WHERE @pses_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @pses_3);
SET @ppart_3 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @pses_3 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @pses_3, COALESCE(@ptbl_3, 1), @ppart_3, 'ORD-202612-014', @pstaff_14, 1, '2026-12-04 19:15:00' WHERE @pses_3 IS NOT NULL AND @ppart_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202612-014');
SET @pord_3 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202612-014' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_3, m.`MenuItemID`, 1, 1590000.00, 0.00, 1590000.00, 1590000.00, 6, @pstaff_14, '2026-12-04 19:15:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Tiệc Sinh Nhật (8 Người)' AND @pord_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_3 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_3, m.`MenuItemID`, 2, 59000.00, 0.00, 59000.00, 118000.00, 6, @pstaff_14, '2026-12-04 19:15:00' FROM `menuitem` m WHERE m.`Name` = 'Khoai Tây Chiên Lắc Phô Mai Trứng Muối' AND @pord_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_3 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_3, m.`MenuItemID`, 4, 45000.00, 0.00, 45000.00, 180000.00, 6, @pstaff_14, '2026-12-04 19:15:00' FROM `menuitem` m WHERE m.`Name` = 'Trà Vải Hoa Hồng Thanh Mát' AND @pord_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_3 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @pses_3, 1, 4, 'INV-202612-0014', '2026-12-04 21:00:00', 1888000.00, 151040.00, 94400.00, 100000.00, 2033440.00, '2026-12-04 21:00:00' WHERE @pses_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0014');
SET @pinv_3 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0014' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @pinv_3, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @pinv_3 IS NOT NULL AND ol.`OrderID` = @pord_3 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @pinv_3 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @pinv_3, 2033440.00, 'VIETQR', 1, 'VIETQR_PROMO_INV-202612-0014', '2026-12-04 21:00:00', 'Thanh toán VIETQR - INV-202612-0014' WHERE @pinv_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @pinv_3);
SET @ptbl_4 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 5);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@ptbl_4, 1), 'promo_ses_202612_15', 'PM1215', 2, 3, '2026-12-09 18:45:00', '2026-12-09 20:00:00', '2026-12-09 18:45:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0015');
SET @pses_4 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'promo_ses_202612_15' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @pses_4, '2026-12-09 18:45:00', 1, 'Khách PM1215' WHERE @pses_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @pses_4);
SET @ppart_4 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @pses_4 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @pses_4, COALESCE(@ptbl_4, 1), @ppart_4, 'ORD-202612-015', @pstaff_14, 1, '2026-12-09 18:45:00' WHERE @pses_4 IS NOT NULL AND @ppart_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202612-015');
SET @pord_4 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202612-015' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_4, m.`MenuItemID`, 2, 215000.00, 0.00, 215000.00, 430000.00, 6, @pstaff_14, '2026-12-09 18:45:00' FROM `menuitem` m WHERE m.`Name` = 'Tôm Sú Nướng Muối Ớt Tây Ninh' AND @pord_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_4 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_4, m.`MenuItemID`, 2, 169000.00, 0.00, 169000.00, 338000.00, 6, @pstaff_14, '2026-12-09 18:45:00' FROM `menuitem` m WHERE m.`Name` = 'Bò Cuộn Phô Mai Mozzarella' AND @pord_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_4 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @pses_4, 1, 5, 'INV-202612-0015', '2026-12-09 20:00:00', 768000.00, 61440.00, 38400.00, 92160.00, 775680.00, '2026-12-09 20:00:00' WHERE @pses_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0015');
SET @pinv_4 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0015' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @pinv_4, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @pinv_4 IS NOT NULL AND ol.`OrderID` = @pord_4 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @pinv_4 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @pinv_4, 775680.00, 'CASH', 1, NULL, '2026-12-09 20:00:00', 'Thanh toán CASH - INV-202612-0015' WHERE @pinv_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @pinv_4);
SET @ptbl_5 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 0);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@ptbl_5, 1), 'promo_ses_202612_16', 'PM1216', 2, 5, '2026-12-12 20:30:00', '2026-12-12 22:00:00', '2026-12-12 20:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0016');
SET @pses_5 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'promo_ses_202612_16' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @pses_5, '2026-12-12 20:30:00', 1, 'Khách PM1216' WHERE @pses_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @pses_5);
SET @ppart_5 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @pses_5 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @pses_5, COALESCE(@ptbl_5, 1), @ppart_5, 'ORD-202612-016', @pstaff_14, 1, '2026-12-12 20:30:00' WHERE @pses_5 IS NOT NULL AND @ppart_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202612-016');
SET @pord_5 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202612-016' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_5, m.`MenuItemID`, 1, 990000.00, 0.00, 990000.00, 990000.00, 6, @pstaff_14, '2026-12-12 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Đại Tiệc Hải Sản Biển (4–5 Người)' AND @pord_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_5 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_5, m.`MenuItemID`, 1, 315000.00, 0.00, 315000.00, 315000.00, 6, @pstaff_14, '2026-12-12 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Tứ Xuyên Hai Ngăn Đặc Biệt' AND @pord_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_5 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_5, m.`MenuItemID`, 3, 42000.00, 0.00, 42000.00, 126000.00, 6, @pstaff_14, '2026-12-12 20:30:00' FROM `menuitem` m WHERE m.`Name` = 'Soda Chanh Dây Bạc Hà' AND @pord_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_5 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @pses_5, 1, 3, 'INV-202612-0016', '2026-12-12 22:00:00', 1431000.00, 114480.00, 71550.00, 214650.00, 1402380.00, '2026-12-12 22:00:00' WHERE @pses_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0016');
SET @pinv_5 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0016' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @pinv_5, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @pinv_5 IS NOT NULL AND ol.`OrderID` = @pord_5 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @pinv_5 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @pinv_5, 1402380.00, 'VNPAY', 1, 'VNPAY_PROMO_INV-202612-0016', '2026-12-12 22:00:00', 'Thanh toán VNPAY - INV-202612-0016' WHERE @pinv_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @pinv_5);
SET @ptbl_6 = (SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT COALESCE(@ptbl_6, 1), 'promo_ses_202612_17', 'PM1217', 2, 4, '2026-12-16 12:30:00', '2026-12-16 14:00:00', '2026-12-16 12:30:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0017');
SET @pses_6 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'promo_ses_202612_17' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @pses_6, '2026-12-16 12:30:00', 1, 'Khách PM1217' WHERE @pses_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @pses_6);
SET @ppart_6 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @pses_6 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @pses_6, COALESCE(@ptbl_6, 1), @ppart_6, 'ORD-202612-017', @pstaff_14, 1, '2026-12-16 12:30:00' WHERE @pses_6 IS NOT NULL AND @ppart_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202612-017');
SET @pord_6 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202612-017' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_6, m.`MenuItemID`, 2, 395000.00, 0.00, 395000.00, 790000.00, 6, @pstaff_14, '2026-12-16 12:30:00' FROM `menuitem` m WHERE m.`Name` = 'Bò Wagyu Úc Nướng Đá' AND @pord_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_6 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_6, m.`MenuItemID`, 2, 289000.00, 0.00, 289000.00, 578000.00, 6, @pstaff_14, '2026-12-16 12:30:00' FROM `menuitem` m WHERE m.`Name` = 'Thăn Nội Bò Úc Sốt Tiêu Xanh' AND @pord_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_6 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @pord_6, m.`MenuItemID`, 1, 295000.00, 0.00, 295000.00, 295000.00, 6, @pstaff_14, '2026-12-16 12:30:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Nấm Thiên Nhiên Đặc Biệt' AND @pord_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @pord_6 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @pses_6, 1, 4, 'INV-202612-0017', '2026-12-16 14:00:00', 1663000.00, 133040.00, 83150.00, 100000.00, 1779190.00, '2026-12-16 14:00:00' WHERE @pses_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0017');
SET @pinv_6 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0017' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @pinv_6, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @pinv_6 IS NOT NULL AND ol.`OrderID` = @pord_6 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @pinv_6 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @pinv_6, 1779190.00, 'VIETQR', 1, 'VIETQR_PROMO_INV-202612-0017', '2026-12-16 14:00:00', 'Thanh toán VIETQR - INV-202612-0017' WHERE @pinv_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @pinv_6);

-- -----------------------------------------------------------------------------
-- 15. ĐỐI CHIẾU ĐỊNH LƯỢNG 5 MÓN CÒN LẠI & ĐỒNG BỘ TOÀN BỘ TỒN KHO MENU - KHO
-- -----------------------------------------------------------------------------

INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`)
SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 200.000, i.`UnitCode`
FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-BO-BACI'
WHERE m.`Name` = 'Bò Wagyu Úc Nướng Đá'
  AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`OptionValueID` IS NULL);

INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`)
SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 200.000, i.`UnitCode`
FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-HS-TOM'
WHERE m.`Name` = 'Tôm Hùm Baby Nướng Phô Mai'
  AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`OptionValueID` IS NULL);

INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`)
SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 150.000, i.`UnitCode`
FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-NAM-KC'
WHERE m.`Name` = 'Lẩu Nấm Thiên Nhiên Đặc Biệt'
  AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`OptionValueID` IS NULL);

INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`)
SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 20.000, i.`UnitCode`
FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-RAU-CUON'
WHERE m.`Name` = 'Trà Đào Cam Sả Giải Nhiệt'
  AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`OptionValueID` IS NULL);

INSERT INTO `recipe_ingredient` (`MenuItemID`, `IngredientID`, `OptionValueID`, `QuantityRequired`, `UnitCode`)
SELECT m.`MenuItemID`, i.`IngredientID`, NULL, 400.000, i.`UnitCode`
FROM `menuitem` m INNER JOIN `ingredient` i ON i.`Code` = 'NL-BO-BACI'
WHERE m.`Name` = 'Combo Tiệc Sinh Nhật (8 Người)'
  AND NOT EXISTS (SELECT 1 FROM `recipe_ingredient` ri WHERE ri.`MenuItemID` = m.`MenuItemID` AND ri.`OptionValueID` IS NULL);

-- Đồng bộ StockQuantity cho toàn bộ món có công thức nguyên liệu
UPDATE `menuitem` m
INNER JOIN (
  SELECT ri.`MenuItemID`,
         LEAST(999, FLOOR(MIN(GREATEST(0, i.`ActualStock` - i.`ReservedStock`) / ri.`QuantityRequired`))) AS calc_stock
  FROM `recipe_ingredient` ri
  INNER JOIN `ingredient` i ON i.`IngredientID` = ri.`IngredientID`
  WHERE ri.`OptionValueID` IS NULL AND ri.`QuantityRequired` > 0
  GROUP BY ri.`MenuItemID`
) calc ON calc.`MenuItemID` = m.`MenuItemID`
SET m.`StockQuantity` = calc.calc_stock,
    m.`IsAvailable` = CASE WHEN calc.calc_stock <= 0 THEN 0 ELSE 1 END;

-- -----------------------------------------------------------------------------
-- 16. BỔ SUNG HÓA ĐƠN NGẪU NHIÊN CHO 3 THÁNG GẦN ĐÂY (10/2026, 11/2026, 12/2026)
-- -----------------------------------------------------------------------------

SET @rstaff_16 = COALESCE((SELECT `StaffID` FROM `staff` WHERE `Username` = 'waiter1' LIMIT 1), 1);

SET @rtbl_1 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 1), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_1, 'rand_ses_202610_r1', 'R1001', 2, 3, '2026-10-16 20:05:00', '2026-10-16 21:05:00', '2026-10-16 20:05:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R001');
SET @rses_1 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202610_r1' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_1, '2026-10-16 20:05:00', 1, 'Khách R1001' WHERE @rses_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_1);
SET @rpart_1 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_1 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_1, @rtbl_1, @rpart_1, 'ORD-202610-R001', @rstaff_16, 1, '2026-10-16 20:05:00' WHERE @rses_1 IS NOT NULL AND @rpart_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-R001');
SET @rord_1 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-R001' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_1, m.`MenuItemID`, 3, 75000.00, 0.00, 75000.00, 225000.00, 6, @rstaff_16, '2026-10-16 20:05:00' FROM `menuitem` m WHERE m.`Name` = 'Bánh Gạo Cay Tokbokki Phô Mai' AND @rord_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_1 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_1, m.`MenuItemID`, 3, 95000.00, 0.00, 95000.00, 285000.00, 6, @rstaff_16, '2026-10-16 20:05:00' FROM `menuitem` m WHERE m.`Name` = 'Sườn Sụn Non Nhúng Lẩu' AND @rord_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_1 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_1, 1, NULL, 'INV-202610-R001', '2026-10-16 21:05:00', 510000.00, 40800.00, 25500.00, 0.00, 576300.00, '2026-10-16 21:05:00' WHERE @rses_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R001');
SET @rinv_1 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R001' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_1, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_1 IS NOT NULL AND ol.`OrderID` = @rord_1 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_1 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_1, 576300.00, 'CASH', 1, 'CASH_RAND_INV-202610-R001', '2026-10-16 21:05:00', 'Thanh toán CASH - INV-202610-R001' WHERE @rinv_1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_1);

SET @rtbl_2 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 5), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_2, 'rand_ses_202610_r2', 'R1002', 2, 2, '2026-10-01 12:15:00', '2026-10-01 13:15:00', '2026-10-01 12:15:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R002');
SET @rses_2 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202610_r2' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_2, '2026-10-01 12:15:00', 1, 'Khách R1002' WHERE @rses_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_2);
SET @rpart_2 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_2 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_2, @rtbl_2, @rpart_2, 'ORD-202610-R002', @rstaff_16, 1, '2026-10-01 12:15:00' WHERE @rses_2 IS NOT NULL AND @rpart_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-R002');
SET @rord_2 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-R002' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_2, m.`MenuItemID`, 2, 245000.00, 0.00, 245000.00, 490000.00, 6, @rstaff_16, '2026-10-01 12:15:00' FROM `menuitem` m WHERE m.`Name` = 'Dẻ Sườn Bò Mỹ Nướng Mật Ong' AND @rord_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_2 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_2, m.`MenuItemID`, 1, 335000.00, 0.00, 335000.00, 335000.00, 6, @rstaff_16, '2026-10-01 12:15:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Riêu Cua Bắp Bò Sườn Sụn' AND @rord_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_2 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_2, 1, NULL, 'INV-202610-R002', '2026-10-01 13:15:00', 825000.00, 66000.00, 41250.00, 0.00, 932250.00, '2026-10-01 13:15:00' WHERE @rses_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R002');
SET @rinv_2 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R002' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_2, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_2 IS NOT NULL AND ol.`OrderID` = @rord_2 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_2 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_2, 932250.00, 'CASH', 1, 'CASH_RAND_INV-202610-R002', '2026-10-01 13:15:00', 'Thanh toán CASH - INV-202610-R002' WHERE @rinv_2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_2);

SET @rtbl_3 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 6), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_3, 'rand_ses_202610_r3', 'R1003', 2, 2, '2026-10-23 13:35:00', '2026-10-23 14:35:00', '2026-10-23 13:35:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R003');
SET @rses_3 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202610_r3' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_3, '2026-10-23 13:35:00', 1, 'Khách R1003' WHERE @rses_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_3);
SET @rpart_3 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_3 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_3, @rtbl_3, @rpart_3, 'ORD-202610-R003', @rstaff_16, 1, '2026-10-23 13:35:00' WHERE @rses_3 IS NOT NULL AND @rpart_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-R003');
SET @rord_3 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-R003' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_3, m.`MenuItemID`, 3, 39000.00, 0.00, 39000.00, 117000.00, 6, @rstaff_16, '2026-10-23 13:35:00' FROM `menuitem` m WHERE m.`Name` = 'Miến Khoai Lang Hàn Quốc Nhúng Lẩu' AND @rord_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_3 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_3, m.`MenuItemID`, 2, 139000.00, 0.00, 139000.00, 278000.00, 6, @rstaff_16, '2026-10-23 13:35:00' FROM `menuitem` m WHERE m.`Name` = 'Hàu Sữa Pháp Nướng Mỡ Hành Đậu Phộng' AND @rord_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_3 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_3, m.`MenuItemID`, 3, 45000.00, 0.00, 45000.00, 135000.00, 6, @rstaff_16, '2026-10-23 13:35:00' FROM `menuitem` m WHERE m.`Name` = 'Trà Đào Cam Sả Giải Nhiệt' AND @rord_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_3 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_3, 1, NULL, 'INV-202610-R003', '2026-10-23 14:35:00', 530000.00, 42400.00, 26500.00, 0.00, 598900.00, '2026-10-23 14:35:00' WHERE @rses_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R003');
SET @rinv_3 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R003' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_3, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_3 IS NOT NULL AND ol.`OrderID` = @rord_3 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_3 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_3, 598900.00, 'CASH', 1, 'CASH_RAND_INV-202610-R003', '2026-10-23 14:35:00', 'Thanh toán CASH - INV-202610-R003' WHERE @rinv_3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_3);

SET @rtbl_4 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 5), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_4, 'rand_ses_202610_r4', 'R1004', 2, 4, '2026-10-12 13:15:00', '2026-10-12 14:15:00', '2026-10-12 13:15:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R004');
SET @rses_4 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202610_r4' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_4, '2026-10-12 13:15:00', 1, 'Khách R1004' WHERE @rses_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_4);
SET @rpart_4 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_4 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_4, @rtbl_4, @rpart_4, 'ORD-202610-R004', @rstaff_16, 1, '2026-10-12 13:15:00' WHERE @rses_4 IS NOT NULL AND @rpart_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-R004');
SET @rord_4 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-R004' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_4, m.`MenuItemID`, 1, 45000.00, 0.00, 45000.00, 45000.00, 6, @rstaff_16, '2026-10-12 13:15:00' FROM `menuitem` m WHERE m.`Name` = 'Trà Đào Cam Sả Giải Nhiệt' AND @rord_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_4 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_4, m.`MenuItemID`, 3, 345000.00, 0.00, 345000.00, 1035000.00, 6, @rstaff_16, '2026-10-12 13:15:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Tứ Xuyên Hai Ngăn Cay Tê' AND @rord_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_4 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_4, 1, NULL, 'INV-202610-R004', '2026-10-12 14:15:00', 1080000.00, 86400.00, 54000.00, 0.00, 1220400.00, '2026-10-12 14:15:00' WHERE @rses_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R004');
SET @rinv_4 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R004' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_4, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_4 IS NOT NULL AND ol.`OrderID` = @rord_4 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_4 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_4, 1220400.00, 'VNPAY', 1, 'VNPAY_RAND_INV-202610-R004', '2026-10-12 14:15:00', 'Thanh toán VNPAY - INV-202610-R004' WHERE @rinv_4 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_4);

SET @rtbl_5 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 6), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_5, 'rand_ses_202610_r5', 'R1005', 2, 3, '2026-10-14 13:05:00', '2026-10-14 14:05:00', '2026-10-14 13:05:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R005');
SET @rses_5 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202610_r5' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_5, '2026-10-14 13:05:00', 1, 'Khách R1005' WHERE @rses_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_5);
SET @rpart_5 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_5 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_5, @rtbl_5, @rpart_5, 'ORD-202610-R005', @rstaff_16, 1, '2026-10-14 13:05:00' WHERE @rses_5 IS NOT NULL AND @rpart_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-R005');
SET @rord_5 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-R005' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_5, m.`MenuItemID`, 2, 165000.00, 0.00, 165000.00, 330000.00, 6, @rstaff_16, '2026-10-14 13:05:00' FROM `menuitem` m WHERE m.`Name` = 'Sườn Heo Non Nướng Sốt BBQ Khói' AND @rord_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_5 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_5, m.`MenuItemID`, 1, 45000.00, 0.00, 45000.00, 45000.00, 6, @rstaff_16, '2026-10-14 13:05:00' FROM `menuitem` m WHERE m.`Name` = 'Trà Vải Hoa Hồng Thanh Mát' AND @rord_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_5 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_5, 1, NULL, 'INV-202610-R005', '2026-10-14 14:05:00', 375000.00, 30000.00, 18750.00, 0.00, 423750.00, '2026-10-14 14:05:00' WHERE @rses_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R005');
SET @rinv_5 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R005' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_5, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_5 IS NOT NULL AND ol.`OrderID` = @rord_5 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_5 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_5, 423750.00, 'VNPAY', 1, 'VNPAY_RAND_INV-202610-R005', '2026-10-14 14:05:00', 'Thanh toán VNPAY - INV-202610-R005' WHERE @rinv_5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_5);

SET @rtbl_6 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 3), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_6, 'rand_ses_202610_r6', 'R1006', 2, 2, '2026-10-17 14:55:00', '2026-10-17 15:55:00', '2026-10-17 14:55:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R006');
SET @rses_6 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202610_r6' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_6, '2026-10-17 14:55:00', 1, 'Khách R1006' WHERE @rses_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_6);
SET @rpart_6 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_6 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_6, @rtbl_6, @rpart_6, 'ORD-202610-R006', @rstaff_16, 1, '2026-10-17 14:55:00' WHERE @rses_6 IS NOT NULL AND @rpart_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-R006');
SET @rord_6 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-R006' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_6, m.`MenuItemID`, 3, 489000.00, 0.00, 489000.00, 1467000.00, 6, @rstaff_16, '2026-10-17 14:55:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Nướng Tình Nhân (2 Người)' AND @rord_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_6 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_6, m.`MenuItemID`, 2, 185000.00, 0.00, 185000.00, 370000.00, 6, @rstaff_16, '2026-10-17 14:55:00' FROM `menuitem` m WHERE m.`Name` = 'Ba Chỉ Heo Iberico Nướng Giòn' AND @rord_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_6 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_6, 1, NULL, 'INV-202610-R006', '2026-10-17 15:55:00', 1837000.00, 146960.00, 91850.00, 0.00, 2075810.00, '2026-10-17 15:55:00' WHERE @rses_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R006');
SET @rinv_6 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R006' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_6, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_6 IS NOT NULL AND ol.`OrderID` = @rord_6 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_6 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_6, 2075810.00, 'VIETQR', 1, 'VIETQR_RAND_INV-202610-R006', '2026-10-17 15:55:00', 'Thanh toán VIETQR - INV-202610-R006' WHERE @rinv_6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_6);

SET @rtbl_7 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 1), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_7, 'rand_ses_202610_r7', 'R1007', 2, 4, '2026-10-02 18:25:00', '2026-10-02 19:25:00', '2026-10-02 18:25:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R007');
SET @rses_7 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202610_r7' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_7, '2026-10-02 18:25:00', 1, 'Khách R1007' WHERE @rses_7 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_7);
SET @rpart_7 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_7 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_7, @rtbl_7, @rpart_7, 'ORD-202610-R007', @rstaff_16, 1, '2026-10-02 18:25:00' WHERE @rses_7 IS NOT NULL AND @rpart_7 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202610-R007');
SET @rord_7 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202610-R007' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_7, m.`MenuItemID`, 1, 215000.00, 0.00, 215000.00, 215000.00, 6, @rstaff_16, '2026-10-02 18:25:00' FROM `menuitem` m WHERE m.`Name` = 'Tôm Sú Nướng Muối Ớt Tây Ninh' AND @rord_7 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_7 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_7, m.`MenuItemID`, 3, 65000.00, 0.00, 65000.00, 195000.00, 6, @rstaff_16, '2026-10-02 18:25:00' FROM `menuitem` m WHERE m.`Name` = 'Chả Cá Xoắn Hàn Quốc Odeng' AND @rord_7 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_7 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_7, m.`MenuItemID`, 3, 35000.00, 0.00, 35000.00, 105000.00, 6, @rstaff_16, '2026-10-02 18:25:00' FROM `menuitem` m WHERE m.`Name` = 'Mì Udon Tươi Nhật Bản' AND @rord_7 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_7 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_7, 1, NULL, 'INV-202610-R007', '2026-10-02 19:25:00', 515000.00, 41200.00, 25750.00, 0.00, 581950.00, '2026-10-02 19:25:00' WHERE @rses_7 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R007');
SET @rinv_7 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R007' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_7, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_7 IS NOT NULL AND ol.`OrderID` = @rord_7 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_7 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_7, 581950.00, 'VNPAY', 1, 'VNPAY_RAND_INV-202610-R007', '2026-10-02 19:25:00', 'Thanh toán VNPAY - INV-202610-R007' WHERE @rinv_7 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_7);

SET @rtbl_8 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 1), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_8, 'rand_ses_202611_r1', 'R1101', 2, 4, '2026-11-26 21:25:00', '2026-11-26 22:25:00', '2026-11-26 21:25:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R001');
SET @rses_8 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202611_r1' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_8, '2026-11-26 21:25:00', 1, 'Khách R1101' WHERE @rses_8 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_8);
SET @rpart_8 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_8 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_8, @rtbl_8, @rpart_8, 'ORD-202611-R001', @rstaff_16, 1, '2026-11-26 21:25:00' WHERE @rses_8 IS NOT NULL AND @rpart_8 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-R001');
SET @rord_8 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-R001' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_8, m.`MenuItemID`, 1, 990000.00, 0.00, 990000.00, 990000.00, 6, @rstaff_16, '2026-11-26 21:25:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Đại Tiệc Hải Sản Biển (4–5 Người)' AND @rord_8 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_8 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_8, m.`MenuItemID`, 1, 269000.00, 0.00, 269000.00, 269000.00, 6, @rstaff_16, '2026-11-26 21:25:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Kim Chi Bò Mỹ Hàn Quốc' AND @rord_8 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_8 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_8, m.`MenuItemID`, 2, 289000.00, 0.00, 289000.00, 578000.00, 6, @rstaff_16, '2026-11-26 21:25:00' FROM `menuitem` m WHERE m.`Name` = 'Thăn Nội Bò Úc Sốt Tiêu Xanh' AND @rord_8 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_8 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_8, m.`MenuItemID`, 1, 45000.00, 0.00, 45000.00, 45000.00, 6, @rstaff_16, '2026-11-26 21:25:00' FROM `menuitem` m WHERE m.`Name` = 'Trà Vải Hoa Hồng Thanh Mát' AND @rord_8 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_8 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_8, 1, NULL, 'INV-202611-R001', '2026-11-26 22:25:00', 1882000.00, 150560.00, 94100.00, 0.00, 2126660.00, '2026-11-26 22:25:00' WHERE @rses_8 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R001');
SET @rinv_8 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R001' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_8, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_8 IS NOT NULL AND ol.`OrderID` = @rord_8 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_8 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_8, 2126660.00, 'CASH', 1, 'CASH_RAND_INV-202611-R001', '2026-11-26 22:25:00', 'Thanh toán CASH - INV-202611-R001' WHERE @rinv_8 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_8);

SET @rtbl_9 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 0), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_9, 'rand_ses_202611_r2', 'R1102', 2, 4, '2026-11-20 21:35:00', '2026-11-20 22:35:00', '2026-11-20 21:35:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R002');
SET @rses_9 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202611_r2' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_9, '2026-11-20 21:35:00', 1, 'Khách R1102' WHERE @rses_9 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_9);
SET @rpart_9 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_9 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_9, @rtbl_9, @rpart_9, 'ORD-202611-R002', @rstaff_16, 1, '2026-11-20 21:35:00' WHERE @rses_9 IS NOT NULL AND @rpart_9 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-R002');
SET @rord_9 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-R002' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_9, m.`MenuItemID`, 3, 1199000.00, 0.00, 1199000.00, 3597000.00, 6, @rstaff_16, '2026-11-20 21:35:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Gia Đình Hạnh Phúc (6 Người)' AND @rord_9 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_9 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_9, m.`MenuItemID`, 2, 899000.00, 0.00, 899000.00, 1798000.00, 6, @rstaff_16, '2026-11-20 21:35:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Lẩu Nướng Bạn Bè (4 Người)' AND @rord_9 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_9 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_9, m.`MenuItemID`, 2, 49000.00, 0.00, 49000.00, 98000.00, 6, @rstaff_16, '2026-11-20 21:35:00' FROM `menuitem` m WHERE m.`Name` = 'Nấm Đùi Gà Thái Lát Nhúng Lẩu' AND @rord_9 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_9 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_9, 1, NULL, 'INV-202611-R002', '2026-11-20 22:35:00', 5493000.00, 439440.00, 274650.00, 0.00, 6207090.00, '2026-11-20 22:35:00' WHERE @rses_9 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R002');
SET @rinv_9 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R002' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_9, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_9 IS NOT NULL AND ol.`OrderID` = @rord_9 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_9 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_9, 6207090.00, 'VNPAY', 1, 'VNPAY_RAND_INV-202611-R002', '2026-11-20 22:35:00', 'Thanh toán VNPAY - INV-202611-R002' WHERE @rinv_9 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_9);

SET @rtbl_10 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 8), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_10, 'rand_ses_202611_r3', 'R1103', 2, 6, '2026-11-06 17:05:00', '2026-11-06 18:05:00', '2026-11-06 17:05:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R003');
SET @rses_10 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202611_r3' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_10, '2026-11-06 17:05:00', 1, 'Khách R1103' WHERE @rses_10 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_10);
SET @rpart_10 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_10 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_10, @rtbl_10, @rpart_10, 'ORD-202611-R003', @rstaff_16, 1, '2026-11-06 17:05:00' WHERE @rses_10 IS NOT NULL AND @rpart_10 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-R003');
SET @rord_10 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-R003' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_10, m.`MenuItemID`, 2, 45000.00, 0.00, 45000.00, 90000.00, 6, @rstaff_16, '2026-11-06 17:05:00' FROM `menuitem` m WHERE m.`Name` = 'Ngô Ngọt & Khoai Môn Lệ Phố' AND @rord_10 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_10 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_10, m.`MenuItemID`, 1, 289000.00, 0.00, 289000.00, 289000.00, 6, @rstaff_16, '2026-11-06 17:05:00' FROM `menuitem` m WHERE m.`Name` = 'Thăn Nội Bò Úc Sốt Tiêu Xanh' AND @rord_10 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_10 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_10, m.`MenuItemID`, 2, 179000.00, 0.00, 179000.00, 358000.00, 6, @rstaff_16, '2026-11-06 17:05:00' FROM `menuitem` m WHERE m.`Name` = 'Bạch Tuộc Baby Nướng Muối Ớt Xanh' AND @rord_10 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_10 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_10, m.`MenuItemID`, 3, 165000.00, 0.00, 165000.00, 495000.00, 6, @rstaff_16, '2026-11-06 17:05:00' FROM `menuitem` m WHERE m.`Name` = 'Sườn Heo Non Nướng Sốt BBQ Khói' AND @rord_10 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_10 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_10, 1, 1, 'INV-202611-R003', '2026-11-06 18:05:00', 1232000.00, 98560.00, 61600.00, 123200.00, 1268960.00, '2026-11-06 18:05:00' WHERE @rses_10 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R003');
SET @rinv_10 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R003' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_10, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_10 IS NOT NULL AND ol.`OrderID` = @rord_10 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_10 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_10, 1268960.00, 'VNPAY', 1, 'VNPAY_RAND_INV-202611-R003', '2026-11-06 18:05:00', 'Thanh toán VNPAY - INV-202611-R003' WHERE @rinv_10 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_10);

SET @rtbl_11 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 1), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_11, 'rand_ses_202611_r4', 'R1104', 2, 3, '2026-11-13 21:25:00', '2026-11-13 22:25:00', '2026-11-13 21:25:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R004');
SET @rses_11 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202611_r4' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_11, '2026-11-13 21:25:00', 1, 'Khách R1104' WHERE @rses_11 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_11);
SET @rpart_11 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_11 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_11, @rtbl_11, @rpart_11, 'ORD-202611-R004', @rstaff_16, 1, '2026-11-13 21:25:00' WHERE @rses_11 IS NOT NULL AND @rpart_11 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-R004');
SET @rord_11 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-R004' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_11, m.`MenuItemID`, 2, 255000.00, 0.00, 255000.00, 510000.00, 6, @rstaff_16, '2026-11-13 21:25:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Bò Nhúng Dấm Chua Thanh' AND @rord_11 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_11 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_11, m.`MenuItemID`, 2, 49000.00, 0.00, 49000.00, 98000.00, 6, @rstaff_16, '2026-11-13 21:25:00' FROM `menuitem` m WHERE m.`Name` = 'Nấm Đùi Gà Thái Lát Nhúng Lẩu' AND @rord_11 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_11 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_11, 1, NULL, 'INV-202611-R004', '2026-11-13 22:25:00', 608000.00, 48640.00, 30400.00, 0.00, 687040.00, '2026-11-13 22:25:00' WHERE @rses_11 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R004');
SET @rinv_11 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R004' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_11, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_11 IS NOT NULL AND ol.`OrderID` = @rord_11 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_11 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_11, 687040.00, 'VIETQR', 1, 'VIETQR_RAND_INV-202611-R004', '2026-11-13 22:25:00', 'Thanh toán VIETQR - INV-202611-R004' WHERE @rinv_11 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_11);

SET @rtbl_12 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 5), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_12, 'rand_ses_202611_r5', 'R1105', 2, 2, '2026-11-10 13:15:00', '2026-11-10 14:15:00', '2026-11-10 13:15:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R005');
SET @rses_12 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202611_r5' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_12, '2026-11-10 13:15:00', 1, 'Khách R1105' WHERE @rses_12 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_12);
SET @rpart_12 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_12 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_12, @rtbl_12, @rpart_12, 'ORD-202611-R005', @rstaff_16, 1, '2026-11-10 13:15:00' WHERE @rses_12 IS NOT NULL AND @rpart_12 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-R005');
SET @rord_12 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-R005' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_12, m.`MenuItemID`, 1, 179000.00, 0.00, 179000.00, 179000.00, 6, @rstaff_16, '2026-11-10 13:15:00' FROM `menuitem` m WHERE m.`Name` = 'Bạch Tuộc Baby Nướng Muối Ớt Xanh' AND @rord_12 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_12 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_12, m.`MenuItemID`, 1, 489000.00, 0.00, 489000.00, 489000.00, 6, @rstaff_16, '2026-11-10 13:15:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Nướng Tình Nhân (2 Người)' AND @rord_12 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_12 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_12, 1, NULL, 'INV-202611-R005', '2026-11-10 14:15:00', 668000.00, 53440.00, 33400.00, 0.00, 754840.00, '2026-11-10 14:15:00' WHERE @rses_12 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R005');
SET @rinv_12 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R005' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_12, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_12 IS NOT NULL AND ol.`OrderID` = @rord_12 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_12 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_12, 754840.00, 'VIETQR', 1, 'VIETQR_RAND_INV-202611-R005', '2026-11-10 14:15:00', 'Thanh toán VIETQR - INV-202611-R005' WHERE @rinv_12 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_12);

SET @rtbl_13 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 2), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_13, 'rand_ses_202611_r6', 'R1106', 2, 5, '2026-11-29 14:55:00', '2026-11-29 15:55:00', '2026-11-29 14:55:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R006');
SET @rses_13 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202611_r6' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_13, '2026-11-29 14:55:00', 1, 'Khách R1106' WHERE @rses_13 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_13);
SET @rpart_13 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_13 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_13, @rtbl_13, @rpart_13, 'ORD-202611-R006', @rstaff_16, 1, '2026-11-29 14:55:00' WHERE @rses_13 IS NOT NULL AND @rpart_13 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-R006');
SET @rord_13 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-R006' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_13, m.`MenuItemID`, 2, 449000.00, 0.00, 449000.00, 898000.00, 6, @rstaff_16, '2026-11-29 14:55:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Cặp Đôi Lãng Mạn (2 Người)' AND @rord_13 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_13 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_13, m.`MenuItemID`, 3, 279000.00, 0.00, 279000.00, 837000.00, 6, @rstaff_16, '2026-11-29 14:55:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND @rord_13 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_13 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_13, m.`MenuItemID`, 2, 315000.00, 0.00, 315000.00, 630000.00, 6, @rstaff_16, '2026-11-29 14:55:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Tứ Xuyên Hai Ngăn Đặc Biệt' AND @rord_13 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_13 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_13, 1, 1, 'INV-202611-R006', '2026-11-29 15:55:00', 2365000.00, 189200.00, 118250.00, 236500.00, 2435950.00, '2026-11-29 15:55:00' WHERE @rses_13 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R006');
SET @rinv_13 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R006' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_13, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_13 IS NOT NULL AND ol.`OrderID` = @rord_13 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_13 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_13, 2435950.00, 'CASH', 1, 'CASH_RAND_INV-202611-R006', '2026-11-29 15:55:00', 'Thanh toán CASH - INV-202611-R006' WHERE @rinv_13 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_13);

SET @rtbl_14 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 5), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_14, 'rand_ses_202611_r7', 'R1107', 2, 5, '2026-11-13 14:05:00', '2026-11-13 15:05:00', '2026-11-13 14:05:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R007');
SET @rses_14 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202611_r7' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_14, '2026-11-13 14:05:00', 1, 'Khách R1107' WHERE @rses_14 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_14);
SET @rpart_14 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_14 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_14, @rtbl_14, @rpart_14, 'ORD-202611-R007', @rstaff_16, 1, '2026-11-13 14:05:00' WHERE @rses_14 IS NOT NULL AND @rpart_14 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-R007');
SET @rord_14 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-R007' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_14, m.`MenuItemID`, 1, 89000.00, 0.00, 89000.00, 89000.00, 6, @rstaff_16, '2026-11-13 14:05:00' FROM `menuitem` m WHERE m.`Name` = 'Tokbokki Phô Mai Cay Kéo Sợi' AND @rord_14 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_14 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_14, m.`MenuItemID`, 3, 299000.00, 0.00, 299000.00, 897000.00, 6, @rstaff_16, '2026-11-13 14:05:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Xương Ống Tủy Bò Thảo Mộc' AND @rord_14 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_14 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_14, m.`MenuItemID`, 3, 45000.00, 0.00, 45000.00, 135000.00, 6, @rstaff_16, '2026-11-13 14:05:00' FROM `menuitem` m WHERE m.`Name` = 'Ngô Ngọt & Khoai Môn Lệ Phố' AND @rord_14 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_14 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_14, m.`MenuItemID`, 3, 449000.00, 0.00, 449000.00, 1347000.00, 6, @rstaff_16, '2026-11-13 14:05:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Cặp Đôi Lãng Mạn (2 Người)' AND @rord_14 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_14 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_14, 1, 1, 'INV-202611-R007', '2026-11-13 15:05:00', 2468000.00, 197440.00, 123400.00, 246800.00, 2542040.00, '2026-11-13 15:05:00' WHERE @rses_14 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R007');
SET @rinv_14 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R007' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_14, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_14 IS NOT NULL AND ol.`OrderID` = @rord_14 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_14 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_14, 2542040.00, 'CASH', 1, 'CASH_RAND_INV-202611-R007', '2026-11-13 15:05:00', 'Thanh toán CASH - INV-202611-R007' WHERE @rinv_14 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_14);

SET @rtbl_15 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 4), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_15, 'rand_ses_202611_r8', 'R1108', 2, 4, '2026-11-09 18:55:00', '2026-11-09 19:55:00', '2026-11-09 18:55:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R008');
SET @rses_15 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202611_r8' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_15, '2026-11-09 18:55:00', 1, 'Khách R1108' WHERE @rses_15 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_15);
SET @rpart_15 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_15 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_15, @rtbl_15, @rpart_15, 'ORD-202611-R008', @rstaff_16, 1, '2026-11-09 18:55:00' WHERE @rses_15 IS NOT NULL AND @rpart_15 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-R008');
SET @rord_15 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-R008' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_15, m.`MenuItemID`, 1, 279000.00, 0.00, 279000.00, 279000.00, 6, @rstaff_16, '2026-11-09 18:55:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND @rord_15 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_15 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_15, m.`MenuItemID`, 1, 119000.00, 0.00, 119000.00, 119000.00, 6, @rstaff_16, '2026-11-09 18:55:00' FROM `menuitem` m WHERE m.`Name` = 'Bánh Xèo Hải Sản Hàn Quốc' AND @rord_15 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_15 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_15, m.`MenuItemID`, 3, 45000.00, 0.00, 45000.00, 135000.00, 6, @rstaff_16, '2026-11-09 18:55:00' FROM `menuitem` m WHERE m.`Name` = 'Trà Chanh Giã Tay Quảng Châu' AND @rord_15 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_15 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_15, m.`MenuItemID`, 2, 179000.00, 0.00, 179000.00, 358000.00, 6, @rstaff_16, '2026-11-09 18:55:00' FROM `menuitem` m WHERE m.`Name` = 'Bạch Tuộc Baby Nướng Muối Ớt Xanh' AND @rord_15 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_15 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_15, 1, NULL, 'INV-202611-R008', '2026-11-09 19:55:00', 891000.00, 71280.00, 44550.00, 0.00, 1006830.00, '2026-11-09 19:55:00' WHERE @rses_15 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R008');
SET @rinv_15 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R008' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_15, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_15 IS NOT NULL AND ol.`OrderID` = @rord_15 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_15 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_15, 1006830.00, 'CASH', 1, 'CASH_RAND_INV-202611-R008', '2026-11-09 19:55:00', 'Thanh toán CASH - INV-202611-R008' WHERE @rinv_15 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_15);

SET @rtbl_16 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 5), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_16, 'rand_ses_202611_r9', 'R1109', 2, 6, '2026-11-01 13:35:00', '2026-11-01 14:35:00', '2026-11-01 13:35:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R009');
SET @rses_16 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202611_r9' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_16, '2026-11-01 13:35:00', 1, 'Khách R1109' WHERE @rses_16 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_16);
SET @rpart_16 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_16 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_16, @rtbl_16, @rpart_16, 'ORD-202611-R009', @rstaff_16, 1, '2026-11-01 13:35:00' WHERE @rses_16 IS NOT NULL AND @rpart_16 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-R009');
SET @rord_16 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-R009' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_16, m.`MenuItemID`, 3, 649000.00, 0.00, 649000.00, 1947000.00, 6, @rstaff_16, '2026-11-01 13:35:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Văn Phòng No Nê (3 Người)' AND @rord_16 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_16 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_16, m.`MenuItemID`, 1, 89000.00, 0.00, 89000.00, 89000.00, 6, @rstaff_16, '2026-11-01 13:35:00' FROM `menuitem` m WHERE m.`Name` = 'Tokbokki Phô Mai Cay Kéo Sợi' AND @rord_16 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_16 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_16, m.`MenuItemID`, 3, 179000.00, 0.00, 179000.00, 537000.00, 6, @rstaff_16, '2026-11-01 13:35:00' FROM `menuitem` m WHERE m.`Name` = 'Nạc Nọng Heo Nướng Giòn Sốt Me' AND @rord_16 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_16 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_16, m.`MenuItemID`, 2, 165000.00, 0.00, 165000.00, 330000.00, 6, @rstaff_16, '2026-11-01 13:35:00' FROM `menuitem` m WHERE m.`Name` = 'Sườn Heo Non Nướng Sốt BBQ Khói' AND @rord_16 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_16 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_16, 1, NULL, 'INV-202611-R009', '2026-11-01 14:35:00', 2903000.00, 232240.00, 145150.00, 0.00, 3280390.00, '2026-11-01 14:35:00' WHERE @rses_16 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R009');
SET @rinv_16 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R009' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_16, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_16 IS NOT NULL AND ol.`OrderID` = @rord_16 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_16 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_16, 3280390.00, 'VNPAY', 1, 'VNPAY_RAND_INV-202611-R009', '2026-11-01 14:35:00', 'Thanh toán VNPAY - INV-202611-R009' WHERE @rinv_16 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_16);

SET @rtbl_17 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 7), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_17, 'rand_ses_202611_r10', 'R1110', 2, 6, '2026-11-21 20:25:00', '2026-11-21 21:25:00', '2026-11-21 20:25:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R010');
SET @rses_17 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202611_r10' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_17, '2026-11-21 20:25:00', 1, 'Khách R1110' WHERE @rses_17 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_17);
SET @rpart_17 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_17 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_17, @rtbl_17, @rpart_17, 'ORD-202611-R010', @rstaff_16, 1, '2026-11-21 20:25:00' WHERE @rses_17 IS NOT NULL AND @rpart_17 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-R010');
SET @rord_17 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-R010' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_17, m.`MenuItemID`, 1, 135000.00, 0.00, 135000.00, 135000.00, 6, @rstaff_16, '2026-11-21 20:25:00' FROM `menuitem` m WHERE m.`Name` = 'Ba Chỉ Cuộn Đậu Bắp Nướng BBQ' AND @rord_17 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_17 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_17, m.`MenuItemID`, 1, 245000.00, 0.00, 245000.00, 245000.00, 6, @rstaff_16, '2026-11-21 20:25:00' FROM `menuitem` m WHERE m.`Name` = 'Dẻ Sườn Bò Mỹ Nướng Mật Ong' AND @rord_17 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_17 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_17, 1, NULL, 'INV-202611-R010', '2026-11-21 21:25:00', 380000.00, 30400.00, 19000.00, 0.00, 429400.00, '2026-11-21 21:25:00' WHERE @rses_17 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R010');
SET @rinv_17 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R010' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_17, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_17 IS NOT NULL AND ol.`OrderID` = @rord_17 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_17 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_17, 429400.00, 'CASH', 1, 'CASH_RAND_INV-202611-R010', '2026-11-21 21:25:00', 'Thanh toán CASH - INV-202611-R010' WHERE @rinv_17 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_17);

SET @rtbl_18 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 1), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_18, 'rand_ses_202611_r11', 'R1111', 2, 3, '2026-11-16 15:45:00', '2026-11-16 16:45:00', '2026-11-16 15:45:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R011');
SET @rses_18 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202611_r11' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_18, '2026-11-16 15:45:00', 1, 'Khách R1111' WHERE @rses_18 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_18);
SET @rpart_18 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_18 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_18, @rtbl_18, @rpart_18, 'ORD-202611-R011', @rstaff_16, 1, '2026-11-16 15:45:00' WHERE @rses_18 IS NOT NULL AND @rpart_18 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202611-R011');
SET @rord_18 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202611-R011' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_18, m.`MenuItemID`, 2, 449000.00, 0.00, 449000.00, 898000.00, 6, @rstaff_16, '2026-11-16 15:45:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Cặp Đôi Lãng Mạn (2 Người)' AND @rord_18 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_18 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_18, m.`MenuItemID`, 1, 255000.00, 0.00, 255000.00, 255000.00, 6, @rstaff_16, '2026-11-16 15:45:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Bò Nhúng Dấm Chua Thanh' AND @rord_18 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_18 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_18, 1, NULL, 'INV-202611-R011', '2026-11-16 16:45:00', 1153000.00, 92240.00, 57650.00, 0.00, 1302890.00, '2026-11-16 16:45:00' WHERE @rses_18 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R011');
SET @rinv_18 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202611-R011' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_18, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_18 IS NOT NULL AND ol.`OrderID` = @rord_18 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_18 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_18, 1302890.00, 'VIETQR', 1, 'VIETQR_RAND_INV-202611-R011', '2026-11-16 16:45:00', 'Thanh toán VIETQR - INV-202611-R011' WHERE @rinv_18 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_18);

SET @rtbl_19 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 6), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_19, 'rand_ses_202612_r1', 'R1201', 2, 3, '2026-12-13 11:15:00', '2026-12-13 12:15:00', '2026-12-13 11:15:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R001');
SET @rses_19 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202612_r1' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_19, '2026-12-13 11:15:00', 1, 'Khách R1201' WHERE @rses_19 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_19);
SET @rpart_19 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_19 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_19, @rtbl_19, @rpart_19, 'ORD-202612-R001', @rstaff_16, 1, '2026-12-13 11:15:00' WHERE @rses_19 IS NOT NULL AND @rpart_19 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202612-R001');
SET @rord_19 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202612-R001' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_19, m.`MenuItemID`, 2, 295000.00, 0.00, 295000.00, 590000.00, 6, @rstaff_16, '2026-12-13 11:15:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Nấm Thiên Nhiên Đặc Biệt' AND @rord_19 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_19 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_19, m.`MenuItemID`, 1, 165000.00, 0.00, 165000.00, 165000.00, 6, @rstaff_16, '2026-12-13 11:15:00' FROM `menuitem` m WHERE m.`Name` = 'Sườn Heo Non Nướng Sốt BBQ Khói' AND @rord_19 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_19 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_19, m.`MenuItemID`, 3, 489000.00, 0.00, 489000.00, 1467000.00, 6, @rstaff_16, '2026-12-13 11:15:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Nướng Tình Nhân (2 Người)' AND @rord_19 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_19 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_19, 1, NULL, 'INV-202612-R001', '2026-12-13 12:15:00', 2222000.00, 177760.00, 111100.00, 0.00, 2510860.00, '2026-12-13 12:15:00' WHERE @rses_19 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R001');
SET @rinv_19 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R001' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_19, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_19 IS NOT NULL AND ol.`OrderID` = @rord_19 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_19 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_19, 2510860.00, 'VNPAY', 1, 'VNPAY_RAND_INV-202612-R001', '2026-12-13 12:15:00', 'Thanh toán VNPAY - INV-202612-R001' WHERE @rinv_19 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_19);

SET @rtbl_20 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 7), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_20, 'rand_ses_202612_r2', 'R1202', 2, 4, '2026-12-01 21:05:00', '2026-12-01 22:05:00', '2026-12-01 21:05:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R002');
SET @rses_20 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202612_r2' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_20, '2026-12-01 21:05:00', 1, 'Khách R1202' WHERE @rses_20 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_20);
SET @rpart_20 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_20 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_20, @rtbl_20, @rpart_20, 'ORD-202612-R002', @rstaff_16, 1, '2026-12-01 21:05:00' WHERE @rses_20 IS NOT NULL AND @rpart_20 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202612-R002');
SET @rord_20 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202612-R002' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_20, m.`MenuItemID`, 2, 79000.00, 0.00, 79000.00, 158000.00, 6, @rstaff_16, '2026-12-01 21:05:00' FROM `menuitem` m WHERE m.`Name` = 'Viên Thả Lẩu Thập Cẩm 5 Vị' AND @rord_20 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_20 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_20, m.`MenuItemID`, 1, 75000.00, 0.00, 75000.00, 75000.00, 6, @rstaff_16, '2026-12-01 21:05:00' FROM `menuitem` m WHERE m.`Name` = 'Bánh Gạo Cay Tokbokki Phô Mai' AND @rord_20 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_20 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_20, 1, NULL, 'INV-202612-R002', '2026-12-01 22:05:00', 233000.00, 18640.00, 11650.00, 0.00, 263290.00, '2026-12-01 22:05:00' WHERE @rses_20 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R002');
SET @rinv_20 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R002' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_20, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_20 IS NOT NULL AND ol.`OrderID` = @rord_20 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_20 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_20, 263290.00, 'CASH', 1, 'CASH_RAND_INV-202612-R002', '2026-12-01 22:05:00', 'Thanh toán CASH - INV-202612-R002' WHERE @rinv_20 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_20);

SET @rtbl_21 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 5), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_21, 'rand_ses_202612_r3', 'R1203', 2, 3, '2026-12-06 19:15:00', '2026-12-06 20:15:00', '2026-12-06 19:15:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R003');
SET @rses_21 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202612_r3' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_21, '2026-12-06 19:15:00', 1, 'Khách R1203' WHERE @rses_21 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_21);
SET @rpart_21 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_21 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_21, @rtbl_21, @rpart_21, 'ORD-202612-R003', @rstaff_16, 1, '2026-12-06 19:15:00' WHERE @rses_21 IS NOT NULL AND @rpart_21 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202612-R003');
SET @rord_21 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202612-R003' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_21, m.`MenuItemID`, 2, 295000.00, 0.00, 295000.00, 590000.00, 6, @rstaff_16, '2026-12-06 19:15:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Nấm Thiên Nhiên Đặc Biệt' AND @rord_21 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_21 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_21, m.`MenuItemID`, 1, 95000.00, 0.00, 95000.00, 95000.00, 6, @rstaff_16, '2026-12-06 19:15:00' FROM `menuitem` m WHERE m.`Name` = 'Cơm Trộn Thố Đá Bò Bằm Hàn Quốc' AND @rord_21 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_21 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_21, m.`MenuItemID`, 1, 45000.00, 0.00, 45000.00, 45000.00, 6, @rstaff_16, '2026-12-06 19:15:00' FROM `menuitem` m WHERE m.`Name` = 'Trà Chanh Dây Nhiệt Đới' AND @rord_21 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_21 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_21, 1, NULL, 'INV-202612-R003', '2026-12-06 20:15:00', 730000.00, 58400.00, 36500.00, 0.00, 824900.00, '2026-12-06 20:15:00' WHERE @rses_21 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R003');
SET @rinv_21 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R003' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_21, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_21 IS NOT NULL AND ol.`OrderID` = @rord_21 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_21 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_21, 824900.00, 'CASH', 1, 'CASH_RAND_INV-202612-R003', '2026-12-06 20:15:00', 'Thanh toán CASH - INV-202612-R003' WHERE @rinv_21 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_21);

SET @rtbl_22 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 2), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_22, 'rand_ses_202612_r4', 'R1204', 2, 4, '2026-12-06 11:25:00', '2026-12-06 12:25:00', '2026-12-06 11:25:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R004');
SET @rses_22 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202612_r4' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_22, '2026-12-06 11:25:00', 1, 'Khách R1204' WHERE @rses_22 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_22);
SET @rpart_22 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_22 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_22, @rtbl_22, @rpart_22, 'ORD-202612-R004', @rstaff_16, 1, '2026-12-06 11:25:00' WHERE @rses_22 IS NOT NULL AND @rpart_22 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202612-R004');
SET @rord_22 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202612-R004' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_22, m.`MenuItemID`, 1, 32000.00, 0.00, 32000.00, 32000.00, 6, @rstaff_16, '2026-12-06 11:25:00' FROM `menuitem` m WHERE m.`Name` = 'Bia Tiger Bạc Ướp Lạnh' AND @rord_22 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_22 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_22, m.`MenuItemID`, 2, 285000.00, 0.00, 285000.00, 570000.00, 6, @rstaff_16, '2026-12-06 11:25:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Bò Nhúng Giấm Thanh Mát' AND @rord_22 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_22 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_22, 1, NULL, 'INV-202612-R004', '2026-12-06 12:25:00', 602000.00, 48160.00, 30100.00, 0.00, 680260.00, '2026-12-06 12:25:00' WHERE @rses_22 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R004');
SET @rinv_22 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R004' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_22, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_22 IS NOT NULL AND ol.`OrderID` = @rord_22 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_22 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_22, 680260.00, 'CASH', 1, 'CASH_RAND_INV-202612-R004', '2026-12-06 12:25:00', 'Thanh toán CASH - INV-202612-R004' WHERE @rinv_22 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_22);

SET @rtbl_23 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 4), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_23, 'rand_ses_202612_r5', 'R1205', 2, 5, '2026-12-03 12:55:00', '2026-12-03 13:55:00', '2026-12-03 12:55:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R005');
SET @rses_23 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202612_r5' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_23, '2026-12-03 12:55:00', 1, 'Khách R1205' WHERE @rses_23 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_23);
SET @rpart_23 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_23 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_23, @rtbl_23, @rpart_23, 'ORD-202612-R005', @rstaff_16, 1, '2026-12-03 12:55:00' WHERE @rses_23 IS NOT NULL AND @rpart_23 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202612-R005');
SET @rord_23 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202612-R005' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_23, m.`MenuItemID`, 1, 169000.00, 0.00, 169000.00, 169000.00, 6, @rstaff_16, '2026-12-03 12:55:00' FROM `menuitem` m WHERE m.`Name` = 'Bò Cuộn Phô Mai Mozzarella' AND @rord_23 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_23 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_23, m.`MenuItemID`, 2, 79000.00, 0.00, 79000.00, 158000.00, 6, @rstaff_16, '2026-12-03 12:55:00' FROM `menuitem` m WHERE m.`Name` = 'Viên Thả Lẩu Thập Cẩm 5 Vị' AND @rord_23 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_23 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_23, m.`MenuItemID`, 3, 185000.00, 0.00, 185000.00, 555000.00, 6, @rstaff_16, '2026-12-03 12:55:00' FROM `menuitem` m WHERE m.`Name` = 'Ba Chỉ Heo Iberico Nướng Giòn' AND @rord_23 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_23 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_23, m.`MenuItemID`, 3, 79000.00, 0.00, 79000.00, 237000.00, 6, @rstaff_16, '2026-12-03 12:55:00' FROM `menuitem` m WHERE m.`Name` = 'Salad Cá Ngừ Sốt Mè Rang' AND @rord_23 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_23 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_23, 1, NULL, 'INV-202612-R005', '2026-12-03 13:55:00', 1119000.00, 89520.00, 55950.00, 0.00, 1264470.00, '2026-12-03 13:55:00' WHERE @rses_23 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R005');
SET @rinv_23 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R005' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_23, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_23 IS NOT NULL AND ol.`OrderID` = @rord_23 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_23 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_23, 1264470.00, 'VIETQR', 1, 'VIETQR_RAND_INV-202612-R005', '2026-12-03 13:55:00', 'Thanh toán VIETQR - INV-202612-R005' WHERE @rinv_23 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_23);

SET @rtbl_24 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 5), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_24, 'rand_ses_202612_r6', 'R1206', 2, 6, '2026-12-01 21:05:00', '2026-12-01 22:05:00', '2026-12-01 21:05:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R006');
SET @rses_24 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202612_r6' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_24, '2026-12-01 21:05:00', 1, 'Khách R1206' WHERE @rses_24 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_24);
SET @rpart_24 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_24 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_24, @rtbl_24, @rpart_24, 'ORD-202612-R006', @rstaff_16, 1, '2026-12-01 21:05:00' WHERE @rses_24 IS NOT NULL AND @rpart_24 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202612-R006');
SET @rord_24 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202612-R006' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_24, m.`MenuItemID`, 2, 119000.00, 0.00, 119000.00, 238000.00, 6, @rstaff_16, '2026-12-01 21:05:00' FROM `menuitem` m WHERE m.`Name` = 'Bánh Xèo Hải Sản Hàn Quốc' AND @rord_24 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_24 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_24, m.`MenuItemID`, 1, 279000.00, 0.00, 279000.00, 279000.00, 6, @rstaff_16, '2026-12-01 21:05:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND @rord_24 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_24 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_24, 1, NULL, 'INV-202612-R006', '2026-12-01 22:05:00', 517000.00, 41360.00, 25850.00, 0.00, 584210.00, '2026-12-01 22:05:00' WHERE @rses_24 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R006');
SET @rinv_24 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R006' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_24, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_24 IS NOT NULL AND ol.`OrderID` = @rord_24 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_24 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_24, 584210.00, 'VNPAY', 1, 'VNPAY_RAND_INV-202612-R006', '2026-12-01 22:05:00', 'Thanh toán VNPAY - INV-202612-R006' WHERE @rinv_24 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_24);

SET @rtbl_25 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 9), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_25, 'rand_ses_202612_r7', 'R1207', 2, 4, '2026-12-04 14:55:00', '2026-12-04 15:55:00', '2026-12-04 14:55:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R007');
SET @rses_25 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202612_r7' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_25, '2026-12-04 14:55:00', 1, 'Khách R1207' WHERE @rses_25 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_25);
SET @rpart_25 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_25 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_25, @rtbl_25, @rpart_25, 'ORD-202612-R007', @rstaff_16, 1, '2026-12-04 14:55:00' WHERE @rses_25 IS NOT NULL AND @rpart_25 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202612-R007');
SET @rord_25 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202612-R007' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_25, m.`MenuItemID`, 2, 175000.00, 0.00, 175000.00, 350000.00, 6, @rstaff_16, '2026-12-04 14:55:00' FROM `menuitem` m WHERE m.`Name` = 'Lưỡi Bò Mỹ Nướng Muối Ớt' AND @rord_25 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_25 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_25, m.`MenuItemID`, 1, 279000.00, 0.00, 279000.00, 279000.00, 6, @rstaff_16, '2026-12-04 14:55:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND @rord_25 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_25 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_25, m.`MenuItemID`, 3, 59000.00, 0.00, 59000.00, 177000.00, 6, @rstaff_16, '2026-12-04 14:55:00' FROM `menuitem` m WHERE m.`Name` = 'Khoai Tây Chiên Lắc Phô Mai Trứng Muối' AND @rord_25 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_25 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_25, 1, NULL, 'INV-202612-R007', '2026-12-04 15:55:00', 806000.00, 64480.00, 40300.00, 0.00, 910780.00, '2026-12-04 15:55:00' WHERE @rses_25 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R007');
SET @rinv_25 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R007' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_25, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_25 IS NOT NULL AND ol.`OrderID` = @rord_25 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_25 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_25, 910780.00, 'CASH', 1, 'CASH_RAND_INV-202612-R007', '2026-12-04 15:55:00', 'Thanh toán CASH - INV-202612-R007' WHERE @rinv_25 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_25);

SET @rtbl_26 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 8), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_26, 'rand_ses_202612_r8', 'R1208', 2, 2, '2026-12-10 16:05:00', '2026-12-10 17:05:00', '2026-12-10 16:05:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R008');
SET @rses_26 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202612_r8' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_26, '2026-12-10 16:05:00', 1, 'Khách R1208' WHERE @rses_26 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_26);
SET @rpart_26 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_26 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_26, @rtbl_26, @rpart_26, 'ORD-202612-R008', @rstaff_16, 1, '2026-12-10 16:05:00' WHERE @rses_26 IS NOT NULL AND @rpart_26 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202612-R008');
SET @rord_26 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202612-R008' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_26, m.`MenuItemID`, 3, 215000.00, 0.00, 215000.00, 645000.00, 6, @rstaff_16, '2026-12-10 16:05:00' FROM `menuitem` m WHERE m.`Name` = 'Tôm Sú Nướng Phô Mai Bơ Tỏi' AND @rord_26 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_26 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_26, m.`MenuItemID`, 2, 45000.00, 0.00, 45000.00, 90000.00, 6, @rstaff_16, '2026-12-10 16:05:00' FROM `menuitem` m WHERE m.`Name` = 'Trà Chanh Dây Nhiệt Đới' AND @rord_26 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_26 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_26, m.`MenuItemID`, 2, 325000.00, 0.00, 325000.00, 650000.00, 6, @rstaff_16, '2026-12-10 16:05:00' FROM `menuitem` m WHERE m.`Name` = 'Sườn Non Bò Mỹ Không Xương' AND @rord_26 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_26 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_26, 1, NULL, 'INV-202612-R008', '2026-12-10 17:05:00', 1385000.00, 110800.00, 69250.00, 0.00, 1565050.00, '2026-12-10 17:05:00' WHERE @rses_26 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R008');
SET @rinv_26 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R008' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_26, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_26 IS NOT NULL AND ol.`OrderID` = @rord_26 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_26 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_26, 1565050.00, 'CASH', 1, 'CASH_RAND_INV-202612-R008', '2026-12-10 17:05:00', 'Thanh toán CASH - INV-202612-R008' WHERE @rinv_26 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_26);

SET @rtbl_27 = COALESCE((SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 1 OFFSET 4), 1);
INSERT IGNORE INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) SELECT @rtbl_27, 'rand_ses_202612_r9', 'R1209', 2, 3, '2026-12-03 15:35:00', '2026-12-03 16:35:00', '2026-12-03 15:35:00' WHERE NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R009');
SET @rses_27 = (SELECT `SessionID` FROM `session` WHERE `SessionToken` = 'rand_ses_202612_r9' LIMIT 1);
INSERT IGNORE INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) SELECT @rses_27, '2026-12-03 15:35:00', 1, 'Khách R1209' WHERE @rses_27 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `sessionparticipant` WHERE `SessionID` = @rses_27);
SET @rpart_27 = (SELECT `ParticipantID` FROM `sessionparticipant` WHERE `SessionID` = @rses_27 LIMIT 1);
INSERT IGNORE INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) SELECT @rses_27, @rtbl_27, @rpart_27, 'ORD-202612-R009', @rstaff_16, 1, '2026-12-03 15:35:00' WHERE @rses_27 IS NOT NULL AND @rpart_27 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `order` WHERE `OrderNumber` = 'ORD-202612-R009');
SET @rord_27 = (SELECT `OrderID` FROM `order` WHERE `OrderNumber` = 'ORD-202612-R009' LIMIT 1);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_27, m.`MenuItemID`, 3, 279000.00, 0.00, 279000.00, 837000.00, 6, @rstaff_16, '2026-12-03 15:35:00' FROM `menuitem` m WHERE m.`Name` = 'Lẩu Thái Tomyum Hải Sản Chua Cay' AND @rord_27 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_27 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_27, m.`MenuItemID`, 3, 689000.00, 0.00, 689000.00, 2067000.00, 6, @rstaff_16, '2026-12-03 15:35:00' FROM `menuitem` m WHERE m.`Name` = 'Combo Hải Sản Nướng Biển Xanh' AND @rord_27 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_27 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) SELECT @rord_27, m.`MenuItemID`, 3, 119000.00, 0.00, 119000.00, 357000.00, 6, @rstaff_16, '2026-12-03 15:35:00' FROM `menuitem` m WHERE m.`Name` = 'Bánh Xèo Hải Sản Hàn Quốc' AND @rord_27 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `orderline` ol WHERE ol.`OrderID` = @rord_27 AND ol.`MenuItemID` = m.`MenuItemID`);
INSERT IGNORE INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) SELECT @rses_27, 1, NULL, 'INV-202612-R009', '2026-12-03 16:35:00', 3261000.00, 260880.00, 163050.00, 0.00, 3684930.00, '2026-12-03 16:35:00' WHERE @rses_27 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R009');
SET @rinv_27 = (SELECT `InvoiceID` FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-R009' LIMIT 1);
INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) SELECT @rinv_27, ol.`OrderLineID`, m.`Name`, NULL, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE @rinv_27 IS NOT NULL AND ol.`OrderID` = @rord_27 AND NOT EXISTS (SELECT 1 FROM `invoiceline` il WHERE il.`InvoiceID` = @rinv_27 AND il.`OrderLineID` = ol.`OrderLineID`);
INSERT IGNORE INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) SELECT @rinv_27, 3684930.00, 'VNPAY', 1, 'VNPAY_RAND_INV-202612-R009', '2026-12-03 16:35:00', 'Thanh toán VNPAY - INV-202612-R009' WHERE @rinv_27 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `payment` WHERE `InvoiceID` = @rinv_27);

-- -----------------------------------------------------------------------------
-- 17. BỔ SUNG ĐỦ 4 KHU VỰC & 14 BÀN ĂN (IDEMPOTENT)
-- -----------------------------------------------------------------------------

UPDATE `area` SET `IsActive` = 1 WHERE `Name` = 'Khu vực thường';

INSERT INTO `area` (`RestaurantID`, `Name`, `Description`, `AreaType`, `MaxStaff`, `IsActive`)
SELECT 1, 'Khu Tầng 2', 'Không gian lầu 2 rộng rãi cho nhóm đông', 'NORMAL', 4, 1
WHERE NOT EXISTS (SELECT 1 FROM `area` WHERE `Name` = 'Khu Tầng 2');

SET @area17_thuong = (SELECT `AreaID` FROM `area` WHERE `Name` = 'Khu vực thường' ORDER BY `AreaID` ASC LIMIT 1);
SET @area17_vip    = (SELECT `AreaID` FROM `area` WHERE `Name` = 'Khu VIP' ORDER BY `AreaID` ASC LIMIT 1);
SET @area17_garden = (SELECT `AreaID` FROM `area` WHERE `Name` = 'Khu sân vườn' ORDER BY `AreaID` ASC LIMIT 1);
SET @area17_tang2  = (SELECT `AreaID` FROM `area` WHERE `Name` = 'Khu Tầng 2' ORDER BY `AreaID` ASC LIMIT 1);

INSERT INTO `table` (`AreaID`, `Name`, `Capacity`, `QRCode`, `IsActive`, `TableStatus`)
SELECT @area17_thuong, 'Bàn 04', 4, 'table_qr_4', 1, 0 WHERE @area17_thuong IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `table` WHERE `Name` = 'Bàn 04');
INSERT INTO `table` (`AreaID`, `Name`, `Capacity`, `QRCode`, `IsActive`, `TableStatus`)
SELECT @area17_thuong, 'Bàn 05', 6, 'table_qr_5', 1, 0 WHERE @area17_thuong IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `table` WHERE `Name` = 'Bàn 05');

INSERT INTO `table` (`AreaID`, `Name`, `Capacity`, `QRCode`, `IsActive`, `TableStatus`)
SELECT @area17_vip, 'Bàn VIP 02', 8, 'table_qr_vip02', 1, 0 WHERE @area17_vip IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `table` WHERE `Name` = 'Bàn VIP 02');
INSERT INTO `table` (`AreaID`, `Name`, `Capacity`, `QRCode`, `IsActive`, `TableStatus`)
SELECT @area17_vip, 'Bàn VIP 03', 10, 'table_qr_vip03', 1, 0 WHERE @area17_vip IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `table` WHERE `Name` = 'Bàn VIP 03');

INSERT INTO `table` (`AreaID`, `Name`, `Capacity`, `QRCode`, `IsActive`, `TableStatus`)
SELECT @area17_garden, 'Bàn Sân Vườn 02', 4, 'table_qr_sv02', 1, 0 WHERE @area17_garden IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `table` WHERE `Name` = 'Bàn Sân Vườn 02');
INSERT INTO `table` (`AreaID`, `Name`, `Capacity`, `QRCode`, `IsActive`, `TableStatus`)
SELECT @area17_garden, 'Bàn Sân Vườn 03', 6, 'table_qr_sv03', 1, 0 WHERE @area17_garden IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `table` WHERE `Name` = 'Bàn Sân Vườn 03');

INSERT INTO `table` (`AreaID`, `Name`, `Capacity`, `QRCode`, `IsActive`, `TableStatus`)
SELECT @area17_tang2, 'Bàn T2-01', 4, 'table_qr_t2_01', 1, 0 WHERE @area17_tang2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `table` WHERE `Name` = 'Bàn T2-01');
INSERT INTO `table` (`AreaID`, `Name`, `Capacity`, `QRCode`, `IsActive`, `TableStatus`)
SELECT @area17_tang2, 'Bàn T2-02', 6, 'table_qr_t2_02', 1, 0 WHERE @area17_tang2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `table` WHERE `Name` = 'Bàn T2-02');
INSERT INTO `table` (`AreaID`, `Name`, `Capacity`, `QRCode`, `IsActive`, `TableStatus`)
SELECT @area17_tang2, 'Bàn T2-03', 8, 'table_qr_t2_03', 1, 0 WHERE @area17_tang2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM `table` WHERE `Name` = 'Bàn T2-03');
