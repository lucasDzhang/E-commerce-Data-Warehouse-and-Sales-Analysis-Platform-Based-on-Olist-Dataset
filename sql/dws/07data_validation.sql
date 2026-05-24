USE olist_db;

-- 1. 基础信息检查

SELECT 'dws_order_wide' AS table_name, COUNT(*) AS row_count FROM dws_order_wide;
SELECT 'dws_user_summary' AS table_name, COUNT(*) AS row_count FROM dws_user_summary;
SELECT 'dws_product_summary' AS table_name, COUNT(*) AS row_count FROM dws_product_summary;
SELECT 'dws_sales_by_day' AS table_name, COUNT(*) AS row_count FROM dws_sales_by_day;
SELECT 'dws_sales_by_state' AS table_name, COUNT(*) AS row_count FROM dws_sales_by_state;
SELECT 'dws_category_summary' AS table_name, COUNT(*) AS row_count FROM dws_category_summary;


-- 2. 核心指标对账（口径统一）

-- 2.1 订单数对账
SELECT
    (SELECT COUNT(DISTINCT order_id) FROM dwd_fact_orders) AS dwd_order_count,
    (SELECT COUNT(DISTINCT order_id) FROM dws_order_wide) AS dws_order_count;

-- 2.2 总销售额对账
SELECT
    (SELECT SUM(total_payment) FROM dwd_fact_payments_summary) AS dwd_total_payment,
    (SELECT SUM(total_payment) FROM dws_order_wide) AS dws_total_payment;

-- 2.3 用户数对账（只计算有下单行为的用户）
SELECT
    (SELECT COUNT(DISTINCT customer_unique_id) FROM dwd_fact_orders) AS dwd_active_user_count,
    (SELECT COUNT(*) FROM dws_user_summary) AS dws_user_count;


-- 3. 空值检查

-- 3.1 dws_order_wide
SELECT 'dws_order_wide' AS table_name, COUNT(*) AS null_order_id
FROM dws_order_wide WHERE order_id IS NULL;

SELECT 'dws_order_wide' AS table_name, COUNT(*) AS null_total_payment
FROM dws_order_wide WHERE total_payment IS NULL;

-- 标记支付缺失订单
ALTER TABLE dws_order_wide ADD COLUMN is_payment_missing INT DEFAULT 0;
UPDATE dws_order_wide
SET is_payment_missing = 1
WHERE total_payment IS NULL;

-- 3.2 dws_user_summary
SELECT 'dws_user_summary' AS table_name, COUNT(*) AS null_user_id
FROM dws_user_summary WHERE user_id IS NULL;

-- 业务合理空值：用户没有评价
SELECT 'dws_user_summary' AS table_name, COUNT(*) AS null_avg_review_score
FROM dws_user_summary WHERE avg_review_score IS NULL;

-- 3.3 dws_product_summary
-- 业务合理空值：商品没有评价
SELECT 'dws_product_summary' AS table_name, COUNT(*) AS null_avg_review_score
FROM dws_product_summary WHERE avg_review_score IS NULL;


-- 4. 异常值检查

-- 4.1 销售额异常
SELECT * FROM dws_order_wide
WHERE total_payment < 0 OR total_payment > 100000;

-- 4.2 配送天数异常
SELECT * FROM dws_order_wide
WHERE delivery_days < 0 OR delivery_days > 365;

-- 4.3 商品评分异常
SELECT * FROM dws_product_summary
WHERE avg_review_score < 1 OR avg_review_score > 5;

-- 4.4 用户日均下单频率异常
SELECT * FROM dws_user_summary
WHERE purchase_frequency < 0 OR purchase_frequency > 10;


-- 5. 指标逻辑检查

-- 5.1 用户 avg_order_value = total_spent / order_cnt
SELECT
    user_id,
    total_spent,
    order_cnt,
    avg_order_value,
    ROUND(total_spent/order_cnt,2) AS calc_avg_order_value
FROM dws_user_summary
WHERE ROUND(total_spent/order_cnt,2) != ROUND(avg_order_value,2)
LIMIT 20; # 取整差异

-- 5.2 商品销售额逻辑校验
SELECT
    product_id,
    total_product_amount,
    total_freight,
    total_sales,
    ROUND(total_product_amount + total_freight,2) AS calc_total_sales
FROM dws_product_summary
WHERE ROUND(total_sales,2) != ROUND(total_product_amount + total_freight,2)
LIMIT 20;


-- 6. 数据分布检查

-- 6.1 用户订单数分布
SELECT order_cnt, COUNT(*) AS user_cnt
FROM dws_user_summary
GROUP BY order_cnt
ORDER BY order_cnt DESC;

-- 6.2 商品评分分布
SELECT avg_review_score, COUNT(*) AS product_cnt
FROM dws_product_summary
GROUP BY avg_review_score
ORDER BY avg_review_score DESC;

-- 6.3 销售区域分布
SELECT customer_state, SUM(total_payment) AS total_sales
FROM dws_order_wide
GROUP BY customer_state
ORDER BY total_sales DESC;

-- 6.4 订单购买小时分布
SELECT order_hour, COUNT(*) AS order_cnt
FROM dws_order_wide
GROUP BY order_hour
ORDER BY order_hour;