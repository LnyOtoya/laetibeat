use std::collections::{HashMap, HashSet};
use std::env;
use std::fs;
use std::io::Write;
use std::net::SocketAddr;
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::{Duration, Instant};

use axum::extract::{DefaultBodyLimit, Path as AxumPath, Query, State};
use axum::http::{header::AUTHORIZATION, Method, StatusCode};
use axum::middleware::{self, Next};
use axum::response::{IntoResponse, Response};
use axum::routing::{delete, get, post};
use axum::{Json, Router};
use base64::engine::general_purpose::STANDARD as BASE64;
use base64::Engine;
use laetibeat_host_cache::{cache_response, CacheConfig, DiskCache};
use qqmusic_api::models::base::{photo_new_cover_url, CoverSize, Song};
use qqmusic_api::models::login::{QrCode, QrCodeLoginEvent, QrLoginType};
use qqmusic_api::models::private_message::{PrivateMessageInfo, PrivateMessageUser};
use qqmusic_api::models::recommend::{RecommendNiche, RecommendShelf};
use qqmusic_api::models::search::{AlbumSearch, SingerSearch, SongListSearch};
use qqmusic_api::models::singer::{AlbumBrief, SimilarSinger};
use qqmusic_api::models::songlist::GetSonglistDetailResponse;
use qqmusic_api::models::user::{
    RelationUser, UserFavAlbumItem, UserFavSonglistItem, UserPlaylistSummary,
};
use qqmusic_api::modules::private_message::{
    MessageListOptions, SendMessageOptions, SessionListOptions,
};
use qqmusic_api::modules::search::{SearchOptions, SearchType};
use qqmusic_api::modules::singer::OrderType;
use qqmusic_api::modules::song::Quality;
use qqmusic_api::modules::songlist::SonglistDetailOptions;
use qqmusic_api::{Client, Credential};
use serde::Deserialize;
use serde_json::{json, Value};
use subtle::ConstantTimeEq;
use tokio::net::TcpListener;
use tokio::sync::Mutex;

const LISTEN_PREFIX: &str = "LAETIBEAT_MUSICAPI_LISTEN=";
const DEFAULT_ADDR: &str = "127.0.0.1:0";
const DEFAULT_DATA_DIR: &str = ".laetibeat-qq";
const LIKE_DIRID: i64 = 201;
const LIKED_PLAYLIST_ID: &str = "liked";
const SONG_SHELF_PREFIX: &str = "songshelf:";

struct HostState {
    client: Client,
    image_client: reqwest::Client,
    cache: Arc<DiskCache>,
    token: String,
    credential_path: PathBuf,
    qr_sessions: Mutex<HashMap<String, QrCode>>,
}

type SharedState = Arc<HostState>;
type ApiResult = Result<Json<Value>, (StatusCode, Json<Value>)>;

#[tokio::main]
async fn main() {
    tracing_subscriber::fmt()
        .with_env_filter(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| "laetibeat_qq_host=info".into()),
        )
        .with_writer(std::io::stderr)
        .init();

    if let Err(error) = run().await {
        eprintln!("laetibeat qq host: {error}");
        std::process::exit(1);
    }
}

async fn run() -> Result<(), Box<dyn std::error::Error>> {
    let data_dir = PathBuf::from(
        env_first(&["LAETIBEAT_QQ_DATA_DIR", "LAETIBEAT_MUSICAPI_DATA_DIR"])
            .unwrap_or_else(|| DEFAULT_DATA_DIR.to_string()),
    );
    fs::create_dir_all(&data_dir)?;

    let credential_path = data_dir.join("credential.json");
    let device_path = data_dir.join("device.json");
    let cache_dir = data_dir.join("cache");
    fs::create_dir_all(&cache_dir)?;

    let mut builder = Client::builder().device_path(device_path);
    if let Ok(text) = fs::read_to_string(&credential_path) {
        match Credential::from_json_str(&text) {
            Ok(credential) => {
                tracing::info!("loaded QQ credential for musicid={}", credential.musicid);
                builder = builder.credential(credential);
            }
            Err(error) => tracing::warn!("cannot parse credential.json: {error}"),
        }
    }
    let client = builder.build()?;

    let image_client = reqwest::Client::builder()
        .user_agent(
            "Mozilla/5.0 (Linux; Android 16) AppleWebKit/537.36 \
             (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36",
        )
        .timeout(Duration::from_secs(20))
        .build()?;

    let token = env_first(&["LAETIBEAT_QQ_TOKEN", "LAETIBEAT_MUSICAPI_TOKEN"]).unwrap_or_default();
    let addr: SocketAddr = env_first(&["LAETIBEAT_QQ_ADDR", "LAETIBEAT_MUSICAPI_ADDR"])
        .unwrap_or_else(|| DEFAULT_ADDR.to_string())
        .parse()?;
    if token.is_empty() && !addr.ip().is_loopback() {
        return Err("refusing to listen on a non-loopback address without a token".into());
    }

    let state = Arc::new(HostState {
        client,
        image_client,
        cache: Arc::new(DiskCache::new(cache_dir)),
        token,
        credential_path,
        qr_sessions: Mutex::new(HashMap::new()),
    });
    let cache_config = Arc::new(CacheConfig {
        cache: Arc::clone(&state.cache),
        should_cache: should_cache_request,
    });

    let app = Router::new()
        .route("/laetibeat/health", get(health))
        .route("/api/v1/image", get(image_proxy))
        .route("/laetibeat/cache/clear", post(clear_cache))
        .route("/api/v1/music/search", get(search))
        .route("/api/v1/music/url", get(song_url))
        .route("/api/v1/music/lyric", get(lyric))
        .route("/api/v1/login/qr", get(qr_create))
        .route("/api/v1/login/qr/status", get(qr_status))
        .route("/api/v1/music/qualities", get(qualities))
        .route("/api/v1/system/qr_login/{source}", post(qr_create_compat))
        .route("/api/v1/system/qr_login/{source}", get(qr_status_compat))
        .route("/laetibeat/system/platforms", get(platforms))
        .route("/laetibeat/system/platforms/{source}", delete(logout))
        .route("/api/v1/home/feed", get(home_feed))
        .route("/api/v1/recommend/daily/songs", get(daily_songs))
        .route("/api/v1/recommend/daily/playlists", get(daily_playlists))
        .route("/api/v1/personal/fm", get(personal_fm))
        .route("/api/v1/recommend/intelligence", get(intelligence))
        .route("/api/v1/music/similar", get(similar_songs))
        .route("/api/v1/playlist/radar", get(radar_playlists))
        .route("/api/v1/playlist/detail", get(playlist_detail))
        .route("/api/v1/playlist/meta", get(playlist_meta))
        .route("/api/v1/playlist/user", get(user_playlists))
        .route("/api/v1/playlist/status", get(playlist_favorite_status))
        .route("/api/v1/playlist/subscribe", post(set_playlist_favorite))
        .route("/api/v1/playlist/create", post(create_playlist))
        .route("/api/v1/playlist/update", post(unsupported_playlist_update))
        .route("/api/v1/playlist/delete", post(delete_playlist))
        .route("/api/v1/playlist/tracks", post(set_playlist_tracks))
        .route("/api/v1/playlist/recommend", get(recommend_playlists))
        .route("/api/v1/album/detail", get(album_detail))
        .route("/api/v1/album/meta", get(album_meta))
        .route("/api/v1/album/sublist", get(album_sublist))
        .route("/api/v1/album/status", get(album_favorite_status))
        .route("/api/v1/album/subscribe", post(set_album_favorite))
        .route("/api/v1/album/newest", get(album_newest))
        .route("/api/v1/album/new", get(album_new))
        .route("/api/v1/user/profile", get(user_profile))
        .route("/api/v1/user/detail", get(user_detail))
        .route("/api/v1/user/playlists", get(user_profile_playlists))
        .route("/api/v1/user/follows", get(user_follows))
        .route("/api/v1/user/followers", get(user_followers))
        .route("/api/v1/user/follow", post(set_user_follow))
        .route("/api/v1/user/artist", get(user_artist))
        .route("/api/v1/user/level", get(user_level))
        .route("/api/v1/user/music-gene", get(music_gene))
        .route("/api/v1/user/liked/songs", get(liked_song_ids))
        .route("/api/v1/user/like", post(set_song_liked))
        .route("/api/v1/user/recent/songs", get(empty_songs))
        .route("/api/v1/user/recent/playlists", get(empty_playlists))
        .route("/api/v1/user/recent/albums", get(empty_albums))
        .route("/api/v1/user/recent/artists", get(empty_artists))
        .route("/api/v1/user/scrobble", post(unsupported_scrobble))
        .route("/api/v1/artist/sublist", get(artist_sublist))
        .route("/api/v1/artist/follow", post(set_artist_follow))
        .route("/api/v1/artist/detail", get(artist_detail))
        .route("/api/v1/artist/follow/count", get(artist_follow_count))
        .route("/api/v1/artist/top/songs", get(artist_top_songs))
        .route("/api/v1/artist/songs", get(artist_songs))
        .route("/api/v1/artist/albums", get(artist_albums))
        .route("/api/v1/artist/desc", get(artist_desc))
        .route("/api/v1/artist/similar", get(similar_artists))
        .route("/api/v1/msg/private/history", get(private_message_history))
        .route("/api/v1/msg/private/send", post(send_private_message))
        .route("/api/v1/msg/private/share", post(share_private_message))
        .route("/api/v1/ranking/toplists", get(top_lists))
        .route("/api/v1/ranking/toplist", get(top_list_songs))
        .route("/api/v1/ranking/hot", get(hot_songs))
        .layer(DefaultBodyLimit::max(4 * 1024 * 1024))
        .layer(middleware::from_fn(log_request))
        .layer(middleware::from_fn_with_state(
            Arc::clone(&cache_config),
            cache_response,
        ))
        .layer(middleware::from_fn_with_state(
            Arc::clone(&state),
            authorize,
        ))
        .with_state(state);

    let listener = TcpListener::bind(addr).await?;
    let actual = listener.local_addr()?;
    println!("{LISTEN_PREFIX}{actual}");
    std::io::stdout().flush()?;
    tracing::info!("QQ host listening on http://{actual}");

    spawn_parent_watchdog();
    axum::serve(listener, app)
        .with_graceful_shutdown(shutdown_signal())
        .await?;
    Ok(())
}

async fn health(State(state): State<SharedState>) -> ApiResult {
    Ok(Json(json!({
        "status": "ok",
        "source": "qq",
        "logged_in": state.client.credential().is_valid(),
    })))
}

#[derive(Debug, Deserialize)]
struct ImageParams {
    url: String,
}

fn is_allowed_image_url(raw: &str) -> bool {
    let Ok(url) = reqwest::Url::parse(raw) else {
        return false;
    };
    if url.scheme() != "https" {
        return false;
    }
    let Some(host) = url.host_str() else {
        return false;
    };
    const SUFFIXES: &[&str] = &["gtimg.cn", "qq.com", "qpic.cn", "qlogo.cn"];
    SUFFIXES
        .iter()
        .any(|suffix| host == *suffix || host.ends_with(&format!(".{suffix}")))
}

async fn image_proxy(
    State(state): State<SharedState>,
    Query(params): Query<ImageParams>,
) -> Result<Response, (StatusCode, Json<Value>)> {
    if !is_allowed_image_url(&params.url) {
        return Err(api_error(StatusCode::BAD_REQUEST, "unsupported image url"));
    }
    let upstream = state
        .image_client
        .get(&params.url)
        .header(axum::http::header::REFERER, "https://y.qq.com/")
        .send()
        .await
        .map_err(|error| {
            api_error(
                StatusCode::BAD_GATEWAY,
                format!("image fetch failed: {error}"),
            )
        })?;
    let status = upstream.status();
    if !status.is_success() {
        return Err(api_error(
            StatusCode::BAD_GATEWAY,
            format!("image upstream returned {status}"),
        ));
    }
    let content_type = upstream
        .headers()
        .get(axum::http::header::CONTENT_TYPE)
        .cloned();
    let bytes = upstream.bytes().await.map_err(|error| {
        api_error(
            StatusCode::BAD_GATEWAY,
            format!("image read failed: {error}"),
        )
    })?;
    let mut response = Response::new(axum::body::Body::from(bytes));
    *response.status_mut() = StatusCode::OK;
    if let Some(content_type) = content_type {
        response
            .headers_mut()
            .insert(axum::http::header::CONTENT_TYPE, content_type);
    }
    response.headers_mut().insert(
        axum::http::header::CACHE_CONTROL,
        axum::http::HeaderValue::from_static("public, max-age=86400"),
    );
    Ok(response)
}

async fn clear_cache(State(state): State<SharedState>) -> ApiResult {
    state.cache.clear().await;
    Ok(Json(json!({ "code": 200, "msg": "ok", "data": null })))
}

fn should_cache_request(method: &Method, path: &str, query: Option<&str>) -> bool {
    if method != Method::GET || !path.starts_with("/api/v1/") {
        return false;
    }
    if path == "/api/v1/image"
        || path == "/api/v1/music/url"
        || path.starts_with("/api/v1/user/")
        || path == "/api/v1/playlist/user"
        || path == "/api/v1/playlist/status"
        || path == "/api/v1/playlist/meta"
        || path == "/api/v1/artist/sublist"
        || path == "/api/v1/artist/follow/count"
        || path == "/api/v1/artist/similar"
        || path.starts_with("/api/v1/msg/")
        || path == "/api/v1/album/sublist"
        || path == "/api/v1/album/meta"
        || path == "/api/v1/album/status"
        || path.starts_with("/api/v1/login/")
        || path.starts_with("/api/v1/system/")
    {
        return false;
    }
    // The liked playlist is virtual and changes on every like/unlike.
    if path == "/api/v1/playlist/detail" && query_has_id(query, "liked") {
        return false;
    }
    true
}

fn query_has_id(query: Option<&str>, expected: &str) -> bool {
    query.is_some_and(|query| {
        query.split('&').any(|pair| {
            pair.split_once('=')
                .is_some_and(|(key, value)| key == "id" && value == expected)
        })
    })
}

#[derive(Debug, Deserialize)]
struct SearchParams {
    q: String,
    #[serde(rename = "type")]
    kind: Option<String>,
    limit: Option<i64>,
    page: Option<i64>,
    offset: Option<i64>,
}

async fn search(State(state): State<SharedState>, Query(params): Query<SearchParams>) -> ApiResult {
    let kind = params.kind.as_deref().unwrap_or("song");
    let search_type = match kind {
        "song" => SearchType::Song,
        "playlist" | "songlist" => SearchType::SongList,
        "album" => SearchType::Album,
        "artist" | "singer" => SearchType::Singer,
        "user" => SearchType::User,
        "mv" => SearchType::Mv,
        other => {
            return Err(api_error(
                StatusCode::BAD_REQUEST,
                format!("unsupported type: {other}"),
            ))
        }
    };
    let limit = params.limit.unwrap_or(20).clamp(1, 50);
    let offset = params.offset.unwrap_or(0).max(0);
    let page = params.page.unwrap_or(offset / limit + 1).max(1);
    let options = SearchOptions {
        search_type,
        num: limit,
        page,
        ..SearchOptions::default()
    };
    let page_data = state
        .client
        .search()
        .search_by_type_with(&params.q, options)
        .await
        .map_err(upstream_error)?;

    let data = match search_type {
        SearchType::Song => json!({
            "songs": page_data.song.iter().map(|item| map_song(&item.song)).collect::<Vec<_>>(),
        }),
        SearchType::SongList => json!({
            "playlists": page_data.songlist.iter().map(map_playlist_search).collect::<Vec<_>>(),
        }),
        SearchType::Album => json!({
            "albums": page_data.album.iter().map(map_album_search).collect::<Vec<_>>(),
        }),
        SearchType::Singer => json!({
            "artists": page_data.singer.iter().map(map_singer_search).collect::<Vec<_>>(),
        }),
        SearchType::User => json!({
            "users": page_data.user.iter().map(map_raw_user).collect::<Vec<_>>(),
        }),
        SearchType::Mv => json!({ "mvs": page_data.mv }),
        _ => json!({}),
    };
    Ok(Json(json!({ "code": 200, "msg": "ok", "data": data })))
}

#[derive(Debug, Deserialize)]
struct UrlParams {
    mid: Option<String>,
    id: Option<String>,
    quality: Option<String>,
}

