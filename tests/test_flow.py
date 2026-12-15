from unittest.mock import Mock

from pipeline_dimensional_data import flow as flow_module


def test_validation_failure_stops_the_flow(monkeypatch):
    flow = flow_module.DimensionalDataFlow()
    finished = []

    monkeypatch.setattr(flow, "start_run", lambda *args: None)
    monkeypatch.setattr(
        flow, "finish_run",
        lambda status, error_message=None: finished.append(status),
    )
    monkeypatch.setattr(
        flow_module.tasks, "run_staging",
        Mock(return_value={"success": True}),
    )
    monkeypatch.setattr(
        flow_module.tasks, "run_validation",
        Mock(return_value={"success": False, "error": "Invalid staging data"}),
    )

    sql_task = Mock()
    monkeypatch.setattr(flow_module.tasks, "run_sql_task", sql_task)

    result = flow.exec("1996-01-01", "1998-12-31")

    assert result["success"] is False
    assert finished == ["FAILED"]
    sql_task.assert_not_called()


def test_flow_runs_tasks_in_order(monkeypatch):
    flow = flow_module.DimensionalDataFlow()
    calls = []

    monkeypatch.setattr(
        flow, "start_run",
        lambda *args: calls.append("start"),
    )
    monkeypatch.setattr(
        flow, "finish_run",
        lambda status, error_message=None: calls.append(status),
    )

    def staging(*args):
        calls.append("staging")
        return {"success": True}

    def validation(*args):
        calls.append("validation")
        return {"success": True}

    def sql_task(execution_id, logger, filename, target, source,
                 start_date=None, end_date=None):
        calls.append(filename)
        return {"success": True}

    monkeypatch.setattr(flow_module.tasks, "run_staging", staging)
    monkeypatch.setattr(flow_module.tasks, "run_validation", validation)
    monkeypatch.setattr(flow_module.tasks, "run_sql_task", sql_task)
    monkeypatch.setattr(
        flow_module, "DIMENSION_QUERIES",
        [("update_dim_categories.sql", "DimCategories", "Staging_Raw_Categories")],
    )
    monkeypatch.setattr(
        flow_module, "FACT_QUERIES",
        [("update_fact.sql", "FactOrders")],
    )

    result = flow.exec("1996-01-01", "1998-12-31")

    assert result["success"] is True
    assert calls == [
        "start",
        "staging",
        "validation",
        "update_dim_categories.sql",
        "update_fact.sql",
        "SUCCESS",
    ]