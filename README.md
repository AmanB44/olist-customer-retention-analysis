# Olist e-commerce: customer retention and seller supply

An analysis of the public Olist Brazilian e-commerce dataset (about 93,000 customers, 2016-2018) using SQL (SQLite) and Python. It asks three questions:

1. Who are the "high-value" customers, and what do they buy?
2. How many customers come back, and what predicts it?
3. Where is seller supply thin or concentrated, and which regions are under-served?

| Notebook | Question |
|---|---|
| [`01_customers_and_revenue`](notebooks/01_customers_and_revenue.ipynb) | Who are the high-value customers, and what do they buy? |
| [`02_repeat_purchase`](notebooks/02_repeat_purchase.ipynb) | How many customers come back, and what predicts it? |
| [`03_sellers_and_regions`](notebooks/03_sellers_and_regions.ipynb) | Where is supply thin or concentrated, and who is under-served? |

## Key findings

1. **Retention is the main problem.** 97% of customers placed a single order. On average 0.48% of a cohort orders again in month 1. Among customers with at least 180 days of follow-up, 2.8% (1,575 of 55,782) placed a later order more than a day after their first, and in the cohort heatmap most later months sit under 1% of the cohort.
2. **"High value" means recent, one-off big spenders.** The 6,700 High Value customers (7%) are 92% in the most recent recency quartile, 97% in the top spend quartile and 82% single-order customers. They average R$396 per customer against R$72 for Low Value.
3. **With recency held constant, big spenders favour a few categories.** Among recent customers, top spenders over-index on cool_stuff (3.1x), watches_gifts (2.4x), furniture_decor (1.7x) and perfumery (1.6x), and under-index on telephony (0.6x), computers_accessories (0.8x) and bed_bath_table (0.85x). A first-pass comparison suggested auto and health_beauty over-index too, but that was a timing effect. Category price is positively but not significantly associated with lift (Spearman 0.42, p = 0.11, 16 categories).
4. **Repeat rates differ by first-purchase category.** fashion_bags_accessories (4.90%) and bed_bath_table (3.64%) are significantly above the 2.82% average, and cool_stuff (1.71%) is significantly below (Bonferroni-corrected across 18 categories). furniture_decor, sports_leisure and pet_shop look higher but do not survive the correction.
5. **bed_bath_table is the strongest case for recruiting sellers.** About 49 orders per seller against roughly 17 for a typical category (47 in a pre-cutoff sensitivity check), an above-average repeat rate and R$1.02M revenue. Its top 10 sellers handle 54% of orders, and the other 172 sellers perform as well as the leaders (late rate 6.9% vs. 8.2%, 1-2 star share 14.5% vs. 15.1%).
6. **watches_gifts is a high-value category with concentrated supply.** Ten sellers handle 81.5% of its orders. The top 10 perform slightly worse than the rest (late rate 8.0% vs. 5.1%, 1-2 star share 13.8% vs. 10.3%), and one has a 42.6% 1-2 star share. Its repeat rate (2.58%) is not distinguishable from average.
7. **Delivery and reviews matter, but modestly.** Each extra week of first-order delivery is associated with about 8% lower odds of a repeat purchase (OR 0.92, 95% CI 0.86-0.97), and a 1-2 star first review with about 18% lower odds (OR 0.82, 0.68-0.98). Missing the estimated delivery date has no detectable independent effect (OR 1.12, 0.81-1.53). A predictive model on first-order features reaches only ROC-AUC 0.56.
8. **North and Northeast customers return less, and service is worst outside São Paulo.**
   - Compared with the Southeast, North/Northeast customers have about 30% lower odds of returning (OR 0.67, 95% CI 0.56-0.81 unadjusted; 0.70, 0.57-0.85 after adjusting for delivery, lateness, review, price, freight, category and period). Delivery and the other controls explain little of the gap, and the cause is not identified.
   - São Paulo has 42% of customers but roughly 60% of sellers, and customers there wait 8.8 days on average (4.6% late, 10.2% 1-2 star reviews). Much of the North and Northeast waits about 2-3x longer.
   - Rio de Janeiro (13% of customers, roughly 5% of sellers, 7.7% of orders from RJ sellers) waits 15.4 days with 12.2% late and 17.9% 1-2 star reviews, yet its repeat odds match São Paulo's.
   
## Dashboard

A six-page Power BI report built from the analysis outputs. A PDF export is in `dashboard/Olist_Dashboard.pdf`

