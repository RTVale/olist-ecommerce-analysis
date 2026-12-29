# Run from the package root or Python folder. Notebook includes displayed outputs.

# 1. Load selected columns and audit shape
from pathlib import Path
import pandas as pd
import numpy as np
from IPython.display import display

ROOT = Path.cwd().parent if Path.cwd().name == "Python" else Path.cwd()
SRC = ROOT / "SourceData"
OUT = ROOT / "CleanData"
OUT.mkdir(exist_ok=True)

orders_raw = pd.read_csv(SRC / "olist_orders_dataset.csv", usecols=[
    "order_id", "customer_id", "order_status", "order_purchase_timestamp",
    "order_delivered_customer_date", "order_estimated_delivery_date"])
customers = pd.read_csv(SRC / "olist_customers_dataset.csv", usecols=[
    "customer_id", "customer_unique_id", "customer_state"])
items_raw = pd.read_csv(SRC / "olist_order_items_dataset.csv", usecols=[
    "order_id", "order_item_id", "seller_id", "price", "freight_value"])
payments_raw = pd.read_csv(SRC / "olist_order_payments_dataset.csv", usecols=[
    "order_id", "payment_sequential", "payment_type", "payment_value"])
reviews_raw = pd.read_csv(SRC / "olist_order_reviews_dataset.csv", usecols=[
    "review_id", "order_id", "review_score", "review_creation_date",
    "review_answer_timestamp"])
frames = {"orders": orders_raw, "customers": customers, "items": items_raw,
          "payments": payments_raw, "reviews": reviews_raw}
display(pd.DataFrame([(k, *v.shape) for k, v in frames.items()],
                     columns=["table", "rows", "columns"]))

# 2. Audit keys, missing values and duplicates
audit = pd.DataFrame([
    {"table": n, "rows": len(df), "full_row_duplicates": df.duplicated().sum(),
     "missing_cells": df.isna().sum().sum()}
    for n, df in frames.items()])
display(audit)
keys = [(orders_raw, ["order_id"]), (customers, ["customer_id"]),
        (items_raw, ["order_id", "order_item_id"]),
        (payments_raw, ["order_id", "payment_sequential"])]
for df, key in keys:
    assert not df[key].isna().any().any()
    assert not df.duplicated(key).any(), key
assert orders_raw.customer_id.isin(customers.customer_id).all()
for df in (items_raw, payments_raw, reviews_raw):
    assert df.order_id.isin(orders_raw.order_id).all()
print("Additional review rows beyond one per order:", reviews_raw.order_id.duplicated().sum())
print("All required keys and source foreign-key checks passed.")

# 3. Parse dates and establish the analysis population
orders = orders_raw.copy()
for c in ["order_purchase_timestamp", "order_delivered_customer_date",
          "order_estimated_delivery_date"]:
    orders[c] = pd.to_datetime(orders[c], errors="raise")
orders = orders.loc[orders.order_purchase_timestamp.ge("2017-01-01") &
                    orders.order_purchase_timestamp.lt("2018-09-01")].copy()
orders = orders.merge(customers, on="customer_id", how="left", validate="many_to_one")
assert orders.customer_unique_id.notna().all()
orders["purchase_date"] = orders.order_purchase_timestamp.dt.normalize()
orders["month_start"] = orders.purchase_date.dt.to_period("M").astype(str)
orders["purchase_day_index"] = (orders.purchase_date - pd.Timestamp("1970-01-01")).dt.days
display(orders.order_status.value_counts().rename_axis("status").reset_index(name="orders"))
print("Scoped orders:", len(orders), "| observed purchase months:", orders.month_start.nunique())

# 4. Build delivery eligibility and speed features
actual = orders.order_delivered_customer_date.dt.normalize()
expected = orders.order_estimated_delivery_date.dt.normalize()
days = (actual - orders.purchase_date).dt.days
eligible = (orders.order_status.eq("delivered") & actual.notna() &
            expected.notna() & days.ge(0))
orders["delivery_eligible"] = eligible.astype(int)
orders["late_flag"] = (eligible & actual.gt(expected)).astype(int)
orders["delivery_days"] = days.where(eligible).astype("Int64")
orders["delivery_outcome"] = np.select([~eligible, orders.late_flag.eq(1)],
                                       ["Not eligible", "Late"], default="On time")
