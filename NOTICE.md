# NOTICE

CouchOwl
© 2026 Peter Schäfer (RetroPeter) · www.RetroPeter.de · info@retropeter.de

Lizenz: GNU Affero General Public License v3.0 (AGPL-3.0), siehe `LICENSE`.
License: GNU Affero General Public License v3.0 (AGPL-3.0), see `LICENSE`.

## Name und Logo / Name and logo

„CouchOwl“, das Logo mit der Eule auf dem Sofa und das App-Symbol sind nach AGPL-3.0 Abschnitt 7 c
und e von der Lizenz ausgenommen. Weitergegebene Fassungen müssen einen eigenen Namen und
ein eigenes Logo verwenden und dürfen nicht als das Original ausgegeben werden.

"CouchOwl", the logo with the owl on the sofa and the app icon are excluded under AGPL-3.0
section 7 c and e. Redistributed versions must use their own name and logo and must not
be presented as the original.

## Bestandteile Dritter / Third-party components

| Bestandteil / Component | Lizenz / License |
| --- | --- |
| Rust-Bibliotheken des Servers / Rust libraries of the server (axum, tokio, sqlx, serde, image, argon2, roxmltree, reqwest, rustls, tokio-util, futures-util u. a.) | MIT, Apache-2.0, BSD, ISC, Zlib, Unicode-3.0 (je Paket, siehe `cargo metadata` / per package) |
| SQLite (in den Server eingebaut / bundled) | Public Domain |
| Schrift Manrope in der App / Manrope font in the app (`app/assets/licenses`) | SIL Open Font License 1.1 |
| Emojis der Kontobilder, Auszug aus Noto Color Emoji / account picture emojis, subset of Noto Color Emoji (`app/assets/licenses`) | SIL Open Font License 1.1 |
| Schrift Fredoka im Schriftzug des Logos, als Formen / Fredoka font in the wordmark of the logo, as outlines | SIL Open Font License 1.1 |
| media_kit (Abspielen in der App / playback in the app) | MIT |
| mpv (libmpv) und FFmpeg, von media_kit mitgeliefert / shipped by media_kit (`media_kit_libs_video`) | je nach Bau LGPL-2.1 oder neuer bzw. GPL-2.0 oder neuer / depending on the build LGPL-2.1-or-later or GPL-2.0-or-later |
| FFmpeg (ffmpeg, ffprobe) samt Bibliotheken und den Treibern für VAAPI (Intel, Mesa für AMD) aus Debian 13 im Docker-Image des Servers / FFmpeg (ffmpeg, ffprobe) with its libraries and the VAAPI drivers (Intel, Mesa for AMD) from Debian 13 in the server's Docker image | GPL-2.0 oder neuer und die Lizenzen der einzelnen Bibliotheken; Quelltexte bei Debian (`apt-get source ffmpeg`) / GPL-2.0-or-later and the licences of the individual libraries; sources at Debian |
| Flutter und Dart-Pakete der App / Flutter and Dart packages of the app (dio, shared_preferences, flutter_secure_storage, package_info_plus, url_launcher, file_selector, webview_flutter u. a.) | BSD-3-Clause, MIT, Apache-2.0 (je Paket / per package, siehe `pubspec.lock`) |

## Metadaten-Quellen / Metadata sources

Dieses Produkt nutzt die Schnittstelle von TMDB, ist aber weder von TMDB unterstützt noch
zertifiziert. Metadaten stammen außerdem von TheTVDB, OMDb und fanart.tv, sofern der
Betreiber eines Servers dafür Schlüssel einträgt, und für Musik von MusicBrainz, dem Cover Art
Archive, TheAudioDB und LRCLIB. Die Inhalte dieser Dienste gehören nicht zu CouchOwl und
unterliegen deren Bedingungen.

This product uses the TMDB API but is not endorsed or certified by TMDB. Metadata is also
provided by TheTVDB, OMDb and fanart.tv if the operator of a server enters keys for them, and
for music by MusicBrainz, the Cover Art Archive, TheAudioDB and LRCLIB. The content of these
services is not part of CouchOwl and is subject to their terms.
