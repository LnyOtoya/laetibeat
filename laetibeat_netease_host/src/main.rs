use std::env;
use std::fs;
use std::io::Write;
use std::net::SocketAddr;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use axum::body::Body;
use axum::extract::{DefaultBodyLimit, Path as AxumPath, Query, State};
use axum::http::{header::AUTHORIZATION, Method, StatusCode};
use axum::middleware::{self, Next};
use axum::response::{IntoResponse, Response};
use axum::routing::{delete, get, post};
use axum::{Json, Router};
use base64::engine::general_purpose::URL_SAFE_NO_PAD as B64;
use base64::Engine;
use md5::{Digest, Md5};
use ncm_api_rs::{
    create_client, ApiClient, ApiResponse, CryptoType, NcmError, Query as NcmQuery, RequestOption,
};
use serde::Deserialize;
use serde_json::{json, Value};
use subtle::ConstantTimeEq;
use tokio::net::TcpListener;
use tokio::sync::Mutex;

const LISTEN_PREFIX: &str = "LAETIBEAT_MUSICAPI_LISTEN=";
const DEFAULT_ADDR: &str = "127.0.0.1:0";
const DEFAULT_DATA_DIR: &str = ".laetibeat-netease";

struct HostState {
    client: Mutex<ApiClient>,
    image_client: reqwest::Client,
    cache_dir: PathBuf,
    token: String,
    cookie_path: PathBuf,
    logged_in: AtomicBool,
}

type SharedState = Arc<HostState>;
type ApiResult = Result<Json<Value>, (StatusCode, Json<Value>)>;

#[tokio::main]
async fn main() {
    tracing_subscriber::fmt()
        .with_env_filter(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| "laetibeat_netease_host=info".into()),
        )
        .with_writer(std::io::stderr)
        .init();

    if let Err(error) = run().await {
        eprintln!("laetibeat netease host: {error}");
        std::process::exit(1);
    }
}

async fn run() -> Result<(), Box<dyn std::error::Error>> {
    let data_dir = PathBuf::from(
        env_first(&["LAETIBEAT_NETEASE_DATA_DIR", "LAETIBEAT_MUSICAPI_DATA_DIR"])
            .unwrap_or_else(|| DEFAULT_DATA_DIR.to_string()),
    );
    fs::create_dir_all(&data_dir)?;
    let cache_dir = data_dir.join("cache");
    fs::create_dir_all(&cache_dir)?;
    let cookie_path = data_dir.join("cookies.json");

    let cookie = fs::read_to_string(&cookie_path)
        .ok()
        .map(|value| value.trim().to_string())
        .filter(|value| !value.is_empty());
    let logged_in = cookie.is_some();
    let client = create_client(cookie);

    let token =
        env_first(&["LAETIBEAT_NETEASE_TOKEN", "LAETIBEAT_MUSICAPI_TOKEN"]).unwrap_or_default();
    let addr: SocketAddr = env_first(&["LAETIBEAT_NETEASE_ADDR", "LAETIBEAT_MUSICAPI_ADDR"])
        .unwrap_or_else(|| DEFAULT_ADDR.to_string())
        .parse()?;
    if token.is_empty() && !addr.ip().is_loopback() {
        return Err("refusing to listen on a non-loopback address without a token".into());
    }

    let image_client = reqwest::Client::builder()
        .user_agent(
            "Mozilla/5.0 (Linux; Android 16) AppleWebKit/537.36 \
             (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36",
        )
        .timeout(Duration::from_secs(20))
        .build()?;

    let state = Arc::new(HostState {
        client: Mutex::new(client),
        image_client,
        cache_dir,
        token,
        cookie_path,
        logged_in: AtomicBool::new(logged_in),
    });

    let app = Router::new()
        .route("/laetibeat/health", get(health))
        .route("/api/v1/image", get(image_proxy))
        .route("/api/v1/music/search", get(search))
        .route("/api/v1/music/url", get(song_url))
        .route("/api/v1/music/lyric", get(lyric))
        .route("/api/v1/song/wiki", get(song_wiki))
        .route("/api/v1/song/wiki/info", get(song_wiki))
        .route("/api/v1/style/list", get(style_list))
        .route("/api/v1/style/detail", get(style_detail))
        .route("/api/v1/style/songs", get(style_songs))
        .route("/api/v1/album/newest", get(album_newest))
        .route("/api/v1/album/new", get(album_new))
        .route("/api/v1/sheet/list", get(sheet_list))
        .route("/api/v1/sheet/preview", get(sheet_preview))
        .route("/api/v1/login/qr", get(qr_create))
        .route("/api/v1/login/qr/status", get(qr_status))
        .route("/api/v1/music/qualities", get(qualities))
        .route("/api/v1/system/qr_login/{source}", post(qr_create_compat))
        .route("/api/v1/system/qr_login/{source}", get(qr_status_compat))
        .route("/laetibeat/system/platforms", get(platforms))
        .route("/laetibeat/system/platforms/{source}", delete(logout))
        .route("/laetibeat/cache/clear", post(clear_cache))
        .route("/api/v1/home/feed", get(home_feed))
        .route("/api/v1/recommend/daily/songs", get(daily_songs))
        .route("/api/v1/recommend/daily/playlists", get(daily_playlists))
        .route("/api/v1/personal/fm", get(personal_fm))
        .route("/api/v1/recommend/intelligence", get(intelligence))
        .route("/api/v1/music/similar", get(similar_songs))
        .route("/api/v1/playlist/detail", get(playlist_detail))
        .route("/api/v1/playlist/meta", get(playlist_meta))
        .route("/api/v1/album/detail", get(album_detail))
        .route("/api/v1/album/meta", get(album_meta))
        .route("/api/v1/album/sublist", get(album_sublist))
        .route("/api/v1/album/status", get(album_favorite_status))
        .route("/api/v1/album/subscribe", post(set_album_favorite))
        .route("/api/v1/user/profile", get(user_profile))
        .route("/api/v1/user/liked/songs", get(liked_song_ids))
        .route("/api/v1/user/like", post(set_song_liked))
        .route("/api/v1/artist/sublist", get(artist_sublist))
        .route("/api/v1/artist/follow", post(set_artist_follow))
        .route("/api/v1/artist/detail", get(artist_detail))
        .route("/api/v1/artist/follow/count", get(artist_follow_count))
        .route("/api/v1/artist/top/songs", get(artist_top_songs))
        .route("/api/v1/artist/songs", get(artist_songs))
        .route("/api/v1/artist/albums", get(artist_albums))
        .route("/api/v1/artist/desc", get(artist_desc))
        .route("/api/v1/artist/similar", get(similar_artists))
        .route("/api/v1/user/follows", get(user_follows))
        .route("/api/v1/user/followers", get(user_followers))
        .route("/api/v1/user/level", get(user_level_info))
        .route("/api/v1/user/listen/total", get(listen_total))
        .route("/api/v1/user/listen/realtime", get(listen_realtime))
        .route("/api/v1/user/listen/report", get(listen_report))
        .route("/api/v1/user/listen/year", get(listen_year))
        .route("/api/v1/user/listen/today/songs", get(listen_today_songs))
        .route("/api/v1/user/annual/report", get(annual_report))
        .route("/api/v1/user/follow", post(set_user_follow))
        .route("/api/v1/user/detail", get(user_detail_public))
        .route("/api/v1/user/playlists", get(user_profile_playlists))
        .route("/api/v1/user/artist", get(user_artist))
        .route("/api/v1/msg/private/history", get(private_message_history))
        .route("/api/v1/msg/private/send", post(send_private_message))
        .route("/api/v1/msg/private/share", post(share_private_message))
        .route("/api/v1/user/recent/songs", get(recent_songs))
        .route("/api/v1/user/recent/playlists", get(recent_playlists))
        .route("/api/v1/user/recent/albums", get(recent_albums))
        .route("/api/v1/user/recent/artists", get(recent_artists))
        .route("/api/v1/user/scrobble", post(user_scrobble))
        .route("/api/v1/playlist/user", get(user_playlists))
        .route("/api/v1/playlist/status", get(playlist_favorite_status))
        .route("/api/v1/playlist/subscribe", post(set_playlist_favorite))
        .route("/api/v1/playlist/create", post(create_playlist))
        .route("/api/v1/playlist/update", post(update_playlist))
        .route("/api/v1/playlist/delete", post(delete_playlist))
        .route("/api/v1/playlist/tracks", post(set_playlist_tracks))
        .route("/api/v1/playlist/radar", get(radar_playlists))
        .route("/api/v1/playlist/recommend", get(recommend_playlists))
        .route("/api/v1/ranking/toplists", get(top_lists))
        .route("/api/v1/ranking/toplist", get(top_list_songs))
        .route("/api/v1/ranking/hot", get(hot_songs))
        .layer(DefaultBodyLimit::max(4 * 1024 * 1024))
        .layer(middleware::from_fn(log_request))
        .layer(middleware::from_fn_with_state(
            Arc::clone(&state),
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
    tracing::info!("NetEase host listening on http://{actual}");

    spawn_parent_watchdog();
    axum::serve(listener, app)
        .with_graceful_shutdown(shutdown_signal())
        .await?;
    Ok(())
}

async fn health(State(state): State<SharedState>) -> ApiResult {
    Ok(Json(json!({
        "status": "ok",
        "source": "netease",
        "logged_in": state.logged_in.load(Ordering::Relaxed),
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
    host == "music.126.net" || host.ends_with(".music.126.net")
}

/// NetEase image CDN rejects Dart's default HTTP client for some objects.
/// Proxy covers through reqwest with a browser UA and the music.163.com referer.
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
        .header(axum::http::header::REFERER, "https://music.163.com/")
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

fn clear_cache_dir(path: &Path) {
    if path.exists() {
        let _ = fs::remove_dir_all(path);
    }
    let _ = fs::create_dir_all(path);
}

async fn clear_cache(State(state): State<SharedState>) -> ApiResult {
    clear_cache_dir(&state.cache_dir);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": null,
    })))
}

fn should_cache_request(method: &Method, path: &str) -> bool {
    method == Method::GET
        && path.starts_with("/api/v1/")
        && path != "/api/v1/image"
        && path != "/api/v1/music/url"
        && !path.starts_with("/api/v1/user/")
        && path != "/api/v1/playlist/user"
        && path != "/api/v1/playlist/status"
        && path != "/api/v1/artist/sublist"
        && path != "/api/v1/artist/follow/count"
        && path != "/api/v1/artist/similar"
        && path != "/api/v1/msg/private/history"
        && path != "/api/v1/album/sublist"
        && path != "/api/v1/album/meta"
        && path != "/api/v1/playlist/meta"
        && path != "/api/v1/album/status"
        && path != "/api/v1/song/wiki"
        && path != "/api/v1/song/wiki/info"
        && !path.starts_with("/api/v1/style/")
        && !path.starts_with("/api/v1/sheet/")
        && !path.starts_with("/api/v1/login/")
        && !path.starts_with("/api/v1/system/")
}

/// Cache GET API responses on disk so page switches and app restarts
/// can render the last payload without touching upstream.
/// Manual refresh clears the cache before invalidating Flutter providers.
async fn cache_response(
    State(state): State<SharedState>,
    request: axum::extract::Request,
    next: Next,
) -> Response {
    if !should_cache_request(request.method(), request.uri().path()) {
        return next.run(request).await;
    }
    let key = format!(
        "{}?{}",
        request.uri().path(),
        request.uri().query().unwrap_or("")
    );
    let cache_path = state
        .cache_dir
        .join(format!("{}.json", B64.encode(Md5::digest(key.as_bytes()))));
    if let Ok(bytes) = fs::read(&cache_path) {
        match serde_json::from_slice::<Value>(&bytes) {
            Ok(value) => return (StatusCode::OK, Json(value)).into_response(),
            Err(_) => {
                let _ = fs::remove_file(&cache_path);
            }
        }
    }

    let response = next.run(request).await;
    if !response.status().is_success() {
        return response;
    }
    let (parts, body) = response.into_parts();
    match axum::body::to_bytes(body, 16 * 1024 * 1024).await {
        Ok(bytes) => {
            if serde_json::from_slice::<Value>(&bytes).is_ok() {
                let _ = fs::write(&cache_path, &bytes);
            }
            Response::from_parts(parts, Body::from(bytes))
        }
        Err(error) => (
            StatusCode::INTERNAL_SERVER_ERROR,
            Json(json!({
                "code": 500,
                "msg": format!("response body read failed: {error}"),
            })),
        )
            .into_response(),
    }
}

#[derive(Debug, Deserialize)]
struct SearchParams {
    q: String,
    #[serde(rename = "type")]
    kind: Option<String>,
    limit: Option<i64>,
    offset: Option<i64>,
}

async fn search(State(state): State<SharedState>, Query(params): Query<SearchParams>) -> ApiResult {
    let search_type = match params.kind.as_deref().unwrap_or("song") {
        "song" => "1",
        "playlist" => "1000",
        "album" => "10",
        "artist" => "100",
        "user" => "1002",
        other => {
            return Err(api_error(
                StatusCode::BAD_REQUEST,
                format!("unsupported type: {other}"),
            ))
        }
    };
    let query = NcmQuery::new()
        .param("keywords", &params.q)
        .param("type", search_type)
        .param(
            "limit",
            &params.limit.unwrap_or(10).clamp(1, 50).to_string(),
        )
        .param("offset", &params.offset.unwrap_or(0).max(0).to_string());

    let client = state.client.lock().await;
    let response = client.cloudsearch(&query).await.map_err(ncm_error)?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": map_search_body(&response.body),
    })))
}

#[derive(Debug, Deserialize)]
struct UrlParams {
    id: String,
    quality: Option<String>,
}

fn has_free_trial_info(item: &Value) -> bool {
    item.get("freeTrialInfo")
        .is_some_and(|info| !info.is_null())
}

async fn song_url(State(state): State<SharedState>, Query(params): Query<UrlParams>) -> ApiResult {
    let requested = params.quality.as_deref().unwrap_or("standard");
    let level = match requested {
        "auto" => "standard",
        "high" => "exhigh",
        "standard" => "standard",
        "lossless" => "lossless",
        "hires" | "master" => "hires",
        other => other,
    };
    let client = state.client.lock().await;
    // v1 使用较新的接口；部分曲目/匿名状态下会拒绝，回退到旧 br 接口。
    let (response, used_quality) = match client
        .song_url_v1(
            &NcmQuery::new()
                .param("id", &params.id)
                .param("level", level),
        )
        .await
    {
        Ok(response) => (response, level),
        Err(v1_error) => {
            let legacy = client
                .song_url(
                    &NcmQuery::new()
                        .param("id", &params.id)
                        .param("br", "999000"),
                )
                .await;
            match legacy {
                Ok(response) => (response, "auto"),
                Err(_) => return Err(ncm_error(v1_error)),
            }
        }
    };
    let item = response
        .body
        .get("data")
        .and_then(Value::as_array)
        .and_then(|items| items.first())
        .ok_or_else(|| api_error(StatusCode::NOT_FOUND, "empty song URL response"))?;
    let url = item.get("url").and_then(Value::as_str).unwrap_or("");
    if url.is_empty() {
        return Err(api_error(
            StatusCode::NOT_FOUND,
            "no playable URL (VIP, copyright or unavailable)",
        ));
    }
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "url": url,
            "quality": used_quality,
            "br": item.get("br").cloned().unwrap_or(Value::Null),
            "size": item.get("size").cloned().unwrap_or(Value::Null),
            "ext": item.get("type").and_then(Value::as_str).unwrap_or(""),
            "is_preview": has_free_trial_info(item),
            "source": "netease",
        }
    })))
}

#[derive(Debug, Deserialize)]
struct LyricParams {
    id: String,
}

async fn lyric(State(state): State<SharedState>, Query(params): Query<LyricParams>) -> ApiResult {
    let query = NcmQuery::new().param("id", &params.id);
    let client = state.client.lock().await;
    let response = client.lyric(&query).await.map_err(ncm_error)?;
    let lyric = response
        .body
        .pointer("/lrc/lyric")
        .and_then(Value::as_str)
        .unwrap_or("");
    let trans = response
        .body
        .pointer("/tlyric/lyric")
        .and_then(Value::as_str)
        .unwrap_or("");
    let roma = response
        .body
        .pointer("/romalrc/lyric")
        .and_then(Value::as_str)
        .unwrap_or("");
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "lyric": lyric,
            "trans": trans,
            "roma": roma,
            "source": "netease",
        }
    })))
}

async fn qr_create(State(state): State<SharedState>) -> ApiResult {
    let (key, qrurl, qrimg) = create_qr_data(&state).await?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "key": key,
            "qrurl": qrurl,
            "qrimg": qrimg,
            "source": "netease",
        }
    })))
}

