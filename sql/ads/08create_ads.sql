USE olist_db;

-- =========================================================
-- 一、销售分析 ADS
-- =========================================================

-- 1. 整体销售趋势
DROP TABLE IF EXISTS ads_sales_overview;
CREATE TABLE ads_sales_overview AS
SELECT
    order_date,
    total_sales,
    order_cnt,
    user_cnt,
    avg_order_value,
    delayed_rate,
    avg_delivery_days
FROM dws_sales_by_day;


-- 2. 销售总览 KPI
DROP TABLE IF EXISTS ads_sales_overview_kpi;
CREATE TABLE ads_sales_overview_kpi AS
SELECT
    SUM(total_sales) AS total_sales,
    SUM(order_cnt) AS total_orders,
    SUM(user_cnt) AS total_active_users,
    ROUND(SUM(total_sales) / NULLIF(SUM(order_cnt), 0), 2) AS avg_order_value,
    ROUND(AVG(delayed_rate), 4) AS avg_delayed_rate,
    ROUND(AVG(avg_delivery_days), 2) AS avg_delivery_days
FROM dws_sales_by_day;


-- 3. 区域销售结构
DROP TABLE IF EXISTS ads_sales_by_region;
CREATE TABLE ads_sales_by_region AS
SELECT
    customer_state,
    total_sales,
    order_cnt,
    user_cnt,
    avg_order_value,
    ROUND(total_sales / NULLIF(user_cnt, 0), 2) AS avg_user_value,
    ROUND(total_sales / NULLIF(SUM(total_sales) OVER(), 0), 4) AS sales_ratio,
    RANK() OVER(ORDER BY total_sales DESC) AS sales_rank,
    CASE
        WHEN total_sales >= AVG(total_sales) OVER() THEN 'HIGH_SALES'
        ELSE 'LOW_SALES'
    END AS sales_level
FROM dws_sales_by_state;


-- 4. 区域销售 Top10
DROP TABLE IF EXISTS ads_sales_region_top10;
CREATE TABLE ads_sales_region_top10 AS
SELECT *
FROM ads_sales_by_region
WHERE sales_rank <= 10;


-- =========================================================
-- 二、品类销售分析 ADS
-- =========================================================

-- 5. 品类销售主表
DROP TABLE IF EXISTS ads_category_sales;
CREATE TABLE ads_category_sales AS
SELECT
    product_category,
    product_category_name_english,

    total_sales,
    order_cnt,
    item_cnt,

    total_product_amount,
    total_freight,

    avg_order_value,
    avg_item_price,

    review_count,
    avg_review_score,

    avg_delivery_days,
    delayed_rate,

    ROUND(total_sales / NULLIF(SUM(total_sales) OVER(), 0), 4) AS sales_ratio,
    RANK() OVER(ORDER BY total_sales DESC) AS sales_rank,

    CASE
        WHEN total_sales >= AVG(total_sales) OVER() THEN 'HIGH_SALES'
        ELSE 'LOW_SALES'
    END AS sales_level

FROM dws_category_summary;


-- 6. 品类销售 Top10
DROP TABLE IF EXISTS ads_category_top10;
CREATE TABLE ads_category_top10 AS
SELECT *
FROM ads_category_sales
WHERE sales_rank <= 10;


-- 7. 品类四象限（销量 × 评分）
DROP TABLE IF EXISTS ads_category_quadrant;
CREATE TABLE ads_category_quadrant AS
SELECT
    product_category,
    product_category_name_english,
    total_sales,
    avg_review_score,

    CASE
        WHEN total_sales >= (SELECT AVG(total_sales) FROM ads_category_sales)
         AND avg_review_score >= (SELECT AVG(avg_review_score) FROM ads_category_sales)
            THEN 'HIGH_SALES_HIGH_RATING'
        WHEN total_sales >= (SELECT AVG(total_sales) FROM ads_category_sales)
         AND avg_review_score < (SELECT AVG(avg_review_score) FROM ads_category_sales)
            THEN 'HIGH_SALES_LOW_RATING'
        WHEN total_sales < (SELECT AVG(total_sales) FROM ads_category_sales)
         AND avg_review_score >= (SELECT AVG(avg_review_score) FROM ads_category_sales)
            THEN 'LOW_SALES_HIGH_RATING'
        ELSE 'LOW_SALES_LOW_RATING'
    END AS category_type

FROM ads_category_sales;

