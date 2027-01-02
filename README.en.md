<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/couchowl-logo-dunkel.png">
    <img src="docs/couchowl-logo-hell.png" width="360" alt="CouchOwl">
  </picture>
</p>

<h1 align="center">CouchOwl</h1>

<p align="center">🇩🇪 <a href="README.md">Deutsch</a> | 🇬🇧 <b>English</b></p>

<p align="center"><b>Your movies and shows from your own server, on your phone, your tablet and in the browser. Free, no ads, no tracking.</b></p>

<p align="center"><a href="https://www.buymeacoffee.com/RetroPeter"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" height="60" width="217"></a></p>

**CouchOwl** has two parts:

- **CouchOwl Server** (`server/`): runs as a Docker container on your NAS or server, scans your movie and show folders
  and serves the files. It also brings users and a **web interface** in the browser. Written in
  Rust, a single program with SQLite.
- **CouchOwl app** (`app/`): app for Android, iPhone and iPad, written in Flutter. The same
  interface runs as the web interface of the server.

> CouchOwl is at the beginning (version 0.2.6). Conversion with a graphics unit and the apps
> for Android and iOS have not been tried on a real device yet. It is not meant for everyday
> use yet.

<p align="center"><img src="docs/screenshots/web-de.png" width="760" alt="Web interface: home"></p>

<p align="center"><img src="docs/screenshots/app-de.png" width="520" alt="App: sign-in page, dark and light"><br><sub>Top: the home page in the browser. Bottom: the sign-in page of the app, dark and light. The posters shown are drawn examples.</sub></p>

## Features

**What works already**

- **Libraries for movies and shows:** pick folders and have them scanned. The server changes
  nothing in your files. It also finds movies in collection folders ("X-Files Collection/…")
  and splits several movies in one folder. What it could not scan is listed with a reason
  (e.g. "Not readable – check read permissions").
- **Reuses existing metadata:** the server reads the NFO files and images other programs placed next to
  the files (title, description, age rating, genres, poster, backdrop, episode images).
- **Metadata from the internet:** matching against TMDB, TheTVDB and OMDb, images also from
  fanart.tv. You pick the result
  and tick field by field what gets applied: description, cast, ratings, images, trailer,
  episode names.
- **Automatic matching:** after every scan the server matches new titles itself: instantly
  with the ID from the NFO, otherwise by name and year with points (title, year, original
  title, runtime or seasons). Minimum score, lead, sources and the fields that are applied are
  set per library. Only empty fields are filled; fields changed by hand or locked and titles
  already matched stay untouched. Anything uncertain goes to "Review matches" with the best
  suggestion, as do titles without any details. There everything open can be matched one by
  one; the window shows the title's folder so wrong results stand out.
- **Forgiving search:** missing punctuation, spaces in other places and a typo do not get in
  the way. If the source finds nothing, the server tries other spellings. A year in brackets
  after the title is sent separately. With a name before the title ("Name - Title"), a result
  for the title alone only counts if the name fits the collection folder or the cast;
  otherwise it stays a suggestion.
- **Rename folders and files:** matched titles can get uniform names:
  `Title (year)/Title (year).mkv` and `Show (2005 - 2019)/Staffel 01/S01E02 - Episode title.mkv`.
  Subtitles, NFO files, trailers and episode images move along. The name holds only the work
  and what sets the file apart: version (`Title (year) - Extended.mkv`) or part of an episode
  (`S01E01a`). Versions of one film in separate folders become one title. Collection folders
  can be dissolved; empty ones are removed afterwards. Titles matched twice and episodes whose
  name is taken stay as they are and are listed. A
  preview shows every change old → new first; the run starts after two confirmations. The
  log keeps the last ten runs, and each can be undone. Watched state, resume points and
  downloads are kept.
- **Update ratings:** a task fetches the ratings again for all titles with a TMDB or IMDb
  ID. If OMDb's daily quota is not enough, it continues by itself every night.
- **Edit and lock:** change details by hand. A locked field is no longer changed by matching.
  A sort title (also `<sorttitle>` from the NFO) sets the order in the library, e.g.
  “American Pie 1”; without it, the name counts.
- **Own metadata file:** the server writes `couchowl.json` next to the movie or show and reads
  it again when scanning. The old NFO files can then be removed at the push of a button, with
  a preview.
- **Music:** its own library, albums and artists from the tags in the files (for example
  written by MusicBrainz Picard), otherwise from folder names like "Artist - Album (Year)".
  Compilations become one album under "Various Artists". "Made for you" builds new mixes every
  day (favourite genre, played often, not played in a while, never played). Queue, shuffle.
  In the apps it keeps playing in the
  background, with controls on the lock screen and in the control centre (on iPhone and iPad
  without OGG and Opus). An X on the music bar stops the music.
