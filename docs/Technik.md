# CouchOwl – technische Notizen

Selbst gehosteter Server für Filme, Serien und Musik, mit einer App für Android, iOS und den Browser.
Stand: Stufe 1 des Plans (Grundgerüst), die Anmeldeseite mit Kontokacheln und aus Stufe 2 das Einlesen von Filmen und Serien.

## Was schon geht

- Server: Kennung unter `/api/v1/system`, Ersteinrichtung, Anmeldung mit Token-Erneuerung,
  Anmeldesperre, Benutzerverwaltung, Einstellungen je Benutzer, Modus „nur Heimnetz“.
- Anmeldeseite „Wer schaut heute?“: Im Heimnetz oder per VPN nennt der Server die Konten
  (`GET /api/v1/system/login-page`), die App zeigt sie als Kacheln, und nur das Passwort fehlt.
  Von außen bleibt die Antwort leer, die App fragt dann nach Benutzername und Passwort.
  Der Verwalter stellt ein, ob Konten und Plakatwand erscheinen, bis zu welcher Altersfreigabe
  und ab wie vielen Titeln (`/api/v1/settings/login-page`, in der App unter „Anmeldeseite“).
- App: Server-Adresse eingeben (https zuerst, http nur im eigenen Netz), Prüfung der Server-Kennung
  vor der Anmeldung, Ersteinrichtung, Anmelden, Abmelden, Darstellung Dunkel/OLED/Hell, Deutsch/Englisch.

- Bibliotheken: Der Verwalter wählt einen Ordner unter dem Medienordner (`/media`) und die Art
  (Filme oder Serien). Der Server liest ihn im Hintergrund ein und deutet die Namen nach dem verbreiteten Schema:
  `Film (2013)/Film (2013).mkv`, `Serie (1993)/Staffel 11/Serie S11E02.mkv` (auch „Season“, `1x02`).
- NFO-Dateien anderer Anbieter (`movie.nfo`, `tvshow.nfo`, `<Folge>.nfo`) und die Bilder neben den Dateien
  (`folder.jpg`, `backdrop.jpg`, `<Folge>-thumb.jpg`) werden übernommen. Geschrieben wird nichts.
- Technische Daten je Datei über `ffprobe`: Laufzeit, Auflösung, HDR, Tonspuren, Untertitel.
  Das Docker-Image bringt ffprobe aus Debian mit (`/usr/bin/ffprobe`, Bibliotheken unter
  `/opt/ffprobe/lib`); Shell und Paketmanager hat es weiterhin nicht.
- App: Startseite, Film- und Serienseite und Einstellungen nach dem Entwurf „Ambient“ (Leiste mit Reitern, „Heute für dich“,
  Kopf mit Marken, Karten „Wiedergabe“ und „Details“, „Ähnlich wie …“ nach Genre), Verwaltung der
  Bibliotheken. Was noch keine Funktion hat, steht blass an seinem Platz (`NotYet` in
  `app/lib/widgets/ambient.dart`); beim Einbauen der Funktion fällt nur diese Hülle weg.
- Reiter „Filme“ und „Serien“: Bibliothek mit Filtern (4K, Genre, Jahrzehnt, ohne Metadaten),
  Sortierung und Buchstabenleiste; das Raster baut nur, was zu sehen ist.
- Einstellungen › Darstellung: Farbschema, Stärke des Farbscheins, feste Akzentfarbe und Sprache,
  gespeichert auf dem Gerät und sofort wirksam.
- Drei Aufteilungen nach der Breite (`Layout` in `app/lib/widgets/ambient.dart`): Handy unter 600
  mit schwebender Leiste unten und eigenen Seiten (`home_phone.dart`, `title_phone.dart`), iPad
  hochkant bis 1023, darüber iPad quer und Browser.
- Farbe je Titel: Beim Einlesen bestimmt der Server die kräftigste Farbe des Plakats, sonst des
  Hintergrundbilds (`server/src/color.rs`), und liefert sie als `color` mit. Die App färbt damit die
  Seite des Titels (`Skin.tinted`, abschaltbar unter Einstellungen › Darstellung). Vom Plakat kommt
  nur der Farbton; Helligkeit und Sättigung stehen fest, damit alles lesbar bleibt.
- Abspielen (Direct Play) mit `media_kit`: Player nach dem Entwurf mit Spulen, 10 Sekunden vor und
  zurück, Wahl von Tonspur und Untertiteln, nächste Folge. Der Player holt für jede Datei eine Karte
  (`POST /api/v1/files/<id>/ticket`), die zwölf Stunden gilt und nur diese Datei öffnet; das
  Zugriffstoken liefe sonst mitten im Film ab. Im Browser steht die Karte in der Adresse
  (`?ticket=`), weil ein Video dort keine Kopfzeilen schicken kann; sie taucht dann im Protokoll
  eines Reverse-Proxys auf.
- Stand je Konto und Datei: Fortsetzen, „Weiterschauen“ auf der Startseite, Gesehen (ab 90 % der
  Laufzeit oder von Hand, auch je Staffel), „Als Nächstes“, zufällige Folge, Merkliste, Filter
  „Ungesehen“. Der Stand hängt am Pfad der Datei: Wird sie umbenannt oder verschoben, beginnt er neu.
- Die Plakatwand der Anmeldeseite nimmt die Hintergrundbilder der Titel bis zur eingestellten
  Altersfreigabe.
- Die Datei selbst liefert `GET /api/v1/files/<id>/stream` unverändert aus, auch in Teilen.

## Was noch fehlt

- Die Apps für Android und iOS sind noch auf keinem echten Gerät gelaufen.
- Die Umwandlung mit einer Grafikeinheit (VAAPI, NVENC) ist nur als Aufruf geprüft, nicht auf
  echter Hardware. Bild-Untertitel einbrennen ebenso.
- Textuntertitel im Browser; Musik spielt nur, solange die App offen ist.
- Playlists, Favoriten, Mischungen; Metadaten für Musik aus dem Netz; Sicherung aus der App
  zurückspielen; Fernseher.

## Seit 0.0.2

- **Quellen:** `server/src/meta/`. Jede Quelle liefert dieselbe Form (`Candidate`, `Details`).
  `apply.rs` übernimmt Feld für Feld und lässt gesperrte Felder stehen. Bilder lädt nur der
  Server, nur von den Rechnern der Quellen, ohne Weiterleitungen, und legt sie unter
  `images` im Datenordner ab. Ein Bild neben der Mediendatei hat Vorrang.
- **Schlüssel:** in der Tabelle `settings` (`metadata`). `GET /settings/metadata` nennt nur, ob
  einer da ist. Der Schlüssel des Projekts für TheTVDB kommt beim Bauen über
  `COUCHOWL_TVDB_KEY` ins Programm.
- **Eigene Datei:** `couchowl.json` (`server/src/sidecar.rs`). Sie gilt beim Einlesen ganz und
  vor der NFO und trägt auch die Sperren. NFO werden nur dort entfernt, wo diese Datei liegt.
- **Musik:** `tracks` und `albums`; Angaben über `ffprobe`, ohne Angaben aus den Ordnern
  („Künstler/Album/Stück“).
- **Karten:** je eine für Datei, Extra oder Musikstück; eine Karte öffnet nie etwas anderes.
- **Aufgaben:** `scan`, `auto_match`, `files`, `segments`, `thumbs` unter `/tasks`; Stand im Arbeitsspeicher.
- **Sicherung:** `VACUUM INTO` nach `backups` im Datenordner, täglich und auf Knopfdruck, die
  letzten zehn bleiben.

## Seit 0.0.3

- **Umwandlung:** `server/src/transcode.rs` baut den Aufruf von `ffmpeg`, `routes/transcode.rs`
  schickt dessen Ausgabe direkt als Antwort (`/files/<id>/transcode`). Keine Zwischendateien;
  schließt der Player die Verbindung, endet `ffmpeg`. Spulen ist eine neue Anfrage mit
  `start=`. Für Browser MP4 in Stücken mit einer Tonspur, für die Apps Matroska mit allen
  Spuren. Welcher Weg nötig ist, entscheidet die App (`app/lib/core/transcode.dart`): im
  Browser nach dem, was der Browser auf `canPlayType` antwortet.
