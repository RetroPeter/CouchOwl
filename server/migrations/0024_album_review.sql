-- Automatischer Abgleich für Musik wie für Filme und Serien: Alben, die er nicht sicher
-- zuordnen konnte, stehen in der Prüfliste; ausgenommene Alben lässt er aus.
-- 1 = der automatische Abgleich lässt das Album aus (von Hand geht es weiter)
ALTER TABLE albums ADD COLUMN auto_never INTEGER NOT NULL DEFAULT 0;
-- `reason`: close, below_min oder none; `best` und `second` sind die Vorschläge mit
-- Punkten als JSON (`meta::album_auto::AlbumSuggestion`).
CREATE TABLE album_review (
    album_id   INTEGER PRIMARY KEY REFERENCES albums(id) ON DELETE CASCADE,
    reason     TEXT    NOT NULL,
    best       TEXT,
    second     TEXT,
    created_at INTEGER NOT NULL
);