- **Search across everything:** movies, shows, episodes, people, albums and tracks.
- **Trailers, chapters and extras:** trailers from a `Trailer`/`Trailers` folder or a
  `…-trailer` file next to the movie, otherwise the trailer from the internet in YouTube's
  embedded player (youtube-nocookie.com, loaded only when you press play). The administrator
  turns both on under *Settings › Trailers*; both are off by default. Jump to a chapter, bonus
  material from the usual folders (`Trailers`, `Featurettes` …).
- **Administration:** users, background tasks with progress and explanations, daily backup of
  the database, restoring a backup from the app. Admins see the title's folder under Details;
  the cover on the title page can be turned off per library. When creating a library,
  everything from "Edit library" can be set right away, including automatic matching for the
  first scan. Movies with several files are listed separately.
- **Playback without conversion (direct play):** the file reaches the device unchanged. The app
  plays it with a built-in playback engine, with a choice of audio track and subtitles. In the
  browser text subtitles arrive as WebVTT. Version, audio and subtitles can be chosen on the
  title page beforehand. Subtitles as separate files (`.srt`, `.ass`, `.ssa`, `.vtt` and VobSub
  `.idx`/`.sub`) are found next to the video and in a `Subs`, `Subtitles` or `Untertitel`
  folder (for shows also `Subs/<episode>/`), the language from the name or the `.idx`. The apps
  show both kinds, the browser text subtitles. In the apps, headphone buttons and the control
  centre also control the running film.
- **Favourites and playlists:** titles and songs with a heart, own playlists per account,
  lyrics (also timed from `.lrc` files or from LRCLIB), repeat one track or the list.
- **Images in the media folders** (switch, off by default): the image the app shows is saved
  next to the files under fixed names; other programs' images of the same kind are deleted.
  **Clean up library** lists files CouchOwl never reads (texts, web pages, checksums,
  programs, Windows/macOS leftovers, sample videos, unused images) and deletes only the kinds
  you tick, after two confirmations. Deleting runs as a task with progress; files that could
  not be deleted are listed with the reason, also in the log under *Running tasks*, which
  records the start, end and abort of every task. There a ring with a percentage shows how far
  a task is; running tasks can be cancelled and continue where they stopped next time. Both need write access to the media folders.
- **Music from the internet:** match albums with MusicBrainz and TheAudioDB (cover from the
  Cover Art Archive, year, genre, label, track list), field by field as for films. Picard IDs
  in the tags apply at once. Automatic matching works for albums too, with its own settings per
  music library (sources MusicBrainz, TheAudioDB and fanart.tv, minimum, lead, fields);
  uncertain albums appear in the same “Review matches” list as films and shows. An artist page shows photo, biography and background
  (TheAudioDB, fanart.tv) and all of the artist's albums. The server writes nothing into the
  music files. MusicBrainz, TheAudioDB (free test key) and LRCLIB need no key and are on by
  default; each can be switched off under Settings › Metadata sources.
- **Continue watching:** position per account, resume where you stopped, "up next" for shows,
  seen and unseen, watchlist.
- **Skip intro and credits:** the server finds them from chapters or from the theme music the
  episodes of a season share (at night or on demand). The player offers a button or skips by
  itself, and during the credits shows the next episode with a countdown.
- **Recommendations:** "Because you watched …", "More with …", "Not watched in a while", only
  from your own collection. The rows on the home page can be hidden and sorted.
- **Downloads (apps):** load movies, episodes or whole seasons in their original form to the
  device, also in the background; play without the server, progress is sent later.
- **Parental controls per account:** highest age rating, titles without rating, blocked
  libraries. Defaults for new accounts.
- **Browse the library:** filters for 4K, genre, decade, unseen and "no metadata", sorting, jump
  to a letter.
- **Sign-in page "Who's watching?":** on the home network the app shows the accounts as tiles in
  front of a wall of your titles. From outside it only asks for user name and password.
- **Appearance:** dark, OLED and light, four accent colours, and every title page takes its
  colour from its poster. Account picture, own background for the home and sign-in page,
  server name, text size.
- **Images:** cover, backdrop, logo and a cover per season from everything TMDB, TheTVDB and
  fanart.tv have, or your own file. The logo replaces the title text on the title page (can be turned
  off per account); `logo.png` or
  `clearlogo.png` in the folder (as with other providers) is read too.
- **Phone, tablet, browser:** separate layouts for phones, for tablets in portrait and for wide
  screens. The app keeps posters on the device (size adjustable, 512 MB by default) and loads
  the next rows ahead.
- **German and English.**

**What is still missing**

- TV app
- Online metadata for music (covers come from the folder or from the music file)

