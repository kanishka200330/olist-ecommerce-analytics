# DAX Measures

All measures live in a dedicated table called **`_Measures`** (Home → Enter data → name it `_Measures` → Load, then delete its blank column after adding the first measure).
Copy each block into **Modeling → New measure**. A copy-paste-ready plain-text version is in [`DAX_measures.dax`](DAX_measures.dax).

> **Before you start:** mark `dim_date` as the date table (Table tools → Mark as date table → column `date`). The time-intelligence measures (MoM, YoY, YTD, moving average) need it.

The values in the **"Expected (no filters)"** column were produced by the Python notebooks on the real data — use them to check your measures are right.

---

## 1. Sales measures (page 1 – Sales Overview)

| Measure | Expected (no filters) | Format |
|---|---|---|
| Total Revenue | 15,419,773.75 | Currency R$, 0 dp |
| Total Orders | 96,478 | Whole number |
| AOV | 159.83 | Currency R$, 2 dp |
| Items Sold | 110,197 | Whole number |
| Freight % of Revenue | 14.26% | % 2 dp |

```DAX
Total Revenue = SUM ( fact_orders[revenue] )

Total Orders = COUNTROWS ( fact_orders )

AOV = DIVIDE ( [Total Revenue], [Total Orders] )

Items Sold = SUM ( fact_orders[item_count] )

Freight % of Revenue = DIVIDE ( SUM ( fact_orders[freight_value] ), [Total Revenue] )

Product Revenue = SUM ( fact_orders[product_value] )
```

### Growth (time intelligence)

```DAX
Revenue PM =
CALCULATE ( [Total Revenue], DATEADD ( dim_date[date], -1, MONTH ) )

Revenue MoM % =
VAR CurrentRevenue = [Total Revenue]
VAR PreviousRevenue = [Revenue PM]
RETURN
    IF ( NOT ISBLANK ( PreviousRevenue ), DIVIDE ( CurrentRevenue - PreviousRevenue, PreviousRevenue ) )

Orders PM =
CALCULATE ( [Total Orders], DATEADD ( dim_date[date], -1, MONTH ) )

Orders MoM % =
IF ( NOT ISBLANK ( [Orders PM] ), DIVIDE ( [Total Orders] - [Orders PM], [Orders PM] ) )

AOV PM =
CALCULATE ( [AOV], DATEADD ( dim_date[date], -1, MONTH ) )

AOV MoM % =
IF ( NOT ISBLANK ( [AOV PM] ), DIVIDE ( [AOV] - [AOV PM], [AOV PM] ) )

Revenue PY =
CALCULATE ( [Total Revenue], SAMEPERIODLASTYEAR ( dim_date[date] ) )

Revenue YoY % =
IF ( NOT ISBLANK ( [Revenue PY] ), DIVIDE ( [Total Revenue] - [Revenue PY], [Revenue PY] ) )

Revenue YTD =
TOTALYTD ( [Total Revenue], dim_date[date] )

Revenue 3M Moving Avg =
VAR DateWindow =
    DATESINPERIOD ( dim_date[date], MAX ( dim_date[date] ), -3, MONTH )
VAR MonthsWithSales =
    CALCULATE ( DISTINCTCOUNT ( fact_orders[order_month] ), DateWindow )
RETURN
    DIVIDE ( CALCULATE ( [Total Revenue], DateWindow ), MonthsWithSales )
```

**Check:** put `dim_date[year_month]` on a table with `Revenue MoM %` — Nov-2017 should show **53.55%**, Dec-2017 **-26.90%**.
With a slicer on `year` = 2018 and `month_number` 1–8, `Revenue YoY %` should show **143.4%**.

---

## 2. Customer measures (page 2 – Customer Analytics)

| Measure | Expected (no filters) |
|---|---|
| Customers | 93,358 |
| Repeat Customers | 2,801 |
| Repeat Customer Rate | 3.00% |
| Repeat Customer Revenue % | 5.60% |
| Revenue per Customer | 165.17 |

```DAX
Customers = DISTINCTCOUNT ( fact_orders[customer_unique_id] )

-- Customers with 2+ delivered orders inside the current filter context
Repeat Customers =
COUNTROWS (
    FILTER (
        VALUES ( fact_orders[customer_unique_id] ),
        CALCULATE ( COUNTROWS ( fact_orders ) ) >= 2
    )
)

Repeat Customer Rate = DIVIDE ( [Repeat Customers], [Customers] )

Repeat Customer Revenue % =
VAR RepeatCustomers =
    FILTER (
        VALUES ( fact_orders[customer_unique_id] ),
        CALCULATE ( COUNTROWS ( fact_orders ) ) >= 2
    )
RETURN
    DIVIDE ( CALCULATE ( [Total Revenue], RepeatCustomers ), [Total Revenue] )

Revenue per Customer = DIVIDE ( [Total Revenue], [Customers] )

-- Customers whose FIRST ever order falls inside the selected period
New Customers =
VAR PeriodStart = MIN ( dim_date[date] )
RETURN
    COUNTROWS (
        FILTER (
            VALUES ( fact_orders[customer_unique_id] ),
            CALCULATE ( MIN ( fact_orders[order_date] ), ALL ( dim_date ) ) >= PeriodStart
        )
    )
```

