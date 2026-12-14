import os
from contextlib import closing

import pyodbc
import pytest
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