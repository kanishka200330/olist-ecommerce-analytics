# Power BI Dashboard — Step-by-Step Build Guide

Power BI Desktop runs only on Windows, so the `.pbix` file is built by you on your laptop (about 60–90 minutes the first time).
Everything it needs is ready: the CSVs in `exports/`, the measures in `DAX_measures.md`, the model in `data_model.md`,
the colour theme `olist_theme.json`, and a picture of each finished page in `reports/figures/06_dashboard_preview_*.png`.

When you finish, save it as **`powerbi/Olist_Sales_Customer_Retention.pbix`** and export screenshots of each page to
`reports/figures/` for the README.

---

## Part A — Load and model the data (≈20 min)

1. **Install** Power BI Desktop (free, Microsoft Store).
2. **File → Options → Current file → Data load:** untick *Auto date/time*.
3. **Home → Get data → Text/CSV** and load each file in `powerbi/exports/`:
   `fact_orders`, `fact_order_items`, `dim_customers`, `dim_date`, `dim_state`, `cohort_retention`.
   Click **Transform Data** (Power Query) the first time and check the column types:
   - all `*_id` columns → **Text**
   - `order_date`, `order_month`, `delivered_date`, `estimated_date`, `date`, `month_start`, `first_order_date`, `cohort_month`, `last_purchase` → **Date**
   - money columns (`revenue`, `price`, `freight_value`, `product_value`, `item_revenue`, `monetary`) → **Fixed decimal number**
   - `retention_pct` → **Decimal number**; `is_on_time`, counts, days and scores → **Whole number**
   - `dim_state.csv` is UTF-8 — if accents look wrong, set *File origin* = 65001: Unicode (UTF-8).
   Then **Close & Apply**.
4. **Model view:** create the 4 relationships listed in `data_model.md` (drag `fact_orders[order_date]` onto `dim_date[date]`, etc.).
   Make sure all are *Many-to-one, Single* direction. Delete any relationship Power BI auto-created that is not in the list.
5. **Mark `dim_date` as the date table** and set the sort-by columns (`month_name` by `month_number`, `lateness_bucket` by `lateness_order`).
6. **View → Themes → Browse for themes** → select `olist_theme.json`.
7. **Home → Enter data** → name the table `_Measures` → Load. Add every measure from `DAX_measures.md`
   (select `_Measures`, then *New measure*). Set formats: currency measures → `R$` with thousands separator; % measures → Percentage.
8. **Quick check:** drop `Total Revenue` on a card — it must show **15,419,773.75** (R$ 15.42M). If not, recheck step 3 types.

---

## Part B — Page 1: Sales Overview (≈20 min)

Canvas: 16:9. Title text box: **"Sales Overview"** with a subtitle card showing the `Selected Period` measure.

| Area | Visual | Fields |
|---|---|---|
| Top row | 4 × **Card** | `Total Revenue`, `Total Orders`, `AOV`, `Revenue MoM %` (conditional font colour: Field value → `MoM Colour`) |
| Left slicers | **Slicer** (Between) | `dim_date[date]` |
|  | **Slicer** (dropdown) | `dim_state[region]`, `fact_orders[payment_type]` |
| Middle, wide | **Line and clustered column chart** | X: `dim_date[year_month]` · Column: `Total Revenue` · Line: `AOV` |
| Middle, right | **Donut chart** | Legend: `fact_orders[payment_type]` · Values: `Total Revenue` |
| Bottom left | **Clustered bar chart** | Y: `fact_order_items[category]` · X: `Category Revenue` · Filter: Top N = 10 by `Category Revenue` |
| Bottom right | **Clustered column chart** or **Filled map** | `dim_state[state_name]` (map) / `fact_orders[customer_state]` (column) · `Total Revenue` |
| Optional | **Table** | `dim_date[year_month]`, `Total Revenue`, `Revenue MoM %`, `Orders MoM %`, `AOV` (conditional formatting: data bars on revenue, red/blue icons on MoM %) |

Tip: add a **page-level filter** `dim_date[in_trend_window] = 1` to the trend chart only (visual-level filter) so the
tiny first/last months don't distort growth — exactly as in the Python and SQL analysis.

---

## Part C — Page 2: Customer Analytics (≈20 min)

| Area | Visual | Fields |
|---|---|---|
| Top row | 4 × **Card** | `Customers`, `Repeat Customer Rate`, `Repeat Customer Revenue %`, `Revenue per Customer` |
| Slicers | **Slicer** | `dim_customers[segment]`, `dim_state[region]` |
| Middle left | **Clustered bar chart** | Y: `dim_customers[segment]` · X: `Segment % of Customers`, `Segment % of Revenue` |
| Middle right | **Line chart** | X: `dim_date[year_month]` · Y: `New Customers` (visual filter `in_trend_window = 1`) |
| Bottom left | **Matrix** (cohort heat-map) | Rows: `cohort_retention[cohort_month]` · Columns: `cohort_retention[month_number]` · Values: `Cohort Retention %` · Filter: `month_number` 1 to 12 · Conditional formatting → Background colour → gradient white → `#2563EB` |
| Bottom right | **Table** | `dim_customers[segment]`, `Segment Customers`, `Segment Revenue`, `Avg Recency Days` |
| Optional | **Scatter chart** | X: `dim_customers[recency_days]` (avg) · Y: `dim_customers[monetary]` (avg) · Legend/Details: `segment` |

Text box with the takeaway: *"97% of customers buy only once — retention, not acquisition, is the growth lever."*

Note: the segment visuals use `dim_customers`, which is not filtered by the date slicer (RFM is calculated over the whole
history on purpose). Use **Edit interactions** to stop the date slicer from affecting them, so users aren't confused.

---

## Part D — Page 3: Delivery Performance (≈20 min)

| Area | Visual | Fields |
|---|---|---|
| Top row | 4 × **Card** | `Avg Delivery Days`, `On-Time %`, `Late Orders`, `Avg Review Score` |
| Slicers | **Slicer** | `dim_date[date]`, `dim_state[region]` |
| Middle, wide | **Line chart** (secondary axis) | X: `dim_date[year_month]` · Y: `On-Time %` · Secondary Y: `Avg Review Score` |
| Middle right | **Clustered column chart** | X: `fact_orders[lateness_bucket]` (sorted by `lateness_order`) · Y: `Avg Review Score` |
| Bottom left | **Clustered column chart** | X: `fact_orders[customer_state]` · Y: `Avg Delivery Days` · sort descending · conditional colour by `On-Time %` |
| Bottom right | **Column chart** | X: `fact_orders[review_score]` · Y: `Total Orders` |
| Optional | **Card** pair | `Avg Review (On Time)` vs `Avg Review (Late)` — the single most persuasive number on the page |

---

## Part E — Finish and publish (≈10 min)
1. Add page navigation buttons (Insert → Buttons → Navigator → Page navigator).
2. Check every card against the "Expected" column in `DAX_measures.md`.
3. **File → Save as** `powerbi/Olist_Sales_Customer_Retention.pbix`.
4. **File → Export → Export to PDF** → save as `reports/Olist_Dashboard.pdf` (recruiters can open a PDF without Power BI).
5. Screenshot each page into `reports/figures/powerbi_page1_sales.png`, `powerbi_page2_customers.png`, `powerbi_page3_delivery.png`
   and replace the preview images in `README.md`.
6. (Optional) Publish to Power BI Service → *Publish to web* gives a public link for your resume — only with a personal account, and
   only because this dataset is public.

The `.pbix` will be roughly 15–30 MB — fine for GitHub (limit 100 MB per file).
