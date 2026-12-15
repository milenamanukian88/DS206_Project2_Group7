from datetime import datetime

import utils
from pydantic import ValidationError

from pipeline_dimensional_data import load_staging
from pipeline_dimensional_data.validators import VALIDATORS, validate_staging_row


def record_task(cursor, execution_id, name, source, target, started,
                status, rows_read=0, rows_inserted=0, rows_updated=0,
                rows_deleted=0, rows_quarantined=0):
    cursor.execute(
        """
        INSERT INTO audit.task_logs
            (execution_id, task_name, source_table, target_table,
             started_at, ended_at, rows_read, rows_inserted,
             rows_updated, rows_deleted, rows_quarantined, status)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        execution_id, name, source, target,
        started, datetime.now(), rows_read, rows_inserted,
        rows_updated, rows_deleted, rows_quarantined, status,
    )


def count_staging(cursor):
    total = 0
    for table in VALIDATORS:
        total += cursor.execute(
            f"SELECT COUNT(*) FROM dbo.[{table}]"
        ).fetchone()[0]
    return total


def run_staging(execution_id, logger):
    started = datetime.now()
    connection = None

    try:
        connection = utils.connect_to_database()
        cursor = connection.cursor()
        before = count_staging(cursor)

        load_staging.main()

        after = count_staging(cursor)
        record_task(cursor, execution_id, "load_staging",
                    "raw_data_source.xlsx", "Staging_Raw_*",
                    started, "SUCCESS",
                    rows_read=after, rows_inserted=after - before)
        connection.commit()
        logger.info("Staging loaded: %s rows", after)
        return {"success": True}

    except Exception as error:
        if connection is not None:
            connection.rollback()
            record_task(connection.cursor(), execution_id, "load_staging",
                        "raw_data_source.xlsx", "Staging_Raw_*",
                        started, "FAILED")
            connection.commit()
        logger.exception("Staging failed")
        return {"success": False, "error": str(error)}

    finally:
        if connection is not None:
            connection.close()


def run_validation(execution_id, logger):
    started = datetime.now()
    connection = None
    rows_read = 0
    invalid_rows = 0

    try:
        connection = utils.connect_to_database()
        cursor = connection.cursor()

        for table in VALIDATORS:
            cursor.execute(f"SELECT * FROM dbo.[{table}]")
            columns = [column[0] for column in cursor.description]

            for values in cursor.fetchall():
                row = dict(zip(columns, values))
                rows_read += 1

                try:
                    validate_staging_row(table, row)
                except ValidationError as error:
                    invalid_rows += 1
                    for issue in error.errors():
                        field = ".".join(str(part) for part in issue["loc"])
                        logger.error(
                            "%s row=%s field=%s: %s",
                            table, row["staging_raw_id_sk"],
                            field, issue["msg"],
                        )

        if invalid_rows:
            raise ValueError(f"{invalid_rows} invalid staging rows")

        record_task(cursor, execution_id, "validate_staging",
                    "Staging_Raw_*", None, started, "SUCCESS",
                    rows_read=rows_read)
        connection.commit()
        logger.info("Validated %s staging rows", rows_read)
        return {"success": True}

    except Exception as error:
        if connection is not None:
            connection.rollback()
            record_task(connection.cursor(), execution_id,
                        "validate_staging", "Staging_Raw_*", None,
                        started, "FAILED", rows_read=rows_read,
                        rows_quarantined=invalid_rows)
            connection.commit()
        logger.exception("Staging validation failed")
        return {"success": False, "error": str(error)}

    finally:
        if connection is not None:
            connection.close()


def snapshot(cursor, table):
    rows = cursor.execute(f"SELECT * FROM dbo.[{table}]").fetchall()
    return {row[0]: tuple(row)[1:] for row in rows}


def run_sql_task(execution_id, logger, filename, target, source,
                 start_date=None, end_date=None):
    started = datetime.now()
    connection = None
    rows_read = 0

    try:
        connection = utils.connect_to_database()
        cursor = connection.cursor()

        rows_read = cursor.execute(
            f"SELECT COUNT(*) FROM dbo.[{source}]"
        ).fetchone()[0]
        before = snapshot(cursor, target)

        history_table = target + "History" if target in (
            "DimRegion", "DimTerritories"
        ) else None
        history_before = snapshot(cursor, history_table) if history_table else {}

        parameters = {}
        if start_date is not None:
            parameters["start_date"] = start_date
            parameters["end_date"] = end_date

        utils.execute_sql_file(cursor, filename, target, **parameters)

        after = snapshot(cursor, target)
        history_after = snapshot(cursor, history_table) if history_table else {}

        inserted = len(after.keys() - before.keys())
        inserted += len(history_after.keys() - history_before.keys())
        updated = sum(before[key] != after[key]
                      for key in before.keys() & after.keys())
        deleted = len(before.keys() - after.keys())
        quarantined = inserted if target == "fact_error" else 0

        record_task(cursor, execution_id, filename,
                    source, target, started, "SUCCESS",
                    rows_read, inserted, updated, deleted, quarantined)
        connection.commit()
        logger.info("%s completed: %s inserted, %s updated",
                    filename, inserted, updated)
        return {"success": True}

    except Exception as error:
        if connection is not None:
            connection.rollback()
            record_task(connection.cursor(), execution_id, filename,
                        source, target, started, "FAILED",
                        rows_read=rows_read)
            connection.commit()
        logger.exception("%s failed", filename)
        return {"success": False, "error": str(error)}

    finally:
        if connection is not None:
            connection.close()