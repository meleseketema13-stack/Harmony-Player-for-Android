import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audio/harmony_audio_handler.dart';
import '../../l10n/generated/app_localizations.dart';
import 'track_actions.dart';
import 'track_tile.dart';

/// Scrollable list of music files with a shared more-options menu on every row
/// and a multi-selection toolbar. Used by every library sub-tab, folder/artist/
/// album/playlist detail pages and the favorites page.
class TrackList extends ConsumerStatefulWidget {
  const TrackList({
    super.key,
    required this.tracks,
    this.onRefresh,
  });

  final List<LocalTrack> tracks;
  final Future<void> Function()? onRefresh;

  @override
  ConsumerState<TrackList> createState() => _TrackListState();
}

class _TrackListState extends ConsumerState<TrackList> {
  Set<String> _selectedIds = <String>{};

  bool get _selectionMode => _effectiveSelection.isNotEmpty;

  Set<String> get _effectiveSelection {
    final visible = widget.tracks.map((t) => t.id).toSet();
    return _selectedIds.where(visible.contains).toSet();
  }

  void _toggle(LocalTrack track) {
    setState(() {
      if (_selectedIds.contains(track.id)) {
        _selectedIds.remove(track.id);
      } else {
        _selectedIds.add(track.id);
      }
    });
  }

  void _selectOne(LocalTrack track) {
    setState(() => _selectedIds = <String>{track.id});
  }

  void _selectAll() {
    setState(
      () => _selectedIds = widget.tracks.map((t) => t.id).toSet(),
    );
  }

  void _clear() {
    setState(() => _selectedIds = <String>{});
  }

  List<LocalTrack> get _selectedTracks => widget.tracks
      .where((t) => _effectiveSelection.contains(t.id))
      .toList(growable: false);

  @override
  Widget build(BuildContext context) {
    final selected = _effectiveSelection;
    final tiles = ListView.builder(
      itemCount: widget.tracks.length,
      itemBuilder: (BuildContext context, int index) {
        final track = widget.tracks[index];
        return TrackTile(
          track: track,
          queue: widget.tracks,
          index: index,
          selected: selected.contains(track.id),
          selectionMode: _selectionMode,
          onToggleSelected: () => _toggle(track),
          onSelectOne: () => _selectOne(track),
          onSelectAll: _selectAll,
        );
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (selected.isNotEmpty) _selectionToolbar(count: selected.length),
        Expanded(
          child: widget.onRefresh != null
              ? RefreshIndicator(
                  onRefresh: widget.onRefresh!,
                  child: tiles,
                )
              : tiles,
        ),
      ],
    );
  }

  Widget _selectionToolbar({required int count}) {
    final l10n = AppLocalizations.of(context);
    final selectedTracks = _selectedTracks;
    return Material(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                l10n.selectionCount(count),
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            IconButton(
              tooltip: l10n.selectAll,
              icon: const Icon(Icons.select_all_rounded),
              onPressed: _selectAll,
            ),
            IconButton(
              tooltip: l10n.clearSelection,
              icon: const Icon(Icons.close_rounded),
              onPressed: _clear,
            ),
            IconButton(
              tooltip: l10n.share,
              icon: const Icon(Icons.share_rounded),
              onPressed: () => TrackActions.share(context, ref, selectedTracks),
            ),
            IconButton(
              tooltip: l10n.addToFavorites,
              icon: const Icon(Icons.favorite_border_rounded),
              onPressed: () => TrackActions.setFavorite(
                context,
                ref,
                selectedTracks,
                on: true,
              ),
            ),
            IconButton(
              tooltip: l10n.removeFromFavorites,
              icon: const Icon(Icons.favorite_rounded),
              onPressed: () => TrackActions.setFavorite(
                context,
                ref,
                selectedTracks,
                on: false,
              ),
            ),
            IconButton(
              tooltip: l10n.addToPlaylist,
              icon: const Icon(Icons.playlist_add_rounded),
              onPressed: () => TrackActions.pickPlaylist(
                context,
                ref,
                selectedTracks,
                remove: false,
              ),
            ),
            IconButton(
              tooltip: l10n.removeFromPlaylist,
              icon: const Icon(Icons.playlist_remove_rounded),
              onPressed: () => TrackActions.pickPlaylist(
                context,
                ref,
                selectedTracks,
                remove: true,
              ),
            ),
            IconButton(
              tooltip: l10n.delete,
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => TrackActions.delete(
                context,
                ref,
                selectedTracks,
                onDone: _clear,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
