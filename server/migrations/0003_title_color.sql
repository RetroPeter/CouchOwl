-- Kräftigste Farbe des Plakats (sonst des Hintergrundbilds) als „#RRGGBB“; danach färbt
-- die App die Seite des Titels. color_mtime: Stand des Bilds, aus dem sie stammt.
ALTER TABLE titles ADD COLUMN color TEXT;
ALTER TABLE titles ADD COLUMN color_mtime INTEGER;
