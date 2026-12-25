# Interview Questions & Answers — Olist Sales & Customer Retention Project

Answers use the real results of this project. Practise saying them out loud in your own words — don't memorise word for word.

---

## A. The project in general

**1. Tell me about this project in 60 seconds.**
I analysed about 100,000 real orders from Olist, a Brazilian e-commerce marketplace, from 2016 to 2018. I built a MySQL database with
primary and foreign keys, ran data-quality checks, and answered business questions with SQL using joins, CTEs and window functions.
In Python I cleaned the data, did EDA, segmented customers with RFM and measured monthly cohort retention. Then I designed a
three-page Power BI dashboard — Sales, Customers and Delivery. The key findings: revenue grew about 143% year-on-year, but almost
all of that came from more orders, not bigger baskets; only 3% of customers ever ordered twice; and late deliveries cut the average
review from 4.28 to 2.26 stars. So I recommended focusing on retention and on delivery reliability.

**2. Why did you choose this dataset?**
It is real, public and messy enough to need proper cleaning, and it has multiple related tables — orders, items, payments, reviews,
customers, products, sellers — so it is good for practising SQL joins and data modelling, which is what a junior analyst does daily.

**3. Who would use your dashboard?**
Sales/category managers (Sales Overview), the CRM/marketing team (Customer Analytics: segments and retention), and operations/logistics
(Delivery Performance: on-time % by month and state, and the review impact).

**4. What was the hardest part?**
Getting the definitions right before calculating anything. For example, `customer_id` looks like a customer key but Olist creates a new
one for every order; using it would make every customer look new and retention would be zero. The real person is `customer_unique_id`.
Deciding what counts as revenue and which months to include in trends also needed care.

**5. How do you know your numbers are correct?**
I implemented the same rules twice — once in SQL and once in Pandas — and the results match exactly: 96,478 delivered orders,
R$ 15,419,773.75 revenue, 93,358 customers and identical RFM segment counts. The cleaning notebook also has `assert` checks
(unique order ids, positive revenue, no delivery before purchase, item total = order total), and the Power BI guide lists the expected
value of every measure.

---

## B. Data & cleaning

**6. What data-quality issues did you find?**
- 2,963 orders were not delivered (canceled, unavailable, still shipping).
- 8 orders marked delivered had no delivery date.
- 23 orders had the carrier pickup date after the customer delivery date.
- 559 orders had more than one review row; 827 duplicate review ids.
- 610 products had no category; 2 categories were missing from the English translation file.
- 775 orders had no items — almost all unavailable or canceled.
- The first months (2016) and last months (Sep–Oct 2018) had very few orders.

**7. How did you handle missing values?**
It depends on *why* they are missing. Missing review comments are normal (people give stars without text), so I left them. Missing
delivery dates mean the order wasn't delivered, so those orders are outside the revenue scope; for the 8 delivered orders without a date,
I kept the revenue but left them out of delivery-time averages. Missing categories became `unknown` so their revenue is still counted.

**8. Why only delivered orders?**
Revenue should reflect completed sales. Canceled and unavailable orders never became revenue, and shipped/invoiced orders were still in
progress when the data was extracted. Delivered orders are 97% of all orders, so we lose very little.

**9. How did you define revenue? Why not use payment_value?**
Revenue = item price + freight from the order items table. Payments include instalment interest and vouchers, so they can differ
slightly. I checked: price + freight matches total payments within R$ 1 for 99.7% of orders. Using item-level revenue also lets me
split revenue by product category, which payments can't do.

**10. What's the difference between `customer_id` and `customer_unique_id`?**
`customer_id` is created per order (99,441 values); `customer_unique_id` is the real person (96,096 values). All customer-level work —
repeat rate, RFM, cohorts — uses `customer_unique_id`.

**11. Why exclude some months from trend charts?**
Sep–Dec 2016 and Sep–Oct 2018 have between 1 and 324 orders per month — the platform was starting and the data extract ends mid-month.
Including them would show fake 100%+ growth at the start and a fake crash at the end. I still include them in totals.

**12. Some orders had several reviews — what did you do?**
I kept the most recent review per order using `ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY review_answer_timestamp DESC)` in SQL,
and the equivalent sort + `drop_duplicates` in Pandas, so each order counts once in review averages.

