# Baut den Server samt Weboberfläche und packt beides in ein minimales Image ohne Shell.
# Kontext ist das Wurzelverzeichnis des Repos: docker build -f server/Dockerfile .

# Flutter fest auf die Version, mit der die App entwickelt wird (pubspec.lock passt dazu)
FROM debian:bookworm-slim AS web
ARG FLUTTER_VERSION=3.50.3
RUN apt-get update && apt-get install -y --no-install-recommends git curl unzip xz-utils ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git /flutter
ENV PATH="/flutter/bin:$PATH"
RUN flutter --disable-analytics && flutter config --no-cli-animations && flutter precache --web
WORKDIR /app
COPY app/pubspec.yaml app/pubspec.lock ./
RUN flutter pub get
COPY app ./
# Ohne CDN: Schriften und CanvasKit kommen vom eigenen Server, nichts von Google
RUN flutter build web --release --no-web-resources-cdn --no-wasm-dry-run

FROM rust:1-bookworm AS build
WORKDIR /src
# Abhängigkeiten zuerst holen, damit sie im Cache bleiben, solange sich Cargo.lock nicht ändert.
COPY server/Cargo.toml server/Cargo.lock ./
RUN mkdir src && echo "fn main() {}" > src/main.rs && touch src/lib.rs && cargo fetch --locked
COPY server/migrations migrations
COPY server/src src
# Der Schlüssel des Projekts für TheTVDB kommt beim Bauen als Geheimnis dazu und steht nur
# im fertigen Programm, in keiner Schicht des Abbilds. Ohne ihn baut alles genauso; dann
# trägt der Verwalter einen eigenen Schlüssel in den Einstellungen ein.
RUN --mount=type=secret,id=tvdb_key,required=false \
    COUCHOWL_TVDB_KEY="$(cat /run/secrets/tvdb_key 2>/dev/null || true)" \
    cargo build --release --locked && cp target/release/couchowl /couchowl

# ffprobe liest die technischen Daten der Dateien, ffmpeg wandelt beim Abspielen um, was ein
# Gerät nicht kann. Beide kommen aus Debian, samt allen Bibliotheken, die sie laden; so
# bleibt das Abbild unten ohne Shell und Paketmanager. Die Treiber für Intel-Grafik
# (VAAPI, darüber auch Quick Sync) und für AMD lädt ffmpeg erst bei Bedarf, deshalb stehen
# sie eigens da.
# Die Grundbibliotheken (glibc, libgcc, libstdc++) bringt das Abbild unten selbst mit.
FROM debian:bookworm-slim AS ffmpeg
RUN apt-get update && apt-get install -y --no-install-recommends \
        ffmpeg intel-media-va-driver i965-va-driver mesa-va-drivers \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /out/lib /out/dri \
    && cp -L /usr/lib/x86_64-linux-gnu/dri/iHD_drv_video.so /usr/lib/x86_64-linux-gnu/dri/i965_drv_video.so \
          /usr/lib/x86_64-linux-gnu/dri/radeonsi_drv_video.so /out/dri/ \
    && ldd /usr/bin/ffmpeg /usr/bin/ffprobe /out/dri/*.so | awk '$3 ~ /^\// {print $3}' | sort -u \
       | grep -Ev '/(libc|libm|libdl|libpthread|librt|libresolv|libgcc_s|libstdc\+\+)\.so' \
       | xargs -I{} cp -L {} /out/lib/ \
    && cp /usr/bin/ffmpeg /usr/bin/ffprobe /out/

# distroless: nur glibc und Zertifikate, kein Paketmanager, keine Shell.
FROM gcr.io/distroless/cc-debian12:nonroot
COPY --from=ffmpeg /out/ffprobe /out/ffmpeg /usr/bin/
COPY --from=ffmpeg /out/lib /opt/ffmpeg/lib
COPY --from=ffmpeg /out/dri /opt/ffmpeg/dri
COPY --from=build /couchowl /couchowl
COPY --from=web /app/build/web /web
# Nur die Bibliotheken von ffmpeg liegen dort; der Server selbst braucht keine davon
ENV LD_LIBRARY_PATH=/opt/ffmpeg/lib \
    LIBVA_DRIVERS_PATH=/opt/ffmpeg/dri \
    COUCHOWL_DATA=/config \
    COUCHOWL_MEDIA=/media \
    COUCHOWL_WEB=/web \
    COUCHOWL_BIND=0.0.0.0:7070
EXPOSE 7070
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 CMD ["/couchowl", "healthcheck"]
ENTRYPOINT ["/couchowl"]
