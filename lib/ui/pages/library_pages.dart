import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audio/harmony_audio_handler.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/audio_providers.dart';
import '../../state/track_index.dart';
import '../widgets/album_art.dart';
import '../widgets/search_sort_bar.dart';
import '../widgets/track_list.dart';

/// Library page with TabBar for sub-tabs: Folders, Albums, Artists, Genres,
/// Playlists, Tracks. Replaces the former flat LibraryPage.
class LibraryTabsPage extends ConsumerStatefulWidget {
  const LibraryTabsPage({super.key});

  @override
  ConsumerState<LibraryTabsPage> createState() => _LibraryTabsPageState();
}

class _LibraryTabsPageState extends ConsumerState<LibraryTabsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Text(
            l10n.library,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: <Widget>[
            Tab(text: l10n.folders),
            Tab(text: l10n.albums),
            Tab(text: l10n.artists),
            Tab(text: l10n.genres),
            Tab(text: l10n.playlists),
            Tab(text: l10n.tracks),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: const <Widget>[
              _FoldersTab(),
              _AlbumsTab(),
              _ArtistsTab(),
              _GenresTab(),
              _PlaylistsTab(),
              _TracksTab(),
            ],
          ),
        ),
      ],
    );
  }
}

/// Shared search/sort state for every library tab. Keeping the state alive
/// means a query or sort choice survives switching between tabs.
abstract class _LibraryTabState<T extends ConsumerStatefulWidget>
    extends ConsumerState<T> with AutomaticKeepAliveClientMixin {
  String _query = '';
  LibrarySort _sort = LibrarySort.name;
  bool _ascending = true;

  @override
  bool get wantKeepAlive => true;

  Widget searchSortBar(AppLocalizations l10n,
      {required List<LibrarySort> options}) {
    return SearchSortBar(
      query: _query,
      onQueryChanged: (value) => setState(() => _query = value),
      options: options,
      selected: _sort,
      onSelected: (value) => setState(() => _sort = value),
      ascending: _ascending,
      onToggleDirection: () => setState(() => _ascending = !_ascending),
    );
  }

  String get normalizedQuery => _query.trim().toLowerCase();

  bool matches(Iterable<String> fields) {
    final query = normalizedQuery;
    if (query.isEmpty) return true;
    return fields.any((field) => field.toLowerCase().contains(query));
  }

  String emptyLabel(AppLocalizations l10n, String fallback) =>
      normalizedQuery.isEmpty ? fallback : l10n.noSearchResults(_query.trim());

  int compareText(String left, String right) {
    final result = left.toLowerCase().compareTo(right.toLowerCase());
    return _ascending ? result : -result;
  }

  int compareCount(int left, int right) =>
      _ascending ? left.compareTo(right) : right.compareTo(left);
}

// ---------------------------------------------------------------------------
// Folders tab
// ---------------------------------------------------------------------------

class _FoldersTab extends ConsumerStatefulWidget {
  const _FoldersTab();

  @override
  ConsumerState<_FoldersTab> createState() => _FoldersTabState();
}

class _FoldersTabState extends _LibraryTabState<_FoldersTab> {
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final indexState = ref.watch(trackIndexProvider);
    final notifier = ref.read(trackIndexProvider.notifier);
    final handler = ref.watch(audioHandlerProvider);

