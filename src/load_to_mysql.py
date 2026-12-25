"""
Load the Olist CSVs into MySQL using Python (alternative to sql/02_load_data.sql).

Use this if `LOAD DATA LOCAL INFILE` is blocked on your machine (common with
MySQL Workbench on Windows). It:
  1. runs sql/01_create_schema.sql   (drops and recreates the `olist` database)
  2. loads all 8 CSV files from data/raw/
  3. adds the 2 missing category translations
  4. runs sql/04_analytical_views.sql

Usage (from the project root):
    python src/load_to_mysql.py --user root --password YOUR_PASSWORD
    python src/load_to_mysql.py --user root --password YOUR_PASSWORD --host 127.0.0.1 --port 3306
"""
import argparse
import re
from pathlib import Path

import pandas as pd
import pymysql

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"
SQL = ROOT / "sql"

# (table name, csv file) in foreign-key order: parents before children
LOAD_ORDER = [
    ("customers", "olist_customers_dataset.csv"),
    ("sellers", "olist_sellers_dataset.csv"),
    ("product_category_translation", "product_category_name_translation.csv"),
    ("products", "olist_products_dataset.csv"),
    ("orders", "olist_orders_dataset.csv"),
    ("order_items", "olist_order_items_dataset.csv"),
    ("order_payments", "olist_order_payments_dataset.csv"),
    ("order_reviews", "olist_order_reviews_dataset.csv"),
]

MISSING_TRANSLATIONS = [
    ("pc_gamer", "pc_gamer"),
    ("portateis_cozinha_e_preparadores_de_alimentos", "portable_kitchen_food_preparers"),
]


def run_sql_file(cursor, path: Path):
    """Execute every statement in a .sql file (comments removed, split on ';')."""
    text = path.read_text(encoding="utf-8")
    text = re.sub(r"--[^\n]*", "", text)          # strip -- comments
    for statement in text.split(";"):
        if statement.strip():
            cursor.execute(statement)


def load_table(conn, table: str, csv_name: str, batch_size: int = 5000):
    # Read everything as text so ids like zip codes keep leading zeros
    df = pd.read_csv(RAW / csv_name, dtype=str, keep_default_na=False)
    df = df.replace({"": None})                     # empty string -> SQL NULL
    cols = ", ".join(f"`{c}`" for c in df.columns)
    placeholders = ", ".join(["%s"] * len(df.columns))
    sql = f"INSERT INTO {table} ({cols}) VALUES ({placeholders})"
    rows = df.itertuples(index=False, name=None)
    rows = [tuple(r) for r in rows]
    with conn.cursor() as cur:
        for start in range(0, len(rows), batch_size):
            cur.executemany(sql, rows[start:start + batch_size])
    conn.commit()
    print(f"  {table:30s} {len(rows):>8,} rows")


def main():
    parser = argparse.ArgumentParser(description="Load Olist CSVs into MySQL")
    parser.add_argument("--host", default="localhost")
    parser.add_argument("--port", type=int, default=3306)
    parser.add_argument("--user", default="root")
    parser.add_argument("--password", default="")
    args = parser.parse_args()

    conn = pymysql.connect(host=args.host, port=args.port, user=args.user,
                           password=args.password, charset="utf8mb4", autocommit=False)
    with conn.cursor() as cur:
        print("1/4 Creating schema ...")
        run_sql_file(cur, SQL / "01_create_schema.sql")
    conn.select_db("olist")

    print("2/4 Loading CSV files ...")
    for table, csv_name in LOAD_ORDER:
        load_table(conn, table, csv_name)

    print("3/4 Adding missing category translations ...")
    with conn.cursor() as cur:
        cur.executemany("INSERT INTO product_category_translation VALUES (%s, %s)", MISSING_TRANSLATIONS)
    conn.commit()

    print("4/4 Creating analytical views ...")
    with conn.cursor() as cur:
        run_sql_file(cur, SQL / "04_analytical_views.sql")
    conn.commit()

    with conn.cursor() as cur:
        cur.execute("SELECT COUNT(*), ROUND(SUM(revenue), 2) FROM vw_delivered_orders")
        orders, revenue = cur.fetchone()
    print(f"Done. vw_delivered_orders: {orders:,} orders, revenue R$ {revenue:,.2f}")
    conn.close()


if __name__ == "__main__":
    main()