| Page | What it shows |
|---|---|
| Overview | Headline numbers (93,357 customers, 97% single-order, 2.8% repeat rate), revenue over time and the value segments |
| Customers | Why "High Value" means recent, one-off big spenders, and category lift before and after controlling for recency |
| Retention | Cohort retention heatmap and repeat rate by first-purchase category, with significance |
| Drivers | Repeat rate by delivery time, arrival vs. estimate and first review, plus the model's odds ratios |
| Regions | Customers vs. sellers by state, delivery days by state and a state comparison table |
| Sellers | Repeat rate vs. seller supply by category, top 10 vs. other sellers, and a scorecard of the biggest sellers |

![Overview](images/dashboard_overview.png)
![Customers](images/dashboard_customers.png)
![Retention](images/dashboard_retention.png)
![Drivers](images/dashboard_drivers.png)
![Regions](images/dashboard_regions.png)
![Sellers](images/dashboard_sellers.png)

**How it was built.** `notebooks/export_for_powerbi.py` queries the SQLite database and writes 12 small tables to `data/processed/`, which Power BI loads as CSV. The report uses DAX measures (orders per seller, late rate weighted by orders, repeat rate) and a custom theme (`dashboard/olist_theme.json`). Seller IDs are not included.

**Open it.** Open `dashboard/Olist_Dashboard.pbix` in Power BI Desktop (Windows only). To refresh it, run the export script and point the data source at `data/processed/`.

## Recommendations

1. **Test a second-order incentive**, since retention is the main gap. Run it against a control group and measure 90-day repeat rate, with a separate arm for North/Northeast customers. The data cannot show what would work.
2. **Recruit sellers in bed_bath_table**, and track repeat rate and late rate afterwards. The existing tail performs as well as the leaders, so new sellers should not dilute service.
3. **Reduce dependence on a few watches_gifts sellers.** Review the top 10 sellers' delivery and review performance and follow up on the outlier.
4. **Adopt a seller scorecard** that flags sellers worse than the platform average on late rate (6.9%) and 1-2 star share (12.4%). Six of the 20 biggest sellers in the two categories currently fail both, including bed_bath_table's largest.
5. **Use higher-ticket categories to raise order value, not loyalty.** watches_gifts and cool_stuff attract big spenders, but cool_stuff has the lowest repeat rate, so treat it as an acquisition category.
6. **Improve service in Rio de Janeiro** with more local sellers or fulfilment. The evidence is lateness, delivery time and reviews, not repeat purchase.
7. **Treat delivery speed as a baseline quality criterion for sellers**, but do not expect large retention gains from it alone.

## Limitations

- All results are associations from observational data, not causal effects.
- Repeat purchase means any later order more than a day after the first, for customers with at least 180 days of follow-up. Supply and seller figures use all delivered orders.
- Each order is assigned to its highest-spend category. The seller scorecard covers single-seller orders only.
- Category and seller revenue use item price. Customer-level RFM and monthly revenue use payment value, which includes freight.
- Two years of history, no marketing data, and few repeaters per category (30-200), so category stay rates are imprecise.

## Project structure

```
data/
  retail.db            SQLite database built from the Olist CSVs (not committed)
  processed/           processed tables to csv
dashboard/
  olist_dashboard.pbix
  olist_dashboard.pdf
  olist_theme.json
sql/                   one script per analysis
notebooks/
  helpers.py           shared database connection and SQL helpers
  export_for_powerbi.py 
  01_customers_and_revenue.ipynb
  02_repeat_purchase.ipynb
  03_sellers_and_regions.ipynb
images/                charts saved by the notebooks
src/
  load_data.py         load raw CSV files to SQLite database
```

## How to run

1. Download the Olist dataset from Kaggle and load the CSVs into `data/retail.db`, using the file names as table names (`orders`, `customers`, `order_items`, `products`, `product_category_name_translation`, `order_payments`, `order_reviews`, `sellers`).
2. `pip install pandas numpy matplotlib seaborn scipy statsmodels scikit-learn jupyter`
3. Run the notebooks in order from the `notebooks/` folder. Each one rebuilds the tables and views it needs.
4. Run the export script, then open the dashboard.

SQL used by each notebook:

| Notebook | Scripts |
|---|---|
| 01 | `revenue`, `create_rfm`, `create_product_category_rfm`, `customer_segment_categories`, `customer_spend_segment`, `price_per_category` |
| 02 | `cohort`, `delivery`, `repeat_buyers`, `repeat_features` |
| 03 | `seller_order_facts`, `seller_location`, `customer_location`, `state_delivery`, `product_category`, `pre_cutoff_product_category`, `repeat_buyers`, `category_seller_share`, `top_10_sellers`, `top_10_sellers_vs_everyone` |

## Data

**Dataset source**

Olist, & Sionek, A. (2018). *Brazilian E-Commerce Public Dataset by Olist* [Dataset]. Kaggle. https://doi.org/10.34740/KAGGLE/DSV/195341

**Licence:** Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International (CC BY-NC-SA 4.0).

Dataset available from: https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce