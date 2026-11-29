"""Shared helpers for the three analysis notebooks.

It assumes the project layout:

    project/
        data/retail.db        <- SQLite database built from the Olist CSVs
        sql/                  <- one .sql script per analysis
        images/               <- charts saved by the notebooks
        notebooks/            <- the notebooks and this file
"""
import sqlite3
from pathlib import Path

import matplotlib.pyplot as plt
import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
DB_PATH = ROOT / "data" / "retail.db"
SQL_DIR = ROOT / "sql"
IMG_DIR = ROOT / "images"
IMG_DIR.mkdir(exist_ok=True)
PROCESSED_DIR = ROOT / "data" / "processed"   # tidy CSVs for the Power BI dashboard
PROCESSED_DIR.mkdir(parents=True, exist_ok=True)

if not DB_PATH.exists():
    raise FileNotFoundError(
        f"Database not found at {DB_PATH}. Build it first (see the README), "
        "otherwise SQLite silently creates an empty file."
    )

conn = sqlite3.connect(DB_PATH)

# Brazil's five official regions, with the small North grouped with the Northeast
REGION_MAP = {
    **dict.fromkeys(
        ["AC", "AM", "AP", "PA", "RO", "RR", "TO",
         "AL", "BA", "CE", "MA", "PB", "PE", "PI", "RN", "SE"],
        "North/Northeast",
    ),
    **dict.fromkeys(["DF", "GO", "MS", "MT"], "Central-West"),
    **dict.fromkeys(["ES", "MG", "RJ", "SP"], "Southeast"),
    **dict.fromkeys(["PR", "RS", "SC"], "South"),
}


def sql_text(name):
    """Read sql/<name>.sql. The match ignores case, so Top_10_sellers.sql and
    top_10_sellers.sql both work (case matters on Linux and macOS)."""
    matches = [p for p in SQL_DIR.glob("*.sql") if p.stem.lower() == name.lower()]
    if not matches:
        raise FileNotFoundError(f"No {name}.sql found in {SQL_DIR}")
    return matches[0].read_text()


def run_sql(name):
    """Run a SELECT script from the sql folder and return a DataFrame."""
    return pd.read_sql(sql_text(name), conn)


def build(sql_name, object_name, kind="TABLE"):
    """(Re)create a table or view from a CREATE script, then load it as a DataFrame."""
    conn.execute(f"DROP {kind} IF EXISTS {object_name}")
    conn.execute(sql_text(sql_name))
    conn.commit()
    return pd.read_sql(f"SELECT * FROM {object_name}", conn)


def save_fig(name, dpi=150):
    """Save the current figure to images/<name>.png (call before plt.show())."""
    plt.savefig(IMG_DIR / f"{name}.png", dpi=dpi, bbox_inches="tight")
