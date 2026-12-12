USE [ORDER_DDS];
GO

CREATE SEQUENCE dbo.Seq_Dim_SOR AS BIGINT
    START WITH 1 INCREMENT BY 1;

CREATE TABLE dbo.Dim_SOR (
    SOR_SK BIGINT NOT NULL PRIMARY KEY
        DEFAULT (NEXT VALUE FOR dbo.Seq_Dim_SOR),
    source_table_name SYSNAME NOT NULL UNIQUE
);

INSERT INTO dbo.Dim_SOR (source_table_name)
VALUES
    (N'dbo.Staging_Raw_Categories'),
    (N'dbo.Staging_Raw_Customers'),
    (N'dbo.Staging_Raw_Employees'),
    (N'dbo.Staging_Raw_OrderDetails'),
    (N'dbo.Staging_Raw_Orders'),
    (N'dbo.Staging_Raw_Products'),
    (N'dbo.Staging_Raw_Region'),
    (N'dbo.Staging_Raw_Shippers'),
    (N'dbo.Staging_Raw_Suppliers'),
    (N'dbo.Staging_Raw_Territories');
GO

CREATE SCHEMA audit;
GO

CREATE TABLE audit.pipeline_runs (
    execution_id UNIQUEIDENTIFIER PRIMARY KEY,
    start_date_param DATE NOT NULL,
    end_date_param DATE NOT NULL,
    started_at DATETIME2 NOT NULL,
    ended_at DATETIME2 NULL,
    status VARCHAR(10) NOT NULL,
    error_message NVARCHAR(MAX) NULL
);

CREATE TABLE audit.task_logs (
    task_log_id BIGINT IDENTITY(1,1) PRIMARY KEY,
    execution_id UNIQUEIDENTIFIER NOT NULL
        REFERENCES audit.pipeline_runs(execution_id),
    task_name NVARCHAR(150) NOT NULL,
    source_table NVARCHAR(256) NULL,
    target_table NVARCHAR(256) NULL,
    started_at DATETIME2 NOT NULL,
    ended_at DATETIME2 NULL,
    rows_read BIGINT NOT NULL DEFAULT 0,
    rows_inserted BIGINT NOT NULL DEFAULT 0,
    rows_updated BIGINT NOT NULL DEFAULT 0,
    rows_deleted BIGINT NOT NULL DEFAULT 0,
    rows_quarantined BIGINT NOT NULL DEFAULT 0,
    status VARCHAR(10) NOT NULL
);
GO

-- Categories: SCD1
CREATE SEQUENCE dbo.Seq_CategoryID_SK_durable AS BIGINT
    START WITH 1 INCREMENT BY 1;

CREATE TABLE dbo.DimCategories (
    CategoryID_SK_durable BIGINT NOT NULL PRIMARY KEY
        DEFAULT (NEXT VALUE FOR dbo.Seq_CategoryID_SK_durable),
    CategoryID_NK INT NOT NULL,
    CategoryName NVARCHAR(50),
    Description NVARCHAR(MAX),
    SOR_SK BIGINT NOT NULL REFERENCES dbo.Dim_SOR(SOR_SK),
    staging_raw_id_sk BIGINT NOT NULL
);

-- Customers: SCD2
CREATE SEQUENCE dbo.Seq_CustomerID_SK_durable AS BIGINT
    START WITH 1 INCREMENT BY 1;

CREATE TABLE dbo.DimCustomers (
    CustomerID_SK_table BIGINT IDENTITY(1,1) PRIMARY KEY,
    CustomerID_SK_durable BIGINT NOT NULL,
    CustomerID_NK NVARCHAR(10) NOT NULL,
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
    ValidFrom DATETIME2 NOT NULL,
    ValidTo DATETIME2 NULL,
    IsCurrent BIT NOT NULL,
    SOR_SK BIGINT NOT NULL REFERENCES dbo.Dim_SOR(SOR_SK),
    staging_raw_id_sk BIGINT NOT NULL
);

-- Products: SCD2
CREATE SEQUENCE dbo.Seq_ProductID_SK_durable AS BIGINT
    START WITH 1 INCREMENT BY 1;

CREATE TABLE dbo.DimProducts (
    ProductID_SK_table BIGINT IDENTITY(1,1) PRIMARY KEY,
    ProductID_SK_durable BIGINT NOT NULL,
    ProductID_NK INT NOT NULL,
    ProductName NVARCHAR(100),
    SupplierID_NK INT,
    CategoryID_NK INT,
    QuantityPerUnit NVARCHAR(100),
    UnitPrice DECIMAL(19,4),
    UnitsInStock INT,
    UnitsOnOrder INT,
    ReorderLevel INT,
    Discontinued BIT,
    ValidFrom DATETIME2 NOT NULL,
    ValidTo DATETIME2 NULL,
    IsCurrent BIT NOT NULL,
    SOR_SK BIGINT NOT NULL REFERENCES dbo.Dim_SOR(SOR_SK),
    staging_raw_id_sk BIGINT NOT NULL
);
GO

