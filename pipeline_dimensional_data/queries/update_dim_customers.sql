SET NOCOUNT ON;
BEGIN
    ;WITH latest_customers AS (
        SELECT
            staging_raw_id_sk,
            CustomerID,
            CompanyName,
            ContactName,
            ContactTitle,
            Address,
            City,
            Region,
            PostalCode,
            Country,
            Phone,
            Fax,
            ROW_NUMBER() OVER (
                PARTITION BY CustomerID
                ORDER BY staging_raw_id_sk DESC
            ) AS row_number
        FROM dbo.Staging_Raw_Customers
    )
    SELECT
        source.*,
        sor.SOR_SK
    INTO #incoming_customers
    FROM latest_customers AS source
    JOIN dbo.Dim_SOR AS sor
        ON sor.source_table_name = N'dbo.Staging_Raw_Customers'
    WHERE source.row_number = 1
      AND NULLIF(TRIM(source.CustomerID), N'') IS NOT NULL;

    -- Step 1: expire the current version when an attribute changed
    UPDATE target
    SET target.ValidTo = SYSDATETIME(),
        target.IsCurrent = 0
    FROM [{db}].[{schema}].[{table}] AS target
    JOIN #incoming_customers AS incoming
        ON target.CustomerID_NK = incoming.CustomerID
       AND target.SOR_SK = incoming.SOR_SK
       AND target.IsCurrent = 1
    WHERE ISNULL(target.CompanyName, N'') <> ISNULL(incoming.CompanyName, N'')
       OR ISNULL(target.ContactName, N'') <> ISNULL(incoming.ContactName, N'')
       OR ISNULL(target.ContactTitle, N'') <> ISNULL(incoming.ContactTitle, N'')
       OR ISNULL(target.Address, N'') <> ISNULL(incoming.Address, N'')
       OR ISNULL(target.City, N'') <> ISNULL(incoming.City, N'')
       OR ISNULL(target.Region, N'') <> ISNULL(incoming.Region, N'')
       OR ISNULL(target.PostalCode, N'') <> ISNULL(incoming.PostalCode, N'')
       OR ISNULL(target.Country, N'') <> ISNULL(incoming.Country, N'')
       OR ISNULL(target.Phone, N'') <> ISNULL(incoming.Phone, N'')
       OR ISNULL(target.Fax, N'') <> ISNULL(incoming.Fax, N'');

    -- Step 2: insert brand new customers (new durable key)
    INSERT INTO [{db}].[{schema}].[{table}] (
        CustomerID_SK_durable,
        CustomerID_NK,
        CompanyName,
        ContactName,
        ContactTitle,
        Address,
        City,
        Region,
        PostalCode,
        Country,
        Phone,
        Fax,
        ValidFrom,
        ValidTo,
        IsCurrent,
        SOR_SK,
        staging_raw_id_sk
    )
    SELECT
        NEXT VALUE FOR [{schema}].Seq_CustomerID_SK_durable,
        incoming.CustomerID,
        incoming.CompanyName,
        incoming.ContactName,
        incoming.ContactTitle,
        incoming.Address,
        incoming.City,
        incoming.Region,
        incoming.PostalCode,
        incoming.Country,
        incoming.Phone,
        incoming.Fax,
        SYSDATETIME(),
        NULL,
        1,
        incoming.SOR_SK,
        incoming.staging_raw_id_sk
    FROM #incoming_customers AS incoming
    LEFT JOIN [{db}].[{schema}].[{table}] AS existing
        ON existing.CustomerID_NK = incoming.CustomerID
       AND existing.SOR_SK = incoming.SOR_SK
    WHERE existing.CustomerID_NK IS NULL;

    -- Step 3: insert a new version for expired customers (same durable key)
    INSERT INTO [{db}].[{schema}].[{table}] (
        CustomerID_SK_durable,
        CustomerID_NK,
        CompanyName,
        ContactName,
        ContactTitle,
        Address,
        City,
        Region,
        PostalCode,
        Country,
        Phone,
        Fax,
        ValidFrom,
        ValidTo,
        IsCurrent,
        SOR_SK,
        staging_raw_id_sk
    )
    SELECT
        previous.CustomerID_SK_durable,
        incoming.CustomerID,
        incoming.CompanyName,
        incoming.ContactName,
        incoming.ContactTitle,
        incoming.Address,
        incoming.City,
        incoming.Region,
        incoming.PostalCode,
        incoming.Country,
        incoming.Phone,
        incoming.Fax,
        SYSDATETIME(),
        NULL,
        1,
        incoming.SOR_SK,
        incoming.staging_raw_id_sk
    FROM #incoming_customers AS incoming
    JOIN (
        SELECT
            CustomerID_NK,
            SOR_SK,
            CustomerID_SK_durable,
            ROW_NUMBER() OVER (
                PARTITION BY CustomerID_NK, SOR_SK
                ORDER BY CustomerID_SK_table DESC
            ) AS row_number
        FROM [{db}].[{schema}].[{table}]
    ) AS previous
        ON previous.CustomerID_NK = incoming.CustomerID
       AND previous.SOR_SK = incoming.SOR_SK
       AND previous.row_number = 1
    WHERE NOT EXISTS (
        SELECT 1
        FROM [{db}].[{schema}].[{table}] AS current_version
        WHERE current_version.CustomerID_NK = incoming.CustomerID
          AND current_version.SOR_SK = incoming.SOR_SK
          AND current_version.IsCurrent = 1
    );

    DROP TABLE #incoming_customers;
END;