- **Plätze:** Neukodieren des Bildes ist begrenzt (`COUCHOWL_TRANSCODES`), Ton und Umpacken auf
  16 zugleich. Die Grafikeinheit prüft der Server beim Start mit einer Probe.
- **Bilder wählen:** `routes/pictures.rs`. Ein gewähltes Bild sperrt sein Feld und gilt dann vor
  dem Bild neben der Datei. Bilder der Titel tragen `no-cache`, damit ein neues sofort
  erscheint.
- **Cover der Staffeln:** Tabelle `season_art`, ausgeliefert unter
  `/titles/<id>/seasons/<n>/cover`. Drei Quellen: ein Bild neben den Dateien (im Staffelordner
  `folder`, `poster` oder `cover`; im Ordner der Serie `season01-poster`,
  `season-specials-poster`), das vom Abgleich geholte (nur für Staffeln, die es hier gibt) und
  das von Hand gewählte (`kind=season&season=<n>`). Vorrang wie beim Titel: gewählt, dann
  Ordner, dann geholt. Der Abruf bei TheTVDB (`/seasons/<id>/extended`) ist nach dessen
  Beschreibung gebaut und noch nicht gegen den Dienst gelaufen.
- **Aufräumen:** Nach jedem Einlesen löscht `images::sweep` abgelegte Bilder, auf die keine
  Zeile mehr verweist und die älter als eine Stunde sind.
- **Besetzung:** `GET /people?name=` nennt die Titel und Alben zu einem Namen. Bei Serien
  speichert der Abgleich mit TMDB (`aggregate_credits`), in wie vielen Folgen jemand mitspielt.
- **Cover aus dem Stück:** Alben ohne Bild im Ordner bekommen beim Einlesen das Bild aus ihrem
  ersten Stück (`albums.cover_dl`).

## Seit 0.0.4

- **Musik im Hintergrund:** `app/lib/core/music.dart` spielt über `just_audio`, Filme bleiben bei
  `media_kit`. `music_controls.dart` verbindet den Musik-Player mit `audio_service`
  (Benachrichtigung, Sperrbildschirm, Kontrollzentrum, Kopfhörertasten); das Cover lädt die App
  in den Zwischenspeicher, weil der Server es nur mit Anmeldung herausgibt. Unter Android fragt
  die App beim ersten Stück nach Benachrichtigungen und einmal nach der Akku-Ausnahme
  (Kanal `couchowl/system` in `MainActivity.kt`). iOS spielt mit `just_audio` kein OGG und
  kein Opus.
- **Protokoll der Umwandlung:** Je Umwandlung eine Zeile beim Beginn, beim Ende (Dauer,
  gelieferte Menge, wie `ffmpeg` endete) und bei jeder Ablehnung.
- **Puffer im Player:** 256 MB voraus, 64 MB zurück.

## Seit 0.0.5

- **Dunkelmodus Graphit:** Neutrales Grau statt Braun (`Skin.dark`), der Schein in der
  Akzentfarbe ist schwächer. OLED übernimmt die grauen Schriftfarben, Grund, Flächen und Schein
  bleiben dort, wie sie waren; ebenso die nach dem Plakat gefärbten Titelseiten.
- **Puffer nur in den Apps:** `core/player_tuning.dart` setzt die mpv-Einstellung fürs
  Zurückspulen nur in den Apps; im Browser gibt es sie nicht.

## Seit 0.0.6

- **Puffer:** je Gerät unter Wiedergabe 256 (Vorgabe), 512 oder 1024 MB
  (`AppSettings.bufferMb`).
- **Warten auf den Server:** je Gerät 1, 2 (Vorgabe), 5 oder 10 Minuten
  (`AppSettings.serverWaitMin`, in mpv `network-timeout`). Der Server antwortet bei einer
  Umwandlung erst mit dem ersten Stück und wartet darauf höchstens 10 Minuten.
- **Nach einem Aussetzer:** Der Player spielt erst weiter, wenn 30 Sekunden geladen sind
  oder der Puffer voll ist (mpv `cache-pause-wait`).
- **Player-Bedienung nach verbreitetem Vorbild:** Kapitel zurück/vor, Kapitelmarken auf der
  Leiste, Restzeit, „Endet um“. Ton, Untertitel und Einstellungen (Seitenverhältnis,
  Geschwindigkeit, Qualität, Wiederholen, Wiedergabeinformationen) klappen als Flächen unten
  rechts auf (`player_panels.dart`, `player_settings.dart`).
- **Weiterschauen bearbeiten:** `DELETE /continue/{titel}` setzt die Stellen der Dateien des
  Titels auf null; Gesehenes bleibt gesehen.
- **Bibliotheken und Anmeldeseite** sind Bereiche der Einstellungen wie die übrigen.

## Seit 0.0.7

- **Auslieferung in großen Stücken:** `ServeFile` schickt Dateien in Stücken zu 1 MB statt
  64 KB; das spart auf schwachen NAS Rechenzeit bei hohen Datenraten.
- **Lesepuffer im Player:** mpv liest übers Netz in Stücken zu 4 MB (`stream-buffer-size`).
  Die Einstellungen setzt die App, bevor sie die Datei öffnet.
- **Ladetempo:** Die Wiedergabeinformationen zeigen, wie schnell mpv gerade lädt
  (`cache-speed`) und welche Datenrate der Film im Schnitt braucht (`file-size` durch Länge).
- **Darsteller mit Lebensdaten und Biografie:** Der Abgleich mit TMDB merkt sich die Nummer
  jeder Person (`people.tmdb_id`). `GET /people?name=` liefert dann `info` mit Geburtstag,
  Todestag, Geburtsort und Biografie (in der eingestellten Sprache, sonst englisch), für 30 Tage
  in `person_info` vorgehalten. Ohne Abgleich, ohne Schlüssel oder wenn TMDB nicht antwortet,
  fehlt `info`; ein alter Stand gilt dann weiter. Die App zeigt „Keine Biografie vorhanden“, wenn
  es keine gibt.
- **Favoriten:** `PUT /titles/<id>/favorite` und `PUT /tracks/<id>/favorite` mit `{"on": true}`
  oder `false`, je Konto in `favorites`. Titel tragen `favorite` in jeder Übersicht; die
  Startseite zeigt die Reihe „Favoriten“, die Musik `GET /music/favorites` als Lieblingslieder.
- **Playlists:** `GET`/`POST /music/playlists`, `GET`/`PATCH`/`DELETE /music/playlists/<id>`,
  Stück anhängen mit `POST …/tracks` (`{"track_id": …}`), herausnehmen mit
  `DELETE …/tracks/<Stelle>` (ab 0). Fremde Listen gibt es für ein Konto nicht (404).
- **Liedtexte:** `GET /tracks/<id>/lyrics` liest zuerst eine `.lrc`-Datei gleichen Namens neben
  dem Stück, sonst die Tags der Datei. `synced` sagt, ob Zeitmarken drin sind; dann hebt die App
  die laufende Zeile hervor. Wiederholen kennt Aus, Alle und Ein Stück.
- **Wiedergabe-Karte:** Fassung, Ton und Untertitel lassen sich vor dem Abspielen wählen. Die Apps
  stellen die Spuren beim Öffnen um; der Browser bestellt Ton und eingebrannte Untertitel gleich
  beim Server.
- **Textuntertitel im Browser:** `GET /files/<id>/subtitles/<n>` liefert Untertitel `n` als WebVTT
  (`ffmpeg -map 0:s:n -f webvtt`), mit derselben Karte wie der Film. Die App lädt ihn je Datei und
  Spur einmal und zeigt ihn selbst passend zur Stelle, auch nach einem Sprung in einem
  umgewandelten Strom. `ffmpeg` liest dafür die ganze Datei; bei großen Filmen dauert das erste
  Laden.
- **Bildschirmsperre** im Player: Gesperrt nimmt das Bild keine Eingaben an, bis das Schloss
  wieder geöffnet wird.
- **Messwerte:** Die Wiedergabeinformationen zeigen, womit das Bild entpackt wird (`hwdec-current`:
  Grafikchip oder Prozessor) und wie viele Bilder verworfen wurden (`frame-drop-count` plus
  `decoder-frame-drop-count`).
- **Hinweis ohne Grafikeinheit:** `GET /system` meldet `transcode_hardware`. Wandelt der Server
  ohne Grafikeinheit um, sagen die Wiedergabe-Einstellungen das.
