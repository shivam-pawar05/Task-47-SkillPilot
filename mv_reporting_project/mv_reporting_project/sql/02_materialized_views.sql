-- Step 2: Create one materialized view per reporting aggregate (see docs/01_reporting_aggregates.md)
-- All MVs: BUILD IMMEDIATE, COMPLETE refresh ON DEMAND (driven by the nightly job),
-- ENABLE QUERY REWRITE so the optimizer can transparently use them.

-- MV1: Daily sales
CREATE MATERIALIZED VIEW mv_sales_daily
  BUILD IMMEDIATE
  REFRESH COMPLETE ON DEMAND
  ENABLE QUERY REWRITE
AS
SELECT TRUNC(o.order_date)                                   AS sale_date,
       COUNT(*)                                              AS line_count,
       SUM(oi.quantity)                                      AS units_sold,
       SUM(oi.quantity * oi.unit_price * (1 - oi.discount_pct/100)) AS net_revenue
FROM   orders o
JOIN   order_items oi ON oi.order_id = o.order_id
WHERE  o.status = 'COMPLETE'
GROUP  BY TRUNC(o.order_date);

-- MV2: Sales by product / category
CREATE MATERIALIZED VIEW mv_sales_by_product
  BUILD IMMEDIATE
  REFRESH COMPLETE ON DEMAND
  ENABLE QUERY REWRITE
AS
SELECT p.category,
       p.product_id,
       p.product_name,
       COUNT(*)                                              AS line_count,
       SUM(oi.quantity)                                      AS units_sold,
       SUM(oi.quantity * oi.unit_price * (1 - oi.discount_pct/100)) AS net_revenue
FROM   orders o
JOIN   order_items oi ON oi.order_id   = o.order_id
JOIN   products p     ON p.product_id  = oi.product_id
WHERE  o.status = 'COMPLETE'
GROUP  BY p.category, p.product_id, p.product_name;

-- MV3: Monthly sales by region
CREATE MATERIALIZED VIEW mv_sales_region_month
  BUILD IMMEDIATE
  REFRESH COMPLETE ON DEMAND
  ENABLE QUERY REWRITE
AS
SELECT TRUNC(o.order_date, 'MM')                             AS month_start,
       c.region,
       COUNT(*)                                              AS line_count,
       SUM(oi.quantity)                                      AS units_sold,
       SUM(oi.quantity * oi.unit_price * (1 - oi.discount_pct/100)) AS net_revenue
FROM   orders o
JOIN   order_items oi ON oi.order_id    = o.order_id
JOIN   customers c    ON c.customer_id  = o.customer_id
WHERE  o.status = 'COMPLETE'
GROUP  BY TRUNC(o.order_date, 'MM'), c.region;

-- MV4: Customer lifetime summary
CREATE MATERIALIZED VIEW mv_customer_summary
  BUILD IMMEDIATE
  REFRESH COMPLETE ON DEMAND
  ENABLE QUERY REWRITE
AS
SELECT c.customer_id,
       c.customer_name,
       c.region,
       c.segment,
       COUNT(*)                                              AS line_count,
       MAX(o.order_date)                                     AS last_order_date,
       SUM(oi.quantity * oi.unit_price * (1 - oi.discount_pct/100)) AS lifetime_value
FROM   orders o
JOIN   order_items oi ON oi.order_id    = o.order_id
JOIN   customers c    ON c.customer_id  = o.customer_id
WHERE  o.status = 'COMPLETE'
GROUP  BY c.customer_id, c.customer_name, c.region, c.segment;

-- Indexes on the MVs for fast report lookups
CREATE INDEX idx_mv_daily_date     ON mv_sales_daily(sale_date);
CREATE INDEX idx_mv_prod_cat       ON mv_sales_by_product(category);
CREATE INDEX idx_mv_regmonth       ON mv_sales_region_month(region, month_start);
CREATE INDEX idx_mv_cust_ltv       ON mv_customer_summary(lifetime_value);

-- Stats on the MVs
BEGIN
  FOR m IN (SELECT mview_name FROM user_mviews) LOOP
    DBMS_STATS.GATHER_TABLE_STATS(USER, m.mview_name, cascade => TRUE);
  END LOOP;
END;
/

-- Check
SELECT mview_name, refresh_method, refresh_mode, rewrite_enabled, staleness, last_refresh_date
FROM   user_mviews ORDER BY mview_name;
