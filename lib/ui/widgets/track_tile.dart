import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../a11y/a11y_engine.dart';
import '../../audio/harmony_audio_handler.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/audio_providers.dart';
import 'album_art.dart';
import 'track_actions.dart';

enum _TrackMenuAction {
  selectOne,
  selectAll,
  delete,
  share,
  favorite,
  playlist,
}

/// A library track row.
///
/// The trailing button is the single "more options" menu — there is no
/// separate favorite toggle beside the file. The menu carries delete, share,
/// favorite, playlist and selection actions, and a long press (or the checkbox
/// while selecting) drives multi-selection.
class TrackTile extends ConsumerWidget {
  const TrackTile({
    super.key,
    required this.track,
    required this.queue,
    this.index = 0,
    this.selected = false,
    this.selectionMode = false,
    this.onToggleSelected,
    this.onSelectOne,
    this.onSelectAll,
  });

  final LocalTrack track;
  final List<LocalTrack> queue;
  final int index;
  final bool selected;
  final bool selectionMode;
  final VoidCallback? onToggleSelected;
  final VoidCallback? onSelectOne;
  final VoidCallback? onSelectAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final engine = A11yEngine(l10n, View.of(context));
    final handler = ref.watch(audioHandlerProvider);
    final favorites =
        ref.watch(favoritesProvider).valueOrNull ?? const <String>{};
    final playlistIds =
        ref.watch(playlistIdsProvider).valueOrNull ?? const <String>[];
    final isFavorite = favorites.contains(track.id);
    final inPlaylist = playlistIds.contains(track.id);

    final metadata = <String>[
      if (track.artist.isNotEmpty && track.artist != 'Unknown Artist')
        track.artist,
      if (track.album != null && track.album!.isNotEmpty) track.album!,
    ].join(' \u2022 ');

    Future<void> onMenuSelected(_TrackMenuAction action) async {
      switch (action) {
        case _TrackMenuAction.selectOne:
          if (onSelectOne != null) {
            onSelectOne!();
          } else {
            onToggleSelected?.call();
          }
        case _TrackMenuAction.selectAll:
          onSelectAll?.call();
        case _TrackMenuAction.delete:
          await TrackActions.delete(context, ref, <LocalTrack>[track]);
        case _TrackMenuAction.share:
          await TrackActions.share(context, ref, <LocalTrack>[track]);
        case _TrackMenuAction.favorite:
          await TrackActions.setFavorite(
            context,
            ref,
            <LocalTrack>[track],
            on: !isFavorite,
          );
        case _TrackMenuAction.playlist:
          await TrackActions.pickPlaylist(
            context,
            ref,
            <LocalTrack>[track],
            remove: inPlaylist,
          );
      }
    }

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      selected: selected,
      leading: selectionMode
          ? Tooltip(
              message: l10n.selectOne,
              child: SizedBox.square(
                dimension: A11yEngine.minTouchTarget,
                child: Checkbox(
                  value: selected,
                  onChanged: (_) => onToggleSelected?.call(),
                ),
              ),
            )
          : ArtworkThumb(mediaId: track.mediaId),
      title: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (metadata.isNotEmpty)
            Text(
              metadata,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          Text(
            engine.formatDuration(track.duration),
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
      trailing: PopupMenuButton<_TrackMenuAction>(
        tooltip: l10n.moreOptions,
        icon: const Icon(Icons.more_vert_rounded),
        onSelected: (action) => unawaited(onMenuSelected(action)),
        itemBuilder: (BuildContext context) => <PopupMenuEntry<_TrackMenuAction>>[
          PopupMenuItem(
            value: _TrackMenuAction.selectOne,
            child: Text(l10n.selectOne),
          ),
          PopupMenuItem(
            value: _TrackMenuAction.selectAll,
            child: Text(l10n.selectAll),
          ),
          const PopupMenuDivider(),
          PopupMenuItem(
            value: _TrackMenuAction.delete,
            child: _menuRow(Icons.delete_outline_rounded, l10n.delete),
          ),
          PopupMenuItem(
            value: _TrackMenuAction.share,
            child: _menuRow(Icons.share_rounded, l10n.share),
          ),
          PopupMenuItem(
            value: _TrackMenuAction.favorite,
            child: _menuRow(
              isFavorite
                  ? Icons.favorite_border_rounded
                  : Icons.favorite_rounded,
              isFavorite
                  ? l10n.removeFromFavorites
                  : l10n.addToFavorites,
            ),
          ),
          PopupMenuItem(
            value: _TrackMenuAction.playlist,
            child: _menuRow(
              inPlaylist
                  ? Icons.playlist_remove_rounded
                  : Icons.playlist_add_rounded,
              inPlaylist
                  ? l10n.removeFromPlaylist
                  : l10n.addToPlaylist,
            ),
          ),
        ],
      ),
      onTap: () {
        if (selectionMode) {
          onToggleSelected?.call();
          return;
        }
        unawaited(handler.playQueue(queue, startIndex: index));
      },
      onLongPress: onToggleSelected,
    );
  }

  /// A plain row rather than a nested ListTile: the popup item itself is the
  /// one semantics/tap node a screen reader should see.
  static Widget _menuRow(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        Text(label),
      ],
    );
  }
}
