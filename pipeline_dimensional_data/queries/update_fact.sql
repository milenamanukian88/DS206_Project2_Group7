SET NOCOUNT ON;
BEGIN
    ;WITH latest_orders AS (
        SELECT
            staging_raw_id_sk,
            OrderID,
            CustomerID,
            EmployeeID,
            OrderDate,
            RequiredDate,
            ShippedDate,
            ShipVia,
            TerritoryID,
            ROW_NUMBER() OVER (
                PARTITION BY OrderID
                ORDER BY staging_raw_id_sk DESC
            ) AS row_number
        FROM dbo.Staging_Raw_Orders
    ),
    latest_order_details AS (
        SELECT
            staging_raw_id_sk,
            OrderID,
            ProductID,
            UnitPrice,
            Quantity,
            Discount,
            ROW_NUMBER() OVER (
                PARTITION BY OrderID, ProductID
                ORDER BY staging_raw_id_sk DESC
            ) AS row_number
        FROM dbo.Staging_Raw_OrderDetails
    )
    MERGE [{db}].[{schema}].[{table}] AS target
    USING (
        SELECT
            CAST(SYSDATETIME() AS DATE) AS SnapshotDate,
            details.OrderID,
            details.ProductID,
            orders.OrderDate,
            orders.RequiredDate,
            orders.ShippedDate,
            customers.CustomerID_SK_table,
            products.ProductID_SK_table,
            employees.EmployeeID_SK_durable,
            shippers.ShipperID_SK_durable,
            territories.TerritoryID_SK_durable,
            details.UnitPrice,
            details.Quantity,
            details.Discount,
            sor.SOR_SK,
            details.staging_raw_id_sk
        FROM latest_order_details AS details
        JOIN latest_orders AS orders
            ON orders.OrderID = details.OrderID
           AND orders.row_number = 1
        JOIN dbo.DimCustomers AS customers
            ON customers.CustomerID_NK = orders.CustomerID
           AND customers.IsCurrent = 1
        JOIN dbo.DimProducts AS products
            ON products.ProductID_NK = details.ProductID
           AND products.IsCurrent = 1
        JOIN dbo.DimEmployees AS employees
            ON employees.EmployeeID_NK = orders.EmployeeID
        JOIN dbo.DimShippers AS shippers
            ON shippers.ShipperID_NK = orders.ShipVia
        JOIN dbo.DimTerritories AS territories
            ON territories.TerritoryID_NK = orders.TerritoryID
        JOIN dbo.Dim_SOR AS sor
            ON sor.source_table_name = N'dbo.Staging_Raw_OrderDetails'
        WHERE details.row_number = 1
          AND orders.OrderDate BETWEEN CAST('{start_date}' AS DATE) AND CAST('{end_date}' AS DATE)
    ) AS incoming
        ON target.SnapshotDate = incoming.SnapshotDate
       AND target.OrderID_NK = incoming.OrderID
       AND target.ProductID_NK = incoming.ProductID

    WHEN MATCHED AND (
           target.CustomerID_SK_table <> incoming.CustomerID_SK_table
        OR target.ProductID_SK_table <> incoming.ProductID_SK_table
        OR target.EmployeeID_SK_durable <> incoming.EmployeeID_SK_durable
        OR target.ShipperID_SK_durable <> incoming.ShipperID_SK_durable
        OR target.TerritoryID_SK_durable <> incoming.TerritoryID_SK_durable
        OR target.OrderDate <> incoming.OrderDate
        OR ISNULL(target.RequiredDate, '1900-01-01') <> ISNULL(incoming.RequiredDate, '1900-01-01')
        OR ISNULL(target.ShippedDate, '1900-01-01') <> ISNULL(incoming.ShippedDate, '1900-01-01')
        OR target.UnitPrice <> incoming.UnitPrice
        OR target.Quantity <> incoming.Quantity
        OR target.Discount <> incoming.Discount
    )
    THEN UPDATE SET
        OrderDate = incoming.OrderDate,
        RequiredDate = incoming.RequiredDate,
        ShippedDate = incoming.ShippedDate,
        CustomerID_SK_table = incoming.CustomerID_SK_table,
        ProductID_SK_table = incoming.ProductID_SK_table,
        EmployeeID_SK_durable = incoming.EmployeeID_SK_durable,
        ShipperID_SK_durable = incoming.ShipperID_SK_durable,
        TerritoryID_SK_durable = incoming.TerritoryID_SK_durable,
        UnitPrice = incoming.UnitPrice,
        Quantity = incoming.Quantity,
        Discount = incoming.Discount,
        staging_raw_id_sk = incoming.staging_raw_id_sk

    WHEN NOT MATCHED BY TARGET THEN
        INSERT (
            SnapshotDate,
            OrderID_NK,
            ProductID_NK,
            OrderDate,
            RequiredDate,
            ShippedDate,
            CustomerID_SK_table,
            ProductID_SK_table,
            EmployeeID_SK_durable,
            ShipperID_SK_durable,
            TerritoryID_SK_durable,
            UnitPrice,
            Quantity,
            Discount,
            SOR_SK,
            staging_raw_id_sk
        )
        VALUES (
            incoming.SnapshotDate,
            incoming.OrderID,
            incoming.ProductID,
            incoming.OrderDate,
            incoming.RequiredDate,
            incoming.ShippedDate,
            incoming.CustomerID_SK_table,
            incoming.ProductID_SK_table,
            incoming.EmployeeID_SK_durable,
            incoming.ShipperID_SK_durable,
            incoming.TerritoryID_SK_durable,
            incoming.UnitPrice,
            incoming.Quantity,
            incoming.Discount,
            incoming.SOR_SK,
            incoming.staging_raw_id_sk
        );
END;
