import os
from configparser import ConfigParser
from getpass import getpass
from pathlib import Path
from uuid import uuid4

import pyodbc


PROJECT_ROOT = Path(__file__).resolve().parent


def read_config():
    path = PROJECT_ROOT / "sql_server_config.cfg"

    if not path.is_file():
        raise FileNotFoundError(path)

    config = ConfigParser()
    config.read(path)

    required = ("driver", "server", "database", "username")
    if "sql_server" not in config or any(
        not config["sql_server"].get(key) for key in required
    ):
        raise ValueError("SQL Server configuration is incomplete.")

    return config["sql_server"]


def generate_execution_id():
    return str(uuid4())


def connect_to_database():
    config = read_config()
    password = os.environ.get("MSSQL_SA_PASSWORD") or getpass(
        "SQL Server password: "
    )
    password = password.replace("}", "}}")

    connection_string = (
        f"DRIVER={{{config['driver']}}};"
        f"SERVER={config['server']};"
        f"DATABASE={config['database']};"
        f"UID={config['username']};"
        f"PWD={{{password}}};"
        "Encrypt=yes;TrustServerCertificate=yes;"
    )
    return pyodbc.connect(connection_string)


def execute_sql_file(cursor, filename, table, **params):
    if not filename or not table:
        raise ValueError("SQL filename and target table are required.")

    config = read_config()
    path = PROJECT_ROOT / "pipeline_dimensional_data" / "queries" / filename

    sql = path.read_text(encoding="utf-8").format(
        db=config["database"],
        schema="dbo",
        table=table,
        **params, 
    )
    cursor.execute(sql)
