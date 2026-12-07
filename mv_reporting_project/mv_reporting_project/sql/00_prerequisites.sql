-- Run as a DBA (e.g. SYSTEM). Replace REPORT_USER with your schema.
-- Needed for: creating MVs, query rewrite, and DBMS_SCHEDULER jobs.
GRANT CREATE TABLE, CREATE VIEW, CREATE PROCEDURE, CREATE SEQUENCE TO report_user;
GRANT CREATE MATERIALIZED VIEW TO report_user;
GRANT QUERY REWRITE TO report_user;
GRANT CREATE JOB TO report_user;
GRANT SELECT ANY DICTIONARY TO report_user;  -- optional, for monitoring
