# castlestube-pg

**CastleStube · PostgreSQL zum Anfassen**

**Reichen die hellgrauen Mauersteine aus Dustmark Keep für Kapelle und Bergfried?** Die Stückliste des Sets kommt aus Rebrickable. Den Bedarf der beiden Burgmodule habe ich für die Übung erfunden. Dein Set darf im Regal bleiben.

## Start in PowerShell, WSL oder Linux

Klone das Repository oder entpacke das ZIP und wechsle in den Ordner mit `compose.yaml`.

```bash
git clone https://github.com/y0urself/castlestube-pg.git
cd castlestube-pg
```

Du brauchst Docker mit aktuellem Compose v2. Für den Import brauchst du zusätzlich Python 3.9 oder neuer auf dem Host. Es gibt keine pip-Abhängigkeiten. In WSL oder Linux kannst du `python3` anstelle von `py` verwenden.

```powershell
docker compose up -d --wait
py fuettern.py katalog
docker compose exec db psql -U lab -d castle
```

Der erste Befehl startet PostgreSQL 16 mit Testdaten. Der zweite prüft die SHA-256-Werte und Zeilenzahlen im [versionierten Katalog](katalog/manifest.json) und lädt die fünf Tabellen per COPY aus dem Checkout. Der dritte öffnet die SQL-Konsole. Die Datenbank veröffentlicht keinen Host-Port.

