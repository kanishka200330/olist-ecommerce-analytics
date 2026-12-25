# Data

The raw CSV files are **not stored in this GitHub repo** (they are ~120 MB and belong to Olist). Download them once and put them in `data/raw/`.

## Option 1 — Kaggle website (easiest)
1. Go to **https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce** (free Kaggle account needed).
2. Click **Download** → you get `archive.zip`.
3. Unzip it and copy these **8 files** into `data/raw/`:

| File | Rows in the copy used for this project |
|---|---|
| olist_customers_dataset.csv | 99,441 |
| olist_orders_dataset.csv | 99,441 |
| olist_order_items_dataset.csv | 112,650 |
| olist_order_payments_dataset.csv | 103,886 |
| olist_order_reviews_dataset.csv | 100,000 |
| olist_products_dataset.csv | 32,951 |
| olist_sellers_dataset.csv | 3,095 |
| product_category_name_translation.csv | 71 |

The zip also contains `olist_geolocation_dataset.csv` (≈1M rows). It is **not used** in this project — you can leave it out.

## Option 2 — Kaggle command line
```bash
pip install kaggle
# put your API token (kaggle.json from Kaggle → Settings → API → Create New Token) in ~/.kaggle/  (Windows: C:\Users\<you>\.kaggle\)
kaggle datasets download -d olistbr/brazilian-ecommerce -p data/raw --unzip
```

## Check the download
Row counts are printed by `notebooks/01_eda.ipynb` (first table) and by `sql/02_load_data.sql` (last query).
If yours differ from the table above, the dataset version on Kaggle has changed — the code still works, but your numbers will differ slightly from `reports/findings.md`.

## Folders
| Folder | Contents | In Git? |
|---|---|---|
| `raw/` | the 8 original CSVs | No (`.gitignore`) |
| `processed/` | cleaned tables written by notebooks 02, 04, 05 | No — re-create by running the notebooks |

## Licence
Olist dataset: **CC BY-NC-SA 4.0** — free for non-commercial use with attribution to Olist.
