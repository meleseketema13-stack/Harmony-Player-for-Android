import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:harmony_player/l10n/generated/app_localizations.dart';
import 'package:harmony_player/ui/widgets/search_sort_bar.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SizedBox(width: 400, child: child)),
  );
}

void main() {
  testWidgets('SearchSortBar reports queries, sort field and direction',
      (tester) async {
    var query = '';
    var sort = LibrarySort.name;
    var ascending = true;

    await tester.pumpWidget(_wrap(StatefulBuilder(
      builder: (BuildContext context, StateSetter setState) => SearchSortBar(
        query: query,
        onQueryChanged: (value) => setState(() => query = value),
        options: const <LibrarySort>[
          LibrarySort.name,
          LibrarySort.artist,
          LibrarySort.duration,
        ],
        selected: sort,
        onSelected: (value) => setState(() => sort = value),
        ascending: ascending,
        onToggleDirection: () => setState(() => ascending = !ascending),
      ),
    )));

    await tester.enterText(find.byType(TextField), 'jazz');
    await tester.pump();
    expect(query, 'jazz');

    await tester.tap(find.byIcon(Icons.clear_rounded));
    await tester.pump();
    expect(query, isEmpty);

    await tester.tap(find.byIcon(Icons.sort_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Artist'));
    await tester.pumpAndSettle();
    expect(sort, LibrarySort.artist);

    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    expect(ascending, isFalse);
  });
}