async fn song_url(State(state): State<SharedState>, Query(params): Query<UrlParams>) -> ApiResult {
    let mid = params
        .mid
        .as_deref()
        .or(params.id.as_deref())
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing song id/mid"))?;
    let quality = params
        .quality
        .as_deref()
        .and_then(Quality::parse)
        .unwrap_or(Quality::High);
    let resolved = state
        .client
        .song()
        .playable_url(mid, None, quality)
        .await
        .map_err(upstream_error)?;
    match resolved {
        Some(item) => {
            let ext = item
                .filename
                .rsplit_once('.')
                .map(|(_, ext)| ext)
                .unwrap_or("");
            Ok(Json(json!({
                "code": 200,
                "msg": "ok",
                "data": {
                    "url": item.url,
                    "quality": item.quality.as_str(),
                    "filename": item.filename,
                    "ext": ext,
                    "source": "qq",
                }
            })))
        }
        None => Err(api_error(
            StatusCode::NOT_FOUND,
            "no playable URL (VIP, copyright or unavailable)",
        )),
    }
}

#[derive(Debug, Deserialize)]
struct LyricParams {
    mid: Option<String>,
    id: Option<String>,
}

async fn lyric(State(state): State<SharedState>, Query(params): Query<LyricParams>) -> ApiResult {
    let mid = params
        .mid
        .as_deref()
        .or(params.id.as_deref())
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing song id/mid"))?;
    let response = state
        .client
        .lyric()
        .get_lyric(mid)
        .await
        .map_err(upstream_error)?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "lyric": response.lyric,
            "trans": non_empty_opt(response.trans),
            "roma": non_empty_opt(response.roma),
            "source": "qq",
        }
    })))
}

fn non_empty_opt(value: String) -> Option<String> {
    let trimmed = value.trim();
    if trimmed.is_empty() {
        None
    } else {
        Some(trimmed.to_string())
    }
}

#[derive(Debug, Deserialize)]
struct QrParams {
    #[serde(rename = "type")]
    kind: Option<String>,
}

async fn qr_create(State(state): State<SharedState>, Query(params): Query<QrParams>) -> ApiResult {
    let login_type = parse_login_type(params.kind.as_deref().unwrap_or("qq"))?;
    let (identifier, mimetype, image) = create_qr_data(&state, login_type).await?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "identifier": identifier,
            "mimetype": mimetype,
            "image_base64": image,
            "source": "qq",
            "login_type": login_type.as_str(),
        }
    })))
}

async fn create_qr_data(
    state: &SharedState,
    login_type: QrLoginType,
) -> Result<(String, String, String), (StatusCode, Json<Value>)> {
    let qr = state
        .client
        .login()
        .get_qrcode(login_type)
        .await
        .map_err(upstream_error)?;
    let identifier = qr.identifier.clone();
    state
        .qr_sessions
        .lock()
        .await
        .insert(identifier.clone(), qr.clone());
    Ok((identifier, qr.mimetype.clone(), BASE64.encode(&qr.data)))
}

async fn qr_create_compat(
    State(state): State<SharedState>,
    AxumPath(source): AxumPath<String>,
) -> ApiResult {
    let login_type = match source.as_str() {
        "qq" => QrLoginType::Qq,
        "qq_wx" => QrLoginType::Wx,
        _ => return Err(api_error(StatusCode::NOT_FOUND, "unknown QQ login source")),
    };
    let (key, mimetype, image) = create_qr_data(&state, login_type).await?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "source": "qq",
            "key": key,
            "url": "",
            "image_url": format!("data:{mimetype};base64,{image}"),
            "expires_at": null,
        }
    })))
}

#[derive(Debug, Deserialize)]
struct QrStatusParams {
    identifier: String,
}

async fn qr_status(
    State(state): State<SharedState>,
    Query(params): Query<QrStatusParams>,
) -> ApiResult {
    let (status, message, saved) = check_qr_data(&state, &params.identifier).await?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "status": status,
            "message": message,
            "cookie_saved": saved,
            "source": "qq",
        }
    })))
}

#[derive(Debug, Deserialize)]
struct QrCompatParams {
    key: String,
}

async fn qr_status_compat(
    State(state): State<SharedState>,
    AxumPath(_source): AxumPath<String>,
    Query(params): Query<QrCompatParams>,
) -> ApiResult {
    let (status, message, saved) = check_qr_data(&state, &params.key).await?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "source": "qq",
            "status": status,
            "message": message,
            "extra": {
                "cookie_saved": if saved { "true" } else { "false" },
            }
        }
    })))
}

async fn check_qr_data(
    state: &SharedState,
    identifier: &str,
) -> Result<(String, String, bool), (StatusCode, Json<Value>)> {
    let qr = state
        .qr_sessions
        .lock()
        .await
        .get(identifier)
        .cloned()
        .ok_or_else(|| api_error(StatusCode::NOT_FOUND, "QR session not found"))?;
    if qr.qr_type == QrLoginType::Mobile {
        return Err(api_error(
            StatusCode::BAD_REQUEST,
            "mobile QR polling is not wired yet",
        ));
    }

    let result = state
        .client
        .login()
        .check_qrcode(&qr)
        .await
        .map_err(upstream_error)?;
    let (status, message, saved) = match result.event {
        QrCodeLoginEvent::Done => {
            let credential = result.credential.ok_or_else(|| {
                api_error(
                    StatusCode::BAD_GATEWAY,
                    "login succeeded without credential",
                )
            })?;
            save_credential(&state.credential_path, &credential)?;
            state.client.set_credential(credential);
            state.cache.clear().await;
            state.qr_sessions.lock().await.remove(identifier);
            ("success", "登录成功", true)
        }
        QrCodeLoginEvent::Scan => ("waiting", "等待扫码", false),
        QrCodeLoginEvent::Conf => ("scanned", "已扫码，请在手机上确认", false),
        QrCodeLoginEvent::Timeout => ("expired", "二维码已过期", false),
        QrCodeLoginEvent::Refuse => ("failed", "登录被拒绝", false),
    };
    Ok((status.to_string(), message.to_string(), saved))
}

async fn platforms(State(state): State<SharedState>) -> ApiResult {
    Ok(Json(json!([
        {
            "source": "qq",
            "has_cookie": state.client.credential().is_valid(),
        }
    ])))
}

async fn logout(State(state): State<SharedState>, AxumPath(source): AxumPath<String>) -> ApiResult {
    if source != "qq" && source != "qq_wx" {
        return Err(api_error(StatusCode::NOT_FOUND, "unknown QQ source"));
    }
    let _ = state.client.login().logout(None).await;
    if state.credential_path.exists() {
        fs::remove_file(&state.credential_path).map_err(|error| {
            api_error(
                StatusCode::INTERNAL_SERVER_ERROR,
                format!("failed to remove credential: {error}"),
            )
        })?;
    }
    state.client.set_credential(Credential::default());
    state.cache.clear().await;
    Ok(Json(json!({ "code": 200, "msg": "ok", "data": null })))
}

async fn qualities() -> ApiResult {
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "qualities": [
                { "value": "standard", "label": "标准", "format": "mp3", "bitrate": 128000, "vip": false },
                { "value": "high", "label": "高品质", "format": "mp3", "bitrate": 320000, "vip": false },
                { "value": "lossless", "label": "无损", "format": "flac", "bitrate": 900000, "vip": true }
            ]
        }
    })))
}

#[derive(Debug, Deserialize)]
#[allow(dead_code)]
struct BasicParams {
    id: Option<String>,
    uid: Option<String>,
    page: Option<i64>,
    limit: Option<i64>,
    offset: Option<i64>,
    kind: Option<String>,
    refresh: Option<String>,
    cursor: Option<String>,
    mode: Option<String>,
    submode: Option<String>,
    count: Option<i64>,
    pid: Option<String>,
    toplist_id: Option<String>,
    area: Option<String>,
    order: Option<String>,
    name: Option<String>,
    desc: Option<String>,
    track_ids: Option<String>,
    playlist_id: Option<String>,
    track_id: Option<String>,
    add: Option<String>,
    collected: Option<String>,
    liked: Option<String>,
    followed: Option<String>,
    q: Option<String>,
    msg: Option<String>,
    #[serde(rename = "type")]
    resource_type: Option<String>,
}

fn require_login(client: &Client) -> Result<Credential, (StatusCode, Json<Value>)> {
    let cred = client.credential();
    if cred.is_valid() {
        Ok(cred)
    } else {
        Err(api_error(StatusCode::UNAUTHORIZED, "需要登录在线音源"))
    }
}

fn user_euin(cred: &Credential) -> String {
    if !cred.encrypt_uin.trim().is_empty() {
        cred.encrypt_uin.clone()
    } else {
        cred.uin()
    }
}

fn resolve_euin(cred: &Credential, uid: &str) -> String {
    let uid = uid.trim();
    if uid.is_empty() || uid == cred.musicid.to_string() || uid == cred.uin() {
        user_euin(cred)
    } else {
        uid.to_string()
    }
}

fn parse_bool(value: Option<&str>) -> bool {
    matches!(value, Some("1" | "true" | "True" | "yes"))
}

async fn home_feed(State(state): State<SharedState>) -> ApiResult {
    let shelves = match fetch_home_shelves(&state.client).await {
        Ok(shelves) => shelves,
        Err(_) => {
            tracing::warn!("QQ home feed unavailable");
            Vec::new()
        }
    };
    let mut blocks = Vec::new();
    let mut song_shelf_index = 0usize;
    for shelf in shelves {
        // 场景化歌曲推荐楼层（例如「打破舒适圈惊喜不断」「心动的歌曲推荐」，
        // 每个楼层 12 个 niche × 3 首 = 36 首）。先按歌单形式暴露为虚拟歌单，
        // 详情接口再解析数字歌曲 ID。
        if shelf_is_song_shelf(&shelf) {
            let index = song_shelf_index;
            song_shelf_index += 1;
            let ids = shelf_song_ids(&shelf);
            if ids.is_empty() {
                continue;
            }
            let title = shelf_title(&shelf);
            let cover = shelf_cover(&shelf);
            let item = json!({
                "kind": "list",
                "id": format!("{SONG_SHELF_PREFIX}{index}"),
                "title": title,
                "subtitle": "",
                "cover": cover,
                "section": "",
                "artists": "",
                "album": "",
                "album_id": "",
                "duration": 0,
                "play_count": 0,
                "track_count": ids.len(),
                "action": "",
                "source": "qq",
            });
            blocks.push(json!({
                "code": format!("qq_home_songshelf_{index}"),
                "showType": "1",
                "title": title,
                "action": "",
                "items": [item],
            }));
            continue;
        }
        // QQ 的 curated 首屏（shelf 301）里每个卡片都是独立入口：
        // 每日30首是虚拟歌单入口，百万收藏/歌手漫游/新歌推荐是真实歌单。
        // 拆成独立 block，让客户端能各自显示成一个首页区域。
        if shelf.id == 301 {
            for niche in &shelf.niches {
                for card in &niche.cards {
                    if is_daily30_card(card) {
                        let item = map_daily_card(card);
                        blocks.push(json!({
                            "code": "qq_home_daily",
                            "showType": "1",
                            "title": "每日30首",
                            "action": "",
                            "items": [item],
                        }));
                        continue;
                    }
                    if let Some(item) = map_feed_card(card, &niche.title_content) {
                        let title = item
                            .get("title")
                            .and_then(Value::as_str)
                            .filter(|value| !value.trim().is_empty())
                            .unwrap_or("推荐")
                            .to_string();
                        let id = item
                            .get("id")
                            .and_then(Value::as_str)
                            .unwrap_or_default()
                            .to_string();
                        blocks.push(json!({
                            "code": format!("qq_home_{id}"),
                            "showType": "1",
                            "title": title,
                            "action": "",
                            "items": [item],
                        }));
                    }
                }
            }
            continue;
        }
        let mut items = Vec::new();
        let mut niche_title = String::new();
        for niche in &shelf.niches {
            if niche_title.is_empty() && !niche.title_content.trim().is_empty() {
                niche_title = niche.title_content.clone();
            }
            for card in &niche.cards {
                if let Some(item) = map_feed_card(card, &niche.title_content) {
                    items.push(item);
                }
            }
        }
        if items.is_empty() {
            continue;
        }
        let _ = niche_title;
        let title = shelf_title(&shelf);
        blocks.push(json!({
            "code": format!("qq_home_{}", shelf.id),
            "showType": "1",
            "title": title,
            "action": "",
            "items": items,
        }));
    }
    Ok(ok(json!({ "cursor": null, "blocks": blocks })))
}

fn shelf_is_song_shelf(shelf: &RecommendShelf) -> bool {
    let mut total = 0usize;
    let mut song_cards = 0usize;
    for niche in &shelf.niches {
        for card in &niche.cards {
            total += 1;
            if first_i64(card, &["type"]) == Some(200) {
                song_cards += 1;
            }
        }
    }
    // 场景歌曲楼层固定为 12 个 niche × 3 首 = 36 首纯歌曲卡，
    // 排除混有歌单卡的其他楼层（例如「专属乐流」）。
    total >= 30 && song_cards == total
}

fn shelf_title(shelf: &RecommendShelf) -> String {
    let template = shelf.title_template.trim();
    let content = shelf.title_content.trim();
    if !template.is_empty() {
        if template.contains("{String}") {
            let rendered = template.replace("{String}", content);
            if !rendered.trim().is_empty() {
                return rendered.trim().to_string();
            }
        } else {
            return template.to_string();
        }
    }
    if !content.is_empty() {
        return content.to_string();
    }
    "推荐歌曲".to_string()
}

fn shelf_song_ids(shelf: &RecommendShelf) -> Vec<i64> {
    let mut ids = Vec::new();
    let mut seen = HashSet::new();
    for niche in &shelf.niches {
        for card in &niche.cards {
            if first_i64(card, &["type"]) != Some(200) {
                continue;
            }
            if let Some(id) = first_i64(card, &["id"]) {
                if id > 0 && seen.insert(id) {
                    ids.push(id);
                }
            }
        }
    }
    ids
}

fn shelf_cover(shelf: &RecommendShelf) -> String {
    shelf
        .niches
        .iter()
        .flat_map(|niche| niche.cards.iter())
        .filter(|card| first_i64(card, &["type"]) == Some(200))
        .map(feed_card_cover)
        .find(|cover| !cover.trim().is_empty())
        .unwrap_or_default()
}

async fn fetch_home_shelves(
    client: &Client,
) -> Result<Vec<RecommendShelf>, (StatusCode, Json<Value>)> {
    let mut merged: Vec<RecommendShelf> = Vec::new();
    let mut index_by_key: HashMap<String, usize> = HashMap::new();
    let mut seen_cards: HashSet<String> = HashSet::new();
    let mut v_cache: Vec<String> = Vec::new();
    let mut s_num = 0i64;
    // 1-2 页是常规首页楼层；第 3 页起服务端只继续返回「专属乐流」
    // (shelf 315) 的新卡片。这里合并最多 4 页，去重卡片后停止。
    for page in 1..=4 {
        let response = client
            .recommend()
            .get_home_feed(page, if page == 1 { 0 } else { 1 }, s_num, v_cache.clone())
            .await
            .map_err(upstream_error)?;
        let raw_count = response.shelves.len();
        if raw_count == 0 {
            break;
        }
        s_num += raw_count as i64;
        let mut new_cards = 0usize;
        for shelf in response.shelves {
            let id_text = shelf.id.to_string();
            if !v_cache.contains(&id_text) {
                v_cache.push(id_text);
            }
            let shelf_key = format!(
                "{}|{}|{}",
                shelf.id, shelf.title_template, shelf.title_content
            );
            if let Some(&index) = index_by_key.get(&shelf_key) {
                let existing = &mut merged[index];
                for niche in shelf.niches {
                    for card in niche.cards {
                        let card_key = format!(
                            "{}|{}|{}|{}|{}",
                            shelf_key,
                            first_i64(&card, &["type"]).unwrap_or(-1),
                            first_i64(&card, &["subtype"]).unwrap_or(-1),
                            feed_string_at(&card, &["id"]).unwrap_or_default(),
                            first_string(&card, &["title", "name"]),
                        );
                        if !seen_cards.insert(card_key) {
                            continue;
                        }
                        if let Some(first) = existing.niches.first_mut() {
                            first.cards.push(card);
                        } else {
                            let mut created = RecommendNiche::default();
                            created.cards.push(card);
                            existing.niches.push(created);
                        }
                        new_cards += 1;
                    }
                }
            } else {
                let mut keys = Vec::new();
                for niche in &shelf.niches {
                    for card in &niche.cards {
                        keys.push(format!(
                            "{}|{}|{}|{}|{}",
                            shelf_key,
                            first_i64(card, &["type"]).unwrap_or(-1),
                            first_i64(card, &["subtype"]).unwrap_or(-1),
                            feed_string_at(card, &["id"]).unwrap_or_default(),
                            first_string(card, &["title", "name"]),
                        ));
                    }
                }
                for key in keys {
                    if seen_cards.insert(key) {
                        new_cards += 1;
                    }
                }
                index_by_key.insert(shelf_key, merged.len());
                merged.push(shelf);
            }
        }
        if new_cards == 0 {
            break;
        }
    }
    Ok(merged)
}

