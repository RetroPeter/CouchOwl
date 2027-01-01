-- Ende einer Serie, für den Ordnernamen „Serie (2005 - 2019)“: `ended` NULL = unbekannt,
-- 0 = läuft noch, 1 = beendet. `end_checked`: wann die Quelle zuletzt gefragt wurde.
ALTER TABLE titles ADD COLUMN ended INTEGER;
ALTER TABLE titles ADD COLUMN end_year INTEGER;
ALTER TABLE titles ADD COLUMN end_checked INTEGER;

-- Läufe von „Ordner und Dateien umbenennen“. `finished_at` NULL: läuft oder abgebrochen.
CREATE TABLE rename_runs (
    id          INTEGER PRIMARY KEY,
    started_at  INTEGER NOT NULL,
    finished_at INTEGER,
    user_name   TEXT    NOT NULL,
    titles      INTEGER NOT NULL DEFAULT 0,
    files       INTEGER NOT NULL DEFAULT 0,
    skipped     INTEGER NOT NULL DEFAULT 0,
    undone_at   INTEGER
);

-- Jeder Schritt eines Laufs, in der Reihenfolge der Ausführung; Pfade ab dem Ordner der
-- Bibliothek. `kind`: 'dir' und 'file' benennen um, 'mkdir' legt `new` an (`old` leer),
-- 'folder' hält den alten und neuen Wert von `titles.folder` fest.
-- `done` 0: eingetragen, aber noch nicht bestätigt; nach einem Absturz wird so ein Schritt
-- auf der Platte zurückgenommen.
CREATE TABLE rename_steps (
    id         INTEGER PRIMARY KEY,
    run_id     INTEGER NOT NULL REFERENCES rename_runs(id) ON DELETE CASCADE,
    library_id INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    title_id   INTEGER NOT NULL,
    kind       TEXT    NOT NULL CHECK (kind IN ('dir', 'file', 'mkdir', 'folder')),
    old        TEXT    NOT NULL,
    new        TEXT    NOT NULL,
    done       INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX rename_steps_run ON rename_steps (run_id, id);
