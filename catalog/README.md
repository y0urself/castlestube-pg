# Versioned parts catalog

The source is the [Rebrickable LEGO database](https://rebrickable.com/downloads/). Thanks to Rebrickable and its contributors for maintaining the catalog. The [Rebrickable terms](https://rebrickable.com/terms/) apply to the source data. This independent PostgreSQL lab has no affiliation with LEGO or Rebrickable.

The [manifest](manifest.json) records the source date, row count excluding the header, and SHA-256 digest of each compressed file. The importer checks both counts and digests. The snapshot keeps every row of the five exports and only the columns the lab uses. It excludes images, image URLs, category metadata and personal collections.

## Refresh the snapshot

1. Download `parts.csv.gz`, `colors.csv.gz`, `sets.csv.gz`, `inventories.csv.gz` and `inventory_parts.csv.gz` from the same Rebrickable release into the ignored `downloads/` directory. Fetch each file at most once in 24 hours. Reuse local copies for every subsequent run.
2. From the repository root, run `python3 snapshot.py downloads --date 2026-12-12`. Replace the sample date with the actual export date. This local command replaces the five compressed files in `catalog/` and their manifest.
3. Review `git diff -- catalog/manifest.json` and run `bash tests/ci.sh` with Docker Compose. If a reference count changes, check the source data before changing the test.
4. Commit the compressed files and manifest together. Git retains earlier snapshots.

You can try other local exports with `python3 import_data.py catalog --directory downloads`. This replaces the database catalog and leaves the versioned files untouched. The importer, snapshot builder and CI all work without contacting Rebrickable.
