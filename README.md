<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/couchowl-logo-dunkel.png">
    <img src="docs/couchowl-logo-hell.png" width="360" alt="CouchOwl">
  </picture>
</p>

<h1 align="center">CouchOwl</h1>

<p align="center">🇩🇪 <b>Deutsch</b> | 🇬🇧 <a href="README.en.md">English</a></p>

<p align="center"><b>Deine Filme und Serien vom eigenen Server, auf dem Handy, dem Tablet und im Browser. Kostenlos, ohne Werbung, ohne Tracking.</b></p>

<p align="center"><a href="https://www.buymeacoffee.com/RetroPeter"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" height="60" width="217"></a></p>

**CouchOwl** besteht aus zwei Teilen:

- **CouchOwl Server** (`server/`): läuft als Docker-Container auf deiner NAS oder deinem Server, liest deine Film- und
  Serienordner ein und liefert die Dateien aus. Dazu kommen Benutzer und eine **Weboberfläche**
  im Browser. Geschrieben in Rust, ein einziges Programm mit SQLite.
- **CouchOwl-App** (`app/`): App für Android, iPhone und iPad, geschrieben in Flutter. Dieselbe
  Oberfläche läuft als Weboberfläche des Servers.

> CouchOwl steht am Anfang (Version 0.2.6). Die Umwandlung mit einer Grafikeinheit und die Apps
> für Android und iOS sind noch auf keinem echten Gerät erprobt. Für den Alltag ist es noch
> nicht gedacht.

<p align="center"><img src="docs/screenshots/web-de.png" width="760" alt="Weboberfläche: Startseite"></p>

<p align="center"><img src="docs/screenshots/app-de.png" width="520" alt="App: Anmeldeseite dunkel und hell"><br><sub>Oben die Startseite im Browser, unten die Anmeldeseite der App, dunkel und hell. Die Plakate im Bild sind gezeichnete Beispiele.</sub></p>

## Funktionen

**Was schon geht**

- **Bibliotheken für Filme und Serien:** Ordner auswählen, einlesen lassen. Der Server ändert an
  deinen Dateien nichts. Er findet Filme auch in Sammlungsordnern („Akte X Sammlung/…“) und
  trennt mehrere Filme in einem Ordner. Was er nicht einlesen konnte, steht mit Grund in einer
  Liste (z. B. „Nicht lesbar – Leserechte prüfen“).
- **Vorhandene Metadaten weiternutzen:** Der Server liest die NFO-Dateien und Bilder, die
  andere Programme neben die Dateien gelegt haben (Titel, Beschreibung, Freigabe, Genres, Plakat,
  Hintergrundbild, Folgenbilder).
- **Metadaten aus dem Netz:** Abgleich mit TMDB, TheTVDB und OMDb, Bilder zusätzlich von
  fanart.tv. Du wählst den Treffer und
  hakst Feld für Feld an, was übernommen wird: Beschreibung, Besetzung, Bewertungen, Bilder,
  Trailer, Namen der Folgen.
- **Automatischer Abgleich:** Nach jedem Einlesen gleicht der Server neue Titel selbst ab: mit
  der Nummer aus der NFO sofort, sonst über Name und Jahr mit Punkten (Titel, Jahr,
  Originaltitel, Laufzeit oder Staffeln). Mindestwert, Vorsprung, Quellen und die Felder, die
  übernommen werden, stellst du je Bibliothek ein. Gefüllt werden nur leere Felder; von Hand
  geänderte oder gesperrte Felder und schon abgeglichene Titel bleiben unberührt. Was nicht
  sicher ist, landet in „Abgleich prüfen“ mit dem besten Vorschlag, ebenso Titel ohne Angaben.
  Dort lässt sich alles Offene der Reihe nach abgleichen; das Fenster zeigt dabei den Ordner
  des Titels, damit falsche Treffer auffallen.
- **Nachsichtige Suche:** Fehlende Satzzeichen, Leerzeichen an anderer Stelle („zuhaus“ statt
  „zu Haus“) und ein Tippfehler stören nicht. Findet die Quelle nichts, versucht der Server
  weitere Schreibweisen. Ein Jahr in Klammern hinter dem Titel geht getrennt mit. Steht ein
  Name vor dem Titel („Name - Titel“), zählt der Treffer für den Titel allein nur, wenn der
  Name zum Sammelordner oder zur Besetzung passt; sonst bleibt er ein Vorschlag.