- **Sicherung zurückspielen:** `POST /backups/<name>/restore` sichert erst den jetzigen Stand, legt
  die Sicherung als `server.db.restore` bereit und beendet den Server. Docker startet ihn neu
  (`restart: unless-stopped`); beim Start tritt die Sicherung an die Stelle von `server.db`, das alte
  WAL-Protokoll fällt weg. Anmeldungen seit der Sicherung gelten danach nicht mehr.

## Seit 0.0.8

- **Grafikchip nach dem Hintergrund:** iOS nimmt einer App im Hintergrund den Hardware-Decoder.
  Entpackte vorher der Grafikchip, baut der Player beim Zurückkommen den Decoder neu auf
  (`hwdec` auf „no“ und zurück); meldet mpv danach noch immer keinen, öffnet er die Datei an
  derselben Stelle neu.
- **Puffer auf dem Gerät:** Neben 256 bis 2048 MB im Arbeitsspeicher gibt es 4, 8 und 16 GB auf
  dem Gerät (`cache-on-disk`, Ordner `puffer` im Zwischenspeicher der App,
  `demuxer-cache-unlink-files=immediate`). Vorher fragt die App den freien Platz ab (Kanal
  `couchowl/storage`, Android `StatFs`, iOS `volumeAvailableCapacityForImportantUsage`);
  2 GB bleiben frei. Unter 1 GB nutzbar oder ohne Antwort puffert der Player mit 2048 MB im
  Arbeitsspeicher. Vorgabe: aus.
- **Filmseite:** Die Übersicht zeigt die volle Handlung und die Besetzung als Raster in höchstens
  zwei Zeilen; „Alle … anzeigen“ führt in den Reiter „Besetzung“. „Kapitel“ und „Extras“
  erscheinen nur, wenn es welche gibt.
- **Serienseite:** Eine Pille (Folgen, Übersicht, Besetzung, Extras) springt zu den Abschnitten;
  „Extras“ zeigt bei den Staffeln die Extras. Unter den Folgen steht „Über die Serie“ mit
  voller Handlung und Besetzung (iPad und Browser als Raster, das „Alle … anzeigen“ aufklappt;
  Handy als Reihe). Der Knopf heißt „Staffel 1 · Folge 1 weiterschauen“, neben „Staffeln“
  steht der Name der gewählten Staffel.

## Seit 0.0.9

- **Neustart nach dem Hintergrund:** Der Neuaufbau des Decoders aus 0.0.8 half auf dem iPad
  nicht; iOS nimmt auch die Bildausgabe. Meldet mpv nach der Rückkehr keinen Decoder mehr
  (`hwdec-current` leer oder unbekannt, nicht „no“), ersetzt sich die Player-Seite durch einen
  neuen Player an derselben Stelle, mit denselben Spuren.
- **Folgenbeschreibung:** Ein Tipp auf Name oder Text einer Folge öffnet ein Fenster (Handy: Blatt
  von unten) mit Bild, Beschreibung und den Knöpfen Abspielen/Fortsetzen, Von vorn und Gesehen.
  Das Bild spielt weiter sofort ab. `PUT /titles/<id>/seen` nimmt dafür `file` an: nur diese Datei.
- **Kopfzeile der Startseite:** Passt das Suchfeld nicht neben die Reiter (gemessen, nicht nach
  Gerät), wird es zum Knopf mit Lupe.
- **Weiterschauen:** „Staffel 1 · Folge 2“ statt „S1 · F2“.
- **Jugendschutz:** je Konto höchste Freigabe (`max_age`, `null` ohne Grenze), „ohne Freigabe
  ausblenden“ und gesperrte Bibliotheken. Eine Bedingung aus `access.rs` (`sees_title`,
  `sees_library`) hängt an allen Abfragen: Listen, Suche, Weiterschauen, Personen, Bilder,
  Karten zum Abspielen. Gesperrtes antwortet wie Nicht-Vorhandenes (404). Verwalter sehen alles.
- **Intro und Abspann:** Aufgabe `segments` (nachts zur eingestellten Stunde, Ortszeit über
  `TZ`). Erst Kapitel mit passendem Namen, dann bei Serien Chromaprint-Fingerabdrücke
  benachbarter Folgen (ffmpeg `-f chromaprint`): erste 10 Minuten bzw. letzte 5 Minuten,
  längste gemeinsame Stelle, Stille zählt nicht. Ergebnis in `segments`, geprüfte Dateien in
  `segment_checks` (neu geprüft, wenn sich `mtime` ändert).
- **Countdown:** Karte „Nächste Folge“ ab dem erkannten Abspann, sonst so, dass der Countdown
  mit der Folge endet. „Abbrechen“: Die Folge läuft zu Ende, dann schließt der Player.
- **Empfehlungen:** `GET /recommendations` rechnet nur aus der eigenen Sammlung: ähnlich dem
  zuletzt Geschauten (Menschen doppelt, Genres einfach), „Mehr mit …“, „Lange nicht geschaut“
  (21 Tage) und „Als Nächstes“.
- **Downloads:** Paket background_downloader (iOS Hintergrund-URLSession, Android WorkManager).
  Geladen wird über einen signierten Link (`POST /files/<id>/download-link`, HMAC-SHA256,
  7 Tage, Schlüssel `download_secret` in `settings`); jeder Abruf prüft Konto und Rechte neu.
  Ohne Server spielt die App die Datei vom Gerät und trägt den Stand später nach.
  Recht `can_download`; wer abspielen darf, bekommt die Datei technisch aber auch so.
- **Eigene Bilder:** Kontobild (512 × 512), Hintergrund der Startseite je Konto und der
  Anmeldeseite (längste Kante 2560) liegen im Konfig-Ordner unter `own/`, nicht in der
  Sicherung der Datenbank.
- **Lautstärke angleichen:** ReplayGain aus den Tags (`track_gain`, `album_gain`); die Migration
  setzt `mtime` der Stücke auf 0, damit das nächste Einlesen sie neu liest. just_audio kann nur
  leiser machen.

## Seit 0.1.0

- **Image auf Debian 13 (trixie):** Bau, ffmpeg und Laufzeit (`distroless/cc-debian13`); damit
  ffmpeg 7.1 statt 5.1. Rust 1.101.0, Flutter 3.50.4, Actions und Pakete auf aktuellem Stand
  (u. a. reqwest 0.13 mit rustls/aws-lc und den Zertifikaten des Systems, argon2 0.6; alte
  Passwort-Hashes gelten weiter, ein Test prüft das).
- **Verkleinerte Bilder (`thumbs.rs`):** Plakat, Hintergrund, Folgenbild und Staffel-Cover mit
  `?w=` in den Stufen 300, 500, 800, 1280, 1920. Die Fassung liegt unter
  `<Daten>/thumbs/<Art>/<Nummer>-<Breite>-<Kennung>.jpg`; die Kennung kommt aus Pfad, Zeit und
  Größe des Originals, ein neues Original ergibt neue Dateien, die alten fallen weg. Höchstens
  zwei Bilder gleichzeitig. Aufgabe „Plakate verkleinern“ (`thumbs`) nach jedem Einlesen: alle
  Plakate in 300 und 500, danach Aufräumen verschwundener Titel, Folgen und Staffeln. Die App
  fragt die kleinste Stufe an, die ihre Fläche füllt (längere Seite × Bildschirmschärfe).
- **304 ist kein Fehler:** Bilder, Plakatwand und eigene Bilder antworteten auf die Nachfrage
  des Browsers (`If-None-Match`/`If-Modified-Since`) mit 404 statt 304; deshalb fehlten Cover.
- **Titelliste:** Größtes Bild je Titel steht in `titles.video_width/video_height` (beim
  Einlesen gesetzt, Migration 0015). „Gesehen“ zählt Folgen je Titel in einem Durchgang;
  Index `files(title_id, episode_id)` ersetzt `files(title_id)`. Mit 2500 Filmen und 1300
  Serien gemessen: rund 80 statt 120 ms. Die Startseite lädt nach Titelseite, Player und
  Merkliste nur den Titel und „Weiterschauen“ neu.
