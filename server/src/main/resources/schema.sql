CREATE TABLE IF NOT EXISTS account (
 id INT PRIMARY KEY AUTO_INCREMENT, username VARCHAR(32) UNIQUE NOT NULL,
 salt VARCHAR(64) NOT NULL, digest VARCHAR(128) NOT NULL, admin BOOLEAN NOT NULL DEFAULT FALSE
);
CREATE TABLE IF NOT EXISTS category (
 id INT PRIMARY KEY AUTO_INCREMENT, name VARCHAR(24) UNIQUE NOT NULL
);
CREATE TABLE IF NOT EXISTS product (
 id INT PRIMARY KEY AUTO_INCREMENT, category_id INT NOT NULL, name VARCHAR(64) NOT NULL,
 spec VARCHAR(64) NOT NULL, description VARCHAR(500) NOT NULL, price INT NOT NULL,
 image VARCHAR(512) NOT NULL, tag VARCHAR(16) NOT NULL, stock INT NOT NULL, active BOOLEAN NOT NULL,
 version INT NOT NULL DEFAULT 0, FOREIGN KEY(category_id) REFERENCES category(id),
 CHECK(price > 0 AND stock >= 0)
);
CREATE TABLE IF NOT EXISTS cart (
 user_id INT NOT NULL, product_id INT NOT NULL, qty INT NOT NULL, PRIMARY KEY(user_id,product_id),
 FOREIGN KEY(product_id) REFERENCES product(id), FOREIGN KEY(user_id) REFERENCES account(id)
);
CREATE TABLE IF NOT EXISTS orders (
 id CHAR(20) PRIMARY KEY, user_id INT NOT NULL, request_id VARCHAR(64) NOT NULL,
 status VARCHAR(16) NOT NULL, total BIGINT NOT NULL, recipient VARCHAR(24) NOT NULL,
 phone VARCHAR(16) NOT NULL, address VARCHAR(160) NOT NULL, tracking VARCHAR(80) NOT NULL DEFAULT '',
 created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
 UNIQUE(user_id,request_id), INDEX(status,created_at), FOREIGN KEY(user_id) REFERENCES account(id)
);
CREATE TABLE IF NOT EXISTS order_item (
 order_id CHAR(20) NOT NULL, product_id INT NOT NULL, name VARCHAR(64) NOT NULL,
 spec VARCHAR(64) NOT NULL, image VARCHAR(512) NOT NULL, price INT NOT NULL, qty INT NOT NULL,
 PRIMARY KEY(order_id,product_id), FOREIGN KEY(order_id) REFERENCES orders(id)
);
CREATE TABLE IF NOT EXISTS seed_version (id INT PRIMARY KEY);
INSERT IGNORE INTO seed_version VALUES(1);
SET @fresh = ROW_COUNT();
INSERT INTO category(id,name)
SELECT * FROM (VALUES ROW(1,'时令鲜果'),ROW(2,'面包烘焙'),ROW(3,'乳品冲饮'),ROW(4,'休闲零食'),ROW(5,'方便速食')) AS c WHERE @fresh=1;
INSERT INTO product(id,category_id,name,spec,description,price,image,tag,stock,active)
SELECT * FROM (VALUES
 ROW(1,1,'丹东红颜草莓','350g / 盒','香气浓郁，果肉细嫩多汁',2990,'/images/strawberry.jpg','人气热卖',68,1),
 ROW(2,1,'云南高山蓝莓','125g × 2 盒','果粉自然，酸甜清爽',2390,'/images/blueberry.jpg','产地直采',77,1),
 ROW(3,2,'法式黄油可颂','60g × 4 个','层层酥脆，回烤后奶香更浓',1990,'/images/croissant.jpg','',86,1),
 ROW(4,1,'赣南鲜甜脐橙','2.5kg / 箱','皮薄肉厚，满口清甜橙香',3590,'/images/orange.jpg','当季鲜果',95,1),
 ROW(5,3,'牧场全脂鲜牛奶','950ml / 瓶','顺滑醇香，开启活力清晨',1690,'/images/milk.jpg','',104,1),
 ROW(6,1,'进口牛油果','4 个 / 盒','绵密如奶油，适合搭配吐司',2690,'/images/avocado.jpg','',113,1),
 ROW(7,2,'全麦谷物欧包','360g / 袋','麦香扎实，搭配多种谷物籽',1490,'/images/bread.jpg','每日烘焙',122,1),
 ROW(8,4,'海盐巧克力曲奇','180g / 盒','大颗巧克力，松软有嚼劲',2190,'/images/cookie.jpg','',131,1),
 ROW(9,5,'香煎三文鱼套餐','320g / 份','低温锁鲜，搭配时蔬，加热即享',4590,'/images/salmon.jpg','冷链配送',140,1),
 ROW(10,1,'智利红车厘子','500g / 盒','果色红润，鲜脆甘甜',5990,'/images/cherry.jpg','',149,1),
 ROW(11,3,'中深烘焙咖啡豆','250g / 袋','坚果与黑巧香气，适合意式萃取',4990,'/images/coffee.jpg','',158,1),
 ROW(12,1,'阳光紫葡萄','750g / 盒','果粒饱满，清甜多汁',2490,'/images/grape.jpg','',167,1),
 ROW(13,4,'什锦巧克力礼盒','220g / 盒','多种可可风味，一盒分享',3990,'/images/nuts.jpg','',176,1),
 ROW(14,5,'印度咖喱烤饼套餐','420g / 份','浓郁香料风味，复热即食',2790,'/images/steak.jpg','',185,1),
 ROW(15,1,'翠香绿心猕猴桃','6 个 / 盒','清香爽口，放软后食用更佳',2190,'/images/kiwi.jpg','',194,1),
 ROW(16,3,'英式下午茶组合','奶茶 1 杯 + 曲奇 2 块','醇厚茶香与香酥曲奇',1590,'/images/tea.jpg','',203,1),
 ROW(17,1,'烟台红富士苹果','2kg / 箱','质地脆嫩，果香清甜',3190,'/images/apple.jpg','',212,1)
) AS p WHERE @fresh=1;

