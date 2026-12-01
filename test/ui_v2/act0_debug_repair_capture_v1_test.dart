import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/app_root.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'repair_result capture opens the canonical target result screen',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final entry = parseAct0ControlledDemoHarnessEntryV1(
        Uri(
          queryParameters: const <String, String>{
            'act0_capture': 'repair_result',
          },
        ),
      );
      expect(entry, isNotNull);

      await tester.pumpWidget(
        MaterialApp(
          home: Act0ShellPreviewScreenV1(
            showPlacementOnStart: false,
            debugHarnessEntry: entry,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final runner = tester.widget<Act0LessonRunnerShellV1>(
        find.byType(Act0LessonRunnerShellV1),
      );
      expect(runner.selectedTaskId, 'actions_check_drill');
      expect(runner.isRepairAttempt, isTrue);
      expect(runner.runner.phase.name, 'review');
      expect(runner.runner.selectedOptionId, 'check');
      expect(find.byKey(const Key('act0_shell_feedback_card')), findsOneWidget);
    },
  );
}
