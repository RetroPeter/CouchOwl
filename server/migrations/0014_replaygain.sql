-- Lautstärke angleichen: ReplayGain-Werte aus den Tags in dB. Die Stücke werden beim
-- nächsten Einlesen neu gelesen (mtime 0 gilt als geändert), damit vorhandene Musik die
-- Werte auch bekommt.
ALTER TABLE tracks ADD COLUMN track_gain REAL;
ALTER TABLE tracks ADD COLUMN album_gain REAL;
UPDATE tracks SET mtime = 0;
