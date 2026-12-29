-- In wie vielen Folgen jemand mitspielt (von TMDB, bei Serien)
ALTER TABLE people ADD COLUMN episodes INTEGER;

-- Von Hand gewähltes Cover einer Staffel, abgelegt im Datenordner
CREATE TABLE season_covers (
    title_id INTEGER NOT NULL REFERENCES titles(id) ON DELETE CASCADE,
    season   INTEGER NOT NULL,
    cover_dl TEXT    NOT NULL,
    PRIMARY KEY (title_id, season)
);
