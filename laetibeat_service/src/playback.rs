use std::time::Instant;

use laetibeat_domain::{
    PlaybackOrigin, PlaybackPlan, ResolutionStep, ResolvedAudio, SourceError, SourceKind,
    TrackMetadata, TrackRef,
};

use crate::SourceRegistry;

#[derive(Debug, Clone, Copy)]
pub struct PlaybackOptions {
    /// 用户设置里的“LX 后备”开关。
    pub allow_lx_fallback: bool,
}

impl Default for PlaybackOptions {
    fn default() -> Self {
        Self {
            allow_lx_fallback: true,
        }
    }
}

/// 统一播放解析。
///
/// 行为以现有 Flutter 实现为准：
/// - 在线源失败：登录/未配置错误不 fallback；其他错误在开关开启时尝试 LX
/// - 原生返回试听：开关开启时尝试 LX；开关关闭时返回试听
/// - 原生失败且 LX 也失败：返回原生错误（保持原行为）
/// - 试听且 LX 失败：返回 `FallbackExhausted`
pub struct PlaybackService;

impl PlaybackService {
    pub async fn resolve(
        registry: &SourceRegistry,
        track_ref: &TrackRef,
        quality: Option<&str>,
        metadata: Option<&TrackMetadata>,
        options: PlaybackOptions,
    ) -> Result<PlaybackPlan, SourceError> {
        let source = registry.get(&track_ref.source_id).ok_or_else(|| {
            SourceError::new(
                laetibeat_domain::ErrorCode::SourceNotConfigured,
                format!("source not configured: {}", track_ref.source_id),
            )
            .with_source(track_ref.source_id.clone())
        })?;

        let mut resolution_trace = Vec::new();

        let primary_started = Instant::now();
        match source
            .resolve(&track_ref.native_id, quality, metadata)
            .await
        {
            Ok(mut audio) => {
                let stage = if audio.is_preview {
                    "native_preview"
                } else {
                    "native"
                };
                resolution_trace.push(ResolutionStep {
                    stage: stage.to_string(),
                    source_id: source.id().to_string(),
                    elapsed_ms: primary_started.elapsed().as_millis() as u64,
                    ok: true,
                    error: None,
                });

                if audio.is_preview {
                    if options.allow_lx_fallback && source.lx_fallback_enabled() {
                        let fallback_started = Instant::now();
                        match resolve_with_lx(registry, &source, track_ref, metadata, quality).await
                        {
                            Ok((lx, fallback_audio)) => {
                                resolution_trace.push(ResolutionStep {
                                    stage: "lx_fallback".to_string(),
                                    source_id: lx.id().to_string(),
                                    elapsed_ms: fallback_started.elapsed().as_millis() as u64,
                                    ok: true,
                                    error: None,
                                });
                                return Ok(PlaybackPlan::from_audio(
                                    track_ref.clone(),
                                    fallback_audio,
                                    resolution_trace,
                                ));
                            }
                            Err(fallback_error) => {
                                resolution_trace.push(ResolutionStep {
                                    stage: "lx_fallback".to_string(),
                                    source_id: registry
                                        .first_of_kind(SourceKind::Lx)
                                        .map(|source| source.id().to_string())
                                        .unwrap_or_default(),
                                    elapsed_ms: fallback_started.elapsed().as_millis() as u64,
                                    ok: false,
                                    error: Some(fallback_error.message.clone()),
                                });
                                return Err(SourceError::fallback_exhausted(format!(
                                    "primary returned preview; LX fallback failed: {}",
                                    fallback_error.message
                                ))
                                .with_source(track_ref.source_id.clone()));
                            }
                        }
                    }

                    audio.origin = PlaybackOrigin::Preview;
                    audio.scrobble_eligible = false;
                    return Ok(PlaybackPlan::from_audio(
                        track_ref.clone(),
                        audio,
                        resolution_trace,
                    ));
                }

                Ok(PlaybackPlan::from_audio(
                    track_ref.clone(),
                    audio,
                    resolution_trace,
                ))
            }
            Err(primary_error) => {
                resolution_trace.push(ResolutionStep {
                    stage: "native".to_string(),
                    source_id: source.id().to_string(),
                    elapsed_ms: primary_started.elapsed().as_millis() as u64,
                    ok: false,
                    error: Some(primary_error.message.clone()),
                });

                // 登录/未配置错误不触发 fallback：这正是原 Flutter 里
                // `需要登录` 分支想表达、但靠字符串匹配不够可靠的部分。
                if primary_error.code.is_auth_or_config() {
                    return Err(primary_error);
                }

                if options.allow_lx_fallback && source.lx_fallback_enabled() {
                    let fallback_started = Instant::now();
                    match resolve_with_lx(registry, &source, track_ref, metadata, quality).await {
                        Ok((lx, fallback_audio)) => {
                            resolution_trace.push(ResolutionStep {
                                stage: "lx_fallback".to_string(),
                                source_id: lx.id().to_string(),
                                elapsed_ms: fallback_started.elapsed().as_millis() as u64,
                                ok: true,
                                error: None,
                            });
                            return Ok(PlaybackPlan::from_audio(
                                track_ref.clone(),
                                fallback_audio,
                                resolution_trace,
                            ));
                        }
                        Err(_fallback_error) => {
                            // 原行为：LX 也失败时 rethrow 原生错误。
                            return Err(primary_error);
                        }
                    }
                }

                Err(primary_error)
            }
        }
    }
}