**13. Did you remove outliers?**
No. Expensive orders (up to R$ 6,735 per item) are real products like furniture and electronics, not errors. Instead I report the median
order value (R$ 105.28) next to the mean AOV (R$ 159.83) because the distribution is right-skewed.

---

## C. SQL

**14. Describe your database design.**
Eight tables: customers, sellers, products, category translation (dimensions) and orders, order_items, order_payments, order_reviews
(facts). Each has a primary key — composite where needed, e.g. order_items (order_id, order_item_id) and payments
(order_id, payment_sequential). Foreign keys link items to orders, products and sellers, and orders to customers. I added indexes on
join and filter columns like customer_id, purchase timestamp and status.

**15. Why does `order_reviews` have a composite primary key?**
`review_id` alone is not unique in the raw data — 827 ids repeat because the same review is linked to multiple orders. The pair
(review_id, order_id) is unique, so that is the key.

**16. What's a CTE and why did you use them?**
A Common Table Expression (`WITH name AS (...)`) is a named temporary result used inside one query. I used them to break queries into
readable steps — e.g. first aggregate revenue per month, then apply `LAG()` to compute growth — instead of deeply nested subqueries.

**17. Which window functions did you use?**
- `LAG()` – previous month's revenue for MoM growth.
- `SUM() OVER (ORDER BY …)` – running total; `AVG() OVER (ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)` – 3-month moving average.
- `RANK()` / `DENSE_RANK()` – rank categories and sellers; `PARTITION BY category` to find the top seller in each category.
- `ROW_NUMBER()` – keep the latest review; number each customer's orders.
- `LEAD()` – date of a customer's next order (days to 2nd purchase: average 81.2).
- `NTILE(5)` – RFM recency and monetary scores.
- `MIN() OVER (PARTITION BY customer)` – each customer's cohort month.
- `SUM(COUNT(*)) OVER ()` – percentage of total in one pass.

**18. Difference between RANK, DENSE_RANK and ROW_NUMBER?**
With ties: `ROW_NUMBER` gives 1,2,3 (unique, arbitrary order among ties); `RANK` gives 1,1,3 (skips); `DENSE_RANK` gives 1,1,2
(no gaps). I used `DENSE_RANK` for "top seller per category" so tied sellers would both appear as rank 1.

**19. How did you calculate month-on-month growth in SQL?**
```sql
ROUND(100 * (revenue - LAG(revenue) OVER (ORDER BY order_month))
          / LAG(revenue) OVER (ORDER BY order_month), 2) AS revenue_mom_growth_pct
```
on top of a CTE that sums revenue per month. The first month returns NULL because there is no previous month.

**20. What is the difference between WHERE and HAVING?**
`WHERE` filters rows before grouping; `HAVING` filters groups after aggregation. E.g. `WHERE order_status = 'delivered'` vs
`HAVING COUNT(*) >= 2` to keep only repeat customers.