async fn create_qr_data(
    state: &SharedState,
) -> Result<(String, String, String), (StatusCode, Json<Value>)> {
    let client = state.client.lock().await;
    let key_response = client
        .login_qr_key(&NcmQuery::new())
        .await
        .map_err(ncm_error)?;
    let key = extract_str(&key_response.body, &["/data/unikey", "/unikey"])
        .ok_or_else(|| api_error(StatusCode::BAD_GATEWAY, "missing QR key"))?;
    let create_response = client
        .login_qr_create(&NcmQuery::new().param("key", &key).param("qrimg", "true"))
        .await
        .map_err(ncm_error)?;
    let qrurl = extract_str(&create_response.body, &["/data/qrurl", "/qrurl"])
        .unwrap_or_else(|| format!("https://music.163.com/login?codekey={key}"));
    let qrimg = extract_str(&create_response.body, &["/data/qrimg", "/qrimg"]).unwrap_or_default();
    Ok((key, qrurl, qrimg))
}

async fn qr_create_compat(
    State(state): State<SharedState>,
    AxumPath(_source): AxumPath<String>,
) -> ApiResult {
    let (key, qrurl, qrimg) = create_qr_data(&state).await?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "source": "netease",
            "key": key,
            "url": qrurl,
            "image_url": qrimg,
            "expires_at": null,
        }
    })))
}

#[derive(Debug, Deserialize)]
struct QrStatusParams {
    key: String,
}

async fn qr_status(
    State(state): State<SharedState>,
    Query(params): Query<QrStatusParams>,
) -> ApiResult {
    let (status, message, saved) = check_qr_data(&state, &params.key).await?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "status": status,
            "message": message,
            "cookie_saved": saved,
            "source": "netease",
        }
    })))
}

async fn qr_status_compat(
    State(state): State<SharedState>,
    AxumPath(_source): AxumPath<String>,
    Query(params): Query<QrStatusParams>,
) -> ApiResult {
    let (status, message, saved) = check_qr_data(&state, &params.key).await?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "source": "netease",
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
    key: &str,
) -> Result<(String, String, bool), (StatusCode, Json<Value>)> {
    let query = NcmQuery::new().param("key", key);
    let mut client = state.client.lock().await;
    let response = client.login_qr_check(&query).await.map_err(ncm_error)?;
    let code = response
        .body
        .get("code")
        .and_then(Value::as_i64)
        .unwrap_or(0);
    let (status, message, saved): (&str, String, bool) = match code {
        800 => ("expired", "二维码已过期".to_string(), false),
        801 => ("waiting", "等待扫码".to_string(), false),
        802 => ("scanned", "已扫码，请在手机上确认".to_string(), false),
        803 => {
            let cookie = extract_cookie(&response);
            if let Some(cookie) = cookie {
                save_cookie(&state.cookie_path, &cookie)?;
                client.set_cookie(cookie);
                state.logged_in.store(true, Ordering::Relaxed);
                clear_cache_dir(&state.cache_dir);
                ("success", "登录成功".to_string(), true)
            } else {
                ("success", "登录成功，但未收到 Cookie".to_string(), false)
            }
        }
        other => ("failed", format!("登录状态异常: {other}"), false),
    };
    Ok((status.to_string(), message, saved))
}

async fn platforms(State(state): State<SharedState>) -> ApiResult {
    Ok(Json(json!([
        {
            "source": "netease",
            "has_cookie": state.logged_in.load(Ordering::Relaxed),
        }
    ])))
}

async fn logout(State(state): State<SharedState>, AxumPath(source): AxumPath<String>) -> ApiResult {
    if source != "netease" {
        return Err(api_error(StatusCode::NOT_FOUND, "unknown NetEase source"));
    }
    if state.cookie_path.exists() {
        fs::remove_file(&state.cookie_path).map_err(|error| {
            api_error(
                StatusCode::INTERNAL_SERVER_ERROR,
                format!("failed to remove cookies: {error}"),
            )
        })?;
    }
    let mut client = state.client.lock().await;
    *client = create_client(None);
    state.logged_in.store(false, Ordering::Relaxed);
    clear_cache_dir(&state.cache_dir);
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
                { "value": "lossless", "label": "无损", "format": "flac", "bitrate": 900000, "vip": true },
                { "value": "hires", "label": "Hi-Res", "format": "flac", "bitrate": 1500000, "vip": true }
            ]
        }
    })))
}

#[derive(Debug, Deserialize)]
struct DailyParams {
    refresh: Option<String>,
}

async fn daily_songs(
    State(state): State<SharedState>,
    Query(params): Query<DailyParams>,
) -> ApiResult {
    let refresh = matches!(
        params.refresh.as_deref(),
        Some("1" | "true" | "True" | "yes")
    );
    let data = if refresh {
        json!({"afresh": true})
    } else {
        json!({})
    };
    let client = state.client.lock().await;
    let response = client
        .request(
            "/api/v3/discovery/recommend/songs",
            data,
            RequestOption {
                crypto: CryptoType::Weapi,
                ..Default::default()
            },
        )
        .await
        .map_err(ncm_error)?;
    let songs = songs_at(&response.body, &["/data/dailySongs", "/dailySongs"]);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "refreshed": refresh,
            "songs": songs.into_iter().map(|item| map_ne_song(&item)).collect::<Vec<_>>(),
        }
    })))
}

async fn daily_playlists(State(state): State<SharedState>) -> ApiResult {
    let client = state.client.lock().await;
    let response = client
        .recommend_resource(&NcmQuery::new())
        .await
        .map_err(ncm_error)?;
    let playlists = array_at(&response.body, "/recommend");
    let playlists = if playlists.is_empty() {
        array_at(&response.body, "/data/recommend")
    } else {
        playlists
    };
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "playlists": playlists.into_iter().map(|item| map_ne_playlist(&item)).collect::<Vec<_>>(),
        }
    })))
}

#[derive(Debug, Deserialize)]
struct FmParams {
    mode: Option<String>,
    submode: Option<String>,
    limit: Option<i64>,
}

async fn personal_fm(
    State(state): State<SharedState>,
    Query(params): Query<FmParams>,
) -> ApiResult {
    let limit = params.limit.unwrap_or(10).clamp(1, 30);
    let limit_text = limit.to_string();
    let client = state.client.lock().await;

    // 私人 FM 单批通常只返回 3 首，且 limit 参数不保证生效。
    // 这里连续拉取多批并按歌曲 id 去重，直到满足目标数量或没有新歌。
    let mut songs = Vec::new();
    let mut seen = std::collections::HashSet::new();
    for _ in 0..10 {
        if songs.len() >= limit as usize {
            break;
        }
        let response = if let Some(mode) = params.mode.as_deref() {
            client
                .personal_fm_mode(
                    &NcmQuery::new()
                        .param("mode", mode)
                        .param("submode", params.submode.as_deref().unwrap_or(""))
                        .param("limit", &limit_text),
                )
                .await
                .map_err(ncm_error)?
        } else {
            client
                .personal_fm(&NcmQuery::new().param("limit", &limit_text))
                .await
                .map_err(ncm_error)?
        };
        let batch = songs_at(&response.body, &["/data", "/songs", "/data/songs"]);
        if batch.is_empty() {
            break;
        }
        let before = songs.len();
        for item in batch {
            let id = first_string(&item, &["id"]);
            if !id.is_empty() && !seen.insert(id) {
                continue;
            }
            songs.push(item);
            if songs.len() >= limit as usize {
                break;
            }
        }
        if songs.len() == before {
            break;
        }
    }

    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "songs": songs.into_iter().take(limit as usize).map(|item| map_ne_song(&item)).collect::<Vec<_>>() }
    })))
}

#[derive(Debug, Deserialize)]
struct IntelligenceParams {
    id: Option<String>,
    pid: Option<String>,
    sid: Option<String>,
    count: Option<i64>,
}

async fn intelligence(
    State(state): State<SharedState>,
    Query(params): Query<IntelligenceParams>,
) -> ApiResult {
    let id = params.id.as_deref().unwrap_or("0");
    let count = params.count.unwrap_or(10).clamp(1, 50).to_string();
    let client = state.client.lock().await;
    let response = client
        .playmode_intelligence_list(
            &NcmQuery::new()
                .param("id", id)
                .param("pid", params.pid.as_deref().unwrap_or("0"))
                .param("sid", params.sid.as_deref().unwrap_or(id))
                .param("count", &count),
        )
        .await
        .map_err(ncm_error)?;
    let songs = songs_at(
        &response.body,
        &["/data", "/data/songs", "/data/songList", "/songs"],
    );
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "songs": songs.into_iter().map(|item| map_ne_intelligence_song(&item)).collect::<Vec<_>>() }
    })))
}

#[derive(Debug, Deserialize)]
struct SimilarParams {
    id: String,
    limit: Option<i64>,
    offset: Option<i64>,
}

async fn similar_songs(
    State(state): State<SharedState>,
    Query(params): Query<SimilarParams>,
) -> ApiResult {
    let limit = params.limit.unwrap_or(30).clamp(1, 100);
    let offset = params.offset.unwrap_or(0).max(0);
    let limit_text = limit.to_string();
    let offset_text = offset.to_string();
    let client = state.client.lock().await;
    let response = client
        .simi_song(
            &NcmQuery::new()
                .param("id", &params.id)
                .param("limit", &limit_text)
                .param("offset", &offset_text),
        )
        .await
        .map_err(ncm_error)?;
    let songs = songs_at(&response.body, &["/songs", "/data/songs", "/data"]);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "songs": songs.into_iter().map(|item| map_ne_song(&item)).collect::<Vec<_>>() }
    })))
}

fn first_array_at(value: &Value, paths: &[&str]) -> Vec<Value> {
    for path in paths {
        let found = value.pointer(path).and_then(Value::as_array);
        if let Some(items) = found {
            if !items.is_empty() {
                return items.clone();
            }
        }
    }
    Vec::new()
}

fn online_albums_from_body(body: &Value) -> Vec<Value> {
    for path in ["/albums", "/data/albums", "/data/newAlbums", "/newAlbums"] {
        let items = array_at(body, path);
        if !items.is_empty() {
            return items;
        }
    }
    Vec::new()
}

fn songs_at(body: &Value, paths: &[&str]) -> Vec<Value> {
    for path in paths {
        let songs = array_at(body, path);
        if !songs.is_empty() {
            return songs;
        }
    }
    Vec::new()
}

#[derive(Debug, Deserialize)]
struct HomeFeedParams {
    refresh: Option<String>,
    cursor: Option<String>,
}

async fn home_feed(
    State(state): State<SharedState>,
    Query(params): Query<HomeFeedParams>,
) -> ApiResult {
    let refresh = matches!(
        params.refresh.as_deref(),
        Some("1" | "true" | "True" | "yes")
    );
    let cursor = params.cursor.unwrap_or_default();
    let query = NcmQuery::new()
        .param("refresh", if refresh { "true" } else { "false" })
        .param("cursor", &cursor);
    let client = state.client.lock().await;
    // 首页 feed 只返回真实登录账号的个性化内容，不使用游客/匿名 feed。
    require_login(&client).await?;
    let response = client
        .homepage_block_page(&query)
        .await
        .map_err(ncm_error)?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": map_home_feed(&response.body),
    })))
}

fn map_home_feed(body: &Value) -> Value {
    let data = body.get("data").unwrap_or(body);
    let cursor = data.get("cursor").and_then(|value| {
        if value.is_null() {
            None
        } else {
            let text = value_string(value);
            if text.is_empty() {
                None
            } else {
                Some(text)
            }
        }
    });
    let blocks = data
        .get("blocks")
        .and_then(Value::as_array)
        .map(|items| items.iter().map(map_home_block).collect::<Vec<_>>())
        .unwrap_or_default();
    json!({ "cursor": cursor, "blocks": blocks })
}

fn map_home_block(block: &Value) -> Value {
    let code = first_string(block, &["blockCode"]);
    let show_type = first_string(block, &["showType"]);
    let ui = block.get("uiElement");
    let title = ui
        .and_then(|value| value.pointer("/subTitle/title"))
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let action = block
        .get("action")
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let mut items = Vec::new();
    if let Some(creatives) = block.get("creatives").and_then(Value::as_array) {
        for creative in creatives {
            let section = creative
                .pointer("/uiElement/mainTitle/title")
                .and_then(Value::as_str)
                .unwrap_or("");
            if let Some(resources) = creative.get("resources").and_then(Value::as_array) {
                for resource in resources {
                    items.push(map_home_resource(resource, section));
                }
            }
        }
    }
    if items.is_empty() {
        if let Some(banners) = block.pointer("/extInfo/banners").and_then(Value::as_array) {
            items.extend(banners.iter().map(map_home_banner));
        }
    }
    json!({
        "code": code,
        "showType": show_type,
        "title": title,
        "action": action,
        "items": items,
    })
}

fn map_home_resource(resource: &Value, section: &str) -> Value {
    let kind = first_string(resource, &["resourceType"]);
    let id = resource
        .get("resourceId")
        .map(value_string)
        .unwrap_or_default();
    let ui = resource.get("uiElement");
    let title = ui
        .and_then(|value| value.pointer("/mainTitle/title"))
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let subtitle = ui
        .and_then(|value| value.pointer("/subTitle/title"))
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let cover = ui
        .and_then(|value| value.pointer("/image/imageUrl"))
        .and_then(Value::as_str)
        .map(normalize_https)
        .unwrap_or_default();
    let action = resource
        .get("action")
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let ext = resource.get("resourceExtInfo");
    let artists = ext
        .and_then(|value| value.get("artists"))
        .and_then(Value::as_array)
        .map(|items| {
            items
                .iter()
                .filter_map(|item| item.get("name").and_then(Value::as_str))
                .collect::<Vec<_>>()
                .join("/")
        })
        .unwrap_or_default();
    let song = ext.and_then(|value| value.get("song"));
    let album = song.and_then(|value| value.get("al"));
    let album_name = album
        .and_then(|value| value.get("name"))
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let album_id = album
        .and_then(|value| value.get("id"))
        .map(value_string)
        .unwrap_or_default();
    let duration = song
        .and_then(|value| value.get("dt").or_else(|| value.get("duration")))
        .and_then(Value::as_i64)
        .map(|value| if value > 1000 { value / 1000 } else { value })
        .unwrap_or(0);
    let play_count = ext
        .and_then(|value| value.get("playCount"))
        .and_then(Value::as_i64)
        .unwrap_or(0);
    let track_count = ext
        .and_then(|value| {
            value
                .get("songCount")
                .or_else(|| value.get("trackCount"))
                .or_else(|| value.get("songnum"))
        })
        .and_then(Value::as_i64)
        .unwrap_or(0);
    json!({
        "kind": kind,
        "id": id,
        "title": title,
        "subtitle": subtitle,
        "cover": cover,
        "section": section,
        "artists": artists,
        "album": album_name,
        "album_id": album_id,
        "duration": duration,
        "play_count": play_count,
        "track_count": track_count,
        "action": action,
        "source": "netease",
    })
}

fn map_home_banner(banner: &Value) -> Value {
    let id = banner.get("targetId").map(value_string).unwrap_or_default();
    let cover = banner
        .get("pic")
        .and_then(Value::as_str)
        .map(normalize_https)
        .unwrap_or_default();
    let title = banner
        .get("typeTitle")
        .and_then(Value::as_str)
        .or_else(|| banner.get("mainTitle").and_then(Value::as_str))
        .unwrap_or("")
        .to_string();
    json!({
        "kind": "banner",
        "id": id,
        "title": title,
        "subtitle": "",
        "cover": cover,
        "section": "",
        "artists": "",
        "album": "",
        "album_id": "",
        "duration": 0,
        "play_count": 0,
        "track_count": 0,
        "action": banner.get("url").and_then(Value::as_str).unwrap_or(""),
        "source": "netease",
    })
}

#[derive(Debug, Deserialize)]
struct ListParams {
    id: Option<String>,
    page: Option<u32>,
    limit: Option<i64>,
    offset: Option<i64>,
    toplist_id: Option<String>,
    kind: Option<String>,
}

#[derive(Debug, Deserialize)]
struct FavoriteParams {
    id: String,
}

#[derive(Debug, Deserialize)]
struct SongLikeParams {
    id: String,
    liked: bool,
}

#[derive(Debug, Deserialize)]
struct FollowListParams {
    id: Option<String>,
    uid: Option<String>,
    limit: Option<i64>,
    offset: Option<i64>,
}

#[derive(Debug, Deserialize)]
struct FollowMutationParams {
    id: String,
    followed: bool,
}

