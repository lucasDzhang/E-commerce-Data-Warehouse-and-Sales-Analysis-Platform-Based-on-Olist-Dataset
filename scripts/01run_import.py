from utils.config_loader import load_config
from utils.db_utils import create_db_engine
from etl.csv_importer import import_csv_folder


def main():

    # 读取配置
    config = load_config()

    db_config = config["database"]
    data_path = config["paths"]["raw_data"]
    chunk_size = config["import"]["chunk_size"]

    # 创建数据库连接
    engine = create_db_engine(db_config)

    # 导入CSV
    import_csv_folder(data_path, engine, chunk_size)


if __name__ == "__main__":
    main()
