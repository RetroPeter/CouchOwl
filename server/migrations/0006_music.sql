-- no-transaction
-- Musik als dritte Art von Bibliothek. SQLite kann eine Prüfregel nicht ändern, deshalb
-- entsteht die Tabelle neu. Ohne Fremdschlüssel-Prüfung, sonst risse das Löschen der alten
-- Tabelle alle Titel mit.
PRAGMA foreign_keys = OFF;
BEGIN IMMEDIATE;
CREATE TABLE libraries_new (
    id         INTEGER PRIMARY KEY,
    name       TEXT    NOT NULL,
    kind       TEXT    NOT NULL CHECK (kind IN ('movies', 'shows', 'music')),
    path       TEXT    NOT NULL UNIQUE,
    scan       TEXT    NOT NULL DEFAULT '{}',
    created_at INTEGER NOT NULL
);
INSERT INTO libraries_new SELECT id, name, kind, path, scan, created_at FROM libraries;
DROP TABLE libraries;
ALTER TABLE libraries_new RENAME TO libraries;

CREATE TABLE albums (
    id         INTEGER PRIMARY KEY,
    library_id INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    artist     TEXT    NOT NULL,
    name       TEXT    NOT NULL,
    year       INTEGER,
    -- Bild im Ordner des Albums, ab dem Ordner der Bibliothek
    cover      TEXT,
    added_at   INTEGER NOT NULL,
    UNIQUE (library_id, artist, name)
);

CREATE TABLE tracks (
    id         INTEGER PRIMARY KEY,
    library_id INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    album_id   INTEGER NOT NULL REFERENCES albums(id) ON DELETE CASCADE,
    path       TEXT    NOT NULL,
    size       INTEGER NOT NULL,
    mtime      INTEGER NOT NULL,
    title      TEXT    NOT NULL,
    artist     TEXT    NOT NULL,
    disc_no    INTEGER NOT NULL DEFAULT 1,
    track_no   INTEGER,
    duration_s REAL,
    -- z. B. „flac“, „mp3“
    codec      TEXT,
    genre      TEXT,
    UNIQUE (library_id, path)
);
CREATE INDEX tracks_album ON tracks(album_id);
COMMIT;
PRAGMA foreign_keys = ON;
