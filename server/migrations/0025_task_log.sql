-- Protokoll unter „Laufende Aufgaben“: wann eine Aufgabe lief, was sie schaffte und was
-- schiefging. `detail` ist ein JSON-Objekt; die App übersetzt `action`.
CREATE TABLE task_log (
    id         INTEGER PRIMARY KEY,
    action     TEXT    NOT NULL,
    detail     TEXT    NOT NULL DEFAULT '{}',
    created_at INTEGER NOT NULL
);