- **Ordner und Dateien umbenennen:** Abgeglichene Titel bekommen auf Wunsch einheitliche Namen:
  `Titel (Jahr)/Titel (Jahr).mkv` und `Serie (2005 - 2019)/Staffel 01/S01E02 - Folgentitel.mkv`.
  Untertitel, NFO, Trailer und Folgenbilder ziehen mit. Der Name nennt nur das Werk und was
  die Datei unterscheidet: Fassung (`Titel (Jahr) - Extended.mkv`) oder Teil einer Folge
  (`S01E01a`). Fassungen desselben Films in verschiedenen Ordnern werden ein Titel. Auf Wunsch
  werden Sammelordner aufgelöst; leere verschwinden danach. Doppelt abgeglichene Titel und
  Folgen mit belegtem Namen bleiben stehen und werden genannt. Vorher zeigt
  eine Vorschau jede Änderung alt → neu, gestartet wird nach zwei Bestätigungen. Das
  Protokoll hält die letzten zehn Läufe fest; jeder lässt sich zurücknehmen. Gesehen-Stand,
  Fortsetzen und Downloads bleiben erhalten.
- **Bewertungen aktualisieren:** Eine Aufgabe holt die Bewertungen für alle Titel mit einer
  Nummer von TMDB oder IMDb neu. Reicht das Tageskontingent von OMDb nicht, macht sie jede Nacht von selbst weiter.
- **Bearbeiten und sperren:** Angaben von Hand ändern. Ein gesperrtes Feld ändert kein Abgleich
  mehr. Ein Sortiertitel (auch `<sorttitle>` aus der NFO) bestimmt die Reihenfolge in der
  Bibliothek, etwa „American Pie 1“; ohne ihn gilt der Name.
- **Eigene Metadaten-Datei:** Der Server schreibt `couchowl.json` neben Film oder Serie und liest
  sie beim Einlesen wieder. Die alten NFO-Dateien lassen sich danach auf Knopfdruck entfernen,
  mit Vorschau.
- **Musik:** eigene Bibliothek, Alben und Künstler aus den Angaben in den Dateien (zum Beispiel
  von MusicBrainz Picard eingetragen), sonst aus Ordnernamen wie „Künstler - Album (Jahr)“.
  Sampler werden ein Album unter „Verschiedene Interpreten“. „Für dich gemischt“ stellt
  täglich neue Mischungen zusammen (Lieblingsgenre, oft gehört, lange nicht gehört, noch nie
  gehört). Warteschlange, Zufall. In den Apps läuft sie im
  Hintergrund weiter, mit Bedienung auf dem Sperrbildschirm und im Kontrollzentrum (auf iPhone
  und iPad ohne OGG und Opus). Ein X an der Musikleiste beendet die Musik.
- **Suche über alles:** Filme, Serien, Folgen, Personen, Alben und Stücke.
- **Trailer, Kapitel und Extras:** Trailer aus dem Ordner `Trailer`/`Trailers` oder als Datei
  `…-trailer` neben dem Film, sonst der Trailer aus dem Netz im eingebetteten Player von
  YouTube (youtube-nocookie.com, geladen erst beim Abspielen). Beides schaltet der Verwalter
  unter *Einstellungen › Trailer* ein; von Haus aus ist beides aus. Sprung zu einem Kapitel,
  Zusatzmaterial aus den üblichen Ordnern (`Trailers`, `Featurettes` …).
- **Abspielen:** Kann das Gerät die Datei, kommt sie unverändert an (Direct Play). Die Apps
  spielen mit einem eingebauten Abspielkern jedes Format. Im Browser wandelt der Server nur
  um, was der Browser nicht kennt: den Ton (DTS, TrueHD, Dolby), die Verpackung oder das Bild,
  mit Wahl von Tonspur, Qualität und Untertiteln (Textuntertitel als WebVTT, Bilduntertitel
  eingebrannt). Fassung, Ton und Untertitel lassen sich schon auf der Titelseite vorwählen.
  Untertitel als eigene Dateien (`.srt`, `.ass`, `.ssa`, `.vtt` und VobSub `.idx`/`.sub`)
  findet der Server neben dem Video und in einem Ordner `Subs`, `Subtitles` oder `Untertitel`
  (bei Serien auch `Subs/<Folge>/`), die Sprache aus dem Namen oder der `.idx`. Die Apps zeigen
  beide Arten, der Browser Textuntertitel.
  In den Apps steuern Kopfhörertasten und Kontrollzentrum auch den laufenden Film.
