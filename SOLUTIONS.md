# Solutions and reference results

## Dustmark Keep

Run `\i /lab/compare_set.sql` after importing the catalog. The two planned modules need **195 masonry bricks** in Light Bluish Gray. Version 1 of set `910064-1` includes 174 copies of part `98283` in color `71`. That leaves a shortfall of **21** if this set is your only source. The 110 Dark Tan bricks have the same shape but the wrong color.

## 1. Shopping list

Run `\i /lab/shopping_list.sql`. The [query](exercises/shopping_list.sql) sums demand across planned modules first. Subtracting stock once per part prevents the two modules from claiming the same bricks.

| Shape | Color | Required | Available | Shortfall |
| --- | --- | ---: | ---: | ---: |
| Brick 2x2 | Light Bluish Gray | 320 | 270 | 50 |
| Masonry brick 1x2 | Light Bluish Gray | 195 | 150 | 45 |
| Plate 2x4 | Tan | 64 | 40 | 24 |
| Roof slope 2x2 | Dark Bluish Gray | 62 | 50 | 12 |

You need **131 pieces** across four combinations. This exercise uses the fictional stock of 150 masonry bricks. That explains why the shortfall differs from the Dustmark Keep calculation. A part with exactly enough stock stays off the shopping list.

## 2. Query plan and index

```sql
CREATE UNIQUE INDEX price_per_day
    ON price_history (part_id, shop_id, observed_on);
\i /lab/prices.sql
SELECT pg_size_pretty(pg_relation_size('price_per_day'));
```

The B-tree index first locates the matching part and shop. PostgreSQL can then scan the dates for that pair backwards and stop after 20 rows. The unique index also prevents a second price for the same part, shop and date. If the shop recorded several prices per day, you would need a different uniqueness rule.

In a test run, the plan changed from a parallel sequential scan followed by a sort to an `Index Scan Backward`. Buffer accesses at the top node fell from 3,259 to 23, and the index used about 15 MB. Your results depend on the machine, statistics and cache state. For a node with multiple loops, `Rows Removed by Filter` and `actual rows` are per-loop averages. Multiply by `loops` to estimate the total.

The index occupies storage and requires maintenance on inserts and relevant updates. To repeat the experiment, run `DROP INDEX IF EXISTS price_per_day;` in the lab database. This also removes the extra uniqueness check.

## 3. Blocking sessions

A sees 140 after its own update. Under the default `READ COMMITTED` isolation level, B can still read the last committed value of 150. B must wait for A to release the row before it can modify it.

The [diagnostic query](exercises/blocking_sessions.sql) combines `pg_blocking_pids` with `pg_stat_activity`. When you run it in A, `is_current_session` should be true for the blocker. After A rolls back, B updates 150 to 149. Rolling back B restores the original 150.

## 4. Write-ahead logging

Starting with the original data, the three totals are 6,197, 6,297 and 6,197. PostgreSQL writes WAL records when it changes the permanent table. Rolling back makes the changes invisible to subsequent transactions. The WAL position continues to advance.

The difference between the two positions includes all WAL generated across the cluster during the measurement. Checkpoints, full-page images and other sessions can affect the byte count.

## 5. Restore

Both copies of an unchanged lab should contain 500,000 prices totaling 12,075,025 cents and 26 requirement rows totaling 1,504 pieces. Catalog and personal stock counts depend on your imports. The [verification script](exercises/verify_restore.sql) also checks fingerprints of the two personal inventory tables. These are spot checks. Running the shopping list query tests whether the restored data still answers a practical question.

Compare the time it took to restore a usable service with your **recovery time objective (RTO)**. Your **recovery point objective (RPO)** describes how far back you can afford to go when recovering data. A logical dump captures one snapshot. To recover to a chosen point between backups, the next exercise would be a physical base backup with continuous WAL archiving.