async fn fetch_song_shelf(
    client: &Client,
    index: usize,
) -> Result<Option<RecommendShelf>, (StatusCode, Json<Value>)> {
    Ok(fetch_home_shelves(client)
        .await?
        .into_iter()
        .filter(shelf_is_song_shelf)
        .nth(index))
}

async fn resolve_songs_by_numeric_ids(
    client: &Client,
    ids: &[i64],
) -> Result<Vec<Song>, (StatusCode, Json<Value>)> {
    if ids.is_empty() {
        return Ok(Vec::new());
    }
    let response = client
        .song()
        .query_song(ids.to_vec())
        .map_err(upstream_error)?
        .await
        .map_err(upstream_error)?;
    let mut by_id: HashMap<i64, Song> = response
        .tracks
        .into_iter()
        .map(|song| (song.id, song))
        .collect();
    let mut songs = Vec::new();
    for id in ids {
        if let Some(song) = by_id.remove(id) {
            songs.push(song);
        }
    }
    Ok(songs)
}

fn is_daily30_card(card: &Value) -> bool {
    first_i64(card, &["type"]) == Some(500) && first_i64(card, &["subtype"]) == Some(510)
}

fn map_daily_card(card: &Value) -> Value {
    let title = first_string(card, &["title", "name"]);
    json!({
        "kind": "daily",
        "id": "daily30",
        "title": if title.trim().is_empty() { "每日30首".to_string() } else { title },
        "subtitle": "今日推荐",
        "cover": feed_card_cover(card),
        "section": "",
        "artists": "",
        "album": "",
        "album_id": "",
        "duration": 0,
        "play_count": 0,
        "track_count": 0,
        "action": "",
        "source": "qq",
    })
}

fn map_feed_card(card: &Value, section: &str) -> Option<Value> {
    let (kind, id) = feed_card_kind_id(card)?;
    if id.trim().is_empty() {
        return None;
    }
    let title = first_string(
        card,
        &[
            "title",
            "name",
            "song_name",
            "dissname",
            "playlist_name",
            "album_name",
            "singer_name",
            "show_name",
        ],
    );
    if title.trim().is_empty() && kind != "song" {
        return None;
    }
    let subtitle = first_string(card, &["subtitle", "sub_title", "desc", "description"]);
    let cover = feed_card_cover(card);
    let artists = feed_card_artists(card);
    let album = card
        .get("album")
        .map(|album| first_string(album, &["name", "album_name", "albumName"]))
        .filter(|value| !value.trim().is_empty())
        .or_else(|| {
            let value = first_string(card, &["album", "album_name", "albumName"]);
            (!value.is_empty()).then_some(value)
        })
        .unwrap_or_default();
    let album_id = feed_string_at(card, &["album_mid", "albumMid", "album_id"])
        .or_else(|| {
            card.get("album")
                .and_then(|album| feed_string_at(album, &["mid", "mid", "album_mid"]))
        })
        .unwrap_or_default();
    let duration = first_i64(card, &["interval", "duration"])
        .map(|value| if value > 1000 { value / 1000 } else { value })
        .unwrap_or(0);
    let play_count = first_i64(card, &["listennum", "play_count", "playCount"]).unwrap_or(0);
    let track_count = first_i64(card, &["songnum", "song_count", "track_count"]).unwrap_or(0);
    let action = first_string(card, &["jump_url", "jumpUrl", "url", "action"]);
    Some(json!({
        "kind": kind,
        "id": id,
        "title": title,
        "subtitle": subtitle,
        "cover": cover,
        "section": section,
        "artists": artists,
        "album": album,
        "album_id": album_id,
        "duration": duration,
        "play_count": play_count,
        "track_count": track_count,
        "action": action,
        "source": "qq",
    }))
}

fn feed_card_kind_id(card: &Value) -> Option<(String, String)> {
    // QQ 推荐 feed 的 v_card.type：500 为歌单（subtype 510 是「每日30首」这类
    // 客户端功能入口，没有可用的歌单详情）；200 是数字歌曲 id，400/1000/900
    // 分别是音频节目、榜单和功能卡片，当前首页不直接渲染这些条目。
    let numeric_type = first_i64(card, &["type"]).unwrap_or(500);
    let subtype = first_i64(card, &["subtype"]).unwrap_or(0);
    if numeric_type != 500 || subtype == 510 {
        return None;
    }
    let title = first_string(card, &["title", "name", "playlist_name"]);
    if title.trim().is_empty() {
        return None;
    }
    let id = feed_string_at(card, &["id", "tid", "dissid", "dirid"])?;
    if id == "0" {
        return None;
    }
    Some(("list".to_string(), id))
}

fn feed_string_at(value: &Value, keys: &[&str]) -> Option<String> {
    for key in keys {
        if let Some(item) = value.get(*key) {
            let text = match item {
                Value::String(text) => text.clone(),
                Value::Number(number) => number.to_string(),
                _ => String::new(),
            };
            if !text.trim().is_empty() {
                return Some(text.trim().to_string());
            }
        }
    }
    None
}

fn feed_card_cover(card: &Value) -> String {
    if let Some(value) = feed_string_at(
        card,
        &[
            "cover",
            "pic",
            "picurl",
            "picUrl",
            "img",
            "imgurl",
            "cover_url",
            "coverUrl",
        ],
    ) {
        return normalize_https(&value);
    }
    for pointer in [
        "/basic/cover/default_url",
        "/basic/cover/defaultUrl",
        "/cover/default_url",
        "/cover/defaultUrl",
        "/image",
        "/pic_url",
    ] {
        if let Some(value) = card.pointer(pointer).and_then(Value::as_str) {
            if !value.trim().is_empty() {
                return normalize_https(value);
            }
        }
    }
    String::new()
}

fn feed_card_artists(card: &Value) -> String {
    if let Some(artists) = card.get("singer").or_else(|| card.get("singer_list")) {
        if let Some(items) = artists.as_array() {
            let joined = items
                .iter()
                .filter_map(|item| {
                    item.get("name")
                        .or_else(|| item.get("title"))
                        .and_then(Value::as_str)
                })
                .collect::<Vec<_>>()
                .join("/");
            if !joined.is_empty() {
                return joined;
            }
        }
    }
    first_string(
        card,
        &["singer_name", "singerName", "creator", "nickname", "author"],
    )
}

async fn daily_songs(State(state): State<SharedState>) -> ApiResult {
    let cred = state.client.credential();
    let mut songs: Vec<Song> = Vec::new();
    let mut seen = HashSet::new();

    // 每日30首在 QQ 音乐里对应 dirid=202 的虚拟歌单；登录后优先按
    // “我喜欢”(dirid=201) 同样的 CgiGetDiss 形式读取。
    if cred.is_valid() {
        let euin = user_euin(&cred);
        let response: Result<GetSonglistDetailResponse, _> = state
            .client
            .cgi(
                "music.srfDissInfo.DissInfo",
                "CgiGetDiss",
                json!({
                    "disstid": 0,
                    "dirid": 202,
                    "tag": true,
                    "song_begin": 0,
                    "song_num": 30,
                    "userinfo": true,
                    "orderlist": true,
                    "enc_host_uin": euin,
                }),
            )
            .credential(cred.clone())
            .await;
        match response {
            Ok(response) => {
                for song in response.songs {
                    if seen.insert(song.mid.clone()) {
                        songs.push(song);
                    }
                    if songs.len() >= 30 {
                        break;
                    }
                }
                if !songs.is_empty() {
                    tracing::info!("QQ daily30 via dirid=202: {} songs", songs.len());
                } else {
                    tracing::warn!("QQ daily30 dirid=202 returned no songs");
                }
            }
            Err(error) => {
                tracing::warn!("QQ daily30 dirid=202 unavailable: {error}");
            }
        }
    }

    // 未登录或 dirid=202 不可用时，用雷达推荐翻页补足 30 首。
    for page in 1..=6 {
        if songs.len() >= 30 {
            break;
        }
        let response = match state.client.recommend().get_radar_recommend(page).await {
            Ok(response) => response,
            Err(error) => {
                tracing::warn!("QQ daily30 radar page {page} failed: {error}");
                break;
            }
        };
        for song in response.songs {
            if seen.insert(song.mid.clone()) {
                songs.push(song);
            }
            if songs.len() >= 30 {
                break;
            }
        }
        if !response.has_more {
            break;
        }
    }

    if songs.is_empty() {
        let response = state
            .client
            .recommend()
            .get_guess_recommend(cred.is_valid().then_some(cred))
            .await
            .map_err(upstream_error)?;
        songs = response.songs;
    }

    songs.truncate(30);
    Ok(ok(json!({
        "songs": songs.iter().map(map_song).collect::<Vec<_>>(),
    })))
}

async fn daily_playlists(State(state): State<SharedState>) -> ApiResult {
    let playlists = state
        .client
        .recommend()
        .get_recommend_songlist(1, 20)
        .collect_items(Some(20))
        .await
        .map_err(upstream_error)?;
    Ok(ok(json!({
        "playlists": playlists.iter().map(map_recommend_playlist).collect::<Vec<_>>(),
    })))
}

async fn personal_fm(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let limit = params.limit.unwrap_or(10).clamp(1, 50) as usize;
    let songs = state
        .client
        .recommend()
        .get_radar_recommend(1)
        .collect_items(Some(limit))
        .await
        .map_err(upstream_error)?;
    Ok(ok(json!({
        "songs": songs.iter().map(map_song).collect::<Vec<_>>(),
    })))
}

async fn resolve_similar(
    state: &SharedState,
    id: &str,
    limit: usize,
) -> Result<Vec<Song>, (StatusCode, Json<Value>)> {
    let detail = state
        .client
        .song()
        .get_detail(id)
        .await
        .map_err(upstream_error)?;
    let response = state
        .client
        .song()
        .get_similar_song(detail.track.id)
        .await
        .map_err(upstream_error)?;
    let songs = response
        .song
        .into_iter()
        .flat_map(|group| group.song)
        .filter(|song| song.mid != detail.track.mid)
        .take(limit)
        .collect();
    Ok(songs)
}

async fn similar_songs(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing song id"))?;
    let limit = params.limit.unwrap_or(30).clamp(1, 100) as usize;
    let songs = resolve_similar(&state, id, limit).await?;
    Ok(ok(json!({
        "songs": songs.iter().map(map_song).collect::<Vec<_>>(),
    })))
}

async fn intelligence(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing song id"))?;
    let count = params.count.unwrap_or(10).clamp(1, 50) as usize;
    let songs = resolve_similar(&state, id, count).await?;
    Ok(ok(json!({
        "songs": songs.iter().map(map_song).collect::<Vec<_>>(),
    })))
}

async fn radar_playlists(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let limit = params.limit.unwrap_or(50).clamp(1, 50) as usize;
    let playlists = state
        .client
        .recommend()
        .get_recommend_songlist(1, limit as i64)
        .collect_items(Some(limit))
        .await
        .map_err(upstream_error)?;
    Ok(ok(json!({
        "playlists": playlists.iter().map(map_recommend_playlist).collect::<Vec<_>>(),
    })))
}

async fn playlist_detail(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing playlist id"))?;
    let limit = params.limit.unwrap_or(50).clamp(1, 200);
    let offset = params.offset.unwrap_or(0).max(0);
    if let Some(index) = id.strip_prefix(SONG_SHELF_PREFIX) {
        let index = index
            .parse::<usize>()
            .map_err(|_| api_error(StatusCode::BAD_REQUEST, "invalid shelf playlist id"))?;
        let shelf = fetch_song_shelf(&state.client, index)
            .await?
            .ok_or_else(|| api_error(StatusCode::NOT_FOUND, "shelf playlist not found"))?;
        let ids = shelf_song_ids(&shelf);
        let songs = resolve_songs_by_numeric_ids(&state.client, &ids).await?;
        let limit = limit as usize;
        let offset = offset as usize;
        return Ok(ok(Value::Array(
            songs
                .iter()
                .skip(offset)
                .take(limit)
                .map(map_song)
                .collect::<Vec<_>>(),
        )));
    }
    let page = offset / limit + 1;
    let songs = if id == LIKED_PLAYLIST_ID {
        let cred = require_login(&state.client)?;
        let response = state
            .client
            .user()
            .get_fav_song(&user_euin(&cred), page, limit, Some(cred))
            .await
            .map_err(upstream_error)?;
        response.songs
    } else {
        let numeric = id
            .parse::<i64>()
            .map_err(|_| api_error(StatusCode::BAD_REQUEST, "invalid playlist id"))?;
        let response = state
            .client
            .songlist()
            .get_detail_with(
                numeric,
                SonglistDetailOptions {
                    num: limit,
                    page,
                    ..SonglistDetailOptions::default()
                },
            )
            .await
            .map_err(upstream_error)?;
        response.songs
    };
    Ok(ok(Value::Array(
        songs.iter().map(map_song).collect::<Vec<_>>(),
    )))
}

async fn playlist_meta(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing playlist id"))?;
    if let Some(index) = id.strip_prefix(SONG_SHELF_PREFIX) {
        let index = index
            .parse::<usize>()
            .map_err(|_| api_error(StatusCode::BAD_REQUEST, "invalid shelf playlist id"))?;
        let shelf = fetch_song_shelf(&state.client, index)
            .await?
            .ok_or_else(|| api_error(StatusCode::NOT_FOUND, "shelf playlist not found"))?;
        let ids = shelf_song_ids(&shelf);
        return Ok(ok(json!({
            "id": id,
            "name": shelf_title(&shelf),
            "cover": shelf_cover(&shelf),
            "track_count": ids.len(),
            "play_count": 0,
            "creator": "QQ音乐",
            "creator_id": "",
            "creator_avatar": "",
            "description": "QQ 音乐首页推荐歌曲",
        })));
    }
    if id == LIKED_PLAYLIST_ID {
        return Ok(ok(json!({
            "id": LIKED_PLAYLIST_ID,
            "name": "我喜欢",
            "cover": "",
            "track_count": 0,
            "play_count": 0,
            "creator": "",
            "creator_id": "",
            "creator_avatar": "",
            "description": "",
        })));
    }
    let numeric = id
        .parse::<i64>()
        .map_err(|_| api_error(StatusCode::BAD_REQUEST, "invalid playlist id"))?;
    let response = state
        .client
        .songlist()
        .get_detail(numeric)
        .await
        .map_err(upstream_error)?;
    let playlist = response.info.songlist;
    let creator = response.info.creator;
    Ok(ok(json!({
        "id": playlist.id.to_string(),
        "name": playlist.title,
        "cover": normalize_https(&playlist.picurl),
        "track_count": playlist.songnum,
        "play_count": playlist.listennum,
        "creator": creator.nick,
        "creator_id": if creator.encrypt_uin.trim().is_empty() {
            creator.musicid.to_string()
        } else {
            creator.encrypt_uin.clone()
        },
        "creator_avatar": normalize_https(&creator.headurl),
        "description": playlist.desc,
    })))
}