- **Favoriten und Playlists:** Titel und Lieder mit Herz, eigene Playlists je Konto,
  Liedtexte (auch zeitgenau aus `.lrc`-Dateien oder von LRCLIB), Wiederholen eines Stücks oder
  der Liste.
- **Musik aus dem Netz:** Alben abgleichen mit MusicBrainz und TheAudioDB (Cover aus dem Cover
  Art Archive, Jahr, Genre, Label, Titelliste), Feld für Feld wie bei Filmen. Nummern von Picard
  in den Tags gelten sofort. Der automatische Abgleich läuft auch für Alben, mit eigenen
  Einstellungen je Musik-Bibliothek (Quellen MusicBrainz, TheAudioDB und fanart.tv, Mindestwert,
  Vorsprung, Felder); unsichere Alben stehen in derselben Liste „Abgleich prüfen“ wie Filme
  und Serien. Eine Künstlerseite zeigt Foto, Biografie und Hintergrund
  (TheAudioDB, fanart.tv) und alle Alben des Künstlers. In die Musikdateien schreibt der
  Server nichts.
- **Bilder wählen:** Cover, Hintergrundbild, Logo und ein Cover je Staffel aus allem, was TMDB,
  TheTVDB und fanart.tv haben, oder eine eigene Datei. Das Logo steht auf der Titelseite statt der
  Schrift (je Konto abschaltbar); `logo.png` oder `clearlogo.png` im Ordner (wie bei anderen Anbietern) wird mitgelesen. Die Serienseite zeigt die Staffeln als Reihe mit
  ihren Covern; der Abgleich holt sie mit, ein Bild im Staffelordner gilt vor dem geholten.
- **Besetzung:** Ein Klick auf einen Kopf zeigt, in welchen deiner Filme, Serien und Alben er
  noch vorkommt.
- **Weiterschauen:** Stand je Konto, Fortsetzen an der letzten Stelle, „Als Nächstes“ bei Serien,
  gesehen und ungesehen, Merkliste.
- **Intro und Abspann überspringen:** Der Server findet sie über Kapitel oder über die
  gemeinsame Titelmelodie der Folgen einer Staffel (nachts oder auf Knopfdruck). Im Player
  gibt es einen Knopf oder den Sprung von selbst, im Abspann die nächste Folge mit Countdown.
- **Empfehlungen:** „Weil du … geschaut hast“, „Mehr mit …“, „Lange nicht geschaut“, nur aus
  der eigenen Sammlung. Die Reihen der Startseite lassen sich ein- und ausblenden und sortieren.
- **Herunterladen für unterwegs (Apps):** Filme, Folgen oder ganze Staffeln im Original auf
  das Gerät laden, auch im Hintergrund; abspielen ohne Server, der Stand wird nachgetragen.
- **Jugendschutz je Konto:** höchste Altersfreigabe, Titel ohne Freigabe, gesperrte
  Bibliotheken. Vorgaben für neue Konten.
- **Bibliothek durchsuchen:** Filter nach 4K, Genre, Jahrzehnt, ungesehen und „ohne Metadaten“,
  Sortierung, Sprung zu einem Buchstaben.
- **Anmeldeseite „Wer schaut heute?“:** Im Heimnetz zeigt die App die Konten als Kacheln vor
  einer Wand aus deinen Titeln. Von außen fragt sie nur nach Benutzername und Passwort.
- **Darstellung:** Dunkel, OLED und Hell, vier Akzentfarben, und jede Titelseite färbt sich nach
  ihrem Plakat. Kontobild, eigener Hintergrund für Startseite und Anmeldeseite, Servername,
  Textgröße. Auf Wunsch gelten die Einstellungen auf allen Geräten des Kontos.
- **Verwaltung:** Benutzer, Hintergrund-Aufgaben mit Fortschritt und Erklärung, tägliche
  Sicherung der Datenbank, Zurückspielen einer Sicherung aus der App. Unter Details sehen
  Admins den Ordner des Titels; das Cover auf der Titelseite lässt sich je Bibliothek abschalten.
  Beim Anlegen einer Bibliothek lässt sich alles aus „Bibliothek bearbeiten“ gleich mit
  einstellen, auch der automatische Abgleich für das erste Einlesen. Filme mit mehreren Dateien
  stehen in einer eigenen Liste.
