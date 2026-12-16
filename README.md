# DS 206 Group Project 2 | Group 7

This project builds `ORDER_DDS`, a SQL Server dimensional database for analyzing orders from the course workbook `raw_data_source.xlsx`. It loads ten source sheets into staging tables, validates the records, updates the dimensions, and creates a daily snapshot of order lines. The Power BI report uses the resulting database to show sales trends and compare products, customers, and regions.

**Team:** Aram, Lusine, Mari, Meri, and Milena.

## 1. Setup

You need Git, Docker with Docker Compose, Python 3, Microsoft ODBC Driver 18 for SQL Server, and the `raw_data_source.xlsx` workbook supplied with the assignment. The Python scripts run on your computer and connect to SQL Server in Docker.

Clone the repository and run the remaining commands from its root:

```bash
git clone https://github.com/milenamanukian88/DS206_Project2_Group7.git
cd DS206_Project2_Group7

python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
```

Put the workbook at `~/Downloads/raw_data_source.xlsx`. Keep the original sheet names because the loader uses them to identify the staging tables.

Set the SQL Server password in your terminal. Use a password that meets SQL Server’s complexity requirements. If you already initialized the Docker database, use the password you set for that instance.

```bash
printf 'SQL Server password: '
read -rs MSSQL_SA_PASSWORD
printf '\n'
export MSSQL_SA_PASSWORD
```

With Docker running, start SQL Server and the database initializer:

```bash
docker compose -f docker/docker-compose.yml up -d
docker compose -f docker/docker-compose.yml ps -a
docker compose -f docker/docker-compose.yml logs init-db
```

On a fresh setup, `init-db` waits for SQL Server to become healthy and then runs the three DDL scripts. Wait for `ORDER_DDS setup complete.` before running the pipeline. If the database already exists, the initializer reports `ORDER_DDS is already set up.` An initializer that exits with status `0` has finished successfully. The `sqlserver` service stays running.

The default connection uses `localhost,1433`, database `ORDER_DDS`, user `sa`, and ODBC Driver 18. The settings used by the pipeline are in `sql_server_config.cfg`. Keep the password in the `MSSQL_SA_PASSWORD` environment variable.

## 2. Run the pipeline

```bash
python main.py --start_date=1996-01-01 --end_date=1998-12-31
```

Both dates are required in `YYYY-MM-DD` format. The date range is inclusive and applies to the **order date** for fact loading. The snapshot date is the date the pipeline runs. For example, to load order lines from 1997:

```bash
python main.py --start_date=1997-01-01 --end_date=1997-12-31
```

A successful run prints an `execution_id`. Use it to find that run’s audit records and file logs. On a fresh database, the full date range above loads **3,259 staging rows**, **2,155 fact rows**, and **0 fact errors** with the supplied workbook. Repeating the full run on the same day with the same data leaves those totals unchanged. Running it on another day can add a new snapshot.

## 3. How the data moves

1. **Load staging.** The loader reads the ten Excel sheets and writes them to `dbo.Staging_Raw_*`. SQL Server assigns each staging row a `staging_raw_id_sk`. The loader reuses populated staging tables when their row counts match the workbook. This setup is intended for the supplied workbook. To try a revised workbook, use a fresh database so the new rows are actually ingested.
2. **Validate staging.** Strict Pydantic models check required natural keys, data types, date ranges, positive prices and quantities, nonnegative inventory and freight, and discounts between 0 and 1. Date checks also catch cases such as a shipping date before the order date. Invalid staging rows stop the pipeline. The log identifies the staging table, row, field, and reason.
3. **Load dimensions.** Each dimension has its own SQL script. The scripts use `Dim_SOR` to identify the source staging table and retain the staging row ID for traceability.
4. **Load facts and record rejected rows.** `FactOrders` stores one row per order line per snapshot date, with the unit price, quantity, discount, and related dimension keys. Rows with missing or unmatched references at the fact load stage go to `fact_error` with a reason. The flow stops when a prerequisite task fails.

### Group 7 dimensions

