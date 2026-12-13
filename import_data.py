"""Load the Rebrickable catalog or your inventory into PostgreSQL using COPY."""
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
SNAPSHOT = ROOT / 'catalog'
CATALOG = {
    'parts': ('part_num', 'name'),
    'colors': ('id', 'name'),
    'sets': ('set_num', 'name', 'year', 'num_parts'),
    'inventories': ('id', 'version', 'set_num'),
    'inventory_parts': ('inventory_id', 'part_num', 'color_id', 'quantity', 'is_spare'),
}
STOCK = {
    'sets': ('inventory.sets', ('set_num', 'version', 'quantity', 'disassembled')),
    'parts': ('inventory.loose_parts', ('part_num', 'color_id', 'quantity')),
}


def copy_text(value):
    """Escape COPY text fields so a line containing \\. remains data."""
    if '\x00' in value:
        raise ValueError('Unexpected NUL byte in input')
    return (value.replace('\\', '\\\\').replace('\t', '\\t')
            .replace('\n', '\\n').replace('\r', '\\r'))


def copy_csv(script, stream, table, columns, local=False):
    first_line = stream.readline()
    delimiter = ';' if local and ';' in first_line and ',' not in first_line else ','
    header = [s.lower().strip() for s in next(csv.reader([first_line], delimiter=delimiter), [])]
    rows = csv.reader(stream, delimiter=delimiter, strict=True)
    if local:
        aliases = {'part': 'part_num', 'color': 'color_id'}
        header = [aliases.get(c, c) for c in header]
    if len(set(header)) != len(header) or not set(columns) <= set(header):
        raise ValueError(f'{table}: check the header. Required columns include {", ".join(columns)}.')
    indices = [header.index(c) for c in columns]
    # Table and column names come exclusively from the constants above.
    script.write(f'COPY {table} ({", ".join(columns)}) FROM STDIN;\n')
    count = 0
    for row in rows:
        if not row:
            continue
        if len(row) != len(header):
            raise ValueError(f'{table}: wrong number of columns on line {rows.line_num + 1}')
        fields = [row[i].strip() if local else row[i] for i in indices]
        if any(field == '' for field in fields):
            raise ValueError(f'{table}: empty required field on line {rows.line_num + 1}')
        script.write('\t'.join(map(copy_text, fields)) + '\n')
        count += 1
    if not count:
        raise ValueError(f'{table}: no data rows')
    script.write('\\.\n')
    unit = 'row' if count == 1 else 'rows'
    print(f'{table}: {count:,} {unit} ready', flush=True)
    return count


def checks(script, name):
    script.write((ROOT / 'exercises' / ('check_' + name + '.sql')).read_text(encoding='utf-8'))
    script.write('\n')


def catalog(script, folder=None):
    bundled = folder is None
    if bundled:
        folder = SNAPSHOT
        manifest = json.loads((folder / 'manifest.json').read_text(encoding='utf-8'))
        print('Rebrickable snapshot', manifest['date'], flush=True)
    # Palettes reference the small color table. Its deferred foreign key checks
    # the replacement IDs at commit, while TRUNCATE would reject the reference.
    script.write('TRUNCATE ' + ', '.join('rb.' + n for n in CATALOG if n != 'colors') + ';\n')
    script.write('DELETE FROM rb.colors;\n')
    for name, columns in CATALOG.items():
        path = folder / (name + '.csv.gz')
        if bundled:
            info = manifest['files'][path.name]
            if hashlib.sha256(path.read_bytes()).hexdigest() != info['sha256']:
                raise ValueError(f'{path.name}: SHA-256 mismatch against manifest.json')
        with gzip.open(path, 'rt', encoding='utf-8-sig', newline='') as stream:
            count = copy_csv(script, stream, 'rb.' + name, columns)
        if bundled and count != info['rows']:
            raise ValueError(f'{path.name}: row count differs from manifest.json')
    for name in CATALOG:
        script.write(f'ANALYZE rb.{name};\n')
    checks(script, 'catalog')


def inventory(script, item, path):
    table, columns = STOCK[item]
    script.write(f'CREATE TEMP TABLE staging (LIKE {table} INCLUDING ALL) ON COMMIT DROP;\n')
    with path.open('rt', encoding='utf-8-sig', newline='') as stream:
        copy_csv(script, stream, 'staging', columns, local=True)
    keys = ', '.join(c for c in columns if c != 'quantity')
    names = ', '.join(columns)
    script.write(f'INSERT INTO {table} ({names}) SELECT {names} FROM staging '
                 f'ON CONFLICT ({keys}) DO UPDATE SET quantity = EXCLUDED.quantity;\n')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(dest='mode', required=True)
    catalog_parser = modes.add_parser('catalog', help='Import the bundled catalog offline')
    catalog_parser.add_argument('--directory', type=Path, help='Use a directory of local .csv.gz exports')
    for name in STOCK:
        command = modes.add_parser(name, help=f'Import counts using examples/{name}.csv as a template')
        command.add_argument('csv', type=Path)
    args = parser.parse_args()
    if not shutil.which('docker'):
        raise ValueError('Docker with Compose is required. Start the lab before importing data.')
    # Validate the entire input before opening a database connection.
    with tempfile.TemporaryFile(mode='w+', encoding='utf-8', newline='\n') as script:
        script.write("BEGIN;\nSET LOCAL lock_timeout = '10s';\n")
        if args.mode == 'catalog':
            catalog(script, args.directory)
        else:
            inventory(script, args.mode, args.csv)
        checks(script, 'inventory')
        script.write('COMMIT;\n')
        script.seek(0)
        print('Importing into castle...', flush=True)
        subprocess.run(['docker', 'compose', 'exec', '-T', '-e', 'PGCLIENTENCODING=UTF8',
                        'db', 'psql', '-X', '-v', 'ON_ERROR_STOP=1', '-U', 'lab', '-d', 'castle'],
                       stdin=script, cwd=ROOT, check=True)
    print('Import complete.')


if __name__ == '__main__':
    try:
        main()
    except (OSError, EOFError, ValueError, csv.Error, subprocess.CalledProcessError) as error:
        print(f'Import failed: {error}', file=sys.stderr)
        sys.exit(1)