- **Handy, Tablet, Browser:** eigene Aufteilung für das Handy, für das Tablet hochkant und für
  breite Bildschirme. Plakate merkt sich die App auf dem Gerät (Größe einstellbar, Vorgabe
  512 MB) und lädt die nächsten Reihen vorab.
- **Deutsch und Englisch.**

**Was noch fehlt**

- App für den Fernseher
- Metadaten für Musik aus dem Netz (Cover kommen aus dem Ordner oder aus der Musikdatei)

## Installieren

Der Server ist ein Docker-Container und läuft auf jedem Rechner mit Docker: NAS, Heimserver,
PC. Das fertige Image `ghcr.io/retropeter/couchowl:latest` gibt es für **linux/amd64** (Intel-
und AMD-Prozessoren). Für ARM-Geräte (Raspberry Pi, viele kleine NAS, Mac mit Apple-Chip) gibt
es noch kein Image.

### Mit docker compose (jedes System)

1. Neben [`docker-compose.yml`](docker-compose.yml) einen leeren Ordner `config` anlegen.
2. In der Datei `user` auf die Nummern (UID:GID) des Benutzers setzen, dem die Medien gehören
   (`id <Benutzername>`). Er braucht Lese- und Schreibrechte auf `config` und auf den
   Medienordnern.
3. Unter `volumes` die eigenen Medienordner eintragen: links der Ordner auf dem Rechner, rechts
   der Name unter `/media`, den der Server sieht.
4. `docker compose up -d`, dann im Browser `http://<Adresse>:7070` öffnen und das erste Konto
   anlegen (es ist der Verwalter).

**Schreibrecht auf den Medien:** Im Beispiel hängen die Medienordner mit Schreibrecht im
Container. Dann legt der Server seine Metadaten-Datei `couchowl.json` neben Film oder Serie und
kann alte NFO-Dateien auf Knopfdruck entfernen. Wer das nicht möchte, hängt `:ro` an die Zeile
(z. B. `/volume1/Filme:/media/Filme:ro`). Dann ist der Ordner nur lesbar, und die Angaben
bleiben nur in der Datenbank.

### Beispiel: Synology NAS (Container Manager)

Voraussetzung: DSM 7.2 oder neuer mit **Container Manager**.

1. **Ordner anlegen:** In der File Station unter `docker` einen Ordner `couchowl` und darin
   einen Ordner `config` anlegen.
2. **Benutzer-ID ermitteln:** [`docker-compose.yml`](docker-compose.yml) enthält
   `user: "1026:100"`. Das ist meist der erste angelegte Benutzer; prüfen lässt es sich per SSH
   mit `id <Benutzername>`. Dieser Benutzer braucht Lese- und Schreibrechte auf
   `docker/couchowl/config` und auf deine Medienordner.
3. **Medienordner eintragen:** In der [`docker-compose.yml`](docker-compose.yml) unter `volumes`
   die eigenen Ordner eintragen, zum Beispiel `/volume1/Filme:/media/Filme`. Links steht dein
   Ordner, rechts der Name, unter dem ihn der Server sieht.
4. **Projekt anlegen:** Container Manager → Projekt → Erstellen. Als Pfad `docker/couchowl`
   wählen, als Quelle „docker-compose.yml erstellen“ und den Inhalt der Datei einfügen.
5. **Starten:** Danach zeigt `http://<NAS-IP>:7070/api/v1/system` die Version an.
6. **Einrichten:** Im Browser `http://<NAS-IP>:7070` öffnen, das erste Konto anlegen (es ist der
   Verwalter) und unter „Bibliotheken“ die Medienordner hinzufügen.

### Sicherheit

- Den Port 7070 **nicht direkt ins Internet** freigeben. Für unterwegs ein VPN nutzen oder einen
  Reverse-Proxy mit HTTPS.
- **http nur lokal:** Den Server erreicht die App unverschlüsselt per http nur im lokalen Netz
  und per VPN (private IP-Adressen, `nas.local`, `nas.lan` …). Alle anderen Adressen brauchen
  https. Ohne Angabe probiert sie zuerst https, dann http.
