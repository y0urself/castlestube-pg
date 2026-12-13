-- Run the same query before and after indexing. Unit prices are in cents.
EXPLAIN (ANALYZE, BUFFERS)
SELECT observed_on, unit_cents
FROM price_history
WHERE part_id = 42 AND shop_id = 7
ORDER BY observed_on DESC
LIMIT 20;
