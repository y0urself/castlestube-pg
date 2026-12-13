-- Prüft die Beziehungen vor dem Commit des Katalogimports.
DO $$
BEGIN
  IF NOT EXISTS (SELECT FROM rb.set_parts WHERE set_num = '6074-1' AND version = 1) THEN
    RAISE EXCEPTION 'Kontrollset 6074-1 fehlt oder hat kein Inventar';
  END IF;
  IF EXISTS (
    SELECT FROM rb.inventory_parts ip
    LEFT JOIN rb.inventories i ON i.id = ip.inventory_id
    LEFT JOIN rb.parts p USING (part_num)
    LEFT JOIN rb.colors c ON c.id = ip.color_id
    WHERE i.id IS NULL OR p.part_num IS NULL OR c.id IS NULL
  ) THEN
    RAISE EXCEPTION 'Unbekannte IDs im Katalog. Bitte die fünf Dateien vom selben Stand verwenden.';
  END IF;
END $$;
SELECT (SELECT count(*) FROM rb.parts) AS teiletypen,
       (SELECT count(*) FROM rb.colors) AS farben,
       (SELECT count(*) FROM rb.sets) AS sets,
       (SELECT count(*) FROM rb.inventory_parts) AS inventarzeilen;
