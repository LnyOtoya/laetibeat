use async_trait::async_trait;

use crate::{ResolvedAudio, SourceError, SourceKind, TrackMetadata};

/// 所有音源适配器实现的统一端口。
#[async_trait]
pub trait MusicSource: Send + Sync {
    fn id(&self) -> &str;

    fn name(&self) -> &str {
        self.id()
    }

    fn kind(&self) -> SourceKind;

    /// 原生解析。`metadata` 用于在线源构造 host 请求或 LX fallback。
    async fn resolve(
        &self,
        native_id: &str,
        quality: Option<&str>,
        metadata: Option<&TrackMetadata>,
    ) -> Result<ResolvedAudio, SourceError>;

    /// 该音源可映射到的 LX platform（wy/tx/kw/kg/mg）。
    fn lx_platform(&self) -> Option<&'static str> {
        None
    }

    /// 是否允许原生失败/试听时走 LX fallback。
    fn lx_fallback_enabled(&self) -> bool {
        false
    }

    /// 使用 LX 解析同平台曲目。
    async fn resolve_fallback(
        &self,
        platform: &str,
        native_id: &str,
        metadata: &TrackMetadata,
        quality: Option<&str>,
    ) -> Result<ResolvedAudio, SourceError> {
        let _ = (platform, native_id, metadata, quality);
        Err(SourceError::not_implemented(
            "LX fallback is not implemented for this source",
        ))
    }
}