#[derive(Debug, Deserialize)]
struct ArtistSongsParams {
    id: String,
    limit: Option<i64>,
    offset: Option<i64>,
    order: Option<String>,
}

#[derive(Debug, Deserialize)]
struct ArtistAlbumsParams {
    id: String,
    limit: Option<i64>,
    offset: Option<i64>,
}

#[derive(Debug, Deserialize)]
struct PrivateMessageParams {
    uid: String,
    msg: String,
}

#[derive(Debug, Deserialize)]
struct PrivateHistoryParams {
    uid: String,
    limit: Option<i64>,
    before: Option<i64>,
}

#[derive(Debug, Deserialize)]
struct StyleParams {
    #[serde(rename = "tagId")]
    tag_id: String,
    size: Option<u32>,
    cursor: Option<u32>,
    sort: Option<u32>,
}

#[derive(Debug, Deserialize)]
struct SheetParams {
    id: String,
}

#[derive(Debug, Deserialize)]
struct WikiParams {
    id: String,
}

#[derive(Debug, Deserialize)]
struct AnnualReportParams {
    year: String,
}

#[derive(Debug, Deserialize)]
struct ListenReportParams {
    #[serde(rename = "type")]
    kind: Option<String>,
    #[serde(rename = "endTime")]
    end_time: Option<String>,
}

#[derive(Debug, Deserialize)]
struct PrivateShareParams {
    user_id: String,
    #[serde(rename = "type")]
    kind: String,
    id: String,
    msg: Option<String>,
}

#[derive(Debug, Deserialize)]
struct CollectionParams {
    id: String,
    collected: bool,
}

#[derive(Debug, Deserialize)]
struct PlaylistTracksParams {
    playlist_id: String,
    track_id: String,
    add: bool,
}

#[derive(Debug, Deserialize)]
struct CreatePlaylistParams {
    name: String,
    track_ids: Option<String>,
}

async fn user_detail_public(
    State(state): State<SharedState>,
    Query(params): Query<FollowListParams>,
) -> ApiResult {
    let uid = params.uid.as_deref().unwrap_or("").trim();
    if uid.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "用户 ID 不能为空"));
    }
    let client = state.client.lock().await;
    let response = client
        .user_detail(&NcmQuery::new().param("uid", uid))
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取用户详情失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let profile = response.body.get("profile").cloned().unwrap_or(Value::Null);
    let identify = response
        .body
        .get("identify")
        .cloned()
        .unwrap_or(Value::Null);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "user": {
                "id": first_string(&profile, &["userId", "id"]),
                "nickname": first_string(&profile, &["nickname"]),
                "avatar_url": normalize_https(&first_string(&profile, &["avatarUrl"])),
                "signature": first_string(&profile, &["signature"]),
                "description": first_string(&profile, &["description", "detailDescription"]),
                "identify_desc": identify.get("imageDesc").and_then(Value::as_str).unwrap_or(""),
                "user_type": first_i64(&profile, &["userType"]).unwrap_or(0),
                "auth_status": first_i64(&profile, &["authStatus"]).unwrap_or(0),
                "follows": first_i64(&profile, &["follows"]).unwrap_or(0),
                "followeds": first_i64(&profile, &["followeds"]).unwrap_or(0),
                "playlist_count": first_i64(&profile, &["playlistCount"]).unwrap_or(0),
                "all_subscribed_count": first_i64(&profile, &["allSubscribedCount"]).unwrap_or(0),
                "level": first_i64(&response.body, &["level"]).unwrap_or(0),
                "listen_songs": first_i64(&response.body, &["listenSongs"]).unwrap_or(0),
                "followed": profile.get("followed").and_then(Value::as_bool).unwrap_or(false),
                "follow_time": profile.get("followTime").and_then(Value::as_i64).unwrap_or(0),
            }
        }
    })))
}

async fn user_profile_playlists(
    State(state): State<SharedState>,
    Query(params): Query<FollowListParams>,
) -> ApiResult {
    let uid = params.uid.as_deref().unwrap_or("").trim();
    if uid.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "用户 ID 不能为空"));
    }
    let limit = params.limit.unwrap_or(100).clamp(1, 200);
    let offset = params.offset.unwrap_or(0).max(0);
    let client = state.client.lock().await;
    let response = client
        .user_playlist(
            &NcmQuery::new()
                .param("uid", uid)
                .param("limit", &limit.to_string())
                .param("offset", &offset.to_string()),
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取用户歌单失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let playlists = array_at(&response.body, "/playlist")
        .into_iter()
        .map(|item| map_ne_playlist(&item))
        .collect::<Vec<_>>();
    let has_more = response
        .body
        .get("more")
        .and_then(Value::as_bool)
        .unwrap_or(false);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "playlists": playlists, "has_more": has_more }
    })))
}

async fn style_list(State(state): State<SharedState>) -> ApiResult {
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .style_list(&NcmQuery::new())
        .await
        .map_err(ncm_error)?;
    let data = response.body.get("data").unwrap_or(&Value::Null);
    let raw = first_array_at(
        data,
        &["/tags", "/tagList", "/styleList", "/list", "/categories"],
    );
    let raw = if raw.is_empty() {
        data.as_array().cloned().unwrap_or_default()
    } else {
        raw
    };
    let tags = raw
        .into_iter()
        .filter_map(|item| {
            let name = first_string(&item, &["name", "tagName", "tag_name", "text", "title"]);
            if name.trim().is_empty() {
                return None;
            }
            let id = first_string(&item, &["id", "tagId", "tag_id"]);
            Some(json!({ "id": id, "name": name }))
        })
        .collect::<Vec<_>>();
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "tags": tags }
    })))
}

async fn style_detail(
    State(state): State<SharedState>,
    Query(params): Query<StyleParams>,
) -> ApiResult {
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .style_detail(&NcmQuery::new().param("tagId", &params.tag_id))
        .await
        .map_err(ncm_error)?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": response.body.get("data").cloned().unwrap_or(Value::Null),
    })))
}

async fn style_songs(
    State(state): State<SharedState>,
    Query(params): Query<StyleParams>,
) -> ApiResult {
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .style_song(
            &NcmQuery::new()
                .param("tagId", &params.tag_id)
                .param("size", &params.size.unwrap_or(20).to_string())
                .param("cursor", &params.cursor.unwrap_or(0).to_string())
                .param("sort", &params.sort.unwrap_or(0).to_string()),
        )
        .await
        .map_err(ncm_error)?;
    let data = response.body.get("data").unwrap_or(&Value::Null);
    let songs = songs_at(data, &["/songs"])
        .into_iter()
        .map(|item| map_ne_song(&item))
        .collect::<Vec<_>>();
    let page = data.get("page").cloned().unwrap_or(Value::Null);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "songs": songs, "page": page }
    })))
}

async fn album_newest(State(state): State<SharedState>) -> ApiResult {
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .album_newest(&NcmQuery::new())
        .await
        .map_err(ncm_error)?;
    let albums = online_albums_from_body(&response.body)
        .into_iter()
        .map(|item| map_ne_album(&item))
        .collect::<Vec<_>>();
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "albums": albums }
    })))
}

#[derive(Debug, Deserialize)]
struct AlbumNewParams {
    area: Option<String>,
    limit: Option<i64>,
    offset: Option<i64>,
}

async fn album_new(
    State(state): State<SharedState>,
    Query(params): Query<AlbumNewParams>,
) -> ApiResult {
    let area = match params
        .area
        .as_deref()
        .unwrap_or("ALL")
        .to_uppercase()
        .as_str()
    {
        "ZH" => "ZH",
        "EA" => "EA",
        "KR" => "KR",
        "JP" => "JP",
        _ => "ALL",
    };
    let limit = params.limit.unwrap_or(30).clamp(1, 100);
    let offset = params.offset.unwrap_or(0).max(0);
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .album_new(
            &NcmQuery::new()
                .param("area", area)
                .param("limit", &limit.to_string())
                .param("offset", &offset.to_string()),
        )
        .await
        .map_err(ncm_error)?;
    let albums = online_albums_from_body(&response.body)
        .into_iter()
        .map(|item| map_ne_album(&item))
        .collect::<Vec<_>>();
    let data = response.body.get("data").unwrap_or(&Value::Null);
    let total = first_i64(&response.body, &["total"])
        .or_else(|| first_i64(data, &["total"]))
        .unwrap_or(albums.len() as i64);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "albums": albums, "total": total }
    })))
}

async fn sheet_list(
    State(state): State<SharedState>,
    Query(params): Query<SheetParams>,
) -> ApiResult {
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .sheet_list(&NcmQuery::new().param("id", &params.id))
        .await
        .map_err(ncm_error)?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": response.body.get("data").cloned().unwrap_or(Value::Null),
    })))
}

async fn sheet_preview(
    State(state): State<SharedState>,
    Query(params): Query<SheetParams>,
) -> ApiResult {
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .sheet_preview(&NcmQuery::new().param("id", &params.id))
        .await
        .map_err(ncm_error)?;
    let pages = array_at(&response.body, "/data")
        .into_iter()
        .map(|item| {
            json!({
                "page": first_i64(&item, &["pageNumber", "page"]).unwrap_or(0),
                "url": normalize_https(&first_string(&item, &["url"])),
            })
        })
        .collect::<Vec<_>>();
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "pages": pages }
    })))
}

async fn song_wiki(
    State(state): State<SharedState>,
    Query(params): Query<WikiParams>,
) -> ApiResult {
    let client = state.client.lock().await;
    require_login(&client).await?;
    let ext_json = json!({
        "states": {
            "playingResource": {
                "current": params.id,
                "scene": "songWiki"
            }
        }
    });
    let response = client
        .request(
            "/api/link/page/parent/relation/construct/info",
            json!({
                "extJson": ext_json.to_string(),
                "positionCode": "songWikiMainPosition"
            }),
            RequestOption {
                crypto: CryptoType::Eapi,
                ..RequestOption::default()
            },
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取歌曲百科失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let data = response.body.get("data").unwrap_or(&Value::Null);
    let blocks = data
        .pointer("/blocks/0/rnData/blocks")
        .and_then(Value::as_array)
        .cloned()
        .unwrap_or_default();
    let block = |code: &str| {
        blocks
            .iter()
            .find(|item| item.get("blockCode").and_then(Value::as_str) == Some(code))
    };
    let song_info = block("wikiSubBlockSongInfoVo");
    let base_info = block("wikiSubBlockBaseInfoVo");
    let entertainment = block("wikiSubBlockEntertainmentVo");
    let mv = block("wikiSubBlockMvInfoVo");
    let sheet = block("wikiSubBlockSheetInfoVo");
    let summary = song_info
        .and_then(|item| item.pointer("/blockInfo/desc"))
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let base_values = base_info
        .map(|item| wiki_base_values(item))
        .unwrap_or_default();
    let mut language = String::new();
    let mut publish_time = String::new();
    let mut release_version = String::new();
    let mut bpm = String::new();
    let mut genres = Vec::new();
    let mut tags = Vec::new();
    for value in &base_values {
        let title = value.get("title").and_then(Value::as_str).unwrap_or("");
        let content = value.get("content").and_then(Value::as_str).unwrap_or("");
        match title {
            "语种" => language = content.to_string(),
            "发行时间" => publish_time = content.to_string(),
            "发行版本" => release_version = content.to_string(),
            "BPM" => bpm = content.to_string(),
            "曲风" => genres = array_at(value, "/values"),
            "推荐标签" => tags = array_at(value, "/values"),
            _ => {}
        }
    }
    let entertainments = entertainment
        .map(|item| {
            array_at(item, "/blockInfo/wikiSubElementVos")
                .into_iter()
                .map(|entry| {
                    json!({
                        "id": entry.get("id").cloned().unwrap_or(Value::Null),
                        "title": first_string(&entry, &["title"]),
                        "type": first_string(&entry, &["type"]),
                        "resource_type": first_string(&entry, &["resourceType"]),
                        "image": normalize_https(&first_string(&entry, &["imgUrl"])),
                        "jump_url": first_string(&entry, &["jumpUrl"]),
                    })
                })
                .collect::<Vec<_>>()
        })
        .unwrap_or_default();
    let mvs = mv
        .map(|item| {
            array_at(item, "/blockInfo/wikiSubElementVos")
                .into_iter()
                .map(|entry| {
                    json!({
                        "title": first_string(&entry, &["title"]),
                        "artists": first_string(&entry, &["artists"]),
                        "play_count": first_i64(&entry, &["playNum"]).unwrap_or(0),
                        "cover": normalize_https(&first_string(&entry, &["imgUrl"])),
                        "publish_time": first_string(&entry, &["publishTime"]),
                        "duration": first_i64(&entry, &["duration"]).unwrap_or(0),
                        "jump_url": first_string(&entry, &["jumpUrl"]),
                        "id": mv_id_from_jump(&first_string(&entry, &["jumpUrl"])),
                    })
                })
                .collect::<Vec<_>>()
        })
        .unwrap_or_default();
    let sheets = sheet
        .map(|item| {
            array_at(item, "/blockInfo/wikiSubElementVos")
                .into_iter()
                .map(|entry| {
                    let instruments = array_at(&entry, "/type")
                        .into_iter()
                        .map(|instrument| {
                            json!({
                                "code": first_i64(&instrument, &["code"]).unwrap_or(0),
                                "name": first_string(&instrument, &["name"]),
                                "icon": normalize_https(&first_string(&instrument, &["icon"])),
                            })
                        })
                        .collect::<Vec<_>>();
                    json!({
                        "id": first_i64(&entry, &["id"]).unwrap_or(0),
                        "name": first_string(&entry, &["name"]),
                        "instruments": instruments,
                        "cover": normalize_https(&first_string(&entry, &["coverImageUrl"])),
                        "total_page_size": first_i64(&entry, &["totalPageSize"]).unwrap_or(0),
                        "difficulty": first_string(&entry, &["difficulty"]),
                        "music_key": first_string(&entry, &["musicKey"]),
                        "play_version": first_string(&entry, &["playVersion"]),
                        "chord_name": first_string(&entry, &["chordName"]),
                        "bpm": first_i64(&entry, &["bpm"]).unwrap_or(0),
                        "jump_url": first_string(&entry, &["jumpUrl"]),
                    })
                })
                .collect::<Vec<_>>()
        })
        .unwrap_or_default();
    let ugc = client
        .ugc_song_get(&NcmQuery::new().param("id", &params.id))
        .await
        .ok()
        .and_then(|response| response.body.get("data").cloned())
        .unwrap_or(Value::Null);
    let people = |key: &str| {
        array_at(&ugc, &format!("/{key}"))
            .into_iter()
            .map(|item| {
                json!({
                    "id": first_string(&item, &["artistId", "id"]),
                    "name": first_string(&item, &["artistName", "name"]),
                    "avatar": normalize_https(&first_string(&item, &["avatarPicUrl", "avatarUrl"])),
                })
            })
            .collect::<Vec<_>>()
    };
    let album = ugc.get("albumRepVo").unwrap_or(&Value::Null);
    let instrument = base_values
        .iter()
        .find(|item| item.get("title").and_then(Value::as_str) == Some("乐器"))
        .and_then(|item| item.get("content"))
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "id": params.id,
            "summary": summary,
            "bpm": bpm,
            "language": if language.is_empty() {
                first_string(&ugc, &["language"])
            } else {
                language
            },
            "publish_time": first_i64(&ugc, &["publishTime"]).unwrap_or(0),
            "release_date": publish_time,
            "release_version": release_version,
            "instrument": instrument,
            "genres": genres,
            "tags": tags,
            "entertainments": entertainments,
            "mvs": mvs,
            "sheets": sheets,
            "base_values": base_values,
            "title": first_string(&ugc, &["songName", "name"]),
            "subtitle": first_string(&ugc, &["songSubTitle", "transName"]),
            "duration": first_i64(&ugc, &["duration"]).unwrap_or(0),
            "album": {
                "id": first_string(album, &["albumId", "id"]),
                "name": first_string(album, &["albumName", "name"]),
            },
            "artists": people("artistRepVos"),
            "lyricists": people("lyricArtists"),
            "composers": people("composeArtists"),
            "arrangers": people("arrangeArtists"),
            "has_lyrics": ugc.get("lyricContent").and_then(Value::as_str).is_some_and(|v| !v.trim().is_empty()),
        }
    })))
}

fn wiki_base_values(block: &Value) -> Vec<Value> {
    array_at(block, "/blockInfo/wikiSubElementVos")
        .into_iter()
        .map(|entry| {
            let values = array_at(&entry, "/wikiSubMetaVos")
                .into_iter()
                .map(|meta| {
                    json!({
                        "id": meta.get("id").cloned().unwrap_or(Value::Null),
                        "text": first_string(&meta, &["text"]),
                        "jump_url": first_string(&meta, &["jumpUrl"]),
                    })
                })
                .collect::<Vec<_>>();
            json!({
                "pattern": first_i64(&entry, &["pattern"]).unwrap_or(0),
                "title": first_string(&entry, &["title"]),
                "content": first_string(&entry, &["content"]),
                "values": values,
            })
        })
        .collect()
}

