//! 跨平台共享的音源用例层。
//!
//! 这里只依赖 `laetibeat_domain`，不依赖 Flutter、FRB、HTTP 框架或具体音源
//! 客户端。具体适配器（本地/Subsonic/在线/LX）由上层注入。

mod playback;
mod quality;
mod registry;

pub use playback::{PlaybackOptions, PlaybackService};
pub use quality::{lx_quality_ladder, online_fallback_quality_ladder};
pub use registry::SourceRegistry;
