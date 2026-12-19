//! Shared disk response cache for the embedded online hosts.
//!
//! The cache is intentionally TTL-free: entries stay valid until the user
//! clears them (pull-to-refresh / storage settings) or until the size budget
//! forces an LRU eviction. That matches the product behaviour where online
//! payloads only refresh on an explicit user action.

use std::collections::HashMap;
use std::fmt::Write as _;
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::{SystemTime, UNIX_EPOCH};

use axum::body::Body;
use axum::extract::{Request, State};
use axum::http::{Method, StatusCode};
use axum::middleware::Next;
use axum::response::{IntoResponse, Response};
use axum::Json;
use md5::{Digest, Md5};
use serde_json::Value;
use tokio::sync::Mutex;
use tracing::warn;

/// Per-host response cache budget. Can be overridden with
/// `LAETIBEAT_MUSICAPI_CACHE_MB`.
const DEFAULT_MAX_BYTES: u64 = 128 * 1024 * 1024;
/// Evict down to this percentage so a burst of writes does not trigger an
/// eviction pass on every single request.
const EVICT_TARGET_PERCENT: u64 = 90;
/// Matches the body limit used by the hosts.
const MAX_RESPONSE_BYTES: usize = 16 * 1024 * 1024;
/// Bump when host response normalization changes so cached payloads written by
/// an older host version are bypassed instead of being served stale.
const CACHE_FORMAT_VERSION: &str = "v1";

struct Entry {
    size: u64,
    last_access: u64,
}

struct Inner {
    loaded: bool,
    entries: HashMap<String, Entry>,
    total_bytes: u64,
}

/// A bounded, LRU-evicting disk cache keyed by an arbitrary string.
pub struct DiskCache {
    dir: PathBuf,
    max_bytes: u64,
    inner: Mutex<Inner>,
}

impl DiskCache {
    pub fn new(dir: impl Into<PathBuf>) -> Self {
        Self::with_max_bytes(dir, default_max_bytes())
    }

    pub fn with_max_bytes(dir: impl Into<PathBuf>, max_bytes: u64) -> Self {
        Self {
            dir: dir.into(),
            max_bytes: max_bytes.max(1),
            inner: Mutex::new(Inner {
                loaded: false,
                entries: HashMap::new(),
                total_bytes: 0,
            }),
        }
    }

    pub fn max_bytes(&self) -> u64 {
        self.max_bytes
    }

    pub fn dir(&self) -> &Path {
        &self.dir
    }

    async fn ensure_loaded(&self) {
        let mut inner = self.inner.lock().await;
        if inner.loaded {
            return;
        }
        inner.loaded = true;
        let Ok(mut reader) = tokio::fs::read_dir(&self.dir).await else {
            return;
        };
        while let Ok(Some(entry)) = reader.next_entry().await {
            let path = entry.path();
            let Some(name) = path
                .file_name()
                .and_then(|name| name.to_str())
                .map(str::to_string)
            else {
                continue;
            };
            if name.ends_with(".tmp") {
                let _ = tokio::fs::remove_file(&path).await;
                continue;
            }
            if !name.ends_with(".json") {
                continue;
            }
            let Ok(metadata) = entry.metadata().await else {
                continue;
            };
            if !metadata.is_file() {
                continue;
            }
            let size = metadata.len();
            let last_access = metadata
                .modified()
                .ok()
                .and_then(|time| time.duration_since(UNIX_EPOCH).ok())
                .map(|duration| duration.as_millis() as u64)
                .unwrap_or(0);
            inner.total_bytes = inner.total_bytes.saturating_add(size);
            inner.entries.insert(name, Entry { size, last_access });
        }
    }

    fn path_for(&self, key: &str) -> (String, PathBuf) {
        let name = file_name(key);
        let path = self.dir.join(&name);
        (name, path)
    }

    pub async fn get(&self, key: &str) -> Option<Vec<u8>> {
        self.ensure_loaded().await;
        let (name, path) = self.path_for(key);
        let bytes = match tokio::fs::read(&path).await {
            Ok(bytes) => bytes,
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => {
                let mut inner = self.inner.lock().await;
                if let Some(old) = inner.entries.remove(&name) {
                    inner.total_bytes = inner.total_bytes.saturating_sub(old.size);
                }
                return None;
            }
            Err(error) => {
                warn!("cache read {} failed: {error}", path.display());
                return None;
            }
        };
        touch(&path);
        let now = now_ms();
        let size = bytes.len() as u64;
        let mut inner = self.inner.lock().await;
        if let Some(entry) = inner.entries.get_mut(&name) {
            entry.size = size;
            entry.last_access = now;
        } else {
            inner.total_bytes = inner.total_bytes.saturating_add(size);
            inner.entries.insert(
                name,
                Entry {
                    size,
                    last_access: now,
                },
            );
        }
        Some(bytes)
    }

