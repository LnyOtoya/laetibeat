use std::fmt;

use base64::{engine::general_purpose::URL_SAFE_NO_PAD, Engine};
use serde::{Deserialize, Deserializer, Serialize, Serializer};

/// 跨音源的曲目引用。
///
/// `source_id` 是客户端配置的稳定实例 id，不是 base_url；`native_id` 是平台
/// 自己的曲目 id。对外可以编码成不透明字符串。
#[derive(Debug, Clone, PartialEq, Eq, Hash)]
pub struct TrackRef {
    pub source_id: String,
    pub native_id: String,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct IdError(pub String);

impl fmt::Display for IdError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}

impl std::error::Error for IdError {}

impl Serialize for TrackRef {
    fn serialize<S>(&self, serializer: S) -> Result<S::Ok, S::Error>
    where
        S: Serializer,
    {
        serializer.serialize_str(&self.encode())
    }
}

impl<'de> Deserialize<'de> for TrackRef {
    fn deserialize<D>(deserializer: D) -> Result<Self, D::Error>
    where
        D: Deserializer<'de>,
    {
        let raw = String::deserialize(deserializer)?;
        TrackRef::decode(&raw).map_err(serde::de::Error::custom)
    }
}

/// 把 `(source_id, native_id)` 编码成 URL-safe 的不透明字符串。
pub fn encode_pair(source_id: &str, native_id: &str) -> String {
    let raw = format!("{source_id}\0{native_id}");
    URL_SAFE_NO_PAD.encode(raw.as_bytes())
}

/// 解码 [`encode_pair`] 生成的字符串。
pub fn decode_pair(value: &str) -> Result<(String, String), IdError> {
    let bytes = URL_SAFE_NO_PAD
        .decode(value)
        .map_err(|error| IdError(format!("invalid ref: {error}")))?;
    let raw =
        String::from_utf8(bytes).map_err(|error| IdError(format!("invalid ref utf-8: {error}")))?;
    let (source_id, native_id) = raw
        .split_once('\0')
        .ok_or_else(|| IdError("invalid ref shape".to_string()))?;
    if source_id.is_empty() || native_id.is_empty() {
        return Err(IdError("ref has empty component".to_string()));
    }
    Ok((source_id.to_string(), native_id.to_string()))
}

impl TrackRef {
    pub fn new(source_id: impl Into<String>, native_id: impl Into<String>) -> Self {
        Self {
            source_id: source_id.into(),
            native_id: native_id.into(),
        }
    }

    pub fn encode(&self) -> String {
        encode_pair(&self.source_id, &self.native_id)
    }

    pub fn decode(value: &str) -> Result<Self, IdError> {
        let (source_id, native_id) = decode_pair(value)?;
        Ok(Self::new(source_id, native_id))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn round_trips_track_ref() {
        let reference = TrackRef::new("netease", "123456");
        assert_eq!(TrackRef::decode(&reference.encode()).unwrap(), reference);
    }

    #[test]
    fn serializes_as_opaque_string() {
        let reference = TrackRef::new("netease", "123456");
        let json = serde_json::to_string(&reference).unwrap();
        assert_eq!(json, format!("\"{}\"", reference.encode()));
        let decoded: TrackRef = serde_json::from_str(&json).unwrap();
        assert_eq!(decoded, reference);
    }

    #[test]
    fn rejects_malformed_refs() {
        assert!(TrackRef::decode("not base64!!").is_err());
        let empty_source = URL_SAFE_NO_PAD.encode(b"\0199");
        assert!(TrackRef::decode(&empty_source).is_err());
    }
}
