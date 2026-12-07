-- Step 0: Base OLTP-style tables + sample data
-- Run as REPORT_USER.

CREATE TABLE customers (
  customer_id    NUMBER        PRIMARY KEY,
  customer_name  VARCHAR2(100) NOT NULL,
  region         VARCHAR2(30)  NOT NULL,
  segment        VARCHAR2(30)  NOT NULL,
  created_date   DATE          NOT NULL
);

CREATE TABLE products (
  product_id    NUMBER        PRIMARY KEY,
  product_name  VARCHAR2(100) NOT NULL,
  category      VARCHAR2(50)  NOT NULL,
  list_price    NUMBER(10,2)  NOT NULL
);

CREATE TABLE orders (
  order_id     NUMBER       PRIMARY KEY,
  customer_id  NUMBER       NOT NULL REFERENCES customers(customer_id),
  order_date   DATE         NOT NULL,
  status       VARCHAR2(20) NOT NULL
);

CREATE TABLE order_items (
  item_id       NUMBER       PRIMARY KEY,
  order_id      NUMBER       NOT NULL REFERENCES orders(order_id),
  product_id    NUMBER       NOT NULL REFERENCES products(product_id),
  quantity      NUMBER(5)    NOT NULL,
  unit_price    NUMBER(10,2) NOT NULL,
  discount_pct  NUMBER(5,2)  DEFAULT 0 NOT NULL
);

CREATE INDEX idx_orders_date     ON orders(order_date);
CREATE INDEX idx_orders_cust     ON orders(customer_id);
CREATE INDEX idx_items_order     ON order_items(order_id);
CREATE INDEX idx_items_product   ON order_items(product_id);

-- ---------- Sample data (500 customers, 50 products, 50k orders, ~150k lines) ----------
INSERT INTO customers
SELECT level,
       'Customer ' || level,
       CASE MOD(level,4) WHEN 0 THEN 'NORTH' WHEN 1 THEN 'SOUTH' WHEN 2 THEN 'EAST' ELSE 'WEST' END,
       CASE MOD(level,3) WHEN 0 THEN 'RETAIL' WHEN 1 THEN 'CORPORATE' ELSE 'SMB' END,
       TRUNC(SYSDATE) - TRUNC(DBMS_RANDOM.VALUE(400,1200))
FROM dual CONNECT BY level <= 500;

INSERT INTO products
SELECT level,
       'Product ' || level,
       CASE MOD(level,5) WHEN 0 THEN 'ELECTRONICS' WHEN 1 THEN 'GROCERY' WHEN 2 THEN 'APPAREL'
                         WHEN 3 THEN 'HOME' ELSE 'TOYS' END,
       ROUND(DBMS_RANDOM.VALUE(5,500),2)
FROM dual CONNECT BY level <= 50;

INSERT INTO orders
SELECT level,
       TRUNC(DBMS_RANDOM.VALUE(1,501)),
       TRUNC(SYSDATE) - TRUNC(DBMS_RANDOM.VALUE(0,365)),
       CASE WHEN DBMS_RANDOM.VALUE < 0.85 THEN 'COMPLETE'
            WHEN DBMS_RANDOM.VALUE < 0.5  THEN 'CANCELLED' ELSE 'PENDING' END
FROM dual CONNECT BY level <= 50000;

INSERT INTO order_items
SELECT (o.order_id - 1) * 3 + n.lvl,
       o.order_id,
       TRUNC(DBMS_RANDOM.VALUE(1,51)),
       TRUNC(DBMS_RANDOM.VALUE(1,11)),
       ROUND(DBMS_RANDOM.VALUE(5,500),2),
       TRUNC(DBMS_RANDOM.VALUE(0,21))
FROM orders o
CROSS JOIN (SELECT level lvl FROM dual CONNECT BY level <= 3) n;

COMMIT;

BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name IN ('CUSTOMERS','PRODUCTS','ORDERS','ORDER_ITEMS')) LOOP
    DBMS_STATS.GATHER_TABLE_STATS(USER, t.table_name, cascade => TRUE);
  END LOOP;
END;
/
