import os

import pytest

import utils


@pytest.fixture
def cursor():
    if not os.environ.get("MSSQL_SA_PASSWORD"):
        pytest.skip("Set MSSQL_SA_PASSWORD to run the SQL Server tests.")

    connection = utils.connect_to_database()
    yield connection.cursor()

    # Nothing is committed, so every test leaves the database unchanged.
    connection.rollback()
    connection.close()
