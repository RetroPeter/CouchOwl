-- Wiedergabe-Stand je Benutzer und Datei. Dateien behalten beim Einlesen ihre Nummer,
-- solange ihr Pfad gleich bleibt; mit einer Datei verschwindet auch ihr Stand.
CREATE TABLE progress (
    user_id    INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    file_id    INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,
    -- Stelle zum Fortsetzen in Sekunden; 0 = von vorn
    position_s REAL    NOT NULL DEFAULT 0,
    duration_s REAL,
    seen       INTEGER NOT NULL DEFAULT 0,
    updated_at INTEGER NOT NULL,
    PRIMARY KEY (user_id, file_id)
);
CREATE INDEX progress_file ON progress(file_id);

CREATE TABLE watchlist (
    user_id  INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title_id INTEGER NOT NULL REFERENCES titles(id) ON DELETE CASCADE,
    added_at INTEGER NOT NULL,
    PRIMARY KEY (user_id, title_id)
);

CREATE INDEX files_episode ON files(episode_id);
