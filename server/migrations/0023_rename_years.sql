-- Umbenennen: 'rmdir' entfernt einen leer gewordenen Ordner (`old`, `new` leer), etwa einen
-- aufgelösten Sammelordner. SQLite ändert eine CHECK-Bedingung nur über eine neue Tabelle.
CREATE TABLE rename_steps_new (
    id         INTEGER PRIMARY KEY,
    run_id     INTEGER NOT NULL REFERENCES rename_runs(id) ON DELETE CASCADE,
    library_id INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    title_id   INTEGER NOT NULL,
    kind       TEXT    NOT NULL CHECK (kind IN ('dir', 'file', 'mkdir', 'rmdir', 'folder')),
    old        TEXT    NOT NULL,
    new        TEXT    NOT NULL,
    done       INTEGER NOT NULL DEFAULT 0
);
INSERT INTO rename_steps_new (id, run_id, library_id, title_id, kind, old, new, done)
    SELECT id, run_id, library_id, title_id, kind, old, new, done FROM rename_steps;
DROP TABLE rename_steps;
ALTER TABLE rename_steps_new RENAME TO rename_steps;
CREATE INDEX rename_steps_run ON rename_steps (run_id, id);

-- Fassungen, die ein Lauf zu einem anderen Titel gelegt hat (`into_id`). Der Titel selbst
-- ist dann ausgeblendet (`missing_since`); Zurücknehmen trennt die beiden wieder.
CREATE TABLE rename_merges (
    run_id   INTEGER NOT NULL REFERENCES rename_runs(id) ON DELETE CASCADE,
    title_id INTEGER NOT NULL,
    into_id  INTEGER NOT NULL,
    PRIMARY KEY (run_id, title_id)
);

-- Wann das Jahr zuletzt bei der Quelle nachgesehen wurde. Der Abgleich übernimmt das Jahr
-- seit 0.2.3 immer; die Aufgabe „Jahre abgleichen“ holt es für früher abgeglichene Titel nach.
ALTER TABLE titles ADD COLUMN year_checked INTEGER;
