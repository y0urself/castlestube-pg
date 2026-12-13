# Versionierter Teilekatalog

Quelle der Katalogdaten ist die [LEGO-Datenbank von Rebrickable](https://rebrickable.com/downloads/). Vielen Dank an Rebrickable und die Mitwirkenden. Für die Quelldaten gelten die [Bedingungen von Rebrickable](https://rebrickable.com/terms/). Die Daten werden hier für das PostgreSQL-Lab aufbereitet. Dieses Projekt ist unabhängig von LEGO und Rebrickable.

Der [Datenstand](manifest.json) nennt das Datum des Exports, die Anzahl der Datenzeilen ohne Kopfzeile und den SHA-256-Wert jeder komprimierten Datei. Der Import prüft beides. Die fünf Tabellen enthalten alle Zeilen der betreffenden Exporte. Es werden nur die von der Datenbank verwendeten Spalten gespeichert. Bilddateien, Bild-URLs, Metadaten zu Kategorien sowie persönliche Sammlungen gehören nicht zum Snapshot.

## Datenstand erneuern

1. Lade die fünf gleichnamigen Dateien von der Downloadseite einmal in den ignorierten Ordner `daten/` herunter. Verwende einen einheitlichen Datenstand. Bitte höchstens einen Abruf pro Datei innerhalb von 24 Stunden durchführen und lokale Kopien weiterverwenden.
2. Erzeuge aus dem Projektordner mit `python3 snapshot.py daten --stand 2026-12-12` einen neuen Stand. Ersetze das Beispieldatum durch das tatsächliche Datum der Quelldaten. Das Skript arbeitet lokal und ersetzt die fünf Dateien unter `katalog/` sowie das Manifest.
3. Prüfe `git diff -- katalog/manifest.json` und starte `bash tests/ci.sh` in Bash mit Docker Compose. Bei abweichenden Kontrollwerten prüfe die Quelldaten vor einer Anpassung der Tests.
4. Übernimm die komprimierten Dateien und das Manifest zusammen in einen Commit. Die Git-Historie enthält die älteren Stände.

Import, Aufbereitung und CI stellen keine Verbindung zu Rebrickable her. Für ein Experiment mit eigenen Exporten genügt `python3 fuettern.py katalog --ordner daten`. Dabei bleibt der versionierte Stand auf der Festplatte unverändert.
