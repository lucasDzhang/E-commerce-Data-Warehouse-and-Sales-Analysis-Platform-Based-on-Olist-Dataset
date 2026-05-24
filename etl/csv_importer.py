import os
import pandas as pd


def import_csv_folder(data_path, engine, chunk_size=5000):
    for file in os.listdir(data_path):
        if file.endswith('.csv'):
            file_path = os.path.join(data_path, file)
            table_name = f"ods_{file.replace('_dataset', '').replace('.csv', '')}"  # 视表名而改动
            print(f'Importing {file} -> {table_name}')
            df = pd.read_csv(file_path)
            df.to_sql(name=table_name, con=engine, if_exists='replace', index=False, chunksize=chunk_size)

            print(f'Finished\n')
