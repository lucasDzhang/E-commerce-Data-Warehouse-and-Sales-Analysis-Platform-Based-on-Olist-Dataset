

# 数据质量控制
use olist_db;
## 主键唯一性
select customer_id, count(*)
from dwd_dim_customers
group by customer_id
having  count(*)>1;

select product_id,count(*)
from dwd_dim_products
group by product_id
having count(*)>1;
## 外键一致性
select count(*)
from dwd_fact_order_items oi
left join dwd_fact_orders o
on oi.order_id = o.order_id
where o.order_id is null;

select count(*)
from dwd_fact_order_items oi
left join dwd_dim_products p
on p.product_id = oi.product_id
where p.product_id is null;

select count(*)
from dwd_fact_order_items oi
left join olist_db.dwd_dim_sellers dds on oi.seller_id = dds.seller_id
where dds.seller_id is null;

select count(*)
from dwd_fact_orders o
left join olist_db.dwd_dim_customers ddc on o.customer_id = ddc.customer_id
where ddc.customer_id is null;

select count(*)
from dwd_fact_payments_detail pd
left join olist_db.dwd_fact_orders dfo on pd.order_id = dfo.order_id
where dfo.order_id is null;

select count(*)
from dwd_fact_reviews
left join olist_db.dwd_fact_orders dfo on dwd_fact_reviews.order_id = dfo.order_id
where dfo.order_id is null;
## 数值合理性(已检验在字段型profiling)

## 时间逻辑
select
    sum(if(order_delivered_customer_date<order_purchase_timestamp, 1,0)) as error
from dwd_fact_orders;


select count(*) as total,
       count(distinct review_id),
       count(distinct order_id),
       count(distinct review_id, order_id)
from dwd_fact_reviews;

with temp as (
select *,
       count(*) over (partition by review_id) as repeat_number
from dwd_fact_reviews)
select * from temp where repeat_number>1;

with temp as (
select *,
       count(*) over (partition by order_id) as repeat_number
from dwd_fact_reviews)
select * from temp where repeat_number>1;

with temp as (
    select
        *,
        count(*) over (partition by review_id) as repeat_number
    from dwd_fact_reviews
),
-- 第二步：关联订单，标记不合理数据 & 组内排序
temp2 as (
    select
        temp.*,
        dfo.order_delivered_customer_date,
        -- 核心：按【订单送达时间】排序，保留最合理的一条
        row_number() over (
            partition by temp.review_id
            order by dfo.order_delivered_customer_date desc
        ) as rn
    from temp
    -- 必须用 INNER JOIN，因为你要对比时间，没有订单就无法判断
    join dwd_fact_orders dfo
        on temp.order_id = dfo.order_id
    -- 只看重复的评价
    where temp.repeat_number > 1
)
-- 最终结果：只保留【时间合理】+【组内第一条】
select *
from temp2
where review_creation_date > order_delivered_customer_date
and rn = 1;

with temp as (
    select
        review_id,
        order_id,
        review_creation_date,
        count(*) over (partition by review_id) as repeat_number
    from dwd_fact_reviews
)
select
    temp.review_id,
    temp.order_id,
    temp.repeat_number,
    temp.review_creation_date,
    dfo.order_delivered_customer_date,
    -- 标记是否时间合理
    case
        when temp.review_creation_date > dfo.order_delivered_customer_date
        then '✅ 时间正常'
        else '❌ 时间异常（评价早于订单送达）'
    end as time_status
from temp
join dwd_fact_orders dfo
    on temp.order_id = dfo.order_id
where temp.repeat_number > 1
order by temp.review_id, temp.order_id;

-- 创建去重干净表：1 个 review_id 只保留 1 个正确 order_id
drop table if exists dwd_fact_reviews_dedup;

create table dwd_fact_reviews_dedup as
with order_review as (
    select
        r.review_id,
        r.order_id,
        r.review_score,
        r.review_comment_message,
        r.review_creation_date,
        r.review_answer_timestamp,
        r.has_comment,

        o.order_status,
        o.order_delivered_customer_date,

        row_number() over (
            partition by r.review_id
            order by
                -- 1. 优先保留已送达订单
                case when o.order_delivered_customer_date is not null then 0 else 1 end,
                -- 2. 优先保留送达时间更晚的订单（更可能是真实关联）
                o.order_delivered_customer_date desc,
                -- 3. 最后按 order_id 稳定排序兜底
                r.order_id
        ) as rn
    from dwd_fact_reviews r
    left join dwd_fact_orders o
        on r.order_id = o.order_id
)

select
    review_id,
    order_id,
    review_score,
    review_comment_message,
    review_creation_date,
    review_answer_timestamp,
    has_comment
from order_review
where rn = 1
  and order_delivered_customer_date is not null;


-- ================================
-- 用去重表替换原评论事实表
-- ================================
drop table if exists dwd_fact_reviews_old;
rename table dwd_fact_reviews to dwd_fact_reviews_old;
rename table dwd_fact_reviews_dedup to dwd_fact_reviews;

select
    sum(
        case when
            -- 规则：只要两个时间都不为空，就必须满足前 ≤ 后
            -- 下单 vs 审核
            (order_purchase_timestamp is not null and order_approved_at is not null
             and order_purchase_timestamp > order_approved_at)
            -- 审核 vs 发货
            or (order_approved_at is not null and order_delivered_carrier_date is not null
             and order_approved_at > order_delivered_carrier_date)
            -- 发货 vs 签收
            or (order_delivered_carrier_date is not null and order_delivered_customer_date is not null
             and order_delivered_carrier_date > order_delivered_customer_date)
        then 1
        else 0
        end
    ) as abnormal_order_count,
    count(*) as total_order_count
from dwd_fact_orders;

alter table dwd_fact_orders
    add column pre_abnormal int,
    add column ship_abnormal int;

update dwd_fact_orders
set
    pre_abnormal = case
        when order_purchase_timestamp is not null
                 and order_delivered_carrier_date is not null
                 and order_purchase_timestamp > order_delivered_carrier_date
        then 1 else 0 end,
    ship_abnormal = case
        when order_delivered_carrier_date is not null
                 and order_delivered_customer_date is not null
                 and order_delivered_carrier_date > order_delivered_customer_date
        then 1 else 0 end;


/*
1. 数据清洗
字段标准化：
    时间格式统一、数据类型转换、字段命名规范化
空值处理策略：
    类型	处理方式
    关键字段	删除
    非关键字段	置空
    分类字段	填默认值
去重策略：
    场景	方法
    完全重复	去重
    主键冲突	排序保留
    业务冲突	规则过滤
数据标准化：
    地理信息统一
    单位统一
    编码统一
业务规则清洗：
    非法值过滤
    异常记录剔除
    逻辑错误修复
2. 数据质量校验
    主键唯一性
    外键完整性
    空值控制
    数据量对齐
 */