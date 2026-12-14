from datetime import date
from decimal import Decimal

import pytest
from pydantic import ValidationError

from pipeline_dimensional_data.validators import validate_staging_row


@pytest.mark.parametrize(
    "table_name, row, primary_keys",
    [
        (
            "Staging_Raw_Categories",
            {"CategoryID": 1, "CategoryName": "Beverages"},
            ("CategoryID",),
        ),
        ("Staging_Raw_Customers", {"CustomerID": "ALFKI"}, ("CustomerID",)),
        ("Staging_Raw_Employees", {"EmployeeID": 1}, ("EmployeeID",)),
        (
            "Staging_Raw_OrderDetails",
            {
                "OrderID": 10248,
                "ProductID": 11,
                "UnitPrice": Decimal("14.00"),
                "Quantity": 12,
                "Discount": Decimal("0"),
            },
            ("OrderID", "ProductID"),
        ),
        (
            "Staging_Raw_Orders",
            {"OrderID": 10248, "OrderDate": date(1996, 7, 4)},
            ("OrderID",),
        ),
        ("Staging_Raw_Products", {"ProductID": 11}, ("ProductID",)),
        ("Staging_Raw_Region", {"RegionID": 1}, ("RegionID",)),
        ("Staging_Raw_Shippers", {"ShipperID": 1}, ("ShipperID",)),
        ("Staging_Raw_Suppliers", {"SupplierID": 1}, ("SupplierID",)),
        ("Staging_Raw_Territories", {"TerritoryID": "01581"}, ("TerritoryID",)),
    ],
)
def test_valid_row_and_required_keys(table_name, row, primary_keys):
    validated = validate_staging_row(table_name, row)

    for key in primary_keys:
        assert getattr(validated, key) == row[key]
        with pytest.raises(ValidationError):
            validate_staging_row(table_name, {**row, key: None})


@pytest.mark.parametrize(
    "field, value",
    [
        ("ProductID", "11"),
        ("UnitPrice", Decimal("0")),
        ("Quantity", 0),
        ("Discount", Decimal("-0.01")),
        ("Discount", Decimal("1.01")),
    ],
)
def test_rejects_invalid_order_detail(field, value):
    row = {
        "OrderID": 10248,
        "ProductID": 11,
        "UnitPrice": Decimal("14.00"),
        "Quantity": 12,
        "Discount": Decimal("0"),
    }

    with pytest.raises(ValidationError):
        validate_staging_row("Staging_Raw_OrderDetails", {**row, field: value})


def test_rejects_shipping_before_order_date():
    row = {
        "OrderID": 10248,
        "OrderDate": date(1996, 7, 4),
        "ShippedDate": date(1996, 7, 3),
    }

    with pytest.raises(ValidationError):
        validate_staging_row("Staging_Raw_Orders", row)