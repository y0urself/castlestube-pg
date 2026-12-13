-- Add up the needs of all planned modules before subtracting the sample stock.
WITH demand AS (
    SELECT r.part_id, sum(r.qty) AS required
    FROM requirements r
    JOIN modules m ON m.id = r.module_id
    WHERE m.status = 'planned'
    GROUP BY r.part_id
)
SELECT p.id, p.shape, p.color, d.required,
       p.on_hand AS available, d.required - p.on_hand AS shortfall
FROM demand d
JOIN parts p ON p.id = d.part_id
WHERE d.required > p.on_hand
ORDER BY shortfall DESC, p.id;
