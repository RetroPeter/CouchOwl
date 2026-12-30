-- Favoriten je Konto: Titel (Filme, Serien) und Musikstücke
CREATE TABLE favorites (
    user_id  INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title_id INTEGER REFERENCES titles(id) ON DELETE CASCADE,
    track_id INTEGER REFERENCES tracks(id) ON DELETE CASCADE,
    added_at INTEGER NOT NULL,
    CHECK ((title_id IS NULL) <> (track_id IS NULL))
);
CREATE UNIQUE INDEX favorites_title ON favorites(user_id, title_id) WHERE title_id IS NOT NULL;
CREATE UNIQUE INDEX favorites_track ON favorites(user_id, track_id) WHERE track_id IS NOT NULL;

-- Eigene Playlists je Konto
CREATE TABLE playlists (
    id         INTEGER PRIMARY KEY,
    user_id    INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name       TEXT    NOT NULL,
    created_at INTEGER NOT NULL
);
CREATE TABLE playlist_tracks (
    playlist_id INTEGER NOT NULL REFERENCES playlists(id) ON DELETE CASCADE,
    ord         INTEGER NOT NULL,
    track_id    INTEGER NOT NULL REFERENCES tracks(id) ON DELETE CASCADE,
    PRIMARY KEY (playlist_id, ord)
);