fn mv_id_from_jump(jump: &str) -> String {
    jump.trim_end_matches('/')
        .rsplit('/')
        .next()
        .unwrap_or("")
        .to_string()
}

async fn annual_report(
    State(state): State<SharedState>,
    Query(params): Query<AnnualReportParams>,
) -> ApiResult {
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .summary_annual(&NcmQuery::new().param("year", &params.year))
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取年度报告失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let report = response.body.get("data").cloned().unwrap_or(Value::Null);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "year": params.year,
            "report": report,
        }
    })))
}

async fn listen_total(State(state): State<SharedState>) -> ApiResult {
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .listen_data_total(&NcmQuery::new())
        .await
        .map_err(ncm_error)?;
    let data = response.body.get("data").unwrap_or(&Value::Null);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "total_duration": first_i64(data, &["totalDuration"]).unwrap_or(0),
        }
    })))
}

async fn listen_realtime(
    State(state): State<SharedState>,
    Query(params): Query<ListenReportParams>,
) -> ApiResult {
    let kind = params.kind.as_deref().unwrap_or("week");
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .listen_data_realtime_report(&NcmQuery::new().param("type", kind))
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取听歌足迹失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let data = response.body.get("data").unwrap_or(&Value::Null);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": map_listen_snapshot(data),
    })))
}

async fn listen_report(
    State(state): State<SharedState>,
    Query(params): Query<ListenReportParams>,
) -> ApiResult {
    let kind = params.kind.as_deref().unwrap_or("week");
    let client = state.client.lock().await;
    require_login(&client).await?;
    let mut query = NcmQuery::new().param("type", kind);
    if let Some(end_time) = params.end_time.as_deref() {
        query = query.param("endTime", end_time);
    }
    let response = client.listen_data_report(&query).await.map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取听歌足迹失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let data = response.body.get("data").unwrap_or(&Value::Null);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": map_listen_snapshot(data),
    })))
}

async fn listen_year(State(state): State<SharedState>) -> ApiResult {
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .listen_data_year_report(&NcmQuery::new())
        .await
        .map_err(ncm_error)?;
    let data = response.body.get("data").unwrap_or(&Value::Null);
    let years = array_at(data, "/yearItems")
        .into_iter()
        .map(|item| {
            json!({
                "year": first_i64(&item, &["year"]).unwrap_or(0),
                "play_num": first_i64(&item, &["playNum"]).unwrap_or(0),
                "play_duration": first_i64(&item, &["playDuration"]).unwrap_or(0),
            })
        })
        .collect::<Vec<_>>();
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "display_year": first_i64(data, &["displayYear"]).unwrap_or(0),
            "years": years,
        }
    })))
}

async fn listen_today_songs(State(state): State<SharedState>) -> ApiResult {
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .listen_data_today_song(&NcmQuery::new())
        .await
        .map_err(ncm_error)?;
    let data = response.body.get("data").unwrap_or(&Value::Null);
    let songs = array_at(data, "/songDTOs")
        .into_iter()
        .map(|item| {
            let artists = array_at(&item, "/artists")
                .into_iter()
                .map(|artist| {
                    json!({
                        "id": first_string(&artist, &["artistId", "id"]),
                        "name": first_string(&artist, &["artistName", "name"]),
                    })
                })
                .collect::<Vec<_>>();
            json!({
                "id": first_string(&item, &["songId", "id"]),
                "name": first_string(&item, &["songName", "name"]),
                "cover": normalize_https(&first_string(&item, &["picUrl", "cover"])),
                "artists": artists,
                "red_star": item.get("redStar").and_then(Value::as_bool).unwrap_or(false),
                "last_play_time": first_i64(&item, &["lastPlayTime"]).unwrap_or(0),
            })
        })
        .collect::<Vec<_>>();
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "songs": songs }
    })))
}

async fn user_level_info(State(state): State<SharedState>) -> ApiResult {
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .user_level(&NcmQuery::new())
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取等级信息失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let data = response.body.get("data").cloned().unwrap_or(Value::Null);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": data,
        "full": response.body.get("full").and_then(Value::as_bool).unwrap_or(false),
    })))
}

async fn user_followers(
    State(state): State<SharedState>,
    Query(params): Query<FollowListParams>,
) -> ApiResult {
    let uid = params.uid.as_deref().unwrap_or("").trim();
    if uid.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "用户 ID 不能为空"));
    }
    let limit = params.limit.unwrap_or(30).clamp(1, 100);
    let offset = params.offset.unwrap_or(0).max(0);
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .user_followeds(
            &NcmQuery::new()
                .param("uid", uid)
                .param("limit", &limit.to_string())
                .param("offset", &offset.to_string()),
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取粉丝列表失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let users = array_at(&response.body, "/followeds")
        .into_iter()
        .map(|item| map_ne_user(&item))
        .collect::<Vec<_>>();
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "users": users,
            "has_more": response.body.get("more").and_then(Value::as_bool).unwrap_or(false),
            "total": first_i64(&response.body, &["size"]).unwrap_or(users.len() as i64),
        }
    })))
}

async fn user_artist(
    State(state): State<SharedState>,
    Query(params): Query<FollowListParams>,
) -> ApiResult {
    let uid = params.uid.as_deref().unwrap_or("").trim();
    if uid.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "用户 ID 不能为空"));
    }
    let client = state.client.lock().await;
    let detail = client
        .user_detail(&NcmQuery::new().param("uid", uid))
        .await
        .map_err(ncm_error)?;
    let nickname = detail
        .body
        .pointer("/profile/nickname")
        .and_then(Value::as_str)
        .unwrap_or("")
        .trim()
        .to_string();
    if nickname.is_empty() {
        return Ok(Json(
            json!({ "code": 200, "msg": "ok", "data": { "artist": null } }),
        ));
    }
    let response = client
        .search(
            &NcmQuery::new()
                .param("keywords", &nickname)
                .param("type", "100")
                .param("limit", "30")
                .param("offset", "0"),
        )
        .await
        .map_err(ncm_error)?;
    let artist = array_at(&response.body, "/result/artists")
        .into_iter()
        .find(|item| first_string(item, &["accountId", "account_id"]) == uid)
        .map(|item| map_ne_artist(&item));
    Ok(Json(
        json!({ "code": 200, "msg": "ok", "data": { "artist": artist } }),
    ))
}

async fn private_message_history(
    State(state): State<SharedState>,
    Query(params): Query<PrivateHistoryParams>,
) -> ApiResult {
    let uid = params.uid.trim();
    if uid.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "用户 ID 不能为空"));
    }
    let limit = params.limit.unwrap_or(50).clamp(1, 100);
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .msg_private_history(
            &NcmQuery::new()
                .param("uid", uid)
                .param("limit", &limit.to_string())
                .param("before", &params.before.unwrap_or(0).to_string()),
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取私信失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let mut messages = array_at(&response.body, "/msgs")
        .into_iter()
        .map(|item| {
            let raw_content = first_string(&item, &["msg", "content"]);
            let payload = serde_json::from_str::<Value>(&raw_content).unwrap_or(Value::Null);
            let payload_type = first_i64(&payload, &["type"])
                .or_else(|| first_i64(&item, &["type"]))
                .unwrap_or(0);
            let share_title = first_string(&payload, &["title"]);
            let inner_text = first_string(&payload, &["msg"]);
            let resource_key = if payload.get("playlist").is_some() {
                "playlist"
            } else if payload.get("album").is_some() {
                "album"
            } else if payload.get("song").is_some() {
                "song"
            } else if payload.get("songInfo").is_some() {
                "songInfo"
            } else {
                ""
            };
            let resource = if resource_key.is_empty() {
                &payload
            } else {
                payload.get(resource_key).unwrap_or(&payload)
            };
            let share_name = first_string(resource, &["name", "songName", "albumName", "title"]);
            let target_id = first_string(
                resource,
                &["id", "playlistId", "songId", "albumId", "resourceId"],
            );
            let share_cover = resource
                .get("coverImgUrl")
                .or_else(|| resource.get("coverUrl"))
                .or_else(|| resource.get("cover_url"))
                .or_else(|| resource.get("cover"))
                .or_else(|| resource.get("picUrl"))
                .or_else(|| resource.get("pic_url"))
                .or_else(|| resource.get("img1v1Url"))
                .or_else(|| resource.pointer("/al/picUrl"))
                .or_else(|| resource.pointer("/album/picUrl"))
                .and_then(Value::as_str)
                .unwrap_or("");
            let share_subtitle = resource
                .pointer("/creator/nickname")
                .or_else(|| resource.pointer("/artist/name"))
                .or_else(|| resource.pointer("/artists/0/name"))
                .and_then(Value::as_str)
                .unwrap_or("");
            let kind = if !resource_key.is_empty() {
                match resource_key {
                    "playlist" => "playlist",
                    "album" => "album",
                    "song" | "songInfo" => "song",
                    _ => "share",
                }
            } else if payload_type == 4 || share_title.contains("歌单") {
                "playlist"
            } else if payload_type == 2 || share_title.contains("专辑") {
                "album"
            } else if payload_type == 3
                || share_title.contains("单曲")
                || share_title.contains("歌曲")
            {
                "song"
            } else if inner_text.is_empty() && share_name.is_empty() && share_title.is_empty() {
                if raw_content.trim().is_empty() {
                    "unknown"
                } else {
                    "text"
                }
            } else if share_name.is_empty() && share_title.is_empty() {
                "text"
            } else {
                "share"
            };
            let text = if kind == "text" {
                if inner_text.is_empty() {
                    raw_content.clone()
                } else {
                    inner_text
                }
            } else {
                String::new()
            };
            let from_user = item.get("fromUser").unwrap_or(&Value::Null);
            let to_user = item.get("toUser").unwrap_or(&Value::Null);
            json!({
                "id": first_string(&item, &["id", "msgId"]),
                "from_user_id": first_string(from_user, &["userId", "id"]),
                "from_nickname": first_string(from_user, &["nickname"]),
                "from_avatar": normalize_https(&first_string(from_user, &["avatarUrl"])),
                "to_user_id": first_string(to_user, &["userId", "id"]),
                "content": raw_content,
                "kind": kind,
                "text": text,
                "share_title": share_title,
                "share_name": share_name,
                "share_subtitle": share_subtitle,
                "share_cover": normalize_https(&share_cover.to_string()),
                "target_id": target_id,
                "time": first_i64(&item, &["time"]).unwrap_or(0),
                "type": payload_type,
            })
        })
        .collect::<Vec<_>>();

    for message in &mut messages {
        let kind = message
            .get("kind")
            .and_then(Value::as_str)
            .unwrap_or("")
            .to_string();
        let resource_id = message
            .get("target_id")
            .and_then(Value::as_str)
            .unwrap_or("")
            .to_string();
        if resource_id.is_empty() {
            continue;
        }
        let cover_missing = message
            .get("share_cover")
            .and_then(Value::as_str)
            .is_none_or(|value| value.trim().is_empty());
        let name_missing = message
            .get("share_name")
            .and_then(Value::as_str)
            .is_none_or(|value| value.trim().is_empty());
        match kind.as_str() {
            "playlist" if cover_missing || name_missing => {
                if let Ok(detail) = client
                    .playlist_detail(&NcmQuery::new().param("id", &resource_id))
                    .await
                {
                    let playlist = detail.body.get("playlist").unwrap_or(&Value::Null);
                    if name_missing {
                        message["share_name"] = json!(first_string(playlist, &["name"]));
                    }
                    if cover_missing {
                        message["share_cover"] = json!(normalize_https(&first_string(
                            playlist,
                            &["coverImgUrl", "coverUrl"],
                        )));
                    }
                    if message
                        .get("share_subtitle")
                        .and_then(Value::as_str)
                        .is_none_or(|value| value.trim().is_empty())
                    {
                        message["share_subtitle"] = json!(playlist
                            .pointer("/creator/nickname")
                            .and_then(Value::as_str)
                            .unwrap_or(""));
                    }
                }
            }
            "album" if cover_missing || name_missing => {
                if let Ok(detail) = client
                    .album(&NcmQuery::new().param("id", &resource_id))
                    .await
                {
                    let album = detail.body.get("album").unwrap_or(&Value::Null);
                    if name_missing {
                        message["share_name"] = json!(first_string(album, &["name"]));
                    }
                    if cover_missing {
                        message["share_cover"] = json!(normalize_https(&first_string(
                            album,
                            &["picUrl", "blurPicUrl", "coverImgUrl"],
                        )));
                    }
                    if message
                        .get("share_subtitle")
                        .and_then(Value::as_str)
                        .is_none_or(|value| value.trim().is_empty())
                    {
                        message["share_subtitle"] = json!(album
                            .pointer("/artist/name")
                            .or_else(|| album.pointer("/artists/0/name"))
                            .and_then(Value::as_str)
                            .unwrap_or(""));
                    }
                }
            }
            "song" => {
                if let Ok(detail) = client
                    .song_detail(&NcmQuery::new().param("ids", &resource_id))
                    .await
                {
                    if let Some(song) = detail
                        .body
                        .pointer("/songs/0")
                        .or_else(|| detail.body.pointer("/data/0"))
                    {
                        let track = map_ne_song(song);
                        message["track"] = track.clone();
                        if name_missing {
                            message["share_name"] =
                                track.get("name").cloned().unwrap_or_else(|| json!(""));
                        }
                        if cover_missing {
                            message["share_cover"] =
                                track.get("cover").cloned().unwrap_or_else(|| json!(""));
                        }
                        if message
                            .get("share_subtitle")
                            .and_then(Value::as_str)
                            .is_none_or(|value| value.trim().is_empty())
                        {
                            message["share_subtitle"] =
                                track.get("artist").cloned().unwrap_or_else(|| json!(""));
                        }
                    }
                }
            }
            _ => {}
        }
    }
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "messages": messages,
            "more": response.body.get("more").and_then(Value::as_bool).unwrap_or(false),
        }
    })))
}

async fn send_private_message(
    State(state): State<SharedState>,
    Query(params): Query<PrivateMessageParams>,
) -> ApiResult {
    let uid = params.uid.trim();
    let msg = params.msg.trim();
    if uid.is_empty() || msg.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "用户 ID 和消息不能为空"));
    }
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .send_text(&NcmQuery::new().param("user_ids", uid).param("msg", msg))
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "发送私信失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    Ok(Json(json!({ "code": 200, "msg": "ok", "data": null })))
}

async fn share_private_message(
    State(state): State<SharedState>,
    Query(params): Query<PrivateShareParams>,
) -> ApiResult {
    let user_id = params.user_id.trim();
    let id = params.id.trim();
    if user_id.is_empty() || id.is_empty() {
        return Err(api_error(
            StatusCode::BAD_REQUEST,
            "用户 ID 和资源 ID 不能为空",
        ));
    }
    let msg = params.msg.unwrap_or_default();
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = match params.kind.as_str() {
        "song" => {
            client
                .send_song(
                    &NcmQuery::new()
                        .param("user_ids", user_id)
                        .param("id", id)
                        .param("msg", &msg),
                )
                .await
        }
        "album" => {
            client
                .send_album(
                    &NcmQuery::new()
                        .param("user_ids", user_id)
                        .param("id", id)
                        .param("msg", &msg),
                )
                .await
        }
        "playlist" => {
            client
                .send_playlist(
                    &NcmQuery::new()
                        .param("user_ids", user_id)
                        .param("playlist", id)
                        .param("msg", &msg),
                )
                .await
        }
        other => {
            return Err(api_error(
                StatusCode::BAD_REQUEST,
                format!("不支持的分享类型: {other}"),
            ))
        }
    }
    .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "分享私信失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    Ok(Json(json!({ "code": 200, "msg": "ok", "data": null })))
}

