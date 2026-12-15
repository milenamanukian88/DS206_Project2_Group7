import logging
from pathlib import Path


LOG_FILE = Path(__file__).resolve().parent / "logs" / "logs_dimensional_data_pipeline.txt"


def get_logger(execution_id):
    LOG_FILE.parent.mkdir(exist_ok=True)

    log = logging.getLogger(f"dimensional_data.{execution_id}")
    log.setLevel(logging.INFO)
    log.propagate = False

    if not log.handlers:
        handler = logging.FileHandler(LOG_FILE, encoding="utf-8")
        handler.setFormatter(
            logging.Formatter(
                "%(asctime)s %(levelname)s execution_id=%(execution_id)s %(message)s"
            )
        )
        log.addHandler(handler)

    return logging.LoggerAdapter(log, {"execution_id":str(execution_id)})