-- Employees: SCD1 with delete
CREATE SEQUENCE dbo.Seq_EmployeeID_SK_durable AS BIGINT
    START WITH 1 INCREMENT BY 1;

CREATE TABLE dbo.DimEmployees (
    EmployeeID_SK_durable BIGINT NOT NULL PRIMARY KEY
        DEFAULT (NEXT VALUE FOR dbo.Seq_EmployeeID_SK_durable),
    EmployeeID_NK INT NOT NULL,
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
    ReportsTo_NK INT,
    PhotoPath NVARCHAR(500),
    IsDeleted BIT NOT NULL DEFAULT 0,
    SOR_SK BIGINT NOT NULL REFERENCES dbo.Dim_SOR(SOR_SK),
    staging_raw_id_sk BIGINT NOT NULL
);

-- Shippers: SCD1 with delete
CREATE SEQUENCE dbo.Seq_ShipperID_SK_durable AS BIGINT
    START WITH 1 INCREMENT BY 1;

CREATE TABLE dbo.DimShippers (
    ShipperID_SK_durable BIGINT NOT NULL PRIMARY KEY
        DEFAULT (NEXT VALUE FOR dbo.Seq_ShipperID_SK_durable),
    ShipperID_NK INT NOT NULL,
    CompanyName NVARCHAR(100),
    Phone NVARCHAR(40),
    IsDeleted BIT NOT NULL DEFAULT 0,
    SOR_SK BIGINT NOT NULL REFERENCES dbo.Dim_SOR(SOR_SK),
    staging_raw_id_sk BIGINT NOT NULL
);

-- Suppliers: SCD3 with delete
CREATE SEQUENCE dbo.Seq_SupplierID_SK_durable AS BIGINT
    START WITH 1 INCREMENT BY 1;

CREATE TABLE dbo.DimSuppliers (
    SupplierID_SK_durable BIGINT NOT NULL PRIMARY KEY
        DEFAULT (NEXT VALUE FOR dbo.Seq_SupplierID_SK_durable),
    SupplierID_NK INT NOT NULL,
    CompanyName NVARCHAR(100),
    CompanyName_Prev1 NVARCHAR(100),
    CompanyName_Prev1_ValidTo DATETIME2 NULL,
    ContactName NVARCHAR(100),
    ContactTitle NVARCHAR(100),
    Address NVARCHAR(250),
    City NVARCHAR(100),
    Region NVARCHAR(100),
    PostalCode NVARCHAR(20),
    Country NVARCHAR(100),
    Phone NVARCHAR(40),
    Fax NVARCHAR(40),
    HomePage NVARCHAR(MAX),
    IsDeleted BIT NOT NULL DEFAULT 0,
    SOR_SK BIGINT NOT NULL REFERENCES dbo.Dim_SOR(SOR_SK),
    staging_raw_id_sk BIGINT NOT NULL
);
GO

-- Region: SCD4
CREATE SEQUENCE dbo.Seq_RegionID_SK_durable AS BIGINT
    START WITH 1 INCREMENT BY 1;

CREATE TABLE dbo.DimRegion (
    RegionID_SK_durable BIGINT NOT NULL PRIMARY KEY
        DEFAULT (NEXT VALUE FOR dbo.Seq_RegionID_SK_durable),
    RegionID_NK INT NOT NULL,
    RegionDescription NVARCHAR(100),
    RegionCategory NVARCHAR(100),
    RegionImportance NVARCHAR(100),
    ValidFrom DATETIME2 NOT NULL,
    SOR_SK BIGINT NOT NULL REFERENCES dbo.Dim_SOR(SOR_SK),
    staging_raw_id_sk BIGINT NOT NULL
);

CREATE TABLE dbo.DimRegionHistory (
    RegionID_SK_table BIGINT IDENTITY(1,1) PRIMARY KEY,
    RegionID_SK_durable BIGINT NOT NULL
        REFERENCES dbo.DimRegion(RegionID_SK_durable),
    RegionID_NK INT NOT NULL,
    RegionDescription NVARCHAR(100),
    RegionCategory NVARCHAR(100),
    RegionImportance NVARCHAR(100),
    ValidFrom DATETIME2 NOT NULL,
    ValidTo DATETIME2 NOT NULL,
    SOR_SK BIGINT NOT NULL REFERENCES dbo.Dim_SOR(SOR_SK),
    staging_raw_id_sk BIGINT NOT NULL
);

