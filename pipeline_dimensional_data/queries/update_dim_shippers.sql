BEGIN
    ;WITH latest_shippers AS (
        SELECT
            staging_raw_id_sk,
            ShipperID,
            CompanyName,
            Phone,
            ROW_NUMBER() OVER (
                PARTITION BY ShipperID
                ORDER BY staging_raw_id_sk DESC
            ) AS row_number
        FROM dbo.Staging_Raw_Shippers
    )
    MERGE [{db}].[{schema}].[{table}] AS target
    USING (
        SELECT
            source.staging_raw_id_sk,
            source.ShipperID,
            source.CompanyName,
            source.Phone,
            sor.SOR_SK
        FROM latest_shippers AS source
        JOIN dbo.Dim_SOR AS sor
            ON sor.source_table_name = N'dbo.Staging_Raw_Shippers'
        WHERE source.row_number = 1
          AND source.ShipperID > 0
    ) AS incoming
        ON target.ShipperID_NK = incoming.ShipperID
       AND target.SOR_SK = incoming.SOR_SK

    WHEN MATCHED THEN
        UPDATE SET
            CompanyName = incoming.CompanyName,
            Phone = incoming.Phone,
            IsDeleted = 0,
            staging_raw_id_sk = incoming.staging_raw_id_sk

    WHEN NOT MATCHED BY TARGET THEN
        INSERT (
            ShipperID_NK,
            CompanyName,
            Phone,
            IsDeleted,
            SOR_SK,
            staging_raw_id_sk
        )
        VALUES (
            incoming.ShipperID,
            incoming.CompanyName,
            incoming.Phone,
            0,
            incoming.SOR_SK,
            incoming.staging_raw_id_sk
        )

    WHEN NOT MATCHED BY SOURCE AND target.IsDeleted = 0 THEN
        UPDATE SET IsDeleted = 1;
END;