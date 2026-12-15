BEGIN
    ;WITH latest_suppliers AS (
        SELECT
            staging_raw_id_sk,
            SupplierID,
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
            HomePage,
            ROW_NUMBER() OVER (
                PARTITION BY SupplierID
                ORDER BY staging_raw_id_sk DESC
            ) AS row_number
        FROM dbo.Staging_Raw_Suppliers
    )
    MERGE [{db}].[{schema}].[{table}] AS target
    USING (
        SELECT
            source.*,
            sor.SOR_SK
        FROM latest_suppliers AS source
        JOIN dbo.Dim_SOR AS sor
            ON sor.source_table_name = N'dbo.Staging_Raw_Suppliers'
        WHERE source.row_number = 1
          AND source.SupplierID > 0
          AND NULLIF(TRIM(source.CompanyName), N'') IS NOT NULL
    ) AS incoming
        ON target.SupplierID_NK = incoming.SupplierID
       AND target.SOR_SK = incoming.SOR_SK

    WHEN MATCHED THEN
        UPDATE SET
            CompanyName_Prev1 = CASE
                WHEN target.CompanyName <> incoming.CompanyName
                  OR (target.CompanyName IS NULL AND incoming.CompanyName IS NOT NULL)
                  OR (target.CompanyName IS NOT NULL AND incoming.CompanyName IS NULL)
                THEN target.CompanyName
                ELSE target.CompanyName_Prev1
            END,
            CompanyName_Prev1_ValidTo = CASE
                WHEN target.CompanyName <> incoming.CompanyName
                  OR (target.CompanyName IS NULL AND incoming.CompanyName IS NOT NULL)
                  OR (target.CompanyName IS NOT NULL AND incoming.CompanyName IS NULL)
                THEN SYSDATETIME()
                ELSE target.CompanyName_Prev1_ValidTo
            END,
            CompanyName = incoming.CompanyName,
            ContactName = incoming.ContactName,
            ContactTitle = incoming.ContactTitle,
            Address = incoming.Address,
            City = incoming.City,
            Region = incoming.Region,
            PostalCode = incoming.PostalCode,
            Country = incoming.Country,
            Phone = incoming.Phone,
            Fax = incoming.Fax,
            HomePage = incoming.HomePage,
            IsDeleted = 0,
            staging_raw_id_sk = incoming.staging_raw_id_sk

    WHEN NOT MATCHED BY TARGET THEN
        INSERT (
            SupplierID_NK,
            CompanyName,
            CompanyName_Prev1,
            CompanyName_Prev1_ValidTo,
            ContactName,
            ContactTitle,
            Address,
            City,
            Region,
            PostalCode,
            Country,
            Phone,
            Fax,
            HomePage,
            IsDeleted,
            SOR_SK,
            staging_raw_id_sk
        )
        VALUES (
            incoming.SupplierID,
            incoming.CompanyName,
            NULL,
            NULL,
            incoming.ContactName,
            incoming.ContactTitle,
            incoming.Address,
            incoming.City,
            incoming.Region,
            incoming.PostalCode,
            incoming.Country,
            incoming.Phone,
            incoming.Fax,
            incoming.HomePage,
            0,
            incoming.SOR_SK,
            incoming.staging_raw_id_sk
        )

    WHEN NOT MATCHED BY SOURCE AND target.IsDeleted = 0 THEN
        UPDATE SET IsDeleted = 1;
END;