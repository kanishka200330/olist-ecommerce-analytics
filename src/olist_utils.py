"""
Shared helpers for the Olist analytics notebooks.

Every notebook does `from olist_utils import *` so that file paths, business
rules and chart styling are defined in ONE place.
"""
from pathlib import Path

import numpy as np
import pandas as pd
import matplotlib.pyplot as plt

# ---------------------------------------------------------------------------
# Paths (work no matter which folder you start Jupyter from)
# ---------------------------------------------------------------------------
PROJECT_ROOT = Path(__file__).resolve().parents[1]
RAW_DIR = PROJECT_ROOT / "data" / "raw"
PROCESSED_DIR = PROJECT_ROOT / "data" / "processed"
FIG_DIR = PROJECT_ROOT / "reports" / "figures"
POWERBI_DIR = PROJECT_ROOT / "powerbi" / "exports"
for _d in (PROCESSED_DIR, FIG_DIR, POWERBI_DIR):
    _d.mkdir(parents=True, exist_ok=True)

RAW_FILES = {
    "customers": "olist_customers_dataset.csv",
    "sellers": "olist_sellers_dataset.csv",
    "products": "olist_products_dataset.csv",
    "orders": "olist_orders_dataset.csv",
    "order_items": "olist_order_items_dataset.csv",
    "order_payments": "olist_order_payments_dataset.csv",
    "order_reviews": "olist_order_reviews_dataset.csv",
    "category_translation": "product_category_name_translation.csv",
}

# ---------------------------------------------------------------------------
# Business rules (identical to sql/04_analytical_views.sql)
# ---------------------------------------------------------------------------
TREND_START = "2017-01-01"   # first full month with meaningful volume
TREND_END = "2018-08-01"     # last full month with meaningful volume

# Two categories in products.csv are missing from the translation file.
MISSING_TRANSLATIONS = {
    "pc_gamer": "pc_gamer",
    "portateis_cozinha_e_preparadores_de_alimentos": "portable_kitchen_food_preparers",
}

DATE_COLUMNS = {
    "orders": [
        "order_purchase_timestamp", "order_approved_at",
        "order_delivered_carrier_date", "order_delivered_customer_date",
        "order_estimated_delivery_date",
    ],
    "order_items": ["shipping_limit_date"],
    "order_reviews": ["review_creation_date", "review_answer_timestamp"],
}


def load_raw(name: str) -> pd.DataFrame:
    """Load one raw Olist CSV by its short name, parsing date columns."""
    path = RAW_DIR / RAW_FILES[name]
    if not path.exists():
        raise FileNotFoundError(
            f"{path} not found. Download the dataset first - see data/README.md"
        )
    return pd.read_csv(path, parse_dates=DATE_COLUMNS.get(name, []))


def load_all_raw() -> dict:
    """Load all 8 raw tables into a dict of DataFrames."""
    return {name: load_raw(name) for name in RAW_FILES}


def load_processed(name: str) -> pd.DataFrame:
    """Load a cleaned table written by notebook 02."""
    path = PROCESSED_DIR / f"{name}.csv"
    if not path.exists():
        raise FileNotFoundError(f"{path} not found. Run notebooks/02_data_cleaning.ipynb first.")
    df = pd.read_csv(path)
    for col in df.columns:
        if col.endswith(("_timestamp", "_date", "_at")) or col in ("order_month", "cohort_month"):
            df[col] = pd.to_datetime(df[col])
    return df


def ntile(values: pd.Series, n: int, tiebreak: pd.Series) -> pd.Series:
    """
    Exact Python copy of SQL's NTILE(n) OVER (ORDER BY values, tiebreak).

    Rows are sorted, then split into n groups whose sizes differ by at most 1
    (the first `len % n` groups get one extra row) - the same as MySQL.
    """
    order = pd.DataFrame({"v": values.values, "t": tiebreak.values}).sort_values(["v", "t"]).index
    total = len(values)
    base, extra = divmod(total, n)
    sizes = [base + 1 if i < extra else base for i in range(n)]
    labels = np.repeat(np.arange(1, n + 1), sizes)
    result = np.empty(total, dtype=int)
    result[order] = labels
    return pd.Series(result, index=values.index)


# ---------------------------------------------------------------------------
# Chart helpers
# ---------------------------------------------------------------------------
PRIMARY = "#2563EB"
SECONDARY = "#F97316"
NEUTRAL = "#6B7280"


def set_style():
    plt.rcParams.update({
        "figure.figsize": (11, 5),
        "figure.dpi": 100,
        "axes.spines.top": False,
        "axes.spines.right": False,
        "axes.grid": True,
        "grid.alpha": 0.3,
        "axes.titleweight": "bold",
        "axes.titlesize": 13,
    })


def save_fig(fig, filename: str):
    """Save a chart to reports/figures/ at a size good for README and slides."""
    path = FIG_DIR / filename
    fig.savefig(path, dpi=130, bbox_inches="tight")
    print(f"Saved chart -> {path.relative_to(PROJECT_ROOT)}")


def brl(x, decimals=0) -> str:
    """Format a number as Brazilian Reais, e.g. R$ 1,234."""
    return f"R$ {x:,.{decimals}f}"
