use olist_db;

-- ================================
-- 1. 订单级宽表
-- ================================
drop table if exists dws_order_wide;
create table dws_order_wide as
select
    dfo.order_id,
    dfo.customer_id,
    dfo.customer_unique_id as user_id,

    dfo.order_status,
    dfo.order_purchase_timestamp,
    dfo.order_date,
    dfo.order_year,
    dfo.order_month,
    dfo.order_day,
    dfo.order_week,
    dfo.order_quarter,
    dfo.order_hour,
    dfo.order_weekday,
    dfo.is_weekend,

    dfo.is_delivered,
    dfo.delivery_days,
    dfo.ship_prep_days,
    case
        when dfo.shipping_limit_date is not null
        then datediff(dfo.shipping_limit_date, dfo.order_purchase_timestamp)
    end as estimated_prep_days,
    dfo.shipping_days,
    case
        when dfo.order_estimated_delivery_date is not null
        then datediff(dfo.order_estimated_delivery_date, dfo.order_purchase_timestamp)
    end as estimated_delivery_days,
    dfo.ship_delayed,
    dfo.is_delayed,
    dfo.estimated_shipping_days,
    if(dfo.shipping_days>dfo.estimated_shipping_days,1,0) as shipping_delayed,

    ddc.customer_state,
    ddc.customer_city,

    dfps.total_payment,
    dfps.payment_cnt,
    dfps.max_installments,
    dfps.is_installment,

    oi.total_product_amount,
    oi.total_freight,
    oi.item_count,
    oi.product_count,
    oi.avg_item_price,

    rv.avg_review_score,
    rv.review_count,
    rv.has_review,
    rv.has_comment,

    pd.main_payment_type

from dwd_fact_orders dfo

left join dwd_dim_customers ddc
    on dfo.customer_id = ddc.customer_id

left join dwd_fact_payments_summary dfps
    on dfo.order_id = dfps.order_id

left join (
    select
        dfoi.order_id,
        sum(dfoi.price) as total_product_amount,
        sum(dfoi.freight_value) as total_freight,
        count(dfoi.order_item_id) as item_count,
        count(distinct dfoi.product_id) as product_count,
        round(avg(dfoi.price), 2) as avg_item_price
    from dwd_fact_order_items dfoi
    group by dfoi.order_id
) oi
    on dfo.order_id = oi.order_id

left join (
    select
        dfr.order_id,
        round(avg(dfr.review_score), 2) as avg_review_score,
        count(dfr.review_id) as review_count,
        max(1) as has_review,
        max(dfr.has_comment) as has_comment
    from dwd_fact_reviews dfr
    group by dfr.order_id
) rv
    on dfo.order_id = rv.order_id

left join (
    select
        order_id,
        max(case when payment_sequential = 1 then payment_type end) as main_payment_type
    from dwd_fact_payments_detail
    group by order_id
) pd
    on dfo.order_id = pd.order_id;

-- ================================
-- 2. 用户汇总表
-- ================================
drop table if exists dws_user_summary;
create table dws_user_summary as
select
    o.user_id,

    loc.customer_state,
    loc.customer_city,

    count(distinct o.order_id) as order_cnt,
    round(sum(o.total_payment), 2) as total_spent,
    round(avg(o.total_payment), 2) as avg_order_value,
    round(max(o.total_payment), 2) as max_order_value,

    round(
        count(distinct o.order_id) * 1.0 /
        nullif(datediff(max(o.order_purchase_timestamp), min(o.order_purchase_timestamp)) + 1, 0),
        4
    ) as purchase_frequency,

    prod.distinct_product_cnt as product_diversity,
    prod.category_cnt as category_diversity,

    min(o.order_purchase_timestamp) as first_order_time,
    max(o.order_purchase_timestamp) as last_order_time,
    datediff(current_date, max(o.order_purchase_timestamp)) as recency_days,

    sum(coalesce(o.review_count, 0)) as review_cnt,
    round(
        sum(coalesce(o.avg_review_score * o.review_count, 0)) /
        nullif(sum(coalesce(o.review_count, 0)), 0),
        2
    ) as avg_review_score,

    round(avg(case when o.is_delivered = 1 then o.delivery_days end), 2) as avg_delivery_days,
    round(avg(case when o.is_delivered = 1 then o.is_delayed end), 2) as delayed_rate

from dws_order_wide o

left join (
    select
        dfo.customer_unique_id as user_id,
        count(distinct dfoi.product_id) as distinct_product_cnt,
        count(distinct ddp.product_category_name) as category_cnt
    from dwd_fact_orders dfo
    left join dwd_fact_order_items dfoi
        on dfo.order_id = dfoi.order_id
    left join dwd_dim_products ddp
        on dfoi.product_id = ddp.product_id
    group by dfo.customer_unique_id
) prod
    on o.user_id = prod.user_id