- Der Container läuft ohne Root-Rechte, mit schreibgeschütztem Dateisystem und ohne Sonderrechte.
  Schreiben darf er nur in `config` und, wenn du es nicht mit `:ro` abschaltest, in den
  Medienordnern (nur seine eigenen Dateien `couchowl.json` und das Entfernen alter NFO).
- **Anmeldeschutz:** Nach 10 Fehlversuchen in 15 Minuten ist der Absender gesperrt, ein Konto
  selbst nach 50 Fehlversuchen in einer Stunde.
- **Hinter einem Reverse-Proxy** in der `docker-compose.yml`
  `COUCHOWL_TRUSTED_PROXIES=172.16.0.0/12` aktivieren.
- **Nur Heimnetz:** Mit `COUCHOWL_NETWORK=lan` bedient der Server nur Geräte aus privaten Netzen
  (Heimnetz, VPN).
- **Konten auf der Anmeldeseite:** Die Kacheln mit den Kontonamen und die Wand aus Titeln zeigt
  der Server nur Geräten im Heimnetz. Beides lässt sich in den Einstellungen abschalten.
- Der Ordner `config` enthält die Datenbank und gehört in die Datensicherung. Der Server legt
  dort unter `backups` jeden Tag selbst eine Kopie ab und behält die letzten zehn.
- **Schlüssel der Metadaten-Quellen:** Sie stehen in der Datenbank und damit auch in den
  Sicherungen. Die App bekommt sie nie wieder zu sehen.

### Metadaten-Quellen einrichten

Unter *Einstellungen › Metadaten-Quellen* trägt der Verwalter die Schlüssel ein:

- **TMDB:** kostenlos unter themoviedb.org › Einstellungen › API.
- **OMDb:** kostenlos unter omdbapi.com; liefert die Bewertungen von IMDb, Rotten Tomatoes und
  Metacritic. Der kostenlose Schlüssel reicht für 1.000 Anfragen am Tag. Gefragt wird OMDb beim
  Abgleich von Hand und von der Aufgabe „Bewertungen aktualisieren“, nicht beim automatischen
  Abgleich.
- **TheTVDB:** Ein Schlüssel gehört dort zu einem Projekt. Das fertige Image kann einen
  Schlüssel des Projekts mitbringen; ein eigener im Feld hat Vorrang. Verlangt der Schlüssel
  ein Abo, kommt die PIN aus dem eigenen TheTVDB-Konto dazu.
- **fanart.tv:** kostenloser Schlüssel unter fanart.tv; Logos, Hintergründe und Plakate, bei
  Musik Hintergründe und Logos der Künstler. Fehlt TMDB ein Logo, füllt fanart.tv die Lücke.
- **MusicBrainz und Cover Art Archive:** ohne Schlüssel, eingeschaltet. MusicBrainz erlaubt
  eine Anfrage pro Sekunde; das erste Abgleichen einer großen Sammlung dauert deshalb.
- **TheAudioDB:** ohne eigenen Schlüssel mit dem freien Testschlüssel (weniger Treffer),
  eingeschaltet. Ein eigener Schlüssel gibt vollen Zugang.
- **LRCLIB:** Songtexte, ohne Schlüssel, eingeschaltet. Der Server fragt erst, wenn jemand im
  Player auf „Songtext“ tippt und weder eine `.lrc`-Datei noch die Tags einen Text haben.

Die drei Quellen ohne Pflichtschlüssel lassen sich dort einzeln ausschalten.

Damit der Server `couchowl.json` schreiben und alte NFO entfernen kann, braucht er Schreibrecht
auf den Medienordnern (so im Beispiel). Dasselbe gilt für zwei Schalter unter
*Einstellungen*:

- **Bilder in den Medienordnern speichern** (Metadaten-Dateien, Vorgabe aus): Das Bild, das die
  App zeigt, liegt dann unter festen Namen neben den Dateien (`poster`, `fanart`, `logo`,
  `seasonNN-poster`, `<Folge>-thumb`, bei Musik `cover` und im Künstlerordner `folder`,
  `fanart`, `logo`). Bilder anderer Programme derselben Art (`folder.jpg`, `backdrop.jpg`,
  `clearlogo.png` …) werden gelöscht. Beim Einschalten schreibt eine Aufgabe alles einmal.