    pub async fn put(&self, key: &str, bytes: &[u8]) {
        self.ensure_loaded().await;
        if tokio::fs::create_dir_all(&self.dir).await.is_err() {
            return;
        }
        let (name, path) = self.path_for(key);
        let tmp = self.dir.join(format!("{name}.{}.tmp", unique_suffix()));
        if let Err(error) = tokio::fs::write(&tmp, bytes).await {
            warn!("cache write {} failed: {error}", tmp.display());
            let _ = tokio::fs::remove_file(&tmp).await;
            return;
        }
        // Windows cannot rename over an existing file.
        if let Err(error) = tokio::fs::remove_file(&path).await {
            if error.kind() != std::io::ErrorKind::NotFound {
                warn!("cache replace {} failed: {error}", path.display());
            }
        }
        if let Err(error) = tokio::fs::rename(&tmp, &path).await {
            warn!("cache rename {} failed: {error}", tmp.display());
            let _ = tokio::fs::remove_file(&tmp).await;
            return;
        }

        let size = bytes.len() as u64;
        let now = now_ms();
        let mut inner = self.inner.lock().await;
        if let Some(old) = inner.entries.insert(
            name,
            Entry {
                size,
                last_access: now,
            },
        ) {
            inner.total_bytes = inner.total_bytes.saturating_sub(old.size);
        }
        inner.total_bytes = inner.total_bytes.saturating_add(size);
        self.evict_locked(&mut inner).await;
    }

    pub async fn remove(&self, key: &str) {
        self.ensure_loaded().await;
        let (name, path) = self.path_for(key);
        let _ = tokio::fs::remove_file(&path).await;
        let mut inner = self.inner.lock().await;
        if let Some(old) = inner.entries.remove(&name) {
            inner.total_bytes = inner.total_bytes.saturating_sub(old.size);
        }
    }

    pub async fn clear(&self) {
        if let Err(error) = tokio::fs::remove_dir_all(&self.dir).await {
            if error.kind() != std::io::ErrorKind::NotFound {
                warn!("cache clear {} failed: {error}", self.dir.display());
            }
        }
        if let Err(error) = tokio::fs::create_dir_all(&self.dir).await {
            warn!("cache recreate {} failed: {error}", self.dir.display());
        }
        let mut inner = self.inner.lock().await;
        inner.entries.clear();
        inner.total_bytes = 0;
        inner.loaded = true;
    }

    pub async fn stats(&self) -> (usize, u64) {
        self.ensure_loaded().await;
        let inner = self.inner.lock().await;
        (inner.entries.len(), inner.total_bytes)
    }

    async fn evict_locked(&self, inner: &mut Inner) {
        if inner.total_bytes <= self.max_bytes {
            return;
        }
        let target = self.max_bytes.saturating_mul(EVICT_TARGET_PERCENT) / 100;
        let mut items: Vec<(String, Entry)> = inner.entries.drain().collect();
        items.sort_by_key(|(_, entry)| entry.last_access);
        let mut total = inner.total_bytes;
        for (name, entry) in items {
            if total <= target {
                inner.entries.insert(name, entry);
                continue;
            }
            let path = self.dir.join(&name);
            match tokio::fs::remove_file(&path).await {
                Ok(()) => {
                    total = total.saturating_sub(entry.size);
                }
                Err(error) if error.kind() == std::io::ErrorKind::NotFound => {
                    total = total.saturating_sub(entry.size);
                }
                Err(error) => {
                    warn!("cache evict {} failed: {error}", path.display());
                    inner.entries.insert(name, entry);
                }
            }
        }
        inner.total_bytes = total;
    }
}

/// Predicate deciding whether a GET response should be cached. The query is
/// provided so hosts can skip mutable virtual ids (for example `id=liked`).
pub type ShouldCache = fn(&Method, &str, Option<&str>) -> bool;

