# Olist E-Commerce Sales & Customer Retention Analytics

End-to-end data analytics project on the **real Brazilian e-commerce dataset from Olist** (~100k orders, 2016–2018) using
**MySQL, Python (Pandas), Jupyter Notebook and Power BI**.

It answers four business questions:
1. How are **sales, revenue, AOV and month-on-month growth** trending?
2. **Who are the customers** and do they come back? (RFM segmentation + monthly cohort retention)
3. How good is **delivery performance**, and where is it worst?
4. How do **delivery delays affect review scores**?

![Sales Overview preview](reports/figures/06_dashboard_preview_1_sales_overview.png)

---

## Key results (from the real data)

| | |
|---|---|
| **Revenue** (delivered orders, price + freight) | **R$ 15.42M** from 96,478 orders and 93,358 customers |
| **AOV** | **R$ 159.83** — flat over 20 months (R$ 146–170) |
| **YoY growth** (Jan–Aug 2018 vs 2017) | revenue **+143.4%**, orders **+139.9%**, AOV **+1.4%** → growth came from volume |
| **Peak month** | Nov-2017 (Black Friday): R$ 1.15M, **+53.6% MoM** |
| **Repeat customers** | only **3.00%** — they bring 5.60% of revenue |
| **Cohort retention** | **0.48%** of a cohort buys again in month 1 (weighted average) |
| **RFM** | 2 high-value single-purchase segments = **30.2% of customers, 55.7% of revenue** |
| **On-time delivery** | **93.23%**, avg **12.5 days** (SP 8.7 days vs RR 29.3 days) |
| **Reviews** | on-time orders **4.28★** vs late orders **2.26★** |

Full write-up with recommendations: **[reports/findings.md](reports/findings.md)**

---

## Tech stack
| Tool | Used for |
|---|---|
| **MySQL 8** (tested on MySQL-compatible MariaDB 10.11) | relational schema with PK/FK, data loading, validation checks, analysis with JOINs, CTEs and window functions |
| **Python · Pandas · NumPy** | cleaning, feature engineering, RFM, cohort analysis |
| **Matplotlib · Seaborn** | charts saved to `reports/figures/` |
| **Jupyter Notebook** | 6 documented, re-runnable notebooks |
| **Power BI** | 3-page dashboard on a star-schema model with 40+ DAX measures |

## Project structure
```
olist-ecommerce-analytics/
├── README.md
├── requirements.txt
├── .gitignore
├── data/
│   ├── README.md              ← how to download the dataset
│   ├── raw/                   ← put the 8 Olist CSVs here (not in Git)
│   └── processed/             ← cleaned tables created by the notebooks (not in Git)
├── sql/
│   ├── 01_create_schema.sql   ← database, 8 tables, primary & foreign keys, indexes
│   ├── 02_load_data.sql       ← LOAD DATA for all CSVs (empty → NULL)
│   ├── 03_data_validation.sql ← 14 data-quality checks
│   ├── 04_analytical_views.sql← cleaned views (business rules in one place)
│   └── 05_analysis_queries.sql← 18 business queries: JOINs, CTEs, LAG, RANK, NTILE, running totals …
├── notebooks/
│   ├── 01_eda.ipynb
│   ├── 02_data_cleaning.ipynb
│   ├── 03_sales_delivery_review_analysis.ipynb
│   ├── 04_rfm_segmentation.ipynb
│   ├── 05_cohort_retention.ipynb
│   └── 06_powerbi_exports.ipynb
├── src/
│   ├── olist_utils.py         ← shared paths, loaders, business rules, NTILE helper, chart style
│   ├── load_to_mysql.py       ← Python alternative to LOAD DATA
│   └── reconcile_sql_python.py← checks SQL and Python give identical results
├── powerbi/
│   ├── exports/               ← star-schema CSVs for Power BI (fact_orders, dim_customers, …)
│   ├── DAX_measures.md        ← every measure, explained, with expected values
│   ├── DAX_measures.dax       ← same measures, plain text
│   ├── data_model.md          ← tables, relationships, model settings
│   ├── dashboard_build_guide.md ← click-by-click guide for the 3 pages
│   └── olist_theme.json       ← Power BI colour theme
├── reports/
│   ├── findings.md            ← insights and recommendations
│   ├── figures/               ← 18 charts, incl. 3 dashboard previews
│   ├── tables/                ← summary CSVs (monthly sales, categories, states, cohorts …)
│   └── sql_outputs/           ← saved output of the load, validation, analysis SQL and reconciliation
└── docs/
    ├── interview_questions.md ← 50 questions with answers about this project
    ├── methodology.md         ← definitions and decisions in one page
    └── resume_bullets.md      ← resume lines backed by the results
```

---

## How to run it on your laptop

