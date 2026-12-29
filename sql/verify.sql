-- 「鲜到」D2 建表只读验收查询（不修改数据，可在 DBeaver 中整段执行或截图）
USE xiandao_d2;

-- 1. MySQL 版本与 11 张表
SELECT VERSION() AS mysql_version;
SELECT table_name, table_comment
FROM information_schema.tables
WHERE table_schema = 'xiandao_d2' AND table_type = 'BASE TABLE'
ORDER BY table_name;

-- 2. 初始测试数据规模
SELECT 'users' AS table_name, COUNT(*) AS rows_count FROM users
UNION ALL SELECT 'pickup_points', COUNT(*) FROM pickup_points
UNION ALL SELECT 'products', COUNT(*) FROM products
UNION ALL SELECT 'product_skus', COUNT(*) FROM product_skus
UNION ALL SELECT 'sale_batches', COUNT(*) FROM sale_batches
UNION ALL SELECT 'batch_skus', COUNT(*) FROM batch_skus
UNION ALL SELECT 'coupons', COUNT(*) FROM coupons
UNION ALL SELECT 'user_coupons', COUNT(*) FROM user_coupons
UNION ALL SELECT 'orders', COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'order_status_history', COUNT(*) FROM order_status_history;

-- 3. 订单金额：后端口径存储为 DECIMAL(10,2)；应付 = 小计 - 优惠
SELECT id, order_no, status, subtotal_amount, discount_amount, payable_amount
FROM orders ORDER BY id;

-- 4. 明细快照与行小计（可看到品名、规格、单位、成交单价均已固化）
SELECT order_id, product_name_snapshot, spec_name_snapshot, sale_unit_snapshot,
       unit_price, quantity, line_amount
FROM order_items ORDER BY id;

-- 5. 金额勾稽：订单小计必须等于该订单明细之和
SELECT o.order_no, o.subtotal_amount, SUM(oi.line_amount) AS items_sum,
       CASE WHEN o.subtotal_amount = SUM(oi.line_amount) THEN 'OK' ELSE 'MISMATCH' END AS check_result
FROM orders o
JOIN order_items oi ON oi.order_id = o.id
GROUP BY o.id, o.order_no, o.subtotal_amount
ORDER BY o.id;

-- 6. 优惠券：已领取数量应与持有券记录一致，核销应与未取消订单一致
SELECT c.code, c.name, c.total_quantity, c.claimed_quantity, COUNT(uc.id) AS actual_claimed
FROM coupons c
LEFT JOIN user_coupons uc ON uc.coupon_id = c.id
GROUP BY c.id, c.code, c.name, c.total_quantity, c.claimed_quantity;

-- 7. 库存勾稽：有未取消订单占用的批次规格不应出现数量异常（正常应返回 0 行）
SELECT b.batch_id, b.sku_id, b.stock_total, b.stock_remaining,
       COALESCE((
         SELECT SUM(oi.quantity)
         FROM order_items oi JOIN orders o ON o.id = oi.order_id
         WHERE o.batch_id = b.batch_id AND oi.sku_id = b.sku_id AND o.status <> 'CANCELLED'
       ), 0) AS occupied_by_active_orders,
       b.stock_total - b.stock_remaining AS deducted
FROM batch_skus b
HAVING deducted <> occupied_by_active_orders;

-- 8. 密码列仅含 BCrypt 哈希（不返回哈希内容）
SELECT id, nickname, role, LEFT(password_hash, 4) AS hash_prefix, LENGTH(password_hash) AS hash_length
FROM users ORDER BY id;
