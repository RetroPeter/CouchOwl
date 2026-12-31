-- Was das letzte Einlesen übergangen hat, mit Grund (JSON-Liste); die App zeigt es auf
-- Wunsch an, der Bericht an der Bibliothek nennt nur die Zahl
ALTER TABLE libraries ADD COLUMN skipped TEXT;
