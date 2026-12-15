SET NOCOUNT ON;
BEGIN
    ;WITH latest_products AS (
        SELECT
            staging_raw_id_sk,
            ProductID,
            ProductName,
            SupplierID,
            CategoryID,
            QuantityPerUnit,
            UnitPrice,
            UnitsInStock,
            UnitsOnOrder,
            ReorderLevel,
            Discontinued,
            ROW_NUMBER() OVER (
                PARTITION BY ProductID
                ORDER BY staging_raw_id_sk DESC
            ) AS row_number
        FROM dbo.Staging_Raw_Products
    )
    SELECT
        source.*,
        sor.SOR_SK
    INTO #incoming_products
    FROM latest_products AS source
    JOIN dbo.Dim_SOR AS sor
        ON sor.source_table_name = N'dbo.Staging_Raw_Products'
    WHERE source.row_number = 1
      AND source.ProductID > 0;

    -- Step 1: expire the current version when an attribute changed
    UPDATE target
    SET target.ValidTo = SYSDATETIME(),
        target.IsCurrent = 0
    FROM [{db}].[{schema}].[{table}] AS target
    JOIN #incoming_products AS incoming
        ON target.ProductID_NK = incoming.ProductID
       AND target.SOR_SK = incoming.SOR_SK
       AND target.IsCurrent = 1
    WHERE ISNULL(target.ProductName, N'') <> ISNULL(incoming.ProductName, N'')
       OR ISNULL(target.SupplierID_NK, -1) <> ISNULL(incoming.SupplierID, -1)
       OR ISNULL(target.CategoryID_NK, -1) <> ISNULL(incoming.CategoryID, -1)
       OR ISNULL(target.QuantityPerUnit, N'') <> ISNULL(incoming.QuantityPerUnit, N'')
       OR ISNULL(target.UnitPrice, -1) <> ISNULL(incoming.UnitPrice, -1)
       OR ISNULL(target.UnitsInStock, -1) <> ISNULL(incoming.UnitsInStock, -1)
       OR ISNULL(target.UnitsOnOrder, -1) <> ISNULL(incoming.UnitsOnOrder, -1)
       OR ISNULL(target.ReorderLevel, -1) <> ISNULL(incoming.ReorderLevel, -1)
       OR ISNULL(target.Discontinued, 0) <> ISNULL(incoming.Discontinued, 0);

    -- Step 2: insert brand new products (new durable key)
    INSERT INTO [{db}].[{schema}].[{table}] (
        ProductID_SK_durable,
        ProductID_NK,
        ProductName,
        SupplierID_NK,
        CategoryID_NK,
        QuantityPerUnit,
        UnitPrice,
        UnitsInStock,
        UnitsOnOrder,
        ReorderLevel,
        Discontinued,
        ValidFrom,
        ValidTo,
        IsCurrent,
        SOR_SK,
        staging_raw_id_sk
    )
    SELECT
        NEXT VALUE FOR [{schema}].Seq_ProductID_SK_durable,
        incoming.ProductID,
        incoming.ProductName,
        incoming.SupplierID,
        incoming.CategoryID,
        incoming.QuantityPerUnit,
        incoming.UnitPrice,
        incoming.UnitsInStock,
        incoming.UnitsOnOrder,
        incoming.ReorderLevel,
        incoming.Discontinued,
        SYSDATETIME(),
        NULL,
        1,
        incoming.SOR_SK,
        incoming.staging_raw_id_sk
    FROM #incoming_products AS incoming
    LEFT JOIN [{db}].[{schema}].[{table}] AS existing
        ON existing.ProductID_NK = incoming.ProductID
       AND existing.SOR_SK = incoming.SOR_SK
    WHERE existing.ProductID_NK IS NULL;

    -- Step 3: insert a new version for expired products (same durable key)
    INSERT INTO [{db}].[{schema}].[{table}] (
        ProductID_SK_durable,
        ProductID_NK,
        ProductName,
        SupplierID_NK,
        CategoryID_NK,
        QuantityPerUnit,
        UnitPrice,
        UnitsInStock,
        UnitsOnOrder,
        ReorderLevel,
        Discontinued,
        ValidFrom,
        ValidTo,
        IsCurrent,
        SOR_SK,
        staging_raw_id_sk
    )
    SELECT
        previous.ProductID_SK_durable,
        incoming.ProductID,
        incoming.ProductName,
        incoming.SupplierID,
        incoming.CategoryID,
        incoming.QuantityPerUnit,
        incoming.UnitPrice,
        incoming.UnitsInStock,
        incoming.UnitsOnOrder,
        incoming.ReorderLevel,
        incoming.Discontinued,
        SYSDATETIME(),
        NULL,
        1,
        incoming.SOR_SK,
        incoming.staging_raw_id_sk
    FROM #incoming_products AS incoming
    JOIN (
        SELECT
            ProductID_NK,
            SOR_SK,
            ProductID_SK_durable,
            ROW_NUMBER() OVER (
                PARTITION BY ProductID_NK, SOR_SK
                ORDER BY ProductID_SK_table DESC
            ) AS row_number
        FROM [{db}].[{schema}].[{table}]
    ) AS previous
        ON previous.ProductID_NK = incoming.ProductID
       AND previous.SOR_SK = incoming.SOR_SK
       AND previous.row_number = 1
    WHERE NOT EXISTS (
        SELECT 1
        FROM [{db}].[{schema}].[{table}] AS current_version
        WHERE current_version.ProductID_NK = incoming.ProductID
          AND current_version.SOR_SK = incoming.SOR_SK
          AND current_version.IsCurrent = 1
    );

    DROP TABLE #incoming_products;
END;
