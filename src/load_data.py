"""
Load raw CSVs into a local SQLite database so analysis can be done in SQL.

Usage:
    python src/load_data.py
"""
import sqlite3
from pathlib import Path

import pandas as pd

RAW_DIR = Path(__file__).resolve().parent.parent / "data" / "raw"
DB_PATH = Path(__file__).resolve().parent.parent / "data" / "retail.db"

CSV_TO_TABLE = {
    "olist_orders_dataset.csv": "orders",
    "olist_customers_dataset.csv": "customers",
    "olist_order_items_dataset.csv": "order_items",
    "olist_products_dataset.csv": "products",
    "olist_geolocation_dataset.csv": "geolocation",
    "olist_order_payments_dataset.csv": "order_payments",
    "olist_order_reviews_dataset.csv": "order_reviews",
    "olist_sellers_dataset.csv": "sellers",
    "product_category_name_translation.csv": "product_category_name_translation",
}


def main():
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(DB_PATH)

    try:
        for csv_name, table_name in CSV_TO_TABLE.items():
            csv_path = RAW_DIR / csv_name
            if not csv_path.exists():
                raise FileNotFoundError(
                    f"Missing required file: {csv_path}\n"
                    "Download the dataset and place it in data/raw/"
                )
            df = pd.read_csv(csv_path)
            df.to_sql(table_name, conn, if_exists="replace", index=False)
            print(f"[loaded] {table_name}: {len(df)} rows")
            
    finally:
        conn.close()
        print(f"\nDatabase ready at {DB_PATH}")


if __name__ == "__main__":
    main()
