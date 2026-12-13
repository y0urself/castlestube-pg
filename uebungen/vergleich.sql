-- Gedankenexperiment: Wie viele hellgraue Mauersteine fehlen, wenn nur das Set als Spender dient?
-- Das Lager bleibt unberührt.
WITH projekt AS (
    SELECT p.part_num, p.color_id, sum(r.qty) AS bedarf
    FROM parts p
    JOIN requirements r ON r.part_id = p.id
    JOIN modules m ON m.id = r.module_id
    WHERE m.status = 'planned' AND p.part_num = '98283' AND p.color_id = 71
    GROUP BY p.part_num, p.color_id
)
SELECT t.part_num, t.color_id, t.bedarf, coalesce(sp.quantity,0) AS im_set,
       greatest(0, t.bedarf - coalesce(sp.quantity,0)) AS fehlt
FROM projekt t
LEFT JOIN rb.set_parts sp ON sp.part_num = t.part_num AND sp.color_id = t.color_id
    AND sp.set_num = '910064-1' AND sp.version = 1;
