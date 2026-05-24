#数据干净，主外键候选无null值，业务逻辑合理
#字段profiling中，customer, order, product, seller, translation id均唯一，
# 但是customer中有多个id同属一人， reviews,orders,products均有NUll值(非主外键)

use olist_db;
#ods_olist_order_items

# 查重
with temp as(
select
    *,
    count(*) over (partition by order_id, order_item_id, product_id, seller_id, shipping_limit_date,
        price, freight_value) as repeat_count
from ods_olist_order_items)
select * from temp
where repeat_count > 1; # 无返回：无完全重复行

# 如果有重复行 row_number() over(partition by 主键 order by 更新时间 desc)去重
# 字段profiling：该表无null值
# 主键候选 识别“字段类型”

    # order_id, order_item_id

select count(distinct product_id, order_item_id) as distinct_group
from ods_olist_order_items;#结合字段profiling，总row=112560，不唯一

select
    product_id, order_item_id,
    count(*) as repeat_count
from ods_olist_order_items
group by product_id, order_item_id
having count(*)>1; # 组合重复 （反例验证）

    # order_id, order_item_id

select
    order_id, order_item_id, #PK candidate
    count(*) as repeat_count
from ods_olist_order_items
group by order_id, order_item_id
having count(*)>1; # 组合唯一且能代整个表每一行， 实体升级为（order_id, order_item_id）

# 检验函数依赖，正反向关系判定
    # (order_id, order_item_id) vs product_id
select count(*) as violation_count
from(
    select
        order_id, order_item_id
    from ods_olist_order_items
    group by order_id, order_item_id
    having count(distinct product_id) > 1
    ) t;# order_id, order_item_id->product_id yes
select count(*) as violation_count
from(
    select
        product_id
    from ods_olist_order_items
    group by product_id
    having count(distinct order_id, order_item_id) > 1
    ) t;# product_id->order_id, order_item_id no
#(order_id, order_item_id) vs product_id = n : 1 = order_items vs product

    # (order_id, order_item_id) vs seller_id
select count(*) as violation_count
from(
    select
        order_id, order_item_id
    from ods_olist_order_items
    group by order_id, order_item_id
    having count(distinct seller_id) > 1
    ) t;# order_id, order_item_id->seller_id yes
select count(*) as violation_count
from(
    select
        seller_id
    from ods_olist_order_items
    group by seller_id
    having count(distinct order_id, order_item_id) > 1
    ) t;# seller_id->order_id, order_item_id no
#(order_id, order_item_id) vs seller_id = n : 1 = order_items vs seller


# ods_olist_order_payments
with temp as(
    select
        *,
        count(*) over (partition by order_id, payment_value, payment_installments,
            payment_sequential, payment_type) as repeat_count
    from ods_olist_order_payments
)
select * from temp
where repeat_count>1; # 无重复行

select
    count(*) as total_rows,
    count(distinct order_id, payment_sequential)
from ods_olist_order_payments; # 唯一性检验成功，

select order_id, payment_sequential
from ods_olist_order_payments
group by order_id, payment_sequential
having count(*)>1; # 反例检验成功  PK_candidate


# ods_olist_order_reviews

with temp as(
    select
        *,
        count(*) over (partition by order_id, review_id, review_score,
            review_comment_message, review_comment_title, review_creation_date,
            review_answer_timestamp) as repeat_count
    from ods_olist_order_reviews
)
select * from temp
where repeat_count>1; # 无重复行


select
    count(*) as total_row,
    count(distinct order_id),
    count(distinct review_id),
    count(distinct order_id, review_id)
from ods_olist_order_reviews; # 唯一性检验成功

select order_id, review_id
from ods_olist_order_reviews
group by order_id, review_id
having count(*)>1; # 反例检测成功，PK_candidate

# ods_olist_geolocation

with temp as (
    select
        *,
        count(*) over (partition by geolocation_zip_code_prefix, geolocation_lat,
        geolocation_lng, geolocation_state, geolocation_city) as repeat_count
    from ods_olist_geolocation
)
select * from temp
where repeat_count>1; # 数据有重复

rename table ods_olist_geolocation to ods_olist_geolocation_bk;
create table ods_olist_geolocation as
with geolocation_with_rn as(
    select
        *,
        row_number() over (
            partition by geolocation_zip_code_prefix, geolocation_lat,
        geolocation_lng, geolocation_state, geolocation_city
            order by (select 1)
            ) as rn
    from ods_olist_geolocation_bk
)
select
    geolocation_zip_code_prefix, geolocation_lat,
        geolocation_lng, geolocation_state, geolocation_city
from geolocation_with_rn
where rn=1;

select count(*) from ods_olist_geolocation;

select
    count(*),
    count(distinct geolocation_zip_code_prefix),
    count(distinct geolocation_state, geolocation_city),
    count(distinct geolocation_lat, geolocation_lng),
    count(distinct geolocation_lat, geolocation_zip_code_prefix, geolocation_lng)
from ods_olist_geolocation;

with temp as (
    select
        *,
        count(*) over (partition by geolocation_lat,
        geolocation_lng) as repeat_count
    from ods_olist_geolocation
)
select * from temp
where repeat_count>1;

/*
 1. 主键探查
    唯一性检查
    重复数据识别
    候选主键确定
2. 关系探查
    外键关联完整性
    表间关系合理性
    孤立数据检测
3. 数据异常探查
    值域异常
    时间逻辑异常
    枚举值合法性
4. 数据分布探查
    长尾分布检测
    数据倾斜分析
    时间连续性检查
5. 数据漂移检测
    不同时间段数据分布变化
    指标趋势稳定性
 */

 /*
  探查报告输出
内容包括：
    主键候选方案
    数据异常类型
    数据质量问题
    字段问题总结
  */