left join (
    select
        customer_unique_id as user_id,
        max(customer_state) as customer_state,
        max(customer_city) as customer_city
    from dwd_dim_customers
    group by customer_unique_id
) loc
    on o.user_id = loc.user_id

group by
    o.user_id,
    loc.customer_state,
    loc.customer_city,
    prod.distinct_product_cnt,
    prod.category_cnt;

-- ================================
-- 3. 商品汇总表
-- ================================
drop table if exists dws_product_summary;
create table dws_product_summary as
select
    dp.product_id,
    dp.product_category_name as product_category,
    dp.product_category_name_english,
    dp.product_weight_kg as product_weight,

    count(distinct dfoi.order_id) as total_orders,
    count(dfoi.order_item_id) as total_quantity,

    round(sum(dfoi.price), 2) as total_product_amount,
    round(sum(dfoi.freight_value), 2) as total_freight,
    round(sum(dfoi.total_price), 2) as total_sales,

    round(avg(dfoi.price), 2) as avg_price,
    round(max(dfoi.price), 2) as max_price,
    round(min(dfoi.price), 2) as min_price,

    count(dfr.review_id) as review_count,
    round(avg(dfr.review_score), 2) as avg_review_score,

    round(avg(case when dfo.is_delivered = 1 then dfo.delivery_days end), 2) as avg_delivery_days,
    round(avg(case when dfo.is_delivered = 1 then dfo.is_delayed end), 2) as delayed_rate

from dwd_dim_products dp

left join dwd_fact_order_items dfoi
    on dp.product_id = dfoi.product_id

left join dwd_fact_orders dfo
    on dfoi.order_id = dfo.order_id

left join dwd_fact_reviews dfr
    on dfo.order_id = dfr.order_id

group by
    dp.product_id,
    dp.product_category_name,
    dp.product_category_name_english,
    dp.product_weight_kg;

-- ================================
-- 4. 品类汇总表
-- ================================
drop table if exists dws_category_summary;
create table dws_category_summary as
select
    dp.product_category_name as product_category,
    dp.product_category_name_english,

    count(distinct dfoi.order_id) as order_cnt,
    count(dfoi.order_item_id) as item_cnt,

    round(sum(dfoi.price), 2) as total_product_amount,
    round(sum(dfoi.freight_value), 2) as total_freight,
    round(sum(dfoi.total_price), 2) as total_sales,

    round(sum(dfoi.total_price) / nullif(count(distinct dfoi.order_id), 0), 2) as avg_order_value,
    round(avg(dfoi.price), 2) as avg_item_price,

    count(dfr.review_id) as review_count,
    round(avg(dfr.review_score), 2) as avg_review_score,

    round(avg(case when dfo.is_delivered = 1 then dfo.delivery_days end), 2) as avg_delivery_days,
    round(avg(case when dfo.is_delivered = 1 then dfo.is_delayed end), 2) as delayed_rate

from dwd_dim_products dp

left join dwd_fact_order_items dfoi
    on dp.product_id = dfoi.product_id

left join dwd_fact_orders dfo
    on dfoi.order_id = dfo.order_id

left join dwd_fact_reviews dfr
    on dfo.order_id = dfr.order_id

group by
    dp.product_category_name,
    dp.product_category_name_english;

-- ================================
-- 5. 日销售汇总表
-- ================================
drop table if exists dws_sales_by_day;
create table dws_sales_by_day as
select
    order_date,

    count(distinct order_id) as order_cnt,
    count(distinct user_id) as user_cnt,

    round(sum(total_payment), 2) as total_sales,
    round(avg(total_payment), 2) as avg_order_value,

    sum(if(is_delayed = 1, 1, 0)) as delayed_order_cnt,
    round(avg(case when is_delayed is not null then is_delayed end), 2) as delayed_rate,

    round(avg(case when is_delivered = 1 then delivery_days end), 2) as avg_delivery_days

from dws_order_wide
group by order_date;

-- ================================
-- 6. 州级销售汇总表
-- ================================
drop table if exists dws_sales_by_state;
create table dws_sales_by_state as
select
    customer_state,

    count(distinct order_id) as order_cnt,
    count(distinct user_id) as user_cnt,

    round(sum(total_payment), 2) as total_sales,
    round(sum(total_payment) / nullif(count(distinct order_id), 0), 2) as avg_order_value,

    sum(case when is_delayed = 1 then 1 else 0 end) as delayed_order_cnt,
    round(avg(case when is_delayed is not null then is_delayed end), 2) as delayed_rate,

    round(avg(case when is_delivered = 1 then delivery_days end), 2) as avg_delivery_days

from dws_order_wide
group by customer_state;

# 规范写法，先建表再插入数据
/*
 create table table_name(
    indicator1 data_type1,
    indicator2 data_type2,
    ...
 );

 insert into table_name
 select ...
 */