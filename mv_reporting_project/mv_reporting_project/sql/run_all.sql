-- Run from SQL*Plus / SQLcl as REPORT_USER (after 00_prerequisites.sql was run by a DBA)
@01_base_schema.sql
@02_materialized_views.sql
@03_refresh_procedure_and_scheduler.sql
@04_validate_performance.sql