### 1. Get the code and data
```bash
git clone https://github.com/kanishka200330/olist-ecommerce-analytics.git
cd olist-ecommerce-analytics
```
Download the dataset and put the 8 CSVs in `data/raw/` → **[data/README.md](data/README.md)**.

### 2. Python environment
```bash
python -m venv .venv
# Windows: .venv\Scripts\activate      macOS/Linux: source .venv/bin/activate
pip install -r requirements.txt
```

### 3. Run the notebooks (in order)
```bash
jupyter notebook          # then open notebooks/ and run 01 → 06 (Kernel → Restart & Run All)
```
or run them all from the terminal:
```bash
jupyter nbconvert --to notebook --execute --inplace notebooks/0*.ipynb
```
Takes about 1 minute in total. Notebook 02 must run before 03–06; 04 and 05 before 06.

### 4. MySQL (optional but recommended — it's on your resume)
Run from the **project root** (so the CSV paths work):
```bash
mysql -u root -p < sql/01_create_schema.sql
mysql --local-infile=1 -u root -p < sql/02_load_data.sql
mysql -u root -p olist < sql/03_data_validation.sql
mysql -u root -p olist < sql/04_analytical_views.sql
mysql -u root -p olist < sql/05_analysis_queries.sql
```
If `LOAD DATA LOCAL INFILE` is blocked (common with MySQL Workbench on Windows), use the Python loader instead — it creates the schema,
loads everything and creates the views:
```bash
python src/load_to_mysql.py --user root --password YOUR_PASSWORD
```
In MySQL Workbench you can also open each `.sql` file and run it with the ⚡ button (run `02_load_data.sql` only via the command line or the Python loader).

After running notebooks 02 and 04, check that SQL and Python agree (10 checks, including the RFM segment of every customer):
```bash
python src/reconcile_sql_python.py --user root --password YOUR_PASSWORD
```
Expected output: `10 of 10 checks passed` (saved in `reports/sql_outputs/reconciliation_output.txt`).

### 5. Power BI
Follow **[powerbi/dashboard_build_guide.md](powerbi/dashboard_build_guide.md)** (Windows, Power BI Desktop, ~1 hour).
The CSVs in `powerbi/exports/` are already generated; `powerbi/DAX_measures.md` lists the expected value of each measure so you can check your work.

---

## Methodology in brief
| Decision | Why |
|---|---|
| Only `delivered` orders count as revenue | cancelled/unavailable orders never became sales; shipped/processing were still in progress |
| Revenue = item `price` + `freight_value` | reconciles with payments within R$ 1 for 99.7% of orders |
| Customer = `customer_unique_id` | `customer_id` is re-created on every order, so it would make every customer look new |
| Trend window Jan-2017 → Aug-2018 | Sep–Dec 2016 and Sep–Oct 2018 have only 1–324 orders per month |
| One review per order (latest) | 559 orders have more than one review row |
| On time = delivered date ≤ estimated date | Olist's own promise to the customer |
| RFM: R and M by quintile (NTILE 5), F by order count | 97% of customers have exactly 1 order, so F quintiles would be arbitrary |
| Same rules in SQL and Python | results cross-checked — they match exactly |

More detail: **[docs/methodology.md](docs/methodology.md)**

## Dashboard pages
| Sales Overview | Customer Analytics | Delivery Performance |
|---|---|---|
| ![](reports/figures/06_dashboard_preview_1_sales_overview.png) | ![](reports/figures/06_dashboard_preview_2_customer_analytics.png) | ![](reports/figures/06_dashboard_preview_3_delivery_performance.png) |

*These previews are drawn in Python from the same data as the Power BI model. Replace them with screenshots of your Power BI report once built.*

## Sample SQL (window functions)
```sql
-- Month-on-month revenue growth with LAG()
WITH monthly AS (
    SELECT order_month, COUNT(*) AS orders, SUM(revenue) AS revenue
    FROM vw_delivered_orders
    WHERE order_month BETWEEN '2017-01-01' AND '2018-08-01'
    GROUP BY order_month
)
SELECT order_month, orders, ROUND(revenue, 2) AS revenue,
       ROUND(revenue / orders, 2) AS aov,
       ROUND(100 * (revenue - LAG(revenue) OVER (ORDER BY order_month))
                 / LAG(revenue) OVER (ORDER BY order_month), 2) AS revenue_mom_growth_pct
FROM monthly
ORDER BY order_month;
```

## Interview preparation
**[docs/interview_questions.md](docs/interview_questions.md)** — 50 questions with answers covering the business problem, SQL, Python, RFM, cohorts, Power BI/DAX and the results.

## Data source & licence
[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce), licensed CC BY-NC-SA 4.0.
This project is for learning and portfolio purposes.

## Author
**Kanishka Dixit** · B.Tech CSE, BIT Mesra (2026) · [GitHub](https://github.com/kanishka200330) · [Email](mailto:kanishkadixit763@gmail.com)
