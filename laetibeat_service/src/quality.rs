/// LX 直接解析用的有序音质阶梯。
///
/// 原 Flutter 实现用了 `Set`，遍历顺序不稳定；这里改成有序去重。
/// - 有可用音质清单：preferred（若在清单中）→ 清单顺序 → 128k
/// - 没有清单：preferred → inferred → 128k
pub fn lx_quality_ladder(
    preferred: Option<&str>,
    available: &[String],
    inferred: Option<&str>,
) -> Vec<String> {
    let mut ladder = Vec::new();
    let preferred = preferred.map(str::trim).filter(|value| !value.is_empty());

    if available.is_empty() {
        push_unique(&mut ladder, preferred);
        push_unique(&mut ladder, inferred);
        push_unique(&mut ladder, Some("128k"));
    } else {
        if let Some(preferred) = preferred {
            if available.iter().any(|quality| quality == preferred) {
                push_unique(&mut ladder, Some(preferred));
            }
        }
        for quality in available {
            push_unique(&mut ladder, Some(quality));
        }
        push_unique(&mut ladder, Some("128k"));
    }

    ladder
}

/// 在线源走 LX fallback 时的音质阶梯。
///
/// 原实现是 `{preferred, 320k, 128k}`，这里保留语义但固定顺序。
pub fn online_fallback_quality_ladder(preferred: Option<&str>) -> Vec<String> {
    let mut ladder = Vec::new();
    push_unique(&mut ladder, preferred);
    push_unique(&mut ladder, Some("320k"));
    push_unique(&mut ladder, Some("128k"));
    ladder
}

fn push_unique(ladder: &mut Vec<String>, value: Option<&str>) {
    let Some(value) = value.map(str::trim).filter(|value| !value.is_empty()) else {
        return;
    };
    if !ladder.iter().any(|existing| existing == value) {
        ladder.push(value.to_string());
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lx_ladder_with_available_qualities_is_ordered_and_deduped() {
        let available = vec!["flac".to_string(), "320k".to_string(), "128k".to_string()];
        assert_eq!(
            lx_quality_ladder(Some("320k"), &available, Some("128k")),
            vec!["320k", "flac", "128k"]
        );
    }

    #[test]
    fn lx_ladder_without_available_uses_preferred_inferred_then_128k() {
        assert_eq!(
            lx_quality_ladder(Some("320k"), &[], Some("128k")),
            vec!["320k", "128k"]
        );
    }

    #[test]
    fn online_fallback_ladder_keeps_preferred_then_320k_then_128k() {
        assert_eq!(
            online_fallback_quality_ladder(Some("320k")),
            vec!["320k", "128k"]
        );
        assert_eq!(
            online_fallback_quality_ladder(Some("flac")),
            vec!["flac", "320k", "128k"]
        );
        assert_eq!(online_fallback_quality_ladder(None), vec!["320k", "128k"]);
    }
}
