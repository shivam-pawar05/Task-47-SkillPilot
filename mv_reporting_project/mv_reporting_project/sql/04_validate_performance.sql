-- Step 4: Validate query performance improvements
-- Compares each report query WITHOUT the MV (NO_REWRITE) vs WITH it (REWRITE).

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET TIMING ON

ALTER SESSION SET query_rewrite_enabled   = TRUE;
ALTER SESSION SET query_rewrite_integrity = ENFORCED;

-- Results table
CREATE TABLE mv_perf_results (
  run_time      TIMESTAMP DEFAULT SYSTIMESTAMP,
  query_name    VARCHAR2(50),
  mode_used     VARCHAR2(20),
  avg_ms        NUMBER(12,2),
  rows_returned NUMBER
);

DECLARE
  c_iter CONSTANT PLS_INTEGER := 5;

  TYPE t_rec IS RECORD (name VARCHAR2(50), sql_text VARCHAR2(4000));
  TYPE t_tab IS TABLE OF t_rec INDEX BY PLS_INTEGER;
  l_q t_tab;

  PROCEDURE bench(p_name VARCHAR2, p_sql VARCHAR2, p_hint VARCHAR2) IS
    l_sql VARCHAR2(4500);
    l_cnt NUMBER;
    l_t0  NUMBER;
  BEGIN
    l_sql := 'SELECT COUNT(*) FROM (' ||
             REPLACE(p_sql, '#HINT#', '/*+ ' || p_hint || ' */') || ')';
    EXECUTE IMMEDIATE l_sql INTO l_cnt;          -- warm-up
    l_t0 := DBMS_UTILITY.GET_TIME;
    FOR i IN 1 .. c_iter LOOP
      EXECUTE IMMEDIATE l_sql INTO l_cnt;
    END LOOP;
    INSERT INTO mv_perf_results (query_name, mode_used, avg_ms, rows_returned)
    VALUES (p_name, p_hint, ((DBMS_UTILITY.GET_TIME - l_t0) * 10) / c_iter, l_cnt);
  END;
BEGIN
  l_q(1).name := 'Daily sales';
  l_q(1).sql_text := q'[SELECT #HINT# TRUNC(o.order_date) AS sale_date, COUNT(*) AS line_count,
       SUM(oi.quantity) AS units_sold,
       SUM(oi.quantity * oi.unit_price * (1 - oi.discount_pct/100)) AS net_revenue
FROM orders o JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.status = 'COMPLETE'
GROUP BY TRUNC(o.order_date)]';

  l_q(2).name := 'Sales by product';
  l_q(2).sql_text := q'[SELECT #HINT# p.category, p.product_id, p.product_name, COUNT(*) AS line_count,
       SUM(oi.quantity) AS units_sold,
       SUM(oi.quantity * oi.unit_price * (1 - oi.discount_pct/100)) AS net_revenue
FROM orders o JOIN order_items oi ON oi.order_id = o.order_id
JOIN products p ON p.product_id = oi.product_id
WHERE o.status = 'COMPLETE'
GROUP BY p.category, p.product_id, p.product_name]';

  l_q(3).name := 'Region monthly sales';
  l_q(3).sql_text := q'[SELECT #HINT# TRUNC(o.order_date, 'MM') AS month_start, c.region, COUNT(*) AS line_count,
       SUM(oi.quantity) AS units_sold,
       SUM(oi.quantity * oi.unit_price * (1 - oi.discount_pct/100)) AS net_revenue
FROM orders o JOIN order_items oi ON oi.order_id = o.order_id
JOIN customers c ON c.customer_id = o.customer_id
WHERE o.status = 'COMPLETE'
GROUP BY TRUNC(o.order_date, 'MM'), c.region]';

  l_q(4).name := 'Customer summary';
  l_q(4).sql_text := q'[SELECT #HINT# c.customer_id, c.customer_name, c.region, c.segment, COUNT(*) AS line_count,
       MAX(o.order_date) AS last_order_date,
       SUM(oi.quantity * oi.unit_price * (1 - oi.discount_pct/100)) AS lifetime_value
FROM orders o JOIN order_items oi ON oi.order_id = o.order_id
JOIN customers c ON c.customer_id = o.customer_id
WHERE o.status = 'COMPLETE'
GROUP BY c.customer_id, c.customer_name, c.region, c.segment]';

  FOR i IN 1 .. l_q.COUNT LOOP
    bench(l_q(i).name, l_q(i).sql_text, 'NO_REWRITE');
    bench(l_q(i).name, l_q(i).sql_text, 'REWRITE');
  END LOOP;
  COMMIT;
END;
/

-- Side-by-side comparison
SELECT b.query_name,
       b.avg_ms                              AS base_tables_ms,
       m.avg_ms                              AS with_mv_ms,
       ROUND(b.avg_ms / NULLIF(m.avg_ms,0),1) AS speedup_x
FROM  (SELECT * FROM mv_perf_results WHERE mode_used = 'NO_REWRITE') b
JOIN  (SELECT * FROM mv_perf_results WHERE mode_used = 'REWRITE')    m
  ON  m.query_name = b.query_name AND m.run_time >= b.run_time
ORDER BY b.query_name;

-- Confirm the optimizer really uses the MV (look for MAT_VIEW REWRITE ACCESS in the plan)
EXPLAIN PLAN FOR
SELECT TRUNC(o.order_date) AS sale_date, COUNT(*) AS line_count,
       SUM(oi.quantity) AS units_sold,
       SUM(oi.quantity * oi.unit_price * (1 - oi.discount_pct/100)) AS net_revenue
FROM orders o JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.status = 'COMPLETE'
GROUP BY TRUNC(o.order_date);

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

-- Simple reports straight off the MVs
SELECT * FROM mv_sales_daily        ORDER BY sale_date DESC FETCH FIRST 10 ROWS ONLY;
SELECT * FROM mv_customer_summary   ORDER BY lifetime_value DESC FETCH FIRST 10 ROWS ONLY;