- **Milchglas:** getönte Scheibe (85 %) ohne Weichzeichner, überall.
- **OLED:** eigener Wert für den Farbschein (`glow_strength_oled`), von Haus aus 0.
- **Startseite:** Weiterschauen und „Als Nächstes“ als Bildkachel 320 × 180, Plakatreihen
  180 × 270 (Handy unverändert). In der Player-Leiste hält der Knopf „nächste Folge“ höchstens
  280 px; die Knöpfe stehen wieder rechtsbündig.
- **Downloads:** iOS reicht `handleEventsForBackgroundURLSession` an das Download-Paket weiter
  (nötig beim Aufbau mit Szenen). Pausierte Downloads laufen beim Start und bei der Rückkehr
  weiter, ein Tipp setzt fort; ein Wächter hält einen Download ohne Fortschritt nach 30 s an
  und setzt ihn fort (nur bei offener App).
- **Musik und Filme:** Beginnt ein Film, endet die Musik ganz (`MusicPlayer.end`), und
  `MusicControls` steuert den Film (`VideoRemote`): Spielen, Pause, Springen, ±10 s. Das X der
  Benachrichtigung, das X an der Musikleiste und „Musik beenden“ in „Jetzt läuft“ beenden die
  Musik.

## Seit 0.1.1

- **Erkennung (`scan.rs`):** Filmordner ohne Video werden bis zu drei Ebenen tief durchsucht
  (Sammlungen); DVD- und Blu-ray-Ordner (`VIDEO_TS`, `BDMV`) bleiben außen vor. Mehrere Videos
  in einem Ordner sind Fassungen, wenn alle mit dem Ordnernamen beginnen, sonst eigene Filme;
  Teile (`cd1`, `part2` …) bleiben ein Titel. Alles Übergangene steht mit Grund in
  `libraries.skipped` (Migration 0016, höchstens 10 000) und unter `GET /libraries/{id}/skipped`.
- **Automatischer Abgleich (`meta/auto.rs`):** Aufgabe `auto_match`, startet nach jedem
  Einlesen und nimmt in weiteren Runden mit, was währenddessen dazukommt. Einstellungen je
  Bibliothek in `libraries.auto_match` (JSON, Migration 0017). Mit Nummer aus der NFO ohne
  Suche; sonst TMDB, bei Serien danach TheTVDB. Punkte: Titel gleich 40 / ähnlich 20, Jahr 25
  / ±1 10, Originaltitel 15, Laufzeit ±5 Min. bzw. gleiche Zahl der Staffeln 10. Übernommen
  wird nur über dem Mindestwert und mit Vorsprung vor dem zweiten Treffer, und nur in leere
  Felder (`only_empty`); gesperrte Felder, `matched_at` und `auto_never` schützen. Sonst ein
  Eintrag in `auto_review` (Grund `close`, `no_year`, `below_min`, `none`). Von Hand gestartet,
  prüft die Aufgabe auch die Prüfliste neu.
- **Logos:** `titles.logo` (Datei `logo`/`clearlogo` neben dem Titel) und `titles.logo_dl`;
  TMDB `images.logos` (SVG als PNG), TheTVDB ClearLogo (Art 23/25). Ausgeliefert unverkleinert
  (`/titles/{id}/logo`), weil die JPG-Fassungen keine Durchsicht kennen. Entfernen sperrt das
  Feld; dann gilt auch die Datei neben dem Titel nicht.
- **Musik (`music.rs`):** Sampler-Kennzeichen (`compilation`/`TCMP`) und Ordner, deren Alben
  meist „Künstler - Album (Jahr)“ heißen (Sammelordner), ergeben „Verschiedene Interpreten“.
  Stücke ohne Albumkünstler im selben Ordner mit gleichem Albumnamen werden ein Album
  (`tracks.own_album_artist`, Migration 0018, die alle Stücke einmal neu lesen lässt).
- **Für dich gemischt (`routes/mixes.rs`):** `track_plays` je Konto (die App meldet ein Stück ab
  30 s oder der Hälfte). Mischungen Genre, oft gehört (90 Tage), lange nicht gehört (seit 60
  Tagen), noch nie gehört; je höchstens 50 Stücke, ab 10 angeboten, Reihenfolge je Tag.
- **Bild-Ablage der App (`image_store.dart`):** Dateien im Cache-Ordner der App bzw. Cache
  Storage im Browser, Verzeichnis mit Größe, letzter Nutzung, ETag und Last-Modified.
  Angezeigt wird sofort; im Hintergrund fragt die App mit `If-None-Match`/`If-Modified-Since`
  nach. Grenze 0/256/512/1024/2048 MB, Vorgabe 512. Im Arbeitsspeicher höchstens 2000 Bilder
  oder 200 MB. Die Bibliothek baut Kacheln 800 Punkte unterhalb des Bildschirms vorab.
- **Sprachen:** Die App nimmt jede Datei `app_<code>.arb` als Sprache; die Server-Liste
  `meta::LANGUAGES` ordnet Kürzel, TMDB- und TheTVDB-Sprache zu.

## Seit 0.1.3

- **Sortiertitel:** `titles.sort_title` (Migration 0019), aus `<sorttitle>` der NFO, in
  `couchowl.json` und von Hand (Feld `sort_title`, sperrbar). `/titles` sortiert nach
  `COALESCE(sort_title, title)`, die App ebenso.
- **Cover je Bibliothek:** `libraries.show_poster` (Migration 0019, Vorgabe an),
  `PUT /libraries/{id}`; die Titelseite bekommt `show_poster`. Das Cover ist so hoch wie der
  Kasten daneben (`PosterBeside`, misst bis zu sechsmal nach, höchstens halbe Breite).
- **Ordner:** `TitleDetail.folder` nur für Admins, ab dem Medienordner; bei losen Filmen der
  Ordner um die Datei.
- **Aufgaben:** `enrich` entfällt; der automatische Abgleich übernimmt Titel mit Nummer.

## Seit 0.1.4

- **Trailer (`routes/trailers.rs`):** `settings` `trailers` = `{youtube, local}`, beides von Haus
  aus aus, `GET/PUT /settings/trailers` (nur Admin). Die Titelseite bekommt `youtube_trailers`
  und `local_trailers`. Die App nimmt zuerst einen lokalen Trailer (Extra der Art `trailer`),
  sonst `trailer`: YouTube-Adressen laufen im eigenen Fenster (`trailer_sheet.dart`), erst auf
  Tipp geladen; Apps über `webview_flutter` mit der IFrame-API, Browser über ein iframe
  (`youtube_frame_*.dart`, CSP `frame-src https://www.youtube-nocookie.com`). Fehler 101, 150,
  152 und 153 heißen „Einbetten gesperrt“ (TR-3). Andere Adressen öffnen sich wie bisher
  außerhalb der App. Ohne erlaubten Trailer fehlt der Knopf.
- **Untertitel als Dateien (`subs.rs`):** bei jeder Anfrage neu gelesen, sortiert nach Pfad.
  Neben dem Video zählen Dateien, deren Name wie das Video beginnt; in `Subs`/`Subtitles`/
  `Untertitel` alles, wenn nur ein Video im Ordner liegt, sonst nur passende Namen, dazu
  `Subs/<Folge>/`. Sprache aus dem Namen (`de`, `ger`, `german` …) oder je `id:`-Zeile der
  `.idx` (eine Spur je Sprache), `forced` und `sdh`/`cc`/`hi` aus dem Namen. Sie hängen als
  `external: true` hinter den Spuren der Datei in `media.subtitles`. Text: WebVTT über
  `/files/<id>/subtitles/<n>`, die App legt ihn selbst über das Bild. VobSub nur in den Apps:
  `/files/<id>/subtitles/<n>/sub.idx` (nur die gewählte Spur) und `…/sub.sub`; mpv holt die
  `.sub` selbst, die Karte steht deshalb als `?ticket=` in der Adresse. Bei umgewandeltem
  Strom verschiebt `sub-delay` die Datei um den Startpunkt. Heruntergeladene Filme haben sie
  offline nicht.
- **Logo statt Titelschrift:** Einstellung je Konto `title_logo` (wandert mit), Vorgabe an.
- **Bibliotheken:** `POST /libraries` nimmt `show_poster` und `auto_match` gleich mit,
  `GET /auto-match/defaults` liefert die Vorgaben. `multi_file` zählt Filme mit mehreren
  Dateien, `GET /libraries/{id}/multi-file` listet sie.
