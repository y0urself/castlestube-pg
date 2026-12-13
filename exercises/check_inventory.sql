DO $$
DECLARE
  problem text;
BEGIN
  SELECT format('part %s, color %s', t.part_num, t.color_id) INTO problem
  FROM inventory.loose_parts t
  LEFT JOIN rb.parts p ON p.part_num = t.part_num
  LEFT JOIN rb.colors c ON c.id = t.color_id
  WHERE t.quantity > 0 AND (p.part_num IS NULL OR c.id IS NULL) LIMIT 1;
  IF FOUND THEN
    RAISE EXCEPTION 'Unknown inventory item (%). Check the catalog and IDs.', problem;
  END IF;
  SELECT format('set %s, version %s', s.set_num, s.version) INTO problem
  FROM inventory.sets s
  WHERE s.quantity > 0 AND (
    NOT EXISTS (SELECT FROM rb.sets r WHERE r.set_num=s.set_num)
    OR NOT EXISTS (SELECT FROM rb.inventories i WHERE (i.set_num,i.version)=(s.set_num,s.version))
    OR (s.disassembled AND NOT EXISTS (
        SELECT FROM rb.set_parts p WHERE (p.set_num,p.version)=(s.set_num,s.version)
    ))
  ) LIMIT 1;
  IF FOUND THEN
    RAISE EXCEPTION 'Unknown set or missing inventory (%). Check the catalog and version.', problem;
  END IF;
END $$;
