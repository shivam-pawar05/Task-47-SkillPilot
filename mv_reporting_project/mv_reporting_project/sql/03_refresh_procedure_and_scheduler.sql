-- Step 3: Refresh procedure + DBMS_SCHEDULER nightly job (02:00 every day)

-- Log table
CREATE TABLE mv_refresh_log (
  log_id      NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  mv_name     VARCHAR2(128) NOT NULL,
  start_time  TIMESTAMP     NOT NULL,
  end_time    TIMESTAMP,
  status      VARCHAR2(10),
  error_msg   VARCHAR2(1000)
);

-- Refresh procedure: refreshes each MV on its own so one failure does not stop the others
CREATE OR REPLACE PROCEDURE refresh_reporting_mvs AS
  TYPE t_names IS TABLE OF VARCHAR2(128);
  l_mvs   t_names := t_names('MV_SALES_DAILY',
                             'MV_SALES_BY_PRODUCT',
                             'MV_SALES_REGION_MONTH',
                             'MV_CUSTOMER_SUMMARY');
  l_start TIMESTAMP;
BEGIN
  FOR i IN 1 .. l_mvs.COUNT LOOP
    l_start := SYSTIMESTAMP;
    BEGIN
      DBMS_MVIEW.REFRESH(list => l_mvs(i), method => 'C', atomic_refresh => FALSE);
      INSERT INTO mv_refresh_log (mv_name, start_time, end_time, status)
      VALUES (l_mvs(i), l_start, SYSTIMESTAMP, 'SUCCESS');
    EXCEPTION
      WHEN OTHERS THEN
        INSERT INTO mv_refresh_log (mv_name, start_time, end_time, status, error_msg)
        VALUES (l_mvs(i), l_start, SYSTIMESTAMP, 'FAILED', SUBSTR(SQLERRM, 1, 1000));
    END;
    COMMIT;
    -- refresh optimizer stats after each refresh
    DBMS_STATS.GATHER_TABLE_STATS(USER, l_mvs(i));
  END LOOP;
END refresh_reporting_mvs;
/

-- Create the nightly job (drops first if it already exists)
BEGIN
  BEGIN
    DBMS_SCHEDULER.DROP_JOB(job_name => 'NIGHTLY_MV_REFRESH_JOB', force => TRUE);
  EXCEPTION WHEN OTHERS THEN NULL;
  END;

  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'NIGHTLY_MV_REFRESH_JOB',
    job_type        => 'STORED_PROCEDURE',
    job_action      => 'REFRESH_REPORTING_MVS',
    start_date      => SYSTIMESTAMP,
    repeat_interval => 'FREQ=DAILY; BYHOUR=2; BYMINUTE=0; BYSECOND=0',
    enabled         => TRUE,
    auto_drop       => FALSE,
    comments        => 'Nightly complete refresh of all reporting materialized views');
END;
/

-- Verify the job
SELECT job_name, enabled, state, repeat_interval, next_run_date
FROM   user_scheduler_jobs
WHERE  job_name = 'NIGHTLY_MV_REFRESH_JOB';

-- Run it once now to test (runs in the current session)
BEGIN
  DBMS_SCHEDULER.RUN_JOB(job_name => 'NIGHTLY_MV_REFRESH_JOB', use_current_session => TRUE);
END;
/

-- Monitoring
SELECT mv_name, status, start_time, end_time, error_msg
FROM   mv_refresh_log ORDER BY log_id DESC;

SELECT job_name, status, actual_start_date, run_duration, errors
FROM   user_scheduler_job_run_details
WHERE  job_name = 'NIGHTLY_MV_REFRESH_JOB'
ORDER  BY log_date DESC;