async fn artist_detail(
    State(state): State<SharedState>,
    Query(params): Query<FollowListParams>,
) -> ApiResult {
    let id = params.uid.as_deref().or(params.id.as_deref()).unwrap_or("");
    let id = id.trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌手 ID 不能为空"));
    }
    let client = state.client.lock().await;
    let response = client
        .artist_detail(&NcmQuery::new().param("id", id))
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取歌手详情失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let artist = response
        .body
        .pointer("/data/artist")
        .or_else(|| response.body.get("artist"))
        .map(map_ne_artist)
        .unwrap_or_else(|| json!({}));
    let identify = response
        .body
        .pointer("/data/identify")
        .or_else(|| response.body.get("identify"));
    let identify_desc = identify
        .and_then(|value| value.get("imageDesc"))
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let secondary_identities = array_at(&response.body, "/data/secondaryExpertIdentiy")
        .into_iter()
        .map(|item| {
            json!({
                "name": first_string(&item, &["expertIdentiyName", "name"]),
                "count": first_i64(&item, &["expertIdentiyCount", "count"]).unwrap_or(0),
            })
        })
        .collect::<Vec<_>>();
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "artist": artist,
            "identify": identify,
            "identify_desc": identify_desc,
            "secondary_identities": secondary_identities,
            "video_count": first_i64(
                &response.body,
                &["videoCount", "video_count"],
            ).unwrap_or(0),
        }
    })))
}

async fn artist_follow_count(
    State(state): State<SharedState>,
    Query(params): Query<FollowListParams>,
) -> ApiResult {
    let id = params.uid.as_deref().or(params.id.as_deref()).unwrap_or("");
    let id = id.trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌手 ID 不能为空"));
    }
    let client = state.client.lock().await;
    let response = client
        .artist_follow_count(&NcmQuery::new().param("id", id))
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取歌手关注信息失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let data = response.body.get("data").unwrap_or(&response.body);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "followed": data.get("isFollow").and_then(Value::as_bool).or_else(|| data.get("follow").and_then(Value::as_bool)).unwrap_or(false),
            "fans_count": first_i64(data, &["fansCnt", "fans_count"]).unwrap_or(0),
            "follow_count": first_i64(data, &["followCnt", "follow_count"]).unwrap_or(0),
            "follow_days": first_i64(data, &["followDayCnt", "follow_days"]).unwrap_or(0),
            "follow_day": normalize_https(&first_string(data, &["followDay", "follow_day"])),
        }
    })))
}

async fn artist_top_songs(
    State(state): State<SharedState>,
    Query(params): Query<FollowListParams>,
) -> ApiResult {
    let id = params.uid.as_deref().or(params.id.as_deref()).unwrap_or("");
    let id = id.trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌手 ID 不能为空"));
    }
    let client = state.client.lock().await;
    let response = client
        .artist_top_song(&NcmQuery::new().param("id", id))
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取歌手热门歌曲失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let tracks = array_at(&response.body, "/songs")
        .into_iter()
        .map(|item| map_ne_song(&item))
        .collect::<Vec<_>>();
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "tracks": tracks, "more": response.body.get("more").and_then(Value::as_bool).unwrap_or(false) }
    })))
}

async fn artist_songs(
    State(state): State<SharedState>,
    Query(params): Query<ArtistSongsParams>,
) -> ApiResult {
    let id = params.id.trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌手 ID 不能为空"));
    }
    let limit = params.limit.unwrap_or(100).clamp(1, 200);
    let offset = params.offset.unwrap_or(0).max(0);
    let order = params.order.as_deref().unwrap_or("hot");
    let client = state.client.lock().await;
    let response = client
        .artist_songs(
            &NcmQuery::new()
                .param("id", id)
                .param("limit", &limit.to_string())
                .param("offset", &offset.to_string())
                .param("order", order),
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取歌手歌曲失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let tracks = array_at(&response.body, "/songs")
        .into_iter()
        .map(|item| map_ne_song(&item))
        .collect::<Vec<_>>();
    let total = first_i64(&response.body, &["total"]).unwrap_or(tracks.len() as i64);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "tracks": tracks,
            "total": total,
            "has_more": response.body.get("more").and_then(Value::as_bool).unwrap_or(offset + limit < total),
        }
    })))
}

async fn artist_albums(
    State(state): State<SharedState>,
    Query(params): Query<ArtistAlbumsParams>,
) -> ApiResult {
    let id = params.id.trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌手 ID 不能为空"));
    }
    let limit = params.limit.unwrap_or(30).clamp(1, 100);
    let offset = params.offset.unwrap_or(0).max(0);
    let client = state.client.lock().await;
    let response = client
        .artist_album(
            &NcmQuery::new()
                .param("id", id)
                .param("limit", &limit.to_string())
                .param("offset", &offset.to_string()),
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取歌手专辑失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let albums = array_at(&response.body, "/hotAlbums")
        .into_iter()
        .map(|item| map_ne_artist_album(&item))
        .collect::<Vec<_>>();
    let has_more = response
        .body
        .get("more")
        .and_then(Value::as_bool)
        .unwrap_or(albums.len() >= limit as usize);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "albums": albums, "has_more": has_more }
    })))
}

async fn artist_desc(
    State(state): State<SharedState>,
    Query(params): Query<FollowListParams>,
) -> ApiResult {
    let id = params.id.as_deref().unwrap_or("").trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌手 ID 不能为空"));
    }
    let client = state.client.lock().await;
    let response = client
        .artist_desc(&NcmQuery::new().param("id", id))
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取歌手百科失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let introduction = array_at(&response.body, "/introduction")
        .into_iter()
        .map(|item| {
            json!({
                "title": first_string(&item, &["ti", "title"]),
                "text": first_string(&item, &["txt", "text"]),
            })
        })
        .collect::<Vec<_>>();
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "brief_desc": first_string(&response.body, &["briefDesc", "brief_desc"]),
            "introduction": introduction,
        }
    })))
}

async fn similar_artists(
    State(state): State<SharedState>,
    Query(params): Query<FollowListParams>,
) -> ApiResult {
    let id = params.id.as_deref().unwrap_or("").trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌手 ID 不能为空"));
    }
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .simi_artist(&NcmQuery::new().param("id", id))
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取相似艺人失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let artists = array_at(&response.body, "/artists")
        .into_iter()
        .map(|item| map_ne_artist(&item))
        .collect::<Vec<_>>();
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "artists": artists }
    })))
}

async fn artist_sublist(
    State(state): State<SharedState>,
    Query(params): Query<FollowListParams>,
) -> ApiResult {
    let client = state.client.lock().await;
    require_login(&client).await?;
    let limit = params.limit.unwrap_or(30).clamp(1, 100);
    let offset = params.offset.unwrap_or(0).max(0);
    let response = client
        .artist_sublist(
            &NcmQuery::new()
                .param("limit", &limit.to_string())
                .param("offset", &offset.to_string()),
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取收藏歌手失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let artists = array_at(&response.body, "/data")
        .into_iter()
        .map(|item| map_ne_artist(&item))
        .collect::<Vec<_>>();
    let total = first_i64(&response.body, &["count"]).unwrap_or(artists.len() as i64);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "artists": artists,
            "total": total,
            "has_more": offset + limit < total,
        }
    })))
}

async fn set_artist_follow(
    State(state): State<SharedState>,
    Query(params): Query<FollowMutationParams>,
) -> ApiResult {
    let id = params.id.trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌手 ID 不能为空"));
    }
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .artist_sub(
            &NcmQuery::new()
                .param("id", id)
                .param("t", if params.followed { "1" } else { "0" }),
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "网易云未接受歌手关注操作")
    {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "id": id, "followed": params.followed }
    })))
}

async fn user_follows(
    State(state): State<SharedState>,
    Query(params): Query<FollowListParams>,
) -> ApiResult {
    let client = state.client.lock().await;
    let logged_in_uid = require_login(&client).await?;
    let uid = params
        .uid
        .as_deref()
        .map(str::trim)
        .filter(|value| !value.is_empty())
        .map(str::to_string)
        .unwrap_or_else(|| logged_in_uid.to_string());
    let limit = params.limit.unwrap_or(30).clamp(1, 100);
    let offset = params.offset.unwrap_or(0).max(0);
    let response = client
        .user_follows(
            &NcmQuery::new()
                .param("uid", &uid)
                .param("limit", &limit.to_string())
                .param("offset", &offset.to_string()),
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取关注用户失败") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let users = array_at(&response.body, "/follow")
        .into_iter()
        .map(|item| map_ne_user(&item))
        .collect::<Vec<_>>();
    let has_more = response
        .body
        .get("more")
        .and_then(Value::as_bool)
        .unwrap_or(false);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "users": users, "has_more": has_more }
    })))
}

async fn set_user_follow(
    State(state): State<SharedState>,
    Query(params): Query<FollowMutationParams>,
) -> ApiResult {
    let id = params.id.trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "用户 ID 不能为空"));
    }
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .follow(
            &NcmQuery::new()
                .param("id", id)
                .param("t", if params.followed { "1" } else { "0" }),
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "网易云未接受用户关注操作")
    {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "id": id, "followed": params.followed }
    })))
}

async fn liked_song_ids(State(state): State<SharedState>) -> ApiResult {
    let client = state.client.lock().await;
    let uid = require_login(&client).await?;
    let uid = uid.to_string();
    let response = client
        .likelist(&NcmQuery::new().param("uid", &uid))
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取网易云喜欢歌曲失败")
    {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let ids = extract_liked_song_ids(&response.body);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "ids": ids }
    })))
}

async fn set_song_liked(
    State(state): State<SharedState>,
    Query(params): Query<SongLikeParams>,
) -> ApiResult {
    let id = params.id.trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌曲 ID 不能为空"));
    }
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .like(
            &NcmQuery::new()
                .param("id", id)
                .param("like", if params.liked { "true" } else { "false" }),
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "网易云未接受喜欢操作") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "liked": params.liked }
    })))
}

async fn playlist_favorite_status(
    State(state): State<SharedState>,
    Query(params): Query<FavoriteParams>,
) -> ApiResult {
    let id = params.id.trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌单 ID 不能为空"));
    }
    let client = state.client.lock().await;
    let uid = require_login(&client).await?.to_string();
    let response = client
        .user_playlist(
            &NcmQuery::new()
                .param("uid", &uid)
                .param("limit", "500")
                .param("offset", "0"),
        )
        .await
        .map_err(ncm_error)?;
    let is_collected = playlist_is_collected(&response.body, id);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "is_favorite": is_collected }
    })))
}

async fn set_playlist_favorite(
    State(state): State<SharedState>,
    Query(params): Query<CollectionParams>,
) -> ApiResult {
    let id = params.id.trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌单 ID 不能为空"));
    }
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .playlist_subscribe(
            &NcmQuery::new()
                .param("id", id)
                .param("t", if params.collected { "1" } else { "2" }),
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "网易云未接受歌单收藏操作")
    {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "collected": params.collected }
    })))
}

async fn set_playlist_tracks(
    State(state): State<SharedState>,
    Query(params): Query<PlaylistTracksParams>,
) -> ApiResult {
    let playlist_id = params.playlist_id.trim();
    let track_id = params.track_id.trim();
    if playlist_id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌单 ID 不能为空"));
    }
    if track_id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌曲 ID 不能为空"));
    }
    let client = state.client.lock().await;
    require_login(&client).await?;
    let op = if params.add { "add" } else { "del" };
    let response = client
        .playlist_tracks(
            &NcmQuery::new()
                .param("op", op)
                .param("pid", playlist_id)
                .param("tracks", track_id),
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "网易云未接受歌单歌曲操作")
    {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "playlist_id": playlist_id, "track_id": track_id, "added": params.add }
    })))
}

async fn create_playlist(
    State(state): State<SharedState>,
    Query(params): Query<CreatePlaylistParams>,
) -> ApiResult {
    let name = params.name.trim();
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
        .unwrap_or_default()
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
    if track_ids
        .iter()
        .any(|id| !id.chars().all(|ch| ch.is_ascii_digit()))
    {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌曲 ID 格式不正确"));
    }

    let client = state.client.lock().await;
    require_login(&client).await?;
    let created = client
        .playlist_create(&NcmQuery::new().param("name", name))
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&created.body, "网易云未接受创建歌单") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let playlist_id = created
        .body
        .pointer("/playlist/id")
        .or_else(|| created.body.get("id"))
        .map(value_string)
        .unwrap_or_default();
    if playlist_id.is_empty() {
        return Err(api_error(
            StatusCode::BAD_GATEWAY,
            "创建歌单成功但未返回歌单 ID",
        ));
    }

    if !track_ids.is_empty() {
        let added = client
            .playlist_tracks(
                &NcmQuery::new()
                    .param("op", "add")
                    .param("pid", &playlist_id)
                    .param("tracks", &track_ids.join(",")),
            )
            .await
            .map_err(ncm_error)?;
        if let Some(message) = ncm_failure_message(&added.body, "网易云未接受添加歌曲") {
            let _ = client
                .playlist_delete(&NcmQuery::new().param("id", &playlist_id))
                .await;
            return Err(api_error(StatusCode::BAD_GATEWAY, message));
        }
    }

    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "id": playlist_id, "name": name }
    })))
}

#[derive(Debug, Deserialize)]
struct UpdatePlaylistParams {
    id: String,
    name: Option<String>,
    desc: Option<String>,
}

fn escape_json_string(value: &str) -> String {
    let mut out = String::with_capacity(value.len());
    for ch in value.chars() {
        match ch {
            '\\' => out.push_str("\\\\"),
            '"' => out.push_str("\\\""),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if c.is_control() => {}
            c => out.push(c),
        }
    }
    out
}

async fn update_playlist(
    State(state): State<SharedState>,
    Query(params): Query<UpdatePlaylistParams>,
) -> ApiResult {
    let id = params.id.trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌单 ID 不能为空"));
    }
    let client = state.client.lock().await;
    require_login(&client).await?;
    let detail = client
        .playlist_detail(&NcmQuery::new().param("id", id))
        .await
        .map_err(ncm_error)?;
    let playlist = detail.body.get("playlist").unwrap_or(&Value::Null);
    let current_name = first_string(playlist, &["name"]);
    let current_desc = first_string(playlist, &["description"]);
    let name = params
        .name
        .as_deref()
        .map(str::trim)
        .unwrap_or(current_name.as_str());
    let desc = params.desc.as_deref().unwrap_or(current_desc.as_str());
    if name.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌单名不能为空"));
    }
    if name.chars().count() > 40 {
        return Err(api_error(
            StatusCode::BAD_REQUEST,
            "歌单名不能超过 40 个字符",
        ));
    }
    if desc.chars().count() > 1000 {
        return Err(api_error(
            StatusCode::BAD_REQUEST,
            "歌单简介不能超过 1000 个字符",
        ));
    }
    let response = client
        .playlist_update(
            &NcmQuery::new()
                .param("id", id)
                .param("name", &escape_json_string(name))
                .param("desc", &escape_json_string(desc))
                .param("tags", ""),
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "网易云未接受修改歌单") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "id": id, "name": name, "description": desc }
    })))
}

#[derive(Debug, Deserialize)]
struct PlaylistIdParams {
    id: String,
}

async fn delete_playlist(
    State(state): State<SharedState>,
    Query(params): Query<PlaylistIdParams>,
) -> ApiResult {
    let id = params.id.trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "歌单 ID 不能为空"));
    }
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .playlist_delete(&NcmQuery::new().param("id", id))
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "网易云未接受删除歌单") {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "id": id }
    })))
}

async fn album_favorite_status(
    State(state): State<SharedState>,
    Query(params): Query<FavoriteParams>,
) -> ApiResult {
    let id = params.id.trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "专辑 ID 不能为空"));
    }
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .album_detail_dynamic(&NcmQuery::new().param("id", id))
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "读取网易云专辑状态失败")
    {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    let is_collected = album_subscription_status(&response.body)
        .ok_or_else(|| api_error(StatusCode::BAD_GATEWAY, "网易云专辑状态响应缺少 isSub 字段"))?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "is_favorite": is_collected }
    })))
}

async fn set_album_favorite(
    State(state): State<SharedState>,
    Query(params): Query<CollectionParams>,
) -> ApiResult {
    let id = params.id.trim();
    if id.is_empty() {
        return Err(api_error(StatusCode::BAD_REQUEST, "专辑 ID 不能为空"));
    }
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .album_sub(
            &NcmQuery::new()
                .param("id", id)
                .param("t", if params.collected { "1" } else { "0" }),
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&response.body, "网易云未接受专辑收藏操作")
    {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "collected": params.collected }
    })))
}

async fn playlist_meta(
    State(state): State<SharedState>,
    Query(params): Query<ListParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing playlist id"))?;
    let client = state.client.lock().await;
    let response = client
        .playlist_detail(&NcmQuery::new().param("id", id))
        .await
        .map_err(ncm_error)?;
    let playlist = response.body.get("playlist").unwrap_or(&Value::Null);
    let creator = playlist.get("creator").unwrap_or(&Value::Null);
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "id": first_string(playlist, &["id"]),
            "name": first_string(playlist, &["name"]),
            "cover": normalize_https(&first_string(playlist, &["coverImgUrl"])),
            "track_count": first_i64(playlist, &["trackCount"]).unwrap_or(0),
            "play_count": first_i64(playlist, &["playCount"]).unwrap_or(0),
            "creator": first_string(creator, &["nickname"]),
            "creator_id": first_string(creator, &["userId"]),
            "creator_avatar": normalize_https(&first_string(creator, &["avatarUrl"])),
            "description": first_string(playlist, &["description"]),
        }
    })))
}

