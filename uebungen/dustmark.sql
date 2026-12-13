-- Welche Farben des Mauersteins 1x2 stecken im Dustmark Keep?
SELECT p.part_num, p.name, c.name AS farbe, sp.quantity AS anzahl
FROM rb.set_parts sp
JOIN rb.parts p ON p.part_num = sp.part_num
JOIN rb.colors c ON c.id = sp.color_id
WHERE sp.set_num = '910064-1' AND sp.version = 1 AND sp.part_num = '98283'
ORDER BY sp.quantity DESC;
