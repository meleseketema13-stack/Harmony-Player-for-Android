import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audio/harmony_audio_handler.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/audio_providers.dart';
import '../../state/track_index.dart';
import '../widgets/search_sort_bar.dart';
import '../widgets/track_list.dart';

/// Dedicated favorites list page shown as a main tab.
class FavoritesPage extends ConsumerStatefulWidget {
  const FavoritesPage({super.key});

  @override
  ConsumerState<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends ConsumerState<FavoritesPage>
    with AutomaticKeepAliveClientMixin {
  String _query = '';
  LibrarySort _sort = LibrarySort.name;
  bool _ascending = true;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final indexState = ref.watch(trackIndexProvider);
    final favorites =
        ref.watch(favoritesProvider).valueOrNull ?? const <String>{};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            l10n.favorites,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            l10n.trackCount(favorites.length),
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
        SearchSortBar(
          query: _query,
          onQueryChanged: (value) => setState(() => _query = value),
          options: const <LibrarySort>[
            LibrarySort.name,
            LibrarySort.artist,
            LibrarySort.album,
            LibrarySort.duration,
          ],
          selected: _sort,
          onSelected: (value) => setState(() => _sort = value),
          ascending: _ascending,
          onToggleDirection: () => setState(() => _ascending = !_ascending),
        ),
        Expanded(
          child: switch (indexState) {
            TrackIndexLoading() => _loading(l10n),
            TrackIndexDenied() => _denied(ref, l10n),
            TrackIndexError(:final message) => _error(message, ref, l10n),
            TrackIndexReady(:final tracks) =>
              _buildFavorites(context, l10n, tracks, favorites),
          },
        ),
      ],
    );
  }

  Widget _buildFavorites(
    BuildContext context,
    AppLocalizations l10n,
    List<LocalTrack> allTracks,
    Set<String> favorites,
  ) {
    final query = _query.trim().toLowerCase();
    final favTracks = allTracks.where((track) {
      if (!favorites.contains(track.id)) return false;
      if (query.isEmpty) return true;
      return <String>[
        track.title,
        track.artist,
        track.album ?? '',
      ].any((field) => field.toLowerCase().contains(query));
    }).toList();

    int compare(LocalTrack a, LocalTrack b) {
      int text(String left, String right) {
        final result = left.toLowerCase().compareTo(right.toLowerCase());
        return _ascending ? result : -result;
      }

      return switch (_sort) {
        LibrarySort.artist => text(a.artist, b.artist),
        LibrarySort.album => text(a.album ?? '', b.album ?? ''),
        LibrarySort.duration => _ascending
            ? a.duration.compareTo(b.duration)
            : b.duration.compareTo(a.duration),
        _ => text(a.title, b.title),
      };
    }

    favTracks.sort(compare);
    if (favTracks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            query.isEmpty ? l10n.noFavorites : l10n.noSearchResults(_query),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      );
    }
    return TrackList(tracks: favTracks);
  }

  Widget _loading(AppLocalizations l10n) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(l10n.loadingLibrary),
          ],
        ),
      );

  Widget _denied(WidgetRef ref, AppLocalizations l10n) => Center(
        child: FilledButton.icon(
          onPressed: () => ref.read(trackIndexProvider.notifier).requestPermission(),
          icon: const Icon(Icons.perm_media_rounded),
          label: Text(l10n.grantAccessButton),
        ),
      );

  Widget _error(String message, WidgetRef ref, AppLocalizations l10n) =>
      Center(
        child: FilledButton.tonal(
          onPressed: () => ref.read(trackIndexProvider.notifier).refresh(),
          child: Text(l10n.retryButton),
        ),
      );
}