- **Bibliothek aufräumen:** zeigt Dateien, die CouchOwl nie liest (Texte, Webseiten,
  Prüfsummen, Programme, Reste von Windows und macOS, Beispiel-Videos, ungenutzte Bilder),
  nach Art sortiert. Gelöscht wird nur, was du anhakst, nach zwei Bestätigungen. Das Löschen
  läuft als Aufgabe mit Fortschritt; was sich nicht löschen ließ, steht mit Grund auf der Seite
  und im Protokoll unter *Laufende Aufgaben*, das auch Start, Ende und Abbruch jeder Aufgabe
  festhält. Dort zeigt ein Ring mit Prozent, wie weit eine Aufgabe ist; laufende Aufgaben
  lassen sich abbrechen und machen beim nächsten Start dort weiter. Mit `:ro` hinter dem Ordner bleiben die Angaben nur in
der Datenbank.

### Umwandlung beim Abspielen

Der Server wandelt nur um, wenn ein Gerät eine Datei nicht abspielen kann oder eine kleinere
Fassung gewünscht ist. Ton und Verpackung kosten kaum Rechenleistung. Das Bild neu zu kodieren
ist teuer: Eine NAS ohne Grafikeinheit schafft 4K dabei nicht flüssig.

In `docker-compose.yml` lässt sich das einstellen:

- `COUCHOWL_TRANSCODES=2`: So viele Bilder kodiert der Server höchstens zugleich neu.
- `COUCHOWL_HWACCEL=vaapi`: Intel-Grafik (auch Quick Sync) oder AMD übernimmt das Kodieren. Dazu das
  Gerät in den Container reichen (`devices: - /dev/dri:/dev/dri`) und dem Container die Gruppe
  geben, der das Gerät gehört (`group_add`).
- `COUCHOWL_HWACCEL=nvenc`: eine Nvidia-Karte, mit dem NVIDIA Container Toolkit.

Kodiert die Grafikeinheit beim Start nicht, rechnet der Prozessor, und das Protokoll sagt es.
HDR wird beim Neukodieren auf normales Bild abgebildet. Dolby Vision ohne HDR10-Anteil
(Profil 5) sieht dabei falsch aus.

## Datenschutz

**Die App** spricht nur mit deinem eigenen Server. Keine Werbung, keine Nutzungsanalyse, keine
Absturzberichte.

**Der Server** sammelt keine Daten für Dritte. Ins Internet geht er nur zu den
Metadaten-Quellen: zu TMDB, TheTVDB, OMDb und fanart.tv, wenn der Verwalter Schlüssel dafür
eingetragen hat, und zu MusicBrainz, dem Cover Art Archive, TheAudioDB und LRCLIB, solange sie
eingeschaltet sind (Vorgabe: an, sobald es eine Musik-Bibliothek gibt). Er schickt den Titel
oder die Nummer eines Films oder einer Serie, bei Musik Album, Künstler und Name eines Stücks,
und holt Texte und Bilder. Die
Bilder liefert danach der eigene Server aus; die App lädt nichts von fremden Rechnern. Einzige
Ausnahme sind YouTube-Trailer, wenn der Verwalter sie einschaltet: Erst beim Tipp auf Abspielen
lädt der Player von youtube-nocookie.com. Bei jeder Anmeldung und jedem Fehlversuch schreibt er Benutzername und IP-Adresse in sein
Protokoll; die Einträge bleiben so lange, wie Docker das Container-Protokoll aufbewahrt.
Für „Für dich gemischt“ merkt sich der Server je Konto, welche Stücke gehört wurden; das
bleibt in seiner Datenbank. Die App legt Plakate und Bilder in ihrem Zwischenspeicher auf dem
Gerät ab; in den Einstellungen lässt er sich verkleinern, ausschalten und leeren.

## Build (GitHub Actions)

Alle Builds starten nur mit einer neuen Version: Ein veröffentlichtes Release legt den Tag
`vX.Y.Z` an und löst sie gemeinsam aus.

`.github/workflows/docker.yml` baut das Server-Image. Vorher laufen `cargo clippy` (Warnungen
gelten als Fehler) und `cargo test`. Das Image wird unter `ghcr.io/retropeter/couchowl` mit
`latest` und der Versionsnummer veröffentlicht. Gibt es das Repository-Secret `TVDB_API_KEY`,
steckt dieser Schlüssel im Programm des Images; ohne das Secret baut alles genauso.

`android-release.yml` baut die signierte APK und hängt sie mit Prüfsumme an das Release.

