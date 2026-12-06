use flutter_rust_bridge::frb;
use laetibeat_core::stats as core_stats;

/// 播放事件(已通过记录阈值)
#[frb(non_opaque)]
pub struct UiPlayEvent {
    pub source: String,
    pub source_id: String,
    pub track_id: String,
    /// Unix 毫秒
    pub started_at: i64,
    pub listened_ms: i64,
    pub track_duration_ms: Option<i64>,
    pub completed: bool,
    pub skipped: bool,
    pub queue_source: Option<String>,
    /// 标题/艺术家/专辑等展示信息快照
    pub metadata_json: Option<String>,
    /// 播放来源: netease_native / netease_lx_fallback / netease_preview 等
    pub playback_origin: Option<String>,
}

/// 曲目聚合统计
#[frb(non_opaque)]
pub struct UiTrackStat {
    pub source: String,
    pub source_id: String,
    pub track_id: String,
    pub play_count: i64,
    pub skip_count: i64,
    pub total_listened_ms: i64,
    pub first_played_at: i64,
    pub last_played_at: i64,
    pub completion_rate: f64,
}

/// 某时间段内的播放汇总
#[frb(non_opaque)]
pub struct UiHistorySummary {
    pub play_count: i64,
    pub track_count: i64,
    pub listened_ms: i64,
    pub top_artist: Option<String>,
    pub top_artist_plays: i64,
    pub top_album: Option<String>,
    pub top_album_artist: Option<String>,
    pub top_album_plays: i64,
}

/// 本地听歌足迹中的单日汇总
#[frb(non_opaque)]
pub struct UiListenFootprintDay {
    /// 本地日期 YYYY-MM-DD
    pub date: String,
    pub listened_ms: i64,
    pub play_count: i64,
    pub track_count: i64,
}

/// 本地听歌足迹中的常听歌曲
#[frb(non_opaque)]
pub struct UiListenFootprintTrack {
    pub track_id: String,
    pub title: String,
    pub artist: String,
    pub album: String,
    pub album_id: String,
    pub artist_id: String,
    pub cover_url: String,
    pub duration_ms: i64,
    pub play_count: i64,
    pub listened_ms: i64,
    pub last_played_at: i64,
}

/// 某时间段内的本地听歌足迹
#[frb(non_opaque)]
pub struct UiListenFootprint {
    pub listened_ms: i64,
    pub play_count: i64,
    pub track_count: i64,
    pub listen_days: i64,
    pub daily: Vec<UiListenFootprintDay>,
    pub top_tracks: Vec<UiListenFootprintTrack>,
}

/// 初始化统计库(Dart 启动时传入应用数据目录下的 db 路径)
pub fn init_stats_db(path: String) -> Result<(), String> {
    core_stats::init_db(&path)
}

/// 记录一次播放会话,并更新曲目聚合统计
pub fn record_play_event(event: UiPlayEvent) -> Result<(), String> {
    core_stats::record_event(&core_stats::PlayEvent {
        source: event.source,
        source_id: event.source_id,
        track_id: event.track_id,
        started_at: event.started_at,
        listened_ms: event.listened_ms,
        track_duration_ms: event.track_duration_ms,
        completed: event.completed,
        skipped: event.skipped,
        queue_source: event.queue_source,
        metadata_json: event.metadata_json,
        playback_origin: event.playback_origin,
    })
}

/// 查询某个音源实例下的曲目统计
pub fn query_track_stats(source: String, source_id: String) -> Result<Vec<UiTrackStat>, String> {
    let stats = core_stats::query_track_stats(&source, &source_id)?;
    Ok(stats.into_iter().map(map_track_stat).collect())
}

/// 查询所有音源的曲目统计
pub fn query_all_track_stats() -> Result<Vec<UiTrackStat>, String> {
    let stats = core_stats::query_all_track_stats()?;
    Ok(stats.into_iter().map(map_track_stat).collect())
}

fn map_track_stat(stat: core_stats::TrackStat) -> UiTrackStat {
    UiTrackStat {
        source: stat.source,
        source_id: stat.source_id,
        track_id: stat.track_id,
        play_count: stat.play_count,
        skip_count: stat.skip_count,
        total_listened_ms: stat.total_listened_ms,
        first_played_at: stat.first_played_at,
        last_played_at: stat.last_played_at,
        completion_rate: stat.completion_rate,
    }
}

/// 最近播放事件
pub fn query_recent_play_events(limit: u32) -> Result<Vec<UiPlayEvent>, String> {
    let events = core_stats::query_recent_events(limit)?;
    Ok(events
        .into_iter()
        .map(|event| UiPlayEvent {
            source: event.source,
            source_id: event.source_id,
            track_id: event.track_id,
            started_at: event.started_at,
            listened_ms: event.listened_ms,
            track_duration_ms: event.track_duration_ms,
            completed: event.completed,
            skipped: event.skipped,
            queue_source: event.queue_source,
            metadata_json: event.metadata_json,
            playback_origin: event.playback_origin,
        })
        .collect())
}

/// 某时间段内的播放汇总
pub fn query_history_summary(
    source: String,
    source_id: String,
    start_ms: i64,
    end_ms: i64,
) -> Result<UiHistorySummary, String> {
    let summary = core_stats::query_history_summary(&source, &source_id, start_ms, end_ms)?;
    Ok(map_history_summary(summary))
}

/// 跨所有音源的时间段播放汇总
pub fn query_history_summary_all(start_ms: i64, end_ms: i64) -> Result<UiHistorySummary, String> {
    let summary = core_stats::query_history_summary_all(start_ms, end_ms)?;
    Ok(map_history_summary(summary))
}

/// 查询某时间段内的本地听歌足迹
pub fn query_listen_footprint(
    source: String,
    source_id: String,
    start_ms: i64,
    end_ms: i64,
    include_preview: bool,
) -> Result<UiListenFootprint, String> {
    let footprint =
        core_stats::query_listen_footprint(&source, &source_id, start_ms, end_ms, include_preview)?;
    Ok(UiListenFootprint {
        listened_ms: footprint.listened_ms,
        play_count: footprint.play_count,
        track_count: footprint.track_count,
        listen_days: footprint.listen_days,
        daily: footprint
            .daily
            .into_iter()
            .map(|day| UiListenFootprintDay {
                date: day.date,
                listened_ms: day.listened_ms,
                play_count: day.play_count,
                track_count: day.track_count,
            })
            .collect(),
        top_tracks: footprint
            .top_tracks
            .into_iter()
            .map(|track| UiListenFootprintTrack {
                track_id: track.track_id,
                title: track.title,
                artist: track.artist,
                album: track.album,
                album_id: track.album_id,
                artist_id: track.artist_id,
                cover_url: track.cover_url,
                duration_ms: track.duration_ms,
                play_count: track.play_count,
                listened_ms: track.listened_ms,
                last_played_at: track.last_played_at,
            })
            .collect(),
    })
}

fn map_history_summary(summary: core_stats::HistorySummary) -> UiHistorySummary {
    UiHistorySummary {
        play_count: summary.play_count,
        track_count: summary.track_count,
        listened_ms: summary.listened_ms,
        top_artist: summary.top_artist,
        top_artist_plays: summary.top_artist_plays,
        top_album: summary.top_album,
        top_album_artist: summary.top_album_artist,
        top_album_plays: summary.top_album_plays,
    }
}
