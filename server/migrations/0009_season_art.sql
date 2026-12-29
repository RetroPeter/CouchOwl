-- Cover je Staffel aus drei Quellen: neben den Dateien (`local`), vom Abgleich geholt oder
-- von Hand gewählt (`cover_dl`; `picked` = von Hand, gilt dann vor dem Bild neben der Datei)
CREATE TABLE season_art (
    title_id INTEGER NOT NULL REFERENCES titles(id) ON DELETE CASCADE,
    season   INTEGER NOT NULL,
    local    TEXT,
    cover_dl TEXT,
    picked   INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (title_id, season)
);
INSERT INTO season_art (title_id, season, cover_dl, picked)
    SELECT title_id, season, cover_dl, 1 FROM season_covers;
DROP TABLE season_covers;
