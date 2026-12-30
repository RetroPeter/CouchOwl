-- Jugendschutz je Konto: höchste Altersfreigabe (NULL = ohne Grenze), Titel ohne bekannte
-- Freigabe ausblenden, gesperrte Bibliotheken. Verwalter sehen immer alles.
ALTER TABLE users ADD COLUMN max_age INTEGER;
ALTER TABLE users ADD COLUMN hide_unrated INTEGER NOT NULL DEFAULT 0;
CREATE TABLE user_blocked_libraries (
    user_id    INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    library_id INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    PRIMARY KEY (user_id, library_id)
);

-- Intro und Abspann je Datei, in Sekunden. `source`: chapter (aus den Kapiteln) oder
-- audio (Vergleich der Titelmelodie). Geprüfte Dateien ohne Fund stehen in segment_checks.
CREATE TABLE segments (
    file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,
    kind    TEXT    NOT NULL CHECK (kind IN ('intro', 'credits')),
    start_s REAL    NOT NULL,
    end_s   REAL    NOT NULL,
    source  TEXT    NOT NULL,
    PRIMARY KEY (file_id, kind)
);
CREATE TABLE segment_checks (
    file_id    INTEGER PRIMARY KEY REFERENCES files(id) ON DELETE CASCADE,
    mtime      INTEGER NOT NULL,
    checked_at INTEGER NOT NULL
);
