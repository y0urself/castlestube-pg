# Plan a building

Practice in the existing `castle` database. Run one step at a time in `psql`. Each example uses a fictional mill. You can substitute your own project. Keep personal plans and dumps outside this public checkout.

## 1. Change a table

Inspect the table before changing it.

```sql
\d modules
SELECT * FROM modules ORDER BY id;
```

Add an optional `description` column of type `text`. Predict what will be in the new column for each existing row. Then check your prediction.

<details>
<summary>Show the SQL and check the result</summary>

```sql
ALTER TABLE modules ADD COLUMN description text;

SELECT id, name, description IS NULL AS missing_description
FROM modules ORDER BY id;
```

All five original rows should show `t`. A missing value is `NULL`. An empty string is a known value. If you have already added the column, skip the `ALTER TABLE` statement.

</details>

## 2. Add a row and change it

Look at the default for `id` in `\d modules`. The lab uses an integer primary key with no default, so provide a free ID. The example assumes 6 is available.

1. Insert a planned building with a description. Use `RETURNING` to see the inserted row.
2. Revise its description using `UPDATE`. Which condition makes sure you only change your new building?
3. Try both in a transaction. Use `ROLLBACK` to discard the practice row or `COMMIT` to keep your own project. End the transaction before continuing.

<details>
<summary>Show one practice run</summary>

```sql
BEGIN;
INSERT INTO modules (id, name, status, description)
VALUES (6, 'Mill', 'planned', 'A mill by the stream.')
RETURNING *;

UPDATE modules
SET description = 'A watermill with a covered wheel.'
WHERE id = 6 AND name = 'Mill'
RETURNING id, name, description;

ROLLBACK;
```

The example leaves the column in place because step 1 ran before `BEGIN`. If a statement fails inside the transaction, run `ROLLBACK;` before retrying.

</details>

## 3. Choose colors for a building

Import the [bundled catalog](README.md#quick-start) once if `SELECT count(*) FROM rb.colors;` returns zero. Run this in psql to install the [optional schema](exercises/planning.sql). It also adds the description column if you skipped step 1. Running it again preserves your rows.

```sql
\i /lab/planning.sql
\d module_colors
SELECT id, name FROM rb.colors WHERE name ILIKE '%bluish gray%' ORDER BY id;
```

A building can use several colors for its walls. A single color can also appear on walls and trim. Each row describes one building, purpose and Rebrickable color. The primary key prevents duplicate combinations. The foreign key to `rb.colors` is checked at commit so a catalog refresh can replace the rows in one transaction. If a selected ID disappears, the refresh rolls back.

Give the chapel two wall colors. Use its ID from step 1 and the color IDs from the lookup. Display names instead of IDs.

<details>
<summary>Show the palette example</summary>

```sql
INSERT INTO module_colors (module_id, purpose, color_id)
VALUES (4, 'walls', 71), (4, 'walls', 72)
ON CONFLICT DO NOTHING;

SELECT m.name AS building, mc.purpose, c.name AS color
FROM module_colors mc
JOIN modules m ON m.id = mc.module_id
JOIN rb.colors c ON c.id = mc.color_id
ORDER BY building, mc.purpose, color;
```

</details>

## 4. Go from a palette to parts

Which wall colors have appeared on the 1 x 2 masonry brick in the catalog? Change the building, purpose or part number to investigate other candidates.

```sql
SELECT c.name AS color, p.part_num, p.name AS part
FROM modules m
JOIN module_colors mc ON mc.module_id = m.id
JOIN rb.colors c ON c.id = mc.color_id
CROSS JOIN rb.parts p
WHERE m.name = 'Chapel' AND mc.purpose = 'walls'
  AND p.part_num = '98283'
  AND EXISTS (
      SELECT FROM rb.inventory_parts ip
      WHERE ip.part_num = p.part_num AND ip.color_id = c.id
  )
ORDER BY color;
```

Both wall colors in the example appear in the bundled inventories. A match tells you a set inventory lists the combination. An absent match leaves availability open.

A palette alone adds no demand to the [shopping list](EXERCISES.md). That query uses `requirements` and the 100 combinations in `public.parts`. Find the matching lab IDs with `SELECT id, color FROM parts WHERE part_num = '98283';`. Check the current quantities with `SELECT * FROM requirements WHERE module_id = 4;` before making any changes. The stock and quantities in this exercise are fictional.
