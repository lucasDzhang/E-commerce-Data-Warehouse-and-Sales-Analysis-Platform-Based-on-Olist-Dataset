use olist_db;

-- ================================
-- 1. 商品维度表
-- ================================
drop table if exists dwd_dim_products;
create table dwd_dim_products as
select
    p.product_id,
    p.product_category_name,
    t.product_category_name_english,
    round(p.product_weight_g / 1000, 3) as product_weight_kg
from ods_olist_products p
left join ods_product_category_name_translation t
    on p.product_category_name = t.product_category_name;


-- ================================
-- 2. 用户维度表
-- ================================
drop table if exists dwd_dim_customers;
create table dwd_dim_customers as
select
    customer_id,
    customer_unique_id,
    upper(trim(customer_city)) as customer_city,
    upper(trim(customer_state)) as customer_state
from ods_olist_customers;


-- ================================
-- 3. 商家维度表
-- ================================
drop table if exists dwd_dim_sellers;
create table dwd_dim_sellers as
select
    seller_id,
    upper(trim(seller_city)) as seller_city,
    upper(trim(seller_state)) as seller_state
from ods_olist_sellers;


-- ================================
-- 4. 订单事实表（核心主事实表）
-- ================================
drop table if exists dwd_fact_orders;
create table dwd_fact_orders as
select
    o.order_id,
    o.customer_id,
    c.customer_unique_id,

    o.order_status,
    o.order_purchase_timestamp,
    o.order_approved_at,
    temp.shipping_limit_date,
    o.order_delivered_carrier_date,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,

    -- 日期拆解
    date(o.order_purchase_timestamp) as order_date,
    year(o.order_purchase_timestamp) as order_year,
    month(o.order_purchase_timestamp) as order_month,
    day(o.order_purchase_timestamp) as order_day,
    week(o.order_purchase_timestamp) as order_week,
    quarter(o.order_purchase_timestamp) as order_quarter,
    hour(o.order_purchase_timestamp) as order_hour,
    weekday(o.order_purchase_timestamp) as order_weekday,

    if(dayofweek(o.order_purchase_timestamp) in (1, 7), 1, 0) as is_weekend,

    -- 订单完成标识
    if(o.order_status = 'delivered', 1, 0) as is_delivered,

    -- 履约总时长：下单 -> 客户收货
    case
        when o.order_status = 'delivered'
         and o.order_delivered_customer_date is not null
        then datediff(o.order_delivered_customer_date, o.order_purchase_timestamp)
    end as delivery_days,

    -- 是否按时发货（仅对已发货订单定义）
    case
        when o.order_delivered_carrier_date is not null
            and o.order_delivered_carrier_date>temp.shipping_limit_date then 1
        when o.order_delivered_carrier_date is not null
            and o.order_delivered_carrier_date<=temp.shipping_limit_date then 0
    end as ship_delayed,

    -- 平台/商家处理时长：下单 -> 承运商接单
    case
        when o.order_delivered_carrier_date is not null
        then datediff(o.order_delivered_carrier_date, o.order_purchase_timestamp)
    end as ship_prep_days,

    -- 预计配送时间长
    case
        when temp.shipping_limit_date is not null
            and o.order_estimated_delivery_date is not null
        then o.order_estimated_delivery_date - temp.shipping_limit_date
    end as estimated_shipping_days,

    -- 物流运输时长：承运商接单 -> 客户收货
    case
        when o.order_delivered_carrier_date is not null
         and o.order_delivered_customer_date is not null
        then datediff(o.order_delivered_customer_date, o.order_delivered_carrier_date)
    end as shipping_days,

    -- 是否延迟（仅对已送达订单定义）
    case
        when o.order_status = 'delivered'
         and o.order_delivered_customer_date > o.order_estimated_delivery_date then 1
        when o.order_status = 'delivered'
         and o.order_delivered_customer_date <= o.order_estimated_delivery_date then 0
    end as is_delayed

from ods_olist_orders o
left join ods_olist_customers c
    on o.customer_id = c.customer_id
left join(
    select
        order_id,
        shipping_limit_date
    from ods_olist_order_items
    group by order_id, shipping_limit_date
) temp on temp.order_id=o.order_id;


-- ================================
-- 5. 订单明细事实表（订单项级）
-- ================================
drop table if exists dwd_fact_order_items;
create table dwd_fact_order_items as
select
    order_id,
    order_item_id,
    product_id,
    seller_id,

    price,
    freight_value,
    (price + freight_value) as total_price,

    shipping_limit_date
from ods_olist_order_items;


-- ================================
-- 6. 支付明细事实表
-- ================================
drop table if exists dwd_fact_payments_detail;
create table dwd_fact_payments_detail as
select
    order_id,
    payment_sequential,
    payment_type,
    payment_installments,
    payment_value
from ods_olist_order_payments;


-- ================================
-- 7. 支付汇总事实表（订单级真实支付）
-- ================================
drop table if exists dwd_fact_payments_summary;
create table dwd_fact_payments_summary as
select
    order_id,
    sum(payment_value) as total_payment,
    count(*) as payment_cnt,
    max(payment_installments) as max_installments,
    case
        when max(payment_installments) > 1 then 1
        else 0
    end as is_installment
from ods_olist_order_payments
group by order_id;


-- ================================
-- 8. 评论事实表
-- ================================
drop table if exists dwd_fact_reviews;
create table dwd_fact_reviews as
select
    review_id,
    order_id,
    review_score,
    review_comment_message,
    date(review_creation_date) as review_creation_date,
    review_answer_timestamp,

    if( review_comment_message is not null
         and trim(review_comment_message) <> '', 1,0) as has_comment

from ods_olist_order_reviews;

-- 州名称缩写映射

drop table if exists dwd_dim_brazil_state;
create table dwd_dim_brazil_state (
    customer_state varchar(2),
    state_name varchar(50)
);

insert into dwd_dim_brazil_state values
('AC','Acre'),
('AL','Alagoas'),
('AP','Amapa'),
('AM','Amazonas'),
('BA','Bahia'),
('CE','Ceara'),
('DF','Distrito Federal'),
('ES','Espirito Santo'),
('GO','Goias'),
('MA','Maranhao'),
('MT','Mato Grosso'),
('MS','Mato Grosso do Sul'),
('MG','Minas Gerais'),
('PA','Para'),
('PB','Paraiba'),
('PR','Parana'),
('PE','Pernambuco'),
('PI','Piaui'),
('RJ','Rio de Janeiro'),
('RN','Rio Grande do Norte'),
('RS','Rio Grande do Sul'),
('RO','Rondonia'),
('RR','Roraima'),
('SC','Santa Catarina'),
('SP','Sao Paulo'),
('SE','Sergipe'),
('TO','Tocantins');