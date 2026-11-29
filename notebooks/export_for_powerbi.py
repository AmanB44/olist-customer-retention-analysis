"""Export small, tidy tables for the Power BI dashboard to data/processed/.

Run from the notebooks folder (next to helpers.py):

    python export_for_powerbi.py

Percentages are stored as numbers from 0 to 100 (for example 2.82 means 2.82%).
model_effects.csv is written by notebook 02, so run that notebook first.
"""
import numpy as np
import pandas as pd
from scipy.stats import binomtest

from helpers import PROCESSED_DIR, REGION_MAP, build, run_sql

STATE_NAMES = {
    "AC": "Acre", "AL": "Alagoas", "AP": "Amapá", "AM": "Amazonas", "BA": "Bahia",
    "CE": "Ceará", "DF": "Distrito Federal", "ES": "Espírito Santo", "GO": "Goiás",
    "MA": "Maranhão", "MT": "Mato Grosso", "MS": "Mato Grosso do Sul", "MG": "Minas Gerais",
    "PA": "Pará", "PB": "Paraíba", "PR": "Paraná", "PE": "Pernambuco", "PI": "Piauí",
    "RJ": "Rio de Janeiro", "RN": "Rio Grande do Norte", "RS": "Rio Grande do Sul",
    "RO": "Rondônia", "RR": "Roraima", "SC": "Santa Catarina", "SP": "São Paulo",
    "SE": "Sergipe", "TO": "Tocantins",
}


def save(df, name):
    df.to_csv(PROCESSED_DIR / f"{name}.csv", index=False, encoding="utf-8")
    print(f"{name}.csv: {len(df):,} rows")


# ---- Monthly revenue (full months only) -------------------------------------
revenue = run_sql("revenue")
revenue["month"] = pd.to_datetime(revenue["month"])
revenue = revenue[(revenue["month"] >= "2017-01-01") & (revenue["month"] <= "2018-08-31")]
save(revenue[["month", "revenue"]], "monthly_revenue")

# ---- Customer segments -------------------------------------------------------
rfm = build("create_rfm", "rfm")
segments = (rfm.groupby("rfm_segment")
            .agg(customers=("customer_unique_id", "size"),
                 avg_spend=("monetary", "mean"),
                 avg_recency_days=("recency_days", "mean"),
                 avg_orders=("frequency", "mean"),
                 pct_most_recent=("recency_score", lambda s: (s == 4).mean() * 100),
                 pct_top_spend=("monetary_score", lambda s: (s == 4).mean() * 100),
                 pct_single_order=("frequency", lambda s: (s == 1).mean() * 100))
            .reset_index())
segments["share_pct"] = segments["customers"] / segments["customers"].sum() * 100
segments["segment_order"] = segments["rfm_segment"].map({"High Value": 1, "Medium Value": 2, "Low Value": 3})
save(segments.sort_values("segment_order"), "segment_summary")

# ---- Category lift: first pass vs. recency-controlled -----------------------
_ = build("create_product_category_rfm", "product_category_rfm")

seg_cat = run_sql("customer_segment_categories")
naive = (seg_cat[seg_cat["rfm_segment"].isin(["High Value", "Low Value"])]
         .pivot(index="product_category_name", columns="rfm_segment", values=["penetration_pct", "customers"]))
naive.columns = [f"{a}_{b}".replace(" ", "_").lower() for a, b in naive.columns]
naive = naive[(naive["customers_high_value"] >= 100) & (naive["customers_low_value"] >= 100)]
naive = (naive["penetration_pct_high_value"] / naive["penetration_pct_low_value"]).rename("first_pass_lift")

spend = run_sql("customer_spend_segment")
top = spend[spend["spend_segment"] == "Top spend"].set_index("product_category_name")
low = spend[spend["spend_segment"] == "Low spend"].set_index("product_category_name")
both = top.join(low, lsuffix="_top", rsuffix="_low", how="inner")
both = both[(both["customers_top"] >= 100) & (both["customers_low"] >= 100)]
controlled = (both["penetration_pct_top"] / both["penetration_pct_low"]).rename("recency_controlled_lift")

price = run_sql("price_per_category")[["product_category", "average_price"]].set_index("product_category")
lift = (pd.concat([naive, controlled], axis=1).rename_axis("product_category")
        .join(price, how="left").reset_index())
save(lift, "category_lift")

# ---- Cohort retention (2017-01 onwards, months 1+) --------------------------
cohort = run_sql("cohort")
matrix = cohort.pivot(index="cohort_month", columns="month_number", values="active_customers")
sizes = cohort[cohort["month_number"] == 0].set_index("cohort_month")["active_customers"]
ret = (matrix.div(sizes, axis=0) * 100).loc["2017-01":"2018-03", 1:]
ret_long = (ret.reset_index()
            .melt(id_vars="cohort_month", var_name="month_number", value_name="retention_pct")
            .dropna())
ret_long["cohort_size"] = ret_long["cohort_month"].map(sizes)
save(ret_long.sort_values(["cohort_month", "month_number"]), "cohort_retention")

