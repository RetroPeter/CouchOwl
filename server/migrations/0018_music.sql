-- 1 = der Künstler des Albums steht in der Datei (Albumkünstler oder Sampler-Kennzeichen);
-- sonst fasst das Einlesen Stücke eines Ordners mit gleichem Albumnamen zusammen
ALTER TABLE tracks ADD COLUMN own_album_artist INTEGER NOT NULL DEFAULT 0;
-- Alle Stücke einmal neu lesen, damit Sampler und Ordnernamen neu zugeordnet werden
UPDATE tracks SET mtime = 0;
-- Was wer gehört hat (ab 30 Sekunden oder der Hälfte), für „Für dich gemischt“
CREATE TABLE track_plays (
    user_id   INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    track_id  INTEGER NOT NULL REFERENCES tracks(id) ON DELETE CASCADE,
    played_at INTEGER NOT NULL
);
CREATE INDEX track_plays_user ON track_plays(user_id, played_at);
