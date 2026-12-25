# Power BI Data Model

A **star schema**: two fact tables surrounded by dimension tables, plus one standalone summary table for the cohort matrix.
All files are in `powerbi/exports/` and are produced by `notebooks/06_powerbi_exports.ipynb`.

```
                      ┌──────────────┐
                      │   dim_date   │  (1 row per day, marked as date table)
                      └──────┬───────┘
                             │ 1
                             │ date → order_date
                             │ *
┌───────────────┐  1     * ┌─┴──────────────┐ *     1 ┌─────────────┐
│ dim_customers ├──────────┤  fact_orders   ├─────────┤  dim_state  │
└───────────────┘ customer_│ (1 row/order)  │customer_└─────────────┘
                 unique_id └─┬──────────────┘ state → state_code
                             │ 1
                             │ order_id
                             │ *
                     ┌───────┴──────────┐
                     │ fact_order_items │ (1 row/item)
                     └──────────────────┘

┌──────────────────┐
│ cohort_retention │  (standalone - cohort_month × month_number)
└──────────────────┘
```

## Tables

### fact_orders — 1 row per delivered order (96,478 rows)
| Column | Type in Power BI | Notes |
|---|---|---|
| order_id | Text | primary key |
| customer_unique_id | Text | → dim_customers |
| customer_state | Text | → dim_state[state_code] |
| order_date | Date | → dim_date[date] |
| order_month | Date | first day of month (used by the 3M moving-average measure) |
| item_count | Whole number | |
| product_value, freight_value, revenue | Fixed decimal | R$; revenue = product_value + freight_value |
| payment_type | Text | method that paid the largest share |
| payment_installments | Whole number | |
| delivered_date, estimated_date | Date | |
| delivery_days | Whole number | blank if no delivery date (8 orders) |
| days_vs_estimate | Whole number | negative = early |
| is_on_time | Whole number | 1 / 0 / blank → `AVERAGE` gives on-time % |
| lateness_bucket | Text | "On time / early", "1-3 days late", … |
| review_score | Whole number | 1–5, latest review for the order |
| lateness_order | Whole number | 1–5, sort helper for lateness_bucket |

### fact_order_items — 1 row per item (110,197 rows)
`order_id` (→ fact_orders), `order_item_id`, `order_date`, `product_id`, `category` (English), `seller_id`, `seller_state`, `price`, `freight_value`, `item_revenue`.

### dim_customers — 1 row per real customer (93,358 rows)
`customer_unique_id` (key), `customer_state`, `customer_city` (from latest order), `first_order_date`, `cohort_month`, `last_purchase`,
`recency_days`, `frequency`, `monetary`, `r_score`, `f_score`, `m_score`, `rfm_cell`, `segment`, `customer_type` (Repeat / One-time).

### dim_date — 1 row per day, 2016-09-01 → 2018-12-31
`date` (key), `year`, `quarter`, `month_number`, `month_name`, `year_month`, `month_start`, `weekday`, `weekday_number`, `in_trend_window` (1 = Jan-2017…Aug-2018).

### dim_state — 27 Brazilian states
`state_code` (key), `state_name`, `region` (North, Northeast, Center-West, Southeast, South), `country`.

### cohort_retention — 207 rows
`cohort_month`, `month_number`, `active_customers`, `cohort_size`, `retention_pct`.

## Relationships (Model view)

| From (many side) | To (one side) | Cardinality | Cross-filter |
|---|---|---|---|
| fact_orders[order_date] | dim_date[date] | Many-to-one | Single |
| fact_orders[customer_unique_id] | dim_customers[customer_unique_id] | Many-to-one | Single |
| fact_orders[customer_state] | dim_state[state_code] | Many-to-one | Single |
| fact_order_items[order_id] | fact_orders[order_id] | Many-to-one | **Single** (orders → items) |

**Why single direction?** Filters flow from dimensions to facts, which is predictable and fast. Bi-directional filters can create
ambiguous paths and wrong totals, so they are avoided. A slicer on `dim_date` filters `fact_orders`, which then filters
`fact_order_items` through the order_id relationship.

`dim_customers[customer_state]` is **not** related to `dim_state` (that would create a second path from dim_state to fact_orders).
`cohort_retention` is intentionally **disconnected** — it is already aggregated, so it is used only for the cohort matrix.

## Model settings checklist
1. **Mark `dim_date` as date table** (Table tools → Mark as date table → `date`).
2. **Sort `dim_date[month_name]` by `month_number`** (Column tools → Sort by column) so months are not alphabetical.
3. **Sort `fact_orders[lateness_bucket]` by `lateness_order`** (1 = On time / early … 5 = 15+ days late); otherwise the text sorts as "1-3, 15+, 4-7 …".
4. **Hide key columns** in report view (order_id, customer_unique_id, product_id, seller_id, date keys) to keep the field list clean.
5. Set **Data category** of `dim_state[state_name]` to *State or Province* and `dim_state[country]` to *Country* so map visuals geocode correctly.
6. Turn off **Auto date/time** (File → Options → Current file → Data load) — `dim_date` replaces it and the file gets smaller.
7. Put all measures in the `_Measures` table (see `DAX_measures.md`).

## Optional: connect Power BI straight to MySQL
Instead of CSVs you can use **Get data → MySQL database** (server `localhost`, database `olist`) and import the view
`vw_delivered_orders`. You need the *MySQL Connector/NET* installed for that connector. The CSV route is used in this project
because it works on any laptop with no extra drivers and because RFM/cohort tables are computed in Python.
