-- Run in a fresh psql session. WAL positions apply to the entire cluster.
\set ON_ERROR_STOP on
SELECT pg_current_wal_insert_lsn() AS start_lsn \gset
SELECT sum(on_hand) AS before_update FROM parts;
BEGIN;
UPDATE parts SET on_hand = on_hand + 1;
SELECT sum(on_hand) AS inside_transaction FROM parts;
ROLLBACK;
SELECT sum(on_hand) AS after_rollback FROM parts;
SELECT pg_wal_lsn_diff(pg_current_wal_insert_lsn(), :'start_lsn') AS wal_bytes;
