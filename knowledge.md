# 数据仓库完整建仓流程（从原始数据到ADS）

---

# 一、整体架构

```text
原始数据（CSV / API / DB）
        ↓
ODS（原始层）
        ↓
DWD（明细层 / 星型模型）
        ↓
DWS（汇总层）
        ↓
ADS（应用层）
```

---

# 二、Step 0：原始数据接入

## 目标

将数据从外部系统导入数据库，作为最原始的数据存储。

## 操作

* 创建数据库
* 导入CSV/数据库数据

```sql
CREATE DATABASE olist_db;
```

导入为：

```text
ods_olist_orders
ods_olist_order_items
...
```

## 注意

* 不修改数据
* 不做清洗
* 不做业务处理

---

# 三、Step 1：ODS层（原始数据层）

## 目标

保证数据“干净可用”，但不改变业务逻辑

---

## 1. 去重

```sql
SELECT *
FROM (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_purchase_timestamp DESC) rn
    FROM ods_olist_orders_raw
) t
WHERE rn = 1;
```

---

## 2. 主键非空

```sql
WHERE order_id IS NOT NULL
```

---

## 3. 基础格式处理

```sql
CAST(order_purchase_timestamp AS TIMESTAMP)
```

---

## 4. 空字符串处理

```sql
NULLIF(customer_city, '')
```

---

## ODS层原则

### 做：

* 去重
* 主键校验
* 基础类型转换

### 不做：

* 不 join
* 不聚合
* 不改业务逻辑

---

# 四、Step 2：DWD层（核心层：星型模型）

## 目标

构建“可分析的数据结构”

---

# 4.1 划分事实表 & 维度表

## 事实表（行为数据）

| 表名               | 粒度     |
| ---------------- | ------ |
| fact_orders      | 1行=1订单 |
| fact_order_items | 1行=1商品 |
| fact_payments    | 1行=1支付 |
| fact_reviews     | 1行=1评价 |

---

## 维度表（描述信息）

| 表名            | 内容 |
| ------------- | -- |
| dim_customers | 用户 |
| dim_products  | 商品 |
| dim_sellers   | 商家 |
| dim_geography | 地理 |
| dim_date      | 时间 |

---

# 4.2 构建维度表

## 产品维度

```sql
CREATE TABLE dwd_dim_products AS
SELECT
    p.product_id,
    p.product_category_name,
    t.product_category_name_english,
    p.product_weight_g,
    p.product_weight_g / 1000 AS product_weight_kg
FROM ods_olist_products p
LEFT JOIN ods_product_category_name_translation t
ON p.product_category_name = t.product_category_name;
```

---

## 客户维度

```sql
CREATE TABLE dwd_dim_customers AS
SELECT
    customer_id,
    customer_unique_id,
    UPPER(customer_city) as customer_city,
    UPPER(customer_state) as customer_state
FROM ods_olist_customers;
```

---

## 商家维度

```sql
CREATE TABLE dwd_dim_sellers AS
SELECT
    seller_id,
    upper(seller_city) as seller_city,
    upper(seller_state) as customer_state
from ods_olist_sellers;
```

---

## 时间维度

```sql
CREATE TABLE dwd_dim_date AS
SELECT DISTINCT
    DATE(order_purchase_timestamp) AS date_id,
    YEAR(order_purchase_timestamp) AS year,
    MONTH(order_purchase_timestamp) AS month,
    DAY(order_purchase_timestamp) AS day
FROM ods_olist_orders;
```

---

# 4.3 构建事实表

## 订单事实表

```sql
CREATE TABLE dwd_fact_orders AS
SELECT
    order_id,
    customer_id,
    order_status,
    order_purchase_timestamp,
    order_delivered_customer_date
FROM ods_olist_orders;
```

---

## 商品事实表

```sql
CREATE TABLE dwd_fact_order_items AS
SELECT
    order_id,
    order_item_id,
    product_id,
    seller_id,
    price,
    freight_value
FROM ods_olist_order_items
WHERE price >= 0;
```

---

## 支付事实表

```sql
CREATE TABLE dwd_fact_payments AS
SELECT
    order_id,
    max(payment_type) as main_payment_type,
    sum(payment_value) as total_payment
FROM ods_olist_order_payments;
```

