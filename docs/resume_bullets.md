# Resume Bullet Points (numbers from this project)

Pick 3–4 and adjust the wording to match your resume. Every number is backed by the notebooks and SQL output in this repo.

**Olist E-Commerce Sales & Customer Retention Analytics** | MySQL, Python (Pandas), Jupyter, Power BI

- Designed a normalised **MySQL** schema (8 tables, PK/FK constraints) for ~100K real e-commerce orders and wrote **14 data-validation checks** and **18 analytical queries** using **JOINs, CTEs and window functions** (LAG, RANK, NTILE, running totals).
- Cleaned and analysed **96K delivered orders / R$ 15.4M revenue** in **Pandas**; found that **143% YoY revenue growth** was volume-driven, with **AOV flat at ~R$ 160**.
- Built **RFM segmentation** of **93K customers** into 8 segments, identifying two high-value one-time-buyer groups that are **30% of customers but 56% of revenue**.
- Performed **monthly cohort retention** analysis showing only **3% repeat customers** and **<1% month-1 retention**, and recommended retention as the main growth lever.
- Quantified delivery impact: **93.2% on-time rate**, with late orders averaging **2.26★ vs 4.28★** for on-time orders; flagged North/North-East states with **2–3× longer delivery times**.
- Developed a **3-page Power BI dashboard** (Sales, Customers, Delivery) on a **star-schema model** with **40+ DAX measures** including MoM/YoY growth, repeat rate and cohort retention.
- Reconciled SQL and Python outputs to **exact match** on all headline KPIs to ensure accuracy.
