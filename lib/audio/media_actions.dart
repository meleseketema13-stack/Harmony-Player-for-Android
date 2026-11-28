import 'package:flutter/services.dart';

import 'harmony_audio_handler.dart';

/// Thin Dart wrapper around the host-platform file actions exposed by
/// `MainActivity` on the `com.harmonyplayer.harmony_player/media` channel.
///
/// Keeping these calls out of the widgets makes the track menu and the
/// multi-selection toolbar share exactly the same delete/share behaviour.
class MediaActions {
  const MediaActions({this.channel = const MethodChannel(
    'com.harmonyplayer.harmony_player/media',
  )});

  final MethodChannel channel;

  /// Deletes [tracks] from the device and returns how many were removed.
  ///
  /// MediaStore `content://` items are deleted through the ContentResolver;
  /// plain paths are deleted from the filesystem. Files the OS refuses to
  /// delete are skipped rather than throwing.
  Future<int> delete(Iterable<LocalTrack> tracks) async {
    final paths = tracks.map((t) => t.path).toList(growable: false);
    if (paths.isEmpty) return 0;
    final deleted = await channel.invokeMethod<int>('delete', <String, dynamic>{
      'uris': paths,
    });
    return deleted ?? 0;
  }

  /// Opens the system share sheet with [tracks] attached.
  Future<void> share(Iterable<LocalTrack> tracks) async {
    final paths = tracks.map((t) => t.path).toList(growable: false);
    if (paths.isEmpty) return;
    await channel.invokeMethod<void>('share', <String, dynamic>{
      'uris': paths,
    });
  }
}

/// Default instance injected by the UI.
const mediaActions = MediaActions();
