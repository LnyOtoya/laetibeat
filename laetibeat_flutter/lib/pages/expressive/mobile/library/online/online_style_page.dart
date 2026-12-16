import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../../../../../features/player/player_provider.dart';
import '../../../../../features/online/online_provider.dart';
import 'online_widgets.dart';

class OnlineStylePage extends ConsumerWidget {
  const OnlineStylePage({
    super.key,
    required this.tagId,
    required this.tagName,
  });

  final String tagId;
  final String tagName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final detail = ref.watch(onlineStyleDetailProvider(tagId));
    final songs = ref.watch(
      onlineStyleSongsProvider((tagId: tagId, cursor: 0, size: 50)),
    );
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.settings(title: tagName),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppLayout.pageGutter,
          AppSpacing.md,
          AppLayout.pageGutter,
          AppSpacing.xxl,
        ),
        children: <Widget>[
          detail.when(
            loading: () => const SizedBox(
              height: 120,
              child: Center(
                child: m3e_core.M3EContainedLoadingIndicator(
                  width: 44,
                  height: 44,
                ),
              ),
            ),
            error: (Object error, StackTrace stack) => const SizedBox.shrink(),
            data: (Map<String, dynamic> data) => _StyleHero(
              data: data,
              fallbackName: tagName,
              scheme: scheme,
              theme: theme,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            '曲风歌曲',
            style: theme.typeScale.titleLarge.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          songs.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: Center(
                child: m3e_core.M3EContainedLoadingIndicator(
                  width: 44,
                  height: 44,
                ),
              ),
            ),
            error: (Object error, StackTrace stack) => Text('$error'),
            data: (List<rust.UiTrack> tracks) {
              if (tracks.isEmpty) return const Text('暂无曲风歌曲');
              return m3e_core.M3ESegmentedList.builder(
                itemCount: tracks.length,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                onTap: (int index) => ref
                    .read(playerProvider.notifier)
                    .load(tracks, index, source: '曲风 · $tagName'),
                decoration: const m3e_core.M3ESegmentedListDecoration(
                  outerRadius: 24,
                  innerRadius: 16,
                  pressedRadius: 8,
                  pressedScale: 0.98,
                  hoveredRadius: 16,
                  gap: 6,
                  padding: EdgeInsets.all(4),
                  margin: EdgeInsets.zero,
                ),
                itemBuilder: (BuildContext context, int index) {
                  final track = tracks[index];
                  return m3e_core.M3EListItem(
                    minHeight: 58,
                    leading: OnlineCover(url: track.coverId, size: 44),
                    headline: Text(track.title),
                    supportingText: Text(track.artist),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StyleHero extends StatelessWidget {
  const _StyleHero({
    required this.data,
    required this.fallbackName,
    required this.scheme,
    required this.theme,
  });

  final Map<String, dynamic> data;
  final String fallbackName;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    final name = (data['name'] as String?)?.trim();
    final enName = (data['enName'] as String?)?.trim() ?? '';
    final desc = (data['desc'] as String?)?.trim() ?? '';
    final songNum = data['songNum']?.toString() ?? '';
    final artistNum = data['artistNum']?.toString() ?? '';
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            name == null || name.isEmpty ? fallbackName : name,
            style: theme.typeScale.headlineMedium.copyWith(
              color: scheme.onPrimaryContainer,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (enName.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              enName,
              style: theme.typeScale.bodySmall.copyWith(
                color: scheme.onPrimaryContainer.withValues(alpha: 0.65),
              ),
            ),
          ],
          if (desc.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Text(
              desc,
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: theme.typeScale.bodyMedium.copyWith(
                color: scheme.onPrimaryContainer.withValues(alpha: 0.82),
                height: 1.5,
              ),
            ),
          ],
          if (songNum.isNotEmpty || artistNum.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              children: <Widget>[
                if (songNum.isNotEmpty)
                  _StyleChip(
                    text: '$songNum 首歌曲',
                    scheme: scheme,
                    theme: theme,
                  ),
                if (artistNum.isNotEmpty)
                  _StyleChip(
                    text: '$artistNum 位歌手',
                    scheme: scheme,
                    theme: theme,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StyleChip extends StatelessWidget {
  const _StyleChip({
    required this.text,
    required this.scheme,
    required this.theme,
  });

  final String text;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.onPrimaryContainer.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: theme.typeScale.labelMedium.copyWith(
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
  }
}
