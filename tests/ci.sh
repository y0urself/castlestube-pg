#!/usr/bin/env bash
# Ein frisches Compose-Projekt verhindert Änderungen an der lokalen Übungsdatenbank.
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
        printf 'Erwartet %s, erhalten %s bei %s\n' "$1" "$actual" "$2" >&2
        exit 1
    fi
}

docker compose config --quiet
docker compose up -d --wait --wait-timeout 180
expect '500000|12075025' 'SELECT count(*),sum(unit_cents) FROM price_history'
expect 150 'SELECT on_hand FROM parts WHERE id=42'
psql_lab castle -f /lab/wal.sql
expect 150 'SELECT on_hand FROM parts WHERE id=42'
psql_lab castle -f /lab/preise.sql

# Katalog und Beispiele sind im Git-Checkout enthalten.
python3 fuettern.py katalog
expected_rows=$(python3 -c 'import json; print(json.load(open("katalog/manifest.json"))["files"]["inventory_parts.csv.gz"]["rows"])')
expect "$expected_rows" 'SELECT count(*) FROM rb.inventory_parts'
expect 174 "SELECT quantity FROM rb.set_parts WHERE set_num='910064-1' AND version=1 AND part_num='98283' AND color_id=71"
for run in 1 2; do
    echo "Bestandsimport $run"
    python3 fuettern.py sets beispiele/sets.csv
    python3 fuettern.py teile beispiele/teile.csv
    expect 57 'SELECT sum(quantity) FROM lager.verfuegbar'
    expect 1 'SELECT sum(quantity) FROM lager.sets'
done

# Die fehlerhafte zweite Zeile muss auch die erste Mengenänderung rückgängig machen.
printf 'part_num,color_id,quantity\n98283,71,999\nUNBEKANNT,28,5\n' > "$work/invalid.csv"
if python3 fuettern.py teile "$work/invalid.csv"; then
    echo 'Fehlerhafte CSV wurde akzeptiert' >&2
    exit 1
fi
expect 37 "SELECT quantity FROM lager.lose_teile WHERE part_num='98283' AND color_id=71"

docker compose exec -T db pg_dump -U lab -d castle -Fc -f /tmp/test.dump
docker compose exec -T db createdb -U lab castle_probe
docker compose exec -T db pg_restore -U lab -d castle_probe --exit-on-error --single-transaction /tmp/test.dump
# Die erste Zeile enthält absichtlich unterschiedliche Datenbanknamen.
psql_lab castle -f /lab/pruefen.sql | tail -n +2 > "$work/source.txt"
psql_lab castle_probe -f /lab/pruefen.sql | tail -n +2 > "$work/restored.txt"
test -s "$work/source.txt"
diff -u "$work/source.txt" "$work/restored.txt"
