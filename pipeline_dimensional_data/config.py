DIMENSION_QUERIES = [
    ("update_dim_categories.sql", "DimCategories", "Staging_Raw_Categories"),
    ("update_dim_employees.sql", "DimEmployees", "Staging_Raw_Employees"),
    ("update_dim_shippers.sql", "DimShippers", "Staging_Raw_Shippers"),
    ("update_dim_suppliers.sql", "DimSuppliers", "Staging_Raw_Suppliers"),
    ("update_dim_customers.sql", "DimCustomers", "Staging_Raw_Customers"),
    ("update_dim_products.sql", "DimProducts", "Staging_Raw_Products"),
    ("update_dim_region.sql", "DimRegion", "Staging_Raw_Region"),
    ("update_dim_territories.sql", "DimTerritories", "Staging_Raw_Territories"),
]

FACT_QUERIES = [
    ("update_fact.sql", "FactOrders"),
    ("update_fact_error.sql", "fact_error"),
]