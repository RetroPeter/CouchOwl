-- Cover eines Albums, das nicht als Datei im Ordner liegt: aus dem Musikstück gelesen
-- und im Datenordner abgelegt.
ALTER TABLE albums ADD COLUMN cover_dl TEXT;