- **Abgleich prüfen:** „Nichts gefunden“ enthält auch Titel ohne Beschreibung, die der
  automatische Abgleich nie versucht hat (`reason` `untried`); `open` nennt alle offenen
  Titel für „Der Reihe nach abgleichen“. „Abgleich & Schlösser“ heißt „Metadaten-Dateien“.
- **Über:** Aufbau wie bei den anderen Programmen von RetroPeter (Zweckbestimmung,
  Datenschutz, Impressum), `about_panel.dart`.

## Seit 0.1.5

- **Einlesen nacheinander:** `AppState.scans` (Mutex) in `library::run`; immer nur eine
  Bibliothek liest ein. Wartende zeigen `scan.waiting` („wartet“), bis sie dran sind.
- **Wartezeit der Datenbank:** `busy_timeout` 30 s statt 5 s, damit Abgleich und Weiterschauen
  während einer großen Schreibrunde warten statt mit „database is locked“ abzubrechen.

## Seit 0.2.0

- **Einlesen als eigene Aufgabe:** Das Einlesen läuft als eigene Aufgabe; `AppState.scanning`
  nennt die einlesende Bibliothek. Löschen bricht ihr Einlesen ab (`library::stop`), Wartende
  bekommen `waiting_for` mit ihrem Namen. Beginn und Ende stehen im Docker-Protokoll
  („Einlesen beginnt/fertig/abgebrochen: „Name““).
  - Der Ordner `Extras` ist Zusatzmaterial (wie bei anderen Anbietern), bei Filmen und Serien; vorher
    galt er bei Serien als Staffel 0. Staffel 0 bleibt `Specials`, `Season 0` oder `S00E..`.
  - Neue Quellen (`meta::fanart`, `meta::musicbrainz`, `meta::audiodb`, `meta::lrclib`,
    Migration 0020). fanart.tv braucht einen Schlüssel (`api_key` in der Adresse), kennt Filme
    unter der TMDB- und Serien unter der TheTVDB-Nummer; es erscheint in der Bildauswahl und
    füllt beim Abgleich ein fehlendes Logo (`meta::fill_logo`). MusicBrainz, TheAudioDB (ohne
    eigenen Schlüssel der freie `123`) und LRCLIB sind Schalter, Vorgabe an.
  - MusicBrainz: höchstens eine Anfrage je Sekunde für den ganzen Server
    (`AppState.musicbrainz_gate`), Kennung mit Kontakt (`meta::USER_AGENT`). Cover kommen aus
    dem Cover Art Archive (`front-250`/`front-1200`); dessen Weiterleitung zu archive.org folgt
    `images::fetch` selbst, nur zu `*.archive.org` über https.
  - Angaben aus dem Netz stehen in eigenen Spalten (`albums.name_web`, `artist_web`,
    `year_web`, `cover_web`, `genre`, `label`; `tracks.title_web`) und gehen beim Anzeigen vor.
    Das Einlesen ordnet weiter nach den Tags; `title_web` überlebt ein neues Einlesen. Die
    MusicBrainz-Nummern aus den Tags (Picard) landen in `albums.mbid`/`artist_mbid`.
  - Punkte für Alben (`meta::album::score`): Album 40, Künstler 30, Jahr 15, Zahl der Stücke 15;
    Picard-Nummer = 100. Der automatische Abgleich (nach den Titeln in derselben Aufgabe)
    übernimmt nur sichere Treffer (≥ 80, 15 Vorsprung) und nur in leere Felder (Cover, Jahr,
    Genre, Label, Künstler); unsichere bekommen `auto_tried` und warten auf den Abgleich von
    Hand. Ein Start der Aufgabe von Hand setzt `auto_tried` zurück.
  - Künstler in `artists`, unter dem Namen, den die App zeigt: Foto und Biografie von
    TheAudioDB (über die MusicBrainz-Nummer, sonst nur bei gleichem Namen), Hintergrund und
    fehlendes Logo/Foto von fanart.tv. `GET /music/artist?name=`, Bilder unter
    `/music/artist/image?name=&kind=photo|backdrop|logo`; ohne sichtbares Album 404.
  - Songtext: `.lrc` daneben, sonst Tags, sonst LRCLIB (`/get` mit Album und Länge, dann
    `/search`); die Antwort nennt die Quelle. Der Aufruf prüft jetzt auch die gesperrten
    Bibliotheken des Kontos.
  - App: Albumseite mit „Album abgleichen“ (Verwalter) und antippbarem Künstler,
    Künstlerseite (`artist_page.dart`), Songtext mit Herkunft, Mitrollen und Springen; im
    Querformat öffnen Songtext und „Als Nächstes“ einen Bereich neben Cover und Bedienung.
    Tote Klasse `BlankRow` entfernt. Ausgegraute Platzhalter (SyncPlay, Fernseher, AirPlay,
    „Übertragen“) sind ausgeblendet, bis es die Funktionen gibt.
  - Bilder in den Medienordnern (`media_images.rs`, Einstellung `media_images`, Aufgabe
    `media_images`): Je Feld zählt das Bild, das die App zeigt (von Hand gewählt, sonst neben
    der Datei, sonst geladen). Es kommt unter den eigenen Namen (liegt es schon neben der
    Datei, wird es umbenannt, sonst aus dem Datenordner kopiert), andere Namen derselben Art
    fallen weg; die Datenbank zeigt danach auf die neue Datei. Staffel-Cover stehen im Ordner
    der Serie, die im Staffelordner fallen weg. Album-Cover nur, wo ein Album allein in seinem
    Ordner liegt; Künstlerbilder nur im gemeinsamen Ordner der Alben, wenn er wie der
    Künstler heißt. Nach jedem Abgleich, jeder Bildwahl und jedem entfernten Logo läuft
    dasselbe für diesen Titel bzw. dieses Album (`media_images::sync`). Die Vorschau zählt die
    Schritte, ohne etwas anzufassen.
  - Bibliothek aufräumen (`cleanup.rs`, `GET/POST /maintenance/cleanup`): Die Liste entsteht
    frisch von der Platte, die App schickt nur Arten. Bilder gelten als ungenutzt, wenn die
    Datenbank sie nicht kennt (Plakat, Hintergrund, Logo, Staffel, Folge, Album). `@eaDir`,
    `#recycle` und versteckte Ordner bleiben unberührt. Löschen verlangt `confirm: "LÖSCHEN"`.
  - Suche ohne Satzzeichen und ohne Groß/Klein, auch bei Umlauten: Die Datenbank liefert mit
    einem groben LIKE-Muster Kandidaten (Wörter durch `%` getrennt, Zeichen außerhalb von
    ASCII als `_`), `search::fold` vergleicht danach genau („Hör mal wer da hämmert“ findet
    „Hör mal, wer da Hämmert“).
  - Ordner mit ISO-Abbildern (und bei Serien jede `.iso`) stehen unter „Nicht eingelesen“ mit
    dem Grund `iso`; abgespielt werden sie nicht.
  - Bildauswahl: Fenster bis 1400 × 1200, die Knöpfe „Übernehmen“ stehen fest unten, die
    Quellenzeile rutscht unter die Filter, wenn der Platz nicht reicht.

## Seit 0.2.1

- **Suche nachsichtiger** (`meta::auto`, `meta::search_wide`): Findet TMDB oder TheTVDB mit
  Titel und Jahr nichts, folgen weitere Versuche: ohne Jahr, dann `variants` (Satzzeichen als
  Leerzeichen, bei der Suche von Hand die Teile um „ - “ einzeln, dann ohne das letzte Wort
  bis zwei Wörter bleiben; höchstens sechs). OMDb bekommt nur die erste Anfrage.
- **Vergleich der Titel** (`title_points`): 40 Punkte auch, wenn nur Leerzeichen und
  Satzzeichen anders sitzen; 20 auch bei einem Tippfehler (`near`: ein Zeichen ab 5, zwei ab
  10 Zeichen, Ziffern müssen gleich sein).
- **Jahr:** `split_year` schneidet „(JJJJ)“ am Ende ab, beim Einlesen der NFO, vor jeder Suche
  und im getippten Suchtext. Die App schickt das Jahr als `year` mit; ein getipptes geht vor.
  Eine Zahl ohne Klammern bleibt Titel.
