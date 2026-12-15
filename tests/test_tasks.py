from unittest.mock import Mock

import pyodbc
import pytest

from pipeline_dimensional_data import tasks


@pytest.fixture
def fake_database(monkeypatch):
    cursor = Mock()
    cursor.execute.return_value = cursor
    cursor.fetchone.return_value = (7,)

    connection = Mock()
    connection.cursor.return_value = cursor

    monkeypatch.setattr(
        tasks.utils, "connect_to_database",
        Mock(return_value=connection),
    )
    monkeypatch.setattr(tasks, "record_task", Mock())

    return connection, cursor


def test_sql_task_records_inserts_and_updates(monkeypatch, fake_database):
    connection, cursor = fake_database
    execute_sql = Mock()
    monkeypatch.setattr(tasks.utils, "execute_sql_file", execute_sql)
    monkeypatch.setattr(
        tasks, "snapshot",
        Mock(side_effect=[
            {1: ("old value",)},
            {1: ("new value",), 2: ("inserted value",)},
        ]),
    )

    result = tasks.run_sql_task(
        "execution-id", Mock(),
        "update_dim_categories.sql", "DimCategories",
        "Staging_Raw_Categories",
    )

    assert result["success"] is True
    execute_sql.assert_called_once_with(
        cursor, "update_dim_categories.sql", "DimCategories",
    )
    assert tasks.record_task.call_args.args[6:] == (
        "SUCCESS", 7, 1, 1, 0, 0
    )
    connection.commit.assert_called_once()
    connection.rollback.assert_not_called()
    connection.close.assert_called_once()


@pytest.mark.parametrize(
    "failure",
    [FileNotFoundError("SQL file missing"), pyodbc.Error("SQL failed")],
)
def test_sql_task_rolls_back_and_logs_failure(
    monkeypatch, fake_database, failure
):
    connection, _ = fake_database
    monkeypatch.setattr(tasks, "snapshot", Mock(return_value={}))
    monkeypatch.setattr(
        tasks.utils, "execute_sql_file",
        Mock(side_effect=failure),
    )

    result = tasks.run_sql_task(
        "execution-id", Mock(),
        "update_dim_categories.sql", "DimCategories",
        "Staging_Raw_Categories",
    )

    assert result["success"] is False
    assert tasks.record_task.call_args.args[6] == "FAILED"
    connection.rollback.assert_called_once()
    connection.commit.assert_called_once()
    connection.close.assert_called_once()