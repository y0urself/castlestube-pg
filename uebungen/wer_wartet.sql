-- In Sitzung A ausführen, während das UPDATE in B wartet.
SELECT a.pid AS wartet, a.wait_event_type, a.wait_event,
       b.pid AS blockiert_durch, b.pid = pg_backend_pid() AS bin_ich_das,
       a.query AS wartender_befehl
FROM pg_stat_activity a
CROSS JOIN LATERAL unnest(pg_blocking_pids(a.pid)) AS blocker(pid)
JOIN pg_stat_activity b ON b.pid = blocker.pid
WHERE a.datname = current_database();
