import os
from contextlib import closing
from getpass import getpass
from pathlib import Path

import openpyxl
import pyodbc


def main():
    file_path = Path.home() / "Downloads" / "raw_data_source.xlsx"
    password = os.environ.get("MSSQL_SA_PASSWORD") or getpass("SQL Server password: ")
    password = password.replace("}", "}}")

    connection_string = (
        "DRIVER={ODBC Driver 18 for SQL Server};"
        "SERVER=localhost,1433;DATABASE=ORDER_DDS;UID=sa;"
        f"PWD={{{password}}};Encrypt=yes;TrustServerCertificate=yes;"
    )

    with closing(openpyxl.load_workbook(file_path, read_only=True, data_only=True)) as workbook:
        with closing(pyodbc.connect(connection_string)) as connection:
            cursor = connection.cursor()
            inserted = 0

            for sheet in workbook.worksheets:
                table = "Staging_Raw_" + sheet.title
                table = "[" + table.replace("]", "]]") + "]"
                sheet_rows = sheet.iter_rows(values_only=True)
                headers = next(sheet_rows)
                rows = [row for row in sheet_rows if any(value is not None for value in row)]

                existing = cursor.execute(f"SELECT COUNT(*) FROM dbo.{table}").fetchone()[0]

                if existing == len(rows):
                    print(f"{sheet.title}: kept {existing} existing rows")
                    continue

                if existing:
                    raise ValueError(f"{sheet.title} has {existing} rows, expected {len(rows)}.")

                columns = ", ".join("[" + name.replace("]", "]]") + "]" for name in headers)
                placeholders = ", ".join("?" for _ in headers)
                query = f"INSERT INTO dbo.{table} ({columns}) VALUES ({placeholders})"

                cursor.executemany(query, rows)
                inserted += len(rows)

            connection.commit()
            print(f"Loaded {inserted} new rows.")


if __name__ == "__main__":
    main()