-- Territories: SCD4
CREATE SEQUENCE dbo.Seq_TerritoryID_SK_durable AS BIGINT
    START WITH 1 INCREMENT BY 1;

CREATE TABLE dbo.DimTerritories (
    TerritoryID_SK_durable BIGINT NOT NULL PRIMARY KEY
        DEFAULT (NEXT VALUE FOR dbo.Seq_TerritoryID_SK_durable),
    TerritoryID_NK NVARCHAR(20) NOT NULL,
    TerritoryDescription NVARCHAR(100),
    TerritoryCode NVARCHAR(20),
    RegionID_NK INT,
    ValidFrom DATETIME2 NOT NULL,
    SOR_SK BIGINT NOT NULL REFERENCES dbo.Dim_SOR(SOR_SK),
    staging_raw_id_sk BIGINT NOT NULL
);

CREATE TABLE dbo.DimTerritoriesHistory (
    TerritoryID_SK_table BIGINT IDENTITY(1,1) PRIMARY KEY,
    TerritoryID_SK_durable BIGINT NOT NULL
        REFERENCES dbo.DimTerritories(TerritoryID_SK_durable),
    TerritoryID_NK NVARCHAR(20) NOT NULL,
    TerritoryDescription NVARCHAR(100),
    TerritoryCode NVARCHAR(20),
    RegionID_NK INT,
    ValidFrom DATETIME2 NOT NULL,
    ValidTo DATETIME2 NOT NULL,
    SOR_SK BIGINT NOT NULL REFERENCES dbo.Dim_SOR(SOR_SK),
    staging_raw_id_sk BIGINT NOT NULL
);
GO

CREATE SEQUENCE dbo.Seq_FactOrders_SK AS BIGINT
    START WITH 1 INCREMENT BY 1;

CREATE TABLE dbo.FactOrders (
    FactOrders_SK BIGINT NOT NULL PRIMARY KEY
        DEFAULT (NEXT VALUE FOR dbo.Seq_FactOrders_SK),
    SnapshotDate DATE NOT NULL,
    OrderID_NK INT NOT NULL,
    ProductID_NK INT NOT NULL,
    OrderDate DATE NOT NULL,
    RequiredDate DATE NULL,
    ShippedDate DATE NULL,

    CustomerID_SK_table BIGINT NOT NULL
        REFERENCES dbo.DimCustomers(CustomerID_SK_table),
    ProductID_SK_table BIGINT NOT NULL
        REFERENCES dbo.DimProducts(ProductID_SK_table),
    EmployeeID_SK_durable BIGINT NOT NULL
        REFERENCES dbo.DimEmployees(EmployeeID_SK_durable),
    ShipperID_SK_durable BIGINT NOT NULL
        REFERENCES dbo.DimShippers(ShipperID_SK_durable),
    TerritoryID_SK_durable BIGINT NOT NULL
        REFERENCES dbo.DimTerritories(TerritoryID_SK_durable),

    UnitPrice DECIMAL(19,4) NOT NULL,
    Quantity INT NOT NULL,
    Discount DECIMAL(9,6) NOT NULL,
    SOR_SK BIGINT NOT NULL REFERENCES dbo.Dim_SOR(SOR_SK),
    staging_raw_id_sk BIGINT NOT NULL,

    UNIQUE (SnapshotDate, OrderID_NK, ProductID_NK)
);

CREATE SEQUENCE dbo.Seq_fact_error_sk AS BIGINT
    START WITH 1 INCREMENT BY 1;

CREATE TABLE dbo.fact_error (
    fact_error_sk BIGINT NOT NULL PRIMARY KEY
        DEFAULT (NEXT VALUE FOR dbo.Seq_fact_error_sk),
    execution_id UNIQUEIDENTIFIER NULL
        REFERENCES audit.pipeline_runs(execution_id),
    SnapshotDate DATE NOT NULL,
    OrderID_NK INT NULL,
    ProductID_NK INT NULL,
    OrderDate DATE NULL,
    SOR_SK BIGINT NOT NULL REFERENCES dbo.Dim_SOR(SOR_SK),
    staging_raw_id_sk BIGINT NOT NULL,
    error_reason NVARCHAR(1000) NOT NULL,

    UNIQUE (SnapshotDate, SOR_SK, staging_raw_id_sk)
);
GO
