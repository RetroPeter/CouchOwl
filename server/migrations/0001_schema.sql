-- Grundgerüst: Benutzer, Anmeldungen, Einstellungen.

CREATE TABLE users (
    id                  INTEGER PRIMARY KEY,
    username            TEXT    NOT NULL UNIQUE COLLATE NOCASE,
    display_name        TEXT    NOT NULL,
    password_hash       TEXT    NOT NULL,
    is_admin            INTEGER NOT NULL DEFAULT 0,
    -- Aus z. B. für ein gemeinsames Konto, dessen Passwort niemand ändern soll
    can_change_password INTEGER NOT NULL DEFAULT 1,
    created_at          INTEGER NOT NULL
);

-- Eine Anmeldung je Gerät. Gespeichert werden nur SHA-256-Werte der Tokens.
CREATE TABLE sessions (
    id                    INTEGER PRIMARY KEY,
    user_id               INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    device                TEXT    NOT NULL DEFAULT '',
    access_hash           TEXT    NOT NULL UNIQUE,
    access_expires        INTEGER NOT NULL,
    refresh_hash          TEXT    NOT NULL UNIQUE,
    refresh_expires       INTEGER NOT NULL,
    -- Kam die Antwort auf eine Erneuerung nicht an, gilt das vorige Erneuerungstoken weiter,
    -- bis die App die neuen Tokens zum ersten Mal benutzt.
    previous_refresh_hash TEXT,
    created_at            INTEGER NOT NULL
);
CREATE INDEX sessions_user ON sessions(user_id);

-- Einstellungen je Benutzer (Darstellung, Sprache), als ein JSON-Objekt
CREATE TABLE user_preferences (
    user_id INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    data    TEXT    NOT NULL
);

CREATE TABLE settings (
    key   TEXT PRIMARY KEY,
    value TEXT NOT NULL
);
