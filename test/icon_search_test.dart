import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_vector_icons/flutter_vector_icons.dart';
import 'package:todo/icons/icon_catalog.g.dart';
import 'package:todo/models/category.dart';
import 'package:todo/screens/icon_search_screen.dart';

void main() {
  test('resolves catalog names, old short names and unknown names', () {
    expect(Category.iconFor('Feather/heart'), Feather.heart);
    expect(Category.iconFor('bowl'), Entypo.bowl);
    expect(Category.iconFor('Feather/nope'), Category.defaultIcon);
    expect(Category.iconFor(null), Category.defaultIcon);
    expect(iconCatalog, hasLength(16));
  });

  testWidgets('searches by provider and returns the chosen name', (
    tester,
  ) async {
    String? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder:
              (context) => TextButton(
                child: const Text('open'),
                onPressed: () async {
                  chosen = await Navigator.of(context).push<String>(
                    MaterialPageRoute(
                      builder: (_) => const IconSearchScreen(color: Colors.red),
                    ),
                  );
                },
              ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.textContaining('AntDesign ('), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzzz');
    await tester.pump();
    expect(find.text('No icons found'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'add to list');
    await tester.pump();
    expect(find.textContaining('Entypo ('), findsOneWidget);
    expect(find.textContaining('AntDesign ('), findsNothing);

    await tester.tap(find.text('add_to_list').first);
    await tester.pumpAndSettle();
    expect(chosen, endsWith('/add_to_list'));
    expect(Category.iconFor(chosen), isNot(Category.defaultIcon));
  });
}