### RFM segment measures (use with `dim_customers[segment]`)

```DAX
Segment Customers = COUNTROWS ( dim_customers )

Segment Revenue = SUM ( dim_customers[monetary] )

Segment % of Customers =
DIVIDE ( [Segment Customers], CALCULATE ( [Segment Customers], ALL ( dim_customers[segment] ) ) )

Segment % of Revenue =
DIVIDE ( [Segment Revenue], CALCULATE ( [Segment Revenue], ALL ( dim_customers[segment] ) ) )

Avg Recency Days = AVERAGE ( dim_customers[recency_days] )
```

Expected: *Recent High-Value* = 14,413 customers, 15.44% of customers, 28.23% of revenue.

### Cohort retention (use with the `cohort_retention` table)

```DAX
Cohort Retention % =
DIVIDE (
    SUM ( cohort_retention[active_customers] ),
    SUM ( cohort_retention[cohort_size] )
)
```

Matrix: Rows = `cohort_retention[cohort_month]`, Columns = `cohort_retention[month_number]`, Values = `Cohort Retention %`.
Expected: cohort 2017-01, month 1 = **0.28%**; cohort 2017-10, month 1 = **0.72%**.

---

## 3. Delivery & review measures (page 3 – Delivery Performance)

| Measure | Expected (no filters) |
|---|---|
| Avg Delivery Days | 12.50 |
| On-Time % | 93.23% |
| Late Orders | 6,534 |
| Avg Days Late | 10.62 |
| Avg Review Score | 4.14 |
| Avg Review (On Time) | 4.28 |
| Avg Review (Late) | 2.26 |
| % Low Reviews (1-2★) | 13.16% |

```DAX
Avg Delivery Days = AVERAGE ( fact_orders[delivery_days] )   -- blanks (no delivery date) are ignored

On-Time % = AVERAGE ( fact_orders[is_on_time] )              -- 1 = on time, 0 = late

Late Orders = CALCULATE ( COUNTROWS ( fact_orders ), fact_orders[is_on_time] = 0 )

Late % = DIVIDE ( [Late Orders], CALCULATE ( COUNTROWS ( fact_orders ), NOT ISBLANK ( fact_orders[is_on_time] ) ) )

Avg Days Late =
CALCULATE ( AVERAGE ( fact_orders[days_vs_estimate] ), fact_orders[is_on_time] = 0 )

Avg Review Score = AVERAGE ( fact_orders[review_score] )

Avg Review (On Time) = CALCULATE ( [Avg Review Score], fact_orders[is_on_time] = 1 )

Avg Review (Late) = CALCULATE ( [Avg Review Score], fact_orders[is_on_time] = 0 )

Review Gap (On Time - Late) = [Avg Review (On Time)] - [Avg Review (Late)]

% Low Reviews (1-2★) =
DIVIDE (
    CALCULATE ( COUNTROWS ( fact_orders ), fact_orders[review_score] <= 2 ),
    CALCULATE ( COUNTROWS ( fact_orders ), NOT ISBLANK ( fact_orders[review_score] ) )
)

On-Time % PM = CALCULATE ( [On-Time %], DATEADD ( dim_date[date], -1, MONTH ) )

On-Time % Change (pts) = IF ( NOT ISBLANK ( [On-Time % PM] ), [On-Time %] - [On-Time % PM] )
```

---

## 4. Helper / formatting measures

```DAX
-- Dynamic page subtitle, e.g. "Jan-2017 to Aug-2018 · 3 states selected"
Selected Period =
FORMAT ( MIN ( dim_date[date] ), "mmm-yyyy" ) & " to " & FORMAT ( MAX ( dim_date[date] ), "mmm-yyyy" )

-- Colour for KPI cards / conditional formatting: green if growth ≥ 0, orange if negative
MoM Colour = IF ( [Revenue MoM %] >= 0, "#2563EB", "#F97316" )

-- Rank of a category by revenue (use in a table with fact_order_items[category])
Category Revenue = SUM ( fact_order_items[item_revenue] )

Category Rank =
RANKX ( ALL ( fact_order_items[category] ), [Category Revenue], , DESC, DENSE )
```

---

### Why these patterns (good interview talking points)
- **`DIVIDE` instead of `/`** — returns blank instead of an error when the denominator is 0.
- **`VAR … RETURN`** — computes a value once, makes the measure readable and faster.
- **`CALCULATE`** — changes the filter context (e.g. "only late orders", "previous month").
- **`FILTER(VALUES(...), CALCULATE(...))`** — iterates customers and uses *context transition* to count each customer's orders.
- **Time intelligence** (`DATEADD`, `SAMEPERIODLASTYEAR`, `TOTALYTD`, `DATESINPERIOD`) only works reliably with a marked date table that has every day with no gaps — which is why `dim_date` exists.