async fn user_playlists(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let cred = state.client.credential();
    if !cred.is_valid() {
        return Ok(ok(json!({ "playlists": [] })));
    }
    let kind = params.kind.as_deref().unwrap_or("created");
    let page = params.page.unwrap_or(1).max(1);
    let limit = params.limit.unwrap_or(30).clamp(1, 100);
    match kind {
        "liked" => {
            let track_count = state
                .client
                .user()
                .get_fav_song(&user_euin(&cred), 1, 1, Some(cred.clone()))
                .await
                .map(|page| page.total)
                .unwrap_or(0);
            Ok(ok(json!({
                "playlists": [{
                    "id": LIKED_PLAYLIST_ID,
                    "name": "我喜欢",
                    "cover": "",
                    "track_count": track_count,
                    "play_count": 0,
                    "creator": "",
                    "creator_id": cred.musicid.to_string(),
                    "special_type": 0,
                    "description": "",
                    "source": "qq",
                }]
            })))
        }
        "collected" => {
            let response = state
                .client
                .user()
                .get_fav_songlist(&user_euin(&cred), page, limit, Some(cred))
                .await
                .map_err(upstream_error)?;
            Ok(ok(json!({
                "playlists": response.playlists.iter().map(map_fav_playlist).collect::<Vec<_>>(),
            })))
        }
        _ => {
            let response = state
                .client
                .user()
                .get_created_songlist(cred.musicid, Some(cred))
                .await
                .map_err(upstream_error)?;
            let playlists = response
                .playlists
                .iter()
                .filter(|item| item.songlist.dirid != LIKE_DIRID)
                .skip(((page - 1) * limit) as usize)
                .take(limit as usize)
                .map(map_user_playlist)
                .collect::<Vec<_>>();
            Ok(ok(json!({ "playlists": playlists })))
        }
    }
}

async fn playlist_favorite_status(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing playlist id"))?;
    if id.starts_with(SONG_SHELF_PREFIX) {
        return Ok(ok(json!({ "is_favorite": false })));
    }
    let numeric = id
        .parse::<i64>()
        .map_err(|_| api_error(StatusCode::BAD_REQUEST, "invalid playlist id"))?;
    let cred = require_login(&state.client)?;
    let playlists = state
        .client
        .user()
        .get_fav_songlist(&user_euin(&cred), 1, 50, Some(cred))
        .collect_items(Some(500))
        .await
        .map_err(upstream_error)?;
    let is_collected = playlists.iter().any(|item| item.songlist.id == numeric);
    Ok(ok(json!({ "is_favorite": is_collected })))
}

async fn set_playlist_favorite(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing playlist id"))?;
    let numeric = id
        .parse::<i64>()
        .map_err(|_| api_error(StatusCode::BAD_REQUEST, "invalid playlist id"))?;
    let collected = parse_bool(params.collected.as_deref());
    let cred = require_login(&state.client)?;
    let changed = if collected {
        state
            .client
            .user()
            .fav_songlist(numeric, Some(cred))
            .await
            .map_err(upstream_error)?
    } else {
        state
            .client
            .user()
            .unfav_songlist(numeric, Some(cred))
            .await
            .map_err(upstream_error)?
    };
    if !changed {
        return Err(api_error(
            StatusCode::BAD_GATEWAY,
            "QQ 音乐未接受歌单收藏操作",
        ));
    }
    Ok(ok(json!({ "collected": collected })))
}

