"""Build the versioned catalog from five local Rebrickable exports."""
import argparse
import csv
import gzip
import hashlib
import io
import json
import shutil
import tempfile
from datetime import date
from pathlib import Path

from import_data import CATALOG, SNAPSHOT


def project(source, target, columns):
    with gzip.open(source, 'rt', encoding='utf-8-sig', newline='') as stream, target.open('wb') as raw:
        rows = csv.reader(stream, strict=True)
        header = next(rows)
        indices = [header.index(col) for col in columns]
        count = 0
        # Use a fixed timestamp and omit the original filename from the gzip header.
        with gzip.GzipFile(filename='', mode='wb', fileobj=raw, compresslevel=6, mtime=0) as archive:
            with io.TextIOWrapper(archive, encoding='utf-8', newline='') as out:
                writer = csv.writer(out, lineterminator='\n')
                writer.writerow(columns)
                for row in rows:
                    if not row:
                        continue
                    if len(row) != len(header):
                        raise ValueError(f'{source}: wrong number of columns on line {rows.line_num}')
                    writer.writerow([row[i] for i in indices])
                    count += 1
        if not count:
            raise ValueError(f'{source}: no data rows')
    return {'rows': count, 'sha256': hashlib.sha256(target.read_bytes()).hexdigest()}


def build(source, day):
    if source.resolve() == SNAPSHOT.resolve():
        raise ValueError('The input and output directories must be different.')
    manifest = {'source': 'https://rebrickable.com/downloads/', 'date': day.isoformat(), 'files': {}}
    with tempfile.TemporaryDirectory() as work:
        for name, columns in sorted(CATALOG.items()):
            filename = name + '.csv.gz'
            info = project(source / filename, Path(work) / filename, columns)
            manifest['files'][filename] = info
            print(filename, info['rows'])
        SNAPSHOT.mkdir(exist_ok=True)
        for filename in manifest['files']:
            shutil.copyfile(Path(work) / filename, SNAPSHOT / filename)
        (SNAPSHOT / 'manifest.json').write_text(
            json.dumps(manifest, indent=2) + '\n', encoding='utf-8')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path, help='Local Rebrickable exports (*.csv.gz)')
    parser.add_argument('--date', type=date.fromisoformat, required=True, help='Source date in YYYY-MM-DD format')
    args = parser.parse_args()
    build(args.directory, args.date)
