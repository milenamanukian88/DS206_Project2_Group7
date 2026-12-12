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

## Next steps

Load the workbook into staging, add Pydantic validation, implement the dimension and fact loading scripts, and connect them through the Python CLI with audit logging. Add the pytest suite and document pipeline and test execution before the final submission.
