import pandas as pd
from sqlalchemy import create_engine

engine = create_engine("mysql+pymysql://root:RachnaM7769@localhost/mamaearth_db")

orders = pd.read_sql("SELECT * FROM orders", engine)
products = pd.read_sql("SELECT * FROM products", engine)
customers = pd.read_sql("SELECT * FROM customers", engine)

df = orders.merge(products[["product_id", "price"]], on="product_id", how="left")
df["line_revenue"] = (df["quantity"] * df["price"]).round(2)

# Section E: Automated data quality tests
assert orders["order_id"].is_unique, "Duplicate order_id detected"
assert (orders["quantity"] > 0).all(), "Non-positive quantity detected"
assert (products["price"] >= 0).all(), "Negative unit price detected"
assert orders["customer_id"].isin(customers["customer_id"]).all(), "Orphan customer_id"
assert orders["product_id"].isin(products["product_id"]).all(), "Orphan product_id"
assert round(df["line_revenue"].sum(), 2) == round((df["quantity"] * df["price"]).sum(), 2), "Revenue mismatch"

# Section D: SQL vs Python reconciliation table
sql_totals = pd.read_sql("""
    SELECT
        COUNT(DISTINCT o.order_id) AS total_orders,
        ROUND(SUM(o.quantity * p.price), 2) AS gross_revenue
    FROM orders o
    JOIN products p ON o.product_id = p.product_id
""", engine).iloc[0]

validation = pd.DataFrame([
    {
        "Metric": "Total orders",
        "SQL result": int(sql_totals["total_orders"]),
        "Python result": int(orders["order_id"].nunique()),
    },
    {
        "Metric": "Gross revenue",
        "SQL result": float(sql_totals["gross_revenue"]),
        "Python result": round(float(df["line_revenue"].sum()), 2),
    },
    {
        "Metric": "Duplicate impact",
        "SQL result": 0,
        "Python result": int(orders["order_id"].duplicated().sum()),
    },
])
validation["Difference"] = (validation["SQL result"] - validation["Python result"]).round(2)
print(validation.to_string(index=False))