- **Name vor dem Titel:** Bringt „Name - Titel“ im Ganzen nichts Sicheres, sucht der
  automatische Abgleich den Teil nach dem Strich. Er gilt nur, wenn der Teil davor der Name
  des Sammelordners ist oder eine Person des Treffers (`named`); sonst steht der Titel mit dem
  Grund `part` in „Abgleich prüfen“.
- **OMDb:** Die Antwort `{"Response":"False","Error":…}` entscheidet über den Fehler, nicht
  der Status: „limit“ im Text ist das Tageslimit (`rate_limited`), „api key“ der falsche
  Schlüssel. Der automatische Abgleich fragt OMDb nur noch für den Treffer, den er übernimmt
  (`meta::plain` und `meta::complete`), und zählt in `no_ratings`, wo die Antwort ausblieb.
- **Aufgabe `ratings`** (`meta::ratings`, Migration 0021 `titles.ratings_at`): holt für alle
  Titel mit Nummer die Werte von TMDB und OMDb, Titel ohne IMDb-Wert zuerst. Ein gesperrtes
  Feld „Bewertungen“ bleibt; liegt eine `couchowl.json` neben dem Titel, wird sie
  mitgeschrieben. Am Tageslimit endet der Lauf mit `omdb_limit`; die Runde bleibt offen
  (`settings.ratings_round`) und läuft um 4 Uhr Ortszeit weiter, bis alle Titel durch sind.
- **Bildauswahl im Abgleich:** `GET /titles/{id}/images` nimmt `tmdb_id` und `tvdb_id` des
  gewählten Treffers; dann zählen nur diese, nicht die gespeicherten Nummern.
- **Aufgeräumt:** `system::set_setting` für alle Einträge in `settings`, `transcode::file_of`
  für die Prüfung der Karte samt Datei, `MatchFrame` und `MatchSearchField` für die beiden
  Abgleich-Fenster der App.

## Seit 0.2.2

- **Ordner und Dateien umbenennen** (`rename/`, Routen `/rename…`, Aufgabe `rename`): nur
  abgeglichene Titel (`matched_at`). `plan.rs` sieht die Ordner an und sammelt je Titel die
  Schritte (`dir`, `file`, `mkdir`), ohne etwas zu ändern; `run.rs` führt sie aus, je Titel
  ganz oder gar nicht, und zieht danach die Pfade der Datenbank nach (`titles.folder`,
  `poster`/`backdrop`/`logo`, `files.path`, `extras.path`, `episodes.thumb`,
  `season_art.local`). Die Zeilen bleiben dieselben, also auch Gesehen-Stand, Fortsetzen und
  die Nummern der Dateien (Downloads).
- **Namen** (`names.rs`): Film `Titel (Jahr)`, Fassungen und Teile behalten ihren Zusatz
  („ - 4K“, „ cd1“). Serie `Serie (2005 - 2019)`, läuft sie noch `(2005 - )`, im selben Jahr
  beendet `(2019)`; Folgen `S01E02 - Folgentitel`, ohne Titel `S01E02`, Doppelfolgen
  `S01E01E02`; Staffelordner `Staffel 01`, Specials `Staffel 00`. `clean`: „:“ wird „ - “,
  `? < > " / \ | *` und Punkte oder Leerzeichen am Ende fallen weg; kein Name über 180 Bytes.
- **Was mitzieht:** Dateien, die CouchOwl nutzt und deren Name mit dem des Videos beginnt
  (Untertitel, NFO, Bilder wie `-thumb`), Untertitel im Ordner `Subs` samt Ordnern je Folge,
  ein einzelner `…-trailer` neben dem Film und Trailer im Ordner `Trailer`, die wie der alte
  Ordner heißen. Feste Namen (`poster.jpg`, `couchowl.json`, `movie.nfo`, `season01-poster`)
  bleiben. Filme ohne eigenen Ordner bekommen einen; ihre Begleitdateien heißen darin so, wie
  das Einlesen sie in einem Ordner sucht (`Name-poster.jpg` wird `poster.jpg`). Folgen ohne
  Staffelordner ziehen in ihren.
- **Übersprungen** wird mit Grund: gleicher Name (Ziel belegt oder zwei Titel hießen gleich;
  verglichen ohne Groß- und Kleinschreibung), läuft gerade (Stand in den letzten zwei Minuten
  gespeichert), Jahr fehlt, Ende der Serie unbekannt, Platte und Datenbank passen nicht
  zusammen, Name begänne mit `.`, `@` oder `#`.
- **Ende einer Serie** (Migration 0022: `titles.ended`, `end_year`, `end_checked`): kommt beim
  Abgleich von TMDB (`status`, `last_air_date`) oder TheTVDB (`status.name`, `lastAired`).
  Fehlt es, fragt die Vorschau die Quelle einmal je Serie; „läuft noch“ gilt 30 Tage.
- **Protokoll** (`rename_runs`, `rename_steps`): Jeder Schritt steht vor der Ausführung mit
  `done = 0` in der Datenbank und wird erst mit den neuen Pfaden bestätigt. Nach einem Absturz
  nimmt `recover` unbestätigte Schritte auf der Platte zurück (beim Start des Servers und vor
  jedem Lauf). Zurücknehmen geht Titel für Titel rückwärts; was sich seitdem geändert hat,
  bleibt und wird gemeldet. Die letzten zehn Läufe bleiben.
- **Sperre:** Während des Laufs liest keine Bibliothek ein (`state.scans`). Überschrieben wird
  nie: Ein belegtes Ziel ist ein Fehler, der Titel bleibt, wie er war.
- **Einlesen:** `parse_name` versteht „Serie (2005 - 2019)“ und „Serie (2005 - )“. Ein Ordner
  ohne Jahr, in dem Filmordner mit Jahr liegen, ist eine Sammlung, auch wenn daneben lose
  Filme liegen; bisher wurde so ein Ordner ein einziger Film und die Filmordner fehlten.
- **Puffer des Players** (`player_tuning_native.dart`): Dateien auf dem Gerät puffern fest
  256 MB im Arbeitsspeicher. Beim Streamen auf iPhone und iPad gilt höchstens ein Viertel
  dessen, was iOS der App noch zugesteht (`os_proc_available_memory`, mindestens 64 MB). Die
  Stufe 2048 MB gibt es nicht mehr; wer sie gespeichert hatte, landet bei 256 MB.

## Seit 0.2.6

- **MusicBrainz ohne Dauersperre** (`meta/musicbrainz.rs`, `meta/album_auto.rs`): 1,5 s
  Abstand zwischen zwei Anfragen statt 1,1 s. Eine Absage (503) wiederholt der Server nicht
  mehr sofort; die Musik-Runde wartet 1, 2, 4, 8, dann 15 Minuten und versucht dasselbe Album
  erneut, erst nach der letzten Stufe hört sie auf. Währenddessen meldet die Aufgabe
  `waiting` (bis wann) und `waiting_for` (Quelle). Einzelheiten holt die Runde wie bisher
  nur für sichere Treffer.
- **Stand der Aufgaben nach einem Neustart** (`tasks::restore`, `tasklog::last_ends`): Beim
  Start liest der Server je Aufgabe den letzten Eintrag über ihr Ende aus dem Protokoll.
  Pausierte Bewertungen heißen dort `task_paused`, von Hand beendete `task_cancelled`.
- **Aufgaben abbrechen** (`POST /tasks/{name}/cancel`, `tasks::stopping`): Die Schleifen
  fragen zwischen zwei Schritten nach und enden mit `cancelled`. Erledigtes bleibt, der
  nächste Lauf macht dort weiter. „Ordner umbenennen“ und „Bilder in die Medienordner
  schreiben“ lassen sich nicht abbrechen (`NO_CANCEL`), weil sie Dateien und Datenbank in
  einem Zug ändern; das Einlesen hört erst nach der gerade laufenden Bibliothek auf.
- **Intro-Erkennung schneller** (`segments.rs`): Das Intro wird in den ersten 5 statt 10
  Minuten gesucht, zwei Folgen werden gleichzeitig gelesen, eine Datei, an der ffmpeg länger
  als 2 Minuten hängt, wird übergangen und steht im Protokoll (`file_too_slow`). Den Ton liest
  sie nur von neuen oder geänderten Folgen und deren direkten Nachbarn. Der Fortschritt zählt
  schon geprüfte Staffeln als erledigt und nennt die aktuelle (`current`).
