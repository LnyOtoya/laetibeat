//! 跨平台共享的领域类型与音源端口。
//!
//! 这里不依赖 Flutter、FRB、任何具体音源客户端或数据库。

mod error;
mod ids;
mod model;
mod playback;
mod source;

pub use error::{ErrorCode, SourceError};
pub use ids::{decode_pair, encode_pair, IdError, TrackRef};
pub use model::{SourceKind, TrackMetadata};
pub use playback::{PlaybackOrigin, PlaybackPlan, ResolutionStep, ResolvedAudio};
pub use source::MusicSource;