Der Katalog stammt aus den [Datenbankexporten von Rebrickable](https://rebrickable.com/downloads/). Nach dem Klonen und dem ersten Download des PostgreSQL-Images läuft das Lab offline. Auch die CI ruft Rebrickable nicht auf.

**In psql** kannst du jetzt die beiden Farben des Mauersteins abrufen.

```sql
\i /lab/dustmark.sql
```

Beim Test mit dem Datenstand vom 12. Dezember 2026 waren es 174 in Light Bluish Gray und 110 in Dark Tan. Unter `uebungen/dustmark.sql` findest du die Abfrage. Dein erster Auftrag ist, den Bedarf für beide geplanten Module zu summieren und die Fehlmenge in Light Bluish Gray zu berechnen. Die Lösung liegt in `uebungen/vergleich.sql`.

| psql-Befehl | Funktion |
| --- | --- |
| `\dt` | Übungstabellen auflisten |
| `\dt rb.*` | Katalogtabellen anzeigen |
| `\d rb.set_parts` | Aufbau der Sicht für Stücklisten zeigen |
| `\d parts` | Spalten, Constraints und Indizes anzeigen |
| `\timing` | Laufzeitmessung umschalten |
| `\q` | Zur Shell zurückkehren |

Die fünf Übungen in [AUFGABEN.md](AUFGABEN.md) funktionieren auch ohne Katalogimport. [LOESUNGEN.md](LOESUNGEN.md) enthält Erklärungen und Vergleichswerte.

## Drei getrennte Datenbereiche

| Bereich | Inhalt | Was sich bei einem Katalogimport ändert |
| --- | --- | --- |
| `public` | 100 Beispielkombinationen aus Teil und Farbe, fünf Burgmodule und 500.000 fiktive Tagespreise | Bleibt unverändert |
| `rb` | Teile, Farben, Sets, Inventarversionen und Einzelpositionen von Rebrickable | Wird in einer Transaktion ersetzt |
| `lager` | Eigene Sets und lose Teile, anfangs leer | Deine Eingaben bleiben erhalten. Die berechnete Menge aus zerlegten Sets folgt dem aktuellen Katalog |

Ein Teil braucht zwei Schlüssel. `98283` bezeichnet den Mauerstein, `71` seine hellgraue Farbe im Rebrickable-Katalog. Die interne Übungs-ID `42` steht für genau diese Kombination. Teilenummern bleiben Text, weil sie Buchstaben und führende Nullen enthalten können. Die fiktiven Preise stammen aus dem SQL-Generator und sind keine Marktpreise.

### Andere Sets finden

```sql
SELECT s.set_num, s.name, s.year, i.version
FROM rb.sets s JOIN rb.inventories i USING (set_num)
WHERE s.name ILIKE '%black falcon%' OR s.set_num LIKE '910064-%'
ORDER BY s.year DESC, s.set_num, i.version;
```

Die Sicht `rb.set_parts` liefert die direkt erfassten Teile pro Inventarversion, ohne Ersatzteile. Sie zerlegt weder Minifiguren noch enthaltene Untersets in Einzelteile. Wähle genau eine Inventarversion. Die Summe kann deshalb von der Teilezahl auf der Verpackung abweichen. Für die Beispiele dient Version 1.

## Eigener Bestand, ohne Großinventur

Kopiere die CSV-Vorlagen aus `beispiele/` unter eigenen Namen in den Projektordner und passe die Kopien an. Die Vorlagen selbst sind öffentlich versioniert. Eigene CSV-Dateien, Katalogdownloads und Dumps werden von Git standardmäßig ignoriert. Importiere nur die Liste, die du führen möchtest. Zum Experimentieren reichen eine Setnummer oder eine einzige Schublade. Die folgenden Befehle laufen in der **Shell** nach dem Katalogimport.

```powershell
py fuettern.py sets meine-sets.csv
py fuettern.py teile meine-teile.csv
```

- **Sets** verwenden `set_num,version,quantity,zerlegt`. Mit `910064-1,1,1,false` erfasst du ein Exemplar, das im Regal bleibt. Nur `true` rechnet seine Teile zum freien Vorrat. Verwende dies nur für vollständig zerlegte Sets, deren Inhalt du nicht schon als lose Teile zählst.
- **Lose Teile** verwenden `part_num,color_id,quantity`. Die Zeile `98283,71,37` setzt den Bestand dieser Kombination auf 37. Sind mehrere Schubladen betroffen, summiere sie vorher. Mengen sind absolute Zählstände. Du kannst dieselbe Datei mehrfach importieren.
- **Korrekturen** erfolgen pro Schlüssel. Nicht genannte Zeilen bleiben erhalten. Eine Menge von 0 nimmt die Position aus der Zählung. Beim Wechsel von aufgebaut zu zerlegt setze die bisherige Zeile auf 0 und die neue auf 1. Beide Zustände sind getrennte Schlüssel, damit mehrere Exemplare möglich sind.
- **CSV** muss UTF-8 sein. Komma oder Semikolon sind möglich. Für lose Teile werden auch die Spalten `Part,Color,Quantity` akzeptiert. Prüfe, dass es Rebrickable-IDs sind. Das Skript verarbeitet keine BrickLink-XML-Dateien oder Bestellhistorien. Bestellungen können auch längst verbaute Teile enthalten.
- **Prüfungen** fangen unbekannte IDs, doppelte Schlüssel in einer Datei und negative Bestände ab. Bei einem Fehler wird der Import dieser Datei verworfen. Die Prüfung kontrolliert die Existenz der einzelnen IDs, nicht die tatsächliche Produktion einer Farbkombination.

Eine Abfrage für die nächste Bausession, diesmal mit deinen eigenen Mengen, kannst du in psql ausführen. Ungezählte Positionen bleiben ausdrücklich offen.

```sql
WITH plan AS (
    SELECT p.part_num, p.color_id, p.shape, p.color, sum(r.qty) AS bedarf
    FROM parts p JOIN requirements r ON r.part_id = p.id
    JOIN modules m ON m.id = r.module_id
    WHERE m.status = 'planned'
    GROUP BY p.id
)
SELECT p.shape, p.color, p.bedarf,
       coalesce(v.quantity, t.quantity) AS erfasst,
       CASE WHEN v.quantity IS NOT NULL OR t.quantity IS NOT NULL
            THEN greatest(0, p.bedarf - coalesce(v.quantity, t.quantity))
       END AS fehlt
FROM plan p
LEFT JOIN lager.verfuegbar v USING (part_num, color_id)
LEFT JOIN lager.lose_teile t USING (part_num, color_id)
ORDER BY fehlt DESC NULLS LAST, p.shape;
```

Eine leere Spalte bedeutet hier „noch kein Bestand erfasst“. Wenn du nur einzelne Schubladen zählst, gilt das Ergebnis nur für diese Teilmenge.

## Aktualisieren und anhalten

- Nach einem Katalogupdate im Repo kannst du den neuen Stand mit `git pull --ff-only` und `py fuettern.py katalog` einspielen. Der Import ersetzt die Katalogtabellen in einer Transaktion. Beende vorher offene Transaktionen, weil sie das Update sonst blockieren können.
- Wie du eigene Rebrickable-Exporte einliest oder den versionierten Datenstand aktualisierst, steht in [katalog/README.md](katalog/README.md).
- Mit `docker compose stop` pausierst du die Datenbank. `docker compose up -d --wait` startet sie wieder. Bei Startproblemen helfen `docker compose ps` und `docker compose logs db`. Die SQL-Dateien unter `init/` laufen beim ersten Start mit leerem Datenverzeichnis.
- Die Daten liegen in einem Docker-Volume. **Das Löschen des Volumes entfernt auch die eigene Sammlung.** Bewahre deine CSV-Dateien separat auf und übe ein Backup, bevor du mit echten Beständen experimentierst. Das feste Übungspasswort und der administrative Benutzer sind für das isolierte lokale Lab gedacht.

## Integrationstest

Mit `bash tests/ci.sh` startet ein separates Compose-Projekt mit einem frischen Volume. Der Test prüft Beispieldaten, WAL-Übung, Katalogimport, wiederholte Bestandsimporte, Rollback bei einer ungültigen Zeile und eine Wiederherstellung in eine zweite Datenbank. Das Test-Volume wird anschließend entfernt. Deine laufende Übungsdatenbank bleibt erhalten.

## Quellen zum Nachlesen

[Rebrickable-Datenbank](https://rebrickable.com/downloads/) · [BrickLink zu Dustmark Keep](https://www.bricklink.com/v2/catalog/catalogitem.page?S=910064-1) · [PostgreSQL 16 zu EXPLAIN](https://www.postgresql.org/docs/16/using-explain.html) · [Sperren](https://www.postgresql.org/docs/16/explicit-locking.html) · [SQL-Dumps](https://www.postgresql.org/docs/16/backup-dump.html) · [WAL](https://www.postgresql.org/docs/16/wal-intro.html)