- **Laufende Aufgaben mit Ring** (App, `task_list.dart`, Entwurf LA-1 bis LA-3): Ring wie beim
  Herunterladen in fünf Zuständen (läuft, pausiert, fertig, abgebrochen, nie gelaufen),
  darüber Schilder mit der Anzahl. Laufende und pausierte Aufgaben zeigen „Abbrechen“ und ein
  Schild statt „Starten“. Unbekannte Aufgaben (neuerer Server) erscheinen mit ihrer Kennung.

## Seit 0.2.5

- **OMDb nur noch für Bewertungen von Hand und über „Bewertungen aktualisieren“**
  (`meta/auto.rs`, `meta/refresh.rs`): Der automatische Abgleich und „Alles neu laden“
  holen keine Bewertungen mehr bei OMDb, nur noch das Logo (`meta::fill_logo`). Das schont
  deren Tageslimit; die Aufgabe „Bewertungen aktualisieren“ fragt ohnehin jeden Titel ohne
  IMDb-Wert zuerst. Der Schalter „OMDb“ in den Abgleich-Einstellungen ist weg, ebenso der
  Zähler „ohne Bewertungen“.
- **„Limit erreicht“ mit Quelle** (`MetaError::RateLimited(quelle)`, `task_code`): Bricht
  eine Aufgabe am Limit ab, lautet ihr Code `rate_limited:<quelle>`; die App nennt die Quelle.
- **Musik-Runde bei ausgelasteter Quelle** (`meta/album_auto.rs`): Weist MusicBrainz ab,
  bleibt das Album für diesmal aus (nicht als versucht gemerkt), nach 10 s geht es weiter.
  Erst nach 5 Absagen am Stück hört die Runde auf.
- **Eigene Bilder der Ablage lösen kein Schloss aus** (`meta/apply.rs`,
  `media_images::own_copy`): Ist „Bilder in den Medienordnern speichern“ an und heißt das
  Ordnerbild wie die Ablage es schreibt (`poster`, `fanart`, `logo`), gilt es beim Abgleich
  von Hand und bei „Passt“ als vergessen: Das neue Bild gewinnt ohne Schloss, die Ablage
  schreibt es danach in den Ordner. Fremde Dateien (etwa `folder.jpg`) schließen das Schloss
  wie bisher. Staffel-Cover bleiben wie in 0.2.4.
- **„Bibliothek aufräumen“ als Aufgabe** (`cleanup::run`, Aufgabe `cleanup`): Das Löschen
  läuft im Hintergrund; die Seite zeigt einen Kreis mit Prozent und holt danach das Ergebnis
  (`/maintenance/cleanup/result`). Jeder Fehlschlag nennt seinen Grund (keine Berechtigung,
  nur lesbar eingehängt, schon weg, anderer Fehler). Die Aufgabe startet nur über ihre Seite.
- **Protokoll unter „Laufende Aufgaben“** (`tasklog.rs`, Tabelle `task_log`, Route
  `/tasks/log`): Start, Ende und Abbruch jeder Aufgabe sowie Dateien, die sich nicht löschen
  ließen (je Lauf höchstens 500). Es bleiben die letzten 5.000 Einträge.
