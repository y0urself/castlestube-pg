-- Run on the source and restored databases. Pause writes until both checks finish.
SELECT current_database() AS database_name;
SELECT count(*) AS price_rows, sum(unit_cents) AS total_cents FROM price_history;
SELECT count(*) AS requirement_rows, sum(qty) AS parts_required FROM requirements;
SELECT count(*) AS inventory_rows FROM rb.inventory_parts;
SELECT count(*) AS set_rows, coalesce(sum(quantity),0) AS set_count FROM inventory.sets;
SELECT count(*) AS part_variants, coalesce(sum(quantity),0) AS available_quantity FROM inventory.available_parts;
SELECT md5(coalesce(string_agg(t::text, '|' ORDER BY part_num, color_id),'')) AS loose_parts_md5
FROM inventory.loose_parts AS t;
SELECT md5(coalesce(string_agg(t::text, '|' ORDER BY set_num, version, disassembled),'')) AS sets_md5
FROM inventory.sets AS t;
