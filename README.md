# DS 206 Group Project 2 — Group 7

This project loads `raw_data_source.xlsx` into `ORDER_DDS`, a SQL Server dimensional database for analyzing orders and order lines.

## Project structure

- `docker/` starts SQL Server and initializes the database.
- `infrastructure_initiation/` contains the database, staging, dimensional, and audit DDL.
- `pipeline_dimensional_data/load_staging.py` loads the Excel workbook into ten staging tables.
- `pipeline_dimensional_data/validators.py` validates staged records with Pydantic.
- `pipeline_dimensional_data/queries/` contains the dimension, fact, and fact-error SQL.
- `pipeline_dimensional_data/tasks.py` runs validation and SQL tasks with transaction and audit handling.
- `pipeline_dimensional_data/flow.py` runs the tasks in dependency order.
- `main.py` is the command-line entry point.
- `logger.py` writes execution logs to `logs/logs_dimensional_data_pipeline.txt`.
- `tests/` contains unit, validation, SCD, and SQL Server integration tests.

## Requirements

Install Docker Desktop, Python, and Microsoft ODBC Driver 18 for SQL Server. The commands below use a Bash or Zsh terminal.

Place the supplied `raw_data_source.xlsx` file in `~/Downloads`. The staging loader reads it from that location.

## Setup and run

From the repository root, create a Python environment and install the pinned packages:

```bash
python3 -m venv .venv
source .venv/bin/activate
python3 -m pip install -r requirements.txt
```

Set the SQL Server password in the current terminal. Enter it when prompted:

```bash
printf 'SQL Server password: '
read -rs MSSQL_SA_PASSWORD
printf '\n'
export MSSQL_SA_PASSWORD
```

Start Docker and check the initialization log:

```bash
docker compose -f docker/docker-compose.yml up -d
docker compose -f docker/docker-compose.yml logs init-db
```

On a fresh database, the log should show `ORDER_DDS setup complete.` On an existing database, it may show `ORDER_DDS is already set up.`

Run the pipeline with an inclusive order-date window:

```bash
python3 main.py --start_date=1996-01-01 --end_date=1998-12-31
```

The pipeline loads or keeps the ten staging tables, validates their rows, loads dimensions, then loads `FactOrders` and `fact_error`. It stops if a prerequisite task fails. Repeating the same command does not create duplicate facts or dimension versions.

Connection settings are in `sql_server_config.cfg`: database `ORDER_DDS`, server `localhost,1433`, user `sa`, and ODBC Driver 18. The password comes from `MSSQL_SA_PASSWORD`; it is not stored in the repository.

## Dimensional design

| Table | History behavior |
| --- | --- |
| DimCategories | SCD Type 1 |
| DimCustomers, DimProducts | SCD Type 2 |
| DimEmployees, DimShippers | SCD Type 1 with deletion tracking |
| DimSuppliers | SCD Type 3 with deletion tracking |
| DimRegion, DimTerritories | SCD Type 4 with separate history tables |
| FactOrders | One order line per snapshot date |
| fact_error | Order lines rejected because a required source or dimension key is missing |

`Dim_SOR` identifies the staging source. Dimension and fact rows retain their source reference and staging row identifier.

## Data quality

Pydantic models validate all ten staging tables before dimensional loading. Checks include required and positive numeric keys, nonblank text keys, valid dates from 1900 through 2100, sensible order and employee date sequences, positive prices and quantities, nonnegative stock and freight values, and discounts from 0 through 1. Validation errors are logged with the staging row ID and field name. Invalid staging data stops downstream loading.

## Audit and logs

`audit.pipeline_runs` stores each execution ID, requested date window, start and end times, status (`RUNNING`, `SUCCESS`, or `FAILED`), and error message.

`audit.task_logs` stores each task's execution ID, source and target, times, status, and row counts for reading, insertion, updates, deletions, and quarantine. SQL task changes and their success audit entries commit together; a failed SQL task rolls back its changes and records a failure. File logs include timestamps, severity, and execution ID.

To inspect a run in DBeaver:

```sql
SELECT TOP (10) *
FROM audit.pipeline_runs
ORDER BY started_at DESC;

SELECT *
FROM audit.task_logs
WHERE execution_id = 'PASTE_EXECUTION_ID_HERE'
ORDER BY task_log_id;

SELECT COUNT(*) AS FactRows FROM dbo.FactOrders;
SELECT COUNT(*) AS ErrorRows FROM dbo.fact_error;
```

## Tests

With Docker running, the workbook available in `~/Downloads`, and `MSSQL_SA_PASSWORD` exported, run:

```bash
python3 -m pytest -q
```

The suite covers utilities, Pydantic rules, SCD history, task rollback, flow dependencies, fact loading and error routing, and audit entries. Database tests require SQL Server. The pipeline audit integration test creates a successful audit run; fact loading remains idempotent.

On the Group 7 local setup, the complete suite passed **41 tests**. The pipeline loaded **2,155 fact rows** and **0 fact-error rows** for the supplied workbook; a second identical run reported zero inserted, updated, deleted, or quarantined rows.

## Optional dashboard

The Power BI dashboard is the extra-credit component and is prepared separately from the required pipeline.