async fn resolve_song_pair(
    client: &Client,
    track_mid: &str,
) -> Result<(i64, i64), (StatusCode, Json<Value>)> {
    let detail = client
        .song()
        .get_detail(track_mid)
        .await
        .map_err(upstream_error)?;
    Ok((detail.track.id, detail.track.r#type))
}

async fn playlist_dirid(
    client: &Client,
    playlist_id: &str,
) -> Result<i64, (StatusCode, Json<Value>)> {
    if playlist_id == LIKED_PLAYLIST_ID {
        return Ok(LIKE_DIRID);
    }
    let numeric = playlist_id
        .parse::<i64>()
        .map_err(|_| api_error(StatusCode::BAD_REQUEST, "invalid playlist id"))?;
    let detail = client
        .songlist()
        .get_detail(numeric)
        .await
        .map_err(upstream_error)?;
    Ok(detail.info.songlist.dirid)
}

async fn set_playlist_tracks(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let playlist_id = params
        .playlist_id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing playlist_id"))?;
    let track_id = params
        .track_id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing track_id"))?;
    let add = parse_bool(params.add.as_deref());
    let cred = require_login(&state.client)?;
    let dirid = playlist_dirid(&state.client, playlist_id).await?;
    let pair = resolve_song_pair(&state.client, track_id).await?;
    let changed = if dirid == LIKE_DIRID {
        if add {
            state
                .client
                .songlist()
                .like_song(&[pair], Some(cred))
                .await
                .map_err(upstream_error)?
        } else {
            state
                .client
                .songlist()
                .unlike_song(&[pair], Some(cred))
                .await
                .map_err(upstream_error)?
        }
    } else if add {
        state
            .client
            .songlist()
            .add_songs(dirid, &[pair], 0, Some(cred))
            .await
            .map_err(upstream_error)?
    } else {
        state
            .client
            .songlist()
            .del_songs(dirid, &[pair], 0, Some(cred))
            .await
            .map_err(upstream_error)?
    };
    Ok(ok(json!({
        "playlist_id": playlist_id,
        "track_id": track_id,
        "added": add,
        "changed": changed,
    })))
}

async fn create_playlist(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let name = params.name.as_deref().unwrap_or("").trim();
    if name.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌单名不能为空"));
    }
    if name.chars().count() > 40 {
        return Err(api_error(
            StatusCode::BAD_REQUEST,
            "歌单名不能超过 40 个字符",
        ));
    }
    let track_ids = params
        .track_ids
        .as_deref()
        .unwrap_or("")
        .split(',')
        .map(str::trim)
        .filter(|value| !value.is_empty())
        .map(str::to_string)
        .collect::<Vec<_>>();
    if track_ids.len() > 1000 {
        return Err(api_error(
            StatusCode::BAD_REQUEST,
            "单个歌单最多添加 1000 首歌曲",
        ));
    }
    let cred = require_login(&state.client)?;
    let created = state
        .client
        .songlist()
        .create(name, Some(cred.clone()))
        .await
        .map_err(upstream_error)?;
    if created.ret_code != 0 || created.id <= 0 {
        return Err(api_error(StatusCode::BAD_GATEWAY, "创建歌单失败"));
    }
    if !track_ids.is_empty() {
        let mut pairs = Vec::with_capacity(track_ids.len());
        for track_mid in &track_ids {
            pairs.push(resolve_song_pair(&state.client, track_mid).await?);
        }
        let added = state
            .client
            .songlist()
            .add_songs(created.dirid, &pairs, 0, Some(cred.clone()))
            .await
            .map_err(upstream_error)?;
        if !added {
            let _ = state
                .client
                .songlist()
                .delete(created.dirid, Some(cred))
                .await;
            return Err(api_error(StatusCode::BAD_GATEWAY, "QQ 音乐未接受添加歌曲"));
        }
    }
    Ok(ok(json!({
        "id": created.id.to_string(),
        "name": if created.name.is_empty() { name.to_string() } else { created.name.clone() },
    })))
}

async fn unsupported_playlist_update() -> ApiResult {
    Err(api_error(
        StatusCode::NOT_IMPLEMENTED,
        "QQ 音乐暂不支持修改歌单信息",
    ))
}

async fn delete_playlist(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing playlist id"))?;
    let cred = require_login(&state.client)?;
    let dirid = playlist_dirid(&state.client, id).await?;
    if dirid == LIKE_DIRID {
        return Err(api_error(StatusCode::BAD_REQUEST, "不能删除“我喜欢”歌单"));
    }
    let response = state
        .client
        .songlist()
        .delete(dirid, Some(cred))
        .await
        .map_err(upstream_error)?;
    if response.ret_code != 0 {
        return Err(api_error(StatusCode::BAD_GATEWAY, "QQ 音乐未接受删除歌单"));
    }
    Ok(ok(json!({ "id": id })))
}

async fn album_detail(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing album id"))?;
    let limit = params.limit.unwrap_or(50).clamp(1, 200);
    let offset = params.offset.unwrap_or(0).max(0);
    let page = offset / limit + 1;
    let response = state
        .client
        .album()
        .get_song(id, limit, page)
        .await
        .map_err(upstream_error)?;
    Ok(ok(Value::Array(
        response.song_list.iter().map(map_song).collect::<Vec<_>>(),
    )))
}

async fn album_meta(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing album id"))?;
    let response = state
        .client
        .album()
        .get_detail(id)
        .await
        .map_err(upstream_error)?;
    let album = &response.album.album;
    let mut artists = Vec::new();
    for singer in &response.singers {
        artists.push(json!({
            "id": singer.mid,
            "name": singer.name,
            "avatar": singer.cover_url(CoverSize::S300),
        }));
    }
    let primary = artists.first();
    let primary_name = primary
        .and_then(|item| item.get("name"))
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let primary_id = primary
        .and_then(|item| item.get("id"))
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let primary_avatar = primary
        .and_then(|item| item.get("avatar"))
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    Ok(ok(json!({
        "id": album.mid,
        "name": album.name,
        "cover": album.cover_url(CoverSize::S500),
        "artist": primary_name,
        "artist_id": primary_id,
        "artist_avatar": primary_avatar,
        "artists": artists,
        "publish_time": parse_date_ms(&album.time_public),
        "description": response.album.desc,
        "company": response.company.name,
    })))
}

async fn album_sublist(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let cred = require_login(&state.client)?;
    let limit = params.limit.unwrap_or(25).clamp(1, 100);
    let page = params.page.unwrap_or(1).max(1);
    let response = state
        .client
        .user()
        .get_fav_album(&user_euin(&cred), page, limit, Some(cred))
        .await
        .map_err(upstream_error)?;
    Ok(ok(json!({
        "albums": response.albums.iter().map(map_fav_album).collect::<Vec<_>>(),
    })))
}

async fn album_favorite_status(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing album id"))?;
    let cred = require_login(&state.client)?;
    let target_mid = if let Ok(detail) = state.client.album().get_detail(id).await {
        Some(detail.album.album.mid)
    } else {
        None
    };
    let albums = state
        .client
        .user()
        .get_fav_album(&user_euin(&cred), 1, 50, Some(cred))
        .collect_items(Some(500))
        .await
        .map_err(upstream_error)?;
    let is_collected = albums.iter().any(|item| {
        item.album.mid == id
            || item.album.id.to_string() == id
            || target_mid
                .as_deref()
                .is_some_and(|mid| item.album.mid == mid)
    });
    Ok(ok(json!({ "is_favorite": is_collected })))
}

async fn set_album_favorite(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing album id"))?;
    let collected = parse_bool(params.collected.as_deref());
    let cred = require_login(&state.client)?;
    let numeric = if let Ok(numeric) = id.parse::<i64>() {
        numeric
    } else {
        state
            .client
            .album()
            .get_detail(id)
            .await
            .map_err(upstream_error)?
            .album
            .album
            .id
    };
    let response = if collected {
        state
            .client
            .album()
            .fav_album(&[numeric], Some(cred))
            .await
            .map_err(upstream_error)?
    } else {
        state
            .client
            .album()
            .del_fav_album(&[numeric], Some(cred))
            .await
            .map_err(upstream_error)?
    };
    if !response.success() {
        return Err(api_error(
            StatusCode::BAD_GATEWAY,
            "QQ 音乐未接受专辑收藏操作",
        ));
    }
    Ok(ok(json!({ "collected": collected })))
}

async fn album_newest(State(state): State<SharedState>) -> ApiResult {
    let albums = state
        .client
        .album()
        .get_new_album(1, 20, 1)
        .await
        .map_err(upstream_error)?;
    Ok(ok(json!({
        "albums": albums.albums.iter().map(map_new_album).collect::<Vec<_>>(),
    })))
}

async fn album_new(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let area = params
        .area
        .as_deref()
        .and_then(|value| value.parse::<i64>().ok())
        .unwrap_or(1);
    let limit = params.limit.unwrap_or(20).clamp(1, 50);
    let offset = params.offset.unwrap_or(0).max(0);
    let page = offset / limit + 1;
    let response = state
        .client
        .album()
        .get_new_album(area, limit, page)
        .await
        .map_err(upstream_error)?;
    Ok(ok(json!({
        "albums": response.albums.iter().map(map_new_album).collect::<Vec<_>>(),
        "total": response.total,
    })))
}

async fn liked_song_ids(State(state): State<SharedState>) -> ApiResult {
    let cred = require_login(&state.client)?;
    let songs = state
        .client
        .user()
        .get_fav_song(&user_euin(&cred), 1, 50, Some(cred))
        .collect_items(Some(10000))
        .await
        .map_err(upstream_error)?;
    let ids = songs.into_iter().map(|song| song.mid).collect::<Vec<_>>();
    Ok(ok(json!({ "ids": ids })))
}

async fn set_song_liked(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let track_id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing song id"))?;
    let liked = parse_bool(params.liked.as_deref());
    let cred = require_login(&state.client)?;
    let pair = resolve_song_pair(&state.client, track_id).await?;
    let changed = if liked {
        state
            .client
            .songlist()
            .like_song(&[pair], Some(cred))
            .await
            .map_err(upstream_error)?
    } else {
        state
            .client
            .songlist()
            .unlike_song(&[pair], Some(cred))
            .await
            .map_err(upstream_error)?
    };
    Ok(ok(json!({ "liked": liked, "changed": changed })))
}

async fn fetch_homepage_info(
    state: &SharedState,
    param: Value,
    credential: Option<Credential>,
) -> Option<Value> {
    state
        .client
        .cgi::<Value>(
            "music.UnifiedHomepage.UnifiedHomepageSrv",
            "GetHomepageHeader",
            param,
        )
        .credential_opt(credential)
        .await
        .ok()
}

fn qq_account_type(base: &Value, info: &Value) -> String {
    let singer_mid = info
        .pointer("/Singer/SingerMid")
        .or_else(|| info.pointer("/Singer/SingerMID"))
        .or_else(|| info.pointer("/Singer/singer_mid"))
        .and_then(Value::as_str)
        .map(str::trim)
        .unwrap_or("");
    let is_singer = first_i64(base, &["IsSinger"]).unwrap_or(0) != 0 || !singer_mid.is_empty();
    if is_singer {
        "歌手".to_string()
    } else {
        "普通用户".to_string()
    }
}

fn collect_qq_certification(item: &Value, out: &mut Vec<Value>, seen: &mut HashSet<String>) {
    let title = first_string(item, &["Title", "title"]).trim().to_string();
    let icon_url = normalize_https(&first_string(item, &["IconURL", "icon_url"]));
    if title.is_empty() && icon_url.is_empty() {
        return;
    }
    let key = format!("{title}|{icon_url}");
    if !seen.insert(key) {
        return;
    }
    out.push(json!({
        "title": title,
        "icon_url": icon_url,
    }));
}

fn qq_certifications(info: &Value) -> Vec<Value> {
    let mut out = Vec::new();
    let mut seen = HashSet::new();
    if let Some(info_card) = info.get("Certificate").and_then(|item| item.get("Info")) {
        collect_qq_certification(info_card, &mut out, &mut seen);
    }
    if let Some(items) = info.get("CertificateList").and_then(Value::as_array) {
        for entry in items {
            if let Some(button) = entry.get("ButtonInfo") {
                collect_qq_certification(button, &mut out, &mut seen);
            }
        }
    }
    out
}

fn qq_medals(info: &Value) -> Vec<Value> {
    let mut out = Vec::new();
    if let Some(items) = info.get("MedalList").and_then(Value::as_array) {
        for item in items {
            let name = first_string(item, &["Name", "name"]).trim().to_string();
            if name.is_empty() {
                continue;
            }
            out.push(json!({
                "name": name,
                "icon_url": normalize_https(&first_string(item, &["Icon", "icon_url"])),
                "level": first_i64(item, &["Level", "level"]).unwrap_or(0),
            }));
        }
    }
    out
}

fn qq_decorations(base: &Value) -> Vec<String> {
    let mut out = Vec::new();
    if let Some(pendant) = base.get("Pendant") {
        let has_entry = first_i64(pendant, &["HasEntry"]).unwrap_or(0) != 0;
        let id = first_i64(pendant, &["ID"]).unwrap_or(0) != 0;
        let is_default = first_i64(pendant, &["IsDefaultImg"]).unwrap_or(0) != 0;
        if (has_entry || id) && !is_default {
            out.push("头像挂件".to_string());
        }
    }
    if let Some(cosmetic) = base.get("PersonalCardCosmetic") {
        let configured = [
            "TopImageResourceURL",
            "BottomImageResourceURL",
            "LeftImageResourceURL",
            "RightImageResourceURL",
        ]
        .iter()
        .any(|key| !first_string(cosmetic, &[key]).trim().is_empty());
        if configured {
            out.push("个性名片".to_string());
        }
    }
    if !first_string(base, &["BackgroundImageVideoURL"])
        .trim()
        .is_empty()
    {
        out.push("动态背景".to_string());
    }
    out
}

fn map_qq_area(raw: &str) -> String {
    match raw.trim() {
        "" => String::new(),
        "1" => "内地".to_string(),
        "2" => "日韩".to_string(),
        "3" => "欧美".to_string(),
        other => other.to_string(),
    }
}

fn map_qq_genres(raw: &str) -> Vec<String> {
    let mut genres = Vec::new();
    for part in raw.split([',', '，', '/', '|']) {
        let code = part.trim();
        if code.is_empty() {
            continue;
        }
        let name = match code {
            "1" | "7" => "流行",
            "2" => "摇滚",
            "3" => "民谣",
            "4" => "电子",
            "5" => "爵士",
            "6" => "说唱",
            "8" | "11" => "R&B",
            "10" => "蓝调",
            "13" | "25" => "乡村",
            "14" | "33" => "古典",
            "19" => "中国风",
            "27" => "原声",
            "37" => "民族",
            "93" => "轻音乐",
            _ => continue,
        };
        if !genres.iter().any(|item| item == name) {
            genres.push(name.to_string());
        }
    }
    genres
}

fn split_qq_identity(raw: &str) -> Vec<String> {
    raw.split([',', '，', '/', '|'])
        .map(str::trim)
        .filter(|item| !item.is_empty() && !item.chars().all(|ch| ch.is_ascii_digit() || ch == '-'))
        .map(str::to_string)
        .collect()
}

async fn user_profile(State(state): State<SharedState>) -> ApiResult {
    let cred = require_login(&state.client)?;
    let euin = user_euin(&cred);
    let homepage = fetch_homepage_info(
        &state,
        json!({"uin": &euin, "IsQueryTabDetail": 1}),
        Some(cred.clone()),
    )
    .await;
    let info = homepage
        .as_ref()
        .and_then(|value| value.get("Info"))
        .cloned()
        .unwrap_or(Value::Null);
    let base = info.get("BaseInfo").cloned().unwrap_or(Value::Null);
    let vip = state
        .client
        .user()
        .get_vip_info(Some(cred.clone()))
        .await
        .ok();
    let power = state
        .client
        .sound_power()
        .get_detail(Some(cred.clone()))
        .await
        .ok();
    let signature = state
        .client
        .user()
        .get_music_gene(&euin, Some(cred.clone()))
        .await
        .ok()
        .map(|gene| gene.user_info_card.signature)
        .unwrap_or_default();
    let level = power
        .as_ref()
        .map(|item| item.power_info.level)
        .unwrap_or(0);
    let listen_seconds = power
        .as_ref()
        .map(|item| item.today_listen_time)
        .unwrap_or(0);
    let mut memberships = Vec::new();
    if let Some(vip) = &vip {
        let gold_active = vip.identity.vip > 0;
        if gold_active || vip.identity.level > 0 {
            let label = if vip.identity.level > 0 {
                format!("绿钻 Lv.{}", vip.identity.level)
            } else {
                "绿钻".to_string()
            };
            memberships.push(json!({
                "key": "vip",
                "label": label,
                "level": vip.identity.level,
                "active": gold_active,
                "expires_at": 0,
            }));
        }
        let huge_active = vip.identity.huge_vip > 0 || vip.svip > 0;
        if huge_active {
            let label = if vip.identity.level > 0 {
                format!("超级会员 Lv.{}", vip.identity.level)
            } else {
                "超级会员".to_string()
            };
            memberships.push(json!({
                "key": "hugevip",
                "label": label,
                "level": vip.identity.level,
                "active": huge_active,
                "expires_at": parse_date_ms(&vip.identity.huge_vip_end),
            }));
        }
    }
    let follows = info
        .pointer("/FollowNum/Num")
        .and_then(Value::as_i64)
        .unwrap_or(0);
    let followeds = info
        .pointer("/FansNum/Num")
        .and_then(Value::as_i64)
        .unwrap_or(0);
    let gender = info
        .pointer("/Gender/Gender")
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let constellation = info
        .pointer("/Constellation/Constellation")
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let location = info
        .pointer("/IP/Location")
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let account_type = qq_account_type(&base, &info);
    let certifications = qq_certifications(&info);
    let medals = qq_medals(&info);
    let medal_total = first_i64(&info, &["MedalTotalNum"])
        .unwrap_or(0)
        .max(medals.len() as i64);
    let decorations = qq_decorations(&base);
    Ok(ok(json!({
        "uid": cred.musicid,
        "nickname": first_string(&base, &["Name"]),
        "avatar_url": normalize_https(&first_string(&base, &["Avatar"])),
        "signature": signature,
        "vip_type": if vip.as_ref().is_some_and(|item| item.svip > 0 || item.identity.huge_vip > 0) { 1 } else { 0 },
        "user_type": first_i64(&base, &["UserType"]).unwrap_or(0),
        "level": level,
        "follows": follows,
        "followeds": followeds,
        "listen_songs": 0,
        "listen_seconds": listen_seconds,
        "create_days": 0,
        "memberships": memberships,
        "account_type": account_type,
        "gender": gender,
        "constellation": constellation,
        "location": location,
        "certifications": certifications,
        "medals": medals,
        "medal_total": medal_total,
        "decorations": decorations,
    })))
}

async fn user_detail(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let cred = require_login(&state.client)?;
    let uid = resolve_euin(
        &cred,
        params.uid.as_deref().or(params.id.as_deref()).unwrap_or(""),
    );
    let homepage = fetch_homepage_info(
        &state,
        json!({"uin": &uid, "IsQueryTabDetail": 1}),
        Some(cred.clone()),
    )
    .await
    .ok_or_else(|| api_error(StatusCode::BAD_GATEWAY, "读取用户主页失败"))?;
    let info = homepage.get("Info").cloned().unwrap_or(Value::Null);
    let base = info.get("BaseInfo").cloned().unwrap_or(Value::Null);
    let singer_mid = info
        .pointer("/Singer/SingerMid")
        .or_else(|| info.pointer("/Singer/SingerMID"))
        .or_else(|| info.pointer("/Singer/singer_mid"))
        .and_then(Value::as_str)
        .map(str::trim)
        .unwrap_or("");
    let is_singer = first_i64(&base, &["IsSinger"]).unwrap_or(0) != 0 || !singer_mid.is_empty();
    let signature = state
        .client
        .user()
        .get_music_gene(&uid, Some(cred.clone()))
        .await
        .ok()
        .map(|gene| gene.user_info_card.signature)
        .unwrap_or_default();
    let follows = info
        .pointer("/FollowNum/Num")
        .and_then(Value::as_i64)
        .unwrap_or(0);
    let followeds = info
        .pointer("/FansNum/Num")
        .and_then(Value::as_i64)
        .unwrap_or(0);
    let friends = info
        .pointer("/FriendsNum/Num")
        .and_then(Value::as_i64)
        .unwrap_or(0);
    let gender = info
        .pointer("/Gender/Gender")
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let constellation = info
        .pointer("/Constellation/Constellation")
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let followed = info.get("IsFollowed").and_then(Value::as_i64).unwrap_or(0) != 0;
    Ok(ok(json!({
        "user": {
            "id": uid,
            "nickname": first_string(&base, &["Name"]),
            "avatar_url": normalize_https(&first_string(&base, &["Avatar"])),
            "signature": signature,
            "description": "",
            "identify_desc": "",
            "user_type": if is_singer { 1 } else { 0 },
            "auth_status": if is_singer { 1 } else { 0 },
            "follows": follows,
            "followeds": followeds,
            "friends": friends,
            "gender": gender,
            "constellation": constellation,
            "playlist_count": 0,
            "all_subscribed_count": 0,
            "level": 0,
            "listen_songs": 0,
            "followed": followed,
            "follow_time": 0,
        }
    })))
}

async fn user_profile_playlists(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let cred = require_login(&state.client)?;
    let uid = params.uid.as_deref().unwrap_or("").trim();
    let is_self = uid.is_empty() || uid == user_euin(&cred) || uid == cred.musicid.to_string();
    if !is_self {
        return Ok(ok(json!({ "playlists": [], "has_more": false })));
    }
    let page = params.page.unwrap_or(1).max(1);
    let limit = params.limit.unwrap_or(30).clamp(1, 100);
    let offset = params.offset.unwrap_or(0).max(0);
    let response = state
        .client
        .user()
        .get_created_songlist(cred.musicid, Some(cred))
        .await
        .map_err(upstream_error)?;
    let all = response
        .playlists
        .iter()
        .filter(|item| item.songlist.dirid != LIKE_DIRID)
        .collect::<Vec<_>>();
    let start = if offset > 0 {
        offset as usize
    } else {
        ((page - 1) * limit) as usize
    };
    let playlists = all
        .iter()
        .skip(start)
        .take(limit as usize)
        .map(|item| map_user_playlist_entry(item))
        .collect::<Vec<_>>();
    let has_more = start + playlists.len() < all.len();
    Ok(ok(json!({ "playlists": playlists, "has_more": has_more })))
}

async fn relation_list(
    state: &SharedState,
    params: &BasicParams,
    kind: &str,
) -> Result<Json<Value>, (StatusCode, Json<Value>)> {
    let cred = require_login(&state.client)?;
    let euin = resolve_euin(&cred, params.uid.as_deref().unwrap_or(""));
    let page = params.page.unwrap_or(1).max(1)
        + (params.offset.unwrap_or(0).max(0) / params.limit.unwrap_or(30).clamp(1, 100));
    let limit = params.limit.unwrap_or(30).clamp(1, 100);
    let user = state.client.user();
    let paged = match kind {
        "followers" => user.get_fans(&euin, page, limit, Some(cred)),
        "artists" => user.get_follow_singers(&euin, page, limit, Some(cred)),
        _ => user.get_follow_user(&euin, page, limit, Some(cred)),
    };
    let response = paged.await.map_err(upstream_error)?;
    if kind == "artists" {
        let artists = response
            .users
            .iter()
            .map(map_relation_singer)
            .collect::<Vec<_>>();
        return Ok(ok(json!({
            "artists": artists,
            "total": response.total,
            "has_more": response.has_more,
        })));
    }
    Ok(ok(json!({
        "users": response.users.iter().map(map_relation_user).collect::<Vec<_>>(),
        "total": response.total,
        "has_more": response.has_more,
    })))
}

async fn user_follows(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    relation_list(&state, &params, "follows").await
}

async fn user_followers(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    relation_list(&state, &params, "followers").await
}

async fn artist_sublist(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    relation_list(&state, &params, "artists").await
}

async fn set_user_follow() -> ApiResult {
    Err(api_error(
        StatusCode::NOT_IMPLEMENTED,
        "QQ 音乐暂不支持在应用内关注用户",
    ))
}

async fn set_artist_follow() -> ApiResult {
    Err(api_error(
        StatusCode::NOT_IMPLEMENTED,
        "QQ 音乐暂不支持在应用内关注歌手",
    ))
}

async fn user_artist(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let cred = state.client.credential();
    let uid = resolve_euin(
        &cred,
        params.uid.as_deref().or(params.id.as_deref()).unwrap_or(""),
    );
    let credential = cred.is_valid().then(|| cred.clone());
    let homepage = fetch_homepage_info(
        &state,
        json!({"uin": uid, "IsQueryTabDetail": 1}),
        credential,
    )
    .await;
    let singer = homepage
        .as_ref()
        .and_then(|value| value.pointer("/Info/Singer"))
        .cloned();
    if let Some(singer) = singer {
        let mid = first_string(&singer, &["SingerMid", "SingerMID", "singer_mid"]);
        if !mid.trim().is_empty() {
            let name = first_string(&singer, &["Name", "SingerName"]);
            let pic = first_string(&singer, &["SingerPic"]);
            let cover = if pic.trim().is_empty() {
                photo_new_cover_url("T001", &mid, CoverSize::S300)
            } else {
                normalize_https(&pic)
            };
            return Ok(ok(json!({
                "artist": {
                    "id": mid,
                    "name": name,
                    "cover": cover,
                    "avatar": cover,
                    "alias": [],
                    "album_count": 0,
                    "track_count": 0,
                    "source": "qq",
                }
            })));
        }
    }
    Ok(ok(json!({ "artist": null })))
}

fn qq_gene_base_fields(base: &Value) -> (String, String, String, String) {
    (
        first_string(base, &["TypeTitle", "type_title"]),
        first_string(base, &["KeyWord", "keyword"]),
        first_string(base, &["Slogan", "slogan"]),
        normalize_https(&first_string(base, &["Pic", "pic"])),
    )
}

fn qq_gene_first_base(raw: &Value, key: &str) -> Option<Value> {
    raw.get(key)?.as_array()?.first()?.get("Base").cloned()
}

fn qq_gene_card(raw: &Value, show_type: i64) -> Option<Value> {
    let (kind, base): (&str, Value) = match show_type {
        20 => ("singers", qq_gene_first_base(raw, "Singers")?),
        30 => ("ages", qq_gene_first_base(raw, "Ages")?),
        51 => ("bpm", raw.pointer("/BPM/Base").cloned()?),
        53 => ("grooving", raw.pointer("/Grooving/Base").cloned()?),
        54 => ("personality", raw.pointer("/Personality/Base").cloned()?),
        70 => (
            "time_preference",
            raw.pointer("/TimePreference/Base").cloned()?,
        ),
        80 => (
            "character_color",
            raw.pointer("/CharacterColor/Base").cloned()?,
        ),
        90 => {
            let items = raw
                .pointer("/StatusIndex/Base")
                .and_then(Value::as_array)
                .map(|list| {
                    list.iter()
                        .filter_map(|item| {
                            let title = first_string(item, &["TypeTitle", "title"]);
                            if title.trim().is_empty() {
                                return None;
                            }
                            let value = first_i64(item, &["Num", "num"])
                                .map(|num| num.to_string())
                                .unwrap_or_else(|| first_string(item, &["Num"]));
                            Some(json!({
                                "title": title,
                                "value": value,
                                "pic": normalize_https(&first_string(item, &["Pic", "pic"])),
                                "subtitle": first_string(item, &["EnglishName", "english_name"]),
                            }))
                        })
                        .collect::<Vec<_>>()
                })
                .unwrap_or_default();
            if items.is_empty() {
                return None;
            }
            return Some(json!({
                "show_type": show_type,
                "kind": "status",
                "title": "情绪状态",
                "keyword": "",
                "slogan": "",
                "pic": "",
                "value": "",
                "items": items,
            }));
        }
        _ => return None,
    };
    let (title, keyword, slogan, pic) = qq_gene_base_fields(&base);
    if title.trim().is_empty() && keyword.trim().is_empty() && slogan.trim().is_empty() {
        return None;
    }
    let value = match show_type {
        30 => raw
            .get("Ages")
            .and_then(Value::as_array)
            .and_then(|list| list.first())
            .map(|item| first_string(item, &["ChangeAgeTag"]))
            .unwrap_or_default(),
        51 => {
            let min = first_i64(raw.get("BPM").unwrap_or(&Value::Null), &["MinScore"]).unwrap_or(0);
            let max = first_i64(raw.get("BPM").unwrap_or(&Value::Null), &["MaxScore"]).unwrap_or(0);
            if max > 0 {
                format!("{min} - {max} BPM")
            } else {
                String::new()
            }
        }
        _ => String::new(),
    };
    Some(json!({
        "show_type": show_type,
        "kind": kind,
        "title": title,
        "keyword": keyword,
        "slogan": slogan,
        "pic": pic,
        "value": value,
        "items": Vec::<Value>::new(),
    }))
}

async fn music_gene(State(state): State<SharedState>) -> ApiResult {
    let cred = require_login(&state.client)?;
    let euin = user_euin(&cred);
    let raw: Value = state
        .client
        .cgi(
            "music.recommend.UserProfileSettingSvr",
            "GetProfileReport",
            json!({"VisitAccount": euin}),
        )
        .credential(cred)
        .await
        .map_err(upstream_error)?;
    let card = raw.get("UserInfoCard").cloned().unwrap_or(Value::Null);
    let report = raw
        .pointer("/ListeningReport/Report")
        .and_then(Value::as_array);
    let monthly_report = report
        .map(|items| {
            items
                .iter()
                .filter_map(|item| {
                    let month = first_i64(item, &["Month", "month"])?;
                    let num = first_i64(item, &["Num", "num"]).unwrap_or(0);
                    Some(json!({"month": month, "num": num}))
                })
                .collect::<Vec<_>>()
        })
        .unwrap_or_default();
    let current_month = first_i64(&raw, &["ListeningReport/CurrentMonth"])
        .or_else(|| {
            raw.pointer("/ListeningReport/CurrentMonth")
                .and_then(Value::as_i64)
        })
        .unwrap_or(0);
    let mut sort_order = raw
        .get("SortArray")
        .and_then(Value::as_array)
        .or_else(|| raw.get("sortCard").and_then(Value::as_array))
        .map(|items| items.iter().filter_map(Value::as_i64).collect::<Vec<_>>())
        .unwrap_or_default();
    if sort_order.is_empty() {
        sort_order = vec![90, 20, 54, 30, 70, 80, 51, 53];
    }
    let mut cards = Vec::new();
    for show_type in sort_order {
        if let Some(card) = qq_gene_card(&raw, show_type) {
            if !cards.iter().any(|item: &Value| {
                item.get("show_type").and_then(Value::as_i64) == Some(show_type)
            }) {
                cards.push(card);
            }
        }
    }
    let tags = raw
        .pointer("/DeepseekInterpretation/Tags")
        .and_then(Value::as_array)
        .map(|items| {
            items
                .iter()
                .filter_map(Value::as_str)
                .map(str::trim)
                .filter(|item| !item.is_empty())
                .map(str::to_string)
                .collect::<Vec<_>>()
        })
        .unwrap_or_default();
    let interpretation_cards = raw
        .pointer("/DeepseekInterpretation/Cards")
        .and_then(Value::as_array)
        .map(|items| {
            items
                .iter()
                .filter_map(|item| {
                    let title = first_string(item, &["Title", "title"]);
                    let content = first_string(item, &["Content", "content"]);
                    if title.trim().is_empty() && content.trim().is_empty() {
                        return None;
                    }
                    Some(json!({"title": title, "content": content}))
                })
                .collect::<Vec<_>>()
        })
        .unwrap_or_default();
    let main_description = first_string(
        raw.get("MainDescription").unwrap_or(&Value::Null),
        &["Description", "description"],
    );
    Ok(ok(json!({
        "nickname": first_string(&card, &["NickName", "nickname"]),
        "avatar_url": normalize_https(&first_string(&card, &["HeadUrl", "head_url"])),
        "signature": first_string(&card, &["Signature", "signature"]),
        "current_month": current_month,
        "monthly_report": monthly_report,
        "main_description": main_description,
        "tags": tags,
        "interpretation_cards": interpretation_cards,
        "cards": cards,
    })))
}

async fn user_level(State(state): State<SharedState>) -> ApiResult {
    let cred = require_login(&state.client)?;
    let power = state
        .client
        .sound_power()
        .get_detail(Some(cred))
        .await
        .map_err(upstream_error)?;
    let info = &power.power_info;
    let progress = if info.next_value > 0 {
        info.current_value as f64 / info.next_value as f64
    } else {
        0.0
    };
    Ok(ok(json!({
        "level": info.level,
        "progress": progress,
        "nowPlayCount": info.current_value,
        "nextPlayCount": info.next_value,
        "nowLoginCount": 0,
        "nextLoginCount": 0,
        "info": power.equity_text,
    })))
}

/// QQ 的艺人百科字段是自定义 XML（`<info><id>...`、`<desc>`、`<basic>`、
/// `<other>` 等），直接显示会把标签原样暴露出来。这里解析成简介与普通章节。
fn parse_qq_artist_wiki(raw: &str) -> (String, Vec<(String, String)>) {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return (String::new(), Vec::new());
    }
    if !trimmed.contains('<') {
        return (normalize_plain_text(trimmed), Vec::new());
    }

    let mut desc = extract_xml_block(trimmed, "desc")
        .map(|value| clean_qq_markup_text(&value))
        .unwrap_or_default();
    let mut sections = Vec::new();
    if let Some(basic) = extract_xml_block(trimmed, "basic") {
        let rows = extract_qq_wiki_items(&basic)
            .into_iter()
            .map(|(key, value)| format!("{key}：{value}"))
            .collect::<Vec<_>>();
        if !rows.is_empty() {
            sections.push(("基本信息".to_string(), rows.join("\n")));
        }
    }
    if let Some(other) = extract_xml_block(trimmed, "other") {
        sections.extend(extract_qq_wiki_items(&other));
    }
    if desc.is_empty() && sections.is_empty() {
        desc = clean_qq_markup_text(trimmed);
    }
    (desc, sections)
}