- **Alben als faules Raster mit A–Z-Leiste** (App, `AlbumSliverGrid`, `albumGrid`): Der
  Reiter „Alben“ baut nur die sichtbaren Kacheln, sortiert nach Künstler (Umlaute beim
  Grundbuchstaben, Zeichen unter „#“). Die Buchstabenleiste rechts springt wie bei Filmen
  und Serien zum ersten Künstler des Buchstabens.

## Seit 0.2.4

- **Bilder aus dem Abgleich sind zu sehen** (`meta/apply.rs`): Ein Bild im Ordner hat beim
  Anzeigen Vorrang vor einem geladenen, außer das Feld ist gesperrt. Der Abgleich von Hand
  und „Passt“ luden neue Bilder zwar, zeigten aber weiter die aus dem Ordner. Jetzt gilt
  ein so übernommenes Bild als gewählt wie nach „Bilder auswählen“: Liegt im Ordner ein
  eigenes, geht das Schloss des Felds zu. Bei Staffel-Covern ebenso (`season_art.picked`).
- **„Passt“** (`Settings::confirmed`): überschreibt alles, was in der Bibliothek angehakt
  ist, Titel und Cover immer; gesperrte Felder bleiben. Bei Alben Name und Cover.
- **Helfer „Alles neu laden“** (`meta/refresh.rs`, Aufgabe `refresh`): gleicht alle
  abgeglichenen Titel einmal voll neu ab, über die gespeicherte Nummer, auch gesperrte
  Felder (`Options::ignore_locks`); die Schlösser bleiben. Nur von Hand, mit Rückfrage;
  für die Korrektur nach 0.2.3 gedacht und später wieder zu entfernen.
- **Album-Cover verkleinert** (`routes/music.rs`, `titles::prepare_thumbs`): Die Route
  liefert mit `?w=…` eine kleine Fassung, die Aufgabe „Plakate verkleinern“ legt sie vorab
  an. Die App entpackt jedes Bild nur in Anzeigegröße (`cacheWidth`). Vorher ließen
  hunderte Cover in voller Größe die App auf dem iPad abstürzen.
- **Künstler zusammengefasst** (`music::artist_key`, `artistsOf` in der App): ohne
  Groß/Klein, Leerzeichen und Satzzeichen; gezeigt wird die häufigste Schreibweise.
- **MusicBrainz und TheAudioDB** (`meta/musicbrainz.rs`, `meta/audiodb.rs`): TheAudioDB
  hat eine eigene Drossel (freier Schlüssel: eine Anfrage je 2,1 s, eigener 0,6 s). Lehnt
  MusicBrainz mit 503 ab, fragt der Server nach 2 s noch einmal und meldet sonst „Limit
  erreicht“ statt „antwortet nicht“. Fällt TheAudioDB im automatischen Abgleich aus,
  fehlt sie für dieses Album, statt die Aufgabe abzubrechen.
- **Kacheln** (App): HD/4K steht links und lässt sich in den Einstellungen ausschalten
  (`quality_badge`); rechts zeigt ein grüner Kreis mit weißem Haken „gesehen“, auch bei
  Folgen.

## Seit 0.2.3

- **Arbeitsspeicher** (`memory.rs`): Nach jeder Aufgabe, nach jedem Einlesen und nach der
  Vorschau des Umbenennens ruft der Server `malloc_trim`. glibc behält freien Speicher sonst,
  wenn er zwischen belegtem liegt, und der Container wirkt im Leerlauf so voll wie mitten in
  der Aufgabe. Speicher von `ffmpeg` und der Dateicache des Systems gehören nicht dazu.
- **Folgennummern bis vier Stellen** (`scan.rs`): `S01E1000` ist Folge 1000. Bisher las das
  Einlesen nur drei Ziffern, und Folgen ab 1000 landeten bei Folge 100 (Detektiv Conan, One
  Piece). Das nächste Einlesen ordnet die Dateien richtig zu.
- **Jahr der Quelle** (`meta/apply.rs`, `meta/years.rs`): Der Abgleich übernimmt das Jahr
  immer, auch beim Ergänzen; nur ein gesperrtes Jahr bleibt. Die Aufgabe „Jahre abgleichen“
  holt es für früher abgeglichene Titel nach (`year_checked`), startet nach dem Serverstart,
  solange welche fehlen, und schreibt bei einer Änderung die Metadaten-Datei neu. Von Hand
  gestartet sieht sie alle Titel neu nach. Titel ohne Abgleich behalten das Jahr aus dem
  Ordnernamen.
- **„Abgleich prüfen“** (`routes/auto_match.rs`): Die Liste hinter „Der Reihe nach abgleichen“
  enthielt alle Titel, weil eine Variable im Code überschrieben wurde. Jetzt nur die offenen.
- **Automatischer Abgleich für Musik** (`meta/album_auto.rs`, Migration `0024`): gebaut wie der
  für Filme. Die Einstellungen einer Musik-Bibliothek (`MusicSettings`) stehen ebenfalls in
  `libraries.auto_match`: an/aus, MusicBrainz-Nummer aus den Tags, Suche, Quellen
  MusicBrainz, TheAudioDB und fanart.tv, Mindestwert, Vorsprung, Felder (Cover, Jahr, Genre,
  Label, Künstler-Angaben). Eine unter „Metadaten-Quellen“ ausgeschaltete Quelle bleibt aus.
  Punkte wie beim Abgleich von Hand (`album::score`); gefüllt werden nur leere Felder.
  Unsichere Alben kommen nach `album_review`, `albums.auto_never` nimmt eines aus. Die Route
  `GET /auto-match/review` liefert Titel und Alben zusammen (`kind` = `album`, Feld `id` statt
  `title_id`) und `open_albums`; dazu `POST /auto-match/review/albums/{id}/accept` und
  `PUT /music/albums/{id}/auto-never`. `GET /auto-match/defaults?kind=music` gibt die
  Vorgaben für Musik.
- **Bilder in den Medienordnern** (`media_images.rs`): Die Vorschau vor dem Einschalten las
  jeden Staffelordner für jede Folge darin neu, bei 1000 Folgen 1000-mal. Auf der NAS dauerte
  das länger, als die App wartet; der Schalter ließ sich nicht einschalten. Jetzt liest der
  Plan jeden Ordner einmal (`Plan::dirs`). Dasselbe gilt für die Aufgabe selbst.
- **Bibliothek anlegen** (App): Auch bei Musik gibt es den Reiter „Automatischer Abgleich“,
  mit den Vorgaben für Musik (`GET /auto-match/defaults?kind=music`).
- **„Metadaten bearbeiten“** (App): Cover, Hintergrundbild, Logo, Besetzung und Bewertungen
  stehen in einem eigenen Abschnitt mit Vorschau, Herkunft („Datei im Ordner“ oder „aus dem
  Netz“) und Schloss; „Bilder auswählen“ öffnet die Bildauswahl bei der passenden Art.
- **Sortierung** (App): Filme und Serien beginnen mit „Titel A–Z“, die Merkliste weiter mit
  „zuletzt hinzugefügt“.
- **Umbenennen nach einer Regel** (`rename/`): Ein Ordner steht für ein Werk. Der Dateiname
  nennt nur, was die Datei unterscheidet; was CouchOwl schon weiß oder nicht braucht, fällt
  weg; was sich nicht eindeutig benennen lässt, bleibt und steht in der Liste.
  - `edition.rs`: Fassungen aus einer festen Wortliste (Extended, Director's Cut, Uncut,
    Kinofassung, Regrade …), gesucht in Datei, Ordner, gespeichertem Titel und im Sammelordner,
    den der Film verlässt. Was im Titel des Werks steht, zählt nicht („Uncut Gems“). Der
    gespeicherte Titel verliert für den Ordner „(1999)“ und eine Fassung am Ende. Teile
    geteilter Folgen (`S01E01a`, „(Teil 2)“, bei mehreren Dateien je Folge auch „(2)“) behalten
    ihren Buchstaben und den Titel aus dem alten Dateinamen.
  - `draft.rs`: Planung je Titel. Eine Folge, deren neuer Name belegt wäre, behält ihren alten;
    der Rest der Serie wird umbenannt (Grund `episode_kept`).
  - `plan.rs`: Titel mit demselben Ziel. Dasselbe Werk (Nummer bei TMDB, IMDb oder TheTVDB),
    nur Filme und kein Widerspruch beim Jahr im alten Ordnernamen: Fassungen, die zusammen
    kommen. Heißen zwei Videos danach gleich oder ist ein Name belegt, ist es derselbe Film
    doppelt (`duplicate`). Sonst `same_name`.
  - Sammelordner auflösen (Einstellung `rename_flat`, ohne Eintrag an; `GET/PUT
    /rename/options`): Filme kommen direkt in die Bibliothek. Der Titel, der als letzter aus
    einem Ordner geht, entfernt ihn, wenn er leer ist (Schritt `rmdir`, Migration `0023`).
    Bliebe genau ein loser Film ohne Filmordner daneben zurück, bleibt der Sammelordner: Das
    Einlesen hielte ihn sonst für den Ordner dieses Films.
  - Fassungen zusammenlegen (`run.rs`): Die Videos ziehen in den Ordner des bleibenden
    Titels, ihre Zeilen in `files` gehören ihm, Merkliste und Favoriten gehen mit, der andere
    Titel wird ausgeblendet (`missing_since`) und in `rename_merges` vermerkt. Zurücknehmen
    trennt die beiden wieder, solange es den ausgeblendeten Titel noch gibt (das Einlesen
    löscht ihn nach 7 Tagen). Der Gesehen-Stand hängt an der Datei und bleibt.

## Einlesen: was der Server schützt

- Ist der Ordner einer Bibliothek leer oder nicht erreichbar (Laufwerk nicht eingehängt), ändert
  das Einlesen nichts und meldet den Grund.
- Ein Titel, dessen Dateien fehlen, bleibt noch 7 Tage gespeichert und wird erst danach gelöscht.
- Ordner der Synology (`@eaDir`, `#recycle`) und versteckte Ordner werden übergangen.

## Hinter einem Reverse-Proxy

`COUCHOWL_TRUSTED_PROXIES` muss die Adresse des Proxys nennen (z. B. die der Synology).
Sonst kennt der Server den wahren Absender nicht. Er zeigt dann über den Proxy niemandem
Konten oder Plakate, auch nicht im Heimnetz, statt sie versehentlich nach außen zu geben.

## Aufbau

- `server/` Rust (axum, sqlx, SQLite). Tests: `cargo test`, `cargo clippy --all-targets -- -D warnings`
- `app/` Flutter. Tests: `flutter analyze`, `flutter test`
- `testdata/server-addresses.json` gemeinsame Testadressen (in allen Projekten dieselbe Datei)
- `testdata/nfo/` NFO-Dateien eines anderen Anbieters, `testdata/ffprobe/` eine echte Ausgabe von ffprobe,
  `testdata/media/sample.mkv` ein Video von einer Sekunde für die Tests
- `docker-compose.yml` für die NAS, Port 7070

## Name und Logo

Der Name steht an diesen Stellen:

- `server/src/lib.rs` (`NAME`), `server/Cargo.toml` (Paketname), Umgebungsvariablen `COUCHOWL_…`
- `app/lib/core/api.dart` (`serverName`), `app/lib/core/app_info.dart` (`appName`), `app/pubspec.yaml`
- `app/web/index.html`, `app/web/manifest.json`
- `docker-compose.yml`, `server/Dockerfile`

Das Logo liegt als Bild in `app/assets/brand` (Querlogo hell und dunkel), die Symbole der
Weboberfläche in `app/web`. Schrift des Schriftzugs: Fredoka SemiBold (SIL Open Font License 1.1).

## Android und iOS

Die App-Kennung ist `de.retropeter.couchowl` (Android `applicationId`, iOS Bundle Identifier). Sie
lässt sich nach der ersten Veröffentlichung nicht mehr ändern.

- Symbole: dunkles App-Symbol. Android mit anpassbarem Symbol (Vordergrund in `mipmap-*`,
  Grund `#221C29` in `values/colors.xml`), iOS in `Assets.xcassets/AppIcon.appiconset`. Ein
  einfarbiges Symbol für die Themen-Symbole ab Android 13 gibt es noch nicht.
- http: Beide Plattformen lassen unverschlüsselte Verbindungen zu (`usesCleartextTraffic`,
  `NSAllowsArbitraryLoads`), weil sie nicht nach Adressbereichen unterscheiden können. Dass http
  nur im eigenen Netz und im VPN benutzt wird, stellt die App selbst sicher (`lib/core/server_url.dart`).
- iOS fragt beim ersten Zugriff auf das eigene Netz um Erlaubnis; der Text dazu steht in `Info.plist`.
- Mindestens Android 7.0 (API 24) und iOS 15.
- Auf dem Handy starten: Gerät anschließen, dann `flutter run` im Ordner `app`.

## Lizenz

AGPL-3.0. Schrift Manrope: SIL Open Font License (`app/assets/licenses/Manrope-OFL.txt`).
Emojis der Kontobilder: Auszug aus Noto Color Emoji, SIL Open Font License
(`app/assets/licenses/NotoColorEmoji-OFL.txt`).
