SET NOCOUNT ON;
BEGIN
    DECLARE @region_history TABLE (
        RegionID_SK_durable BIGINT,
        RegionID_NK INT,
        RegionDescription NVARCHAR(100),
        RegionCategory NVARCHAR(100),
        RegionImportance NVARCHAR(100),
        ValidFrom DATETIME2,
        SOR_SK BIGINT,
        staging_raw_id_sk BIGINT
    );

    ;WITH latest_region AS (
        SELECT
            staging_raw_id_sk,
            RegionID,
            RegionDescription,
            RegionCategory,
            RegionImportance,
            ROW_NUMBER() OVER (
                PARTITION BY RegionID
                ORDER BY staging_raw_id_sk DESC
            ) AS row_number
        FROM dbo.Staging_Raw_Region
    )
    MERGE [{db}].[{schema}].[{table}] AS target
    USING (
        SELECT
            source.*,
            sor.SOR_SK
        FROM latest_region AS source
        JOIN dbo.Dim_SOR AS sor
            ON sor.source_table_name = N'dbo.Staging_Raw_Region'
        WHERE source.row_number = 1
          AND source.RegionID > 0
    ) AS incoming
        ON target.RegionID_NK = incoming.RegionID
       AND target.SOR_SK = incoming.SOR_SK

    WHEN MATCHED AND (
           ISNULL(target.RegionDescription, N'') <> ISNULL(incoming.RegionDescription, N'')
        OR ISNULL(target.RegionCategory, N'') <> ISNULL(incoming.RegionCategory, N'')
        OR ISNULL(target.RegionImportance, N'') <> ISNULL(incoming.RegionImportance, N'')
    )
    THEN UPDATE SET
        RegionDescription = incoming.RegionDescription,
        RegionCategory = incoming.RegionCategory,
        RegionImportance = incoming.RegionImportance,
        ValidFrom = SYSDATETIME(),
        staging_raw_id_sk = incoming.staging_raw_id_sk

    WHEN NOT MATCHED BY TARGET THEN
        INSERT (
            RegionID_NK,
            RegionDescription,
            RegionCategory,
            RegionImportance,
            ValidFrom,
            SOR_SK,
            staging_raw_id_sk
        )
        VALUES (
            incoming.RegionID,
            incoming.RegionDescription,
            incoming.RegionCategory,
            incoming.RegionImportance,
            SYSDATETIME(),
            incoming.SOR_SK,
            incoming.staging_raw_id_sk
        )

    OUTPUT
        DELETED.RegionID_SK_durable,
        DELETED.RegionID_NK,
        DELETED.RegionDescription,
        DELETED.RegionCategory,
        DELETED.RegionImportance,
        DELETED.ValidFrom,
        DELETED.SOR_SK,
        DELETED.staging_raw_id_sk
    INTO @region_history (
        RegionID_SK_durable,
        RegionID_NK,
        RegionDescription,
        RegionCategory,
        RegionImportance,
        ValidFrom,
        SOR_SK,
        staging_raw_id_sk
    );

    -- Only updated rows have old values; inserted rows come back as NULL.
    INSERT INTO [{db}].[{schema}].[{table}History] (
        RegionID_SK_durable,
        RegionID_NK,
        RegionDescription,
        RegionCategory,
        RegionImportance,
        ValidFrom,
        ValidTo,
        SOR_SK,
        staging_raw_id_sk
    )
    SELECT
        RegionID_SK_durable,
        RegionID_NK,
        RegionDescription,
        RegionCategory,
        RegionImportance,
        ValidFrom,
        SYSDATETIME(),
        SOR_SK,
        staging_raw_id_sk
    FROM @region_history
    WHERE RegionID_NK IS NOT NULL;
END;
