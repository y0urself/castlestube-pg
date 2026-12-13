# Five PostgreSQL exercises

Start the lab using the [quick start](README.md#quick-start). These exercises use the fictional data in the `public` schema. You can skip the catalog import.

For each new SQL session, open a terminal in the project directory and run `docker compose exec db psql -U lab -d castle`. Use `\q` to return to the shell. Check the [solutions](SOLUTIONS.md) when you are ready.

For a hands-on introduction to changing tables and adding rows, try [Plan a building](PLANNING.md). The optional palette step uses the catalog.

## 1. One shopping list for two buildings

The chapel needs 85 Light Bluish Gray masonry bricks. The keep needs 110. You have 150 in stock. Each building looks feasible on its own.

Write a query that gives you a single shopping list for **all planned modules**. Show shape, color, total demand, stock on hand and the shortfall. List the largest shortfall first. Stock counts already exclude parts used in completed modules.

- Join `modules.id` to `requirements.module_id`. Use `modules.status` to distinguish `planned` from `built`.
- Join `parts.id` to `requirements.part_id`. Compare `requirements.qty` with `parts.on_hand`.
- Check that each combination of part and color appears at most once. What should happen when the stock exactly matches the demand?

## 2. Speed up a price query

An endpoint returns the latest 20 prices for a particular part at one shop. The table holds half a million prices. Run this command twice in psql to examine the plan and the effect of caching.

```sql
\i /lab/prices.sql
```

The script runs `EXPLAIN (ANALYZE, BUFFERS)` on this query.

```sql
SELECT observed_on, unit_cents
FROM price_history
WHERE part_id = 42 AND shop_id = 7
ORDER BY observed_on DESC
LIMIT 20;
```

1. Estimate how many rows PostgreSQL examines. Where does it sort the data?
2. Design an index that supports both filtering and ordering. The shop records a single price per part per day.
3. Run the measurement again. Compare the plan, buffer counts at the top node and execution time. Adding the counts across nodes would double-count some work.
4. Measure the size of your index. What extra work does each insert require?

## 3. Find out why a stock update is stuck

Open two separate psql sessions. In **session A**, run this block and leave the transaction open.

```sql
BEGIN;
UPDATE parts SET on_hand = on_hand - 10 WHERE id = 42 RETURNING on_hand;
```

Switch to **session B** and start a second transaction.

```sql
BEGIN;
SET LOCAL lock_timeout = '2min';
SELECT on_hand FROM parts WHERE id = 42;
UPDATE parts SET on_hand = on_hand - 1 WHERE id = 42 RETURNING on_hand;
```

While the update in B waits, run the diagnostic query in **session A**.

```sql
\i /lab/blocking_sessions.sql
```

Which process is waiting? Which one is blocking it? Why could B run its `SELECT`?

Run `ROLLBACK;` in A first. Observe the value returned in B, then run `ROLLBACK;` in B. If the lock timeout expires, roll back both sessions in the same order.

## 4. Does a rollback rewind the write-ahead log?

Open a fresh psql session. Predict how the total stock count and the write-ahead log (WAL) position will change when you update every part and roll back the transaction.

```sql
\i /lab/wal.sql
```

Read [the script](exercises/wal.sql). How can the total be the same before and after the transaction while the WAL position advances? Repeat the exercise and compare the number of bytes.

## 5. Restore a backup and test it

Pause all writes. Run these commands individually from your **shell** in the project directory. Continue only if the previous command succeeded. The backup includes the entire database, including any catalog and inventory you imported.

The commands assume the target database `castle_restore` and the dump files do not exist yet. Choose fresh names for subsequent runs.

```bash
docker compose exec db psql -X -U lab -d castle -v ON_ERROR_STOP=1 -f /lab/verify_restore.sql
docker compose exec db pg_dump -U lab -d castle -Fc -f /tmp/castle_backup.dump
docker compose cp db:/tmp/castle_backup.dump ./castle_backup.dump
docker compose cp ./castle_backup.dump db:/tmp/restore_input.dump
docker compose exec db createdb -U lab castle_restore
docker compose exec db pg_restore -U lab --exit-on-error --single-transaction -d castle_restore /tmp/restore_input.dump
docker compose exec db psql -X -U lab -d castle_restore -v ON_ERROR_STOP=1 -f /lab/verify_restore.sql
```

Compare the first and last results. Only the database names should differ. The two `docker compose cp` commands test a round trip through the host filesystem. If you have entered real stock counts, keep a separate copy of the dump outside the project directory.

**Extra challenge** — Run `docker compose exec db psql -U lab -d castle_restore` and confirm the database with `SELECT current_database();`. Compare the shopping list from exercise 1 in both databases. Time the recovery and estimate how many changes you would lose if the source failed now.
