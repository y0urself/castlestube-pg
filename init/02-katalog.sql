-- Leere Tabellen für den optionalen Katalog und die eigene Sammlung.
\set ON_ERROR_STOP on
BEGIN;
CREATE SCHEMA rb;
CREATE TABLE rb.parts (part_num text PRIMARY KEY, name text NOT NULL);
CREATE TABLE rb.colors (id int PRIMARY KEY, name text NOT NULL);
CREATE TABLE rb.sets (set_num text PRIMARY KEY, name text NOT NULL, year int, num_parts int);
-- 'inventories' enthält auch Inventare zu Minifiguren ohne Eintrag in 'sets'.
CREATE TABLE rb.inventories (
    id int PRIMARY KEY, version int NOT NULL, set_num text NOT NULL, UNIQUE(set_num, version)
);
CREATE TABLE rb.inventory_parts (
    inventory_id int NOT NULL, part_num text NOT NULL,
    color_id int NOT NULL, quantity int NOT NULL CHECK(quantity > 0), is_spare boolean NOT NULL
);
CREATE INDEX inventory_items ON rb.inventory_parts(inventory_id);

-- Eine Zeile pro Setversion, Teiletyp und Farbe. Ersatzteile bleiben separat in den Rohdaten.
CREATE VIEW rb.set_parts AS
SELECT s.set_num, i.version, ip.part_num, ip.color_id, sum(ip.quantity)::bigint AS quantity
FROM rb.sets s
JOIN rb.inventories i ON i.set_num = s.set_num
JOIN rb.inventory_parts ip ON ip.inventory_id = i.id
WHERE NOT ip.is_spare
GROUP BY s.set_num, i.version, ip.part_num, ip.color_id;

-- Ohne Fremdschlüssel zum austauschbaren Katalog. Das Importskript prüft die Bezüge.
CREATE SCHEMA lager;
CREATE TABLE lager.sets (
    set_num text NOT NULL, version int NOT NULL CHECK (version > 0),
    quantity int NOT NULL CHECK (quantity >= 0), zerlegt boolean NOT NULL DEFAULT false,
    PRIMARY KEY (set_num, version, zerlegt)
);
CREATE TABLE lager.lose_teile (
    part_num text NOT NULL, color_id int NOT NULL,
    quantity int NOT NULL CHECK(quantity >= 0), PRIMARY KEY(part_num, color_id)
);

CREATE VIEW lager.verfuegbar AS
SELECT part_num, color_id, sum(qty)::bigint AS quantity
FROM (
    SELECT part_num, color_id, quantity::bigint AS qty FROM lager.lose_teile
    UNION ALL
    SELECT p.part_num, p.color_id, p.quantity * s.quantity
    FROM lager.sets s JOIN rb.set_parts p USING (set_num, version)
    WHERE s.zerlegt AND s.quantity > 0
) items
GROUP BY part_num, color_id
HAVING sum(qty) > 0;
COMMIT;
