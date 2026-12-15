from datetime import datetime

import utils
from logger import get_logger
from pipeline_dimensional_data import tasks
from pipeline_dimensional_data.config import DIMENSION_QUERIES, FACT_QUERIES


class DimensionalDataFlow:
    def __init__(self):
        self.execution_id = utils.generate_execution_id()
        self.logger = get_logger(self.execution_id)

    def start_run(self, start_date, end_date):
        connection = utils.connect_to_database()
        try:
            connection.cursor().execute(
                """
                INSERT INTO audit.pipeline_runs
                    (execution_id, start_date_param, end_date_param,
                     started_at, status)
                VALUES (?, ?, ?, ?, 'RUNNING')
                """,
                self.execution_id, start_date, end_date, datetime.now(),
            )
            connection.commit()
        finally:
            connection.close()

    def finish_run(self, status, error_message=None):
        connection = utils.connect_to_database()
        try:
            connection.cursor().execute(
                """
                UPDATE audit.pipeline_runs
                SET ended_at = ?, status = ?, error_message = ?
                WHERE execution_id = ?
                """,
                datetime.now(), status, error_message, self.execution_id,
            )
            connection.commit()
        finally:
            connection.close()

    def exec(self, start_date, end_date):
        started = False

        try:
            self.start_run(start_date, end_date)
            started = True
            self.logger.info("Pipeline started")

            result = tasks.run_staging(self.execution_id, self.logger)
            if not result["success"]:
                raise RuntimeError(result["error"])

            result = tasks.run_validation(self.execution_id, self.logger)
            if not result["success"]:
                raise RuntimeError(result["error"])

            for filename, target, source in DIMENSION_QUERIES:
                result = tasks.run_sql_task(
                    self.execution_id, self.logger,
                    filename, target, source,
                )
                if not result["success"]:
                    raise RuntimeError(f"{filename}: {result['error']}")

            for filename, target in FACT_QUERIES:
                result = tasks.run_sql_task(
                    self.execution_id, self.logger,
                    filename, target, "Staging_Raw_OrderDetails",
                    start_date, end_date,
                )
                if not result["success"]:
                    raise RuntimeError(f"{filename}: {result['error']}")

            self.finish_run("SUCCESS")
            self.logger.info("Pipeline completed")
            return {"success": True, "execution_id": self.execution_id}

        except Exception as error:
            if started:
                self.finish_run("FAILED", str(error))
            self.logger.exception("Pipeline failed")
            return {
                "success": False,
                "execution_id": self.execution_id,
                "error": str(error),
            }