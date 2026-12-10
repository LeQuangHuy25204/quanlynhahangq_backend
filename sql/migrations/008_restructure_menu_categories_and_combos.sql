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
