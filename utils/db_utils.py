from sqlalchemy import create_engine


def create_db_engine(db_config):

    engine = create_engine(
        f"mysql+mysqlconnector://"
        f"{db_config['user']}:{db_config['password']}"
        f"@{db_config['host']}:{db_config['port']}"
        f"/{db_config['db']}"
    )

    return engine
