BEGIN
    ;WITH latest_employees AS (
        SELECT
            staging_raw_id_sk,
            EmployeeID,
            LastName,
            FirstName,
            Title,
            TitleOfCourtesy,
            BirthDate,
            HireDate,
            Address,
            City,
            Region,
            PostalCode,
            Country,
            HomePhone,
            Extension,
            Notes,
            ReportsTo,
            PhotoPath,
            ROW_NUMBER() OVER (
                PARTITION BY EmployeeID
                ORDER BY staging_raw_id_sk DESC
            ) AS row_number
        FROM dbo.Staging_Raw_Employees
    )
    MERGE [{db}].[{schema}].[{table}] AS target
    USING (
        SELECT
            source.*,
            sor.SOR_SK
        FROM latest_employees AS source
        JOIN dbo.Dim_SOR AS sor
            ON sor.source_table_name = N'dbo.Staging_Raw_Employees'
        WHERE source.row_number = 1
          AND source.EmployeeID > 0
    ) AS incoming
        ON target.EmployeeID_NK = incoming.EmployeeID
       AND target.SOR_SK = incoming.SOR_SK

    WHEN MATCHED THEN
        UPDATE SET
            LastName = incoming.LastName,
            FirstName = incoming.FirstName,
            Title = incoming.Title,
            TitleOfCourtesy = incoming.TitleOfCourtesy,
            BirthDate = incoming.BirthDate,
            HireDate = incoming.HireDate,
            Address = incoming.Address,
            City = incoming.City,
            Region = incoming.Region,
            PostalCode = incoming.PostalCode,
            Country = incoming.Country,
            HomePhone = incoming.HomePhone,
            Extension = incoming.Extension,
            Notes = incoming.Notes,
            ReportsTo_NK = incoming.ReportsTo,
            PhotoPath = incoming.PhotoPath,
            IsDeleted = 0,
            staging_raw_id_sk = incoming.staging_raw_id_sk

    WHEN NOT MATCHED BY TARGET THEN
        INSERT (
            EmployeeID_NK,
            LastName,
            FirstName,
            Title,
            TitleOfCourtesy,
            BirthDate,
            HireDate,
            Address,
            City,
            Region,
            PostalCode,
            Country,
            HomePhone,
            Extension,
            Notes,
            ReportsTo_NK,
            PhotoPath,
            IsDeleted,
            SOR_SK,
            staging_raw_id_sk
        )
        VALUES (
            incoming.EmployeeID,
            incoming.LastName,
            incoming.FirstName,
            incoming.Title,
            incoming.TitleOfCourtesy,
            incoming.BirthDate,
            incoming.HireDate,
            incoming.Address,
            incoming.City,
            incoming.Region,
            incoming.PostalCode,
            incoming.Country,
            incoming.HomePhone,
            incoming.Extension,
            incoming.Notes,
            incoming.ReportsTo,
            incoming.PhotoPath,
            0,
            incoming.SOR_SK,
            incoming.staging_raw_id_sk
        )

    WHEN NOT MATCHED BY SOURCE AND target.IsDeleted = 0 THEN
        UPDATE SET IsDeleted = 1;
END;