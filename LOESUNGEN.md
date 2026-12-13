# Lösungen und Kontrollwerte

## Einstieg mit Dustmark Keep

In psql zeigt `\i /lab/vergleich.sql` den Vergleich mit dem geladenen Katalog. 85 + 110 ergeben **195 benötigte Mauersteine**. Das Inventar von 910064-1, Version 1, enthält im getesteten Katalog 174 Exemplare von 98283 in Farbe 71. Würde nur dieses Set als Teilespender dienen, fehlten 21. Die 110 Exemplare in Dark Tan passen farblich nicht.

## 1 · Einkaufsliste

`\i /lab/einkauf.sql` summiert in einem ersten Schritt den Bedarf je Teil für alle geplanten Module. Erst danach wird der freie Bestand einmal abgezogen. So wird derselbe Vorrat nicht zweimal verplant.

| Teil | Farbe | Bedarf | Vorrat | Fehlt |
| --- | --- | ---: | ---: | ---: |
| Stein 2x2 | Light Bluish Gray | 320 | 270 | 50 |
| Mauerstein 1x2 | Light Bluish Gray | 195 | 150 | 45 |
| Platte 2x4 | Tan | 64 | 40 | 24 |
| Dachstein 2x2 | Dark Bluish Gray | 62 | 50 | 12 |

Die vier Positionen ergeben 131 Steine. Hier kommt der Vorrat aus dem fiktiven Lager, deshalb ist die Fehlmenge beim Mauerstein anders als im Set-Vergleich.

## 2 · Ausführungsplan und Index

```sql
CREATE UNIQUE INDEX preis_pro_tag
    ON price_history (part_id, shop_id, observed_on);
\i /lab/preise.sql
SELECT pg_size_pretty(pg_relation_size('preis_pro_tag'));
```

Ein B-Baum kann die beiden Gleichheitsbedingungen an den ersten Stellen nutzen und die Datumseinträge für dieses Paar rückwärts lesen. Sobald 20 Treffer vorliegen, darf die Ausführung aufhören. Die Eindeutigkeit schützt zugleich vor einem zweiten Tagespreis für dieselbe Kombination. Ohne diese fachliche Regel würde ein normaler Index genügen.

Im Test wechselte der Plan von einem parallelen sequenziellen Scan mit Sortierung zu `Index Scan Backward`. Die oberste Planzeile meldete vorher 3.259 Buffer-Zugriffe und nachher 23. Der Index belegte rund 15 MB. Dein Plan und die Messwerte hängen von System und Cache ab. Bei parallelen Plänen sind `Rows Removed by Filter` und `actual rows` Mittelwerte je Schleifendurchlauf. Beachte daher `loops`.

Der Index benötigt Platz und muss bei Einfügungen sowie relevanten Updates gepflegt werden. Zum Wiederholen kannst du in der Übungsdatenbank genau diesen Index mit `DROP INDEX IF EXISTS preis_pro_tag;` entfernen. Dabei entfällt auch die zusätzliche Eindeutigkeitsprüfung.

## 3 · Sperren

A sieht nach dem Update 140. B liest unter der voreingestellten Isolation READ COMMITTED zunächst den letzten bestätigten Stand von 150. Für das eigene Update muss B warten, bis A die Zeile freigibt. Die Hilfsabfrage verwendet `pg_blocking_pids` und `pg_stat_activity`. In A sollte `bin_ich_das` wahr sein. Nach dem Rollback in A erhält B den Wert 149. Das Rollback in B stellt den Ausgangszustand von 150 wieder her.

## 4 · Write-Ahead Log

Die drei Summen lauten im Ausgangszustand 6.197, 6.297 und wieder 6.197. PostgreSQL erzeugt bei der Änderung von Daten in dauerhaften Tabellen bereits WAL-Einträge. Ein Rollback macht die Änderungen für nachfolgende Transaktionen unsichtbar und spult die WAL-Position nicht zurück. Die Differenz der Positionen erfasst alle WAL-Schreibvorgänge im Cluster während dieses Zeitraums. Checkpoints, ganze Seitenabbilder und andere Sitzungen können den Wert beeinflussen.

## 5 · Restore

Im unveränderten Lab sollten beide Datenbanken 500.000 Preise mit einer Kontrollsumme von 12.075.025 Cent und 26 Bedarfszeilen mit insgesamt 1.504 Teilen liefern. Katalog und eigene Bestände variieren je nach Import. Die Kontrollabfrage vergleicht außerdem die Fingerabdrücke der persönlichen Tabellen. Die Prüfungen sind Stichproben. Eine fachliche Abfrage wie die Einkaufsliste ergänzt sie.

Die Dauer bis zur wieder nutzbaren Anwendung lässt sich mit dem angestrebten **RTO** vergleichen. Für das **RPO** ist entscheidend, wie weit der jüngste wiederherstellbare Datenstand zurückliegen darf. Ein einzelner logischer Dump stellt seinen eigenen Datenstand bereit. Für eine Wiederherstellung auf einen frei gewählten Zeitpunkt innerhalb eines gesicherten Zeitraums wäre ein physisches Basisbackup mit einer lückenlosen WAL-Archivierung ein sinnvoller nächster Versuch.
