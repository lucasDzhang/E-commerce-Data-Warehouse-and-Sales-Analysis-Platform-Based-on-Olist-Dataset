use olist_db;

# 销售分析
select
    *
from ads_sales_overview
order by order_date;

select
    date_format(order_date, '%Y-%m') as 'year_month',
    round(sum(total_sales), 2) as total_sales,
    sum(order_cnt) as total_orders,
    round(sum(total_sales) / sum(order_cnt), 2) as avg_order_value,
    round(avg(delayed_rate), 4) as avg_delayed_rate,
    round(avg(avg_delivery_days), 2) as avg_delivery_days
from ads_sales_overview
group by date_format(order_date, '%Y-%m')
order by 'year_month';

select
    *
from ads_sales_by_region
order by total_sales desc;

select
    customer_state,
    total_sales,
    order_cnt,
    avg_order_value,
    sales_rank,
    rank() over (order by avg_order_value desc) as avg_order_value_rank
from ads_sales_by_region;

# 品类分析
select * from ads_category_sales order by total_sales desc;

select
    sum(case when sales_rank <= 5 then sales_ratio else 0 end) as top5_sales_ratio,
    sum(case when sales_rank <= 10 then sales_ratio else 0 end) as top10_sales_ratio,
    sum(case when sales_rank <= 20 then sales_ratio else 0 end) as top20_sales_ratio
from ads_category_sales;

select
    category_type,
    count(*) as category_cnt
from ads_category_quadrant
group by category_type
order by category_cnt desc;

select *
from ads_category_quadrant_detail
order by category_type, total_sales desc;

select
    product_category_name_english,
    total_sales,
    round(total_sales / sum(total_sales) over(), 4) as sales_ratio,
    round(
        sum(total_sales) over(order by total_sales desc rows between unbounded preceding and current row)
        / sum(total_sales) over(), 4
    ) as cum_sales_ratio
from ads_category_sales
order by total_sales desc;