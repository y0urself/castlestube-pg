-- Upgrade a volume initialized before the English rename. Keep personal data and custom labels.
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL lock_timeout = '10s';

DO $migration$
BEGIN
    IF to_regnamespace('lager') IS NULL THEN
        IF to_regclass('inventory.available_parts') IS NOT NULL THEN
            RAISE NOTICE 'The English schema is already installed.';
            RETURN;
        END IF;
        RAISE EXCEPTION 'No supported CastleStube inventory schema found in %', current_database();
    END IF;
    IF to_regnamespace('inventory') IS NOT NULL THEN
        RAISE EXCEPTION 'Both inventory schemas exist. Resolve the name conflict before upgrading.';
    END IF;

    ALTER SCHEMA lager RENAME TO inventory;
    ALTER TABLE inventory.sets RENAME COLUMN zerlegt TO disassembled;
    ALTER TABLE inventory.lose_teile RENAME TO loose_parts;
    ALTER TABLE inventory.loose_parts RENAME CONSTRAINT lose_teile_pkey TO loose_parts_pkey;
    ALTER TABLE inventory.loose_parts RENAME CONSTRAINT lose_teile_quantity_check TO loose_parts_quantity_check;
    ALTER VIEW inventory.verfuegbar RENAME TO available_parts;

    IF to_regclass('public.price_per_day') IS NULL AND EXISTS (
        SELECT FROM pg_index
        WHERE indexrelid = to_regclass('public.preis_pro_tag')
          AND indrelid = 'public.price_history'::regclass
    ) THEN
        ALTER INDEX public.preis_pro_tag RENAME TO price_per_day;
    END IF;

    -- Change a label only when the original key and the original text still match.
    UPDATE public.parts AS p SET shape = labels.new_name
    FROM (VALUES
        ('98138', 'Rundfliese 1x1', 'Round tile 1x1'),
        ('3004', 'Stein 1x2', 'Brick 1x2'),
        ('3003', 'Stein 2x2', 'Brick 2x2'),
        ('3010', 'Stein 1x4', 'Brick 1x4'),
        ('98283', 'Mauerstein 1x2', 'Masonry brick 1x2'),
        ('3020', 'Platte 2x4', 'Plate 2x4'),
        ('3068b', 'Fliese 2x2', 'Tile 2x2'),
        ('3069b', 'Fliese 1x2', 'Tile 1x2'),
        ('3039', 'Dachstein 2x2', 'Roof slope 2x2'),
        ('60592', 'Fensterrahmen 1x2x2', 'Window frame 1x2x2')
    ) AS labels(part_num, old_name, new_name)
    WHERE p.part_num = labels.part_num AND p.shape = labels.old_name;

    UPDATE public.modules AS m SET name = labels.new_name
    FROM (VALUES
        (1, 'Torhaus', 'Gatehouse'), (2, 'Kaserne', 'Barracks'), (3, 'Stall', 'Stable'),
        (4, 'Kapelle', 'Chapel'), (5, 'Bergfried', 'Keep')
    ) AS labels(id, old_name, new_name)
    WHERE m.id = labels.id AND m.name = labels.old_name;
END
$migration$;
COMMIT;
