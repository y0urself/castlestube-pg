# Fünf Übungen an derselben Datenbank

Starte das Lab wie in der [README](README.md) beschrieben. Jede Übung funktioniert unabhängig vom Katalogimport. Für jede neue SQL-Sitzung öffnest du ein Terminal im Projektordner und startest `docker compose exec db psql -U lab -d castle`. Die Aufgaben verwenden die fiktiven Daten im Schema `public`.

## 1 · Eine Bestellung für zwei Bauabschnitte

Die Kapelle braucht 85 hellgraue Mauersteine, der Bergfried 110. Im Übungslager liegen 150. Prüfst du die Gebäude einzeln, sieht beides machbar aus.

Schreibe eine gemeinsame Einkaufsliste für alle geplanten Module. Zeige Form, Farbe, Gesamtbedarf, Bestand und Fehlmenge. Sortiere nach absteigender Fehlmenge. Bereits verbaute Teile wurden vom Bestand abgezogen.

- `modules.id` hängt mit `requirements.module_id` zusammen. Die Spalte `status` unterscheidet `planned` und `built`.
- `parts.id` hängt mit `requirements.part_id` zusammen. Die Mengen stehen in `requirements.qty` und `parts.on_hand`.
- Prüfe, ob jede Teile-Farb-Kombination höchstens einmal auftaucht. Was passiert bei exakt ausreichendem Bestand?

## 2 · Die Preishistorie ist langsam

Ein Endpunkt liefert die letzten 20 Preise für ein Teil bei einem Händler. Das Ergebnis ist klein, die Tabelle hat eine halbe Million Zeilen. Führe in psql zweimal diese Messung aus.

```sql
\i /lab/preise.sql
```

Der zugehörige SELECT lautet wie folgt.

```sql
SELECT observed_on, unit_cents
FROM price_history
WHERE part_id = 42 AND shop_id = 7
ORDER BY observed_on DESC
LIMIT 20;
```

1. Woran erkennst du, wie viele Zeilen PostgreSQL durchsehen muss? Wo wird sortiert?
2. Entwirf einen Index, der Filter und Reihenfolge unterstützt. Das Datenmodell sieht genau einen Preis pro Tag, Händler und Teil vor.
3. Wiederhole die Messung. Vergleiche den Plan, die Buffer am obersten Knoten und die Laufzeit. Addiere die Buffer der einzelnen Knoten nicht auf.
4. Ermittle den Speicherbedarf deines Index. Welche Kosten entstehen beim Schreiben?

## 3 · Der Lagerdienst hängt

Öffne zwei psql-Sitzungen. Führe in **A** den folgenden Block aus und lasse die Transaktion offen.

```sql
BEGIN;
UPDATE parts SET on_hand = on_hand - 10 WHERE id = 42 RETURNING on_hand;
```

Wechsle zu **B** und starte diese Transaktion.

```sql
BEGIN;
SET LOCAL lock_timeout = '2min';
SELECT on_hand FROM parts WHERE id = 42;
UPDATE parts SET on_hand = on_hand - 1 WHERE id = 42 RETURNING on_hand;
```

Das UPDATE in B sollte jetzt warten. Führe währenddessen in **A** die Diagnose aus.

```sql
\i /lab/wer_wartet.sql
```

Welche Prozess-ID wartet und welche blockiert? Warum hat das SELECT funktioniert? Beende die Transaktion zuerst in A mit `ROLLBACK;`. Beobachte das Ergebnis in B und führe dort ebenfalls `ROLLBACK;` aus. Bei einem Timeout räumst du beide Sitzungen auf die gleiche Weise auf.

## 4 · Schreibt ein Rollback ins WAL?

Öffne eine frische psql-Sitzung. Sage vorher voraus, was mit dem Lagerbestand und mit der Position im Write-Ahead Log passiert.

```sql
\i /lab/wal.sql
```

Lies danach den Inhalt von `uebungen/wal.sql`. Erkläre, wieso die Summe vor und nach der Transaktion gleich sein kann, obwohl WAL geschrieben wurde. Wiederhole den Versuch und vergleiche die Bytezahl.

## 5 · Das Backup muss sich wiederherstellen lassen

Beende laufende Änderungen. Arbeite in der **Shell** im Projektordner. Die Befehle sichern die gesamte Datenbank inklusive eines eventuell geladenen Katalogs und deiner Sammlung. Für einen zweiten Durchlauf verwende neue Namen für Dump und Zieldatenbank. Der folgende Ablauf setzt voraus, dass `castle_probe` und die gleichnamigen Dump-Dateien noch nicht existieren. Führe die Befehle einzeln aus und fahre nur bei Erfolg fort.

```powershell
docker compose exec db psql -X -U lab -d castle -v ON_ERROR_STOP=1 -f /lab/pruefen.sql
docker compose exec db pg_dump -U lab -d castle -Fc -f /tmp/castle_probe.dump
docker compose cp db:/tmp/castle_probe.dump ./castle_probe.dump
docker compose cp ./castle_probe.dump db:/tmp/rueckweg.dump
docker compose exec db createdb -U lab castle_probe
docker compose exec db pg_restore -U lab --exit-on-error --single-transaction -d castle_probe /tmp/rueckweg.dump
docker compose exec db psql -X -U lab -d castle_probe -v ON_ERROR_STOP=1 -f /lab/pruefen.sql
```

Vergleiche erste und letzte Ausgabe. Die Datenbanknamen sollen sich unterscheiden, alle anderen Werte übereinstimmen. `docker compose cp` holt die Sicherung aus dem Container. Bewahre die lokale Datei außerhalb des Übungsordners auf, falls du echte Bestände erfasst hast.

**Zusatzaufgabe** — Öffne `docker compose exec db psql -U lab -d castle_probe`. Prüfe mit `SELECT current_database();`, dass du in der Kopie bist. Vergleiche die Einkaufsliste aus Übung 1 auf beiden Seiten. Miss die Zeit für die Wiederherstellung und schätze, wie viele Änderungen seit dem letzten Dump bei einem Ausfall fehlen würden.
