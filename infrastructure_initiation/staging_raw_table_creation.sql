USE [ORDER_DDS];
GO

CREATE TABLE dbo.Staging_Raw_Categories (
    staging_raw_id_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
    CategoryID INT,
    CategoryName NVARCHAR(50),
    Description NVARCHAR(MAX)
);

CREATE TABLE dbo.Staging_Raw_Customers (
    staging_raw_id_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
    CustomerID NVARCHAR(10),
    CompanyName NVARCHAR(100),
    ContactName NVARCHAR(100),
    ContactTitle NVARCHAR(100),
    Address NVARCHAR(250),
    City NVARCHAR(100),
    Region NVARCHAR(100),
    PostalCode NVARCHAR(20),
    Country NVARCHAR(100),
    Phone NVARCHAR(40),
    Fax NVARCHAR(40)
);

CREATE TABLE dbo.Staging_Raw_Employees (
    staging_raw_id_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
    EmployeeID INT,
    LastName NVARCHAR(100),
    FirstName NVARCHAR(100),
    Title NVARCHAR(100),
    TitleOfCourtesy NVARCHAR(40),
    BirthDate DATE,
    HireDate DATE,
    Address NVARCHAR(250),
    City NVARCHAR(100),
    Region NVARCHAR(100),
    PostalCode NVARCHAR(20),
    Country NVARCHAR(100),
    HomePhone NVARCHAR(40),
    Extension NVARCHAR(20),
    Notes NVARCHAR(MAX),
    ReportsTo INT,
    PhotoPath NVARCHAR(500)
);

CREATE TABLE dbo.Staging_Raw_OrderDetails (
    staging_raw_id_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
    OrderID INT,
    ProductID INT,
    UnitPrice DECIMAL(19,4),
    Quantity INT,
    Discount DECIMAL(9,6)
);

CREATE TABLE dbo.Staging_Raw_Orders (
    staging_raw_id_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
    OrderID INT,
    CustomerID NVARCHAR(10),
    EmployeeID INT,
    OrderDate DATE,
    RequiredDate DATE,
    ShippedDate DATE,
    ShipVia INT,
    Freight DECIMAL(19,4),
    ShipName NVARCHAR(100),
    ShipAddress NVARCHAR(250),
    ShipCity NVARCHAR(100),
    ShipRegion NVARCHAR(100),
    ShipPostalCode NVARCHAR(20),
    ShipCountry NVARCHAR(100),
    TerritoryID NVARCHAR(20)
);

CREATE TABLE dbo.Staging_Raw_Products (
    staging_raw_id_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
    ProductID INT,
    ProductName NVARCHAR(100),
    SupplierID INT,
    CategoryID INT,
    QuantityPerUnit NVARCHAR(100),
    UnitPrice DECIMAL(19,4),
    UnitsInStock INT,
    UnitsOnOrder INT,
    ReorderLevel INT,
    Discontinued BIT
);

CREATE TABLE dbo.Staging_Raw_Region (
    staging_raw_id_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
    RegionID INT,
    RegionDescription NVARCHAR(100),
    RegionCategory NVARCHAR(100),
    RegionImportance NVARCHAR(100)
);

CREATE TABLE dbo.Staging_Raw_Shippers (
    staging_raw_id_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
    ShipperID INT,
    CompanyName NVARCHAR(100),
    Phone NVARCHAR(40)
);

CREATE TABLE dbo.Staging_Raw_Suppliers (
    staging_raw_id_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
    SupplierID INT,
    CompanyName NVARCHAR(100),
    ContactName NVARCHAR(100),
    ContactTitle NVARCHAR(100),
    Address NVARCHAR(250),
    City NVARCHAR(100),
    Region NVARCHAR(100),
    PostalCode NVARCHAR(20),
    Country NVARCHAR(100),
    Phone NVARCHAR(40),
    Fax NVARCHAR(40),
    HomePage NVARCHAR(MAX)
);

CREATE TABLE dbo.Staging_Raw_Territories (
    staging_raw_id_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
    TerritoryID NVARCHAR(20),
    TerritoryDescription NVARCHAR(100),
    TerritoryCode NVARCHAR(20),
    RegionID INT
);
GO
