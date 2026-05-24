import pandas as pd
from utils.config_loader import load_config
from utils.db_utils import create_db_engine


config = load_config()
db_config = config["database"]
engine = create_db_engine(db_config)
database = db_config["db"]

meta_sql = f'''
select table_name, column_name, data_type
from information_schema.COLUMNS
where table_schema = '{database}'
'''

meta_df = pd.read_sql(meta_sql, engine)
results = []


for _, row in meta_df.iterrows():
    table = row['TABLE_NAME']
    col = row['COLUMN_NAME']
    dtype = row['DATA_TYPE']

    try:
        if dtype in ['int', 'bigint', 'decimal', 'double', 'float']:
            sql = f"""
            select
                '{table}' as table_name,
                '{col}' as column_name,
                count(*) as total,
                sum({col} is null) as null_cnt,
                min({col}) as min_val,
                max({col}) as max_val,
                avg({col}) as avg_val,
                count(distinct {col}) as distinct_cnt
            from {table}
            """

        elif dtype in ['datetime', 'date', 'timestamp']:
            sql = f"""
            select
                '{table}' as table_name,
                '{col}' as column_name,
                count(*) as total,
                sum({col} is null) as null_cnt,
                min({col}) as min_val,
                max({col}) as max_val,
                null as avg_val,
                count(distinct {col}) as distinct_cnt
            from {table}
            """

        else:
            sql = f"""
            select
                '{table}' as table_name,
                '{col}' as column_name,
                count(*) as total,
                sum({col} is null) as null_cnt,
                null as min_val,
                null as max_val,
                null as avg_val,
                count(distinct {col}) as distinct_cnt
            from {table}
            """

        df = pd.read_sql(sql, engine)
        results.append(df)

    except Exception as e:
        print(f"error on {table}.{col}: {e}")

profile_df = pd.concat(results, ignore_index=True)

profile_df.to_csv("../data/interim/profile.csv", index=False)

print("Profiling完成！")

"""
用来“锁定关键字段”                --快速找到“结构分析的入口”
用来“判断字段角色”（PK / FK / 度量）--告诉“这个字段该怎么用”
用来“发现异常数据”（数据质量）       --保证数据“能用”
用来“指导后续分析策略”             --决定“接下来怎么分析”
用来“生成假设”                    --驱动分析路径
"""

"""
基础探查
    行数统计
    字段空值比例
    字段分布情况
    数据类型检查
"""
