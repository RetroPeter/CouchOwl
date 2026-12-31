-- Automatischer Abgleich je Bibliothek als JSON (`meta::auto::Settings`); NULL = Vorgaben
ALTER TABLE libraries ADD COLUMN auto_match TEXT;
-- 1 = der automatische Abgleich lässt den Titel aus (von Hand geht es weiter)
ALTER TABLE titles ADD COLUMN auto_never INTEGER NOT NULL DEFAULT 0;
-- Logo des Titels: neben der Datei (`logo.png`, `clearlogo.png`) und aus dem Netz geladen
ALTER TABLE titles ADD COLUMN logo TEXT;
ALTER TABLE titles ADD COLUMN logo_dl TEXT;
-- Was der automatische Abgleich nicht sicher zuordnen konnte. `reason`: close, no_year,
-- below_min oder none; `best` und `second` sind die Vorschläge mit Punkten als JSON.
CREATE TABLE auto_review (
    title_id   INTEGER PRIMARY KEY REFERENCES titles(id) ON DELETE CASCADE,
    reason     TEXT    NOT NULL,
    best       TEXT,
    second     TEXT,
    created_at INTEGER NOT NULL
);
