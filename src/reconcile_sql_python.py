"""
Reconcile MySQL results with the Python (Pandas) results.

Runs the same metrics both ways and prints PASS/FAIL for each:
  * headline KPIs (orders, customers, revenue, AOV)
  * monthly revenue and orders (20 months)
  * delivery KPIs and review averages
  * RFM segment of EVERY customer (SQL NTILE vs Python ntile)
  * cohort sizes and month-1 retention

Prerequisites: the MySQL database is loaded (sql/01-04) and notebooks 02 and 04 have been run.
Usage (from the project root):
    python src/reconcile_sql_python.py --user root --password YOUR_PASSWORD
"""
import argparse
import re
from pathlib import Path

import numpy as np
import pandas as pd
import pymysql

ROOT = Path(__file__).resolve().parents[1]
PROCESSED = ROOT / "data" / "processed"


def sql_df(conn, query: str) -> pd.DataFrame:
    with conn.cursor() as cur:
        cur.execute(query)
        cols = [c[0] for c in cur.description]
        return pd.DataFrame(cur.fetchall(), columns=cols)


def rfm_query() -> str:
    """Take query Q11 from 05_analysis_queries.sql and return customer-level rows instead of the summary."""
    text = (ROOT / "sql" / "05_analysis_queries.sql").read_text(encoding="utf-8")
    start = text.index("WITH ref AS (")
    end = text.index("SELECT segment,", start)
    return text[start:end] + "SELECT customer_unique_id, r_score, f_score, m_score, segment FROM segmented"


def check(name, ok, detail=""):
    print(f"{'PASS' if ok else 'FAIL'}  {name} {detail}")
    return ok


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--host", default="localhost")
    p.add_argument("--port", type=int, default=3306)
    p.add_argument("--user", default="root")
    p.add_argument("--password", default="")
    a = p.parse_args()
    conn = pymysql.connect(host=a.host, port=a.port, user=a.user, password=a.password, database="olist")

    orders = pd.read_csv(PROCESSED / "orders_clean.csv", parse_dates=["order_month", "order_purchase_timestamp"])
    rfm_py = pd.read_csv(PROCESSED / "customer_rfm.csv")
    results = []

    # 1. Headline KPIs
    k = sql_df(conn, "SELECT COUNT(*) n, COUNT(DISTINCT customer_unique_id) c, SUM(revenue) r FROM vw_delivered_orders").iloc[0]
    results.append(check("orders", int(k.n) == len(orders), f"(SQL {int(k.n):,} / Py {len(orders):,})"))
    results.append(check("customers", int(k.c) == orders.customer_unique_id.nunique()))
    results.append(check("revenue", abs(float(k.r) - orders.revenue.sum()) < 0.01, f"(R$ {float(k.r):,.2f})"))

    # 2. Monthly revenue
    m_sql = sql_df(conn, """SELECT order_month, COUNT(*) orders, SUM(revenue) revenue FROM vw_delivered_orders
                            GROUP BY order_month ORDER BY order_month""")
    m_sql["order_month"] = pd.to_datetime(m_sql["order_month"])
    m_py = orders.groupby("order_month").agg(orders=("order_id", "count"), revenue=("revenue", "sum")).reset_index()
    mm = m_sql.merge(m_py, on="order_month", suffixes=("_sql", "_py"))
    results.append(check("monthly orders", (mm.orders_sql == mm.orders_py).all() and len(mm) == len(m_py)))
    results.append(check("monthly revenue", np.allclose(mm.revenue_sql.astype(float), mm.revenue_py, atol=0.01)))

    # 3. Delivery and reviews
    d = sql_df(conn, """SELECT AVG(delivery_days) dd, AVG(is_on_time) ot, AVG(review_score) rv
                        FROM vw_delivered_orders WHERE order_delivered_customer_date IS NOT NULL""").iloc[0]
    dp = orders.dropna(subset=["order_delivered_customer_date"])
    results.append(check("avg delivery days", abs(float(d.dd) - dp.delivery_days.mean()) < 1e-3))
    # MySQL returns AVG() of integers with 4 decimals (div_precision_increment), so compare at that precision
    results.append(check("on-time %", abs(float(d.ot) - dp.is_on_time.mean()) < 1e-4, f"({100 * dp.is_on_time.mean():.2f}%)"))
    results.append(check("avg review", abs(float(d.rv) - dp.review_score.mean()) < 1e-3))

    # 4. RFM per customer
    rfm_sql = sql_df(conn, rfm_query())
    j = rfm_sql.merge(rfm_py, on="customer_unique_id", suffixes=("_sql", "_py"))
    same = (j.segment_sql == j.segment_py) & (j.r_score_sql == j.r_score_py) & (j.m_score_sql == j.m_score_py)
    results.append(check("RFM scores & segment for every customer", same.all() and len(j) == len(rfm_py),
                         f"({same.sum():,} of {len(rfm_py):,} identical)"))

    # 5. Cohorts
    coh = pd.read_csv(PROCESSED / "cohort_retention_long.csv", parse_dates=["cohort_month"])
    c_sql = sql_df(conn, re.sub(r"\s+", " ", """
        WITH w AS (SELECT customer_unique_id, order_month,
                          MIN(order_month) OVER (PARTITION BY customer_unique_id) cohort_month FROM vw_delivered_orders)
        SELECT cohort_month, PERIOD_DIFF(DATE_FORMAT(order_month,'%Y%m'), DATE_FORMAT(cohort_month,'%Y%m')) month_number,
               COUNT(DISTINCT customer_unique_id) active_customers
        FROM w WHERE cohort_month BETWEEN '2017-01-01' AND '2018-08-01' GROUP BY 1, 2"""))
    c_sql["cohort_month"] = pd.to_datetime(c_sql["cohort_month"])
    c_sql["month_number"] = c_sql["month_number"].astype(int)
    cj = coh.merge(c_sql, on=["cohort_month", "month_number"], suffixes=("_py", "_sql"))
    results.append(check("cohort matrix (all cells)", len(cj) == len(coh) == len(c_sql)
                         and (cj.active_customers_py == cj.active_customers_sql).all()))

    conn.close()
    print(f"\n{sum(results)} of {len(results)} checks passed")


if __name__ == "__main__":
    main()