async fn resolve_with_lx(
    registry: &SourceRegistry,
    source: &std::sync::Arc<dyn laetibeat_domain::MusicSource>,
    track_ref: &TrackRef,
    metadata: Option<&TrackMetadata>,
    quality: Option<&str>,
) -> Result<
    (
        std::sync::Arc<dyn laetibeat_domain::MusicSource>,
        ResolvedAudio,
    ),
    SourceError,
> {
    let platform = source
        .lx_platform()
        .ok_or_else(|| SourceError::unsupported("source has no LX platform"))?;
    let metadata = metadata
        .ok_or_else(|| SourceError::invalid_request("metadata is required for LX fallback"))?;
    let lx = registry
        .first_of_kind(SourceKind::Lx)
        .ok_or_else(|| SourceError::not_found("LX source is not configured"))?;

    let mut audio = lx
        .resolve_fallback(platform, &track_ref.native_id, metadata, quality)
        .await?;
    // LX fallback 不改变曲目身份，但播放来源和统计资格要统一。
    audio.origin = PlaybackOrigin::LxFallback;
    audio.is_preview = false;
    audio.scrobble_eligible = false;
    Ok((lx, audio))
}

#[cfg(test)]
mod tests {
    use std::sync::atomic::{AtomicUsize, Ordering};
    use std::sync::Arc;

    use async_trait::async_trait;
    use laetibeat_domain::{
        ErrorCode, MusicSource, PlaybackOrigin, ResolvedAudio, SourceError, SourceKind,
        TrackMetadata, TrackRef,
    };

    use super::{PlaybackOptions, PlaybackService};
    use crate::SourceRegistry;

    struct FakeSource {
        id: &'static str,
        kind: SourceKind,
        platform: Option<&'static str>,
        fallback_enabled: bool,
        primary: Result<ResolvedAudio, SourceError>,
        fallback: Result<ResolvedAudio, SourceError>,
        fallback_calls: Arc<AtomicUsize>,
    }

    #[async_trait]
    impl MusicSource for FakeSource {
        fn id(&self) -> &str {
            self.id
        }

        fn kind(&self) -> SourceKind {
            self.kind
        }

        fn lx_platform(&self) -> Option<&'static str> {
            self.platform
        }

        fn lx_fallback_enabled(&self) -> bool {
            self.fallback_enabled
        }

        async fn resolve(
            &self,
            _native_id: &str,
            _quality: Option<&str>,
            _metadata: Option<&TrackMetadata>,
        ) -> Result<ResolvedAudio, SourceError> {
            self.primary.clone()
        }