`ios.yml` baut eine unsignierte IPA zum Testen. `ios-store.yml` baut die signierte IPA und
lädt sie zu TestFlight.

Schlüssel und Zertifikate liegen als Repository-Secrets bei GitHub, nie im Repo.

## Selbst bauen

Voraussetzung sind [Rust](https://rustup.rs) (stable), [Flutter](https://flutter.dev) (stable)
und FFmpeg: `ffprobe` für die technischen Daten der Dateien, `ffmpeg` für die Umwandlung.

```
cd app
flutter build web --release --no-web-resources-cdn
cd ../server
cargo test
COUCHOWL_WEB=../app/build/web COUCHOWL_MEDIA=/pfad/zu/den/medien cargo run --release
```

Der Server läuft dann auf `http://localhost:7070`. Einstellbar über Umgebungsvariablen:
`COUCHOWL_DATA` (Datenordner), `COUCHOWL_MEDIA` (Ordner mit den Medien, Standard `/media`),
`COUCHOWL_BIND` (Adresse und Port, Standard `0.0.0.0:7070`), `COUCHOWL_TRUSTED_PROXIES`,
`COUCHOWL_NETWORK` (siehe Sicherheit) und `COUCHOWL_WEB` (Ordner der Weboberfläche).

Android-App (APK): `cd app && flutter build apk --release`.

Tests der App: `cd app && flutter test`.

## Projektaufbau

```
server/src/lib.rs          alle Routen der API
server/src/scan.rs         Ordner lesen: Filme, Serien, Staffeln, Folgen
server/src/library.rs      Einlesen einer Bibliothek in die Datenbank
server/src/nfo.rs          NFO-Dateien anderer Anbieter lesen
server/src/probe.rs        technische Daten einer Datei über ffprobe
server/src/color.rs        Farbe eines Titels aus seinem Plakat
server/src/meta/           TMDB, TheTVDB, OMDb, fanart.tv, MusicBrainz, TheAudioDB, LRCLIB
server/src/sidecar.rs      die eigene Metadaten-Datei couchowl.json
server/src/subs.rs         Untertitel als eigene Dateien neben dem Video
server/src/music.rs        Musik einlesen und zu Alben ordnen
server/src/routes/         Anmeldeseite, Bibliotheken, Titel, Wiedergabe, Benutzer, Abgleich,
                           Suche, Musik, Aufgaben, Sicherungen, Trailer
server/migrations/         Datenbankstruktur
server/tests/              Tests der API
app/lib/core/              Verbindung zum Server, Anmeldung, Datenmodell
app/lib/pages/             Seiten der App, darunter der Player
app/lib/theme/skin.dart    Farben und Darstellungen
docs/                      Logo, Bildschirmfotos, technische Notizen
testdata/                  Beispieldateien für die Tests
```

Mehr zum Stand und zu den Schnittstellen steht in [`docs/Technik.md`](docs/Technik.md).

## Zweckbestimmung

CouchOwl ist ein kostenloses, nicht-kommerzielles Open-Source-Projekt, ohne Werbung und ohne
In-App-Käufe. CouchOwl liefert keine Inhalte mit: Es spielt nur ab, was du selbst besitzt und auf
deinem Server ablegst. Fehler bitte über die
[Issues](https://github.com/RetroPeter/CouchOwl/issues) melden.

## Unterstützen

CouchOwl ist kostenlos und frei. Wenn du das Projekt unterstützen willst, freue ich mich über
einen Kaffee.

<p align="center"><a href="https://www.buymeacoffee.com/RetroPeter"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" height="60" width="217"></a></p>

## Lizenz

© 2026 Peter Schäfer (RetroPeter) · [www.RetroPeter.de](https://www.RetroPeter.de)

CouchOwl ist freie Software unter der
[GNU Affero General Public License v3.0](LICENSE) (AGPL-3.0). Einzelheiten stehen in
[`NOTICE.md`](NOTICE.md).

**Name und Logo** „CouchOwl“, das Logo mit der Eule auf dem Sofa und das App-Symbol sind davon
ausgenommen (AGPL-3.0, Abschnitt 7 c und e): Wer CouchOwl weitergibt, muss einen eigenen Namen
und ein eigenes Logo verwenden und darf seine Fassung nicht als das Original ausgeben.

Enthaltene Bestandteile Dritter behalten ihre eigenen Lizenzen (Übersicht in
[`NOTICE.md`](NOTICE.md)).
