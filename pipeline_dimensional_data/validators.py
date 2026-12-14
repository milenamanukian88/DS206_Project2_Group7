from datetime import date
from decimal import Decimal
from typing import Annotated, Optional

from pydantic import BaseModel, ConfigDict, Field, model_validator


PositiveID = Annotated[int, Field(gt=0)]
NonNegativeInt = Annotated[int, Field(ge=0)]
NonBlankText = Annotated[str, Field(min_length=1, pattern=r"\S")]
PositivePrice = Annotated[Decimal, Field(gt=0)]
NonNegativeMoney = Annotated[Decimal, Field(ge=0)]
DiscountRate = Annotated[Decimal, Field(ge=0, le=1)]
ValidDate = Annotated[date, Field(ge=date(1900, 1, 1), le=date(2100, 12, 31))]


class StagingRow(BaseModel):
    model_config = ConfigDict(strict=True)

    staging_raw_id_sk: Optional[PositiveID] = None


class CategoryRow(StagingRow):
    CategoryID: PositiveID
    CategoryName: NonBlankText
    Description: Optional[str] = None


class CustomerRow(StagingRow):
    CustomerID: NonBlankText
    CompanyName: Optional[str] = None
    ContactName: Optional[str] = None
    ContactTitle: Optional[str] = None
    Address: Optional[str] = None
    City: Optional[str] = None
    Region: Optional[str] = None
    PostalCode: Optional[str] = None
    Country: Optional[str] = None
    Phone: Optional[str] = None
    Fax: Optional[str] = None


class EmployeeRow(StagingRow):
    EmployeeID: PositiveID
    LastName: Optional[str] = None
    FirstName: Optional[str] = None
    Title: Optional[str] = None
    TitleOfCourtesy: Optional[str] = None
    BirthDate: Optional[ValidDate] = None
    HireDate: Optional[ValidDate] = None
    Address: Optional[str] = None
    City: Optional[str] = None
    Region: Optional[str] = None
    PostalCode: Optional[str] = None
    Country: Optional[str] = None
    HomePhone: Optional[str] = None
    Extension: Optional[str] = None
    Notes: Optional[str] = None
    ReportsTo: Optional[PositiveID] = None
    PhotoPath: Optional[str] = None

    @model_validator(mode="after")
    def check_dates(self):
        if self.BirthDate and self.HireDate and self.HireDate < self.BirthDate:
            raise ValueError("HireDate cannot be before BirthDate.")
        return self


class OrderDetailRow(StagingRow):
    OrderID: PositiveID
    ProductID: PositiveID
    UnitPrice: PositivePrice
    Quantity: PositiveID
    Discount: DiscountRate


class OrderRow(StagingRow):
    OrderID: PositiveID
    CustomerID: Optional[NonBlankText] = None
    EmployeeID: Optional[PositiveID] = None
    OrderDate: ValidDate
    RequiredDate: Optional[ValidDate] = None
    ShippedDate: Optional[ValidDate] = None
    ShipVia: Optional[PositiveID] = None
    Freight: Optional[NonNegativeMoney] = None
    ShipName: Optional[str] = None
    ShipAddress: Optional[str] = None
    ShipCity: Optional[str] = None
    ShipRegion: Optional[str] = None
    ShipPostalCode: Optional[str] = None
    ShipCountry: Optional[str] = None
    TerritoryID: Optional[NonBlankText] = None

    @model_validator(mode="after")
    def check_dates(self):
        if self.RequiredDate and self.RequiredDate < self.OrderDate:
            raise ValueError("RequiredDate cannot be before OrderDate.")
        if self.ShippedDate and self.ShippedDate < self.OrderDate:
            raise ValueError("ShippedDate cannot be before OrderDate.")
        return self


class ProductRow(StagingRow):
    ProductID: PositiveID
    ProductName: Optional[str] = None
    SupplierID: Optional[PositiveID] = None
    CategoryID: Optional[PositiveID] = None
    QuantityPerUnit: Optional[str] = None
    UnitPrice: Optional[PositivePrice] = None
    UnitsInStock: Optional[NonNegativeInt] = None
    UnitsOnOrder: Optional[NonNegativeInt] = None
    ReorderLevel: Optional[NonNegativeInt] = None
    Discontinued: Optional[bool] = None


class RegionRow(StagingRow):
    RegionID: PositiveID
    RegionDescription: Optional[str] = None
    RegionCategory: Optional[str] = None
    RegionImportance: Optional[str] = None


class ShipperRow(StagingRow):
    ShipperID: PositiveID
    CompanyName: Optional[str] = None
    Phone: Optional[str] = None


class SupplierRow(StagingRow):
    SupplierID: PositiveID
    CompanyName: Optional[str] = None
    ContactName: Optional[str] = None
    ContactTitle: Optional[str] = None
    Address: Optional[str] = None
    City: Optional[str] = None
    Region: Optional[str] = None
    PostalCode: Optional[str] = None
    Country: Optional[str] = None
    Phone: Optional[str] = None
    Fax: Optional[str] = None
    HomePage: Optional[str] = None


class TerritoryRow(StagingRow):
    TerritoryID: NonBlankText
    TerritoryDescription: Optional[str] = None
    TerritoryCode: Optional[str] = None
    RegionID: Optional[PositiveID] = None


VALIDATORS = {
    "Staging_Raw_Categories": CategoryRow,
    "Staging_Raw_Customers": CustomerRow,
    "Staging_Raw_Employees": EmployeeRow,
    "Staging_Raw_OrderDetails": OrderDetailRow,
    "Staging_Raw_Orders": OrderRow,
    "Staging_Raw_Products": ProductRow,
    "Staging_Raw_Region": RegionRow,
    "Staging_Raw_Shippers": ShipperRow,
    "Staging_Raw_Suppliers": SupplierRow,
    "Staging_Raw_Territories": TerritoryRow,
}


def validate_staging_row(table_name, row):
    return VALIDATORS[table_name].model_validate(row)