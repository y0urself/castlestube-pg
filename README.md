# castlestube-pg

A hands-on PostgreSQL 16 lab for CastleStube. Plan a castle build, diagnose a slow price query, trace a lock, and test a database restore.

**Does Dustmark Keep contain enough Light Bluish Gray masonry bricks to build both the chapel and the keep?** Use a real set inventory from Rebrickable and two fictional building plans to find out.

## Quick start

You need Docker with Compose v2 and Python 3.9 or later on the host. The scripts use only the Python standard library. On Windows, use `py` in place of `python3` if you use the Python launcher.

```bash
git clone https://github.com/y0urself/castlestube-pg.git
cd castlestube-pg
docker compose up -d --wait
python3 import_data.py catalog
docker compose exec db psql -U lab -d castle
```

If you already have a volume from the original German version, follow the [upgrade instructions](#upgrade-an-existing-volume) before importing data.

Compose starts an isolated PostgreSQL server with sample data. The importer verifies each file against the [catalog manifest](catalog/manifest.json) and loads all five tables using `COPY`. After cloning the repository and pulling the PostgreSQL image, you can work offline. Neither the importer nor the CI pipeline contacts Rebrickable.

Run this command inside `psql` to see which colors of part `98283` appear in Dustmark Keep.

```sql
\i /lab/dustmark.sql
```

The December 12, 2026 snapshot lists 174 Light Bluish Gray bricks and 110 Dark Tan ones. Try adding up the planned modules' requirements for color `71`. How many more bricks would you need if this set were your only source? Compare your result with [the query](exercises/compare_set.sql) or run `\i /lab/compare_set.sql`.

The [five exercises](EXERCISES.md) also work without importing the catalog. See [solutions](SOLUTIONS.md) for explanations and sample results.

| In psql | What it does |
| --- | --- |
| `\dt` | List the sample tables |
| `\dt rb.*` | List the catalog tables |
| `\d rb.set_parts` | Inspect the view of parts in each set |
| `\d parts` | Show columns, constraints and indexes |
| `\timing` | Toggle query timing |
| `\q` | Return to your shell |

## Upgrade an existing volume

Skip this section for a fresh installation. If your volume predates the English schema, keep the same project directory and volume. Close open transactions and back up your data first. From the project directory, run the following commands in order.

```bash
git pull --ff-only
docker compose up -d --wait
docker compose exec db psql -X -U lab -d castle -v ON_ERROR_STOP=1 -f /migrations/001_english.sql
```

The [migration](migrations/001_english.sql) renames the inventory objects and updates the original sample labels in a single transaction. It preserves stock counts, imported sets, loose parts and the catalog. Running it again on an upgraded database has no effect. Existing set CSV files still work with the old header. Use `disassembled` in new files.

## Explore the data

| Schema | Contents | Effect of a catalog import |
| --- | --- | --- |
| `public` | 100 sample part and color combinations, five modules and 500,000 simulated daily prices | Unchanged |
| `rb` | Rebrickable parts, colors, sets, inventory versions and inventory rows | Replaced in one transaction |
| `inventory` | Your sets and loose parts, initially empty | Your entries stay intact. The available quantities from disassembled sets reflect the new catalog |

The lab uses `parts.id = 42` for the combination of part `98283` and color `71`. Part numbers are text because they may have leading zeros or letters. The price history is fictional.

Find other sets and their inventory versions with this query.

```sql
SELECT s.set_num, s.name, s.year, i.version
FROM rb.sets s JOIN rb.inventories i USING (set_num)
WHERE s.name ILIKE '%black falcon%' OR s.set_num LIKE '910064-%'
ORDER BY s.year DESC, s.set_num, i.version;
```

Choose one inventory version per set. The examples use version 1. The `rb.set_parts` view includes directly listed parts, excludes spares and leaves minifigures and nested sets intact. Its totals can differ from the piece count on the box.

## Add your own inventory

Start with one set or a single drawer. Copy the [set template](examples/sets.csv) or [parts template](examples/parts.csv) to the project root and edit the copy. The templates are tracked publicly. Git ignores personal CSV files, raw downloads and backups by default.

After importing the catalog, run either or both commands in your shell.

```bash
python3 import_data.py sets my-sets.csv
python3 import_data.py parts my-parts.csv
```

- **Sets** use `set_num,version,quantity,disassembled`. The row `910064-1,1,1,false` records one set on display. Only `true` makes its parts available. Avoid counting those parts again as loose pieces.
- **Loose parts** use `part_num,color_id,quantity`. The row `98283,71,37` sets the count to 37. Sum the counts for a given part and color across drawers before importing.
- **Corrections** replace the quantity of each listed key. Reimporting a file leaves the counts unchanged. Omitted keys keep their previous counts. Set a quantity to zero to clear it. To take a set apart, decrease its assembled count and increase its disassembled count in the same file.
- **Files** must use UTF-8 and a comma or semicolon delimiter. The importer also accepts `Part,Color,Quantity` for loose parts. Use Rebrickable IDs. BrickLink XML and order histories require conversion first.
- **Validation** rejects duplicate keys, negative quantities and unknown IDs for positive stock. A failed import rolls back the entire file. The importer checks part and color IDs individually. It cannot confirm whether a part was produced in a particular color.

Use this query to compare the building plans with your own collection. A blank count means you have not recorded that item yet. A recorded zero means you counted it and found none.

```sql
WITH plan AS (
    SELECT p.part_num, p.color_id, p.shape, p.color, sum(r.qty) AS required
    FROM parts p JOIN requirements r ON r.part_id = p.id
    JOIN modules m ON m.id = r.module_id
    WHERE m.status = 'planned'
    GROUP BY p.id
)
SELECT p.shape, p.color, p.required,
       coalesce(a.quantity, l.quantity) AS recorded,
       CASE WHEN a.quantity IS NOT NULL OR l.quantity IS NOT NULL
            THEN greatest(0, p.required - coalesce(a.quantity, l.quantity))
       END AS shortfall
FROM plan p
LEFT JOIN inventory.available_parts a USING (part_num, color_id)
LEFT JOIN inventory.loose_parts l USING (part_num, color_id)
ORDER BY shortfall DESC NULLS LAST, p.shape;
```

## Update or stop the lab

- After a catalog update, run `git pull --ff-only` followed by `python3 import_data.py catalog`. Close open transactions first so they cannot block the import. The [catalog guide](catalog/README.md) explains how to prepare a new snapshot or use local exports.
- Pause the database with `docker compose stop` and resume it with `docker compose up -d --wait`. If startup fails, check `docker compose ps` and `docker compose logs db`.
- PostgreSQL runs the scripts in `init/` only when the data directory is empty. **Deleting the Docker volume also deletes your inventory.** Keep a separate copy of your CSV files and practice restoring a backup before using real data. The fixed lab password and administrative role are for this isolated container only. Compose publishes no host port.

## Test and contribute

Run `bash tests/ci.sh` to start a separate Compose project with a fresh volume. The test covers sample data, the exercises, the catalog, repeated imports, rollback on invalid input and a restore into a second database. It removes the test volume on exit.

Use English for code, identifiers, comments, documentation, examples, commit messages, issues and pull requests. Preserve upstream catalog names and identifiers.

## References

[Rebrickable database](https://rebrickable.com/downloads/) · [Dustmark Keep on BrickLink](https://www.bricklink.com/v2/catalog/catalogitem.page?S=910064-1) · [Reading a query plan](https://www.postgresql.org/docs/16/using-explain.html) · [Locking](https://www.postgresql.org/docs/16/explicit-locking.html) · [SQL dumps](https://www.postgresql.org/docs/16/backup-dump.html) · [Write-ahead logging](https://www.postgresql.org/docs/16/wal-intro.html)
