-- Kontobild: NULL Initialen, 'file' eigenes Foto (Ordner own/), sonst der Name eines
-- Bildes aus der Auswahl. Recht, Titel herunterzuladen.
ALTER TABLE users ADD COLUMN avatar TEXT;
ALTER TABLE users ADD COLUMN can_download INTEGER NOT NULL DEFAULT 1;
