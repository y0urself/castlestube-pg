-- Gleiche Abfrage auf Quelle und Wiederherstellung. Zwischen den Läufen keine Änderungen vornehmen.
SELECT current_database() AS datenbank;
SELECT count(*) AS preise, sum(unit_cents) AS preissumme FROM price_history;
SELECT count(*) AS bedarfszeilen, sum(qty) AS bedarf FROM requirements;
SELECT count(*) AS inventarzeilen FROM rb.inventory_parts;
SELECT count(*) AS setzeilen, coalesce(sum(quantity),0) AS setanzahl FROM lager.sets;
SELECT count(*) AS lagerpositionen, coalesce(sum(quantity),0) AS frei FROM lager.verfuegbar;
SELECT md5(coalesce(string_agg(t::text, '|' ORDER BY part_num, color_id),'')) AS lose_teile_md5
FROM lager.lose_teile AS t;
SELECT md5(coalesce(string_agg(t::text, '|' ORDER BY set_num, version, zerlegt),'')) AS sets_md5
FROM lager.sets AS t;