fn qq_artist_brief_text(brief: &str, wiki: &str) -> String {
    let brief = clean_qq_markup_text(brief);
    if !brief.is_empty() {
        return brief;
    }
    parse_qq_artist_wiki(wiki).0
}

fn extract_xml_block(input: &str, tag: &str) -> Option<String> {
    let open = format!("<{tag}");
    let mut search = 0;
    let content_start = loop {
        let start = search + input[search..].find(&open)?;
        let after = &input[start + open.len()..];
        let boundary = after
            .chars()
            .next()
            .is_some_and(|ch| ch == '>' || ch.is_whitespace());
        if boundary {
            let end = start + open.len() + after.find('>')? + 1;
            if !input[start..end].trim_end_matches('>').ends_with('/') {
                break end;
            }
        }
        search = start + open.len();
    };
    let close = format!("</{tag}");
    let rest = &input[content_start..];
    let close_start = rest.find(&close)?;
    let after_close = &rest[close_start + close.len()..];
    after_close.find('>')?;
    Some(rest[..close_start].to_string())
}

fn extract_qq_wiki_items(block: &str) -> Vec<(String, String)> {
    let mut items = Vec::new();
    let mut rest = block;
    while let Some(start) = rest.find("<item>") {
        let after = &rest[start + "<item>".len()..];
        let Some(end) = after.find("</item>") else {
            break;
        };
        let item = &after[..end];
        let key = extract_xml_block(item, "key")
            .map(|value| clean_qq_markup_text(&value))
            .unwrap_or_default();
        let value = extract_xml_block(item, "value")
            .map(|value| clean_qq_markup_text(&value))
            .unwrap_or_default();
        if !key.is_empty() && !value.is_empty() {
            items.push((key, value));
        }
        rest = &after[end + "</item>".len()..];
    }
    items
}

fn clean_qq_markup_text(raw: &str) -> String {
    let unwrapped = unwrap_xml_cdata(raw);
    let stripped = strip_markup_tags(&unwrapped);
    normalize_plain_text(&decode_html_entities(&stripped))
}

fn unwrap_xml_cdata(input: &str) -> String {
    let mut output = String::with_capacity(input.len());
    let mut rest = input;
    while let Some(start) = rest.find("<![CDATA[") {
        output.push_str(&rest[..start]);
        let after = &rest[start + "<![CDATA[".len()..];
        if let Some(end) = after.find("]]>") {
            output.push_str(&after[..end]);
            rest = &after[end + "]]>".len()..];
        } else {
            output.push_str(after);
            rest = "";
            break;
        }
    }
    output.push_str(rest);
    output
}

fn strip_markup_tags(input: &str) -> String {
    let mut output = String::with_capacity(input.len());
    let mut rest = input;
    while let Some(start) = rest.find('<') {
        output.push_str(&rest[..start]);
        let after = &rest[start..];
        let Some(end) = after.find('>') else {
            output.push_str(after);
            return output;
        };
        let tag = after[1..end].trim();
        let name = tag
            .trim_start_matches('/')
            .split(|ch: char| ch.is_whitespace() || ch == '/')
            .next()
            .unwrap_or("")
            .to_ascii_lowercase();
        let block = matches!(
            name.as_str(),
            "p" | "div" | "li" | "tr" | "h1" | "h2" | "h3" | "h4" | "h5" | "h6"
        );
        if name == "br" || (block && tag.starts_with('/')) {
            output.push('\n');
        }
        rest = &after[end + 1..];
    }
    output.push_str(rest);
    output
}

fn decode_html_entities(input: &str) -> String {
    let mut output = String::with_capacity(input.len());
    let mut rest = input;
    while let Some(start) = rest.find('&') {
        output.push_str(&rest[..start]);
        let after = &rest[start + 1..];
        let Some(semi) = after.find(';') else {
            output.push_str(&rest[start..]);
            return output;
        };
        if semi == 0 || semi > 12 {
            output.push('&');
            rest = after;
            continue;
        }
        let entity = &after[..semi];
        let decoded = match entity {
            "amp" => Some('&'),
            "lt" => Some('<'),
            "gt" => Some('>'),
            "quot" => Some('"'),
            "apos" => Some('\''),
            "nbsp" | "ensp" | "emsp" => Some(' '),
            "ldquo" => Some('“'),
            "rdquo" => Some('”'),
            "lsquo" => Some('‘'),
            "rsquo" => Some('’'),
            "mdash" => Some('—'),
            "ndash" => Some('–'),
            "hellip" => Some('…'),
            "middot" => Some('·'),
            _ if entity.starts_with("#x") || entity.starts_with("#X") => {
                u32::from_str_radix(&entity[2..], 16)
                    .ok()
                    .and_then(char::from_u32)
            }
            _ if entity.starts_with('#') => {
                entity[1..].parse::<u32>().ok().and_then(char::from_u32)
            }
            _ => None,
        };
        if let Some(ch) = decoded {
            output.push(ch);
            rest = &after[semi + 1..];
        } else {
            output.push('&');
            rest = after;
        }
    }
    output.push_str(rest);
    output
}

fn normalize_plain_text(input: &str) -> String {
    let normalized = input.replace("\r\n", "\n").replace('\r', "\n");
    let mut lines: Vec<String> = Vec::new();
    for raw_line in normalized.lines() {
        let line = raw_line.replace('\t', " ");
        let trimmed = line.trim();
        if trimmed.is_empty() {
            if !lines.is_empty() && lines.last().is_some_and(|line| !line.is_empty()) {
                lines.push(String::new());
            }
        } else {
            let collapsed = trimmed
                .split(' ')
                .filter(|part| !part.is_empty())
                .collect::<Vec<_>>()
                .join(" ");
            lines.push(collapsed);
        }
    }
    while lines.last().is_some_and(|line| line.is_empty()) {
        lines.pop();
    }
    lines.join("\n")
}

async fn artist_detail(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .or(params.uid.as_deref())
        .map(str::trim)
        .filter(|value| !value.is_empty())
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing artist id"))?;
    let mut name = String::new();
    let mut avatar = String::new();
    let mut brief_desc = String::new();
    let mut album_count = 0;
    let mut track_count = 0;
    let mut foreign_name = String::new();
    let mut area = String::new();
    let mut birthday = String::new();
    let mut debut = String::new();
    let mut identity = String::new();
    let mut instrument = String::new();
    let mut genre = String::new();
    let mut photos = Vec::new();
    if let Ok(desc) = state.client.singer().get_desc(&[id]).await {
        if let Some(singer) = desc.singer_list.first() {
            name = singer.basic_info.name.clone();
            if name.is_empty() {
                name = singer.basic_info.title.clone();
            }
            brief_desc = qq_artist_brief_text(&singer.ex_info.desc, &singer.wiki);
            if !singer.pic.pic.is_empty() {
                avatar = singer.pic.pic.clone();
            }
            foreign_name = singer.ex_info.foreign_name.trim().to_string();
            area = map_qq_area(&singer.ex_info.area);
            birthday = singer.ex_info.birthday.trim().to_string();
            debut = singer.ex_info.enter.trim().to_string();
            identity = singer.ex_info.identity.trim().to_string();
            instrument = singer.ex_info.instrument.trim().to_string();
            genre = singer.ex_info.genre.clone();
            for photo in &singer.photos {
                let url = if !photo.big.trim().is_empty() {
                    normalize_https(&photo.big)
                } else {
                    normalize_https(&photo.small)
                };
                if !url.is_empty() && !photos.contains(&url) {
                    photos.push(url);
                }
            }
        }
    }
    if let Ok(info) = state.client.singer().get_info(id).await {
        if name.is_empty() {
            name = info.singer.name.clone();
            if name.is_empty() {
                name = info.base_info.name.clone();
            }
        }
        if avatar.is_empty() {
            avatar = info.base_info.avatar.clone();
        }
    }
    if let Ok(songs) = state
        .client
        .singer()
        .get_songs_list(id, 1, 1, OrderType::Hot)
        .await
    {
        track_count = songs.total_num;
    }
    if let Ok(albums) = state
        .client
        .singer()
        .get_album_list(id, 1, 1, OrderType::Hot, None)
        .await
    {
        album_count = albums.total;
    }
    let mv_count = 0;
    let cover = if avatar.is_empty() {
        photo_new_cover_url("T001", id, CoverSize::S500)
    } else {
        normalize_https(&avatar)
    };
    let instrument = if instrument
        .chars()
        .all(|ch| ch.is_ascii_digit() || ch == '-')
    {
        String::new()
    } else {
        instrument
    };
    Ok(ok(json!({
        "artist": {
            "id": id,
            "name": name,
            "cover": cover,
            "avatar": cover,
            "alias": [],
            "trans_names": [],
            "foreign_name": foreign_name,
            "identities": split_qq_identity(&identity),
            "genres": map_qq_genres(&genre),
            "area": area,
            "birthday": birthday,
            "debut": debut,
            "instrument": instrument,
            "photos": photos,
            "identify_tag": [],
            "brief_desc": brief_desc,
            "album_count": album_count,
            "track_count": track_count,
            "mv_count": mv_count,
            "source": "qq",
        },
        "identify": null,
        "identify_desc": "",
        "secondary_identities": [],
        "video_count": mv_count,
    })))
}

async fn artist_follow_count(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params.id.as_deref().unwrap_or("").trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "missing artist id"));
    }
    let cred = state.client.credential();
    let credential = cred.is_valid().then(|| cred.clone());
    let mut fans_count = 0;
    let mut follow_count = 0;
    let mut followed = false;
    if let Some(homepage) = fetch_homepage_info(&state, json!({"SingerMid": id}), credential).await
    {
        if let Some(info) = homepage.get("Info") {
            fans_count = info
                .pointer("/FansNum/Num")
                .and_then(Value::as_i64)
                .unwrap_or(0);
            follow_count = info
                .pointer("/FollowNum/Num")
                .and_then(Value::as_i64)
                .unwrap_or(0);
            followed = info.get("IsFollowed").and_then(Value::as_i64).unwrap_or(0) != 0;
        }
    }
    if fans_count == 0 && cred.is_valid() {
        if let Ok(list) = state
            .client
            .user()
            .get_follow_singers(&user_euin(&cred), 1, 100, Some(cred))
            .collect_items(Some(500))
            .await
        {
            if let Some(item) = list.iter().find(|item| item.mid == id) {
                followed = true;
                fans_count = item.fan_num;
            }
        }
    }
    Ok(ok(json!({
        "followed": followed,
        "fans_count": fans_count,
        "follow_count": follow_count,
        "follow_days": 0,
        "follow_day": "",
    })))
}

async fn artist_top_songs(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .or(params.uid.as_deref())
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing artist id"))?;
    let response = state
        .client
        .singer()
        .get_songs_list(id, 5, 1, OrderType::Hot)
        .await
        .map_err(upstream_error)?;
    Ok(ok(json!({
        "tracks": response.song_list.iter().map(map_song).collect::<Vec<_>>(),
        "more": response.total_num > 5,
    })))
}

async fn artist_songs(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing artist id"))?;
    let limit = params.limit.unwrap_or(50).clamp(1, 100);
    let offset = params.offset.unwrap_or(0).max(0);
    let page = offset / limit + 1;
    let order =
        if params.order.as_deref() == Some("time") || params.order.as_deref() == Some("latest") {
            OrderType::Latest
        } else {
            OrderType::Hot
        };
    let response = state
        .client
        .singer()
        .get_songs_list(id, limit, page, order)
        .await
        .map_err(upstream_error)?;
    let total = response.total_num;
    Ok(ok(json!({
        "tracks": response.song_list.iter().map(map_song).collect::<Vec<_>>(),
        "total": total,
        "has_more": offset + limit < total,
    })))
}

