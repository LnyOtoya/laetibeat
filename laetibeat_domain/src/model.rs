use serde::{Deserialize, Serialize};

/// 音源类别。字符串值与现有 Flutter `UiTrack.source` 保持一致。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SourceKind {
    Local,
    #[serde(rename = "opensubsonic")]
    OpenSubsonic,
    Netease,
    Qq,
    Lx,
}

/// 播放解析需要的曲目元数据。
///
/// 在线源和 LX fallback 需要 title/artist/album/extra；本地和 Subsonic
/// 通常只使用 native_id，但统一传入可以避免每个调用方维护两套签名。
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct TrackMetadata {
    pub title: String,
    pub artist: String,
    pub album: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub album_id: Option<String>,
    #[serde(default)]
    pub duration_ms: u64,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub cover_url: Option<String>,
    /// 平台原始扩展字段，例如 QQ 的 mid、网易云的 extra JSON。
    #[serde(skip_serializing_if = "Option::is_none")]
    pub extra: Option<serde_json::Value>,
}
