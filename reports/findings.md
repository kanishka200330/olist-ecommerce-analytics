# Findings & Recommendations

Every number below comes from running the SQL (`reports/sql_outputs/`) and the notebooks on the real Olist dataset.
SQL and Python results were cross-checked and match exactly.

**Scope:** delivered orders only (96,478 of 99,441). Revenue = item price + freight. Customer = `customer_unique_id`.
Monthly trends use Jan-2017 → Aug-2018 (the months before and after have only a handful of orders).

---

## 1. Sales & revenue

| KPI | Value |
|---|---|
| Delivered orders | 96,478 |
| Unique customers | 93,358 |
| Total revenue | R$ 15,419,773.75 |
| Average order value (AOV) | R$ 159.83 |
| Median order value | R$ 105.28 |
| Items per order | 1.14 |
| Freight as % of revenue | 14.26% |

- **Growth was driven by volume, not basket size.** Jan–Aug 2018 vs Jan–Aug 2017: revenue **+143.4%**, orders **+139.9%**, AOV only **+1.4%** (R$ 157.87 → R$ 160.12).
- **Peak month: Nov-2017** (Black Friday) — R$ 1,153,364 from 7,289 orders, **+53.6% MoM**. Dec-2017 then had the largest drop, **−26.9% MoM**.
- Monthly AOV stayed in a narrow band (**R$ 146.25 – R$ 169.98**) across all 20 months.
- Revenue plateaued in 2018: from Apr-2018 to Aug-2018 monthly revenue stayed between about R$ 0.99M and R$ 1.13M, with MoM changes between −10.4% and +1.6%.
- **Categories:** the top 10 of 73 categories generate **62.4%** of revenue. Leaders: health_beauty (9.16%), watches_gifts (8.20%), bed_bath_table (7.95%), sports_leisure (7.25%), computers_accessories (6.70%).
- **Geography:** São Paulo alone is **37.42%** of revenue; SP + RJ + MG = **62.5%**. Distant states have *higher* AOV (e.g. PB R$ 266.61 vs SP R$ 142.46), partly because freight is a bigger share of their order value (PB 18.32%).
- **Payments:** credit card carries **78.46%** of the amount paid (avg 3.50 instalments), boleto **17.96%**, voucher 2.22%, debit card 1.35%.

## 2. Customers & retention

| KPI | Value |
|---|---|
| Customers with 2+ orders | 2,801 (**3.00%**) |
| Revenue from repeat customers | **5.60%** |
| Avg revenue per customer — repeat vs one-time | R$ 308.53 vs R$ 160.73 |
| Avg days from 1st to 2nd order | 81.2 (829 second orders were placed on the same day as the first) |
| Customers who returned within 12 months (eligible cohorts) | **3.03%** |

**Cohort retention** — of each monthly cohort, only **0.2%–0.7%** buy again in month 1 (weighted average **0.48%**), falling to about 0.2% by month 6–12. Every cohort is below 1% in every later month.

**RFM segmentation** (R and M by quintile, F by order count):

| Segment | Customers | % customers | % revenue | Avg spend |
|---|---|---|---|---|
| Recent High-Value | 14,413 | 15.44% | 28.23% | R$ 302.05 |
| At Risk High-Value | 13,782 | 14.76% | 27.51% | R$ 307.76 |
| Need Attention | 18,064 | 19.35% | 17.74% | R$ 151.45 |
| Hibernating | 22,570 | 24.18% | 10.64% | R$ 72.70 |
| Recent Low-Value | 21,728 | 23.27% | 10.27% | R$ 72.90 |
| Champions | 1,201 | 1.29% | 2.51% | R$ 322.76 |
| Loyal Customers | 1,164 | 1.25% | 2.28% | R$ 302.51 |
| Cannot Lose Them | 436 | 0.47% | 0.81% | R$ 285.38 |

- The two **high-value single-purchase segments** hold **30.2% of customers but 55.7% of revenue** — the clearest target for retention marketing.
- Because 97% of customers bought once, Frequency hardly varies; the segmentation is effectively Recency × Monetary.

## 3. Delivery performance

| KPI | Value |
|---|---|
| Avg delivery time | 12.50 days (median 10) |
| On-time delivery | **93.23%** |
| Late orders | 6,534 |
| Avg delay when late | 10.62 days |
| Avg arrival vs estimate (all orders) | 11.88 days **early** |

- Estimated dates are very conservative: on average orders arrive ~12 days before the promised date.
- **Worst months:** Mar-2018 (81.04% on time), Feb-2018 (85.87%), Nov-2017 (87.60%, Black Friday volume).
- **Geography:** SP averages **8.70 days**; the slowest states are RR (29.34), AP (27.18), AM (26.36), AL (24.50), PA (23.73). AL has the lowest on-time rate (78.59%). Among large states (1,000+ orders), CE (86.24%), BA (87.84%) and RJ (87.89%) have the lowest on-time rates.

## 4. Reviews

| | Orders | Avg review | 1–2 star share | 5 star share |
|---|---|---|---|---|
| On time | 89,936 | **4.28** | 9.54% | 62.01% |
| Late | 6,534 | **2.26** | 62.87% | 16.27% |

- Overall average **4.14**; 58.91% of orders get 5 stars, 10.05% get 1 star.
- Reviews fall fast with delay: on time 4.28 → 1–3 days late 3.28 → 4–7 days 2.09 → 8–14 days 1.67 → 15+ days 1.72.
- Month by month, on-time % and average review move together (correlation **0.91** across the 20 months); the Feb–Mar 2018 delivery dip shows up as the lowest review months (3.86 and 3.80).

---

## Recommendations

1. **Make retention the growth lever.** With only 3% repeat customers, even a small lift matters. Target *Recent High-Value* customers with a second-order incentive within the first 1–3 months, and run win-back campaigns for *At Risk High-Value* customers.
2. **Protect delivery promises.** Being late is the strongest driver of bad reviews seen in this data (4.28 vs 2.26). Add carrier capacity before peak periods (Black Friday, Feb–Mar), and monitor on-time % weekly by state.
3. **Fix the North/North-East experience.** Delivery takes roughly 2–3× longer than in SP (e.g. CE 21.2, PA 23.7 vs SP 8.7 days). Regional fulfilment partners or sellers closer to these states would cut delivery time and freight cost.
4. **Tighten delivery estimates.** Orders arrive ~12 days early on average; more accurate (shorter) estimates could improve conversion at checkout without hurting on-time %. This should be A/B tested.
5. **Grow basket size.** AOV has been flat for 20 months; bundles and free-shipping thresholds are levers to test.

## Limitations
- Data covers Sep-2016 → Oct-2018 and only orders placed on Olist's marketplace; no marketing, cost or margin data, so profit cannot be measured.
- "Revenue" is customer spend (GMV incl. freight), not Olist's commission income.
- Correlation between lateness and reviews is strong, but this is observational data — other factors (product quality, seller) also affect reviews.
- The analysis used a copy of the dataset whose row counts are listed in `data/README.md`. If your download has different row counts, re-run the notebooks — numbers may shift slightly.
