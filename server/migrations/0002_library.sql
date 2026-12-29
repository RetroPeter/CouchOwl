-- Bibliotheken: Filme und Serien aus den Medienordnern.

CREATE TABLE libraries (
    id         INTEGER PRIMARY KEY,
    name       TEXT    NOT NULL,
    kind       TEXT    NOT NULL CHECK (kind IN ('movies', 'shows')),
    -- Ordner unterhalb des Medienordners, z. B. „Filme“
    path       TEXT    NOT NULL UNIQUE,
    -- Stand des letzten Einlesens als JSON (läuft, Zahlen, Fehler)
    scan       TEXT    NOT NULL DEFAULT '{}',
    created_at INTEGER NOT NULL
);

-- Ein Film oder eine Serie. Gehört zu genau einem Ordner (oder einer Datei) der Bibliothek.
CREATE TABLE titles (
    id             INTEGER PRIMARY KEY,
    library_id     INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    kind           TEXT    NOT NULL CHECK (kind IN ('movie', 'show')),
    -- Ordner oder Datei, ab dem Ordner der Bibliothek
    folder         TEXT    NOT NULL,
    title          TEXT    NOT NULL,
    original_title TEXT,
    year           INTEGER,
    plot           TEXT,
    tagline        TEXT,
    -- Altersfreigabe in Jahren (FSK); NULL = unbekannt
    age            INTEGER,
    runtime_min    INTEGER,
    rating         REAL,
    premiered      TEXT,
    genres         TEXT    NOT NULL DEFAULT '[]',
    tmdb_id        TEXT,
    imdb_id        TEXT,
    tvdb_id        TEXT,
    -- Bilder neben den Dateien, ab dem Ordner der Bibliothek
    poster         TEXT,
    backdrop       TEXT,
    -- Stand der zuletzt übernommenen NFO; ändert sie sich, wird sie neu gelesen
    nfo_mtime      INTEGER,
    added_at       INTEGER NOT NULL,
    -- Beim Einlesen nicht mehr gefunden. Erst nach einer Wartezeit gelöscht, damit ein
    -- kurz nicht eingehängter Ordner nichts kostet.
    missing_since  INTEGER,
    UNIQUE (library_id, folder)
);
CREATE INDEX titles_library ON titles(library_id, kind);

CREATE TABLE episodes (
    id       INTEGER PRIMARY KEY,
    title_id INTEGER NOT NULL REFERENCES titles(id) ON DELETE CASCADE,
    -- 0 = Specials
    season   INTEGER NOT NULL,
    episode  INTEGER NOT NULL,
    name     TEXT,
    plot     TEXT,
    aired    TEXT,
    thumb    TEXT,
    nfo_mtime INTEGER,
    UNIQUE (title_id, season, episode)
);

-- Eine Mediendatei: eine Fassung eines Films oder eine Folge.
CREATE TABLE files (
    id          INTEGER PRIMARY KEY,
    library_id  INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    title_id    INTEGER NOT NULL REFERENCES titles(id) ON DELETE CASCADE,
    episode_id  INTEGER REFERENCES episodes(id) ON DELETE CASCADE,
    -- ab dem Ordner der Bibliothek
    path        TEXT    NOT NULL,
    size        INTEGER NOT NULL,
    mtime       INTEGER NOT NULL,
    -- Technische Daten aus ffprobe als JSON; NULL = noch nicht gelesen
    probe       TEXT,
    UNIQUE (library_id, path)
);
CREATE INDEX files_title ON files(title_id);