async fn playlist_detail(
    State(state): State<SharedState>,
    Query(params): Query<ListParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing playlist id"))?;
    let client = state.client.lock().await;
    if let Some(limit) = params.limit {
        let limit = limit.clamp(1, 200);
        let offset = params.offset.unwrap_or(0).max(0);
        let limit_text = limit.to_string();
        let offset_text = offset.to_string();
        let response = client
            .playlist_track_all(
                &NcmQuery::new()
                    .param("id", id)
                    .param("limit", &limit_text)
                    .param("offset", &offset_text),
            )
            .await
            .map_err(ncm_error)?;
        let songs = if response.body.get("songs").is_some() {
            array_at(&response.body, "/songs")
        } else {
            array_at(&response.body, "/playlist/tracks")
        };
        return Ok(Json(json!({
            "code": 200,
            "msg": "ok",
            "data": songs
                .into_iter()
                .map(|item| map_ne_song(&item))
                .collect::<Vec<_>>(),
        })));
    }
    let response = client
        .playlist_detail(&NcmQuery::new().param("id", id))
        .await
        .map_err(ncm_error)?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": array_at(&response.body, "/playlist/tracks")
            .into_iter()
            .map(|item| map_ne_song(&item))
            .collect::<Vec<_>>(),
    })))
}

async fn album_detail(
    State(state): State<SharedState>,
    Query(params): Query<ListParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing album id"))?;
    let client = state.client.lock().await;
    let response = client
        .album(&NcmQuery::new().param("id", id))
        .await
        .map_err(ncm_error)?;
    let songs = array_at(&response.body, "/songs");
    let start = params.offset.unwrap_or(0).max(0) as usize;
    let end = match params.limit {
        Some(limit) => (start + limit.clamp(1, 200) as usize).min(songs.len()),
        None => songs.len(),
    };
    let selected = if start < songs.len() {
        &songs[start..end]
    } else {
        &[]
    };
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": selected
            .iter()
            .map(|item| map_ne_song(item))
            .collect::<Vec<_>>(),
    })))
}

/// 专辑元信息：发行时间、简介等。歌曲列表仍由 `/album/detail` 提供。
async fn album_meta(
    State(state): State<SharedState>,
    Query(params): Query<ListParams>,
) -> ApiResult {
    let id = params
        .id
        .as_deref()
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing album id"))?;
    let client = state.client.lock().await;
    let response = client
        .album(&NcmQuery::new().param("id", id))
        .await
        .map_err(ncm_error)?;
    let album = response.body.get("album").unwrap_or(&Value::Null);
    let primary_artist = album.get("artist").unwrap_or(&Value::Null);
    let mut artists = Vec::new();
    let mut seen_artists = std::collections::HashSet::new();
    for item in std::iter::once(primary_artist).chain(array_at(album, "/artists").iter()) {
        let id = first_string(item, &["id"]);
        let name = first_string(item, &["name"]);
        let key = if id.is_empty() {
            name.clone()
        } else {
            id.clone()
        };
        if key.is_empty() || !seen_artists.insert(key) {
            continue;
        }
        artists.push(json!({
            "id": id,
            "name": name,
            "avatar": normalize_https(&first_string(
                item,
                &["img1v1Url", "picUrl", "avatarUrl"],
            )),
        }));
    }
    // Album artist entries often only carry id/name. Fill missing avatars
    // from artist detail so every artist avatar can render in the UI.
    for artist in &mut artists {
        let has_avatar = artist
            .get("avatar")
            .and_then(Value::as_str)
            .is_some_and(|value| !value.trim().is_empty());
        if has_avatar {
            continue;
        }
        let artist_id = artist
            .get("id")
            .and_then(Value::as_str)
            .unwrap_or("")
            .trim();
        if artist_id.is_empty() {
            continue;
        }
        if let Ok(detail) = client
            .artist_detail(&NcmQuery::new().param("id", artist_id))
            .await
        {
            if let Some(value) = detail
                .body
                .pointer("/data/artist")
                .or_else(|| detail.body.get("artist"))
            {
                let avatar = value
                    .get("avatar")
                    .or_else(|| value.get("cover"))
                    .and_then(Value::as_str)
                    .unwrap_or("");
                if !avatar.trim().is_empty() {
                    artist["avatar"] = json!(normalize_https(avatar));
                }
            }
        }
    }
    let artist = artists
        .first()
        .and_then(|item| item.get("name"))
        .and_then(Value::as_str)
        .unwrap_or("");
    let artist_id = artists
        .first()
        .and_then(|item| item.get("id"))
        .and_then(Value::as_str)
        .unwrap_or("");
    let artist_avatar = artists
        .first()
        .and_then(|item| item.get("avatar"))
        .and_then(Value::as_str)
        .unwrap_or("");
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "id": first_string(album, &["id"]),
            "name": first_string(album, &["name"]),
            "cover": normalize_https(
                &first_string(album, &["picUrl", "blurPicUrl", "coverImgUrl"])
            ),
            "artist": artist,
            "artist_id": artist_id,
            "artist_avatar": artist_avatar,
            "artists": artists,
            "publish_time": first_i64(album, &["publishTime"]).unwrap_or(0),
            "description": first_string(album, &["description", "briefDesc"]),
            "company": first_string(album, &["company"]),
        }
    })))
}

/// 已收藏专辑。使用上游默认分页，避免主动拉取大页数据。
async fn album_sublist(
    State(state): State<SharedState>,
    Query(params): Query<ListParams>,
) -> ApiResult {
    let client = state.client.lock().await;
    let limit = params.limit.unwrap_or(25).clamp(1, 100);
    let page = params.page.unwrap_or(1).max(1);
    let offset = (page as i64 - 1) * limit;
    let limit_text = limit.to_string();
    let offset_text = offset.to_string();
    let response = client
        .album_sublist(
            &NcmQuery::new()
                .param("limit", &limit_text)
                .param("offset", &offset_text),
        )
        .await
        .map_err(ncm_error)?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "albums": array_at(&response.body, "/data")
                .into_iter()
                .map(|item| map_ne_album(&item))
                .collect::<Vec<_>>(),
        }
    })))
}

struct FixedRadar {
    id: &'static str,
    base_name: &'static str,
    /// 该雷达是否通常存在于账号歌单中，用于决定是否需要扫描用户歌单。
    account_expected: bool,
}

/// 首页固定展示的四个雷达，顺序固定。
/// 名称中的每日文案由上游接口按账号/日期生成，这里不写死。
const FIXED_RADARS: &[FixedRadar] = &[
    FixedRadar {
        id: "3136952023",
        base_name: "私人雷达",
        account_expected: true,
    },
    FixedRadar {
        id: "5320167908",
        base_name: "时光雷达",
        account_expected: true,
    },
    FixedRadar {
        id: "5362359247",
        base_name: "宝藏雷达",
        account_expected: true,
    },
    FixedRadar {
        id: "5300458264",
        base_name: "新歌雷达",
        account_expected: false,
    },
];

async fn radar_playlists(
    State(state): State<SharedState>,
    Query(_params): Query<ListParams>,
) -> ApiResult {
    let client = state.client.lock().await;
    // 雷达是账号听歌数据生成的，未登录直接返回 401，不做匿名兜底。
    let uid = require_login(&client).await?;

    // 首页 block 提供当日展示标题和封面；新歌雷达只在这里出现。
    let mut block_items = std::collections::HashMap::new();
    if let Ok(response) = client
        .homepage_block_page(
            &NcmQuery::new()
                .param("refresh", "false")
                .param("cursor", ""),
        )
        .await
    {
        let feed = map_home_feed(&response.body);
        if let Some(blocks) = feed.get("blocks").and_then(Value::as_array) {
            for block in blocks {
                if block.get("code").and_then(Value::as_str) != Some("HOMEPAGE_BLOCK_MGC_PLAYLIST")
                {
                    continue;
                }
                if let Some(items) = block.get("items").and_then(Value::as_array) {
                    for item in items {
                        let id = first_string(item, &["id"]);
                        if !id.is_empty() {
                            block_items.insert(id, item.clone());
                        }
                    }
                }
            }
        }
    }

    // 账号歌单提供私人雷达的当日名称；它通常不在当前账号的 MGC block 中。
    let needed_account_ids: std::collections::HashSet<&str> = FIXED_RADARS
        .iter()
        .filter(|radar| radar.account_expected && !block_items.contains_key(radar.id))
        .map(|radar| radar.id)
        .collect();
    let mut account_items = std::collections::HashMap::new();
    if !needed_account_ids.is_empty() {
        let uid_text = uid.to_string();
        let mut offset = 0i64;
        loop {
            let offset_text = offset.to_string();
            let response = client
                .user_playlist(
                    &NcmQuery::new()
                        .param("uid", &uid_text)
                        .param("limit", "1000")
                        .param("offset", &offset_text),
                )
                .await
                .map_err(ncm_error)?;
            let page = array_at(&response.body, "/playlist");
            if page.is_empty() {
                break;
            }
            let count = page.len();
            for item in page {
                let id = first_string(&item, &["id"]);
                if !id.is_empty() {
                    account_items.insert(id, map_ne_playlist(&item));
                }
            }
            offset += count as i64;
            if needed_account_ids
                .iter()
                .all(|id| account_items.contains_key(*id))
                || count < 1000
                || offset >= 2000
            {
                break;
            }
        }
    }

    let mut playlists = Vec::with_capacity(FIXED_RADARS.len());
    for radar in FIXED_RADARS {
        let block_item = block_items.get(radar.id);
        let account_item = account_items.get(radar.id);

        let mut playlist = if let Some(item) = account_item {
            item.clone()
        } else if let Some(item) = block_item {
            home_item_as_playlist(item)
        } else {
            fixed_radar_playlist(radar)
        };

        if let Some(item) = block_item {
            let title = first_string(item, &["title", "name"]);
            if !title.is_empty() {
                playlist["name"] = json!(title);
            }
            let cover = first_string(item, &["cover", "coverUrl"]);
            if !cover.is_empty() {
                playlist["cover"] = json!(cover);
            }
            let play_count = first_i64(item, &["play_count", "playCount"]).unwrap_or(0);
            if play_count > 0 {
                playlist["play_count"] = json!(play_count);
            }
            let track_count = first_i64(item, &["track_count", "trackCount"]).unwrap_or(0);
            if track_count > 0 {
                playlist["track_count"] = json!(track_count);
            }
        }

        // 列表接口缺少的封面、曲目数用详情补齐；详情的基础名不覆盖当日标题。
        let needs_detail = playlist
            .get("cover")
            .and_then(Value::as_str)
            .map_or(true, str::is_empty)
            || playlist
                .get("track_count")
                .and_then(Value::as_i64)
                .unwrap_or(0)
                == 0
            || playlist
                .get("creator")
                .and_then(Value::as_str)
                .map_or(true, str::is_empty);
        if needs_detail {
            if let Ok(response) = client
                .playlist_detail(&NcmQuery::new().param("id", radar.id))
                .await
            {
                if let Some(detail) = response.body.get("playlist") {
                    let detail_playlist = map_ne_playlist(detail);
                    for key in [
                        "cover",
                        "track_count",
                        "play_count",
                        "creator",
                        "description",
                    ] {
                        let current_empty = playlist
                            .get(key)
                            .map(|value| match value {
                                Value::String(text) => text.is_empty(),
                                Value::Number(number) => number.as_i64().unwrap_or(0) == 0,
                                _ => true,
                            })
                            .unwrap_or(true);
                        if current_empty {
                            if let Some(value) = detail_playlist.get(key) {
                                playlist[key] = value.clone();
                            }
                        }
                    }
                }
            }
        }

        if playlist
            .get("name")
            .and_then(Value::as_str)
            .unwrap_or("")
            .is_empty()
        {
            playlist["name"] = json!(radar.base_name);
        }
        playlist["id"] = json!(radar.id);
        playlist["source"] = json!("netease");
        playlist["link"] = json!(format!("https://music.163.com/playlist?id={}", radar.id));
        playlists.push(playlist);
    }

    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "playlists": playlists }
    })))
}

fn home_item_as_playlist(item: &Value) -> Value {
    let id = first_string(item, &["id"]);
    json!({
        "id": id,
        "name": first_string(item, &["title", "name"]),
        "cover": first_string(item, &["cover", "coverUrl"]),
        "track_count": first_i64(item, &["track_count", "trackCount"]).unwrap_or(0),
        "play_count": first_i64(item, &["play_count", "playCount"]).unwrap_or(0),
        "creator": "",
        "description": first_string(item, &["subtitle", "description"]),
        "source": "netease",
        "link": format!("https://music.163.com/playlist?id={id}"),
    })
}

fn fixed_radar_playlist(radar: &FixedRadar) -> Value {
    json!({
        "id": radar.id,
        "name": radar.base_name,
        "cover": "",
        "track_count": 0,
        "play_count": 0,
        "creator": "云音乐私人雷达",
        "description": "",
        "source": "netease",
        "link": format!("https://music.163.com/playlist?id={}", radar.id),
    })
}

fn now_millis() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_millis() as i64
}

fn membership_item(key: &str, label: &str, item: &Value, now: i64) -> Value {
    let level = first_i64(item, &["vipLevel", "level"]).unwrap_or(0);
    let expires_at = first_i64(item, &["expireTime", "expiresAt"]).unwrap_or(0);
    json!({
        "key": key,
        "label": label,
        "level": level,
        "active": level > 0 && expires_at > now,
        "expires_at": expires_at,
    })
}

async fn user_profile(State(state): State<SharedState>) -> ApiResult {
    let client = state.client.lock().await;
    let uid = require_login(&client).await?;
    let uid_text = uid.to_string();

    let detail = client
        .user_detail(&NcmQuery::new().param("uid", &uid_text))
        .await
        .map_err(ncm_error)?;
    let profile = detail.body.get("profile").cloned().unwrap_or(Value::Null);

    let level_response = client.user_level(&NcmQuery::new()).await.ok();
    let vip_response = client
        .vip_info(&NcmQuery::new().param("uid", &uid_text))
        .await
        .ok();
    let listen_response = client.listen_data_total(&NcmQuery::new()).await.ok();
    let now = now_millis();

    let mut memberships = Vec::new();
    if let Some(data) = vip_response
        .as_ref()
        .and_then(|value| value.body.get("data"))
    {
        for (key, label) in [
            ("associator", "黑胶VIP"),
            ("musicPackage", "音乐包"),
            ("familyVip", "家庭VIP"),
        ] {
            if let Some(item) = data.get(key) {
                let membership = membership_item(key, label, item, now);
                if membership.get("level").and_then(Value::as_i64).unwrap_or(0) > 0
                    || membership
                        .get("expires_at")
                        .and_then(Value::as_i64)
                        .unwrap_or(0)
                        > 0
                {
                    memberships.push(membership);
                }
            }
        }
    }

    let level = level_response
        .as_ref()
        .and_then(|value| value.body.pointer("/data/level"))
        .and_then(Value::as_i64)
        .or_else(|| detail.body.get("level").and_then(Value::as_i64))
        .unwrap_or(0);
    let listen_seconds = listen_response
        .as_ref()
        .and_then(|value| value.body.pointer("/data/totalDuration"))
        .and_then(Value::as_i64)
        .unwrap_or(0);

    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "uid": uid,
            "nickname": first_string(&profile, &["nickname"]),
            "avatar_url": normalize_https(&first_string(&profile, &["avatarUrl"])),
            "signature": first_string(&profile, &["signature"]),
            "vip_type": first_i64(&profile, &["vipType"]).unwrap_or(0),
            "user_type": first_i64(&profile, &["userType"]).unwrap_or(0),
            "level": level,
            "follows": first_i64(&profile, &["follows"]).unwrap_or(0),
            "followeds": first_i64(&profile, &["followeds"]).unwrap_or(0),
            "listen_songs": detail.body.get("listenSongs").and_then(Value::as_i64).unwrap_or(0),
            "listen_seconds": listen_seconds,
            "create_days": detail.body.get("createDays").and_then(Value::as_i64).unwrap_or(0),
            "memberships": memberships,
        }
    })))
}

async fn recent_songs(
    State(state): State<SharedState>,
    Query(params): Query<ListParams>,
) -> ApiResult {
    let limit = params.limit.unwrap_or(100).clamp(1, 100).to_string();
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .record_recent_song(&NcmQuery::new().param("limit", &limit))
        .await
        .map_err(ncm_error)?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "songs": map_recent_songs(&response.body) }
    })))
}

