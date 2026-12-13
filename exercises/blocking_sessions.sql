-- Run in session A while the UPDATE in session B is waiting.
SELECT a.pid AS waiting_pid, a.wait_event_type, a.wait_event,
       b.pid AS blocking_pid, b.pid = pg_backend_pid() AS is_current_session,
       a.query AS waiting_statement
FROM pg_stat_activity a
CROSS JOIN LATERAL unnest(pg_blocking_pids(a.pid)) AS blocker(pid)
JOIN pg_stat_activity b ON b.pid = blocker.pid
WHERE a.datname = current_database();