orders["speed_band"] = pd.cut(orders.delivery_days.astype(float),
                             bins=[-1, 7, 14, 30, np.inf],
                             labels=["00–07 days", "08–14 days", "15–30 days", "31+ days"])
orders["speed_band"] = orders.speed_band.astype("object").fillna("Not eligible")
display(orders.groupby("delivery_outcome").agg(
    orders=("order_id", "size"), delivery_days_mean=("delivery_days", "mean")))
print("Delivered status without a valid delivery comparison:",
      ((orders.order_status == "delivered") & ~eligible).sum())

# 5. Scope item and payment records; use integer cents
# Amounts are observed BRL, converted to integer centavos for exact totals.
scope = set(orders.order_id)
items = items_raw[items_raw.order_id.isin(scope)].copy()
payments = payments_raw[payments_raw.order_id.isin(scope)].copy()
for c in ["price", "freight_value"]:
    items[c + "_cents"] = (items[c] * 100).round().astype("int64")
payments["payment_cents"] = (payments.payment_value * 100).round().astype("int64")
assert (items[["price_cents", "freight_value_cents"]] >= 0).all().all()
assert payments.payment_cents.ge(0).all()
items = items[["order_id", "order_item_id", "seller_id", "price_cents", "freight_value_cents"]]
payments = payments[["order_id", "payment_sequential", "payment_type", "payment_cents"]]
print("Scoped item rows:", len(items), "| scoped payment rows:", len(payments))
display(payments.groupby("payment_type").payment_cents.agg(["size", "sum"]))

# 6. Deduplicate reviews with a deterministic latest-review rule
reviews = reviews_raw[reviews_raw.order_id.isin(scope)].copy()
for c in ["review_creation_date", "review_answer_timestamp"]:
    reviews[c] = pd.to_datetime(reviews[c], errors="raise")
reviews = reviews.loc[reviews.review_score.between(1, 5)].copy()
review_rows = len(reviews)
reviews = (reviews.sort_values(
    ["order_id", "review_answer_timestamp", "review_creation_date",
     "review_id", "review_score"], ascending=[True, False, False, True, False],
    kind="mergesort").drop_duplicates("order_id", keep="first"))
assert reviews.order_id.is_unique
reviews = reviews[["order_id", "review_score"]]
print("Scoped valid reviews:", review_rows, "| retained:", len(reviews),
      "| extra rows removed:", review_rows - len(reviews))
display(reviews.review_score.value_counts().sort_index())

# 7. Preaggregate child tables before joining to order grain
# Never merge raw items, payments and reviews together: one-to-many rows fan out.
ip = items.groupby("order_id", as_index=False).agg(
    item_rows=("order_item_id", "size"), item_cents=("price_cents", "sum"),
    freight_cents=("freight_value_cents", "sum"))
pp = payments.groupby("order_id", as_index=False).agg(
    payment_rows=("payment_sequential", "size"), payment_cents=("payment_cents", "sum"))
base = orders[["order_id", "customer_unique_id", "customer_state", "order_status",
    "order_purchase_timestamp", "purchase_date", "month_start", "purchase_day_index",
    "delivery_eligible", "late_flag", "delivery_days", "delivery_outcome", "speed_band"]].copy()
fact = (base.merge(ip, on="order_id", how="left", validate="one_to_one")
            .merge(pp, on="order_id", how="left", validate="one_to_one")
            .merge(reviews, on="order_id", how="left", validate="one_to_one"))
fact["has_payment"] = fact.payment_rows.notna().astype(int)
fact["has_items"] = fact.item_rows.notna().astype(int)
fact["reviewed"] = fact.review_score.notna().astype(int)
fact["low_review"] = fact.review_score.le(2).astype(int)
for c in ["item_rows", "item_cents", "freight_cents", "payment_rows", "payment_cents"]:
    fact[c] = fact[c].fillna(0).astype("int64")
