use std::sync::Arc;

use laetibeat_domain::{MusicSource, SourceKind};

/// 运行时音源注册表。
///
/// 表的 key 是配置中的稳定 `source_id`，不是 base_url；同一 kind 有多个实例
/// 时，`first_of_kind` 返回第一个，用于 LX fallback 这类单例解析。
#[derive(Clone, Default)]
pub struct SourceRegistry {
    sources: Vec<Arc<dyn MusicSource>>,
}

impl SourceRegistry {
    pub fn new(sources: Vec<Arc<dyn MusicSource>>) -> Self {
        Self { sources }
    }

    pub fn get(&self, source_id: &str) -> Option<Arc<dyn MusicSource>> {
        self.sources
            .iter()
            .find(|source| source.id() == source_id)
            .cloned()
    }

    pub fn first_of_kind(&self, kind: SourceKind) -> Option<Arc<dyn MusicSource>> {
        self.sources
            .iter()
            .find(|source| source.kind() == kind)
            .cloned()
    }

    pub fn len(&self) -> usize {
        self.sources.len()
    }

    pub fn is_empty(&self) -> bool {
        self.sources.is_empty()
    }

    pub fn sources(&self) -> &[Arc<dyn MusicSource>] {
        &self.sources
    }
}