**21. INNER JOIN vs LEFT JOIN — where did you use each?**
INNER JOIN where both sides must exist — orders with their items for revenue. LEFT JOIN where the right side may be missing and I still
want the left row — e.g. products to the translation table (so uncategorised products aren't lost), orders to reviews, and in validation
checks to *find* orders with no items (`LEFT JOIN … WHERE i.order_id IS NULL`).

**22. Did you face any performance issue?**
Yes. My first cohort query joined the delivered-orders view back to a grouped version of itself, and it was still running after 90 seconds when I stopped it. I
rewrote it with `MIN(order_month) OVER (PARTITION BY customer_unique_id)`, which finds each customer's first month in a single pass
— the whole analysis file now runs in about 40 seconds on my test machine.

**23. Why create views?**
Views put the business rules — delivered only, revenue = price + freight, latest review per order, on-time flag — in one place.
Every analysis query reads from the same view, so definitions can't drift between queries, and Power BI could connect to it directly.

**24. How did you load the CSVs?**
`LOAD DATA LOCAL INFILE` with `NULLIF(@col, '')` to turn empty strings into NULL, loading parent tables before child tables so foreign
keys are satisfied. Because LOCAL INFILE is often disabled on Windows/Workbench, I also wrote a Python loader using PyMySQL.

---

## D. Python & analysis

**25. Walk me through your notebooks.**
01 EDA (shapes, types, missing values, keys, orphans, first patterns) → 02 cleaning (rules, validation asserts, writes clean tables)
→ 03 sales, delivery and review analysis → 04 RFM → 05 cohort retention → 06 Power BI exports and dashboard previews. Shared paths
and business rules live in `src/olist_utils.py` so every notebook uses the same definitions.

**26. Which Pandas functions did you use most?**
`merge` (joins), `groupby().agg()` with named aggregations, `pct_change` (MoM), `rolling` (moving average), `cumsum`,
`transform('min')` (cohort month on every row), `pivot`/`pivot_table` (cohort matrix, RFM heat-map), `pd.cut` (lateness buckets),
`sort_values` + `drop_duplicates` (latest review).

**27. What does `transform` do differently from `agg`?**
`agg` returns one row per group; `transform` returns a value for every original row, aligned to the index. I used
`groupby('customer_unique_id')['order_month'].transform('min')` to put each customer's first month on all their orders.

**28. What were the main sales findings?**
R$ 15.42M revenue from 96,478 delivered orders, AOV R$ 159.83. Jan–Aug 2018 vs 2017: revenue +143.4%, orders +139.9%, AOV only +1.4%,
so growth was volume-driven. Nov-2017 (Black Friday) was the peak, +53.6% MoM, followed by the biggest drop in December (−26.9%).
São Paulo is 37.4% of revenue, and the top 10 categories are 62.4%.

**29. Why is AOV higher in some northern states?**
Freight is part of revenue and is more expensive for distant states — in PB freight is 18.3% of revenue and AOV is R$ 266.61, compared
with R$ 142.46 in SP. Customers may also buy bigger items when shipping is costly, but I would need more analysis to prove that.

**30. What did you find about delivery?**
93.23% of orders arrived on time and the average delivery took 12.5 days (median 10). Olist's estimates are very conservative — orders
arrive about 12 days before the estimate on average. Performance dropped in Nov-2017 and especially Feb–Mar 2018 (81.0% on time in March).
Northern states wait 2–3× longer than SP (RR 29.3 days vs SP 8.7).

**31. How do delays affect reviews?**
On-time orders average 4.28 stars; late orders 2.26. 62.9% of late orders get 1–2 stars versus 9.5% of on-time orders. Even 1–3 days
late drops the average to 3.28. Month by month, on-time % and average review have a correlation of 0.91. This is correlation, not proof
of causation, but the pattern is very consistent.

---

## E. RFM

**32. What is RFM?**
A customer segmentation based on Recency (how recently they bought), Frequency (how often) and Monetary (how much they spent). Each is
scored 1–5 and the combination puts customers into actionable groups like "Champions" or "At Risk".

**33. How did you score it?**
Reference date = the day after the last purchase (2018-08-30). R and M are quintiles (`NTILE(5)` in SQL, an equivalent function in
Python) so each score has ~20% of customers. F uses fixed buckets (1, 2, 3, 4, 5+ orders) because 97% of customers bought once —
quintiles would randomly split identical customers into different scores.

**34. What segments did you get?**
Eight. The biggest by revenue are Recent High-Value (15.4% of customers, 28.2% of revenue) and At Risk High-Value (14.8% of customers,
27.5% of revenue) — together 30% of customers but 56% of revenue. Champions (repeat + recent) are only 1.3% of customers.

**35. What would you do with these segments?**
Recent High-Value: a second-order incentive soon after the first purchase. At Risk High-Value: a win-back campaign. Hibernating/low-value:
only cheap automated emails. Champions/Loyal: loyalty perks and referrals. Then measure the effect with an A/B test.

**36. What's a limitation of your RFM?**
Frequency barely varies, so it is effectively an R × M segmentation. Also Monetary includes freight, and RFM is a snapshot — it doesn't
predict future value. A next step would be a CLV or churn model.

---

## F. Cohorts & retention

**37. What is cohort analysis?**
Grouping customers by when they started — here, the month of their first purchase — and tracking what share of each group buys again in
each later month. It separates "are new customers getting better or worse?" from overall totals.

**38. What did your cohort analysis show?**
Retention is extremely low: on average 0.48% of a cohort buys again in month 1, around 0.2% in months 6–12, and only 3.03% have returned
within 12 months. Month-1 retention ranges from about 0.2% to 0.7% across cohorts, so it's a structural problem, not one bad month.

**39. How did you compute the average retention curve?**
A weighted average — total active customers ÷ total cohort customers — including only cohorts old enough to have that month.
A simple average of percentages would give a 700-customer cohort the same weight as a 7,000-customer one.

**40. Repeat rate is 3%, but you said 829 second orders happened the same day. Why does that matter?**
Some "repeat" customers placed two orders at once (e.g. separate checkouts). They count as repeat customers in the repeat rate, but not
as retention in the cohort matrix because retention starts at month 1. It is worth mentioning because the true "came back later"
rate is even lower.

---

## G. Power BI & DAX

**41. Describe your data model.**
A star schema: `fact_orders` (one row per order) related many-to-one to `dim_date`, `dim_customers` (with RFM segment) and `dim_state`
(state name and region), plus `fact_order_items` related to `fact_orders` by order_id for category analysis. All relationships are
single-direction so filters flow from dimensions to facts. A separate pre-aggregated `cohort_retention` table feeds the cohort matrix.

**42. Why a separate date table?**
Time-intelligence functions like `DATEADD`, `SAMEPERIODLASTYEAR` and `TOTALYTD` need a continuous calendar marked as a date table. It
also gives one consistent place for year, month name and the trend-window flag.

**43. Explain one DAX measure.**
```DAX
Revenue MoM % =
VAR CurrentRevenue = [Total Revenue]
VAR PreviousRevenue = [Revenue PM]      -- CALCULATE([Total Revenue], DATEADD(dim_date[date], -1, MONTH))
RETURN IF ( NOT ISBLANK ( PreviousRevenue ), DIVIDE ( CurrentRevenue - PreviousRevenue, PreviousRevenue ) )
```
`CALCULATE` with `DATEADD` shifts the date filter back one month; `DIVIDE` avoids divide-by-zero errors; `VAR` makes it readable and
evaluates each value once. For Nov-2017 it returns 53.55%.

**44. What is filter context and context transition?**
Filter context is the set of filters coming from slicers, rows and columns of a visual. `CALCULATE` modifies it. Context transition is
when `CALCULATE` inside a row iteration (like `FILTER(VALUES(customer), CALCULATE(COUNTROWS(fact_orders)) >= 2)`) turns the current row
into a filter — that's how my Repeat Customers measure counts orders per customer.

**45. Calculated column vs measure?**
A calculated column is computed once per row at refresh and stored (e.g. a category label). A measure is computed at query time in the
current filter context (e.g. Total Revenue for whatever is selected). I used measures for all KPIs and did row-level preparation in
Python/Power Query to keep the model small.

---

## H. Results, impact and "what next"

**46. What are your top three recommendations?**
1. Make retention the growth lever — target the high-value one-time buyers with a second-order offer.
2. Protect delivery promises, especially before Black Friday and in Feb–Mar, because being late is linked to much worse reviews.
3. Improve logistics to North/North-East states, where delivery takes 2–3× longer.

**47. If you had more time, what would you add?**
Seller-level performance (which sellers cause late deliveries), text analysis of Portuguese review comments, the geolocation table to
measure seller–customer distance, a churn or CLV model, and an automated pipeline (scheduled SQL refresh feeding Power BI).

**48. What would you do differently?**
Agree the metric definitions with stakeholders first (e.g. GMV vs commission revenue), and build the Power BI model on the MySQL views
directly so there is one source of truth instead of CSV exports.

**49. Any limitations in your analysis?**
No cost or margin data, so I can't measure profit; "revenue" is customer spend, not Olist's commission. The data ends in 2018. The review–
delivery relationship is observational, so other factors could contribute.

**50. What did you learn?**
That most analysis time goes into understanding and validating data, that definitions (like which customer id to use) change conclusions
completely, and that reconciling two independent implementations (SQL and Python) is a cheap, powerful way to trust your numbers.
