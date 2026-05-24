import pandas as pd
import numpy as np
from datetime import datetime


def check_data_type(file_path, output_report_path):
    """
    数据类型检查主函数
    :param file_path: 原始CSV文件路径
    :param output_report_path: 检查报告输出的CSV路径
    """
    # 1. 读取原始数据（保留原始类型，不自动转换）
    df = pd.read_csv(file_path, dtype=str)  # 先统一读成字符串，避免Pandas自动转换
    original_df = pd.read_csv(file_path)  # 读取Pandas自动推断的类型，用于对比
    report_data = []

    # 2. 逐字段检查数据类型
    for col in df.columns:
        # 基础信息
        field_name = col
        # Pandas自动推断的类型
        inferred_type = str(original_df[col].dtype)
        # 原始存储的类型（CSV读取后默认字符串）
        raw_type = str(df[col].dtype)

        # 3. 检查字段值的实际类型（抽样+全量）
        # 抽样前100条，避免大数据量卡顿
        sample_values = df[col].dropna().head(100).tolist()
        actual_value_types = []
        abnormal_values = []
        abnormal_desc = ""

        # 遍历抽样值，检查实际类型
        for val in sample_values:
            if pd.isna(val) or val == "":
                actual_value_types.append("null/empty")
                continue

            # 检查是否为数值（整数/浮点数）
            try:
                float(val)
                actual_value_types.append("numeric")
            except:
                # 检查是否为日期
                try:
                    # 适配Olist常见日期格式：%Y-%m-%d / %Y-%m-%d %H:%M:%S
                    datetime.strptime(val, "%Y-%m-%d")
                    actual_value_types.append("date")
                except:
                    try:
                        datetime.strptime(val, "%Y-%m-%d %H:%M:%S")
                        actual_value_types.append("datetime")
                    except:
                        # 其他类型归为字符串
                        actual_value_types.append("string")

        # 4. 识别异常（类型不一致/不符合业务预期）
        # 去重实际类型
        unique_actual_types = list(set(actual_value_types))

        # 业务规则：判断是否异常（示例适配Olist字段）
        if "order_id" in field_name.lower() or "review_id" in field_name.lower():
            # 订单ID/评论ID应为字符串，若出现数值则异常
            if "numeric" in unique_actual_types and len(unique_actual_types) == 1:
                abnormal_desc = "ID字段应为字符串，实际为数值"
                abnormal_values = [val for val in sample_values if val.isdigit()][:5]  # 取前5个异常值
        elif "price" in field_name.lower() or "amount" in field_name.lower():
            # 价格/金额应为数值，若出现非数值则异常
            if "numeric" not in unique_actual_types:
                abnormal_desc = "金额字段应为数值，实际包含非数值"
                abnormal_values = [val for val in sample_values if not val.replace(".", "").isdigit()][:5]
        elif "date" in field_name.lower() or "timestamp" in field_name.lower():
            # 日期字段应为日期格式，若不是则异常
            if "date" not in unique_actual_types and "datetime" not in unique_actual_types:
                abnormal_desc = "日期字段格式错误，非标准日期格式"
                abnormal_values = [val for val in sample_values if not ("-" in val and len(val) >= 10)][:5]

        # 5. 整理报告数据
        report_data.append({
            "字段名": field_name,
            "Pandas推断类型": inferred_type,
            "原始存储类型": raw_type,
            "实际值类型（抽样）": ", ".join(unique_actual_types),
            "是否异常": "是" if abnormal_desc else "否",
            "异常说明": abnormal_desc,
            "异常值示例（前5个）": ", ".join([str(v) for v in abnormal_values])
        })

    # 6. 生成DataFrame并输出CSV
    report_df = pd.DataFrame(report_data)
    report_df.to_csv(output_report_path, index=False, encoding="utf-8-sig")  # utf-8-sig避免中文乱码
    print(f"数据类型检查完成！报告已保存至：{output_report_path}")
    return report_df
