-- Removes everything created by this project.
BEGIN DBMS_SCHEDULER.DROP_JOB('NIGHTLY_MV_REFRESH_JOB', TRUE); EXCEPTION WHEN OTHERS THEN NULL; END;
/
DROP PROCEDURE refresh_reporting_mvs;
DROP MATERIALIZED VIEW mv_sales_daily;
DROP MATERIALIZED VIEW mv_sales_by_product;
DROP MATERIALIZED VIEW mv_sales_region_month;
DROP MATERIALIZED VIEW mv_customer_summary;
DROP TABLE mv_perf_results PURGE;
DROP TABLE mv_refresh_log PURGE;
DROP TABLE order_items PURGE;
DROP TABLE orders PURGE;
DROP TABLE products PURGE;
DROP TABLE customers PURGE;
