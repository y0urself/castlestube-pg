-- Create empty tables for the optional catalog and personal inventory.
\set ON_ERROR_STOP on
BEGIN;
CREATE SCHEMA rb;
CREATE TABLE rb.parts (part_num text PRIMARY KEY, name text NOT NULL);
CREATE TABLE rb.colors (id int PRIMARY KEY, name text NOT NULL);
CREATE TABLE rb.sets (set_num text PRIMARY KEY, name text NOT NULL, year int, num_parts int);
-- Some minifigure inventories have no corresponding row in rb.sets.
CREATE TABLE rb.inventories (
    id int PRIMARY KEY, version int NOT NULL, set_num text NOT NULL, UNIQUE(set_num, version)
);
CREATE TABLE rb.inventory_parts (
    inventory_id int NOT NULL, part_num text NOT NULL,
    color_id int NOT NULL, quantity int NOT NULL CHECK(quantity > 0), is_spare boolean NOT NULL
);
CREATE INDEX inventory_items ON rb.inventory_parts(inventory_id);

-- Group by set version, part and color. The raw table also contains spare parts.
CREATE VIEW rb.set_parts AS
SELECT s.set_num, i.version, ip.part_num, ip.color_id, sum(ip.quantity)::bigint AS quantity
FROM rb.sets s
JOIN rb.inventories i ON i.set_num = s.set_num
JOIN rb.inventory_parts ip ON ip.inventory_id = i.id
WHERE NOT ip.is_spare
GROUP BY s.set_num, i.version, ip.part_num, ip.color_id;

-- The importer checks catalog references so the catalog can be replaced in one transaction.
CREATE SCHEMA inventory;
CREATE TABLE inventory.sets (
    set_num text NOT NULL, version int NOT NULL CHECK (version > 0),
    quantity int NOT NULL CHECK (quantity >= 0), disassembled boolean NOT NULL DEFAULT false,
    PRIMARY KEY (set_num, version, disassembled)
);
CREATE TABLE inventory.loose_parts (
    part_num text NOT NULL, color_id int NOT NULL,
    quantity int NOT NULL CHECK(quantity >= 0), PRIMARY KEY(part_num, color_id)
);

CREATE VIEW inventory.available_parts AS
SELECT part_num, color_id, sum(qty)::bigint AS quantity
FROM (
    SELECT part_num, color_id, quantity::bigint AS qty FROM inventory.loose_parts
    UNION ALL
    SELECT p.part_num, p.color_id, p.quantity * s.quantity
    FROM inventory.sets s JOIN rb.set_parts p USING (set_num, version)
    WHERE s.disassembled AND s.quantity > 0
) items
GROUP BY part_num, color_id
HAVING sum(qty) > 0;
COMMIT;
