-- Check catalog references before committing the import.
DO $$
BEGIN
  IF NOT EXISTS (SELECT FROM rb.set_parts WHERE set_num = '6074-1' AND version = 1) THEN
    RAISE EXCEPTION 'Reference set 6074-1 or its inventory is missing';
  END IF;
  IF EXISTS (
    SELECT FROM rb.inventory_parts ip
    LEFT JOIN rb.inventories i ON i.id = ip.inventory_id
    LEFT JOIN rb.parts p USING (part_num)
    LEFT JOIN rb.colors c ON c.id = ip.color_id
    WHERE i.id IS NULL OR p.part_num IS NULL OR c.id IS NULL
  ) THEN
    RAISE EXCEPTION 'Unknown catalog IDs. Use all five files from the same snapshot.';
  END IF;
END $$;
SELECT (SELECT count(*) FROM rb.parts) AS part_types,
       (SELECT count(*) FROM rb.colors) AS colors,
       (SELECT count(*) FROM rb.sets) AS sets,
       (SELECT count(*) FROM rb.inventory_parts) AS inventory_rows;
