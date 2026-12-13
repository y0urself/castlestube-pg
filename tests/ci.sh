#!/usr/bin/env bash
# Use a separate Compose project to leave the local lab database untouched.
set -euo pipefail
cd "$(dirname "$0")/.."
export COMPOSE_PROJECT_NAME="castlestube-ci-$(python3 -c 'import uuid; print(uuid.uuid4().hex)')"
work=$(mktemp -d)
cleanup() {
    docker compose down --volumes
    rm -f "$work/invalid.csv" "$work/source.txt" "$work/restored.txt"
    rmdir "$work"
}
trap cleanup EXIT

psql_lab() {
    docker compose exec -T db psql -X -U lab -d "$1" -v ON_ERROR_STOP=1 -At "${@:2}"
}
expect() {
    local actual
    actual=$(psql_lab castle -c "$2")
    if [[ "$actual" != "$1" ]]; then
        printf 'Expected %s, got %s for %s\n' "$1" "$actual" "$2" >&2
        exit 1
    fi
}

docker compose config --quiet
docker compose up -d --wait --wait-timeout 180
expect '500000|12075025' 'SELECT count(*),sum(unit_cents) FROM price_history'
expect 'Masonry brick 1x2|150' 'SELECT shape, on_hand FROM parts WHERE id=42'
expect 'Chapel|Keep' "SELECT string_agg(name, '|' ORDER BY id) FROM modules WHERE status='planned'"
psql_lab castle -f /lab/shopping_list.sql
psql_lab castle -f /lab/blocking_sessions.sql
psql_lab castle -f /lab/wal.sql
expect 150 'SELECT on_hand FROM parts WHERE id=42'
psql_lab castle -f /lab/prices.sql

# Try the optional exercise on an existing lab, including a manual first step.
psql_lab castle -c 'ALTER TABLE modules ADD COLUMN description text'
psql_lab castle -f /lab/planning.sql
psql_lab castle -c "INSERT INTO rb.colors VALUES (71, 'Light Bluish Gray');
    INSERT INTO module_colors VALUES (4, 'walls', 71), (4, 'trim', 71)"
psql_lab castle -f /lab/planning.sql
expect 5 'SELECT count(*) FROM modules WHERE description IS NULL'

# The catalog refresh must preserve existing palette references.
python3 import_data.py catalog
expect 2 "SELECT count(*) FROM module_colors mc JOIN rb.colors c ON c.id=mc.color_id
    WHERE mc.module_id=4 AND c.name='Light Bluish Gray'"
expected_rows=$(python3 -c 'import json; print(json.load(open("catalog/manifest.json"))["files"]["inventory_parts.csv.gz"]["rows"])')
expect "$expected_rows" 'SELECT count(*) FROM rb.inventory_parts'
expect 174 "SELECT quantity FROM rb.set_parts WHERE set_num='910064-1' AND version=1 AND part_num='98283' AND color_id=71"
psql_lab castle -f /lab/dustmark.sql
psql_lab castle -f /lab/compare_set.sql
for run in 1 2; do
    echo "Inventory import $run"
    python3 import_data.py sets examples/sets.csv
    python3 import_data.py parts examples/parts.csv
    expect 57 'SELECT sum(quantity) FROM inventory.available_parts'
    expect 1 'SELECT sum(quantity) FROM inventory.sets'
done

# An invalid second row must roll back the quantity change in the first row.
printf 'part_num,color_id,quantity\n98283,71,999\nUNKNOWN,28,5\n' > "$work/invalid.csv"
if python3 import_data.py parts "$work/invalid.csv"; then
    echo 'The importer accepted an invalid CSV file' >&2
    exit 1
fi
expect 37 "SELECT quantity FROM inventory.loose_parts WHERE part_num='98283' AND color_id=71"

docker compose exec -T db pg_dump -U lab -d castle -Fc -f /tmp/test.dump
docker compose exec -T db createdb -U lab castle_restore
docker compose exec -T db pg_restore -U lab -d castle_restore --exit-on-error --single-transaction /tmp/test.dump
# Skip the database name. The source and restored databases have different names.
psql_lab castle -f /lab/verify_restore.sql | tail -n +2 > "$work/source.txt"
psql_lab castle_restore -f /lab/verify_restore.sql | tail -n +2 > "$work/restored.txt"
test -s "$work/source.txt"
diff -u "$work/source.txt" "$work/restored.txt"
