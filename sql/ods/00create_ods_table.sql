create database if not exists olist_db;

use olist_db;

-- customers（用户表）：
create table if not exists ods_olist_customers(
    customer_id varchar(50) comment '用户唯一编号',
    customer_unique_id varchar(50) comment '用户去重标识',
    customer_zip_code_prefix int unsigned comment '邮编前缀',
    customer_city varchar(100) comment '用户所在城市',
    customer_state char(2) comment '用户所在州'
) engine=innodb default charset=utf8mb4 collate=utf8mb4_general_ci comment='Olist用户表（ODS层）';

-- sellers（卖家表）：
create table if not exists ods_olist_sellers(
    seller_id varchar(50) comment '商家唯一编号',
    seller_zip_code_prefix int unsigned comment '邮编前缀',
    seller_city varchar(100) comment '商家所在城市',
    seller_state char(2) comment '商家所在州'
) engine=innodb default charset=utf8mb4 collate=utf8mb4_general_ci comment='Olist卖家表（ODS层）';

-- products（商品表）：
create table if not exists ods_olist_products(
    product_id varchar(50) comment '商品唯一编号',
    product_category_name varchar(100) comment '商品类别名称',
    product_name_length int comment '商品名称长度',
    product_description_length int comment '商品描述长度',
    product_photos_qty int comment '商品图片数量',
    product_weight_g int comment '商品重量',
    product_length_cm int comment '商品长度',
    product_height_cm int comment '商品高度',
    product_width_cm int comment '商品宽度'
) engine=innodb default charset=utf8mb4 collate=utf8mb4_general_ci comment='Olist商品表（ODS层）';

-- orders（订单表）：去掉末尾逗号
create table if not exists ods_olist_orders(
    order_id varchar(50) comment '订单ID',
    customer_id varchar(50) comment '下单用户ID',
    order_status varchar(20) comment '订单状态',
    order_purchase_timestamp datetime comment '订单购买时间',
    order_approved_at datetime comment '订单批准时间',
    order_delivered_carrier_date datetime comment '物流发货时间',
    order_delivered_customer_date datetime comment '客户收货时间',
    order_estimated_delivery_date datetime comment '预计送达时间'
) engine=innodb default charset=utf8mb4 collate=utf8mb4_general_ci comment='Olist订单表（ODS层）';

-- order_items（订单商品表）：
create table if not exists ods_olist_order_items(
    order_id varchar(50) comment '订单ID',
    order_item_id int comment '订单商品序号',
    product_id varchar(50) comment '商品ID',
    seller_id varchar(50) comment '商家ID',
    shipping_limit_date datetime comment '最晚发货时间',
    price decimal(10,2) comment '商品价格',
    freight_value decimal(10,2) comment '运费'
) engine=innodb default charset=utf8mb4 collate=utf8mb4_general_ci comment='Olist订单商品表（ODS层）';

-- payments（支付表）：
create table if not exists ods_olist_order_payments(
    order_id varchar(50) comment '订单ID',
    payment_sequential int comment '支付序号',
    payment_type varchar(30) comment '支付方式',
    payment_installments int comment '分期数',
    payment_value decimal(10,2) comment '支付金额'
) engine=innodb default charset=utf8mb4 collate=utf8mb4_general_ci comment='Olist支付表（ODS层）';

-- reviews（评价表）：
create table if not exists ods_olist_order_reviews(
    review_id varchar(50) comment '评价ID',
    order_id varchar(50) comment '订单ID',
    review_score int comment '评分（1-5）',
    review_comment_title varchar(255) comment '评价标题',
    review_comment_message text comment '评价内容',
    review_creation_date datetime comment '评价创建时间',
    review_answer_timestamp datetime comment '平台回复时间'
) engine=innodb default charset=utf8mb4 collate=utf8mb4_general_ci comment='Olist评价表（ODS层）';

-- geolocation(地理位置表):
create table if not exists ods_olist_geolocation(
    geolocation_zip_code_prefix varchar(10) comment '邮编前缀',
    geolocation_lat decimal(10,8) comment '纬度',
    geolocation_lng decimal(11,8) comment '经度',
    geolocation_city varchar(100) comment '城市名称',
    geolocation_state char(2) comment '州编码（2位）'
) engine=innodb default charset=utf8mb4 collate=utf8mb4_general_ci comment='Olist地理信息表（ODS层）';

-- product_translation(品名翻译表)：
create table if not exists ods_product_category_name_translation(
    product_category_name varchar(100) comment '葡语产品品类名',
    product_category_name_english varchar(100) comment '英语产品品类名'
) engine=innodb default charset=utf8mb4 collate=utf8mb4_general_ci comment='Olist产品品类翻译表（ODS层）';
/*
ODS建表规范
要求：

字段与源数据结构保持一致
不修改字段含义
不设置业务主键约束
必须增加字段：

数据入仓时间
数据来源标识
 */
/*
 分区设计
 按时间字段分区
 支持增量加载
 提升查询性能（对大型数据库）
 */