pub struct CacheConfig {
    pub cache: Arc<DiskCache>,
    pub should_cache: ShouldCache,
}

/// Axum middleware that serves a cached JSON response when available and
/// stores successful JSON responses otherwise.
pub async fn cache_response(
    State(config): State<Arc<CacheConfig>>,
    request: Request,
    next: Next,
) -> Response {
    let method = request.method().clone();
    let path = request.uri().path().to_string();
    let query = request.uri().query().map(str::to_string);
    if !(config.should_cache)(&method, &path, query.as_deref()) {
        return next.run(request).await;
    }

    let key = format!(
        "{CACHE_FORMAT_VERSION}:{path}?{}",
        query.as_deref().unwrap_or("")
    );
    if let Some(bytes) = config.cache.get(&key).await {
        match serde_json::from_slice::<Value>(&bytes) {
            Ok(value) => return (StatusCode::OK, Json(value)).into_response(),
            Err(_) => config.cache.remove(&key).await,
        }
    }

    let response = next.run(request).await;
    if !response.status().is_success() {
        return response;
    }
    let (parts, body) = response.into_parts();
    match axum::body::to_bytes(body, MAX_RESPONSE_BYTES).await {
        Ok(bytes) => {
            if serde_json::from_slice::<Value>(&bytes).is_ok() {
                config.cache.put(&key, &bytes).await;
            }
            Response::from_parts(parts, Body::from(bytes))
        }
        Err(error) => (
            StatusCode::INTERNAL_SERVER_ERROR,
            Json(serde_json::json!({
                "code": 500,
                "msg": format!("response body read failed: {error}"),
            })),
        )
            .into_response(),
    }
}

fn now_ms() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|duration| duration.as_millis() as u64)
        .unwrap_or(0)
}

fn unique_suffix() -> String {
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|duration| duration.as_nanos())
        .unwrap_or(0);
    format!("{}.{}", std::process::id(), nanos)
}

fn file_name(key: &str) -> String {
    let digest = Md5::digest(key.as_bytes());
    let mut name = String::with_capacity(37);
    for &byte in digest.iter() {
        let _ = write!(name, "{byte:02x}");
    }
    name.push_str(".json");
    name
}

fn touch(path: &Path) {
    if let Ok(file) = std::fs::OpenOptions::new().write(true).open(path) {
        let _ = file.set_modified(SystemTime::now());
    }
}

fn default_max_bytes() -> u64 {
    std::env::var("LAETIBEAT_MUSICAPI_CACHE_MB")
        .ok()
        .and_then(|value| value.trim().parse::<u64>().ok())
        .filter(|mb| *mb > 0)
        .map(|mb| mb.saturating_mul(1024 * 1024))
        .unwrap_or(DEFAULT_MAX_BYTES)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn file_name_is_stable_and_bounded() {
        let name = file_name("/api/v1/home/feed?");
        assert_eq!(name.len(), 37);
        assert!(name.ends_with(".json"));
        assert_eq!(name, file_name("/api/v1/home/feed?"));
        assert_ne!(name, file_name("/api/v1/home/feed?x=1"));
    }

    #[tokio::test]
    async fn evicts_least_recently_used_entries() {
        let dir = std::env::temp_dir().join(format!(
            "laetibeat-host-cache-test-{}-{}",
            std::process::id(),
            now_ms()
        ));
        let cache = DiskCache::with_max_bytes(dir.clone(), 40);
        cache.put("a", b"0123456789").await;
        std::thread::sleep(std::time::Duration::from_millis(5));
        cache.put("b", b"0123456789").await;
        std::thread::sleep(std::time::Duration::from_millis(5));
        cache.put("c", b"0123456789").await;
        std::thread::sleep(std::time::Duration::from_millis(5));
        cache.put("d", b"0123456789").await;
        // Reading "a" makes it newer than "b".
        std::thread::sleep(std::time::Duration::from_millis(5));
        assert!(cache.get("a").await.is_some());
        std::thread::sleep(std::time::Duration::from_millis(5));
        cache.put("e", b"0123456789").await;

        let (_, bytes) = cache.stats().await;
        assert!(bytes <= 40, "cache should stay under its budget: {bytes}");
        assert!(cache.get("a").await.is_some());
        assert!(cache.get("e").await.is_some());
        let _ = tokio::fs::remove_dir_all(&dir).await;
    }
}
