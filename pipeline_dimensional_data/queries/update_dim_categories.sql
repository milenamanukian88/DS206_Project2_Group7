BEGIN
    ;WITH latest_categories AS (
        SELECT
            staging_raw_id_sk,
            CategoryID,
            CategoryName,
            Description,
            ROW_NUMBER() OVER (
                PARTITION BY CategoryID
                ORDER BY staging_raw_id_sk DESC
            ) AS row_number
        FROM dbo.Staging_Raw_Categories
    )
    MERGE [{db}].[{schema}].[{table}] AS target
    USING (
        SELECT
            source.staging_raw_id_sk,
            source.CategoryID,
            source.CategoryName,
            source.Description,
            sor.SOR_SK
        FROM latest_categories AS source
        JOIN dbo.Dim_SOR AS sor
            ON sor.source_table_name = N'dbo.Staging_Raw_Categories'
        WHERE source.row_number = 1
          AND source.CategoryID > 0
          AND NULLIF(TRIM(source.CategoryName), N'') IS NOT NULL
    ) AS incoming
        ON target.CategoryID_NK = incoming.CategoryID
       AND target.SOR_SK = incoming.SOR_SK

    WHEN MATCHED AND (
           target.CategoryName IS NULL
        OR target.CategoryName <> incoming.CategoryName
        OR target.Description <> incoming.Description
        OR (target.Description IS NULL AND incoming.Description IS NOT NULL)
        OR (target.Description IS NOT NULL AND incoming.Description IS NULL)
        OR target.staging_raw_id_sk <> incoming.staging_raw_id_sk
    )
    THEN UPDATE SET
        CategoryName = incoming.CategoryName,
        Description = incoming.Description,
        staging_raw_id_sk = incoming.staging_raw_id_sk

    WHEN NOT MATCHED BY TARGET THEN
        INSERT (
            CategoryID_NK,
            CategoryName,
            Description,
            SOR_SK,
            staging_raw_id_sk
        )
        VALUES (
            incoming.CategoryID,
            incoming.CategoryName,
            incoming.Description,
            incoming.SOR_SK,
            incoming.staging_raw_id_sk
        );
END;