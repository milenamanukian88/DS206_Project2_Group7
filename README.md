# DS 206 Group Project 2 — Group 7

This project builds `ORDER_DDS`, a SQL Server dimensional database for analyzing orders and order lines from `raw_data_source.xlsx`.

## December 12 checkpoint

The database schema and Docker setup are in place. The SQL scripts were run against a local Docker SQL Server instance, and all ten staging tables were registered in `Dim_SOR`.

| File | Purpose |
|---|---|
| `infrastructure_initiation/dimensional_db_creation.sql` | Creates the `ORDER_DDS` database. |
| `infrastructure_initiation/staging_raw_table_creation.sql` | Creates ten staging tables with an automatically generated `staging_raw_id_sk` for each row. |
| `infrastructure_initiation/dimensional_db_table_creation.sql` | Creates the dimensions, `Dim_SOR`, `FactOrders`, `fact_error`, and the two audit tables. |
| `docker/docker-compose.yml` | Starts SQL Server and runs the initialization service. |
| `docker/init_db.sh` | Runs the three SQL scripts in dependency order. |

## Group 7 dimensional design

- **SCD1:** Categories. Employees and Shippers also track deletions.
- **SCD2:** Customers and Products. Each entity keeps a durable key and gets a separate table key for each version.
- **SCD3:** Suppliers. The dimension keeps the current and previous company name and tracks deletions.
- **SCD4:** Region and Territories. Each has a current table and a separate history table.
- **FactOrders:** One row per order line per snapshot date.
- **fact_error:** Stores rejected source rows and their error reasons.
- **Audit:** `audit.pipeline_runs` stores run status and timing. `audit.task_logs` stores task status, timing, and row counts.

## Run locally

Start Docker Desktop. From the repository root, run the following in Bash or Zsh and enter a SQL Server password when prompted:

```bash
printf 'SQL Server password: '
read -rs MSSQL_SA_PASSWORD
printf '\n'
export MSSQL_SA_PASSWORD

docker compose -f docker/docker-compose.yml up -d
docker compose -f docker/docker-compose.yml logs init-db
```

On a fresh setup, look for `ORDER_DDS setup complete.` in the initialization log. To inspect the tables in DBeaver, connect to `localhost` using the host port in `docker/docker-compose.yml`, database `ORDER_DDS`, username `sa`, and the password entered above.

## Load the workbook into staging

With Docker running, make sure Python 3 and Microsoft ODBC Driver 18 for SQL Server are installed. Put `raw_data_source.xlsx` in `~/Downloads`. The loader connects to `ORDER_DDS` at `localhost:1433`.

From the repository root, run:

```bash
python3 -m pip install openpyxl pyodbc "pydantic>=2,<3" pytest
python3 pipeline_dimensional_data/load_staging.py
```

The workbook has ten sheets and 3,259 data rows. The loader inserts the rows into the staging tables in one transaction. When rerun with the same workbook, it skips tables whose row counts already match their sheets.

## Validate staging data

`pipeline_dimensional_data/validators.py` defines strict Pydantic models for all ten staging tables. The models check required source keys, date ranges and order, positive prices and quantities, and discounts between 0 and 1.

Run the validation unit tests:

```bash
python3 -m pytest tests/test_validators.py -q
```

With Docker running and `MSSQL_SA_PASSWORD` exported in the same terminal, run the staging integration test:

```bash
python3 -m pytest tests/test_integration.py -q
```

All 16 validation unit tests passed. The Docker integration test also passed after reading and validating all 3,259 staging rows.

## Next steps

Implement the dimension and fact loading scripts, connect staging validation and audit logging to the Python CLI, and test the full pipeline against Docker.
