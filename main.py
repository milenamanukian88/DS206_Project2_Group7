import argparse
import sys
from datetime import date

from pipeline_dimensional_data.flow import DimensionalDataFlow


def parse_date(value):
    try:
        return date.fromisoformat(value)
    except ValueError:
        raise argparse.ArgumentTypeError("Use YYYY-MM-DD")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--start_date", required=True, type=parse_date)
    parser.add_argument("--end_date", required=True, type=parse_date)
    args = parser.parse_args()

    if args.start_date > args.end_date:
        parser.error("start_date must be on or before end_date")

    flow = DimensionalDataFlow()
    result = flow.exec(str(args.start_date), str(args.end_date))

    if result["success"]:
        print(f"Pipeline completed. execution_id={result['execution_id']}")
        return 0

    print(f"Pipeline failed: {result['error']}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())