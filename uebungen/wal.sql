-- In einer frischen psql-Sitzung ausführen. WAL-Positionen gelten für den ganzen Cluster.
\set ON_ERROR_STOP on
SELECT pg_current_wal_insert_lsn() AS start_lsn \gset
SELECT sum(on_hand) AS vorher FROM parts;
BEGIN;
UPDATE parts SET on_hand = on_hand + 1;
SELECT sum(on_hand) AS innerhalb FROM parts;
ROLLBACK;
SELECT sum(on_hand) AS nachher FROM parts;
SELECT pg_wal_lsn_diff(pg_current_wal_insert_lsn(), :'start_lsn') AS wal_bytes;
