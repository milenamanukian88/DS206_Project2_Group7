import os
from contextlib import closing

import pyodbc
import pytest
import utils
from pydantic import ValidationError

from pipeline_dimensional_data.validators import VALIDATORS, validate_staging_row


def test_validate_loaded_workbook():
    password = os.environ.get("MSSQL_SA_PASSWORD")
    if not password:
        pytest.skip("Set MSSQL_SA_PASSWORD to run the SQL Server test.")

    port = os.environ.get("SQL_SERVER_PORT", "1433")
    password = password.replace("}", "}}")
    connection_string = (
        "DRIVER={ODBC Driver 18 for SQL Server};"
        f"SERVER=localhost,{port};DATABASE=ORDER_DDS;UID=sa;"
        f"PWD={{{password}}};Encrypt=yes;TrustServerCertificate=yes;"
    )

    rows_read = 0
    errors = []

    with closing(pyodbc.connect(connection_string)) as connection:
        cursor = connection.cursor()

        for table_name in VALIDATORS:
            cursor.execute(f"SELECT * FROM dbo.[{table_name}]")
            columns = [column[0] for column in cursor.description]

            for values in cursor:
                row = dict(zip(columns, values))
                rows_read += 1

                try:
                    validate_staging_row(table_name, row)
                except ValidationError as error:
                    for issue in error.errors():
                        field = ".".join(str(part) for part in issue["loc"])
                        errors.append(
                            f"{table_name}, row {row['staging_raw_id_sk']}, "
                            f"{field}: {issue['msg']}"
                        )

    assert rows_read == 3259, f"Expected 3,259 workbook rows, got {rows_read}."
    assert not errors, f"{len(errors)} validation errors:\n" + "\n".join(errors[:10])

DIMENSIONS = [
    ("update_dim_categories.sql", "DimCategories"),
    ("update_dim_customers.sql", "DimCustomers"),
    ("update_dim_employees.sql", "DimEmployees"),
    ("update_dim_products.sql", "DimProducts"),
    ("update_dim_region.sql", "DimRegion"),
    ("update_dim_shippers.sql", "DimShippers"),
    ("update_dim_suppliers.sql", "DimSuppliers"),
    ("update_dim_territories.sql", "DimTerritories"),
]
ALL_ORDERS = {"start_date": "1996-01-01", "end_date": "1998-12-31"}
TODAY = "SnapshotDate = CAST(SYSDATETIME() AS DATE)"

@pytest.fixture
def clean_fact_tables(cursor):
    cursor.execute(f"DELETE FROM dbo.fact_error WHERE {TODAY}")
    cursor.execute(f"DELETE FROM dbo.FactOrders WHERE {TODAY}")

def load_facts(cursor, **window):
    for filename, table in DIMENSIONS:
        utils.execute_sql_file(cursor, filename, table)
    utils.execute_sql_file(cursor, "update_fact.sql", "FactOrders", **window)
    utils.execute_sql_file(cursor, "update_fact_error.sql", "fact_error", **window)


def scalar(cursor, sql):
    return cursor.execute(sql).fetchone()[0]

@pytest.mark.usefixtures("clean_fact_tables")
def test_every_order_line_is_loaded_into_the_fact(cursor):
    load_facts(cursor, **ALL_ORDERS)

    assert scalar(
        cursor, f"SELECT COUNT(*) FROM dbo.FactOrders WHERE {TODAY}"
    ) == scalar(cursor, "SELECT COUNT(*) FROM dbo.Staging_Raw_OrderDetails")
    assert scalar(cursor, f"SELECT COUNT(*) FROM dbo.fact_error WHERE {TODAY}") == 0

@pytest.mark.usefixtures("clean_fact_tables")
def test_fact_rerun_does_not_duplicate_rows(cursor):
    load_facts(cursor, **ALL_ORDERS)
    first = scalar(cursor, f"SELECT COUNT(*) FROM dbo.FactOrders WHERE {TODAY}")

    load_facts(cursor, **ALL_ORDERS)
    assert scalar(cursor, f"SELECT COUNT(*) FROM dbo.FactOrders WHERE {TODAY}") == first

@pytest.mark.usefixtures("clean_fact_tables")
def test_fact_only_loads_orders_inside_the_date_window(cursor):
    load_facts(cursor, start_date="1997-01-01", end_date="1997-12-31")

    expected = scalar(
        cursor,
        "SELECT COUNT(*) FROM dbo.Staging_Raw_OrderDetails AS d "
        "JOIN dbo.Staging_Raw_Orders AS o ON o.OrderID = d.OrderID "
        "WHERE o.OrderDate BETWEEN '1997-01-01' AND '1997-12-31'",
    )
    assert scalar(
        cursor, f"SELECT COUNT(*) FROM dbo.FactOrders WHERE {TODAY}"
    ) == expected
    assert scalar(
        cursor,
        f"SELECT COUNT(*) FROM dbo.FactOrders WHERE {TODAY} AND YEAR(OrderDate) <> 1997",
    ) == 0

@pytest.mark.usefixtures("clean_fact_tables")
def test_unknown_product_goes_to_fact_error_and_not_to_the_fact(cursor):
    cursor.execute(
        "INSERT INTO dbo.Staging_Raw_OrderDetails "
        "(OrderID, ProductID, UnitPrice, Quantity, Discount) "
        "VALUES (10248, 9999, 10, 1, 0)"
    )
    load_facts(cursor, **ALL_ORDERS)

    assert scalar(
        cursor, f"SELECT COUNT(*) FROM dbo.FactOrders WHERE {TODAY}"
    ) == scalar(cursor, "SELECT COUNT(*) FROM dbo.Staging_Raw_OrderDetails") - 1

    row = cursor.execute(
        f"SELECT OrderID_NK, ProductID_NK, error_reason FROM dbo.fact_error WHERE {TODAY}"
    ).fetchall()
    assert len(row) == 1
    assert (row[0].OrderID_NK, row[0].ProductID_NK) == (10248, 9999)
    assert row[0].error_reason == "Missing or unknown ProductID"

    load_facts(cursor, **ALL_ORDERS)
    assert scalar(cursor, f"SELECT COUNT(*) FROM dbo.fact_error WHERE {TODAY}") == 1


def test_pipeline_records_a_successful_run():
    if not os.environ.get("MSSQL_SA_PASSWORD"):
        pytest.skip("Set MSSQL_SA_PASSWORD to run the SQL Server test.")

    from pipeline_dimensional_data.flow import DimensionalDataFlow

    result = DimensionalDataFlow().exec("1996-01-01", "1998-12-31")
    assert result["success"], result.get("error")

    with closing(utils.connect_to_database()) as connection:
        cursor = connection.cursor()

        status = cursor.execute(
            "SELECT status FROM audit.pipeline_runs WHERE execution_id = ?",
            result["execution_id"],
        ).fetchone()[0]

        successful_tasks = cursor.execute(
            "SELECT COUNT(*) FROM audit.task_logs "
            "WHERE execution_id = ? AND status = 'SUCCESS'",
            result["execution_id"],
        ).fetchone()[0]

    assert status == "SUCCESS"
    assert successful_tasks == 12