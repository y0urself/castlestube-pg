-- Bestände, Projekte und Preise sind fiktiv und reproduzierbar.
\set ON_ERROR_STOP on
BEGIN;

CREATE TABLE parts (
    id          integer PRIMARY KEY,
    part_num    text NOT NULL,
    color_id    integer NOT NULL,
    shape       text NOT NULL,
    color       text NOT NULL,
    on_hand     integer NOT NULL CHECK (on_hand >= 0),
    UNIQUE (part_num, color_id),
    UNIQUE (shape, color)
);

CREATE TABLE modules (
    id          integer PRIMARY KEY,
    name        text NOT NULL UNIQUE,
    status      text NOT NULL CHECK (status IN ('built', 'planned'))
);

CREATE TABLE requirements (
    module_id   integer NOT NULL REFERENCES modules(id),
    part_id     integer NOT NULL REFERENCES parts(id),
    qty         integer NOT NULL CHECK (qty > 0),
    PRIMARY KEY (module_id, part_id)
);

CREATE TABLE shops (
    id          integer PRIMARY KEY,
    name        text NOT NULL UNIQUE
);

CREATE TABLE price_history (
    id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    part_id     integer NOT NULL REFERENCES parts(id),
    shop_id     integer NOT NULL REFERENCES shops(id),
    observed_on date NOT NULL,
    unit_cents  integer NOT NULL CHECK (unit_cents > 0)
);

-- Die IDs der Teile und Farben sind Rebrickable-Schlüssel. Die Mengen sind erfunden.
INSERT INTO parts (id, part_num, color_id, shape, color, on_hand)
SELECT (s.nr - 1) * 10 + c.nr,
       (ARRAY['98138','3004','3003','3010','98283','3020','3068b','3069b','3039','60592'])[s.nr],
       (ARRAY[72,71,19,28,70,320,0,15,326,272])[c.nr],
       s.shape, c.color, (s.nr * 37 + c.nr * 13) % 120
FROM unnest(ARRAY[
    'Rundfliese 1x1', 'Stein 1x2', 'Stein 2x2', 'Stein 1x4', 'Mauerstein 1x2',
    'Platte 2x4', 'Fliese 2x2', 'Fliese 1x2', 'Dachstein 2x2',
    'Fensterrahmen 1x2x2'
]) WITH ORDINALITY AS s(shape, nr)
CROSS JOIN unnest(ARRAY[
    'Dark Bluish Gray', 'Light Bluish Gray', 'Tan', 'Dark Tan',
    'Reddish Brown', 'Dark Red', 'Black', 'White', 'Olive Green', 'Dark Blue'
]) WITH ORDINALITY AS c(color, nr);

UPDATE parts AS p SET on_hand = chosen.qty
FROM (VALUES (12,100), (22,270), (42,150), (53,40),
             (66,22), (75,61), (81,50), (97,18)) AS chosen(id,qty)
WHERE p.id = chosen.id;

INSERT INTO modules VALUES
    (1, 'Torhaus', 'built'), (2, 'Kaserne', 'built'), (3, 'Stall', 'built'),
    (4, 'Kapelle', 'planned'), (5, 'Bergfried', 'planned');

-- on_hand ist der freie Lagerbestand. In fertigen Modulen verbaute Teile sind abgezogen.
INSERT INTO requirements VALUES
    (1,12,80), (1,42,144), (1,53,33), (1,97,5),
    (2,42,90), (2,66,32), (2,75,60), (2,81,44), (2,97,10),
    (3,12,23), (3,42,34), (3,75,54), (3,81,64),
    (4,12,40), (4,42,85), (4,53,18), (4,66,20), (4,75,20), (4,81,62), (4,97,8),
    (5,12,60), (5,22,320), (5,42,110), (5,53,46), (5,75,32), (5,97,10);

INSERT INTO shops
SELECT n, 'Shop ' || lpad(n::text, 2, '0')
FROM generate_series(1, 20) AS g(n);

-- 250 Tage mit je 100 Teilen und 20 Händlern. Kein externer Download.
INSERT INTO price_history (part_id, shop_id, observed_on, unit_cents)
SELECT p.id, s.id, date '2026-01-01' + d.day_no,
       3 + (p.id * 11) % 25 + s.id % 7 + ((d.day_no * 23 + s.id * 7 + p.id) % 13)
FROM generate_series(0, 249) AS d(day_no)
CROSS JOIN parts AS p
CROSS JOIN shops AS s
ORDER BY d.day_no, p.id, s.id;

ANALYZE parts;
ANALYZE modules;
ANALYZE requirements;
ANALYZE shops;
ANALYZE price_history;
COMMIT;
