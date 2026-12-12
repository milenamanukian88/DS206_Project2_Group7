#!/usr/bin/env bash
set -e

sqlcmd=/opt/mssql-tools18/bin/sqlcmd

status=$("$sqlcmd" -S sqlserver -U sa -C -b -h -1 -W -Q \
    "SET NOCOUNT ON; SELECT CASE WHEN OBJECT_ID(N'ORDER_DDS.dbo.fact_error', N'U') IS NULL THEN 'new' ELSE 'ready' END;")

if [ "$status" = "ready" ]; then
    echo "ORDER_DDS is already set up."
    exit 0
fi

"$sqlcmd" -S sqlserver -U sa -C -b -i /ddl/dimensional_db_creation.sql
"$sqlcmd" -S sqlserver -U sa -C -b -i /ddl/staging_raw_table_creation.sql
"$sqlcmd" -S sqlserver -U sa -C -b -i /ddl/dimensional_db_table_creation.sql

echo "ORDER_DDS setup complete."
