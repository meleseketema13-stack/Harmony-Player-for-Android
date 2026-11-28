import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';

/// Fields the library pages can be sorted by. Each tab supplies the subset
/// that makes sense for its entries.
enum LibrarySort {
  name,
  artist,
  album,
  duration,
  count,
  path;

  String label(AppLocalizations l10n) => switch (this) {
        LibrarySort.name => l10n.sortByName,
        LibrarySort.artist => l10n.sortByArtist,
        LibrarySort.album => l10n.sortByAlbum,
        LibrarySort.duration => l10n.sortByDuration,
        LibrarySort.count => l10n.sortByCount,
        LibrarySort.path => l10n.sortByPath,
      };
}

/// Search field plus sort-field menu and ascending/descending toggle.
///
/// Shared by all six library tabs (and the favorites page) so every list
/// behaves the same way: type to filter, pick a field, flip the direction.
class SearchSortBar extends StatefulWidget {
  const SearchSortBar({
    super.key,
    required this.query,
    required this.onQueryChanged,
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.ascending,
    required this.onToggleDirection,
    this.hint,
  });

  final String query;
  final ValueChanged<String> onQueryChanged;
  final List<LibrarySort> options;
  final LibrarySort selected;
  final ValueChanged<LibrarySort> onSelected;
  final bool ascending;
  final VoidCallback onToggleDirection;
  final String? hint;

  @override
  State<SearchSortBar> createState() => _SearchSortBarState();
}

class _SearchSortBarState extends State<SearchSortBar> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.query);

  @override
  void didUpdateWidget(covariant SearchSortBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query && _controller.text != widget.query) {
      _controller.text = widget.query;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sorts = widget.options.contains(widget.selected)
        ? widget.options
        : <LibrarySort>[widget.selected, ...widget.options];
    final selected = sorts.contains(widget.selected)
        ? widget.selected
        : sorts.first;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: _controller,
              decoration: InputDecoration(
                hintText: widget.hint ?? l10n.searchHint,
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: widget.query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l10n.cancel,
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _controller.clear();
                          widget.onQueryChanged('');
                        },
                      ),
                isDense: true,
                border: const OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.search,
              onChanged: widget.onQueryChanged,
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<LibrarySort>(
            tooltip: l10n.sortBy,
            icon: const Icon(Icons.sort_rounded),
            initialValue: selected,
            onSelected: widget.onSelected,
            itemBuilder: (BuildContext context) => <PopupMenuEntry<LibrarySort>>[
              for (final option in sorts)
                PopupMenuItem<LibrarySort>(
                  value: option,
                  child: Text(option.label(l10n)),
                ),
            ],
          ),
          IconButton(
            tooltip: widget.ascending ? l10n.sortAscending : l10n.sortDescending,
            icon: Icon(widget.ascending
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded),
            onPressed: widget.onToggleDirection,
          ),
        ],
      ),
    );
  }
}
