-- Wann die Aufgabe „Bewertungen aktualisieren“ den Titel zuletzt gefragt hat (Unixzeit)
ALTER TABLE titles ADD COLUMN ratings_at INTEGER;
