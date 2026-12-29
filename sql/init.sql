-- ============================================================================
-- 「鲜到」校园水果团购站 · D2 初始化脚本（MySQL 8.0+）
-- 用途：本地开发/演示环境重建数据库、表结构和合成测试数据。
-- 警告：脚本会 DROP 本库中的业务表；禁止直接在共享/生产数据库执行。
-- 说明：订单、金额、库存、优惠券快照均为演示数据；演示口令只写在开发文档，
--       本脚本仅保存 BCrypt 哈希。
-- ============================================================================

SET NAMES utf8mb4;

CREATE DATABASE IF NOT EXISTS xiandao_d2
  DEFAULT CHARACTER SET utf8mb4
  DEFAULT COLLATE utf8mb4_0900_ai_ci;

USE xiandao_d2;

SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS user_coupons;
DROP TABLE IF EXISTS order_status_history;
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS coupons;
DROP TABLE IF EXISTS batch_skus;
DROP TABLE IF EXISTS sale_batches;
DROP TABLE IF EXISTS product_skus;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS pickup_points;
DROP TABLE IF EXISTS users;
SET FOREIGN_KEY_CHECKS = 1;

-- ----------------------------------------------------------------------------
-- 1. 用户（学生 / 团长）
-- ----------------------------------------------------------------------------
CREATE TABLE users (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '用户主键',
  phone VARCHAR(20) NOT NULL COMMENT '登录手机号',
  password_hash VARCHAR(100) NOT NULL COMMENT 'BCrypt 密码哈希，不存明文',
  nickname VARCHAR(50) NOT NULL COMMENT '昵称/称呼',
  role ENUM('STUDENT','LEADER') NOT NULL DEFAULT 'STUDENT' COMMENT '角色：学生/团长',
  status ENUM('ACTIVE','DISABLED') NOT NULL DEFAULT 'ACTIVE' COMMENT '账号是否启用',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (id),
  UNIQUE KEY uk_users_phone (phone),
  CONSTRAINT chk_users_phone CHECK (phone REGEXP '^1[3-9][0-9]{9}$'),
  CONSTRAINT chk_users_nickname CHECK (CHAR_LENGTH(TRIM(nickname)) BETWEEN 1 AND 50)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='用户：学生与团长';

-- ----------------------------------------------------------------------------
-- 2. 自提点（首版每个自提点绑定一位团长）
-- ----------------------------------------------------------------------------
CREATE TABLE pickup_points (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '自提点主键',
  name VARCHAR(80) NOT NULL COMMENT '自提点名称',
  address VARCHAR(255) NOT NULL COMMENT '取货位置说明',
  leader_user_id BIGINT UNSIGNED NOT NULL COMMENT '负责团长用户ID',
  status ENUM('ACTIVE','INACTIVE') NOT NULL DEFAULT 'ACTIVE' COMMENT '是否启用',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (id),
  UNIQUE KEY uk_pickup_points_name (name),
  UNIQUE KEY uk_pickup_points_leader (leader_user_id),
  CONSTRAINT fk_pickup_points_leader FOREIGN KEY (leader_user_id) REFERENCES users (id)
    ON UPDATE RESTRICT ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='校园自提点';

-- ----------------------------------------------------------------------------
-- 3. 商品（价格与库存不在本表，属于批次规格）
-- ----------------------------------------------------------------------------
CREATE TABLE products (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '商品主键',
  name VARCHAR(80) NOT NULL COMMENT '水果品名',
  category VARCHAR(30) NOT NULL COMMENT '水果分类',
  origin VARCHAR(80) NOT NULL COMMENT '产地',
  description VARCHAR(500) NULL COMMENT '卖点与口感说明',
  image_url VARCHAR(500) NULL COMMENT '静态图片资源地址',
  status ENUM('ACTIVE','INACTIVE') NOT NULL DEFAULT 'ACTIVE' COMMENT '是否上架',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (id),
  UNIQUE KEY uk_products_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='水果商品SPU';

-- ----------------------------------------------------------------------------
-- 4. 商品规格（每个商品首版恰好两条：尝鲜装 / 拼团装）
-- ----------------------------------------------------------------------------
CREATE TABLE product_skus (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '规格主键',
  product_id BIGINT UNSIGNED NOT NULL COMMENT '所属商品ID',
  spec_code ENUM('TRIAL','GROUP') NOT NULL COMMENT '规格码：尝鲜装/拼团装',
  spec_name VARCHAR(40) NOT NULL COMMENT '规格展示名称',
  sale_unit VARCHAR(80) NOT NULL COMMENT '一份的销售单位说明',
  status ENUM('ACTIVE','INACTIVE') NOT NULL DEFAULT 'ACTIVE' COMMENT '是否可售',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (id),
  UNIQUE KEY uk_product_skus_product_spec (product_id, spec_code),
  CONSTRAINT fk_product_skus_product FOREIGN KEY (product_id) REFERENCES products (id)
    ON UPDATE RESTRICT ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='商品销售规格SKU';

-- ----------------------------------------------------------------------------
-- 5. 每日销售批次
-- ----------------------------------------------------------------------------
CREATE TABLE sale_batches (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '批次主键',
  batch_date DATE NOT NULL COMMENT '营业日',
  cutoff_at DATETIME NOT NULL COMMENT '截单时间（当日22:00）',
  pickup_date DATE NOT NULL COMMENT '取货日期（次日）',
  pickup_start_at DATETIME NOT NULL COMMENT '取货开始时间（次日10:00）',
  pickup_end_at DATETIME NOT NULL COMMENT '取货结束时间（次日14:00）',
  status ENUM('OPEN','CLOSED') NOT NULL DEFAULT 'OPEN' COMMENT '可售/已截单关闭',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (id),
  UNIQUE KEY uk_sale_batches_date (batch_date),
  CONSTRAINT chk_sale_batches_cutoff CHECK (cutoff_at < pickup_start_at),
  CONSTRAINT chk_sale_batches_window CHECK (pickup_start_at < pickup_end_at),
  CONSTRAINT chk_sale_batches_pickup_date CHECK (pickup_date = DATE(pickup_start_at))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='每日拼团批次与截单/取货规则';

-- ----------------------------------------------------------------------------
-- 6. 批次规格：独立售价、库存总量、剩余库存
-- ----------------------------------------------------------------------------
CREATE TABLE batch_skus (
  batch_id BIGINT UNSIGNED NOT NULL COMMENT '批次ID',
  sku_id BIGINT UNSIGNED NOT NULL COMMENT '商品规格ID',
  sale_price DECIMAL(10,2) NOT NULL COMMENT '该批次成交单价',
  stock_total INT UNSIGNED NOT NULL COMMENT '本批次初始可售数量',
  stock_remaining INT UNSIGNED NOT NULL COMMENT '本批次剩余可售数量',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (batch_id, sku_id),
  CONSTRAINT fk_batch_skus_batch FOREIGN KEY (batch_id) REFERENCES sale_batches (id)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT fk_batch_skus_sku FOREIGN KEY (sku_id) REFERENCES product_skus (id)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT chk_batch_skus_price CHECK (sale_price >= 0.00),
  CONSTRAINT chk_batch_skus_total CHECK (stock_total > 0),
  CONSTRAINT chk_batch_skus_remaining CHECK (stock_remaining <= stock_total)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='批次规格售价与库存';

-- ----------------------------------------------------------------------------
-- 7. 优惠券定义（首版仅订单级满减券）
-- ----------------------------------------------------------------------------
CREATE TABLE coupons (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '券主键',
  code VARCHAR(32) NOT NULL COMMENT '券业务编码',
  name VARCHAR(80) NOT NULL COMMENT '券名称',
  threshold_amount DECIMAL(10,2) NOT NULL COMMENT '满减门槛金额',
  discount_amount DECIMAL(10,2) NOT NULL COMMENT '立减金额',
  valid_from DATETIME NOT NULL COMMENT '有效期开始',
  valid_to DATETIME NOT NULL COMMENT '有效期结束',
  total_quantity INT UNSIGNED NOT NULL COMMENT '发行总量',
  claimed_quantity INT UNSIGNED NOT NULL DEFAULT 0 COMMENT '已领取数量',
  per_user_limit INT UNSIGNED NOT NULL DEFAULT 1 COMMENT '每人限领数量',
  status ENUM('ACTIVE','INACTIVE') NOT NULL DEFAULT 'ACTIVE' COMMENT '是否启用',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (id),
  UNIQUE KEY uk_coupons_code (code),
  CONSTRAINT chk_coupons_threshold CHECK (threshold_amount > 0.00),
  CONSTRAINT chk_coupons_discount CHECK (discount_amount > 0.00 AND discount_amount <= threshold_amount),
  CONSTRAINT chk_coupons_validity CHECK (valid_from < valid_to),
  CONSTRAINT chk_coupons_total CHECK (total_quantity > 0),
  CONSTRAINT chk_coupons_claimed CHECK (claimed_quantity <= total_quantity),
  CONSTRAINT chk_coupons_limit CHECK (per_user_limit > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='满减优惠券定义';

-- ----------------------------------------------------------------------------
-- 8. 订单头（金额与联系人均为下单时快照）
-- ----------------------------------------------------------------------------
CREATE TABLE orders (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '订单主键',
  order_no VARCHAR(32) NOT NULL COMMENT '对用户可见的订单号',
  user_id BIGINT UNSIGNED NOT NULL COMMENT '下单学生ID',
  batch_id BIGINT UNSIGNED NOT NULL COMMENT '所属销售批次ID',
  pickup_point_id BIGINT UNSIGNED NOT NULL COMMENT '下单时选择的自提点ID',
  pickup_date DATE NOT NULL COMMENT '取货日期快照',
  contact_name VARCHAR(50) NOT NULL COMMENT '下单时称呼快照',
  contact_phone VARCHAR(20) NOT NULL COMMENT '下单时手机号快照',
  status ENUM('PENDING_GROUP','CONFIRMED','PURCHASED','READY_FOR_PICKUP','COMPLETED','CANCELLED')
    NOT NULL DEFAULT 'PENDING_GROUP' COMMENT '订单状态',
  coupon_name_snapshot VARCHAR(80) NULL COMMENT '所用优惠券名称快照',
  subtotal_amount DECIMAL(10,2) NOT NULL COMMENT '商品小计',
  discount_amount DECIMAL(10,2) NOT NULL DEFAULT 0.00 COMMENT '优惠金额',
  payable_amount DECIMAL(10,2) NOT NULL COMMENT '应付金额（线下结算）',
  remark VARCHAR(255) NULL COMMENT '取货备注',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '下单时间',
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '最后更新时间',
  cancelled_at DATETIME NULL COMMENT '取消时间',
  cancel_reason VARCHAR(255) NULL COMMENT '取消原因',
  PRIMARY KEY (id),
  UNIQUE KEY uk_orders_no (order_no),
  KEY idx_orders_user_created (user_id, created_at),
  KEY idx_orders_batch_point_status (batch_id, pickup_point_id, status),
  KEY idx_orders_point_status (pickup_point_id, status),
  CONSTRAINT fk_orders_user FOREIGN KEY (user_id) REFERENCES users (id)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT fk_orders_batch FOREIGN KEY (batch_id) REFERENCES sale_batches (id)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT fk_orders_point FOREIGN KEY (pickup_point_id) REFERENCES pickup_points (id)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT chk_orders_phone CHECK (contact_phone REGEXP '^1[3-9][0-9]{9}$'),
  CONSTRAINT chk_orders_amount CHECK (
    subtotal_amount >= 0.00 AND discount_amount >= 0.00 AND payable_amount >= 0.00
    AND payable_amount = subtotal_amount - discount_amount
  ),
  CONSTRAINT chk_orders_coupon CHECK (discount_amount = 0.00 OR coupon_name_snapshot IS NOT NULL)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='订单头（金额口径：DECIMAL(10,2)）';

-- ----------------------------------------------------------------------------
-- 9. 订单明细（商品名称、规格、单位、单价均保存快照）
-- ----------------------------------------------------------------------------
CREATE TABLE order_items (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '明细主键',
  order_id BIGINT UNSIGNED NOT NULL COMMENT '订单ID',
  sku_id BIGINT UNSIGNED NOT NULL COMMENT '规格ID（仅追溯，不用于回查历史价格）',
  product_name_snapshot VARCHAR(80) NOT NULL COMMENT '下单时商品名称快照',
  spec_code_snapshot ENUM('TRIAL','GROUP') NOT NULL COMMENT '下单时规格码快照',
  spec_name_snapshot VARCHAR(40) NOT NULL COMMENT '下单时规格名称快照',
  sale_unit_snapshot VARCHAR(80) NOT NULL COMMENT '下单时销售单位说明快照',
  unit_price DECIMAL(10,2) NOT NULL COMMENT '下单时成交单价',
  quantity INT UNSIGNED NOT NULL COMMENT '购买数量',
  line_amount DECIMAL(10,2) NOT NULL COMMENT '行小计=单价×数量',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (id),
  UNIQUE KEY uk_order_items_order_sku (order_id, sku_id),
  CONSTRAINT fk_order_items_order FOREIGN KEY (order_id) REFERENCES orders (id)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT fk_order_items_sku FOREIGN KEY (sku_id) REFERENCES product_skus (id)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT chk_order_items_quantity CHECK (quantity > 0),
  CONSTRAINT chk_order_items_amount CHECK (
    unit_price >= 0.00 AND line_amount >= 0.00
    AND line_amount = unit_price * quantity
  )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='订单明细与成交快照';

-- ----------------------------------------------------------------------------
-- 10. 订单状态历史（只追加）
-- ----------------------------------------------------------------------------
CREATE TABLE order_status_history (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '历史主键',
  order_id BIGINT UNSIGNED NOT NULL COMMENT '订单ID',
  from_status ENUM('PENDING_GROUP','CONFIRMED','PURCHASED','READY_FOR_PICKUP','COMPLETED','CANCELLED')
    NULL COMMENT '原状态，首次创建为NULL',
  to_status ENUM('PENDING_GROUP','CONFIRMED','PURCHASED','READY_FOR_PICKUP','COMPLETED','CANCELLED')
    NOT NULL COMMENT '新状态',
  operator_user_id BIGINT UNSIGNED NULL COMMENT '操作者；系统截单为NULL',
  note VARCHAR(255) NULL COMMENT '流转说明/取消原因',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发生时间',
  PRIMARY KEY (id),
  KEY idx_status_history_order_time (order_id, created_at),
  CONSTRAINT fk_status_history_order FOREIGN KEY (order_id) REFERENCES orders (id)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT fk_status_history_operator FOREIGN KEY (operator_user_id) REFERENCES users (id)
    ON UPDATE RESTRICT ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='订单状态流转留痕';

-- ----------------------------------------------------------------------------
-- 11. 用户持有券（used_order_id 指向当前占用它的未取消订单）
-- ----------------------------------------------------------------------------
CREATE TABLE user_coupons (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '持有券主键',
  user_id BIGINT UNSIGNED NOT NULL COMMENT '持有学生ID',
  coupon_id BIGINT UNSIGNED NOT NULL COMMENT '券定义ID',
  status ENUM('AVAILABLE','USED','EXPIRED') NOT NULL DEFAULT 'AVAILABLE' COMMENT '可用/已使用/已过期',
  received_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '领取时间',
  used_at DATETIME NULL COMMENT '核销时间',
  used_order_id BIGINT UNSIGNED NULL COMMENT '当前占用该券的订单ID',
  PRIMARY KEY (id),
  UNIQUE KEY uk_user_coupons_used_order (used_order_id),
  KEY idx_user_coupons_user_status (user_id, status),
  KEY idx_user_coupons_coupon_status (coupon_id, status),
  CONSTRAINT fk_user_coupons_user FOREIGN KEY (user_id) REFERENCES users (id)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT fk_user_coupons_coupon FOREIGN KEY (coupon_id) REFERENCES coupons (id)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT fk_user_coupons_order FOREIGN KEY (used_order_id) REFERENCES orders (id)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT chk_user_coupons_state CHECK (
    (status = 'USED' AND used_at IS NOT NULL AND used_order_id IS NOT NULL)
    OR
    (status IN ('AVAILABLE','EXPIRED') AND used_at IS NULL AND used_order_id IS NULL)
  )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='学生领取的优惠券';

-- ============================================================================
-- 合成测试数据
-- 演示口令：XianDao@2026（仅用于本地演示，上线前必须更换并停用演示账号）
-- ============================================================================
START TRANSACTION;

-- 用户：3名学生 + 2名团长；密码列全部为 BCrypt 哈希，无明文
INSERT INTO users (id, phone, password_hash, nickname, role, status, created_at, updated_at) VALUES
  (1, '13800000001', '$2b$10$sthdK8I06DutjfdCIYukcOkn1sWzPkWeEyofjIQD.XNXGeyGNlkru', '陈同学', 'STUDENT', 'ACTIVE', '2026-12-28 09:00:00', '2026-12-28 09:00:00'),
  (2, '13800000002', '$2b$10$edWDxWAUf39TGvgQe3TRquqlU0Y2WFN/J4rYPoQq4N4wSvYZwkQdW', '李同学', 'STUDENT', 'ACTIVE', '2026-12-28 09:05:00', '2026-12-28 09:05:00'),
  (3, '13800000003', '$2b$10$iTxqTa4KyBxJDXgJ9pO7OuqqiSTfwsafLTvOcy5RyahmlpsmcTG1.', '王同学', 'STUDENT', 'ACTIVE', '2026-12-28 09:10:00', '2026-12-28 09:10:00'),
  (4, '13900000001', '$2b$10$sPvTC7Cy269rgsHpljhViOlcKYmlh7qcEK1oBhvPj764azMWhAWX6', '兰姐', 'LEADER', 'ACTIVE', '2026-12-28 09:15:00', '2026-12-28 09:15:00'),
  (5, '13900000002', '$2b$10$xWY47fWI3ARwBnUWAD3xzOkHNcAcTKsakgljLkm3MNRy9.fd7u9Ge', '韦哥', 'LEADER', 'ACTIVE', '2026-12-28 09:20:00', '2026-12-28 09:20:00');

-- 自提点：两位团长分别负责一个点
INSERT INTO pickup_points (id, name, address, leader_user_id, status, created_at, updated_at) VALUES
  (1, '东区三栋宿舍楼下', '东区3栋架空层水果自提桌', 4, 'ACTIVE', '2026-12-28 09:30:00', '2026-12-28 09:30:00'),
  (2, '西区食堂北门', '西区第一食堂北门右侧自提架', 5, 'ACTIVE', '2026-12-28 09:30:00', '2026-12-28 09:30:00');

-- 商品：以广西本地应季水果为例
INSERT INTO products (id, name, category, origin, description, image_url, status, created_at, updated_at) VALUES
  (1, '武鸣沃柑', '柑橘', '广西南宁武鸣', '清甜多汁、皮薄易剥，适合宿舍分享。', NULL, 'ACTIVE', '2026-12-28 10:00:00', '2026-12-28 10:00:00'),
  (2, '百色贵妃芒', '芒果', '广西百色', '果香浓郁、核薄肉厚，当季现采。', NULL, 'ACTIVE', '2026-12-28 10:00:00', '2026-12-28 10:00:00'),
  (3, '隆安红心火龙果', '火龙果', '广西南宁隆安', '红心细腻、甜度稳定，小份与拼团装可选。', NULL, 'ACTIVE', '2026-12-28 10:00:00', '2026-12-28 10:00:00'),
  (4, '广西香蕉', '香蕉', '广西', '自然成熟，粉糯香甜，早餐与课间补给。', NULL, 'ACTIVE', '2026-12-28 10:00:00', '2026-12-28 10:00:00'),
  (5, '北流百香果', '百香果', '广西北流', '酸甜多汁，可直接挖食或泡水。', NULL, 'ACTIVE', '2026-12-28 10:00:00', '2026-12-28 10:00:00'),
  (6, '桂林脐橙', '柑橘', '广西桂林', '果肉细嫩、酸甜适口，维C丰富。', NULL, 'ACTIVE', '2026-12-28 10:00:00', '2026-12-28 10:00:00');

-- 每个商品恰好两条规格：1/2为沃柑，3/4为贵妃芒，依此类推
INSERT INTO product_skus (id, product_id, spec_code, spec_name, sale_unit, status, created_at, updated_at) VALUES
  (1, 1, 'TRIAL', '尝鲜装', '约4-5个/份', 'ACTIVE', '2026-12-28 10:05:00', '2026-12-28 10:05:00'),
  (2, 1, 'GROUP', '拼团装', '5斤/份', 'ACTIVE', '2026-12-28 10:05:00', '2026-12-28 10:05:00'),
  (3, 2, 'TRIAL', '尝鲜装', '2个约1斤/份', 'ACTIVE', '2026-12-28 10:05:00', '2026-12-28 10:05:00'),
  (4, 2, 'GROUP', '拼团装', '5斤/份', 'ACTIVE', '2026-12-28 10:05:00', '2026-12-28 10:05:00'),
  (5, 3, 'TRIAL', '尝鲜装', '1个约7两/份', 'ACTIVE', '2026-12-28 10:05:00', '2026-12-28 10:05:00'),
  (6, 3, 'GROUP', '拼团装', '4个约3斤/份', 'ACTIVE', '2026-12-28 10:05:00', '2026-12-28 10:05:00'),
  (7, 4, 'TRIAL', '尝鲜装', '2根约6两/份', 'ACTIVE', '2026-12-28 10:05:00', '2026-12-28 10:05:00'),
  (8, 4, 'GROUP', '拼团装', '3斤/份', 'ACTIVE', '2026-12-28 10:05:00', '2026-12-28 10:05:00'),
  (9, 5, 'TRIAL', '尝鲜装', '4个约6两/份', 'ACTIVE', '2026-12-28 10:05:00', '2026-12-28 10:05:00'),
  (10, 5, 'GROUP', '拼团装', '2斤/份', 'ACTIVE', '2026-12-28 10:05:00', '2026-12-28 10:05:00'),
  (11, 6, 'TRIAL', '尝鲜装', '2个约8两/份', 'ACTIVE', '2026-12-28 10:05:00', '2026-12-28 10:05:00'),
  (12, 6, 'GROUP', '拼团装', '5斤/份', 'ACTIVE', '2026-12-28 10:05:00', '2026-12-28 10:05:00');

-- 批次：昨日已截单批次 + 今日开放批次（演示日期固定在任务当天）
INSERT INTO sale_batches (id, batch_date, cutoff_at, pickup_date, pickup_start_at, pickup_end_at, status, created_at, updated_at) VALUES
  (1, '2026-12-28', '2026-12-28 22:00:00', '2026-12-29', '2026-12-29 10:00:00', '2026-12-29 14:00:00', 'CLOSED', '2026-12-28 00:00:00', '2026-12-28 22:00:00'),
  (2, '2026-12-29', '2026-12-29 22:00:00', '2026-12-30', '2026-12-30 10:00:00', '2026-12-30 14:00:00', 'OPEN', '2026-12-29 00:00:00', '2026-12-29 00:00:00');

-- 昨日批次：剩余量已扣除未取消订单（订单1、2），取消订单3的两份百香果已恢复
INSERT INTO batch_skus (batch_id, sku_id, sale_price, stock_total, stock_remaining, created_at, updated_at) VALUES
  (1, 1, 4.90, 40, 40, '2026-12-28 00:00:00', '2026-12-28 00:00:00'),
  (1, 2, 15.90, 40, 37, '2026-12-28 00:00:00', '2026-12-29 09:45:00'),
  (1, 3, 7.90, 30, 30, '2026-12-28 00:00:00', '2026-12-28 00:00:00'),
  (1, 4, 24.90, 30, 29, '2026-12-28 00:00:00', '2026-12-29 09:45:00'),
  (1, 5, 5.90, 20, 20, '2026-12-28 00:00:00', '2026-12-28 00:00:00'),
  (1, 6, 17.90, 20, 20, '2026-12-28 00:00:00', '2026-12-28 00:00:00'),
  (1, 7, 2.90, 50, 50, '2026-12-28 00:00:00', '2026-12-28 00:00:00'),
  (1, 8, 8.90, 40, 39, '2026-12-28 00:00:00', '2026-12-29 09:45:00'),
  (1, 9, 4.90, 30, 30, '2026-12-28 00:00:00', '2026-12-28 00:00:00'),
  (1, 10, 12.90, 30, 30, '2026-12-28 00:00:00', '2026-12-28 20:05:00'),
  (1, 11, 5.90, 40, 40, '2026-12-28 00:00:00', '2026-12-28 00:00:00'),
  (1, 12, 18.90, 30, 30, '2026-12-28 00:00:00', '2026-12-28 00:00:00'),
-- 今日批次：已扣除两张仍在待成团状态的订单（订单4、5）
  (2, 1, 4.90, 60, 60, '2026-12-29 00:00:00', '2026-12-29 00:00:00'),
  (2, 2, 15.90, 60, 59, '2026-12-29 00:00:00', '2026-12-29 09:10:00'),
  (2, 3, 7.90, 40, 40, '2026-12-29 00:00:00', '2026-12-29 00:00:00'),
  (2, 4, 24.90, 40, 39, '2026-12-29 00:00:00', '2026-12-29 10:05:00'),
  (2, 5, 5.90, 30, 30, '2026-12-29 00:00:00', '2026-12-29 00:00:00'),
  (2, 6, 17.90, 30, 30, '2026-12-29 00:00:00', '2026-12-29 00:00:00'),
  (2, 7, 2.90, 80, 80, '2026-12-29 00:00:00', '2026-12-29 00:00:00'),
  (2, 8, 8.90, 60, 58, '2026-12-29 00:00:00', '2026-12-29 10:05:00'),
  (2, 9, 4.90, 40, 40, '2026-12-29 00:00:00', '2026-12-29 00:00:00'),
  (2, 10, 12.90, 40, 38, '2026-12-29 00:00:00', '2026-12-29 09:10:00'),
  (2, 11, 5.90, 60, 60, '2026-12-29 00:00:00', '2026-12-29 00:00:00'),
  (2, 12, 18.90, 40, 40, '2026-12-29 00:00:00', '2026-12-29 00:00:00');

-- 优惠券定义：订单级满减，每单限用一张
INSERT INTO coupons (id, code, name, threshold_amount, discount_amount, valid_from, valid_to, total_quantity, claimed_quantity, per_user_limit, status, created_at, updated_at) VALUES
  (1, 'WELCOME5', '新同学满20减5', 20.00, 5.00, '2026-12-28 00:00:00', '2027-01-31 23:59:59', 200, 3, 1, 'ACTIVE', '2026-12-28 00:00:00', '2026-12-29 10:05:00'),
  (2, 'DORM5', '宿舍团满39减5', 39.00, 5.00, '2026-12-28 00:00:00', '2027-01-31 23:59:59', 100, 2, 1, 'ACTIVE', '2026-12-28 00:00:00', '2026-12-29 09:00:00');

-- 订单：覆盖已完成、待取货、已取消、今日待成团；金额与明细、券、库存相互核对
INSERT INTO orders (id, order_no, user_id, batch_id, pickup_point_id, pickup_date, contact_name, contact_phone, status,
                    coupon_name_snapshot, subtotal_amount, discount_amount, payable_amount, remark,
                    created_at, updated_at, cancelled_at, cancel_reason) VALUES
  (1, 'XD-DEMO-0001', 1, 1, 1, '2026-12-29', '陈同学', '13800000001', 'COMPLETED',
   '新同学满20减5', 40.80, 5.00, 35.80, '晚饭后取',
   '2026-12-28 18:05:00', '2026-12-29 12:10:00', NULL, NULL),
  (2, 'XD-DEMO-0002', 2, 1, 1, '2026-12-29', '李同学', '13800000002', 'READY_FOR_PICKUP',
   NULL, 40.70, 0.00, 40.70, NULL,
   '2026-12-28 20:15:00', '2026-12-29 09:45:00', NULL, NULL),
  (3, 'XD-DEMO-0003', 3, 1, 2, '2026-12-29', '王同学', '13800000003', 'CANCELLED',
   '新同学满20减5', 25.80, 5.00, 20.80, NULL,
   '2026-12-28 19:20:00', '2026-12-28 20:05:00', '2026-12-28 20:05:00', '临时有课，不需要了'),
  (4, 'XD-DEMO-0004', 1, 2, 1, '2026-12-30', '陈同学', '13800000001', 'PENDING_GROUP',
   '宿舍团满39减5', 41.70, 5.00, 36.70, '下课后取',
   '2026-12-29 09:10:00', '2026-12-29 09:10:00', NULL, NULL),
  (5, 'XD-DEMO-0005', 2, 2, 2, '2026-12-30', '李同学', '13800000002', 'PENDING_GROUP',
   '新同学满20减5', 42.70, 5.00, 37.70, NULL,
   '2026-12-29 10:05:00', '2026-12-29 10:05:00', NULL, NULL);

-- 订单明细：9行，保存下单时商品/规格/单位/单价快照
INSERT INTO order_items (id, order_id, sku_id, product_name_snapshot, spec_code_snapshot, spec_name_snapshot,
                         sale_unit_snapshot, unit_price, quantity, line_amount, created_at) VALUES
  (1, 1, 2, '武鸣沃柑', 'GROUP', '拼团装', '5斤/份', 15.90, 1, 15.90, '2026-12-28 18:05:00'),
  (2, 1, 4, '百色贵妃芒', 'GROUP', '拼团装', '5斤/份', 24.90, 1, 24.90, '2026-12-28 18:05:00'),
  (3, 2, 2, '武鸣沃柑', 'GROUP', '拼团装', '5斤/份', 15.90, 2, 31.80, '2026-12-28 20:15:00'),
  (4, 2, 8, '广西香蕉', 'GROUP', '拼团装', '3斤/份', 8.90, 1, 8.90, '2026-12-28 20:15:00'),
  (5, 3, 10, '北流百香果', 'GROUP', '拼团装', '2斤/份', 12.90, 2, 25.80, '2026-12-28 19:20:00'),
  (6, 4, 2, '武鸣沃柑', 'GROUP', '拼团装', '5斤/份', 15.90, 1, 15.90, '2026-12-29 09:10:00'),
  (7, 4, 10, '北流百香果', 'GROUP', '拼团装', '2斤/份', 12.90, 2, 25.80, '2026-12-29 09:10:00'),
  (8, 5, 4, '百色贵妃芒', 'GROUP', '拼团装', '5斤/份', 24.90, 1, 24.90, '2026-12-29 10:05:00'),
  (9, 5, 8, '广西香蕉', 'GROUP', '拼团装', '3斤/份', 8.90, 2, 17.80, '2026-12-29 10:05:00');

-- 状态历史：完整展示创建、截单确认、采购、待取货、交付或取消
INSERT INTO order_status_history (order_id, from_status, to_status, operator_user_id, note, created_at) VALUES
  (1, NULL, 'PENDING_GROUP', 1, '学生提交订单', '2026-12-28 18:05:00'),
  (1, 'PENDING_GROUP', 'CONFIRMED', NULL, '22:00 截单，系统自动确认', '2026-12-28 22:00:00'),
  (1, 'CONFIRMED', 'PURCHASED', 4, '清晨已完成采购', '2026-12-29 05:30:00'),
  (1, 'PURCHASED', 'READY_FOR_PICKUP', 4, '已分装到东区自提点', '2026-12-29 09:45:00'),
  (1, 'READY_FOR_PICKUP', 'COMPLETED', 4, '学生已取货并线下结算', '2026-12-29 12:10:00'),
  (2, NULL, 'PENDING_GROUP', 2, '学生提交订单', '2026-12-28 20:15:00'),
  (2, 'PENDING_GROUP', 'CONFIRMED', NULL, '22:00 截单，系统自动确认', '2026-12-28 22:00:00'),
  (2, 'CONFIRMED', 'PURCHASED', 4, '清晨已完成采购', '2026-12-29 05:30:00'),
  (2, 'PURCHASED', 'READY_FOR_PICKUP', 4, '已分装到东区自提点', '2026-12-29 09:45:00'),
  (3, NULL, 'PENDING_GROUP', 3, '学生提交订单', '2026-12-28 19:20:00'),
  (3, 'PENDING_GROUP', 'CANCELLED', 3, '截单前取消，恢复库存并退回未过期优惠券', '2026-12-28 20:05:00'),
  (4, NULL, 'PENDING_GROUP', 1, '学生提交订单', '2026-12-29 09:10:00'),
  (5, NULL, 'PENDING_GROUP', 2, '学生提交订单', '2026-12-29 10:05:00');

-- 持有券：已使用订单对应未取消订单；订单3取消后券1已回到可用状态
INSERT INTO user_coupons (id, user_id, coupon_id, status, received_at, used_at, used_order_id) VALUES
  (1, 1, 1, 'USED', '2026-12-28 17:50:00', '2026-12-28 18:05:00', 1),
  (2, 2, 1, 'USED', '2026-12-28 20:00:00', '2026-12-29 10:05:00', 5),
  (3, 3, 1, 'AVAILABLE', '2026-12-28 19:00:00', NULL, NULL),
  (4, 1, 2, 'USED', '2026-12-29 08:50:00', '2026-12-29 09:10:00', 4),
  (5, 2, 2, 'AVAILABLE', '2026-12-29 09:00:00', NULL, NULL);

COMMIT;

-- ============================================================================
-- 只读自检（可在 DBeaver 中手动执行，不影响数据）
-- ============================================================================
-- SELECT COUNT(*) AS table_count FROM information_schema.tables
--  WHERE table_schema = 'xiandao_d2' AND table_type = 'BASE TABLE';
-- SELECT id, order_no, status, subtotal_amount, discount_amount, payable_amount FROM orders ORDER BY id;
-- SELECT order_id, SUM(line_amount) AS items_total FROM order_items GROUP BY order_id ORDER BY order_id;
-- SELECT batch_id, sku_id, stock_total, stock_remaining FROM batch_skus ORDER BY batch_id, sku_id;
