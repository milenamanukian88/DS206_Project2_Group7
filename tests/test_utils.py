from unittest.mock import Mock
from uuid import UUID

import pyodbc
import pytest

import utils


@pytest.fixture
def project_dir(tmp_path, monkeypatch):
    monkeypatch.setattr(utils, "PROJECT_ROOT", tmp_path)

    (tmp_path / "sql_server_config.cfg").write_text(
        "[sql_server]\n"
        "driver = ODBC Driver 18 for SQL Server\n"
        "server = localhost,1433\n"
        "database = ORDER_DDS\n"
        "username = sa\n",
        encoding="utf-8",
    )
    return tmp_path


def test_read_config(project_dir):
    config = utils.read_config()
    assert config["database"] == "ORDER_DDS"
    assert config["server"] == "localhost,1433"


def test_missing_config_raises_file_not_found(tmp_path, monkeypatch):
    monkeypatch.setattr(utils, "PROJECT_ROOT", tmp_path)

    with pytest.raises(FileNotFoundError):
        utils.read_config()


def test_empty_config_is_rejected(project_dir):
    (project_dir / "sql_server_config.cfg").write_text("", encoding="utf-8")

    with pytest.raises(ValueError, match="incomplete"):
        utils.read_config()


def test_execution_ids_are_valid_and_unique():
    first = utils.generate_execution_id()
    second = utils.generate_execution_id()

    assert UUID(first)
    assert UUID(second)
    assert first != second


def test_execute_sql_file_fills_parameters(project_dir):
    queries = project_dir / "pipeline_dimensional_data" / "queries"
    queries.mkdir(parents=True)
    (queries / "update_dim_test.sql").write_text(
        "SELECT * FROM [{db}].[{schema}].[{table}];",
        encoding="utf-8",
    )

    cursor = Mock()
    utils.execute_sql_file(cursor, "update_dim_test.sql", "DimCategories")

    cursor.execute.assert_called_once_with(
        "SELECT * FROM [ORDER_DDS].[dbo].[DimCategories];"
    )


def test_missing_sql_file_raises_file_not_found(project_dir):
    with pytest.raises(FileNotFoundError):
        utils.execute_sql_file(Mock(), "missing.sql", "DimCategories")


@pytest.mark.parametrize(
    "filename, table",
    [
        (None, "DimCategories"),
        ("update_dim_categories.sql", None),
    ],
)
def test_missing_parameters_are_rejected(filename, table):
    with pytest.raises(ValueError, match="required"):
        utils.execute_sql_file(Mock(), filename, table)


def test_connect_to_database_uses_environment_password(
    project_dir, monkeypatch
):
    monkeypatch.setenv("MSSQL_SA_PASSWORD", "test-password")
    fake_connect = Mock(return_value=Mock())
    monkeypatch.setattr(utils.pyodbc, "connect", fake_connect)

    connection = utils.connect_to_database()

    assert connection is fake_connect.return_value
    connection_string = fake_connect.call_args.args[0]
    assert "DATABASE=ORDER_DDS;" in connection_string
    assert "PWD={test-password};" in connection_string


def test_database_connection_error_is_not_hidden(project_dir, monkeypatch):
    monkeypatch.setenv("MSSQL_SA_PASSWORD", "test-password")
    fake_connect = Mock(side_effect=pyodbc.Error("connection failed"))
    monkeypatch.setattr(utils.pyodbc, "connect", fake_connect)

    with pytest.raises(pyodbc.Error, match="connection failed"):
        utils.connect_to_database()