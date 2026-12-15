SET NOCOUNT ON;
BEGIN
    ;WITH latest_orders AS (
        SELECT
            OrderID,
            CustomerID,
            EmployeeID,
            OrderDate,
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
            sor.SOR_SK,
            details.staging_raw_id_sk,
            CASE
                WHEN orders.OrderID IS NULL THEN N'Order not found in Staging_Raw_Orders'
                WHEN customers.CustomerID_SK_table IS NULL THEN N'Missing or unknown CustomerID'
                WHEN products.ProductID_SK_table IS NULL THEN N'Missing or unknown ProductID'
                WHEN employees.EmployeeID_SK_durable IS NULL THEN N'Missing or unknown EmployeeID'
                WHEN shippers.ShipperID_SK_durable IS NULL THEN N'Missing or unknown ShipVia'
                WHEN territories.TerritoryID_SK_durable IS NULL THEN N'Missing or unknown TerritoryID'
            END AS error_reason
        FROM latest_order_details AS details
        LEFT JOIN latest_orders AS orders
            ON orders.OrderID = details.OrderID
           AND orders.row_number = 1
        LEFT JOIN dbo.DimCustomers AS customers
            ON customers.CustomerID_NK = orders.CustomerID
           AND customers.IsCurrent = 1
        LEFT JOIN dbo.DimProducts AS products
            ON products.ProductID_NK = details.ProductID
           AND products.IsCurrent = 1
        LEFT JOIN dbo.DimEmployees AS employees
            ON employees.EmployeeID_NK = orders.EmployeeID
        LEFT JOIN dbo.DimShippers AS shippers
            ON shippers.ShipperID_NK = orders.ShipVia
        LEFT JOIN dbo.DimTerritories AS territories
            ON territories.TerritoryID_NK = orders.TerritoryID
        JOIN dbo.Dim_SOR AS sor
            ON sor.source_table_name = N'dbo.Staging_Raw_OrderDetails'
        WHERE details.row_number = 1
          AND (orders.OrderDate IS NULL
               OR orders.OrderDate BETWEEN CAST('{start_date}' AS DATE) AND CAST('{end_date}' AS DATE))
          AND (orders.OrderID IS NULL
               OR customers.CustomerID_SK_table IS NULL
               OR products.ProductID_SK_table IS NULL
               OR employees.EmployeeID_SK_durable IS NULL
               OR shippers.ShipperID_SK_durable IS NULL
               OR territories.TerritoryID_SK_durable IS NULL)
    ) AS incoming
        ON target.SnapshotDate = incoming.SnapshotDate
       AND target.SOR_SK = incoming.SOR_SK
       AND target.staging_raw_id_sk = incoming.staging_raw_id_sk

    WHEN NOT MATCHED BY TARGET THEN
        INSERT (
            SnapshotDate,
            OrderID_NK,
            ProductID_NK,
            OrderDate,
            SOR_SK,
            staging_raw_id_sk,
            error_reason
        )
        VALUES (
            incoming.SnapshotDate,
            incoming.OrderID,
            incoming.ProductID,
            incoming.OrderDate,
            incoming.SOR_SK,
            incoming.staging_raw_id_sk,
            incoming.error_reason
        );
END;
