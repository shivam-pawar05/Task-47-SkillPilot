# Step 1 – Identify Key Reporting Aggregates

Base tables: `CUSTOMERS`, `PRODUCTS`, `ORDERS`, `ORDER_ITEMS`.
Only `COMPLETE` orders count toward revenue.
Net revenue = quantity × unit_price × (1 − discount_pct / 100).

| # | Aggregate | Business question | Grain | Materialized view |
|---|-----------|-------------------|-------|-------------------|
| 1 | Daily sales | How much did we sell each day? | day | `MV_SALES_DAILY` |
| 2 | Sales by product/category | Which products and categories perform best? | product | `MV_SALES_BY_PRODUCT` |
| 3 | Monthly sales by region | How does each region trend month to month? | month × region | `MV_SALES_REGION_MONTH` |
| 4 | Customer lifetime summary | Who are our top customers? | customer | `MV_CUSTOMER_SUMMARY` |

Why materialize these: each requires joining and aggregating the two largest tables
(`ORDERS`, `ORDER_ITEMS`), is read often by dashboards, and tolerates data that is
up to one day old, which makes a nightly refresh acceptable.
