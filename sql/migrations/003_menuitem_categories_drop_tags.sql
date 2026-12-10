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
