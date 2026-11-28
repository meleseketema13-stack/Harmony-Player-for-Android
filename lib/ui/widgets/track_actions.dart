import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import '../../a11y/a11y_engine.dart';
import '../../audio/harmony_audio_handler.dart';
import '../../audio/media_actions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/audio_providers.dart';
import '../../state/track_index.dart';

/// Actions shared by the per-track "more options" menu and the multi-select
/// toolbar. Keeping them here guarantees that selecting one track or many
/// produces exactly the same delete/share/favorite/playlist behaviour.
abstract final class TrackActions {
  /// Deletes [tracks] from the device after confirmation, then removes them
  /// from the index, favorites and persisted playlist.
  static Future<void> delete(
    BuildContext context,
    WidgetRef ref,
    List<LocalTrack> tracks, {
    VoidCallback? onDone,
  }) async {
    if (tracks.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(l10n.deleteConfirmTitle),
        content: Text(l10n.deleteConfirmBody(tracks.length)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      final deleted = await mediaActions.delete(tracks);
      if (deleted == 0) {
        if (context.mounted) _message(context, l10n.deleteFailed);
        return;
      }
      final ids = tracks.map((t) => t.id).toSet();
      await ref.read(trackIndexProvider.notifier).removeTracks(ids);
      await ref.read(audioHandlerProvider).removeDeletedTracks(ids);
      if (context.mounted) onDone?.call();
      if (context.mounted) {
        A11yEngine(l10n, View.of(context)).announceTracksDeleted(deleted);
      }
    } on PlatformException catch (_) {
      if (context.mounted) _message(context, l10n.deleteFailed);
    }
  }

  /// Opens the system share sheet with [tracks] as attachments.
  static Future<void> share(
    BuildContext context,
    WidgetRef ref,
    List<LocalTrack> tracks,
  ) async {
    if (tracks.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    try {
      await mediaActions.share(tracks);
    } on PlatformException catch (_) {
      if (context.mounted) _message(context, l10n.shareFailed);
    }
  }

  /// Sets the favorite flag on every track in [tracks].
  static Future<void> setFavorite(
    BuildContext context,
    WidgetRef ref,
    List<LocalTrack> tracks, {
    required bool on,
  }) async {
    if (tracks.isEmpty) return;
    final handler = ref.read(audioHandlerProvider);
    for (final track in tracks) {
      await handler.setFavoriteById(track.id, on: on);
    }
    if (context.mounted) {
      A11yEngine(AppLocalizations.of(context), View.of(context))
          .announceFavorite(on);
    }
  }

  /// Lets the user pick a MediaStore playlist (or the app's own saved
  /// playlist) and adds/removes every track in [tracks] from it.
  static Future<void> pickPlaylist(
    BuildContext context,
    WidgetRef ref,
    List<LocalTrack> tracks, {
    required bool remove,
  }) async {
    if (tracks.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(trackIndexProvider.notifier);
    final playlists = await notifier.playlists();
    if (!context.mounted) return;

    final controller = TextEditingController();
    final target = await showDialog<_PlaylistTarget>(
      context: context,
      builder: (BuildContext dialogContext) => SimpleDialog(
        title: Text(l10n.playlistPickerTitle),
        children: <Widget>[
          _PlaylistOption(
            icon: Icons.queue_music_rounded,
            label: l10n.myPlaylist,
            onTap: () => Navigator.of(dialogContext).pop(
              const _PlaylistTarget.myPlaylist(),
            ),
          ),
          for (final playlist in playlists)
            _PlaylistOption(
              icon: Icons.list_alt_rounded,
              label: playlist.name,
              onTap: () => Navigator.of(dialogContext).pop(
                _PlaylistTarget.media(playlist.id),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: controller,
                    decoration: InputDecoration(hintText: l10n.newPlaylistHint),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () async {
                    final name = controller.text.trim();
                    if (name.isEmpty) return;
                    final created = await notifier.createMediaPlaylist(name);
                    if (!dialogContext.mounted) return;
                    if (!created) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(content: Text(l10n.announceError(name))),
                      );
                      return;
                    }
                    final updated = await notifier.playlists();
                    if (!dialogContext.mounted) return;
                    final match = updated.where((p) => p.name == name);
                    Navigator.of(dialogContext).pop(
                      _PlaylistTarget.media(match.isNotEmpty
                          ? match.first.id
                          : name.hashCode),
                    );
                  },
                  child: Text(l10n.create),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    controller.dispose();
    if (target == null || !context.mounted) return;

    final handler = ref.read(audioHandlerProvider);
    var changed = 0;
    final engine = A11yEngine(l10n, View.of(context));
    for (final track in tracks) {
      if (target.isMyPlaylist) {
        final ok = remove
            ? await handler.removeFromPlaylist(track.id)
            : await handler.addTrackToPlaylistById(track.id);
        if (ok) changed++;
        continue;
      }
      final audioId = track.mediaId;
      if (audioId == null) continue;
      final ok = remove
          ? await notifier.removeFromMediaPlaylist(target.playlistId!, audioId)
          : await notifier.addToMediaPlaylist(target.playlistId!, audioId);
      if (ok) changed++;
    }
    if (changed > 0) {
      engine.announce(remove ? l10n.removeFromPlaylist : l10n.announceAddedToPlaylist);
    }
  }

  static void _message(BuildContext context, String text) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _PlaylistTarget {
  const _PlaylistTarget._({this.playlistId});
  const _PlaylistTarget.myPlaylist() : this._();
  const _PlaylistTarget.media(int id) : this._(playlistId: id);

  final int? playlistId;
  bool get isMyPlaylist => playlistId == null;
}

class _PlaylistOption extends StatelessWidget {
  const _PlaylistOption({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      onTap: onTap,
    );
  }
}
