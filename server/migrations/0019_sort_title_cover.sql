-- Sortiertitel: danach sortiert die Bibliothek; leer heißt nach dem Namen
ALTER TABLE titles ADD COLUMN sort_title TEXT;
-- Cover auf der Titelseite je Bibliothek, von Haus aus an
ALTER TABLE libraries ADD COLUMN show_poster INTEGER NOT NULL DEFAULT 1;