-- 通过名称关联分类，避免与商家新增的分类或商品 ID 冲突。
START TRANSACTION;
INSERT IGNORE INTO seed_version VALUES(2);
SET @expand = ROW_COUNT();
INSERT INTO category(name)
SELECT c.name FROM (VALUES
 ROW(1,'新鲜蔬菜'),ROW(2,'肉禽蛋品'),ROW(3,'海鲜水产'),ROW(4,'米面粮油'),ROW(5,'果汁茶饮'),ROW(6,'冰品甜点'),ROW(7,'时令鲜果'),ROW(8,'面包烘焙'),ROW(9,'乳品冲饮'),ROW(10,'休闲零食'),ROW(11,'方便速食')
) AS c(seq,name)
WHERE @expand=1 AND NOT EXISTS (SELECT 1 FROM category WHERE name=c.name)
ORDER BY c.seq;

INSERT INTO product(category_id,name,spec,description,price,image,tag,stock,active)
SELECT c.id,p.name,p.spec,p.description,p.price,p.image,p.tag,p.stock,1
FROM (VALUES
 ROW(1,'新鲜蔬菜','云南鲜嫩西兰花','400g / 份','花球紧实，切成小朵清炒或焗烤都合适',790,'/images/broccoli.jpg','产地直采',86),
 ROW(2,'肉禽蛋品','谷饲眼肉牛排','200g × 2 片','油花细密，厚切保留肉汁，适合平底锅香煎',7990,'/images/raw-steak.jpg','冷链配送',42),
 ROW(3,'海鲜水产','鲜冻海捕红虾','500g / 盒','带壳整虾，肉质弹嫩，适合盐焗或蒜蓉烤制',4990,'/images/shrimp.jpg','',63),
 ROW(4,'米面粮油','东北长粒香大米','5kg / 袋','米粒修长，蒸熟后柔韧清香，适合做炒饭',4590,'/images/white-rice.jpg','家庭装',105),
 ROW(5,'果汁茶饮','鲜榨甜橙汁','300ml / 瓶','保留细小果肉，入口酸甜，饮用前轻轻摇匀',1290,'/images/orange-juice.jpg','冷藏鲜饮',96),
 ROW(6,'冰品甜点','蓝莓酱芝士蛋糕','120g × 2 块','酸甜蓝莓酱搭配绵密芝士和酥脆饼干底',3290,'/images/cheesecake.jpg','',48),
 ROW(7,'时令鲜果','海南树熟贵妃芒','1.5kg / 箱','果皮带红晕，熟后果肉细滑，香甜多汁',3290,'/images/mango.jpg','当季鲜果',72),
 ROW(8,'面包烘焙','原味麦香贝果','90g × 4 个','外皮微韧，切开烤热后可以夹入煎蛋和蔬菜',2290,'/images/bagel.jpg','',75),
 ROW(9,'乳品冲饮','希腊式原味酸奶','135g × 4 杯','口感浓稠，奶香中带着微酸，适合搭配燕麦和鲜果',2690,'/images/yogurt.jpg','冷藏乳品',81),
 ROW(10,'休闲零食','轻盐烘烤巴旦木','200g / 罐','整颗烘烤，酥脆带有淡淡咸香',2890,'/images/almonds.jpg','',112),
 ROW(11,'方便速食','番茄芝士薄底披萨','9 英寸 / 张','薄底铺上番茄酱和芝士，烤至边缘金黄后享用',3690,'/images/pizza.jpg','烤箱美食',56),
 ROW(12,'新鲜蔬菜','沙地红心胡萝卜','500g / 袋','色泽橙亮，炖汤清甜，切丝快炒也爽脆',490,'/images/carrots.jpg','',135),
 ROW(13,'肉禽蛋品','农场褐壳鲜鸡蛋','15 枚 / 盒','单枚独立蛋托保护，适合早餐水煮、蒸蛋和烘焙',1890,'/images/eggs.jpg','早餐优选',156),
 ROW(14,'海鲜水产','挪威三文鱼柳','250g / 盒','厚切鱼柳，脂香丰润，适合煎熟后搭配柠檬',5290,'/images/raw-salmon.jpg','冷链配送',38),
 ROW(15,'米面粮油','小麦中筋面粉','2.5kg / 袋','粉质细腻，揉面有韧性，适合包饺子和蒸馒头',1990,'/images/flour.jpg','',94),
 ROW(16,'果汁茶饮','蜂蜜柠檬水','350ml / 瓶','柠檬的清酸搭配蜂蜜的柔甜，冰镇后更清爽',890,'/images/lemonade.jpg','',128),
 ROW(17,'冰品甜点','黑巧克力冰淇淋','400g / 盒','可可风味浓厚，入口细滑，适合搭配热华夫饼',3990,'/images/ice-cream.jpg','冷冻配送',55),
 ROW(18,'时令鲜果','云南香甜香蕉','1kg / 把','果肉软糯，带有自然蕉香，可以切片配酸奶',1290,'/images/banana.jpg','',98),
 ROW(19,'面包烘焙','巧克力豆麦芬蛋糕','80g × 3 个','蛋糕松软湿润，表面点缀大颗巧克力豆',1890,'/images/muffin.jpg','每日烘焙',65),
 ROW(20,'乳品冲饮','抹茶拿铁冲饮粉','25g × 8 袋','抹茶微苦回甘，奶香柔和，独立小袋冷热皆宜',2990,'/images/matcha-latte.jpg','',102),
 ROW(21,'休闲零食','奶油香甜爆米花','120g / 桶','玉米粒爆开后裹上淡淡奶香，适合观影分享',1190,'/images/popcorn.jpg','分享装',121),
 ROW(22,'方便速食','意式番茄酱意面','280g / 份','经典番茄酱搭配弹牙长面，按包装说明加热即可',2190,'/images/spaghetti.jpg','',74),
 ROW(23,'新鲜蔬菜','藤上熟红番茄','600g / 盒','果肉沙软，酸甜多汁，适合炒蛋或熬番茄汤',990,'/images/tomatoes.jpg','新鲜直达',106),
 ROW(24,'肉禽蛋品','冷鲜带皮五花肉','500g / 盒','肥瘦相间，切块红烧或切片煎烤都香浓',2590,'/images/pork-belly.jpg','',79),
 ROW(25,'海鲜水产','鲜活带壳生蚝','6 只 / 箱','蚝肉饱满，适合搭配蒜蓉粉丝蒸熟食用',4290,'/images/oysters.jpg','鲜活直送',45),
 ROW(26,'米面粮油','特级初榨橄榄油','500ml / 瓶','带有清新的果香，适合调配沙拉汁或蘸面包',6990,'/images/olive-oil.jpg','',52),
 ROW(27,'果汁茶饮','青柠冰红茶','450ml / 瓶','红茶醇香，青柠带来清爽的酸味，适合佐餐',690,'/images/iced-tea.jpg','',168),
 ROW(28,'冰品甜点','草莓果肉冰棒','65g × 6 支','草莓果肉融入冰棒，酸甜清爽，独立包装',2490,'/images/popsicle.jpg','冷冻配送',92),
 ROW(29,'面包烘焙','德式海盐碱水结','85g × 3 个','棕褐色外皮带有烘烤香，内里柔韧有嚼劲',1990,'/images/pretzel.jpg','',57),
 ROW(30,'休闲零食','海盐原切薯片','100g / 袋','薄切土豆片轻撒海盐，入口酥脆，薯香自然',890,'/images/potato-chips.jpg','',178),
 ROW(31,'方便速食','缤纷田园蔬菜沙拉','260g / 盒','多种鲜蔬搭配独立酱包，拌匀即可享用',1690,'/images/salad.jpg','轻食之选',43),
 ROW(32,'新鲜蔬菜','清脆水果黄瓜','500g / 份','瓜身小巧，水分充足，洗净后可切条蘸酱',890,'/images/cucumber.jpg','',96),
 ROW(33,'肉禽蛋品','农家冷鲜整鸡','约 1.2kg / 只','整鸡净膛处理，适合慢炖鸡汤或整只烤制',4990,'/images/whole-chicken.jpg','冷链配送',35),
 ROW(34,'海鲜水产','香酥裹粉鱿鱼圈','300g / 袋','鱿鱼圈外裹酥粉，炸熟后可蘸塔塔酱享用',2790,'/images/calamari.jpg','',61),
 ROW(35,'米面粮油','原粒压片燕麦片','800g / 袋','保留谷物的咀嚼感，用牛奶煮成热粥更香浓',1790,'/images/oats.jpg','早餐优选',114),
 ROW(36,'果汁茶饮','鲜榨西瓜汁','300ml / 瓶','清甜瓜香，冷藏后饮用，开瓶前轻摇混匀',1090,'/images/watermelon-juice.jpg','冷藏鲜饮',85),
 ROW(37,'冰品甜点','经典提拉米苏杯','100g × 2 杯','咖啡浸润手指饼干，搭配奶酪和细腻可可粉',2990,'/images/tiramisu.jpg','',64),
 ROW(38,'新鲜蔬菜','金黄甜玉米','3 根 / 份','籽粒饱满，蒸煮后清甜多汁，也可剥粒炒菜',1190,'/images/sweet-corn.jpg','',133),
 ROW(39,'肉禽蛋品','蜜汁腌制鸡翅中','450g / 袋','甜咸入味，解冻后用烤箱或空气炸锅烤熟',3290,'/images/chicken-wings.jpg','',67),
 ROW(40,'海鲜水产','冷冻带壳青口贝','500g / 袋','贝肉鲜嫩，适合蒜香焗烤或煮海鲜意面',2390,'/images/mussels.jpg','冷冻配送',76),
 ROW(41,'米面粮油','意大利面组合装','500g × 2 袋','长直面和宽面两种面型，搭配番茄或奶油酱汁',2690,'/images/dried-pasta.jpg','',88),
 ROW(42,'果汁茶饮','混合莓果昔','280ml / 瓶','多种莓果打成细腻果昔，果香浓郁，酸甜顺口',1590,'/images/smoothie.jpg','',59),
 ROW(43,'冰品甜点','法式缤纷马卡龙','6 枚 / 盒','杏仁饼壳轻脆，夹心柔软，多种口味一次品尝',4290,'/images/macarons.jpg','精致礼盒',46)
) AS p(seq,category_name,name,spec,description,price,image,tag,stock)
JOIN category c ON c.name=p.category_name
WHERE @expand=1 AND NOT EXISTS (SELECT 1 FROM product WHERE name=p.name)
ORDER BY p.seq;
COMMIT;

CREATE TABLE IF NOT EXISTS saved_product (
 user_id INT NOT NULL, product_id INT NOT NULL, kind VARCHAR(12) NOT NULL,
 touched DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 PRIMARY KEY(user_id,kind,product_id), FOREIGN KEY(user_id) REFERENCES account(id),
 FOREIGN KEY(product_id) REFERENCES product(id)
);
CREATE TABLE IF NOT EXISTS refund (
 order_id CHAR(20) PRIMARY KEY, reason VARCHAR(120) NOT NULL, reply VARCHAR(120) NOT NULL DEFAULT '',
 FOREIGN KEY(order_id) REFERENCES orders(id)
);
