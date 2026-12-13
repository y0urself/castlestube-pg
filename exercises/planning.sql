-- Optional schema for build planning. Run in psql with \i /lab/planning.sql.
-- Safe to run after adding the description column by hand.
ALTER TABLE public.modules ADD COLUMN IF NOT EXISTS description text;

CREATE TABLE IF NOT EXISTS public.module_colors (
    module_id   integer REFERENCES public.modules(id),
    purpose     text CHECK (btrim(purpose) <> ''),
    color_id    integer REFERENCES rb.colors(id) DEFERRABLE INITIALLY DEFERRED,
    PRIMARY KEY (module_id, purpose, color_id)
);
