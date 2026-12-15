import utils


def run(cursor, filename, table):
    utils.execute_sql_file(cursor, filename, table)


def scalar(cursor, sql):
    return cursor.execute(sql).fetchone()[0]


def test_customers_scd2_keeps_history_and_rerun_adds_nothing(cursor):
    run(cursor, "update_dim_customers.sql", "DimCustomers")
    total = scalar(cursor, "SELECT COUNT(*) FROM dbo.DimCustomers")

    run(cursor, "update_dim_customers.sql", "DimCustomers")
    assert scalar(cursor, "SELECT COUNT(*) FROM dbo.DimCustomers") == total

    cursor.execute(
        "INSERT INTO dbo.Staging_Raw_Customers (CustomerID, CompanyName) "
        "VALUES ('ALFKI', 'Alfreds New Name')"
    )
    run(cursor, "update_dim_customers.sql", "DimCustomers")

    versions = cursor.execute(
        "SELECT CompanyName, IsCurrent, ValidTo, CustomerID_SK_durable "
        "FROM dbo.DimCustomers WHERE CustomerID_NK = 'ALFKI' "
        "ORDER BY CustomerID_SK_table"
    ).fetchall()
    old, new = versions[-2], versions[-1]

    assert old.IsCurrent is False and old.ValidTo is not None
    assert new.IsCurrent is True and new.ValidTo is None
    assert new.CompanyName == "Alfreds New Name"
    assert old.CustomerID_SK_durable == new.CustomerID_SK_durable
    assert sum(version.IsCurrent for version in versions) == 1

    run(cursor, "update_dim_customers.sql", "DimCustomers")
    assert scalar(
        cursor, "SELECT COUNT(*) FROM dbo.DimCustomers WHERE CustomerID_NK = 'ALFKI'"
    ) == len(versions)


def test_products_scd2_keeps_history_and_rerun_adds_nothing(cursor):
    run(cursor, "update_dim_products.sql", "DimProducts")
    total = scalar(cursor, "SELECT COUNT(*) FROM dbo.DimProducts")

    run(cursor, "update_dim_products.sql", "DimProducts")
    assert scalar(cursor, "SELECT COUNT(*) FROM dbo.DimProducts") == total

    cursor.execute(
        "INSERT INTO dbo.Staging_Raw_Products (ProductID, ProductName, UnitPrice) "
        "VALUES (1, 'Chai', 99)"
    )
    run(cursor, "update_dim_products.sql", "DimProducts")

    versions = cursor.execute(
        "SELECT UnitPrice, IsCurrent, ValidTo, ProductID_SK_durable "
        "FROM dbo.DimProducts WHERE ProductID_NK = 1 "
        "ORDER BY ProductID_SK_table"
    ).fetchall()
    old, new = versions[-2], versions[-1]

    assert old.IsCurrent is False and old.ValidTo is not None
    assert new.IsCurrent is True and new.ValidTo is None
    assert new.UnitPrice == 99
    assert old.ProductID_SK_durable == new.ProductID_SK_durable
    assert sum(version.IsCurrent for version in versions) == 1

    run(cursor, "update_dim_products.sql", "DimProducts")
    assert scalar(
        cursor, "SELECT COUNT(*) FROM dbo.DimProducts WHERE ProductID_NK = 1"
    ) == len(versions)


def test_region_scd4_moves_old_version_to_history(cursor):
    run(cursor, "update_dim_region.sql", "DimRegion")
    old_description = scalar(
        cursor, "SELECT RegionDescription FROM dbo.DimRegion WHERE RegionID_NK = 1"
    )
    history_before = scalar(
        cursor, "SELECT COUNT(*) FROM dbo.DimRegionHistory WHERE RegionID_NK = 1"
    )

    cursor.execute(
        "INSERT INTO dbo.Staging_Raw_Region "
        "(RegionID, RegionDescription, RegionCategory, RegionImportance) "
        "VALUES (1, 'Changed', 'Gold', 'High')"
    )
    run(cursor, "update_dim_region.sql", "DimRegion")

    assert scalar(
        cursor, "SELECT RegionDescription FROM dbo.DimRegion WHERE RegionID_NK = 1"
    ) == "Changed"
    assert scalar(
        cursor, "SELECT COUNT(*) FROM dbo.DimRegionHistory WHERE RegionID_NK = 1"
    ) == history_before + 1
    assert scalar(
        cursor,
        "SELECT TOP 1 RegionDescription FROM dbo.DimRegionHistory "
        "WHERE RegionID_NK = 1 ORDER BY RegionID_SK_table DESC",
    ) == old_description

    run(cursor, "update_dim_region.sql", "DimRegion")
    assert scalar(
        cursor, "SELECT COUNT(*) FROM dbo.DimRegionHistory WHERE RegionID_NK = 1"
    ) == history_before + 1


def test_territories_scd4_moves_old_version_to_history(cursor):
    run(cursor, "update_dim_territories.sql", "DimTerritories")
    old_description = scalar(
        cursor,
        "SELECT TerritoryDescription FROM dbo.DimTerritories "
        "WHERE TerritoryID_NK = '01581'",
    )
    history_before = scalar(
        cursor,
        "SELECT COUNT(*) FROM dbo.DimTerritoriesHistory WHERE TerritoryID_NK = '01581'",
    )

    cursor.execute(
        "INSERT INTO dbo.Staging_Raw_Territories "
        "(TerritoryID, TerritoryDescription, TerritoryCode, RegionID) "
        "VALUES ('01581', 'Changed', 'WE', 1)"
    )
    run(cursor, "update_dim_territories.sql", "DimTerritories")

    assert scalar(
        cursor,
        "SELECT TerritoryDescription FROM dbo.DimTerritories "
        "WHERE TerritoryID_NK = '01581'",
    ) == "Changed"
    assert scalar(
        cursor,
        "SELECT COUNT(*) FROM dbo.DimTerritoriesHistory WHERE TerritoryID_NK = '01581'",
    ) == history_before + 1
    assert scalar(
        cursor,
        "SELECT TOP 1 TerritoryDescription FROM dbo.DimTerritoriesHistory "
        "WHERE TerritoryID_NK = '01581' ORDER BY TerritoryID_SK_table DESC",
    ) == old_description

    run(cursor, "update_dim_territories.sql", "DimTerritories")
    assert scalar(
        cursor,
        "SELECT COUNT(*) FROM dbo.DimTerritoriesHistory WHERE TerritoryID_NK = '01581'",
    ) == history_before + 1
