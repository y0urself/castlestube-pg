-- Musterlösung mit dem fiktiven Bestand. Zuerst über alle geplanten Module summieren.
WITH bedarf AS (
    SELECT r.part_id, sum(r.qty) AS benoetigt
    FROM requirements r
    JOIN modules m ON m.id = r.module_id
    WHERE m.status = 'planned'
    GROUP BY r.part_id
)
SELECT p.id, p.shape, p.color, b.benoetigt,
       p.on_hand AS vorhanden, b.benoetigt - p.on_hand AS fehlt
FROM bedarf b
JOIN parts p ON p.id = b.part_id
WHERE b.benoetigt > p.on_hand
ORDER BY fehlt DESC, p.id;