    return switch (indexState) {
      TrackIndexLoading() => _CenteredText(text: l10n.loadingLibrary),
      TrackIndexDenied() => const _PermissionAction(),
      TrackIndexError(:final message) => _ErrorAction(message: message, ref: ref),
      TrackIndexReady() => _buildFolders(context, l10n, notifier, handler),
    };
  }

  Widget _buildFolders(
    BuildContext context,
    AppLocalizations l10n,
    TrackIndex notifier,
    HarmonyAudioHandler handler,
  ) {
    final folders = notifier.folders().where((folder) {
      return matches(<String>[folder.name, folder.path]);
    }).toList();
    folders.sort((a, b) => switch (_sort) {
          LibrarySort.path => compareText(a.path, b.path),
          LibrarySort.count => compareCount(a.count, b.count),
          _ => compareText(a.name, b.name),
        });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        searchSortBar(
          l10n,
          options: <LibrarySort>[
            LibrarySort.name,
            LibrarySort.path,
            LibrarySort.count,
          ],
        ),
        Expanded(
          child: folders.isEmpty
              ? _CenteredText(text: emptyLabel(l10n, l10n.noFolders))
              : RefreshIndicator(
                  onRefresh: notifier.refresh,
                  child: ListView.builder(
                    itemCount: folders.length,
                    itemBuilder: (BuildContext context, int index) {
                      final folder = folders[index];
                      return ListTile(
                        leading: const Icon(Icons.folder_rounded),
                        title: Text(
                          folder.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          l10n.trackCount(folder.count),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        trailing: IconButton(
                          tooltip: l10n.folderPlay,
                          icon: const Icon(Icons.play_circle_outline_rounded),
                          onPressed: () {
                            final tracks = notifier.tracksInFolder(folder.path);
                            if (tracks.isNotEmpty) {
                              unawaited(handler.playQueue(tracks));
                            }
                          },
                        ),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => _FolderDetail(
                                folder: folder,
                                notifier: notifier,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _FolderDetail extends ConsumerWidget {
  const _FolderDetail({
    required this.folder,
    required this.notifier,
  });

  final FolderEntry folder;
  final TrackIndex notifier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Watch the index so deleting a track from this list rebuilds it.
    ref.watch(trackIndexProvider);
    final tracks = notifier.tracksInFolder(folder.path);
    return Scaffold(
      appBar: AppBar(title: Text(folder.name)),
      body: tracks.isEmpty
          ? _CenteredText(text: l10n.emptyLibrary)
          : TrackList(tracks: tracks),
    );
  }
}

// ---------------------------------------------------------------------------
// Albums tab
// ---------------------------------------------------------------------------

class _AlbumsTab extends ConsumerStatefulWidget {
  const _AlbumsTab();

  @override
  ConsumerState<_AlbumsTab> createState() => _AlbumsTabState();
}

class _AlbumsTabState extends _LibraryTabState<_AlbumsTab> {
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final indexState = ref.watch(trackIndexProvider);
    final notifier = ref.read(trackIndexProvider.notifier);
    final handler = ref.watch(audioHandlerProvider);

    return switch (indexState) {
      TrackIndexLoading() => _CenteredText(text: l10n.loadingLibrary),
      TrackIndexDenied() => const _PermissionAction(),
      TrackIndexError(:final message) => _ErrorAction(message: message, ref: ref),
      TrackIndexReady() => _buildAlbums(context, l10n, notifier, handler),
    };
  }

  Widget _buildAlbums(
    BuildContext context,
    AppLocalizations l10n,
    TrackIndex notifier,
    HarmonyAudioHandler handler,
  ) {
    final albums = notifier.albums().where((album) {
      return matches(<String>[album.album, album.artist ?? '']);
    }).toList();
    albums.sort((a, b) => switch (_sort) {
          LibrarySort.artist =>
            compareText(a.artist ?? '', b.artist ?? ''),
          LibrarySort.count => compareCount(a.count, b.count),
          _ => compareText(a.album, b.album),
        });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        searchSortBar(
          l10n,
          options: <LibrarySort>[
            LibrarySort.name,
            LibrarySort.artist,
            LibrarySort.count,
          ],
        ),
        Expanded(
          child: albums.isEmpty
              ? _CenteredText(text: emptyLabel(l10n, l10n.noAlbums))
              : RefreshIndicator(
                  onRefresh: notifier.refresh,
                  child: ListView.builder(
                    itemCount: albums.length,
                    itemBuilder: (BuildContext context, int index) {
                      final album = albums[index];
                      return ListTile(
                        leading: ArtworkThumb(mediaId: album.id),
                        title: Text(
                          album.album,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${album.artist ?? l10n.unknownArtist} \u2022 ${l10n.trackCount(album.count)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        onTap: () {
                          final tracks = notifier.tracksInAlbum(album.album);
                          if (tracks.isNotEmpty) {
                            unawaited(handler.playQueue(tracks));
                          }
                        },
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Artists tab
// ---------------------------------------------------------------------------

class _ArtistsTab extends ConsumerStatefulWidget {
  const _ArtistsTab();

  @override
  ConsumerState<_ArtistsTab> createState() => _ArtistsTabState();
}

class _ArtistsTabState extends _LibraryTabState<_ArtistsTab> {
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final indexState = ref.watch(trackIndexProvider);
    final notifier = ref.read(trackIndexProvider.notifier);
    final handler = ref.watch(audioHandlerProvider);

    return switch (indexState) {
      TrackIndexLoading() => _CenteredText(text: l10n.loadingLibrary),
      TrackIndexDenied() => const _PermissionAction(),
      TrackIndexError(:final message) => _ErrorAction(message: message, ref: ref),
      TrackIndexReady() => _buildArtists(context, l10n, notifier, handler),
    };
  }

  Widget _buildArtists(
    BuildContext context,
    AppLocalizations l10n,
    TrackIndex notifier,
    HarmonyAudioHandler handler,
  ) {
    final artists = notifier.artists().where((artist) {
      return matches(<String>[artist.artist]);
    }).toList();
    artists.sort((a, b) => switch (_sort) {
          LibrarySort.count => compareCount(a.count, b.count),
          _ => compareText(a.artist, b.artist),
        });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        searchSortBar(
          l10n,
          options: <LibrarySort>[LibrarySort.name, LibrarySort.count],
        ),
        Expanded(
          child: artists.isEmpty
              ? _CenteredText(text: emptyLabel(l10n, l10n.noArtists))
              : RefreshIndicator(
                  onRefresh: notifier.refresh,
                  child: ListView.builder(
                    itemCount: artists.length,
                    itemBuilder: (BuildContext context, int index) {
                      final artist = artists[index];
                      return ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.person_rounded),
                        ),
                        title: Text(
                          artist.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          l10n.trackCount(artist.count),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        onTap: () {
                          final tracks = notifier.tracksByArtist(artist.artist);
                          if (tracks.isNotEmpty) {
                            unawaited(handler.playQueue(tracks));
                          }
                        },
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Genres tab (derived from MediaStore genre tags)
// ---------------------------------------------------------------------------

class _GenresTab extends ConsumerStatefulWidget {
  const _GenresTab();

  @override
  ConsumerState<_GenresTab> createState() => _GenresTabState();
}

class _GenresTabState extends _LibraryTabState<_GenresTab> {
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final indexState = ref.watch(trackIndexProvider);
    final notifier = ref.read(trackIndexProvider.notifier);
    final handler = ref.watch(audioHandlerProvider);

    return switch (indexState) {
      TrackIndexLoading() => _CenteredText(text: l10n.loadingLibrary),
      TrackIndexDenied() => const _PermissionAction(),
      TrackIndexError(:final message) => _ErrorAction(message: message, ref: ref),
      TrackIndexReady() => _buildGenres(context, l10n, notifier, handler),
    };
  }

  Widget _buildGenres(
    BuildContext context,
    AppLocalizations l10n,
    TrackIndex notifier,
    HarmonyAudioHandler handler,
  ) {
    final genres = notifier.genres().where((genre) {
      return matches(<String>[genre.genre]);
    }).toList();
    genres.sort((a, b) => switch (_sort) {
          LibrarySort.count => compareCount(a.count, b.count),
          _ => compareText(a.genre, b.genre),
        });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        searchSortBar(
          l10n,
          options: <LibrarySort>[LibrarySort.name, LibrarySort.count],
        ),
        Expanded(
          child: genres.isEmpty
              ? _CenteredText(text: emptyLabel(l10n, l10n.noGenres))
              : RefreshIndicator(
                  onRefresh: notifier.refresh,
                  child: ListView.builder(
                    itemCount: genres.length,
                    itemBuilder: (BuildContext context, int index) {
                      final genre = genres[index];
                      return ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.music_note_rounded),
                        ),
                        title: Text(
                          genre.genre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          l10n.trackCount(genre.count),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        onTap: () {
                          final tracks = notifier.tracksInGenre(genre.genre);
                          if (tracks.isNotEmpty) {
                            unawaited(handler.playQueue(tracks));
                          }
                        },
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Playlists tab
// ---------------------------------------------------------------------------

class _PlaylistsTab extends ConsumerStatefulWidget {
  const _PlaylistsTab();

  @override
  ConsumerState<_PlaylistsTab> createState() => _PlaylistsTabState();
}

class _PlaylistsTabState extends _LibraryTabState<_PlaylistsTab> {
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final indexState = ref.watch(trackIndexProvider);
    final notifier = ref.read(trackIndexProvider.notifier);

    return switch (indexState) {
      TrackIndexLoading() => _CenteredText(text: l10n.loadingLibrary),
      TrackIndexDenied() => const _PermissionAction(),
      TrackIndexError(:final message) => _ErrorAction(message: message, ref: ref),
      TrackIndexReady() => _buildPlaylists(context, l10n, notifier),
    };
  }

  Widget _buildPlaylists(
    BuildContext context,
    AppLocalizations l10n,
    TrackIndex notifier,
  ) {
    return FutureBuilder<List<PlaylistInfo>>(
      future: notifier.playlists(),
      builder: (BuildContext context, AsyncSnapshot<List<PlaylistInfo>> snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final playlists = (snap.data ?? const <PlaylistInfo>[])
            .where((playlist) => matches(<String>[playlist.name]))
            .toList();
        playlists.sort((a, b) => compareText(a.name, b.name));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            searchSortBar(l10n, options: <LibrarySort>[LibrarySort.name]),
            Expanded(
              child: playlists.isEmpty
                  ? _CenteredText(
                      text: emptyLabel(l10n, l10n.emptyPlaylists),
                    )
                  : ListView.builder(
                      itemCount: playlists.length,
                      itemBuilder: (BuildContext context, int index) {
                        final pl = playlists[index];
                        return ListTile(
                          leading: const Icon(Icons.queue_music_rounded),
                          title: Text(pl.name),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => _PlaylistDetail(
                                  playlist: pl,
                                  notifier: notifier,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _PlaylistDetail extends ConsumerWidget {
  const _PlaylistDetail({
    required this.playlist,
    required this.notifier,
  });

  final PlaylistInfo playlist;
  final TrackIndex notifier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Re-query the playlist when tracks are deleted from this list.
    ref.watch(trackIndexProvider);
    return Scaffold(
      appBar: AppBar(title: Text(playlist.name)),
      body: FutureBuilder<List<LocalTrack>>(
        future: notifier.tracksInPlaylist(playlist.id),
        builder: (BuildContext context, AsyncSnapshot<List<LocalTrack>> snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final tracks = snap.data ?? const <LocalTrack>[];
          if (tracks.isEmpty) {
            return _CenteredText(text: l10n.emptyLibrary);
          }
          return TrackList(tracks: tracks);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tracks tab
// ---------------------------------------------------------------------------

class _TracksTab extends ConsumerStatefulWidget {
  const _TracksTab();

  @override
  ConsumerState<_TracksTab> createState() => _TracksTabState();
}

class _TracksTabState extends _LibraryTabState<_TracksTab> {
  bool _favoritesOnly = false;

  int _compare(LocalTrack a, LocalTrack b) {
    return switch (_sort) {
      LibrarySort.artist => compareText(a.artist, b.artist),
      LibrarySort.album => compareText(a.album ?? '', b.album ?? ''),
      LibrarySort.duration =>
        _ascending
            ? a.duration.compareTo(b.duration)
            : b.duration.compareTo(a.duration),
      _ => compareText(a.title, b.title),
    };
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final indexState = ref.watch(trackIndexProvider);

    return switch (indexState) {
      TrackIndexLoading() => _CenteredText(text: l10n.loadingLibrary),
      TrackIndexDenied() => const _PermissionAction(),
      TrackIndexError(:final message) => _ErrorAction(message: message, ref: ref),
      TrackIndexReady(:final tracks) => _buildTrackList(l10n, tracks),
    };
  }

  Widget _buildTrackList(AppLocalizations l10n, List<LocalTrack> tracks) {
    final favorites =
        ref.watch(favoritesProvider).valueOrNull ?? const <String>{};
    final sorted = List<LocalTrack>.of(tracks)..sort(_compare);
    final visible = sorted.where((track) {
      if (_favoritesOnly && !favorites.contains(track.id)) return false;
      return matches(<String>[track.title, track.artist, track.album ?? '']);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        searchSortBar(
          l10n,
          options: <LibrarySort>[
            LibrarySort.name,
            LibrarySort.artist,
            LibrarySort.album,
            LibrarySort.duration,
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: <Widget>[
              Text(
                l10n.trackCount(visible.length),
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const Spacer(),
              FilterChip(
                label: Text(l10n.favoritesOnly),
                selected: _favoritesOnly,
                onSelected: (value) =>
                    setState(() => _favoritesOnly = value),
              ),
            ],
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? _CenteredText(
                  text: emptyLabel(
                    l10n,
                    _favoritesOnly ? l10n.noFavorites : l10n.emptyLibrary,
                  ),
                )
              : TrackList(
                  tracks: visible,
                  onRefresh:
                      ref.read(trackIndexProvider.notifier).refresh,
                ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Shared widgets
// ---------------------------------------------------------------------------

class _CenteredText extends StatelessWidget {
  const _CenteredText({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
    );
  }
}

class _PermissionAction extends ConsumerWidget {
  const _PermissionAction();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.lock_outline_rounded,
            size: 48,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            l10n.permissionRequiredTitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            l10n.permissionRequiredBody,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => unawaited(
              ref.read(trackIndexProvider.notifier).requestPermission(),
            ),
            icon: const Icon(Icons.perm_media_rounded),
            label: Text(l10n.grantAccessButton),
          ),
        ],
      ),
    );
  }
}

class _ErrorAction extends ConsumerWidget {
  const _ErrorAction({required this.message, required this.ref});

  final String message;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.error_outline_rounded,
            size: 48,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          FilledButton.tonal(
            onPressed: () => unawaited(
              ref.read(trackIndexProvider.notifier).refresh(),
            ),
            child: Text(l10n.retryButton),
          ),
        ],
      ),
    );
  }
}