| Dimension | How it handles changes |
| --- | --- |
| `DimCategories` | **SCD Type 1.** Updates the existing row. |
| `DimEmployees`, `DimShippers` | **SCD Type 1 with deletion tracking.** Updates the existing row and flags keys missing from staging. |
| `DimCustomers`, `DimProducts` | **SCD Type 2.** Closes the previous version and inserts a new current version under the same durable key. |
| `DimSuppliers` | **SCD Type 3 with deletion tracking.** Keeps the current and previous company name and flags keys missing from staging. |
| `DimRegion`, `DimTerritories` | **SCD Type 4.** Keeps current values in the dimension and previous values in the corresponding history table. |

## 4. Audit records and logs

| Where | What to look for |
| --- | --- |
| `audit.pipeline_runs` | One row per execution ID with the requested dates, start and end times, run status, and error message. |
| `audit.task_logs` | One row per recorded task with the execution ID, source, target, timing, status, and counts for rows read, inserted, updated, deleted, and quarantined. |
| `logs/logs_dimensional_data_pipeline.txt` | Timestamped messages with the log level and execution ID. Use this file to investigate validation errors or a failed task. |

Run these queries in SQL Server to inspect the most recent execution and check the fact counts:

```sql
USE ORDER_DDS;

SELECT TOP (5)
    execution_id, start_date_param, end_date_param,
    started_at, ended_at, status, error_message
FROM audit.pipeline_runs
ORDER BY started_at DESC;

SELECT t.*
FROM audit.task_logs AS t
WHERE t.execution_id = (
    SELECT TOP (1) execution_id
    FROM audit.pipeline_runs
    ORDER BY started_at DESC
)
ORDER BY t.task_log_id;

SELECT SnapshotDate, COUNT(*) AS fact_rows
FROM dbo.FactOrders
GROUP BY SnapshotDate
ORDER BY SnapshotDate DESC;

SELECT SnapshotDate, error_reason, COUNT(*) AS rejected_rows
FROM dbo.fact_error
GROUP BY SnapshotDate, error_reason
ORDER BY SnapshotDate DESC, rejected_rows DESC;
```

## 5. Tests

For the full suite, start Docker, set `MSSQL_SA_PASSWORD`, and run the pipeline once with the original workbook to seed the staging tables. Then run:

```bash
python -m pytest -q
```

The suite covers the configuration and SQL utilities, staging validation rules, task rollback, flow dependencies, SCD Types 1–4, the fact date window, rejected rows, repeat runs, and audit records. **All 43 tests passed** with the supplied workbook and SQL Server 2025.

To run the tests that do not require a database:

```bash
python -m pytest -q tests/test_utils.py tests/test_validators.py \
  tests/test_tasks.py tests/test_flow.py
```

## 6. Power BI report

Open [`dashboard/group7_dashboard.pbix`](dashboard/group7_dashboard.pbix) in Power BI Desktop. The saved report contains imported data and can be explored before refreshing.

- **Sales Overview** shows sales, order count, customer count, average order value, monthly sales trends, and sales by region and category.
- **Product & Customer Analysis** compares product and customer performance and shows sales by supplier and category.
- **Sales Tooltip** gives more context on the monthly sales trend. From the customer table, use **Drill through → Customer Details** to explore an individual customer.

To refresh, start SQL Server and run the pipeline first. The report’s saved source is `127.0.0.1,1433` and database `ORDER_DDS`. If Power BI runs on a different machine or in a VM, update the server address under **Data source settings** to an address reachable from that machine. When the database contains multiple daily snapshots, use a single `SnapshotDate` for sales comparisons so the same order lines are counted once.

## 7. Repository layout

| Path | Contents |
| --- | --- |
| `docker/` | SQL Server Compose configuration and database initialization script |
| `infrastructure_initiation/` | DDL for the database, staging, dimensions, facts, and audit tables |
| `pipeline_dimensional_data/` | Staging loader, validators, SQL queries, tasks, and orchestration |
| `main.py`, `utils.py`, `logger.py` | CLI entry point, shared utilities, and file logging |
| `requirements.txt`, `sql_server_config.cfg` | Pinned Python dependencies and SQL Server connection settings |
| `tests/` | Unit tests and SQL Server integration tests |
| `logs/` | Pipeline execution log |
| `dashboard/` | Group 7 Power BI report |
