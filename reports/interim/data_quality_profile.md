# customers
部分顾客有多个id， 分布在4119个城市，27个州

# geolocation

# order items
order：product=n V n/数据重复/item_id:order_id= n V n，运费有0值
主键：order*item

# order payments
order:payment= n V n/数据重复
主键： order*payment_sequential
存在零值

# order reviews
order:review= n V n, 存在null值
主键；order_id*review_id

# orders
一个order_id一个customer_id= 1:1， 8种订单状态，购买、批准、发货、收货时间均有null

# products
产品类名缺失

# sellers

# translation

