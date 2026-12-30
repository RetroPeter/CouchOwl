-- Größtes Bild unter den Dateien eines Titels (für „4K“/„HD“). Wird beim Einlesen
-- gespeichert, statt bei jedem Abruf der Titelliste alle Dateien zu durchsuchen.
ALTER TABLE titles ADD COLUMN video_width INTEGER;
ALTER TABLE titles ADD COLUMN video_height INTEGER;
UPDATE titles SET
    video_width = (SELECT MAX(json_extract(f.probe, '$.video.width')) FROM files f
        WHERE f.title_id = titles.id),
    video_height = (SELECT MAX(json_extract(f.probe, '$.video.height')) FROM files f
        WHERE f.title_id = titles.id);

-- Für „gesehen“ zählt die Titelliste Folgen je Titel; so reicht der Index, ohne die
-- Dateizeilen samt technischen Daten zu lesen
CREATE INDEX files_title_episode ON files(title_id, episode_id);
-- Der neue Index beginnt mit title_id und ersetzt den alten
DROP INDEX files_title;