## Installation

The server is a Docker container and runs on any machine with Docker: NAS, home server, PC.
The ready-made image `ghcr.io/retropeter/couchowl:latest` exists for **linux/amd64** (Intel and
AMD processors). There is no image for ARM devices (Raspberry Pi, many small NAS, Macs with
Apple silicon) yet.

### With docker compose (any system)

1. Create an empty folder `config` next to [`docker-compose.yml`](docker-compose.yml).
2. In the file, set `user` to the IDs (UID:GID) of the user who owns the media (`id <user
   name>`). This user needs read and write access to `config` and to the media folders.
3. Under `volumes`, enter your own media folders: the folder on the machine on the left, the
   name under `/media` the server sees on the right.
4. Run `docker compose up -d`, open `http://<address>:7070` in the browser and create the first
   account (it is the administrator).

**Write access to the media:** in the example the media folders are mounted writable. Then the
server puts its metadata file `couchowl.json` next to the movie or show and can remove old NFO
files at the push of a button. If you don't want that, add `:ro` to the line (e.g.
`/volume1/Filme:/media/Filme:ro`). The folder is then read only, and the details stay in the
database only.

### Example: Synology NAS (Container Manager)

Requirement: DSM 7.2 or newer with **Container Manager**.

1. **Create folders:** in File Station, create a folder `couchowl` under `docker` and a folder
   `config` inside it.
2. **Find the user ID:** [`docker-compose.yml`](docker-compose.yml) contains `user: "1026:100"`.
   That is usually the first user created; check via SSH with `id <user name>`. This user needs
   read and write access to `docker/couchowl/config` and to your media folders.
3. **Enter the media folders:** in [`docker-compose.yml`](docker-compose.yml) under `volumes`,
   enter your own folders, for example `/volume1/Filme:/media/Filme`. Your folder is on the
   left, the name the server sees is on the right.
4. **Create the project:** Container Manager → Project → Create. Choose `docker/couchowl` as the
   path, "Create docker-compose.yml" as the source and paste the content of the file.
5. **Start:** afterwards `http://<NAS IP>:7070/api/v1/system` shows the version.
6. **Set up:** open `http://<NAS IP>:7070` in the browser, create the first account (it is the
   administrator) and add the media folders under "Libraries".

### Security

- Do **not expose port 7070 directly to the internet**. Use a VPN when away from home, or a
  reverse proxy with HTTPS.
- **http only locally:** the app reaches the server unencrypted via http only on the local
  network and via VPN (private IP addresses, `nas.local`, `nas.lan` …). All other addresses need
  https. Without a scheme it tries https first, then http.
- The container runs without root, with a read-only file system and without extra privileges.
  It only writes to `config` and, unless you turn it off with `:ro`, to the media folders (only
  its own `couchowl.json` files and removing old NFO files).
- **Sign-in protection:** after 10 failed attempts within 15 minutes the sender is blocked, an
  account itself after 50 failed attempts within one hour.
- **Behind a reverse proxy**, enable `COUCHOWL_TRUSTED_PROXIES=172.16.0.0/12` in
  `docker-compose.yml`.
- **Home network only:** with `COUCHOWL_NETWORK=lan` the server only serves devices from private
  networks (home network, VPN).
- **Accounts on the sign-in page:** the server shows the tiles with account names and the wall
  of titles only to devices on the home network. Both can be switched off in the settings.
- The folder `config` contains the database and belongs in your backup.

### Conversion during playback

The server only converts when a device cannot play a file or a smaller version is wanted. If a
device can play the file, it arrives unchanged (direct play). Audio and repacking cost hardly
any computing power. Re-encoding the picture is expensive: a NAS without a graphics unit will
not manage 4K smoothly. In the browser you can pick the audio track, the quality and burned-in
image subtitles; a title's cover and backdrop, and a cover per season, can be chosen from
everything TMDB, TheTVDB and fanart.tv offer, or uploaded.

Settings in `docker-compose.yml`:

- `COUCHOWL_TRANSCODES=2`: how many pictures the server re-encodes at the same time at most.
- `COUCHOWL_HWACCEL=vaapi`: Intel graphics (Quick Sync included) or AMD does the encoding. Pass the
  device into the container (`devices: - /dev/dri:/dev/dri`) and give the container the group
  that owns the device (`group_add`).
- `COUCHOWL_HWACCEL=nvenc`: an Nvidia card, with the NVIDIA Container Toolkit.

If the graphics unit does not encode at start-up, the processor does the work and the log says
so. HDR is mapped to a normal picture when re-encoding. Dolby Vision without an HDR10 part
(profile 5) looks wrong then.

## Privacy

**The app** only talks to your own server. No ads, no usage analytics, no crash reports.

