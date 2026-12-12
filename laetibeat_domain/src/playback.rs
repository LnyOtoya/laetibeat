use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

use crate::TrackRef;

/// 播放来源。用于统计和 UI 区分原生/试听/LX fallback。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "snake_case")]
pub enum PlaybackOrigin {
    #[default]
    Native,
    Preview,
    LxFallback,
}

/// 音源适配器解析出的原始播放信息。
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct ResolvedAudio {
    pub url: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub quality: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub container: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub bitrate: Option<u32>,
    pub is_preview: bool,
    #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
    pub headers: BTreeMap<String, String>,
    /// 在线平台通常需要把 HTTP 升级为 HTTPS。
    #[serde(default)]
    pub enforce_https: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub expires_at_ms: Option<u64>,
    pub seekable: bool,
    pub origin: PlaybackOrigin,
    pub scrobble_eligible: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ResolutionStep {
    /// native / native_preview / lx_fallback
    pub stage: String,
    pub source_id: String,
    pub elapsed_ms: u64,
    pub ok: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error: Option<String>,
}

/// 客户端最终使用的播放计划。
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PlaybackPlan {
    pub track_ref: TrackRef,
    pub url: String,
    #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
    pub headers: BTreeMap<String, String>,
    pub origin: PlaybackOrigin,
    pub is_preview: bool,
    pub scrobble_eligible: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub quality: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub container: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub bitrate: Option<u32>,
    #[serde(default)]
    pub enforce_https: bool,
    pub seekable: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub expires_at_ms: Option<u64>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub resolution_trace: Vec<ResolutionStep>,
}

impl PlaybackPlan {
    pub fn from_audio(
        track_ref: TrackRef,
        audio: ResolvedAudio,
        resolution_trace: Vec<ResolutionStep>,
    ) -> Self {
        Self {
            track_ref,
            url: audio.url,
            headers: audio.headers,
            origin: audio.origin,
            is_preview: audio.is_preview,
            scrobble_eligible: audio.scrobble_eligible,
            quality: audio.quality,
            container: audio.container,
            bitrate: audio.bitrate,
            enforce_https: audio.enforce_https,
            seekable: audio.seekable,
            expires_at_ms: audio.expires_at_ms,
            resolution_trace,
        }
    }
}
