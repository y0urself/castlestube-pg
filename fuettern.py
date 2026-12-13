"""Rebrickable-Katalog oder eigenen Lagerbestand per COPY in das Compose-Lab laden."""
import argparse
import csv
import gzip
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SNAPSHOT = ROOT / 'katalog'
CATALOG = {
    'parts': ('part_num', 'name'),
    'colors': ('id', 'name'),
    'sets': ('set_num', 'name', 'year', 'num_parts'),
    'inventories': ('id', 'version', 'set_num'),
    'inventory_parts': ('inventory_id', 'part_num', 'color_id', 'quantity', 'is_spare'),
}
STOCK = {
    'sets': ('lager.sets', ('set_num', 'version', 'quantity', 'zerlegt')),
    'teile': ('lager.lose_teile', ('part_num', 'color_id', 'quantity')),
}


def copy_text(value):
    """PostgreSQL COPY im Textformat. Auch Zeilen wie \\. bleiben Nutzdaten."""
    if '\x00' in value:
        raise ValueError('NUL-Byte in den Daten')
    return (value.replace('\\', '\\\\').replace('\t', '\\t')
            .replace('\n', '\\n').replace('\r', '\\r'))


def copy_csv(script, stream, table, columns, local=False):
    first_line = stream.readline()
    delimiter = ';' if local and ';' in first_line and ',' not in first_line else ','
    header = [s.lower().strip() for s in next(csv.reader([first_line], delimiter=delimiter), [])]
    rows = csv.reader(stream, delimiter=delimiter, strict=True)
    if local:
        header = [{'part': 'part_num', 'color': 'color_id'}.get(c, c) for c in header]
    if len(set(header)) != len(header) or not set(columns) <= set(header):
        raise ValueError(f'{table}: Spalten prüfen. Benötigt werden {", ".join(columns)}.')
    indices = [header.index(c) for c in columns]
    # Die Tabellen- und Spaltennamen stammen ausschließlich aus den Konstanten oben.
    script.write(f'COPY {table} ({", ".join(columns)}) FROM STDIN;\n')
    count = 0
    for row in rows:
        if not row:
            continue
        if len(row) != len(header):
            raise ValueError(f'{table}: falsche Spaltenzahl in Zeile {rows.line_num + 1}')
        fields = [row[i].strip() if local else row[i] for i in indices]
        if any(field == '' for field in fields):
            raise ValueError(f'{table}: leeres Pflichtfeld in Zeile {rows.line_num + 1}')
        script.write('\t'.join(map(copy_text, fields)) + '\n')
        count += 1
    if not count:
        raise ValueError(f'{table}: keine Datenzeilen')
    script.write('\\.\n')
    print(f'{table}: {count:,} Zeilen vorbereitet', flush=True)
    return count


def checks(script, name):
    script.write((ROOT / 'uebungen' / (name + '_pruefen.sql')).read_text(encoding='utf-8'))
    script.write('\n')


def catalog(script, folder=None):
    bundled = folder is None
    if bundled:
        folder = SNAPSHOT
        manifest = json.loads((folder / 'manifest.json').read_text(encoding='utf-8'))
        print('Rebrickable · Stand', manifest['date'], flush=True)
    script.write('TRUNCATE ' + ', '.join('rb.' + n for n in CATALOG) + ';\n')
    for name, columns in CATALOG.items():
        path = folder / (name + '.csv.gz')
        if bundled:
            info = manifest['files'][path.name]
            if hashlib.sha256(path.read_bytes()).hexdigest() != info['sha256']:
                raise ValueError(f'{path.name}: SHA-256 stimmt nicht mit manifest.json überein')
        with gzip.open(path, 'rt', encoding='utf-8-sig', newline='') as stream:
            count = copy_csv(script, stream, 'rb.' + name, columns)
        if bundled and count != info['rows']:
            raise ValueError(f'{path.name}: Zeilenzahl stimmt nicht mit manifest.json überein')
    for name in CATALOG:
        script.write(f'ANALYZE rb.{name};\n')
    checks(script, 'katalog')


def inventory(script, item, path):
    table, columns = STOCK[item]
    script.write(f'CREATE TEMP TABLE eingang (LIKE {table} INCLUDING ALL) ON COMMIT DROP;\n')
    with path.open('rt', encoding='utf-8-sig', newline='') as stream:
        copy_csv(script, stream, 'eingang', columns, local=True)
    keys = ', '.join(c for c in columns if c != 'quantity')
    names = ', '.join(columns)
    script.write(f'INSERT INTO {table} ({names}) SELECT {names} FROM eingang '
                 f'ON CONFLICT ({keys}) DO UPDATE SET quantity = EXCLUDED.quantity;\n')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(dest='mode', required=True)
    katalog = modes.add_parser('katalog', help='Versionierten Katalog offline importieren')
    katalog.add_argument('--ordner', type=Path, help='Andere lokale .csv.gz-Dateien importieren')
    for name in STOCK:
        modes.add_parser(name, help=f'Zählstand wie in beispiele/{name}.csv').add_argument('csv', type=Path)
    args = parser.parse_args()
    if not shutil.which('docker'):
        raise ValueError('Docker mit Compose wird benötigt. Bitte zuerst das Lab starten.')
    # Erst vollständig vorbereiten. Während der Prüfung bleibt die DB unberührt.
    with tempfile.TemporaryFile(mode='w+', encoding='utf-8', newline='\n') as script:
        script.write("BEGIN;\nSET LOCAL lock_timeout = '10s';\n")
        if args.mode == 'katalog':
            catalog(script, args.ordner)
        else:
            inventory(script, args.mode, args.csv)
        checks(script, 'lager')
        script.write('COMMIT;\n')
        script.seek(0)
        print('Importiere in castle …', flush=True)
        subprocess.run(['docker', 'compose', 'exec', '-T', '-e', 'PGCLIENTENCODING=UTF8',
                        'db', 'psql', '-X', '-v', 'ON_ERROR_STOP=1', '-U', 'lab', '-d', 'castle'],
                       stdin=script, cwd=ROOT, check=True)
    print('Import abgeschlossen.')


if __name__ == '__main__':
    try:
        main()
    except (OSError, EOFError, ValueError, csv.Error, subprocess.CalledProcessError) as error:
        print(f'Import fehlgeschlagen: {error}', file=sys.stderr)
        sys.exit(1)
