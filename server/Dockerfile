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
RUN cargo build --release --locked && cp target/release/couchowl /couchowl

# distroless: nur glibc und Zertifikate, kein Paketmanager, keine Shell.
FROM gcr.io/distroless/cc-debian12:nonroot
COPY --from=build /couchowl /couchowl
COPY --from=web /app/build/web /web
ENV COUCHOWL_DATA=/config \
    COUCHOWL_MEDIA=/media \
    COUCHOWL_WEB=/web \
    COUCHOWL_BIND=0.0.0.0:7070
EXPOSE 7070
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 CMD ["/couchowl", "healthcheck"]
ENTRYPOINT ["/couchowl"]