        async fn resolve_fallback(
            &self,
            _platform: &str,
            _native_id: &str,
            _metadata: &TrackMetadata,
            _quality: Option<&str>,
        ) -> Result<ResolvedAudio, SourceError> {
            self.fallback_calls.fetch_add(1, Ordering::SeqCst);
            self.fallback.clone()
        }
    }

    fn audio(url: &str, preview: bool) -> ResolvedAudio {
        ResolvedAudio {
            url: url.to_string(),
            is_preview: preview,
            seekable: true,
            scrobble_eligible: !preview,
            ..Default::default()
        }
    }

    fn metadata() -> TrackMetadata {
        TrackMetadata {
            title: "晴天".to_string(),
            artist: "周杰伦".to_string(),
            album: "叶惠美".to_string(),
            duration_ms: 269_000,
            ..Default::default()
        }
    }

    fn source(
        id: &'static str,
        kind: SourceKind,
        platform: Option<&'static str>,
        primary: Result<ResolvedAudio, SourceError>,
        fallback: Result<ResolvedAudio, SourceError>,
        fallback_calls: Arc<AtomicUsize>,
    ) -> Arc<FakeSource> {
        Arc::new(FakeSource {
            id,
            kind,
            platform,
            fallback_enabled: true,
            primary,
            fallback,
            fallback_calls,
        })
    }

    fn registry(primary: Arc<FakeSource>, lx: Arc<FakeSource>) -> SourceRegistry {
        SourceRegistry::new(vec![primary, lx])
    }

    #[tokio::test]
    async fn native_success_returns_native_plan() {
        let calls = Arc::new(AtomicUsize::new(0));
        let primary = source(
            "netease",
            SourceKind::Netease,
            Some("wy"),
            Ok(audio("https://cdn/native.mp3", false)),
            Err(SourceError::not_implemented("not used")),
            calls.clone(),
        );
        let lx = source(
            "lx",
            SourceKind::Lx,
            None,
            Err(SourceError::not_implemented("not used")),
            Ok(audio("https://cdn/lx.mp3", false)),
            calls.clone(),
        );
        let registry = registry(primary, lx);

        let plan = PlaybackService::resolve(
            &registry,
            &TrackRef::new("netease", "1"),
            None,
            Some(&metadata()),
            PlaybackOptions::default(),
        )
        .await
        .unwrap();

        assert_eq!(plan.url, "https://cdn/native.mp3");
        assert_eq!(plan.origin, PlaybackOrigin::Native);
        assert_eq!(plan.resolution_trace.len(), 1);
        assert_eq!(plan.resolution_trace[0].stage, "native");
        assert_eq!(calls.load(Ordering::SeqCst), 0);
    }

    #[tokio::test]
    async fn network_error_falls_back_to_lx() {
        let calls = Arc::new(AtomicUsize::new(0));
        let primary = source(
            "netease",
            SourceKind::Netease,
            Some("wy"),
            Err(SourceError::unavailable("network down")),
            Err(SourceError::not_implemented("not used")),
            calls.clone(),
        );
        let lx = source(
            "lx",
            SourceKind::Lx,
            None,
            Err(SourceError::not_implemented("not used")),
            Ok(audio("https://cdn/lx.mp3", false)),
            calls.clone(),
        );
        let registry = registry(primary, lx);

        let plan = PlaybackService::resolve(
            &registry,
            &TrackRef::new("netease", "1"),
            None,
            Some(&metadata()),
            PlaybackOptions::default(),
        )
        .await
        .unwrap();

        assert_eq!(plan.url, "https://cdn/lx.mp3");
        assert_eq!(plan.origin, PlaybackOrigin::LxFallback);
        assert!(!plan.scrobble_eligible);
        let stages: Vec<_> = plan
            .resolution_trace
            .iter()
            .map(|step| step.stage.as_str())
            .collect();
        assert_eq!(stages, vec!["native", "lx_fallback"]);
        assert!(!plan.resolution_trace[0].ok);
        assert_eq!(calls.load(Ordering::SeqCst), 1);
    }

    #[tokio::test]
    async fn auth_error_does_not_trigger_lx_fallback() {
        let calls = Arc::new(AtomicUsize::new(0));
        let primary = source(
            "netease",
            SourceKind::Netease,
            Some("wy"),
            Err(SourceError::auth_required("需要登录")),
            Err(SourceError::not_implemented("not used")),
            calls.clone(),
        );
        let lx = source(
            "lx",
            SourceKind::Lx,
            None,
            Err(SourceError::not_implemented("not used")),
            Ok(audio("https://cdn/lx.mp3", false)),
            calls.clone(),
        );
        let registry = registry(primary, lx);

        let error = PlaybackService::resolve(
            &registry,
            &TrackRef::new("netease", "1"),
            None,
            Some(&metadata()),
            PlaybackOptions::default(),
        )
        .await
        .unwrap_err();

        assert_eq!(error.code, ErrorCode::SourceAuthRequired);
        assert_eq!(calls.load(Ordering::SeqCst), 0);
    }

    #[tokio::test]
    async fn preview_falls_back_to_lx_and_marks_origin() {
        let calls = Arc::new(AtomicUsize::new(0));
        let primary = source(
            "qq",
            SourceKind::Qq,
            Some("tx"),
            Ok(audio("https://cdn/preview.mp3", true)),
            Err(SourceError::not_implemented("not used")),
            calls.clone(),
        );
        let lx = source(
            "lx",
            SourceKind::Lx,
            None,
            Err(SourceError::not_implemented("not used")),
            Ok(audio("https://cdn/lx-full.mp3", false)),
            calls.clone(),
        );
        let registry = registry(primary, lx);

        let plan = PlaybackService::resolve(
            &registry,
            &TrackRef::new("qq", "1"),
            None,
            Some(&metadata()),
            PlaybackOptions::default(),
        )
        .await
        .unwrap();

        assert_eq!(plan.origin, PlaybackOrigin::LxFallback);
        assert!(!plan.is_preview);
        assert!(!plan.scrobble_eligible);
        let stages: Vec<_> = plan
            .resolution_trace
            .iter()
            .map(|step| step.stage.as_str())
            .collect();
        assert_eq!(stages, vec!["native_preview", "lx_fallback"]);
        assert_eq!(calls.load(Ordering::SeqCst), 1);
    }

    #[tokio::test]
    async fn preview_without_fallback_returns_preview() {
        let calls = Arc::new(AtomicUsize::new(0));
        let primary = source(
            "netease",
            SourceKind::Netease,
            Some("wy"),
            Ok(audio("https://cdn/preview.mp3", true)),
            Err(SourceError::not_implemented("not used")),
            calls.clone(),
        );
        let lx = source(
            "lx",
            SourceKind::Lx,
            None,
            Err(SourceError::not_implemented("not used")),
            Ok(audio("https://cdn/lx.mp3", false)),
            calls.clone(),
        );
        let registry = registry(primary, lx);

        let plan = PlaybackService::resolve(
            &registry,
            &TrackRef::new("netease", "1"),
            None,
            Some(&metadata()),
            PlaybackOptions {
                allow_lx_fallback: false,
            },
        )
        .await
        .unwrap();

        assert_eq!(plan.origin, PlaybackOrigin::Preview);
        assert!(plan.is_preview);
        assert!(!plan.scrobble_eligible);
        assert_eq!(calls.load(Ordering::SeqCst), 0);
    }

    #[tokio::test]
    async fn preview_fallback_failure_is_fallback_exhausted() {
        let calls = Arc::new(AtomicUsize::new(0));
        let primary = source(
            "netease",
            SourceKind::Netease,
            Some("wy"),
            Ok(audio("https://cdn/preview.mp3", true)),
            Err(SourceError::not_implemented("not used")),
            calls.clone(),
        );
        let lx = source(
            "lx",
            SourceKind::Lx,
            None,
            Err(SourceError::not_implemented("not used")),
            Err(SourceError::unavailable("lx down")),
            calls.clone(),
        );
        let registry = registry(primary, lx);

        let error = PlaybackService::resolve(
            &registry,
            &TrackRef::new("netease", "1"),
            None,
            Some(&metadata()),
            PlaybackOptions::default(),
        )
        .await
        .unwrap_err();

        assert_eq!(error.code, ErrorCode::FallbackExhausted);
        assert_eq!(calls.load(Ordering::SeqCst), 1);
    }

    #[tokio::test]
    async fn native_fallback_failure_returns_primary_error() {
        let calls = Arc::new(AtomicUsize::new(0));
        let primary = source(
            "netease",
            SourceKind::Netease,
            Some("wy"),
            Err(SourceError::unavailable("primary down")),
            Err(SourceError::not_implemented("not used")),
            calls.clone(),
        );
        let lx = source(
            "lx",
            SourceKind::Lx,
            None,
            Err(SourceError::not_implemented("not used")),
            Err(SourceError::unavailable("lx down")),
            calls.clone(),
        );
        let registry = registry(primary, lx);

        let error = PlaybackService::resolve(
            &registry,
            &TrackRef::new("netease", "1"),
            None,
            Some(&metadata()),
            PlaybackOptions::default(),
        )
        .await
        .unwrap_err();

        assert_eq!(error.code, ErrorCode::SourceUnavailable);
        assert_eq!(error.message, "primary down");
        assert_eq!(calls.load(Ordering::SeqCst), 1);
    }
}