async fn recent_playlists(
    State(state): State<SharedState>,
    Query(params): Query<ListParams>,
) -> ApiResult {
    let limit = params.limit.unwrap_or(50).clamp(1, 100).to_string();
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .record_recent_playlist(&NcmQuery::new().param("limit", &limit))
        .await
        .map_err(ncm_error)?;
    let data = response.body.get("data").unwrap_or(&Value::Null);
    let playlists = array_at(data, "/list")
        .into_iter()
        .filter_map(|entry| entry.get("data").map(|item| map_ne_playlist(item)))
        .collect::<Vec<_>>();
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "playlists": playlists }
    })))
}

async fn recent_artists(
    State(state): State<SharedState>,
    Query(params): Query<ListParams>,
) -> ApiResult {
    let limit = params.limit.unwrap_or(100).clamp(1, 200).to_string();
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .record_recent_song(&NcmQuery::new().param("limit", &limit))
        .await
        .map_err(ncm_error)?;
    let songs = songs_at(
        &response.body,
        &["/data/list", "/data/songs", "/list", "/songs", "/data"],
    );
    let mut order: Vec<(String, String, String, i64)> = Vec::new();
    let mut index: std::collections::HashMap<String, usize> = std::collections::HashMap::new();
    for entry in songs {
        let song = entry
            .get("song")
            .or_else(|| entry.get("songInfo"))
            .or_else(|| entry.get("data"))
            .unwrap_or(&entry);
        let artists = song
            .get("ar")
            .or_else(|| song.get("artists"))
            .and_then(Value::as_array)
            .cloned()
            .unwrap_or_default();
        for artist in artists {
            let id = first_string(&artist, &["id"]);
            let name = first_string(&artist, &["name"]);
            if name.trim().is_empty() {
                continue;
            }
            let cover = normalize_https(&first_string(
                &artist,
                &["picUrl", "img1v1Url", "avatar", "cover"],
            ));
            let key = if id.is_empty() {
                format!("name:{name}")
            } else {
                id.clone()
            };
            if let Some(&position) = index.get(&key) {
                order[position].3 += 1;
                if order[position].2.is_empty() && !cover.is_empty() {
                    order[position].2 = cover;
                }
                continue;
            }
            index.insert(key, order.len());
            order.push((id, name, cover, 1));
        }
    }
    let artists = order
        .into_iter()
        .take(50)
        .map(|(id, name, cover, count)| {
            json!({
                "id": id,
                "name": name,
                "cover": cover,
                "count": count,
                "source": "netease",
            })
        })
        .collect::<Vec<_>>();
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "artists": artists }
    })))
}

async fn recent_albums(
    State(state): State<SharedState>,
    Query(params): Query<ListParams>,
) -> ApiResult {
    let limit = params.limit.unwrap_or(50).clamp(1, 100).to_string();
    let client = state.client.lock().await;
    require_login(&client).await?;
    let response = client
        .record_recent_album(&NcmQuery::new().param("limit", &limit))
        .await
        .map_err(ncm_error)?;
    let data = response.body.get("data").unwrap_or(&Value::Null);
    let albums = array_at(data, "/list")
        .into_iter()
        .filter_map(|entry| entry.get("data").map(|item| map_ne_album(item)))
        .collect::<Vec<_>>();
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "albums": albums }
    })))
}

#[derive(Debug, Deserialize)]
struct ScrobbleParams {
    id: String,
    time: u32,
}

async fn user_scrobble(
    State(state): State<SharedState>,
    Query(params): Query<ScrobbleParams>,
) -> ApiResult {
    let id = params.id.trim();
    if id.is_empty() || params.time == 0 {
        return Err(api_error(
            StatusCode::BAD_REQUEST,
            "歌曲 ID 和有效的收听时长为必填项",
        ));
    }

    let client = state.client.lock().await;
    require_login(&client).await?;
    let cookie = fs::read_to_string(&state.cookie_path).map_err(|error| {
        api_error(
            StatusCode::INTERNAL_SERVER_ERROR,
            format!("读取网易云登录凭证失败: {error}"),
        )
    })?;
    let mut scrobble_client = (*client).clone();
    drop(client);
    scrobble_client.set_cookie(force_osx_cookie(&cookie));

    let options = RequestOption {
        crypto: CryptoType::Eapi,
        domain: Some("https://clientlog.music.163.com".to_string()),
        ..RequestOption::default()
    };

    let startplay_logs = json!([{
        "action": "startplay",
        "json": {
            "id": id,
            "type": "song",
            "mainsite": "1",
            "mainsiteWeb": "1",
            "content": format!("id={id}")
        }
    }]);
    let startplay_response = scrobble_client
        .request(
            "/api/feedback/weblog",
            json!({ "logs": startplay_logs.to_string() }),
            options.clone(),
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&startplay_response.body, "网易云未接受听歌记录")
    {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }

    let play_logs = json!([{
        "action": "play",
        "json": {
            "download": 0,
            "end": "playend",
            "id": id,
            "sourceId": id,
            "time": params.time,
            "type": "song",
            "wifi": 0,
            "source": "list",
            "mainsite": "1",
            "mainsiteWeb": "1",
            "content": format!("id={id}")
        }
    }]);
    let play_response = scrobble_client
        .request(
            "/api/feedback/weblog",
            json!({ "logs": play_logs.to_string() }),
            options,
        )
        .await
        .map_err(ncm_error)?;
    if let Some(message) = ncm_failure_message(&play_response.body, "网易云未接受听歌记录")
    {
        return Err(api_error(StatusCode::BAD_GATEWAY, message));
    }

    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "submitted": true }
    })))
}

fn force_osx_cookie(cookie: &str) -> String {
    let mut has_os = false;
    let mut pairs = cookie
        .split(';')
        .map(str::trim)
        .filter(|pair| !pair.is_empty())
        .map(|pair| {
            if pair
                .split_once('=')
                .is_some_and(|(key, _)| key.trim().eq_ignore_ascii_case("os"))
            {
                has_os = true;
                "os=osx".to_string()
            } else {
                pair.to_string()
            }
        })
        .collect::<Vec<_>>();
    if !has_os {
        pairs.push("os=osx".to_string());
    }
    pairs.join("; ")
}

async fn user_playlists(
    State(state): State<SharedState>,
    Query(params): Query<ListParams>,
) -> ApiResult {
    let client = state.client.lock().await;
    let status = match client.login_status(&NcmQuery::new()).await {
        Ok(response) => response,
        Err(_) => return Ok(empty_playlists()),
    };
    let Some(uid) = status
        .body
        .pointer("/profile/userId")
        .and_then(Value::as_i64)
    else {
        return Ok(empty_playlists());
    };
    let limit = params.limit.unwrap_or(30).clamp(1, 100);
    let page = params.page.unwrap_or(1).max(1);
    let offset = (page as i64 - 1) * limit;
    let uid_text = uid.to_string();
    let kind = params.kind.as_deref().unwrap_or("all");
    let upstream_limit = if kind == "all" { limit } else { 500 };
    let upstream_offset = if kind == "all" { offset } else { 0 };
    let limit_text = upstream_limit.to_string();
    let offset_text = upstream_offset.to_string();
    let response = client
        .user_playlist(
            &NcmQuery::new()
                .param("uid", &uid_text)
                .param("limit", &limit_text)
                .param("offset", &offset_text),
        )
        .await
        .map_err(ncm_error)?;
    let mut items = array_at(&response.body, "/playlist");
    if kind != "all" {
        items.retain(|item| {
            let subscribed = item
                .get("subscribed")
                .and_then(Value::as_bool)
                .unwrap_or_else(|| first_i64(item, &["subscribed"]).unwrap_or(0) != 0);
            let special_type = first_i64(item, &["specialType"]).unwrap_or(0);
            match kind {
                "created" => !subscribed && special_type != 5,
                "collected" => subscribed,
                "liked" => special_type == 5 && !subscribed,
                _ => true,
            }
        });
    }
    let start = if kind == "all" { 0 } else { offset as usize };
    let end = (start + limit as usize).min(items.len());
    let selected: &[Value] = if start < items.len() {
        &items[start..end]
    } else {
        &[]
    };
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "playlists": selected
                .iter()
                .map(|item| map_ne_playlist(item))
                .collect::<Vec<_>>()
        }
    })))
}

async fn recommend_playlists(
    State(state): State<SharedState>,
    Query(_params): Query<ListParams>,
) -> ApiResult {
    let client = state.client.lock().await;
    let response = client
        .personalized(&NcmQuery::new().param("limit", "20"))
        .await
        .map_err(ncm_error)?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": array_at(&response.body, "/result")
            .into_iter()
            .map(|item| map_ne_playlist(&item))
            .collect::<Vec<_>>()
    })))
}

async fn top_lists(
    State(state): State<SharedState>,
    Query(_params): Query<ListParams>,
) -> ApiResult {
    let client = state.client.lock().await;
    let response = client.toplist(&NcmQuery::new()).await.map_err(ncm_error)?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "toplists": array_at(&response.body, "/list")
                .into_iter()
                .map(|item| map_ne_toplist(&item))
                .collect::<Vec<_>>()
        }
    })))
}

async fn top_list_songs(
    State(state): State<SharedState>,
    Query(params): Query<ListParams>,
) -> ApiResult {
    let id = params
        .toplist_id
        .as_deref()
        .or(params.id.as_deref())
        .ok_or_else(|| api_error(StatusCode::BAD_REQUEST, "missing toplist id"))?;
    let client = state.client.lock().await;
    let response = client
        .playlist_detail(&NcmQuery::new().param("id", id))
        .await
        .map_err(ncm_error)?;
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": {
            "songs": array_at(&response.body, "/playlist/tracks")
                .into_iter()
                .map(|item| map_ne_song(&item))
                .collect::<Vec<_>>()
        }
    })))
}

async fn hot_songs(
    State(state): State<SharedState>,
    Query(params): Query<ListParams>,
) -> ApiResult {
    let limit = params.limit.unwrap_or(20).clamp(1, 100);
    let client = state.client.lock().await;
    let response = client
        .top_song(&NcmQuery::new().param("type", "0"))
        .await
        .map_err(ncm_error)?;
    let songs = array_at(&response.body, "/data")
        .into_iter()
        .take(limit as usize)
        .map(|item| map_ne_song(&item))
        .collect::<Vec<_>>();
    Ok(Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "songs": songs }
    })))
}

fn empty_playlists() -> Json<Value> {
    Json(json!({
        "code": 200,
        "msg": "ok",
        "data": { "playlists": [] }
    }))
}

fn array_at(value: &Value, path: &str) -> Vec<Value> {
    value
        .pointer(path)
        .and_then(Value::as_array)
        .cloned()
        .unwrap_or_default()
}

fn map_listen_snapshot(data: &Value) -> Value {
    let distribution = data
        .get("listenTimeDistributionBlock")
        .unwrap_or(&Value::Null);
    let daily = array_at(distribution, "/durationDetails")
        .into_iter()
        .map(|item| {
            json!({
                "period": first_string(&item, &["period"]),
                "duration": first_i64(&item, &["duration"]).unwrap_or(0),
                "podcast_duration": first_i64(&item, &["podcastDuration"]).unwrap_or(0),
                "audiobook_duration": first_i64(&item, &["audiobookDuration"]).unwrap_or(0),
                "reach_limit": item.get("reachLimit").and_then(Value::as_bool).unwrap_or(false),
            })
        })
        .collect::<Vec<_>>();
    let today = data.get("weekTodayListenBlock").unwrap_or(&Value::Null);
    let cover_urls = array_at(today, "/coverUrls")
        .into_iter()
        .filter_map(|item| item.as_str().map(normalize_https))
        .collect::<Vec<_>>();
    let friends = array_at(data, "/weekFriendsListenBlock/friendListenRecords")
        .into_iter()
        .map(|item| {
            json!({
                "user_id": first_string(&item, &["userId"]),
                "username": first_string(&item, &["username"]),
                "avatar_url": normalize_https(&first_string(&item, &["userAvatar"])),
                "song_id": first_string(&item, &["songId"]),
                "song_name": first_string(&item, &["songName"]),
                "song_cover": normalize_https(&first_string(&item, &["songPicUrl"])),
                "artist_name": first_string(&item, &["artistName"]),
                "artist_cover": normalize_https(&first_string(&item, &["artistPicUrl"])),
                "latest_listen_time": first_i64(&item, &["latestListenTime"]).unwrap_or(0),
            })
        })
        .collect::<Vec<_>>();
    json!({
        "type": first_string(data, &["type"]),
        "start_time": first_i64(data, &["startTime"]).unwrap_or(0),
        "end_time": first_i64(data, &["endTime"]).unwrap_or(0),
        "play_duration": first_i64(distribution, &["playDuration"]).unwrap_or(0),
        "listen_days": first_i64(distribution, &["listenDays"]).unwrap_or(0),
        "daily": daily,
        "song_count": first_i64(today, &["songCount"]).unwrap_or(0),
        "red_count": first_i64(today, &["redCount"]).unwrap_or(0),
        "cover_urls": cover_urls,
        "friends": friends,
    })
}

fn map_search_body(body: &Value) -> Value {
    let result = body.get("result").unwrap_or(body);
    let mut data = serde_json::Map::new();
    if let Some(songs) = result.get("songs").and_then(Value::as_array) {
        data.insert(
            "songs".to_string(),
            Value::Array(songs.iter().map(map_ne_song).collect()),
        );
    }
    if let Some(playlists) = result.get("playlists").and_then(Value::as_array) {
        data.insert(
            "playlists".to_string(),
            Value::Array(playlists.iter().map(map_ne_playlist).collect()),
        );
    }
    if let Some(albums) = result.get("albums").and_then(Value::as_array) {
        data.insert(
            "albums".to_string(),
            Value::Array(albums.iter().map(map_ne_album).collect()),
        );
    }
    if let Some(artists) = result.get("artists").and_then(Value::as_array) {
        data.insert(
            "artists".to_string(),
            Value::Array(artists.iter().map(map_ne_artist).collect()),
        );
    }
    if let Some(users) = result
        .get("userprofiles")
        .or_else(|| result.get("users"))
        .and_then(Value::as_array)
    {
        data.insert(
            "users".to_string(),
            Value::Array(users.iter().map(map_ne_user).collect()),
        );
    }
    Value::Object(data)
}

fn map_ne_song(song: &Value) -> Value {
    let id = first_value(song, &["id"]);
    let name = first_string(song, &["name"]);
    let artist_items = song.get("ar").or_else(|| song.get("artists"));
    let artists = artist_items
        .and_then(Value::as_array)
        .map(|items| {
            items
                .iter()
                .filter_map(|item| item.get("name").and_then(Value::as_str))
                .collect::<Vec<_>>()
                .join("/")
        })
        .unwrap_or_default();
    let artist_id = artist_items
        .and_then(Value::as_array)
        .and_then(|items| items.first())
        .and_then(|item| item.get("id"))
        .map(value_string)
        .unwrap_or_default();
    let album = song.get("al").or_else(|| song.get("album"));
    let album_name = album
        .and_then(|value| value.get("name"))
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    let album_id = album
        .and_then(|value| value.get("id"))
        .map(value_string)
        .unwrap_or_default();
    let cover = album
        .and_then(|value| value.get("picUrl"))
        .and_then(Value::as_str)
        .map(normalize_https)
        .unwrap_or_default();
    let dt = first_i64(song, &["dt", "duration"]).unwrap_or(0);
    let duration = if dt > 1000 { dt / 1000 } else { dt };
    let quality = song
        .get("h")
        .or_else(|| song.get("m"))
        .or_else(|| song.get("l"));
    let bitrate = quality
        .and_then(|value| value.get("br"))
        .and_then(Value::as_i64)
        .map(|value| value / 1000)
        .unwrap_or(0);
    let size = quality
        .and_then(|value| value.get("size"))
        .and_then(Value::as_i64)
        .unwrap_or(0);
    let fee = first_i64(song, &["fee"])
        .or_else(|| song.pointer("/privilege/fee").and_then(Value::as_i64))
        .unwrap_or(0);
    let platform_id = value_string(&id);
    json!({
        "id": platform_id,
        "name": name,
        "artist": artists,
        "artist_id": artist_id,
        "album": album_name,
        "album_id": album_id,
        "duration": duration,
        "size": size,
        "bitrate": bitrate,
        "source": "netease",
        "cover": cover,
        "link": format!("https://music.163.com/song?id={}", value_string(&id)),
        "is_vip": fee == 1 || fee == 4,
        "extra": {
            "platformId": value_string(&id),
            "songId": value_string(&id),
            "source": "netease",
        }
    })
}

