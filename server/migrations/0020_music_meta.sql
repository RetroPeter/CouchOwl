-- Musik aus dem Netz (MusicBrainz, Cover Art Archive, TheAudioDB, fanart.tv). Die Angaben
-- stehen neben denen aus den Dateien und gehen beim Anzeigen vor; das Einlesen ordnet die
-- Stücke weiter nach den Tags, sonst entstünde nach jeder geänderten Datei ein neues Album.
ALTER TABLE albums ADD COLUMN mbid TEXT;
ALTER TABLE albums ADD COLUMN artist_mbid TEXT;
ALTER TABLE albums ADD COLUMN name_web TEXT;
ALTER TABLE albums ADD COLUMN artist_web TEXT;
ALTER TABLE albums ADD COLUMN year_web INTEGER;
ALTER TABLE albums ADD COLUMN genre TEXT;
ALTER TABLE albums ADD COLUMN label TEXT;
-- Aus dem Netz geladenes Cover; gilt vor dem Bild im Ordner
ALTER TABLE albums ADD COLUMN cover_web TEXT;
ALTER TABLE albums ADD COLUMN matched_at INTEGER;
-- Der automatische Abgleich fand keinen sicheren Treffer; erst ein Start von Hand fragt neu
ALTER TABLE albums ADD COLUMN auto_tried INTEGER;
-- Name des Stücks aus dem Netz; bleibt beim nächsten Einlesen stehen
ALTER TABLE tracks ADD COLUMN title_web TEXT;
-- Nummern von MusicBrainz (Picard) stehen erst jetzt in den Tags: alle Stücke neu lesen
UPDATE tracks SET mtime = 0;

-- Was über einen Künstler bekannt ist, unter dem Namen, den die App zeigt
CREATE TABLE artists (
    name       TEXT PRIMARY KEY COLLATE NOCASE,
    mbid       TEXT,
    country    TEXT,
    genre      TEXT,
    formed     INTEGER,
    bio        TEXT,
    -- Quellen der Angaben, z. B. „TheAudioDB“, für die Zeile unter der Biografie
    bio_source TEXT,
    photo_dl   TEXT,
    backdrop_dl TEXT,
    logo_dl    TEXT,
    updated_at INTEGER NOT NULL
);
