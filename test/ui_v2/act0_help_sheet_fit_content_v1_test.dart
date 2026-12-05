import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_glossary_sheet_v1.dart';

/// Term-only Help sizes to its content: no tall empty panel under the last
/// definition, for short and long term lists, at normal and large text.
void main() {
  for (final (label, size, scale) in [
    ('430', const Size(430, 932), 1.0),
    ('393', const Size(393, 852), 1.0),
    ('375x1.3', const Size(375, 812), 1.3),
  ]) {
    for (final (name, text, lastKey) in [
      ('two terms', 'Check or bluff?', 'act0_glossary_term_bluff'),
      (
        'three terms',
        'Check, bet and raise, or bluff?',
        'act0_glossary_term_bluff',
      ),
    ]) {
      testWidgets('Help fits its content, $name, $label', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showAct0GlossarySheetV1(
                    context,
                    taskText: text,
                    tools: const {},
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        // Open, close, reopen: nothing stale or failing on the second open.
        for (var i = 0; i < 2; i++) {
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          final last = find.byKey(Key(lastKey));
          expect(last, findsOneWidget);
          final gap = size.height - tester.getBottomRight(last).dy;
          expect(gap, lessThan(110 * scale), reason: 'empty space under help');
          expect(
            find.byKey(const Key('act0_glossary_close')).hitTestable(),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          await tester.tap(find.byKey(const Key('act0_glossary_close')));
          await tester.pumpAndSettle();
        }
      });
    }
  }
}