fn map_ne_intelligence_song(item: &Value) -> Value {
    let Some(mut song_info) = item.get("songInfo").and_then(Value::as_object).cloned() else {
        return map_ne_song(item);
    };

    if song_info
        .get("id")
        .map(value_string)
        .unwrap_or_default()
        .is_empty()
    {
        if let Some(id) = item.get("id") {
            song_info.insert("id".to_string(), id.clone());
        }
    }

    map_ne_song(&Value::Object(song_info))
}

fn map_recent_songs(body: &Value) -> Vec<Value> {
    songs_at(
        body,
        &["/data/list", "/data/songs", "/list", "/songs", "/data"],
    )
    .into_iter()
    .map(|entry| {
        let song = entry
            .get("song")
            .or_else(|| entry.get("songInfo"))
            .or_else(|| entry.get("data"))
            .unwrap_or(&entry);
        map_ne_song(song)
    })
    .collect()
}

fn map_ne_artist(item: &Value) -> Value {
    let aliases = item
        .get("alias")
        .and_then(Value::as_array)
        .map(|items| {
            items
                .iter()
                .filter_map(Value::as_str)
                .filter(|value| !value.trim().is_empty())
                .map(str::to_string)
                .collect::<Vec<_>>()
        })
        .unwrap_or_default();
    json!({
        "id": first_string(item, &["id"]),
        "name": first_string(item, &["name"]),
        "cover": normalize_https(&first_string(item, &["picUrl", "img1v1Url", "cover"])),
        "avatar": normalize_https(&first_string(item, &["avatar", "img1v1Url", "picUrl"])),
        "alias": aliases,
        "trans_names": item.get("transNames").and_then(Value::as_array).cloned().unwrap_or_default(),
        "identities": item.get("identities").and_then(Value::as_array).cloned().unwrap_or_default(),
        "identify_tag": item.get("identifyTag").cloned().unwrap_or(Value::Null),
        "brief_desc": first_string(item, &["briefDesc", "brief_desc"]),
        "album_count": first_i64(item, &["albumSize", "album_count"]).unwrap_or(0),
        "track_count": first_i64(item, &["musicSize", "track_count"]).unwrap_or(0),
        "mv_count": first_i64(item, &["mvSize", "mv_count"]).unwrap_or(0),
        "source": "netease",
    })
}

fn map_ne_artist_album(item: &Value) -> Value {
    json!({
        "id": first_string(item, &["id"]),
        "name": first_string(item, &["name"]),
        "cover": normalize_https(&first_string(item, &["picUrl", "blurPicUrl", "cover"])),
        "type": first_string(item, &["type", "albumType"]),
        "sub_type": first_string(item, &["subType", "sub_type"]),
        "size": first_i64(item, &["size", "trackCount"]).unwrap_or(0),
        "publish_time": first_i64(item, &["publishTime", "publish_time"]).unwrap_or(0),
        "company": first_string(item, &["company"]),
        "source": "netease",
    })
}

fn map_ne_user(item: &Value) -> Value {
    json!({
        "id": first_string(item, &["userId", "id"]),
        "nickname": first_string(item, &["nickname", "name"]),
        "avatar_url": normalize_https(&first_string(item, &["avatarUrl", "avatar_url"])),
        "signature": first_string(item, &["signature"]),
        "follows": first_i64(item, &["follows"]).unwrap_or(0),
        "followeds": first_i64(item, &["followeds"]).unwrap_or(0),
        "user_type": first_i64(item, &["userType", "user_type"]).unwrap_or(0),
        "playlist_count": first_i64(item, &["playlistCount", "playlist_count"]).unwrap_or(0),
        "source": "netease",
    })
}

fn map_ne_playlist(item: &Value) -> Value {
    json!({
        "id": first_string(item, &["id"]),
        "name": first_string(item, &["name", "title"]),
        "cover": normalize_https(
            &first_string(item, &["coverImgUrl", "coverUrl", "picUrl", "pic"])
        ),
        "track_count": first_i64(item, &["trackCount", "songCount", "songnum"]).unwrap_or(0),
        "play_count": first_i64(item, &["playCount", "playcount", "listennum"]).unwrap_or(0),
        "creator": item.pointer("/creator/nickname")
            .and_then(Value::as_str)
            .unwrap_or(""),
        "creator_id": item.pointer("/creator/userId").map(value_string).unwrap_or_default(),
        "special_type": first_i64(item, &["specialType", "special_type"]).unwrap_or(0),
        "subscribed": item.get("subscribed").and_then(Value::as_bool),
        "description": first_string(item, &["description", "desc"]),
        "source": "netease",
        "link": format!("https://music.163.com/playlist?id={}", first_string(item, &["id"])),
    })
}

fn map_ne_album(item: &Value) -> Value {
    json!({
        "id": first_string(item, &["id"]),
        "name": first_string(item, &["name"]),
        "cover": normalize_https(
            &first_string(item, &["picUrl", "coverImgUrl", "coverUrl", "blurPicUrl"])
        ),
        "track_count": first_i64(item, &["trackCount", "size", "songCount"]).unwrap_or(0),
        "play_count": 0,
        "creator": item
            .pointer("/artist/name")
            .or_else(|| item.pointer("/artists/0/name"))
            .and_then(Value::as_str)
            .unwrap_or(""),
        "description": first_string(item, &["description"]),
        "source": "netease",
    })
}

fn map_ne_toplist(item: &Value) -> Value {
    json!({
        "id": first_string(item, &["id"]),
        "name": first_string(item, &["name"]),
        "cover": normalize_https(
            &first_string(item, &["coverImgUrl", "picUrl", "coverUrl"])
        ),
        "description": first_string(item, &["description"]),
        "update_frequency": first_string(item, &["updateFrequency"]),
        "track_count": first_i64(item, &["trackCount", "songCount"]).unwrap_or(0),
        "play_count": first_i64(item, &["playCount", "playcount"]).unwrap_or(0),
        "source": "netease",
    })
}

fn first_value(value: &Value, keys: &[&str]) -> Value {
    for key in keys {
        if let Some(item) = value.get(*key) {
            return item.clone();
        }
    }
    Value::Null
}

fn value_string(value: &Value) -> String {
    match value {
        Value::String(text) => text.clone(),
        Value::Number(number) => number.to_string(),
        _ => String::new(),
    }
}

fn first_string(value: &Value, keys: &[&str]) -> String {
    for key in keys {
        if let Some(item) = value.get(*key) {
            let result = value_string(item);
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

/// 网易云首页等个性化内容只对真实登录账号开放。
/// 注意：`has_cookie` 或本地存在 cookies.json 都不足以判断账号，
/// 必须由 `/login/status` 返回 `profile.userId`。
async fn require_login(client: &ApiClient) -> Result<i64, (StatusCode, Json<Value>)> {
    let response = client
        .login_status(&NcmQuery::new())
        .await
        .map_err(ncm_error)?;
    response
        .body
        .pointer("/profile/userId")
        .and_then(Value::as_i64)
        .ok_or_else(|| api_error(StatusCode::UNAUTHORIZED, "请先登录网易云账号"))
}

fn extract_str(value: &Value, paths: &[&str]) -> Option<String> {
    paths.iter().find_map(|path| {
        value
            .pointer(path)
            .and_then(Value::as_str)
            .map(str::trim)
            .filter(|value| !value.is_empty())
            .map(str::to_string)
    })
}

fn extract_cookie(response: &ApiResponse) -> Option<String> {
    let mut pairs = Vec::new();
    for cookie in &response.cookie {
        let pair = cookie.split(';').next().unwrap_or("").trim();
        if !pair.is_empty() {
            pairs.push(pair.to_string());
        }
    }
    if !pairs.is_empty() {
        return Some(pairs.join("; "));
    }
    response
        .body
        .get("cookie")
        .and_then(Value::as_str)
        .map(str::trim)
        .filter(|value| !value.is_empty())
        .map(str::to_string)
}

fn save_cookie(path: &Path, cookie: &str) -> Result<(), (StatusCode, Json<Value>)> {
    fs::write(path, cookie).map_err(|error| {
        api_error(
            StatusCode::INTERNAL_SERVER_ERROR,
            format!("failed to save cookies: {error}"),
        )
    })?;
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        let _ = fs::set_permissions(path, fs::Permissions::from_mode(0o600));
    }
    Ok(())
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

fn ncm_error(error: NcmError) -> (StatusCode, Json<Value>) {
    match error {
        NcmError::AuthRequired(message) => api_error(StatusCode::UNAUTHORIZED, message),
        NcmError::InvalidParam(message) => api_error(StatusCode::BAD_REQUEST, message),
        NcmError::RateLimited(message) => api_error(StatusCode::TOO_MANY_REQUESTS, message),
        NcmError::Timeout(message) => api_error(StatusCode::GATEWAY_TIMEOUT, message),
        NcmError::Api { code, msg } => {
            let status = StatusCode::from_u16(code as u16).unwrap_or(StatusCode::BAD_GATEWAY);
            api_error(status, msg)
        }
        other => api_error(StatusCode::BAD_GATEWAY, other.to_string()),
    }
}

fn ncm_failure_message(body: &Value, fallback: &str) -> Option<String> {
    let code = body.get("code")?.as_i64()?;
    if code == 200 {
        return None;
    }
    Some(
        body.get("msg")
            .and_then(Value::as_str)
            .unwrap_or(fallback)
            .to_string(),
    )
}

fn value_as_id(value: Value) -> Option<String> {
    value
        .as_str()
        .map(str::to_string)
        .or_else(|| value.as_i64().map(|id| id.to_string()))
}

fn extract_liked_song_ids(body: &Value) -> Vec<String> {
    let ids = array_at(body, "/ids");
    let ids = if ids.is_empty() {
        array_at(body, "/data/ids")
    } else {
        ids
    };
    ids.into_iter().filter_map(value_as_id).collect()
}

fn playlist_is_collected(body: &Value, id: &str) -> bool {
    array_at(body, "/playlist").iter().any(|item| {
        first_string(item, &["id"]) == id
            && item
                .get("subscribed")
                .and_then(Value::as_bool)
                .unwrap_or_else(|| first_i64(item, &["subscribed"]).unwrap_or(0) != 0)
    })
}

fn album_subscription_status(body: &Value) -> Option<bool> {
    let data = body.get("data").unwrap_or(body);
    data.get("isSub")
        .and_then(Value::as_bool)
        .or_else(|| first_i64(data, &["isSub"]).map(|value| value != 0))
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
    use serde_json::json;

    #[test]
    fn maps_home_feed_blocks_and_resources() {
        let body = json!({
            "data": {
                "cursor": "next-page",
                "blocks": [
                    {
                        "blockCode": "HOMEPAGE_BLOCK_MGC_PLAYLIST",
                        "showType": "HOMEPAGE_SLIDE_PLAYLIST",
                        "uiElement": {"subTitle": {"title": "网易云音乐的雷达歌单"}},
                        "creatives": [
                            {
                                "uiElement": {"mainTitle": {"title": ""}},
                                "resources": [
                                    {
                                        "resourceType": "list",
                                        "resourceId": "123",
                                        "uiElement": {
                                            "mainTitle": {"title": "华语私人雷达"},
                                            "subTitle": {"title": "每日更新"},
                                            "image": {"imageUrl": "http://example.com/cover.jpg"}
                                        },
                                        "resourceExtInfo": {"playCount": 42, "songCount": 30}
                                    }
                                ]
                            }
                        ]
                    }
                ]
            }
        });

        let mapped = map_home_feed(&body);
        assert_eq!(mapped["cursor"], "next-page");
        assert_eq!(mapped["blocks"][0]["code"], "HOMEPAGE_BLOCK_MGC_PLAYLIST");
        assert_eq!(mapped["blocks"][0]["title"], "网易云音乐的雷达歌单");
        assert_eq!(mapped["blocks"][0]["items"][0]["kind"], "list");
        assert_eq!(mapped["blocks"][0]["items"][0]["id"], "123");
        assert_eq!(
            mapped["blocks"][0]["items"][0]["cover"],
            "https://example.com/cover.jpg"
        );
        assert_eq!(mapped["blocks"][0]["items"][0]["play_count"], 42);
    }

    #[test]
    fn detects_preview_urls_from_free_trial_info() {
        assert!(has_free_trial_info(
            &json!({"freeTrialInfo": {"start": 0, "end": 30000}})
        ));
        assert!(!has_free_trial_info(&json!({"freeTrialInfo": null})));
        assert!(!has_free_trial_info(
            &json!({"url": "https://example.com/song.mp3"})
        ));
    }

    #[test]
    fn maps_intelligence_song_info_metadata_and_wrapper_id() {
        let item = json!({
            "id": 123,
            "alg": "intelligence",
            "songInfo": {
                "name": "Song",
                "ar": [{"name": "Artist"}],
                "al": {
                    "id": 456,
                    "name": "Album",
                    "picUrl": "http://example.com/cover.jpg"
                },
                "dt": 180000
            }
        });

        let mapped = map_ne_intelligence_song(&item);

        assert_eq!(mapped["id"], "123");
        assert_eq!(mapped["name"], "Song");
        assert_eq!(mapped["artist"], "Artist");
        assert_eq!(mapped["album"], "Album");
        assert_eq!(mapped["album_id"], "456");
        assert_eq!(mapped["cover"], "https://example.com/cover.jpg");
        assert_eq!(mapped["duration"], 180);
        assert_eq!(mapped["extra"]["platformId"], "123");
    }

    #[test]
    fn maps_recent_song_list_entries() {
        let body = json!({
            "code": 200,
            "data": {
                "list": [{
                    "playTime": 1730000000000_i64,
                    "data": {
                        "id": 789,
                        "name": "Recently Played",
                        "ar": [{"name": "Artist"}],
                        "al": {
                            "id": 321,
                            "name": "Album",
                            "picUrl": "https://example.com/cover.jpg"
                        },
                        "dt": 210000
                    }
                }]
            }
        });

        let songs = map_recent_songs(&body);

        assert_eq!(songs.len(), 1);
        assert_eq!(songs[0]["id"], "789");
        assert_eq!(songs[0]["name"], "Recently Played");
        assert_eq!(songs[0]["artist"], "Artist");
        assert_eq!(songs[0]["album"], "Album");
        assert_eq!(songs[0]["cover"], "https://example.com/cover.jpg");
    }

    #[test]
    fn account_recent_songs_are_not_cached() {
        assert!(!should_cache_request(
            &Method::GET,
            "/api/v1/user/recent/songs"
        ));
        assert!(!should_cache_request(
            &Method::GET,
            "/api/v1/user/liked/songs"
        ));
        assert!(!should_cache_request(
            &Method::GET,
            "/api/v1/playlist/status"
        ));
        assert!(!should_cache_request(&Method::GET, "/api/v1/album/sublist"));
        assert!(should_cache_request(&Method::GET, "/api/v1/music/lyric"));
    }

    #[test]
    fn maps_account_favorite_status_responses() {
        assert_eq!(
            extract_liked_song_ids(&json!({"ids": [1, "2", null]})),
            vec!["1".to_string(), "2".to_string()]
        );
        assert_eq!(
            extract_liked_song_ids(&json!({"data": {"ids": [3]}})),
            vec!["3".to_string()]
        );
        assert!(playlist_is_collected(
            &json!({"playlist": [{"id": 123, "subscribed": true}]}),
            "123"
        ));
        assert!(!playlist_is_collected(
            &json!({"playlist": [{"id": 123, "subscribed": false}]}),
            "123"
        ));
        assert_eq!(
            album_subscription_status(&json!({"isSub": true})),
            Some(true)
        );
        assert_eq!(
            album_subscription_status(&json!({"data": {"isSub": 0}})),
            Some(false)
        );
        assert_eq!(album_subscription_status(&json!({})), None);
    }

    #[test]
    fn reports_netease_api_errors() {
        assert_eq!(
            ncm_failure_message(
                &json!({"code": 503, "msg": "temporarily unavailable"}),
                "fallback"
            )
            .as_deref(),
            Some("temporarily unavailable")
        );
        assert_eq!(ncm_failure_message(&json!({"code": 200}), "fallback"), None);
        assert_eq!(
            ncm_failure_message(&json!({"data": "ok"}), "fallback"),
            None
        );
    }

    #[test]
    fn scrobble_cookie_uses_osx_without_losing_authentication() {
        assert_eq!(
            force_osx_cookie("MUSIC_U=music-user; os=android"),
            "MUSIC_U=music-user; os=osx"
        );
        assert_eq!(
            force_osx_cookie("MUSIC_U=music-user"),
            "MUSIC_U=music-user; os=osx"
        );
    }
}