drop table if exists ads_category_quadrant_detail;
create table ads_category_quadrant_detail as
select
    product_category,
    product_category_name_english,

    total_sales,
    sales_ratio,
    sales_rank,

    order_cnt,
    item_cnt,

    avg_order_value,
    avg_item_price,

    review_count,
    avg_review_score,

    avg_delivery_days,
    delayed_rate,

    case
        when total_sales >= (select avg(total_sales) from ads_category_sales)
         and avg_review_score >= (select avg(avg_review_score) from ads_category_sales)
            then 'HIGH_SALES_HIGH_RATING'
        when total_sales >= (select avg(total_sales) from ads_category_sales)
         and avg_review_score < (select avg(avg_review_score) from ads_category_sales)
            then 'HIGH_SALES_LOW_RATING'
        when total_sales < (select avg(total_sales) from ads_category_sales)
         and avg_review_score >= (select avg(avg_review_score) from ads_category_sales)
            then 'LOW_SALES_HIGH_RATING'
        else 'LOW_SALES_LOW_RATING'
    end as category_type

from ads_category_sales;


-- =========================================================
-- 三、用户分析 ADS
-- =========================================================

-- 8. 用户 RFM
DROP TABLE IF EXISTS ads_user_rfm;
CREATE TABLE ads_user_rfm AS
SELECT
    user_id,
    recency_days,
    order_cnt AS frequency,
    total_spent AS monetary,

    -- R: 越近越好
    NTILE(5) OVER(ORDER BY recency_days DESC) AS r_score,

    -- F: 越高越好
    NTILE(5) OVER(ORDER BY order_cnt) AS f_score,

    -- M: 越高越好
    NTILE(5) OVER(ORDER BY total_spent) AS m_score
FROM dws_user_summary;


-- 9. 用户分层
DROP TABLE IF EXISTS ads_user_segment;
CREATE TABLE ads_user_segment AS
SELECT
    user_id,
    r_score,
    f_score,
    m_score,
    CASE
        WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'High Value'
        WHEN r_score >= 4 AND m_score >= 4 THEN 'Important Customer'
        WHEN r_score >= 4 AND f_score >= 4 THEN 'Loyal Customer'
        WHEN r_score >= 4 AND f_score <= 2 AND m_score <= 2 THEN 'Potential / New Customer'
        WHEN r_score <= 2 AND f_score <= 2 THEN 'Churn Risk'
        ELSE 'Normal'
    END AS user_type
FROM ads_user_rfm;


-- 10. 用户分层概况
DROP TABLE IF EXISTS ads_user_segment_summary;
CREATE TABLE ads_user_segment_summary AS
SELECT
    s.user_type,
    COUNT(*) AS user_cnt,
    ROUND(SUM(u.total_spent), 2) AS total_spent,
    ROUND(AVG(u.total_spent), 2) AS avg_user_spent,
    ROUND(AVG(u.order_cnt), 2) AS avg_order_cnt,
    ROUND(AVG(u.avg_order_value), 2) AS avg_order_value,
    ROUND(AVG(u.recency_days), 2) AS avg_recency_days,
    ROUND(COUNT(*) / SUM(COUNT(*)) OVER(), 4) AS user_ratio,
    ROUND(SUM(u.total_spent) / SUM(SUM(u.total_spent)) OVER(), 4) AS revenue_ratio
FROM ads_user_segment s
LEFT JOIN dws_user_summary u
    ON s.user_id = u.user_id
GROUP BY s.user_type;


-- 11. 用户整体概览
DROP TABLE IF EXISTS ads_user_overview;
CREATE TABLE ads_user_overview AS
SELECT
    COUNT(*) AS total_users,
    ROUND(AVG(order_cnt), 2) AS avg_order_cnt,
    ROUND(AVG(total_spent), 2) AS avg_user_spent,
    ROUND(SUM(CASE WHEN order_cnt > 1 THEN 1 ELSE 0 END) / COUNT(*), 4) AS repeat_rate,
    ROUND(AVG(avg_order_value), 2) AS avg_user_order_value,
    ROUND(AVG(recency_days), 2) AS avg_recency_days
FROM dws_user_summary;


-- 用户贡献
DROP TABLE IF EXISTS ads_user_contribution;
CREATE TABLE ads_user_contribution AS
SELECT
    user_id,
    customer_state,
    customer_city,

    order_cnt,
    total_spent,
    avg_order_value,
    max_order_value,
    purchase_frequency,
    product_diversity,
    category_diversity,
    first_order_time,
    last_order_time,
    recency_days,
    review_cnt,
    avg_review_score,
    avg_delivery_days,
    delayed_rate,

    ROW_NUMBER() OVER (ORDER BY total_spent DESC) AS spending_rank,
    NTILE(100) OVER (ORDER BY total_spent DESC) AS spending_percentile,

    CASE
        WHEN NTILE(100) OVER (ORDER BY total_spent DESC) <= 10 THEN 'Top 10%'
        WHEN NTILE(100) OVER (ORDER BY total_spent DESC) <= 20 THEN 'Top 20%'
        ELSE 'Other 80%'
    END AS user_group

