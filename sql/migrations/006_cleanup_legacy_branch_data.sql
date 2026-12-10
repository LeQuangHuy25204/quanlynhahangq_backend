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
