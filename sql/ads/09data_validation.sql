# 1）主键/粒度唯一性
# 2）核心指标总和是否和上游一致
# 3）关键比率是否在合理范围
# 4）关键数值是否合理
# 5）派生指标逻辑是否正确
# 6）专题表筛选逻辑是否合理

use olist_db;

select order_date, count(*)
from ads_sales_overview
group by order_date having count(*)>1;

select * from ads_sales_overview where delayed_rate<0 or delayed_rate>1;

select * from ads_sales_overview where avg_order_value<0;
