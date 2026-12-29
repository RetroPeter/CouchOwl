-- Metadaten aus dem Netz, von Hand gesperrte Felder, eigene Metadaten-Datei, Extras.

-- Namen der Felder, die ein Abgleich oder eine NFO nicht mehr ändert, als JSON-Liste
ALTER TABLE titles ADD COLUMN locked TEXT NOT NULL DEFAULT '[]';
-- Bewertungen je Quelle, z. B. {"tmdb":7.4,"imdb":7.2,"rt":95,"metacritic":81}
ALTER TABLE titles ADD COLUMN ratings TEXT NOT NULL DEFAULT '{}';
ALTER TABLE titles ADD COLUMN studios TEXT NOT NULL DEFAULT '[]';
-- Adresse des Trailers im Netz
ALTER TABLE titles ADD COLUMN trailer TEXT;
-- Aus dem Netz geladene Bilder; Dateinamen im Ordner `images` des Datenordners.
-- Ein Bild neben der Mediendatei hat Vorrang.
ALTER TABLE titles ADD COLUMN poster_dl TEXT;
ALTER TABLE titles ADD COLUMN backdrop_dl TEXT;
-- Plakat ohne Schriftzug, für die Wand der Anmeldeseite
ALTER TABLE titles ADD COLUMN textless_dl TEXT;
-- Stand der zuletzt übernommenen eigenen Metadaten-Datei
ALTER TABLE titles ADD COLUMN sidecar_mtime INTEGER;
ALTER TABLE titles ADD COLUMN matched_at INTEGER;
ALTER TABLE episodes ADD COLUMN thumb_dl TEXT;

-- Besetzung und Stab eines Titels, in der Reihenfolge der Quelle
CREATE TABLE people (
    title_id INTEGER NOT NULL REFERENCES titles(id) ON DELETE CASCADE,
    -- 'actor', 'director' oder 'writer'
    kind     TEXT    NOT NULL,
    ord      INTEGER NOT NULL,
    name     TEXT    NOT NULL,
    -- Rolle im Film; bei Regie und Buch leer
    role     TEXT,
    image_dl TEXT,
    PRIMARY KEY (title_id, kind, ord)
);
CREATE INDEX people_name ON people(name COLLATE NOCASE);

-- Trailer und Zusatzmaterial neben einem Titel
CREATE TABLE extras (
    id         INTEGER PRIMARY KEY,
    library_id INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    title_id   INTEGER NOT NULL REFERENCES titles(id) ON DELETE CASCADE,
    path       TEXT    NOT NULL,
    -- 'trailer' oder 'extra'
    kind       TEXT    NOT NULL,
    name       TEXT    NOT NULL,
    size       INTEGER NOT NULL,
    UNIQUE (library_id, path)
);
CREATE INDEX extras_title ON extras(title_id);

-- Kapitel stehen erst jetzt in den technischen Daten: alle Dateien neu lesen
UPDATE files SET probe = NULL;
