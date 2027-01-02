pub mod access;
pub mod auth;
pub mod cleanup;
pub mod color;
pub mod config;
pub mod error;
pub mod library;
pub mod media_images;
pub mod memory;
pub mod meta;
pub mod music;
pub mod netguard;
pub mod nfo;
pub mod probe;
pub mod rename;
pub mod routes;
pub mod scan;
pub mod segments;
pub mod sidecar;
pub mod state;
pub mod subs;
pub mod tasklog;
pub mod throttle;
pub mod thumbs;
pub mod transcode;
pub mod wall;
pub mod web;

use axum::Router;
use axum::http::{HeaderValue, header};
use axum::routing::{delete, patch};
use axum::routing::{get, post, put};
use routes::{
    backups, libraries, login_page, metadata, own_images, playback, search, system, tasks, titles,
    trailers, users,
};
use tower_http::set_header::SetResponseHeaderLayer;

/// An diesem Namen unter `/system` erkennt die App den Server (dort `Api.serverName`).
pub const NAME: &str = "CouchOwl";

pub fn now() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_or(0, |d| d.as_secs() as i64)
}

pub fn app(state: state::AppState) -> Router {
    let api = Router::new()
        .route("/system", get(system::info))
        .route("/system/setup", post(system::setup))
        .route("/system/login-page", get(login_page::public))
        .route("/system/login-page/background", get(login_page::background))
        .route(
            "/system/login-page/avatars/{username}",
            get(login_page::avatar),
        )
        .route(
            "/settings/login-page/background",
            put(own_images::put_login_background)
                .delete(own_images::delete_login_background)
                .layer(axum::extract::DefaultBodyLimit::max(own_images::MAX_UPLOAD)),
        )
        .route(
            "/me/avatar",
            put(own_images::put_avatar)
                .layer(axum::extract::DefaultBodyLimit::max(own_images::MAX_UPLOAD)),
        )
        .route("/me/avatar/preset", put(own_images::put_avatar_preset))
        .route(
            "/me/background",
            get(own_images::get_background)
                .put(own_images::put_background)
                .delete(own_images::delete_background)
                .layer(axum::extract::DefaultBodyLimit::max(own_images::MAX_UPLOAD)),
        )
        .route("/users/{id}/avatar", get(own_images::get_avatar))
        .route(
            "/settings/user-defaults",
            get(users::get_defaults).put(users::put_defaults),
        )
        .route(
            "/settings/login-page",
            get(login_page::get_settings).put(login_page::put_settings),
        )
        .route(
            "/system/login-page/wall/{index}",
            get(login_page::wall_image),
        )
        .route("/libraries", get(libraries::list).post(libraries::create))
        .route("/libraries/folders", get(libraries::folders))
        .route(
            "/libraries/{id}",
            put(libraries::update).delete(libraries::delete),
        )
        .route("/libraries/{id}/scan", post(libraries::scan))
        .route("/libraries/{id}/skipped", get(libraries::skipped))
        .route("/libraries/{id}/multi-file", get(libraries::multi_file))
        .route(
            "/libraries/{id}/auto-match",
            get(routes::auto_match::get_settings).put(routes::auto_match::put_settings),
        )
        .route("/auto-match/review", get(routes::auto_match::review))
        .route(
            "/auto-match/defaults",
            get(routes::auto_match::default_settings),
        )
        .route(
            "/auto-match/review/{title}/accept",
            post(routes::auto_match::accept),
        )
        .route(
            "/auto-match/review/albums/{id}/accept",
            post(routes::auto_match::accept_album),
        )
        .route("/titles/{id}/auto-never", put(routes::auto_match::never))
        .route(
            "/music/albums/{id}/auto-never",
            put(routes::auto_match::never_album),
        )
        .route("/titles", get(titles::list))
        .route(
            "/titles/{id}",
            get(titles::get_one).patch(metadata::edit_title),
        )
        .route(
            "/titles/{id}/match",
            get(metadata::match_search).post(metadata::match_apply),
        )
        .route(
            "/titles/{id}/match/{source}/{remote}",
            get(metadata::match_preview),
        )
        .route("/titles/{id}/metadata-file", post(metadata::write_file))
        .route("/episodes/{id}", patch(metadata::edit_episode))
        .route(
            "/settings/metadata",
            get(metadata::get_sources).put(metadata::put_sources),
        )
        .route("/settings/metadata/test", post(metadata::test_sources))
        .route(
            "/settings/trailers",
            get(trailers::get_settings).put(trailers::put_settings),
        )
        .route("/meta/image", get(metadata::remote_image))
        .route("/images/{name}", get(metadata::stored_image))
        .route(
            "/settings/media-images",
            get(routes::maintenance::get_media_images).put(routes::maintenance::put_media_images),
        )
        .route(
            "/settings/media-images/preview",
            get(routes::maintenance::media_images_preview),
        )
        .route(
            "/maintenance/cleanup",
            get(routes::maintenance::cleanup_preview).post(routes::maintenance::cleanup_delete),
        )
        .route(
            "/maintenance/cleanup/result",
            get(routes::maintenance::cleanup_result),
        )
        .route("/rename", get(routes::rename::overview))
        .route("/rename/scan", post(routes::rename::scan))
        .route(
            "/rename/options",
            get(routes::rename::options).put(routes::rename::set_options),
        )
        .route("/rename/titles/{id}", get(routes::rename::title))
        .route("/rename/run", post(routes::rename::start))
        .route("/rename/runs", get(routes::rename::runs))
        .route("/rename/runs/{id}/undo", post(routes::rename::undo))
        .route("/rename/runs/{id}/log", get(routes::rename::log))
        .route("/maintenance/nfo", get(metadata::nfo_preview))
        .route("/maintenance/nfo/delete", post(metadata::nfo_delete))
        .route(
            "/titles/{id}/images",
            get(routes::pictures::list).post(routes::pictures::pick),
        )
        .route(
            "/titles/{id}/images/upload",
            post(routes::pictures::upload).layer(axum::extract::DefaultBodyLimit::max(
                meta::images::MAX_BYTES,
            )),
        )
        .route(
            "/titles/{id}/seasons/{season}/cover",
            get(routes::pictures::season_cover),
        )
        .route("/people", get(routes::pictures::person))
        .route("/search", get(search::search))
        .route("/music/albums", get(routes::music::albums))
        .route("/music/albums/{id}", get(routes::music::album))
        .route("/music/albums/{id}/cover", get(routes::music::cover))
        .route(
            "/music/albums/{id}/match",
            get(routes::album_match::search).post(routes::album_match::apply),
        )
        .route(
            "/music/albums/{id}/match/{source}/{remote}",
            get(routes::album_match::preview),
        )
        .route("/music/artist", get(routes::music::artist))
        .route("/music/artist/image", get(routes::music::artist_image))
        .route("/tracks/{id}/stream", get(routes::music::stream))
        .route("/tracks/{id}/ticket", post(playback::track_ticket))
        .route("/extras/{id}/stream", get(titles::extra_stream))
        .route("/extras/{id}/ticket", post(playback::extra_ticket))
        .route("/tasks", get(tasks::list))
        .route("/tasks/log", get(tasks::log))
        .route("/tasks/{name}/cancel", post(tasks::cancel))
        .route("/tasks/{name}", post(tasks::run))
        .route(
            "/settings/segments",
            get(tasks::get_segment_schedule).put(tasks::put_segment_schedule),
        )
        .route("/backups", get(backups::list).post(backups::create))
        .route("/backups/{name}", delete(backups::delete))
        .route("/backups/{name}/restore", post(backups::restore))
        .route("/titles/{id}/poster", get(titles::poster))
        .route("/titles/{id}/backdrop", get(titles::backdrop))
        .route(
            "/titles/{id}/logo",
            get(titles::logo).delete(routes::pictures::remove_logo),
        )
        .route("/episodes/{id}/thumb", get(titles::episode_thumb))
        .route("/files/{id}/stream", get(titles::stream))
        .route("/files/{id}/download", get(routes::download::file))
        .route("/files/{id}/download-link", post(routes::download::link))
        .route("/files/{id}/transcode", get(routes::transcode::stream))
        .route(
            "/files/{id}/subtitles/{n}",
            get(routes::transcode::subtitle),
        )
        .route(
            "/files/{id}/subtitles/{n}/{name}",
            get(routes::transcode::subtitle_file),
        )
        .route("/files/{id}/ticket", post(playback::ticket))
        .route("/files/{id}/progress", put(playback::put_progress))
        .route("/titles/{id}/seen", put(playback::put_seen))
        .route("/titles/{id}/watchlist", put(playback::put_watchlist))
        .route(
            "/titles/{id}/favorite",
            put(routes::lists::put_title_favorite),
        )
        .route(
            "/tracks/{id}/favorite",
            put(routes::lists::put_track_favorite),
        )
        .route("/tracks/{id}/lyrics", get(routes::music::lyrics))
        .route("/music/favorites", get(routes::lists::favorite_tracks))
        .route("/music/mixes", get(routes::mixes::list))
        .route("/music/mixes/{kind}", get(routes::mixes::one))
        .route("/tracks/{id}/played", post(routes::mixes::played))
        .route(
            "/music/playlists",
            get(routes::lists::playlists).post(routes::lists::create_playlist),
        )
        .route(
            "/music/playlists/{id}",
            get(routes::lists::playlist)
                .patch(routes::lists::rename_playlist)
                .delete(routes::lists::delete_playlist),
        )
        .route(
            "/music/playlists/{id}/tracks",
            post(routes::lists::add_track),
        )
        .route(
            "/music/playlists/{id}/tracks/{index}",
            delete(routes::lists::remove_track),
        )
        .route("/continue", get(playback::continue_watching))
        .route("/recommendations", get(routes::recommend::get))
        .route("/continue/{id}", delete(playback::remove_continue))
        .route("/auth/login", post(auth::login))
        .route("/auth/refresh", post(auth::refresh))
        .route("/auth/logout", post(auth::logout))
        .route("/me", get(users::me).patch(users::update_me))
        .route("/me/password", put(users::change_password))
        .route(
            "/me/preferences",
            get(users::get_preferences)
                .put(users::put_preferences)
                .patch(users::patch_preferences),
        )
        .route("/users", get(users::list).post(users::create))
        .route(
            "/users/{id}",
            get(users::get_one)
                .patch(users::update)
                .delete(users::delete),
        )
        // Unbekannte Schnittstellen-Pfade sind ein Fehler, nicht die Weboberfläche
        .fallback(|| async { error::ApiError::not_found("not_found") });

    let web_dir = state.cfg.web_dir.clone();
    Router::new()
        // Antworten mit Tokens und persönlichen Daten nirgends zwischenspeichern
        .nest(
            "/api/v1",
            api.layer(SetResponseHeaderLayer::if_not_present(
                header::CACHE_CONTROL,
                HeaderValue::from_static("no-store"),
            )),
        )
        .fallback_service(web::service(&web_dir))
        .layer(axum::middleware::map_response(error::normalize_response))
        .layer(axum::middleware::from_fn_with_state(
            state.clone(),
            netguard::middleware,
        ))
        .layer(SetResponseHeaderLayer::if_not_present(
            header::X_CONTENT_TYPE_OPTIONS,
            HeaderValue::from_static("nosniff"),
        ))
        .layer(SetResponseHeaderLayer::if_not_present(
            header::X_FRAME_OPTIONS,
            HeaderValue::from_static("DENY"),
        ))
        .layer(SetResponseHeaderLayer::if_not_present(
            header::REFERRER_POLICY,
            HeaderValue::from_static("no-referrer"),
        ))
        .layer(tower_http::trace::TraceLayer::new_for_http())
        .with_state(state)
}
