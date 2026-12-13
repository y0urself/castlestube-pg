DO $$
DECLARE
  problem text;
BEGIN
  SELECT format('Teil %s, Farbe %s', t.part_num, t.color_id) INTO problem
  FROM lager.lose_teile t
  LEFT JOIN rb.parts p ON p.part_num = t.part_num
  LEFT JOIN rb.colors c ON c.id = t.color_id
  WHERE t.quantity > 0 AND (p.part_num IS NULL OR c.id IS NULL) LIMIT 1;
  IF FOUND THEN
    RAISE EXCEPTION 'Unbekannter Eintrag im Lager (%). Katalog und IDs prüfen.', problem;
  END IF;
  SELECT format('Set %s, Version %s', s.set_num, s.version) INTO problem
  FROM lager.sets s
  WHERE s.quantity > 0 AND (
    NOT EXISTS (SELECT FROM rb.sets r WHERE r.set_num=s.set_num)
    OR NOT EXISTS (SELECT FROM rb.inventories i WHERE (i.set_num,i.version)=(s.set_num,s.version))
    OR (s.zerlegt AND NOT EXISTS (
        SELECT FROM rb.set_parts p WHERE (p.set_num,p.version)=(s.set_num,s.version)
    ))
  ) LIMIT 1;
  IF FOUND THEN
    RAISE EXCEPTION 'Unbekanntes Set oder fehlendes Inventar (%). Katalog und Version prüfen.', problem;
  END IF;
END $$;