fact["review_score"] = fact.review_score.astype("Int64")
assert len(fact) == len(base) and fact.order_id.is_unique
assert fact.payment_cents.sum() == payments.payment_cents.sum()
assert fact.item_cents.sum() == items.price_cents.sum()
assert fact.freight_cents.sum() == items.freight_value_cents.sum()
print("One row per order:", len(fact), "| payment & item totals reconciled.")
display(fact[["has_payment", "has_items", "reviewed", "delivery_eligible", "late_flag"]].sum())

# 8. Compute monthly metrics and observed repeat customers
monthly = fact.groupby("month_start", as_index=False).agg(
    orders=("order_id", "size"), payment_cents=("payment_cents", "sum"),
    eligible=("delivery_eligible", "sum"), late=("late_flag", "sum"))
monthly["late_rate_pct"] = 100 * monthly.late / monthly.eligible
monthly["mom_orders_pct"] = 100 * monthly.orders.pct_change()
display(monthly.round(2))
buyers = fact.groupby("customer_unique_id").size()
print("Distinct buyers:", len(buyers), "| buyers with >=2 observed orders:", buyers.ge(2).sum())

# 9. Compare customer experience and state performance
experience = fact.groupby("delivery_outcome", as_index=False).agg(
    orders=("order_id", "size"), reviewed=("reviewed", "sum"),
    low_reviews=("low_review", "sum"), avg_score=("review_score", "mean"))
experience["low_review_pct"] = 100 * experience.low_reviews / experience.reviewed
display(experience.round(2))
states = fact.groupby("customer_state", as_index=False).agg(
    orders=("order_id", "size"), eligible=("delivery_eligible", "sum"),
    late=("late_flag", "sum"))
states["late_rate_pct"] = 100 * states.late / states.eligible
display(states.loc[states.eligible.ge(300)].sort_values("late_rate_pct", ascending=False).head(10).round(2))

# 10. Export SQL staging and filter-safe Power BI star schema
base.to_csv(OUT / "orders.csv", index=False, date_format="%Y-%m-%d %H:%M:%S")
for name, df in {"items": items, "payments": payments, "reviews": reviews,
                 "order_fact": fact}.items():
    df.to_csv(OUT / (name + ".csv"), index=False, date_format="%Y-%m-%d %H:%M:%S")
# Aggregate at month x state x delivery outcome x speed band, with additive fields.
# No order identifiers or customer identifiers are required by the dashboard.
kpi = (fact.assign(delivery_days_sum=fact.delivery_days.fillna(0),
                   review_score_sum=fact.review_score.fillna(0))
       .groupby(["month_start", "customer_state", "delivery_outcome", "speed_band"],
                as_index=False).agg(
          order_count=("order_id", "size"), paid_orders=("has_payment", "sum"),
          payment_cents=("payment_cents", "sum"), eligible_count=("delivery_eligible", "sum"),
          late_count=("late_flag", "sum"), delivery_days_sum=("delivery_days_sum", "sum"),
          reviewed_count=("reviewed", "sum"), low_review_count=("low_review", "sum"),
          review_score_sum=("review_score_sum", "sum")))
mix = (payments.merge(base[["order_id", "month_start", "customer_state"]],
                      on="order_id", validate="many_to_one")
       .groupby(["month_start", "customer_state", "payment_type"], as_index=False)
       .agg(payment_rows=("payment_sequential", "size"), payment_cents=("payment_cents", "sum")))
dim_month = pd.DataFrame({"month_start": sorted(fact.month_start.unique())})
dim_state = pd.DataFrame({"customer_state": sorted(fact.customer_state.unique())})
for name, df in {"OrderMetrics": kpi, "PaymentMix": mix,
                 "Month": dim_month, "State": dim_state}.items():
    df.to_csv(OUT / (name + ".csv"), index=False)
assert kpi.order_count.sum() == len(fact)
assert kpi.payment_cents.sum() == mix.payment_cents.sum() == fact.payment_cents.sum()
assert kpi.late_count.sum() == fact.late_flag.sum()
assert kpi.reviewed_count.sum() == fact.reviewed.sum()
print("Clean SQL tables and Power BI aggregates exported.")
print("OrderMetrics rows:", len(kpi), "| PaymentMix rows:", len(mix),
      "| Month rows:", len(dim_month), "| State rows:", len(dim_state))