**The server** collects no data for third parties. It only goes online to the metadata
sources: to TMDB, TheTVDB, OMDb and fanart.tv if the administrator has entered keys for them,
and to MusicBrainz, the Cover Art Archive, TheAudioDB and LRCLIB while they are switched on
(default: on, once there is a music library). It sends the title or ID of a movie or show, for
music the album, artist and track name, and fetches texts and images. The images are then served by
your own server; the app loads nothing from other hosts. The only exception are YouTube
trailers if the administrator turns them on: only when you press play does the player load
from youtube-nocookie.com. On every sign-in and every failed attempt it writes user name and IP address to its
log; the entries stay as long as Docker keeps the container log. For "Made for you" the server
remembers per account which tracks were played; this stays in its database. The app keeps
posters and images in its cache on the device; in the settings it can be made smaller, turned
off and cleared.

## Build (GitHub Actions)

All builds start only with a new version: publishing a release creates the tag `vX.Y.Z` and
triggers them together.

`.github/workflows/docker.yml` builds the server image. Before that, `cargo clippy` (warnings
count as errors) and `cargo test` run. The image is published as `ghcr.io/retropeter/couchowl`
with `latest` and the version number.

`android-release.yml` builds the signed APK and attaches it with a checksum to the release.

`ios.yml` builds an unsigned IPA for testing. `ios-store.yml` builds the signed IPA and uploads
it to TestFlight.

Keys and certificates are stored as repository secrets on GitHub, never in the repo.

## Building yourself

You need [Rust](https://rustup.rs) (stable), [Flutter](https://flutter.dev) (stable) and
FFmpeg: `ffprobe` for the technical data of the files, `ffmpeg` for conversion.

```
cd app
flutter build web --release --no-web-resources-cdn
cd ../server
cargo test
COUCHOWL_WEB=../app/build/web COUCHOWL_MEDIA=/path/to/your/media cargo run --release
```

The server then runs on `http://localhost:7070`. Configurable via environment variables:
`COUCHOWL_DATA` (data folder), `COUCHOWL_MEDIA` (folder with the media, default `/media`),
`COUCHOWL_BIND` (address and port, default `0.0.0.0:7070`), `COUCHOWL_TRUSTED_PROXIES`,
`COUCHOWL_NETWORK` (see Security) and `COUCHOWL_WEB` (folder of the web interface).

Android app (APK): `cd app && flutter build apk --release`.

Tests of the app: `cd app && flutter test`.

## Project layout

```
server/src/lib.rs          all routes of the API
server/src/scan.rs         reading folders: movies, shows, seasons, episodes
server/src/library.rs      scanning a library into the database
server/src/nfo.rs          reading other providers' NFO files
server/src/probe.rs        technical data of a file via ffprobe
server/src/color.rs        colour of a title from its poster
server/src/meta/           TMDB, TheTVDB, OMDb, fanart.tv, MusicBrainz, TheAudioDB, LRCLIB
server/src/sidecar.rs      the own metadata file couchowl.json
server/src/subs.rs         subtitles as separate files next to the video
server/src/music.rs        scanning music and grouping it into albums
server/src/routes/         sign-in page, libraries, titles, playback, users, matching,
                           search, music, tasks, backups, trailers
server/migrations/         database structure
server/tests/              tests of the API
app/lib/core/              connection to the server, sign-in, data model
app/lib/pages/             pages of the app, including the player
app/lib/theme/skin.dart    colours and appearances
docs/                      logo, screenshots, technical notes
testdata/                  sample files for the tests
```

More on the current state and the interfaces is in [`docs/Technik.md`](docs/Technik.md)
(German).

## Purpose

CouchOwl is a free, non-commercial open-source project, without ads and without in-app
purchases. CouchOwl ships no content: it only plays what you own yourself and put on your
server. Please report bugs via the [issues](https://github.com/RetroPeter/CouchOwl/issues).

## Support

CouchOwl is free. If you would like to support the project, I am happy about a coffee.

<p align="center"><a href="https://www.buymeacoffee.com/RetroPeter"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" height="60" width="217"></a></p>

## License

© 2026 Peter Schäfer (RetroPeter) · [www.RetroPeter.de](https://www.RetroPeter.de)

CouchOwl is free software under the
[GNU Affero General Public License v3.0](LICENSE) (AGPL-3.0). Details are in
[`NOTICE.md`](NOTICE.md).

**Name and logo:** "CouchOwl", the logo with the owl on the sofa and the app icon are excluded
(AGPL-3.0, section 7 c and e): anyone who redistributes CouchOwl must use their own name and
logo and must not present their version as the original.

Third-party components keep their own licences (overview in [`NOTICE.md`](NOTICE.md)).