# ---- Repeat rate by first-purchase category ---------------------------------
rb = run_sql("repeat_buyers")
p0 = rb["overall_repeat_rate_pct"].iloc[0] / 100
rb["p_value"] = [binomtest(int(k), int(n), p0).pvalue
                 for k, n in zip(rb["repeat_customers"], rb["first_order_customers"])]
rb["significant"] = rb["p_value"] < 0.05 / len(rb)          # Bonferroni across categories
rb["vs_average"] = np.where(
    ~rb["significant"], "Not significant",
    np.where(rb["repeat_rate_pct"] > rb["overall_repeat_rate_pct"], "Significantly above", "Significantly below"))
save(rb, "repeat_by_category")

# ---- Repeat rate by first-order experience ----------------------------------
delivery = run_sql("delivery")
delivery["dimension_label"] = delivery["dimension"].map(
    {"overall": "Overall", "delivery_time": "Delivery time", "vs_estimate": "Delivery vs. estimate",
     "review_score": "First review score"})
delivery["overall_repeat_rate_pct"] = delivery.loc[delivery["dimension"] == "overall", "repeat_rate_pct"].iloc[0]
save(delivery, "repeat_by_experience")

# ---- Customers, sellers and delivery by state --------------------------------
seller_order_facts = build("seller_order_facts", "seller_order_facts", kind="VIEW")   # state_delivery reads it
state_delivery = run_sql("state_delivery").rename(columns={"customer_state": "state"})
customers = run_sql("customer_location")[["customer_state", "customer_count"]].rename(columns={"customer_state": "state"})
sellers = run_sql("seller_location")[["seller_state", "seller_count"]].rename(columns={"seller_state": "state"})

state = (customers.merge(sellers, on="state", how="outer")
         .merge(state_delivery, on="state", how="left")
         .fillna({"customer_count": 0, "seller_count": 0}))
state["customers_pct"] = state["customer_count"] / state["customer_count"].sum() * 100
state["sellers_pct"] = state["seller_count"] / state["seller_count"].sum() * 100
state["state_name"] = state["state"].map(STATE_NAMES)
state["country"] = "Brazil"
state["region"] = state["state"].map(REGION_MAP)
state["enough_orders"] = state["orders"].fillna(0) >= 500        # small states are too noisy to compare
save(state, "state_summary")

# ---- Category supply, concentration and repeat rate -------------------------
pc = run_sql("product_category")
supply = (pc.groupby("product_category")
          .agg(orders=("orders", "sum"), sellers=("sellers", "sum"), revenue=("revenue", "sum"))
          .reset_index())
supply["orders_per_seller"] = supply["orders"] / supply["sellers"]
supply["revenue_per_order"] = supply["revenue"] / supply["orders"]

share = run_sql("category_seller_share").rename(columns={"category": "product_category"})
supply = supply.merge(share[["product_category", "top3_share_pct", "top10_share_pct"]],
                      on="product_category", how="left")
supply = supply.merge(rb[["product_category", "first_order_customers", "repeat_customers",
                          "repeat_rate_pct", "vs_average"]], on="product_category", how="left")

supply["tail_orders_per_seller"] = np.nan        # orders per seller outside the top 10 (categories with 50+ sellers)
big = supply["sellers"] >= 50
supply.loc[big, "tail_orders_per_seller"] = (
    supply.loc[big, "orders"] * (1 - supply.loc[big, "top10_share_pct"] / 100)
    / (supply.loc[big, "sellers"] - 10))
save(supply, "category_supply")

# ---- Seller scorecard --------------------------------------------------------
late_avg = seller_order_facts["is_late"].mean() * 100
low_avg = seller_order_facts["low_review"].mean() * 100

top10 = run_sql("top_10_sellers").drop(columns="seller_id")          # refer to sellers by rank only
top10["platform_late_rate_pct"] = late_avg
top10["platform_low_review_pct"] = low_avg
top10["worse_than_platform_on_both"] = (top10["late_rate_pct"] > late_avg) & (top10["low_review_pct"] > low_avg)
save(top10, "seller_scorecard")
save(run_sql("top_10_sellers_vs_everyone"), "seller_tiers")

# ---- Headline numbers for the KPI cards -------------------------------------
overall = delivery[delivery["dimension"] == "overall"].iloc[0]
kpis = pd.DataFrame([{
    "customers": len(rfm),
    "pct_single_order": (rfm["frequency"] == 1).mean() * 100,
    "eligible_customers": overall["customers"],
    "repeat_customers": overall["repeat_customers"],
    "repeat_rate_pct": overall["repeat_rate_pct"],
    "total_revenue": revenue["revenue"].sum(),
    "platform_late_rate_pct": late_avg,
    "platform_low_review_pct": low_avg,
}])
save(kpis, "kpis")

print(f"\nDone. Files are in {PROCESSED_DIR}. Run notebook 02 to create model_effects.csv.")