async fn artist_albums(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing artist id"))?;
    let limit = params.limit.unwrap_or(30).clamp(1, 100);
    let offset = params.offset.unwrap_or(0).max(0);
    let page = offset / limit + 1;
    let response = state
        .client
        .singer()
        .get_album_list(id, limit, page, OrderType::Latest, None)
        .await
        .map_err(upstream_error)?;
    let total = response.total;
    Ok(ok(json!({
        "albums": response.album_list.iter().map(map_artist_album).collect::<Vec<_>>(),
        "has_more": offset + limit < total,
    })))
}

async fn artist_desc(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing artist id"))?;
    let response = state
        .client
        .singer()
        .get_desc(&[id])
        .await
        .map_err(upstream_error)?;
    let (brief_desc, wiki) = match response.singer_list.first() {
        Some(singer) => (singer.ex_info.desc.clone(), singer.wiki.clone()),
        None => (String::new(), String::new()),
    };
    let brief_desc = clean_qq_markup_text(&brief_desc);
    let (wiki_desc, wiki_sections) = parse_qq_artist_wiki(&wiki);
    let text = if !brief_desc.is_empty() {
        brief_desc.clone()
    } else {
        wiki_desc.clone()
    };
    let mut introduction = Vec::new();
    if !wiki_desc.is_empty() && wiki_desc != brief_desc {
        introduction.push(json!({ "title": "百科简介", "text": wiki_desc }));
    }
    for (title, section_text) in wiki_sections {
        introduction.push(json!({ "title": title, "text": section_text }));
    }
    Ok(ok(json!({
        "brief_desc": text,
        "introduction": introduction,
    })))
}

async fn similar_artists(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing artist id"))?;
    let response = state
        .client
        .singer()
        .get_similar(id, 10)
        .await
        .map_err(upstream_error)?;
    Ok(ok(json!({
        "artists": response.singerlist.iter().map(map_similar_singer).collect::<Vec<_>>(),
    })))
}

async fn private_message_history(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let cred = require_login(&state.client)?;
    let uid = params
        .uid
        .as_deref()
        .map(str::trim)
        .filter(|value| !value.is_empty())
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing uid"))?;
    let limit = params.limit.unwrap_or(50).clamp(1, 100);
    let session = state
        .client
        .private_message()
        .get_sessions(
            SessionListOptions {
                encrypt_from_uin: Some(uid.to_string()),
                size: 1,
                ..SessionListOptions::default()
            },
            Some(cred.clone()),
        )
        .await
        .map_err(upstream_error)?
        .sessions
        .into_iter()
        .next();
    let Some(session) = session else {
        return Ok(ok(json!({ "messages": [] })));
    };
    let peer_uin = session
        .user
        .as_ref()
        .map(|user| user.uin.clone())
        .filter(|value| !value.is_empty())
        .unwrap_or_else(|| uid.to_string());
    let messages = state
        .client
        .private_message()
        .get_messages(
            MessageListOptions {
                session_id: session.session_id.clone(),
                user_id: peer_uin,
                size: limit,
                ..MessageListOptions::default()
            },
            Some(cred),
        )
        .await
        .map_err(upstream_error)?
        .messages;
    Ok(ok(json!({
        "messages": messages.iter().map(map_private_message).collect::<Vec<_>>(),
    })))
}

async fn send_private_message(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let cred = require_login(&state.client)?;
    let uid = params
        .uid
        .as_deref()
        .map(str::trim)
        .filter(|value| !value.is_empty())
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing uid"))?;
    let message = params.msg.as_deref().unwrap_or("").trim();
    if message.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "消息不能为空"));
    }
    let session = state
        .client
        .private_message()
        .get_sessions(
            SessionListOptions {
                encrypt_from_uin: Some(uid.to_string()),
                size: 1,
                ..SessionListOptions::default()
            },
            Some(cred.clone()),
        )
        .await
        .map_err(upstream_error)?
        .sessions
        .into_iter()
        .next();
    let Some(session) = session else {
        return Err(api_error(StatusCode::NOT_FOUND, "未找到该用户的私信会话"));
    };
    let peer_uin = session
        .user
        .as_ref()
        .map(|user| user.uin.clone())
        .filter(|value| !value.is_empty())
        .unwrap_or_else(|| uid.to_string());
    let last = session.new_msg.as_ref();
    let options = SendMessageOptions {
        session_id: session.session_id.clone(),
        last_id: last.map(|msg| msg.id.clone()).unwrap_or_default(),
        last_msg_seq: last.map(|msg| msg.sequence).unwrap_or(0),
        meta_data: Some(json!({ "content": message })),
        client_key: format!("laetibeat-{}", now_millis()),
        ..SendMessageOptions::default()
    };
    let _ = state
        .client
        .private_message()
        .send_message(&peer_uin, 0, options, Some(cred))
        .await
        .map_err(upstream_error)?;
    Ok(ok(json!({ "sent": true })))
}

async fn share_private_message() -> ApiResult {
    Err(api_error(
        StatusCode::NOT_IMPLEMENTED,
        "QQ 音乐暂不支持分享卡片",
    ))
}

async fn empty_songs() -> ApiResult {
    Ok(ok(json!({ "songs": [] })))
}

async fn empty_playlists() -> ApiResult {
    Ok(ok(json!({ "playlists": [] })))
}

async fn empty_albums() -> ApiResult {
    Ok(ok(json!({ "albums": [] })))
}

async fn empty_artists() -> ApiResult {
    Ok(ok(json!({ "artists": [] })))
}

async fn unsupported_scrobble() -> ApiResult {
    Err(api_error(
        StatusCode::NOT_IMPLEMENTED,
        "QQ 音乐暂不支持听歌上报",
    ))
}

async fn recommend_playlists(
    State(state): State<SharedState>,
    Query(_params): Query<BasicParams>,
) -> ApiResult {
    let response = state
        .client
        .recommend()
        .get_recommend_songlist(1, 20)
        .await
        .map_err(upstream_error)?;
    Ok(ok(Value::Array(
        response
            .songlists
            .iter()
            .map(map_recommend_playlist)
            .collect::<Vec<_>>(),
    )))
}

async fn top_lists(State(state): State<SharedState>) -> ApiResult {
    let response = state
        .client
        .top()
        .get_category()
        .await
        .map_err(upstream_error)?;
    let lists = response
        .group
        .iter()
        .flat_map(|group| group.toplist.iter())
        .map(map_top_list)
        .collect::<Vec<_>>();
    Ok(ok(json!({ "toplists": lists })))
}

async fn top_list_songs(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let raw = params
        .toplist_id
        .as_deref()
        .or(params.id.as_deref())
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing toplist id"))?;
    let id = raw
        .parse::<i64>()
        .map_err(|_| api_error(StatusCode::BAD_REQUEST, "invalid toplist id"))?;
    let limit = params.limit.unwrap_or(100).clamp(1, 300);
    let page = params.offset.unwrap_or(0).max(0) / limit + 1;
    let response = state
        .client
        .top()
        .get_detail(id, limit, page, false)
        .await
        .map_err(upstream_error)?;
    Ok(ok(json!({
        "songs": response.songs.iter().map(map_song).collect::<Vec<_>>(),
    })))
}

async fn hot_songs(
    State(state): State<SharedState>,
    Query(params): Query<BasicParams>,
) -> ApiResult {
    let limit = params.limit.unwrap_or(20).clamp(1, 100);
    // QQ 热歌榜 topId = 26。
    let response = state
        .client
        .top()
        .get_detail(26, limit, 1, false)
        .await
        .map_err(upstream_error)?;
    Ok(ok(json!({
        "songs": response.songs.iter().map(map_song).collect::<Vec<_>>(),
    })))
}

fn ok(data: Value) -> Json<Value> {
    Json(json!({ "code": 200, "msg": "ok", "data": data }))
}

fn map_song(song: &Song) -> Value {
    let (size, bitrate) = if song.file.size_flac > 0 {
        (song.file.size_flac, 900)
    } else if song.file.size_320mp3 > 0 {
        (song.file.size_320mp3, 320)
    } else {
        (song.file.size_128mp3, 128)
    };
    let artist_id = song
        .singer
        .first()
        .map(|singer| singer.mid.clone())
        .unwrap_or_default();
    json!({
        "id": song.mid,
        "name": song.name,
        "artist": song.singer_names(),
        "artist_id": artist_id,
        "album": song.album.name,
        "album_id": song.album.mid,
        "duration": song.interval,
        "size": size,
        "bitrate": bitrate,
        "source": "qq",
        "cover": song.cover_url(CoverSize::S300),
        "link": format!("https://y.qq.com/n/ryqq/songDetail/{}", song.mid),
        "is_vip": song.requires_vip(),
        "extra": {
            "platformId": song.mid,
            "songId": song.mid,
            "songmid": song.mid,
            "media_mid": song.file.media_mid,
            "song_id": song.id.to_string(),
            "song_type": song.r#type.to_string(),
            "source": "qq",
        }
    })
}

fn map_playlist_search(item: &SongListSearch) -> Value {
    json!({
        "id": item.songlist.id.to_string(),
        "name": item.songlist.title,
        "cover": normalize_https(&item.songlist.picurl),
        "track_count": item.songlist.songnum,
        "play_count": item.songlist.listennum,
        "creator": item.nickname,
        "creator_id": "",
        "special_type": 0,
        "description": item.songlist.desc,
        "source": "qq",
        "link": format!("https://y.qq.com/n/ryqq/playlist/{}", item.songlist.id),
        "extra": {
            "dirid": item.songlist.dirid.to_string(),
            "source": "qq",
        }
    })
}

fn map_user_playlist(item: &UserPlaylistSummary) -> Value {
    json!({
        "id": item.songlist.id.to_string(),
        "name": item.songlist.title,
        "cover": normalize_https(&item.songlist.picurl),
        "track_count": item.songlist.songnum,
        "play_count": item.songlist.listennum,
        "creator": item.nick,
        "creator_id": item.uin,
        "special_type": 0,
        "description": item.songlist.desc,
        "source": "qq",
        "extra": {
            "dirid": item.songlist.dirid.to_string(),
            "source": "qq",
        }
    })
}

fn map_user_playlist_entry(item: &UserPlaylistSummary) -> Value {
    json!({
        "id": item.songlist.id.to_string(),
        "name": item.songlist.title,
        "cover": normalize_https(&item.songlist.picurl),
        "track_count": item.songlist.songnum,
        "play_count": item.songlist.listennum,
        "creator": item.nick,
        "creator_id": item.uin,
        "special_type": 0,
        "subscribed": false,
        "description": item.songlist.desc,
        "source": "qq",
    })
}

fn map_fav_playlist(item: &UserFavSonglistItem) -> Value {
    json!({
        "id": item.songlist.id.to_string(),
        "name": item.songlist.title,
        "cover": normalize_https(&item.songlist.picurl),
        "track_count": item.songlist.songnum,
        "play_count": item.songlist.listennum,
        "creator": item.nickname,
        "creator_id": item.uin,
        "special_type": 0,
        "subscribed": true,
        "description": item.songlist.desc,
        "source": "qq",
    })
}

fn map_recommend_playlist(item: &qqmusic_api::models::recommend::RecommendSonglistItem) -> Value {
    json!({
        "id": item.id.to_string(),
        "name": item.title,
        "cover": normalize_https(&item.picurl),
        "track_count": item.songnum,
        "play_count": item.listennum,
        "creator": item.creator_nick,
        "description": item.desc,
        "source": "qq",
        "extra": {
            "dirid": item.dirid.to_string(),
            "source": "qq",
        }
    })
}

fn map_top_list(item: &qqmusic_api::models::top::TopSummary) -> Value {
    let cover = if !item.head_pic_url.is_empty() {
        item.head_pic_url.clone()
    } else if !item.front_pic_url.is_empty() {
        item.front_pic_url.clone()
    } else {
        item.songs
            .first()
            .map(|song| song.cover.clone())
            .unwrap_or_default()
    };
    json!({
        "id": item.id.to_string(),
        "name": item.name,
        "cover": normalize_https(&cover),
        "description": item.intro,
        "update_frequency": item.update_time,
        "track_count": item.total_num,
        "play_count": item.listen_num,
        "source": "qq",
    })
}

fn map_album_search(item: &AlbumSearch) -> Value {
    let artist = if !item.singer.is_empty() {
        item.singer.clone()
    } else {
        item.singer_list
            .iter()
            .map(|singer| singer.name.as_str())
            .collect::<Vec<_>>()
            .join("/")
    };
    let cover = if !item.pic.is_empty() {
        normalize_https(&item.pic)
    } else {
        item.album.cover_url(CoverSize::S300)
    };
    json!({
        "id": item.album.mid,
        "name": item.album.name,
        "artist": artist,
        "creator": artist,
        "cover": cover,
        "track_count": 0,
        "description": item.description,
        "source": "qq",
        "extra": {
            "album_id": item.album.id.to_string(),
            "source": "qq",
        }
    })
}

fn map_singer_search(item: &SingerSearch) -> Value {
    let cover = if !item.pic.is_empty() {
        normalize_https(&item.pic)
    } else {
        item.singer.cover_url(CoverSize::S300)
    };
    json!({
        "id": item.singer.mid,
        "name": item.singer.name,
        "cover": cover,
        "avatar": cover,
        "alias": [],
        "album_count": item.album_num,
        "track_count": item.song_num,
        "source": "qq",
    })
}

fn map_relation_user(item: &RelationUser) -> Value {
    json!({
        "id": if item.enc_uin.trim().is_empty() { item.mid.clone() } else { item.enc_uin.clone() },
        "nickname": item.name,
        "avatar_url": normalize_https(&item.avatar_url),
        "signature": item.desc,
        "follows": 0,
        "followeds": item.fan_num,
        "user_type": 0,
        "playlist_count": 0,
        "source": "qq",
    })
}

fn map_relation_singer(item: &RelationUser) -> Value {
    let id = if !item.mid.trim().is_empty() {
        item.mid.clone()
    } else if !item.enc_uin.trim().is_empty() {
        item.enc_uin.clone()
    } else {
        item.name.clone()
    };
    let cover = if !item.avatar_url.trim().is_empty() {
        normalize_https(&item.avatar_url)
    } else {
        photo_new_cover_url("T001", &id, CoverSize::S300)
    };
    json!({
        "id": id,
        "name": item.name,
        "cover": cover,
        "avatar": cover,
        "alias": [],
        "album_count": 0,
        "track_count": 0,
        "source": "qq",
    })
}

fn map_raw_user(item: &Value) -> Value {
    let id = first_value_string(
        item,
        &[
            "encrypt_uin",
            "encryptUin",
            "euin",
            "uin",
            "id",
            "uid",
            "musicid",
        ],
    );
    json!({
        "id": id,
        "nickname": first_string(item, &["nickname", "nick", "name", "title"]),
        "avatar_url": normalize_https(&first_string(
            item,
            &["avatar_url", "avatarUrl", "avatar", "headurl", "head_url", "pic"]
        )),
        "signature": first_string(item, &["signature", "desc", "description"]),
        "follows": first_i64(item, &["follows", "follow_num"]).unwrap_or(0),
        "followeds": first_i64(item, &["followeds", "fans_num", "fan_num"]).unwrap_or(0),
        "user_type": first_i64(item, &["user_type", "userType"]).unwrap_or(0),
        "playlist_count": first_i64(item, &["playlist_count", "playlistCount"]).unwrap_or(0),
        "source": "qq",
    })
}

fn first_value_string(value: &Value, keys: &[&str]) -> String {
    for key in keys {
        if let Some(item) = value.get(*key) {
            let text = match item {
                Value::String(text) => text.clone(),
                Value::Number(number) => number.to_string(),
                _ => continue,
            };
            if !text.trim().is_empty() {
                return text;
            }
        }
    }
    String::new()
}