---

## 评价事实表

```sql
CREATE TABLE dwd_fact_reviews AS
SELECT
    order_id,
    review_id,
    review_score,
    review_comment_message
FROM ods_olist_order_reviews;
```

---

# 4.4 数据规范化

* 字段命名统一（小写+下划线）
* 数据类型统一（timestamp/decimal）
* 单位统一
* 类别翻译（category）
* 城市/地区标准化

---

# 4.5 数据质量控制

## 主键唯一性

```sql
SELECT order_id, COUNT(*)
FROM dwd_fact_orders
GROUP BY order_id
HAVING COUNT(*) > 1;
```

---

## 外键一致性

```sql
SELECT COUNT(*)
FROM dwd_fact_orders o
LEFT JOIN dwd_dim_customers c
ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL;
```

---

## 数值合理性

```sql
WHERE price < 0
```

---

## 时间逻辑

```sql
order_purchase_timestamp <= order_delivered_customer_date
```

---

# 五、Step 3：DWS层（汇总层）

## 目标

统一指标口径

---

## 订单支付汇总

```sql
CREATE TABLE dws_order_payment AS
SELECT
    order_id,
    SUM(payment_value) AS total_payment
FROM dwd_fact_payments
GROUP BY order_id;
```

---

## 用户消费汇总

```sql
CREATE TABLE dws_user_consumption AS
SELECT
    customer_id,
    COUNT(DISTINCT order_id) AS order_count,
    SUM(price) AS total_spent
FROM dwd_fact_order_items
GROUP BY customer_id;
```

---

# 六、Step 4：ADS层（应用层）

## 目标

构建业务宽表，支持分析与BI

---

## 订单分析宽表

```sql
CREATE TABLE ads_order_analysis AS
SELECT
    o.order_id,
    o.customer_id,
    c.customer_state,
    p.total_payment,
    r.avg_score
FROM dwd_fact_orders o
LEFT JOIN dws_order_payment p
ON o.order_id = p.order_id
LEFT JOIN (
    SELECT order_id, AVG(review_score) avg_score
    FROM dwd_fact_reviews
    GROUP BY order_id
) r
ON o.order_id = r.order_id
LEFT JOIN dwd_dim_customers c
ON o.customer_id = c.customer_id;
```

---

# 七、最终成果结构

## ODS层

* 原始数据清洗后表

## DWD层（星型模型）

* 4张事实表
* 5张维度表

## DWS层

* 用户/订单/商品汇总

## ADS层

* 分析宽表（用于BI/建模）

---



# 八、核心认知总结

> 数据仓库的本质：不是存数据，而是将数据转化为“可分析的结构”。

---
# 企业 DA 通用“对象 → 指标”脑图
1）用户类项目

看到用户就想：

    用户数
    活跃率
    留存率
    复购率
    ARPU
    生命周期
    分层
2）订单/交易类项目

看到订单就想：

    订单数
    销售额
    客单价
    支付转化
    时间趋势
    地域差异
3）商品类项目

看到商品就想：

    销量
    销售额
    用户评分
    品类占比
    潜力商品
    问题商品
4）履约/物流类项目

看到物流就想：

    配送时长
    延迟率
    区域差异
    时间差异
    满意度影响
5）实验/运营类项目

看到活动/实验就想：

    曝光
    点击
    下单
    支付
    转化率
    提升率
    显著性

# 企业 DA 指标推导模板

每做一个主题分析，都按下面 5 步走：

Step 1：我分析的对象是谁？
用户？
订单？
商品？
地区？
实验组？

Step 2：我最关心这个对象的什么结果？
金额？
数量？
频率？
满意度？
效率？
转化？

Step 3：这些结果能从哪些字段算出来？

比如：

payment_value → 销售额
order_id → 订单数
customer_unique_id → 用户数
review_score → 满意度
delivery_days → 履约效率

Step 4：这些结果应该按哪些维度切？
时间
地区
品类
用户类型
实验组

Step 5：哪些值得沉淀成公共指标？
高频复用 → DWS
一次性分析 → ADS