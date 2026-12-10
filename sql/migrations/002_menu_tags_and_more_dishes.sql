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

-- 1. Seed 10 tag phân loại món ăn
INSERT IGNORE INTO `menu_tag` (`RestaurantID`, `Name`, `Slug`, `Color`, `IsActive`) VALUES
(1, 'Best Seller', 'best-seller', 'orange', 1),
(1, 'Món mới', 'mon-moi', 'emerald', 1),
(1, 'Cay nồng', 'cay-nong', 'rose', 1),
(1, 'Không cay', 'khong-cay', 'sky', 1),
(1, 'Thịt bò Mỹ', 'thit-bo-my', 'amber', 1),
(1, 'Hải sản', 'hai-san', 'cyan', 1),
(1, 'Ăn kèm lẩu', 'an-kem-lau', 'lime', 1),
(1, 'Phù hợp nhóm', 'phu-hop-nhom', 'violet', 1),
(1, 'Tiết kiệm', 'tiet-kiem', 'teal', 1),
(1, 'Đặc trưng BBQ', 'dac-trung-bbq', 'red', 1);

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

-- 4. Gắn nhiều tag cho các món theo đặc điểm (1 món có thể mang 2-4 tag)
-- Tag: Đặc trưng BBQ
INSERT IGNORE INTO `menuitem_tag` (`MenuItemID`, `TagID`)
SELECT m.MenuItemID, t.TagID FROM `menuitem` m JOIN `menu_tag` t ON t.Slug = 'dac-trung-bbq'
WHERE m.CategoryID = @cat_nuong OR m.Name LIKE '%Combo%';

-- Tag: Thịt bò Mỹ
INSERT IGNORE INTO `menuitem_tag` (`MenuItemID`, `TagID`)
SELECT m.MenuItemID, t.TagID FROM `menuitem` m JOIN `menu_tag` t ON t.Slug = 'thit-bo-my'
WHERE m.Name LIKE '%Bò%' OR m.Name LIKE '%Wagyu%';

-- Tag: Hải sản
INSERT IGNORE INTO `menuitem_tag` (`MenuItemID`, `TagID`)
SELECT m.MenuItemID, t.TagID FROM `menuitem` m JOIN `menu_tag` t ON t.Slug = 'hai-san'
WHERE m.Name LIKE '%Tôm%' OR m.Name LIKE '%Mực%' OR m.Name LIKE '%Bạch tuộc%' OR m.Name LIKE '%Hàu%' OR m.Name LIKE '%Cá%' OR m.Name LIKE '%Sò%' OR m.Name LIKE '%Hải Sản%' OR m.Name LIKE '%Cua%';

-- Tag: Ăn kèm lẩu
INSERT IGNORE INTO `menuitem_tag` (`MenuItemID`, `TagID`)
SELECT m.MenuItemID, t.TagID FROM `menuitem` m JOIN `menu_tag` t ON t.Slug = 'an-kem-lau'
WHERE m.CategoryID = @cat_kem_lau OR m.CategoryID = @cat_lau;

-- Tag: Cay nồng
INSERT IGNORE INTO `menuitem_tag` (`MenuItemID`, `TagID`)
SELECT m.MenuItemID, t.TagID FROM `menuitem` m JOIN `menu_tag` t ON t.Slug = 'cay-nong'
WHERE m.Name LIKE '%Cay%' OR m.Name LIKE '%Sa tế%' OR m.Name LIKE '%Kim Chi%' OR m.Name LIKE '%Muối ớt%' OR m.Name LIKE '%Tứ Xuyên%' OR m.Name LIKE '%Tokbokki%';

-- Tag: Không cay
INSERT IGNORE INTO `menuitem_tag` (`MenuItemID`, `TagID`)
SELECT m.MenuItemID, t.TagID FROM `menuitem` m JOIN `menu_tag` t ON t.Slug = 'khong-cay'
WHERE m.Name NOT LIKE '%Cay%' AND m.Name NOT LIKE '%Sa tế%' AND m.Name NOT LIKE '%Muối ớt%' AND m.Name NOT LIKE '%Tứ Xuyên%';

-- Tag: Best Seller
INSERT IGNORE INTO `menuitem_tag` (`MenuItemID`, `TagID`)
SELECT m.MenuItemID, t.TagID FROM `menuitem` m JOIN `menu_tag` t ON t.Slug = 'best-seller'
WHERE m.Name IN (
  'Ba chỉ bò Mỹ cuộn nấm kim châm', 'Bò Tảng Mỹ nướng đá', 'Dẻ sườn bò Mỹ sốt Galbi',
  'Lõi vai bò Wagyu sốt tiêu đen', 'Lẩu Thái Tomyum Hải Sản Chua Cay', 'Lẩu Kim Chi Bò Ba Chỉ Cay Nồng',
  'Combo Nướng Ngập Tràn (2–3 Người)', 'Combo Lẩu Nướng Sum Vầy (4–5 Người)', 'Trà đào cam sả hạt chia'
);

-- Tag: Món mới
INSERT IGNORE INTO `menuitem_tag` (`MenuItemID`, `TagID`)
SELECT m.MenuItemID, t.TagID FROM `menuitem` m JOIN `menu_tag` t ON t.Slug = 'mon-moi'
WHERE m.Name IN (
  'Nạc Vai Bò Mỹ Ướp Sốt Tiêu Đen', 'Sườn Non Bò Mỹ Không Xương', 'Ba Chỉ Heo Iberico Nướng Giòn',
  'Lẩu Tứ Xuyên Hai Ngăn Cay Tê', 'Bánh Gạo Cay Tokbokki Phô Mai', 'Trà Chanh Dây Nhiệt Đới',
  'Combo Gia Đình Hạnh Phúc (6 Người)', 'Combo Hải Sản Nướng Biển Xanh'
);

-- Tag: Phù hợp nhóm & Tiết kiệm
INSERT IGNORE INTO `menuitem_tag` (`MenuItemID`, `TagID`)
SELECT m.MenuItemID, t.TagID FROM `menuitem` m JOIN `menu_tag` t ON t.Slug = 'phu-hop-nhom'
WHERE m.CategoryID IN (@cat_combo, @cat_lau);

INSERT IGNORE INTO `menuitem_tag` (`MenuItemID`, `TagID`)
SELECT m.MenuItemID, t.TagID FROM `menuitem` m JOIN `menu_tag` t ON t.Slug = 'tiet-kiem'
WHERE m.CategoryID = @cat_combo OR m.BasePrice <= 75000;