FROM dws_user_summary;

-- 用户贡献帕累托
DROP TABLE IF EXISTS ads_user_contribution_pareto;
CREATE TABLE ads_user_contribution_pareto AS
SELECT
    user_id,
    total_spent,
    ROW_NUMBER() OVER (ORDER BY total_spent DESC) AS spending_rank,

    SUM(total_spent) OVER (
        ORDER BY total_spent DESC
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cum_spent,

    SUM(total_spent) OVER () AS total_platform_spent,
    COUNT(*) OVER () AS total_users,

    ROUND(
        SUM(total_spent) OVER (
            ORDER BY total_spent DESC
            RANGE UNBOUNDED PRECEDING
        ) / SUM(total_spent) OVER (),
        4
    ) AS cum_revenue_ratio,

    ROUND(
        ROW_NUMBER() OVER (ORDER BY total_spent DESC) / COUNT(*) OVER (),
        4
    ) AS cum_user_ratio

FROM dws_user_summary;

-- 州级用户价值分析表
DROP TABLE IF EXISTS ads_state_user_analysis;
CREATE TABLE ads_state_user_analysis AS
SELECT
    u.customer_state,
    d.state_name,

    COUNT(*) AS user_cnt,
    ROUND(SUM(u.total_spent), 2) AS total_spent,
    ROUND(AVG(u.total_spent), 2) AS avg_user_spent,
    ROUND(AVG(u.order_cnt), 2) AS avg_order_cnt,
    ROUND(AVG(u.avg_order_value), 2) AS avg_order_value,
    ROUND(AVG(u.recency_days), 2) AS avg_recency_days,

    SUM(CASE WHEN s.user_type = 'High Value' THEN 1 ELSE 0 END) AS high_value_user_cnt,
    ROUND(SUM(CASE WHEN s.user_type = 'High Value' THEN 1 ELSE 0 END) / COUNT(*), 4) AS high_value_user_ratio,

    SUM(CASE WHEN s.user_type = 'Churn Risk' THEN 1 ELSE 0 END) AS churn_risk_user_cnt,
    ROUND(SUM(CASE WHEN s.user_type = 'Churn Risk' THEN 1 ELSE 0 END) / COUNT(*), 4) AS churn_risk_user_ratio

FROM ads_user_segment s
LEFT JOIN dws_user_summary u
    ON s.user_id = u.user_id
LEFT JOIN dwd_dim_brazil_state d
    ON u.customer_state = d.customer_state
GROUP BY u.customer_state, d.state_name;

-- 州级用户分层结构表
DROP TABLE IF EXISTS ads_state_user_segment;
CREATE TABLE ads_state_user_segment AS
SELECT
    u.customer_state,
    s.user_type,
    COUNT(*) AS user_cnt,
    ROUND(SUM(u.total_spent), 2) AS total_spent,
    ROUND(AVG(u.total_spent), 2) AS avg_user_spent,
    ROUND(AVG(u.order_cnt), 2) AS avg_order_cnt,
    ROUND(AVG(u.avg_order_value), 2) AS avg_order_value,
    ROUND(AVG(u.recency_days), 2) AS avg_recency_days
FROM ads_user_segment s
LEFT JOIN dws_user_summary u
    ON s.user_id = u.user_id
GROUP BY u.customer_state, s.user_type;


-- 按月统计各用户类型活跃用户数和总消费
DROP TABLE IF EXISTS ads_user_time_trend;
CREATE TABLE ads_user_time_trend AS
SELECT
    o.order_month,
    s.user_type,
    COUNT(DISTINCT o.user_id) AS active_users,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(SUM(o.total_payment), 2) AS total_spent,
    ROUND(SUM(o.total_payment)/COUNT(DISTINCT o.order_id),2) AS avg_order_value -- 月平均客单价
FROM dws_order_wide o
LEFT JOIN ads_user_segment s
    ON o.user_id = s.user_id
GROUP BY o.order_month, s.user_type
ORDER BY o.order_month, s.user_type;

-- =========================================================
-- 四、配送 / 履约体验分析 ADS
-- =========================================================

-- 配送分析明细表
drop table if exists ads_delivery_order_detail;
create table ads_delivery_order_detail as
select
    order_id,

    order_purchase_timestamp,
    order_date,
    order_year,
    date_format(order_purchase_timestamp, '%Y-%m') as order_year_month,
    order_weekday,

    customer_state,
    avg_review_score,

    delivery_days,
    ship_prep_days,
    shipping_days,
    estimated_delivery_days,
    is_delayed,
    case
        when is_delayed=1 then delivery_days-estimated_delivery_days
    end as delay_days,
    ship_delayed,
    is_delivered,

    CASE
        WHEN is_delivered = 0 THEN 'undelivered'
        WHEN delivery_days between 0 and 10 THEN '0-10 Days'
        WHEN delivery_days between 10 and 20 THEN '10-20 Days'
        WHEN delivery_days between 20 and 30 THEN '20-30 Days'
        ELSE '30+ Days'
    END AS delivery_speed_bucket,

    -- 物流配送时效分段
    CASE
        WHEN shipping_days <0 or shipping_days is null then 'unknown'
        when shipping_days between 0 and 5 then '0-5 Days'
        when shipping_days between 5 and 10 then '5-10 Days'
        when shipping_days between 10 and 20 then '10-20 Days'
        else '20+ Days'
    END AS shipping_bucket

from dws_order_wide;


-- 12. 周内配送表现
DROP TABLE IF EXISTS ads_delivery_performance;
CREATE TABLE ads_delivery_performance AS
SELECT
    order_weekday,
    COUNT(*) AS order_cnt,
    ROUND(AVG(delivery_days), 2) AS avg_delivery_days,
    ROUND(AVG(is_delayed), 4) AS delayed_rate
FROM dws_order_wide
WHERE delivery_days IS NOT NULL
GROUP BY order_weekday;


-- 13. 延迟 vs 用户评分
DROP TABLE IF EXISTS ads_delay_vs_review;
CREATE TABLE ads_delay_vs_review AS
SELECT
    is_delayed,
    ROUND(AVG(avg_review_score), 2) AS avg_review_score
FROM dws_order_wide
WHERE avg_review_score IS NOT NULL
GROUP BY is_delayed;


-- 14. 区域履约表现
DROP TABLE IF EXISTS ads_delivery_by_region;
CREATE TABLE ads_delivery_by_region AS
SELECT
    customer_state,
    COUNT(*) AS order_cnt,
    round(sum(shipping_delayed)/count(*), 4) as shipping_delayed_rate,
    round(sum(ship_delayed)/count(*), 4) as ship_delayed_ratio,
    ROUND(AVG(delivery_days), 2) AS avg_delivery_days,
    ROUND(AVG(is_delayed), 4) AS delayed_rate
FROM dws_order_wide
WHERE delivery_days IS NOT NULL
GROUP BY customer_state;


-- 15. 品类履约表现
DROP TABLE IF EXISTS ads_delivery_by_category;
CREATE TABLE ads_delivery_by_category AS
SELECT
    product_category,
    product_category_name_english,
    order_cnt,
    avg_delivery_days,
    delayed_rate,
    avg_review_score
FROM ads_category_sales;


-- =========================================================
-- 五、商品质量分析 ADS
-- =========================================================

-- 16. 品类质量表现
DROP TABLE IF EXISTS ads_product_performance;
CREATE TABLE ads_product_performance AS
SELECT
    product_category,
    product_category_name_english,
    total_sales,
    item_cnt,
    avg_review_score,
    avg_delivery_days,
    delayed_rate
FROM ads_category_sales;


-- 17. 高评分低销量商品（商品级）
DROP TABLE IF EXISTS ads_high_rating_low_sales;
CREATE TABLE ads_high_rating_low_sales AS
SELECT
    product_id,
    product_category,
    total_sales,
    avg_review_score,
    avg_delivery_days
FROM dws_product_summary
WHERE avg_review_score >= 4.5
  AND total_sales < (
      SELECT AVG(total_sales) FROM dws_product_summary
  );


-- 18. 高销量低评分品类
DROP TABLE IF EXISTS ads_high_sales_low_rating_category;
CREATE TABLE ads_high_sales_low_rating_category AS
SELECT
    product_category,
    product_category_name_english,
    total_sales,
    avg_review_score,
    delayed_rate,
    avg_delivery_days
FROM ads_category_sales
WHERE total_sales >= (
        SELECT AVG(total_sales) FROM ads_category_sales
      )
  AND avg_review_score < (
        SELECT AVG(avg_review_score) FROM ads_category_sales
      );


-- 19. 高评分低销量品类
DROP TABLE IF EXISTS ads_high_rating_low_sales_category;
CREATE TABLE ads_high_rating_low_sales_category AS
SELECT
    product_category,
    product_category_name_english,
    total_sales,
    avg_review_score,
    delayed_rate,
    avg_delivery_days
FROM ads_category_sales
WHERE avg_review_score >= (
        SELECT AVG(avg_review_score) FROM ads_category_sales
      )
  AND total_sales < (
        SELECT AVG(total_sales) FROM ads_category_sales
      );