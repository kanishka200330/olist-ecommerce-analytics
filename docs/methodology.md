# Methodology & Definitions

One page you can keep open during an interview.

## Data
- **Source:** Brazilian E-Commerce Public Dataset by Olist (Kaggle), 8 tables, orders from 2016-09-04 to 2018-10-17.
- **Grain of each table:** orders (1 row per order), order_items (1 per item), order_payments (1 per payment part),
  order_reviews (1 per review row), customers (1 per order-level customer id), products, sellers, category translation.

## Pipeline
```
Kaggle CSVs ──► MySQL (schema · load · 14 validation checks · views · 18 analysis queries)
     │
     └────────► Python notebooks: 01 EDA ► 02 cleaning ► 03 analysis ► 04 RFM ► 05 cohorts ► 06 Power BI exports
                                                                                                │
                                                                         Power BI star schema ◄─┘ (3 pages, DAX)
```
SQL and Python implement the **same rules independently**; their outputs were compared and match exactly
(e.g. 96,478 orders, R$ 15,419,773.75 revenue, identical RFM segment counts).

## Definitions
| Metric | Definition |
|---|---|
| Revenue | Σ (item `price` + `freight_value`) for delivered orders, in R$ (Brazilian Reais) |
| Orders | count of delivered orders |
| AOV | Revenue ÷ Orders |
| MoM growth % | (this month − previous month) ÷ previous month × 100 |
| YoY growth % | Jan–Aug 2018 vs Jan–Aug 2017 (same months, so seasonality cancels out) |
| Customer | `customer_unique_id` |
| Repeat customer | customer with ≥ 2 delivered orders |
| Delivery days | calendar days from purchase date to delivered date |
| On time | delivered date ≤ estimated delivery date (compared by day) |
| Days vs estimate | delivered date − estimated date (negative = early) |
| Review score | 1–5 stars; latest review if an order has several |

## Cleaning decisions
| Issue found | Count | Decision |
|---|---|---|
| Orders not delivered | 2,963 | excluded from revenue analysis |
| Delivered orders with no delivery date | 8 | kept for revenue, excluded from delivery metrics |
| Carrier date after customer delivery date | 23 | kept (carrier date not used in KPIs) |
| Orders with > 1 review row | 559 | keep latest review |
| Duplicate `review_id` values | 827 | composite key (review_id, order_id) in MySQL |
| Products without category | 610 | labelled `unknown` |
| Categories missing from translation file | 2 | English labels added manually |
| Orders without items (mostly unavailable/canceled) | 775 | naturally excluded (not delivered) |
| Zero-value payment rows | 9 | kept; payments are not used to calculate revenue |
| Sparse months (Sep, Oct, Dec 2016; Sep–Oct 2018) | 5 months, 349 orders | excluded from trend charts only |

## RFM
- Reference date = day after the last purchase (2018-08-30).
- **R** = days since last purchase → NTILE(5), most recent = 5.
- **F** = number of orders → 1, 2, 3, 4, 5+ (fixed buckets; 97% of customers have 1 order).
- **M** = total revenue → NTILE(5), highest = 5.
- Ties are broken by `customer_unique_id`, so SQL `NTILE` and the Python `ntile()` helper give identical scores.
- 8 segments from rules on R, F, M (see notebook 04).

## Cohort retention
- Cohort = month of first delivered order (Jan-2017 … Aug-2018 cohorts).
- Month number = months between order month and cohort month.
- Retention % = customers active in month *k* ÷ cohort size.
- Averages across cohorts are **weighted** by cohort size and include only cohorts old enough to have month *k*.
