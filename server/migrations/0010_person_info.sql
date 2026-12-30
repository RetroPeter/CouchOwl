-- Nummer der Person bei TMDB, damit Lebensdaten und Biografie nachgeschlagen werden können
ALTER TABLE people ADD COLUMN tmdb_id TEXT;

-- Was TMDB über eine Person weiß, für 30 Tage vorgehalten
CREATE TABLE person_info (
    tmdb_id    TEXT PRIMARY KEY,
    birthday   TEXT,
    deathday   TEXT,
    place      TEXT,
    bio        TEXT,
    fetched_at INTEGER NOT NULL
);
