SET NOCOUNT ON;
BEGIN
    DECLARE @territory_history TABLE (
        TerritoryID_SK_durable BIGINT,
        TerritoryID_NK NVARCHAR(20),
        TerritoryDescription NVARCHAR(100),
        TerritoryCode NVARCHAR(20),
        RegionID_NK INT,
        ValidFrom DATETIME2,
        SOR_SK BIGINT,
        staging_raw_id_sk BIGINT
    );

    ;WITH latest_territories AS (
        SELECT
            staging_raw_id_sk,
            TerritoryID,
            TerritoryDescription,
            TerritoryCode,
            RegionID,
            ROW_NUMBER() OVER (
                PARTITION BY TerritoryID
                ORDER BY staging_raw_id_sk DESC
            ) AS row_number
        FROM dbo.Staging_Raw_Territories
    )
    MERGE [{db}].[{schema}].[{table}] AS target
    USING (
        SELECT
            source.*,
            sor.SOR_SK
        FROM latest_territories AS source
        JOIN dbo.Dim_SOR AS sor
            ON sor.source_table_name = N'dbo.Staging_Raw_Territories'
        WHERE source.row_number = 1
          AND NULLIF(TRIM(source.TerritoryID), N'') IS NOT NULL
    ) AS incoming
        ON target.TerritoryID_NK = incoming.TerritoryID
       AND target.SOR_SK = incoming.SOR_SK

    WHEN MATCHED AND (
           ISNULL(target.TerritoryDescription, N'') <> ISNULL(incoming.TerritoryDescription, N'')
        OR ISNULL(target.TerritoryCode, N'') <> ISNULL(incoming.TerritoryCode, N'')
        OR ISNULL(target.RegionID_NK, -1) <> ISNULL(incoming.RegionID, -1)
    )
    THEN UPDATE SET
        TerritoryDescription = incoming.TerritoryDescription,
        TerritoryCode = incoming.TerritoryCode,
        RegionID_NK = incoming.RegionID,
        ValidFrom = SYSDATETIME(),
        staging_raw_id_sk = incoming.staging_raw_id_sk

    WHEN NOT MATCHED BY TARGET THEN
        INSERT (
            TerritoryID_NK,
            TerritoryDescription,
            TerritoryCode,
            RegionID_NK,
            ValidFrom,
            SOR_SK,
            staging_raw_id_sk
        )
        VALUES (
            incoming.TerritoryID,
            incoming.TerritoryDescription,
            incoming.TerritoryCode,
            incoming.RegionID,
            SYSDATETIME(),
            incoming.SOR_SK,
            incoming.staging_raw_id_sk
        )

    OUTPUT
        DELETED.TerritoryID_SK_durable,
        DELETED.TerritoryID_NK,
        DELETED.TerritoryDescription,
        DELETED.TerritoryCode,
        DELETED.RegionID_NK,
        DELETED.ValidFrom,
        DELETED.SOR_SK,
        DELETED.staging_raw_id_sk
    INTO @territory_history (
        TerritoryID_SK_durable,
        TerritoryID_NK,
        TerritoryDescription,
        TerritoryCode,
        RegionID_NK,
        ValidFrom,
        SOR_SK,
        staging_raw_id_sk
    );

    -- Only updated rows have old values; inserted rows come back as NULL.
    INSERT INTO [{db}].[{schema}].[{table}History] (
        TerritoryID_SK_durable,
        TerritoryID_NK,
        TerritoryDescription,
        TerritoryCode,
        RegionID_NK,
        ValidFrom,
        ValidTo,
        SOR_SK,
        staging_raw_id_sk
    )
    SELECT
        TerritoryID_SK_durable,
        TerritoryID_NK,
        TerritoryDescription,
        TerritoryCode,
        RegionID_NK,
        ValidFrom,
        SYSDATETIME(),
        SOR_SK,
        staging_raw_id_sk
    FROM @territory_history
    WHERE TerritoryID_NK IS NOT NULL;
END;
