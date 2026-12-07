Reporting Schema with Materialized Views and Nightly Refresh (Oracle)
Implements the four task steps:

Identify key reporting aggregates – docs/01_reporting_aggregates.md
Create materialized views for each aggregate – sql/02_materialized_views.sql
Set up DBMS_SCHEDULER jobs for nightly refresh – sql/03_refresh_procedure_and_scheduler.sql
Validate query performance improvements – sql/04_validate_performance.sql
Supporting scripts: 00_prerequisites.sql (DBA grants), 01_base_schema.sql (tables + sample data), 99_cleanup.sql, run_all.sql.

How to run (Oracle 12c or later)
As a DBA, edit the user name in sql/00_prerequisites.sql and run it.
Connect as that user, cd into the sql folder, then run:
@run_all.sql
Check results:
SELECT * FROM mv_refresh_log;
SELECT * FROM mv_perf_results;
Plan from step 4 should show MAT_VIEW REWRITE ACCESS FULL.
Design notes
MVs use REFRESH COMPLETE ON DEMAND + ENABLE QUERY REWRITE, so reports can keep querying the base tables and the optimizer substitutes the MV automatically.
refresh_reporting_mvs refreshes each MV separately and logs success/failure in MV_REFRESH_LOG.
Job NIGHTLY_MV_REFRESH_JOB runs daily at 02:00 (FREQ=DAILY; BYHOUR=2).
Manual run: EXEC DBMS_SCHEDULER.RUN_JOB('NIGHTLY_MV_REFRESH_JOB', TRUE);
Disable/enable: EXEC DBMS_SCHEDULER.DISABLE('NIGHTLY_MV_REFRESH_JOB');