fn map_fav_album(item: &UserFavAlbumItem) -> Value {
    let artist = item
        .singers
        .iter()
        .map(|singer| singer.name.as_str())
        .collect::<Vec<_>>()
        .join("/");
    json!({
        "id": item.album.mid,
        "name": item.album.name,
        "cover": item.album.cover_url(CoverSize::S300),
        "track_count": item.songnum,
        "play_count": 0,
        "artist": artist,
        "creator": artist,
        "description": "",
        "source": "qq",
        "extra": {
            "album_id": item.album.id.to_string(),
            "source": "qq",
        }
    })
}

fn map_new_album(item: &qqmusic_api::models::album::NewAlbumItem) -> Value {
    let artist = item
        .singers
        .iter()
        .map(|singer| singer.name.as_str())
        .collect::<Vec<_>>()
        .join("/");
    json!({
        "id": item.album.mid,
        "name": item.album.name,
        "cover": item.album.cover_url(CoverSize::S300),
        "track_count": 0,
        "play_count": 0,
        "artist": artist,
        "creator": artist,
        "description": "",
        "source": "qq",
    })
}

fn map_artist_album(item: &AlbumBrief) -> Value {
    let album_type = {
        let lowered = item.album_type.to_ascii_lowercase();
        if item.album_type.contains("录音室")
            || item.album_type.contains("专辑") && !item.album_type.contains("现场")
        {
            "专辑".to_string()
        } else if lowered == "single" || item.album_type.contains("单曲") {
            "Single".to_string()
        } else if lowered == "ep" || item.album_type.to_ascii_uppercase() == "EP" {
            "EP".to_string()
        } else if item.album_type.is_empty() {
            String::new()
        } else {
            item.album_type.clone()
        }
    };
    json!({
        "id": item.mid,
        "name": item.name,
        "cover": item.cover_url(CoverSize::S300),
        "type": album_type,
        "sub_type": "",
        "size": item.total_num,
        "publish_time": parse_date_ms(&item.time_public),
        "company": "",
        "source": "qq",
    })
}

fn map_similar_singer(item: &SimilarSinger) -> Value {
    let cover = if !item.singer_pic.trim().is_empty() {
        normalize_https(&item.singer_pic)
    } else {
        photo_new_cover_url("T001", &item.mid, CoverSize::S300)
    };
    json!({
        "id": item.mid,
        "name": item.name,
        "cover": cover,
        "avatar": cover,
        "alias": [],
        "album_count": 0,
        "track_count": 0,
        "source": "qq",
    })
}

fn map_private_message(message: &PrivateMessageInfo) -> Value {
    let from = message.from_user.as_ref();
    let (from_id, from_nick, from_avatar) = private_user_fields(from);
    let content = message
        .meta_data
        .as_ref()
        .map(|meta| meta.content.clone())
        .unwrap_or_default();
    json!({
        "id": message.id,
        "from_user_id": from_id,
        "from_nickname": from_nick,
        "from_avatar": normalize_https(&from_avatar),
        "to_user_id": "",
        "content": content,
        "kind": "text",
        "text": content,
        "share_title": "",
        "share_name": "",
        "share_subtitle": "",
        "share_cover": "",
        "target_id": "",
        "time": message.time,
        "type": message.msg_type,
    })
}

fn private_user_fields(user: Option<&PrivateMessageUser>) -> (String, String, String) {
    match user {
        Some(user) => {
            let id = if !user.encrypt_uin.trim().is_empty() {
                user.encrypt_uin.clone()
            } else {
                user.uin.clone()
            };
            (id, user.nick.clone(), user.avatar.clone())
        }
        None => (String::new(), String::new(), String::new()),
    }
}

fn first_string(value: &Value, keys: &[&str]) -> String {
    for key in keys {
        if let Some(item) = value.get(*key) {
            let result = match item {
                Value::String(text) => text.clone(),
                Value::Number(number) => number.to_string(),
                _ => String::new(),
            };
            if !result.is_empty() {
                return result;
            }
        }
    }
    String::new()
}

fn first_i64(value: &Value, keys: &[&str]) -> Option<i64> {
    keys.iter().find_map(|key| {
        value.get(*key).and_then(|item| {
            item.as_i64()
                .or_else(|| item.as_str().and_then(|text| text.parse().ok()))
        })
    })
}

fn normalize_https(value: &str) -> String {
    value
        .strip_prefix("http://")
        .map(|rest| format!("https://{rest}"))
        .unwrap_or_else(|| value.to_string())
}

/// QQ publish dates arrive as `YYYY-MM-DD`; convert to Unix milliseconds
/// so the Flutter album/artist pages can share the NetEase formatter.
fn parse_date_ms(value: &str) -> i64 {
    let text = value.trim();
    if text.is_empty() {
        return 0;
    }
    let parts: Vec<i64> = text
        .split(['-', '/', ' '])
        .take(3)
        .filter_map(|part| part.parse::<i64>().ok())
        .collect();
    if parts.len() < 3 {
        return 0;
    }
    let (mut year, month, day) = (parts[0], parts[1].clamp(1, 12), parts[2].clamp(1, 31));
    if month <= 2 {
        year -= 1;
    }
    let era = if year >= 0 { year } else { year - 399 } / 400;
    let yoe = year - era * 400;
    let doy = (153 * (month + if month > 2 { -3 } else { 9 }) + 2) / 5 + day - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    let days = era * 146097 + doe - 719468;
    days * 86_400_000
}

fn parse_login_type(value: &str) -> Result<QrLoginType, (StatusCode, Json<Value>)> {
    match value.to_ascii_lowercase().as_str() {
        "qq" => Ok(QrLoginType::Qq),
        "wx" | "wechat" => Ok(QrLoginType::Wx),
        "mobile" | "app" => Ok(QrLoginType::Mobile),
        other => Err(api_error(
            StatusCode::BAD_REQUEST,
            format!("unsupported login type: {other}"),
        )),
    }
}

fn save_credential(path: &Path, credential: &Credential) -> Result<(), (StatusCode, Json<Value>)> {
    let text = credential.to_json_string();
    fs::write(path, text).map_err(|error| {
        api_error(
            StatusCode::INTERNAL_SERVER_ERROR,
            format!("failed to save credential: {error}"),
        )
    })?;
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        let _ = fs::set_permissions(path, fs::Permissions::from_mode(0o600));
    }
    Ok(())
}

fn now_millis() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|duration| duration.as_millis() as i64)
        .unwrap_or(0)
}

fn api_error(status: StatusCode, message: impl Into<String>) -> (StatusCode, Json<Value>) {
    (
        status,
        Json(json!({
            "code": status.as_u16(),
            "msg": message.into(),
        })),
    )
}

fn upstream_error(error: qqmusic_api::Error) -> (StatusCode, Json<Value>) {
    api_error(
        StatusCode::BAD_GATEWAY,
        format!("QQ upstream error: {error}"),
    )
}

async fn authorize(
    State(state): State<SharedState>,
    request: axum::extract::Request,
    next: Next,
) -> Response {
    if !state.token.is_empty() {
        let provided = request
            .headers()
            .get(AUTHORIZATION)
            .and_then(|value| value.to_str().ok())
            .and_then(|value| value.strip_prefix("Bearer "))
            .unwrap_or("");
        let matches = bool::from(provided.as_bytes().ct_eq(state.token.as_bytes()));
        if !matches {
            return (
                StatusCode::UNAUTHORIZED,
                Json(json!({"code": 401, "msg": "unauthorized"})),
            )
                .into_response();
        }
    }
    next.run(request).await
}

async fn log_request(request: axum::extract::Request, next: Next) -> Response {
    let method = request.method().clone();
    let path = request.uri().path().to_string();
    let started = Instant::now();
    let response = next.run(request).await;
    tracing::info!(
        "{} {} -> {} ({:.1?})",
        method,
        path,
        response.status().as_u16(),
        started.elapsed()
    );
    response
}

fn spawn_parent_watchdog() {
    let Ok(raw) = env::var("LAETIBEAT_MUSICAPI_PARENT_PID") else {
        return;
    };
    let Ok(parent_pid) = raw.trim().parse::<u32>() else {
        return;
    };
    tokio::spawn(async move {
        loop {
            tokio::time::sleep(Duration::from_secs(3)).await;
            if current_ppid() != Some(parent_pid) {
                tracing::warn!("parent process disappeared, exiting");
                std::process::exit(0);
            }
        }
    });
}

fn current_ppid() -> Option<u32> {
    let stat = fs::read_to_string("/proc/self/stat").ok()?;
    let rest = stat.rsplit_once(')')?.1;
    rest.split_whitespace().nth(1)?.parse().ok()
}

async fn shutdown_signal() {
    #[cfg(unix)]
    {
        let mut terminate =
            tokio::signal::unix::signal(tokio::signal::unix::SignalKind::terminate())
                .expect("install SIGTERM handler");
        tokio::select! {
            _ = tokio::signal::ctrl_c() => {}
            _ = terminate.recv() => {}
        }
    }
    #[cfg(not(unix))]
    {
        let _ = tokio::signal::ctrl_c().await;
    }
}

fn env_first(names: &[&str]) -> Option<String> {
    names.iter().find_map(|name| {
        env::var(name)
            .ok()
            .map(|value| value.trim().to_string())
            .filter(|value| !value.is_empty())
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn image_urls_are_limited_to_qq_hosts() {
        assert!(is_allowed_image_url(
            "https://y.gtimg.cn/music/photo_new/T002R300x300M000abc.jpg"
        ));
        assert!(is_allowed_image_url(
            "https://music-file.y.qq.com/songlist/u/a/b.jpg"
        ));
        assert!(is_allowed_image_url("https://q.qlogo.cn/headimg_dl"));
        assert!(!is_allowed_image_url("http://y.gtimg.cn/a.jpg"));
        assert!(!is_allowed_image_url("https://example.com/a.jpg"));
        assert!(!is_allowed_image_url("https://gtimg.cn.evil.com/a.jpg"));
    }

    #[test]
    fn parses_qq_release_dates_to_millis() {
        assert_eq!(parse_date_ms("1970-01-01"), 0);
        assert_eq!(parse_date_ms("2003-07-31"), 1059609600000);
        assert_eq!(parse_date_ms("2008-10-15"), 1224028800000);
        assert_eq!(parse_date_ms(""), 0);
        assert_eq!(parse_date_ms("bad"), 0);
    }

    #[test]
    fn maps_feed_cards_with_nested_playlist_fields() {
        let card = json!({
            "id": 8055753904i64,
            "type": 500,
            "subtype": 0,
            "title": "KTV 热歌",
            "subtitle": "热门歌单",
            "cover": "http://music-file.y.qq.com/songlist/a.jpg",
            "listennum": 100,
            "songnum": 20,
            "creator": {"nick": "张三"},
        });
        let mapped = map_feed_card(&card, "推荐").expect("card maps");
        assert_eq!(mapped["kind"], "list");
        assert_eq!(mapped["id"], "8055753904");
        assert_eq!(mapped["title"], "KTV 热歌");
        assert_eq!(
            mapped["cover"],
            "https://music-file.y.qq.com/songlist/a.jpg"
        );
        assert_eq!(mapped["source"], "qq");
        assert_eq!(mapped["track_count"], 20);
    }

    #[test]
    fn maps_daily30_card() {
        let card = json!({
            "type": 500,
            "subtype": 510,
            "id": "0",
            "title": "每日30首",
            "cover": "https://y.gtimg.cn/music/photo_new/T002R300x300M000abc.jpg",
        });
        assert!(is_daily30_card(&card));
        let mapped = map_daily_card(&card);
        assert_eq!(mapped["kind"], "daily");
        assert_eq!(mapped["id"], "daily30");
        assert_eq!(mapped["title"], "每日30首");
        assert_eq!(mapped["source"], "qq");
    }

    #[test]
    fn renders_shelf_title_from_template() {
        let shelf = RecommendShelf {
            id: 207,
            title_template: "打破舒适圈惊喜不断".to_string(),
            title_content: "某首歌".to_string(),
            ..RecommendShelf::default()
        };
        assert_eq!(shelf_title(&shelf), "打破舒适圈惊喜不断");
        let greeting = RecommendShelf {
            id: 207,
            title_template: "{String}".to_string(),
            title_content: "大家都在听".to_string(),
            ..RecommendShelf::default()
        };
        assert_eq!(shelf_title(&greeting), "大家都在听");
    }

    #[test]
    fn filters_unsupported_feed_cards() {
        let song_card = json!({
            "type": 200,
            "id": "14988",
            "title": "春泥",
            "subtitle": "庾澄庆",
        });
        assert!(map_feed_card(&song_card, "新歌").is_none());
        let shortcut_card = json!({
            "type": 500,
            "subtype": 510,
            "id": "0",
            "title": "每日30首",
        });
        assert!(map_feed_card(&shortcut_card, "推荐").is_none());
        let game_card = json!({
            "type": 900,
            "id": "100017",
            "title": "在听",
        });
        assert!(map_feed_card(&game_card, "推荐").is_none());
    }

    #[test]
    fn only_cache_get_read_endpoints() {
        assert!(should_cache_request(
            &Method::GET,
            "/api/v1/home/feed",
            None
        ));
        assert!(should_cache_request(
            &Method::GET,
            "/api/v1/playlist/detail",
            Some("id=123456")
        ));
        assert!(should_cache_request(
            &Method::GET,
            "/api/v1/music/lyric",
            None
        ));
        assert!(!should_cache_request(
            &Method::POST,
            "/api/v1/playlist/detail",
            Some("id=123456")
        ));
    }

    #[test]
    fn never_caches_mutable_or_binary_endpoints() {
        for path in [
            "/api/v1/image",
            "/api/v1/music/url",
            "/api/v1/user/profile",
            "/api/v1/user/liked/songs",
            "/api/v1/playlist/user",
            "/api/v1/playlist/status",
            "/api/v1/playlist/meta",
            "/api/v1/artist/sublist",
            "/api/v1/artist/follow/count",
            "/api/v1/artist/similar",
            "/api/v1/album/sublist",
            "/api/v1/album/meta",
            "/api/v1/album/status",
            "/api/v1/msg/private/history",
            "/api/v1/login/qr",
            "/api/v1/system/qr_login/netease",
        ] {
            assert!(
                !should_cache_request(&Method::GET, path, None),
                "{path} should bypass the response cache"
            );
        }
        assert!(!should_cache_request(
            &Method::GET,
            "/api/v1/playlist/detail",
            Some("id=liked&limit=50")
        ));
        assert!(should_cache_request(
            &Method::GET,
            "/api/v1/playlist/detail",
            Some("id=123&limit=50")
        ));
    }

    #[test]
    fn parses_qq_artist_wiki_markup_into_plain_sections() {
        let wiki = r#"<info><id>4558</id><desc><![CDATA[第一段。<br/>第二段 &amp; 更多]]></desc><basic><item><key><![CDATA[外文名]]></key><value><![CDATA[Jay Chou]]></value></item><item><key><![CDATA[别名]]></key><value><![CDATA[周董]]></value></item></basic><other><item><key><![CDATA[从艺历程]]></key><value><![CDATA[  2000年
  2001年  ]]></value></item><item><key><![CDATA[荣誉记录]]></key><value><![CDATA[<b>奖项</b>&nbsp;记录]]></value></item></other></info>"#;

        let (desc, sections) = parse_qq_artist_wiki(wiki);

        assert_eq!(desc, "第一段。\n第二段 & 更多");
        assert_eq!(sections.len(), 3);
        assert_eq!(sections[0].0, "基本信息");
        assert_eq!(sections[0].1, "外文名：Jay Chou\n别名：周董");
        assert_eq!(
            sections[1],
            ("从艺历程".to_string(), "2000年\n2001年".to_string())
        );
        assert_eq!(
            sections[2],
            ("荣誉记录".to_string(), "奖项 记录".to_string())
        );
    }

    #[test]
    fn strips_arbitrary_markup_and_keeps_plain_text() {
        assert_eq!(
            clean_qq_markup_text("<div>甲&amp;乙</div><p>丙<br>丁</p>"),
            "甲&乙\n丙\n丁"
        );
        assert_eq!(
            parse_qq_artist_wiki("普通简介，不含标签。"),
            ("普通简介，不含标签。".to_string(), Vec::new())
        );
        assert_eq!(
            qq_artist_brief_text(
                "",
                r#"<info><id>1</id><desc><![CDATA[百科简介]]></desc></info>"#
            ),
            "百科简介"
        );
    }
}
