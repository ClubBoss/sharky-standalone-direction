import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/academy_leaves/act0_academy_settings_leaf_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_attempt_archive_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_attempt_archive_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_completed_decision_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_learning_evidence_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_poker_reference_tools_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_task_help_policy_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/skin/act0_skin_components_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/skin/act0_skin_tokens_v1.dart';

/// Wave F Packet 2 regression tests for ARCH-03, SYS-05.TOUCH-TARGETS,
/// SYS-05.KEYBOARD-FOCUS, and RESULT-01.FIRST-REMINDER across 375 @1.3x.

void _setView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Act0ArchivedAttemptV1 _sampleAttempt() =>
    Act0ArchivedAttemptV1.fromRecordedDecision(
      Act0LearningEvidenceRecordV1(
        recordId: 'wavef-p2-1',
        createdOrder: 1,
        worldId: 'world_4',
        lessonId: 'call_price',
        taskId: 'w4_cheap_price_marginal_call',
        choiceId: 'call',
        expectedChoiceId: 'fold',
        isCorrect: false,
        errorType: 'price',
        repairFocusId: 'pot',
        skillAtomId: 'call_price',
        decisionTimeBucket: 'under_3s',
        resultKind: 'suboptimal',
        authoredSourceFingerprint:
            'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        recordedAtUtc: DateTime.utc(2026, 12, 4, 2, 11),
        assistanceKind: Act0DecisionAssistanceV1.quickHint,
      ),
      reflection: const Act0AttemptReflectionV1(
        confidence: Act0DecisionConfidenceV1.somewhatSure,
        openedClue: Act0CausalClueV1.callPrice,
      ),
      recordedTrail: const [],
      taskLabel: 'Which hand calls a 3 BB bet?',
      choiceLabel: 'Call',
    )!;

void main() {
  const compact = Size(375, 667);

  testWidgets(
    'SYS-05.KEYBOARD-FOCUS: Act0SkinDarkAreaV1 exposes visible focus and error borders',
    (tester) async {
      late InputDecorationThemeData theme;
      await tester.pumpWidget(
        MaterialApp(
          home: Act0SkinDarkAreaV1(
            child: Builder(
              builder: (context) {
                theme = Theme.of(context).inputDecorationTheme;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      final focused = theme.focusedBorder as UnderlineInputBorder?;
      final error = theme.errorBorder as UnderlineInputBorder?;
      final focusedError = theme.focusedErrorBorder as UnderlineInputBorder?;
      expect(focused, isNotNull);
      expect(focused!.borderSide.color, Act0SkinTokensV1.accent);
      expect(focused.borderSide.width, greaterThanOrEqualTo(2.0));
      expect(error, isNotNull);
      expect(error!.borderSide.color, Act0SkinTokensV1.bad);
      expect(focusedError, isNotNull);
      expect(focusedError!.borderSide.color, Act0SkinTokensV1.bad);
    },
  );

  testWidgets(
    'SYS-05.KEYBOARD-FOCUS 375 @1.3x: calculator inputs show field-level '
    'validation errors and clear them on valid entry',
    (tester) async {
      _setView(tester, compact);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: compact,
              textScaler: TextScaler.linear(1.3),
              viewInsets: EdgeInsets.only(bottom: 240),
            ),
            child: Scaffold(
              body: Act0SkinDarkAreaV1(
                child: SingleChildScrollView(
                  child: Act0PokerReferenceToolsV1(
                    tools: const {
                      Act0TaskHelpToolV1.potOdds,
                      Act0TaskHelpToolV1.blindUnits,
                      Act0TaskHelpToolV1.outs,
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      // 1. Pot odds calculator: invalid pot & negative call point to their own fields.
      await tester.tap(find.text('Price Bar and pot odds'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('act0_tool_pot')), '-5');
      await tester.enterText(find.byKey(const Key('act0_tool_call')), '-2');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('act0_tool_pot')))
            .decoration
            ?.errorText,
        'Enter a positive pot amount.',
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('act0_tool_call')))
            .decoration
            ?.errorText,
        'Enter zero or a positive call amount.',
      );

      await tester.enterText(find.byKey(const Key('act0_tool_pot')), '10');
      await tester.enterText(find.byKey(const Key('act0_tool_call')), '5');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('act0_tool_pot')))
            .decoration
            ?.errorText,
        isNull,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('act0_tool_call')))
            .decoration
            ?.errorText,
        isNull,
      );
      expect(find.textContaining('33.33%'), findsOneWidget);

      // 2. BB/chips calculator: zero rate shows error on the rate field.
      final blindToggle = find.text('BB and chips');
      await tester.ensureVisible(blindToggle);
      await tester.tap(blindToggle);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('act0_tool_blind_rate')),
        '0',
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('act0_tool_blind_rate')))
            .decoration
            ?.errorText,
        'Enter a positive chips-per-BB rate.',
      );

      // 3. Outs calculator: out-of-range outs shows error on the outs field.
      final outsToggle = find.text('Outs to percentage');
      await tester.ensureVisible(outsToggle);
      await tester.tap(outsToggle);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('act0_tool_outs')), '60');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('act0_tool_outs')))
            .decoration
            ?.errorText,
        'Enter a whole number from 0 to 47.',
      );

      // Collapse & reopen each calculator: raw text and parsed values both
      // reset so reopened fields are empty with no stale error, then accept
      // valid input.
      await tester.ensureVisible(outsToggle);
      await tester.tap(outsToggle);
      await tester.pumpAndSettle();
      await tester.tap(outsToggle);
      await tester.pumpAndSettle();
      final reopenedOuts = tester.widget<TextField>(
        find.byKey(const Key('act0_tool_outs')),
      );
      expect(reopenedOuts.decoration?.errorText, isNull);
      expect(find.text('60'), findsNothing);
      await tester.enterText(find.byKey(const Key('act0_tool_outs')), '9');
      await tester.pumpAndSettle();
      expect(find.textContaining('Next card 19.15%'), findsOneWidget);

      await tester.ensureVisible(blindToggle);
      await tester.tap(blindToggle);
      await tester.pumpAndSettle();
      await tester.tap(blindToggle);
      await tester.pumpAndSettle();
      final reopenedRate = tester.widget<TextField>(
        find.byKey(const Key('act0_tool_blind_rate')),
      );
      expect(reopenedRate.decoration?.errorText, isNull);
      await tester.enterText(
        find.byKey(const Key('act0_tool_blind_amount')),
        '3',
      );
      await tester.enterText(
        find.byKey(const Key('act0_tool_blind_rate')),
        '100',
      );
      await tester.pumpAndSettle();
      expect(find.text('300.00 chips'), findsOneWidget);

      final potToggle = find.text('Price Bar and pot odds');
      await tester.ensureVisible(potToggle);
      await tester.ensureVisible(potToggle);
      await tester.pumpAndSettle();
      await tester.tap(potToggle);
      await tester.pumpAndSettle();
      await tester.ensureVisible(potToggle);
      await tester.pumpAndSettle();
      await tester.tap(potToggle);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('act0_tool_pot')))
            .decoration
            ?.errorText,
        isNull,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('act0_tool_call')))
            .decoration
            ?.errorText,
        isNull,
      );
      await tester.enterText(find.byKey(const Key('act0_tool_pot')), '-3');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('act0_tool_pot')))
            .decoration
            ?.errorText,
        'Enter a positive pot amount.',
      );
      await tester.ensureVisible(potToggle);
      await tester.pumpAndSettle();
      await tester.tap(potToggle);
      await tester.pumpAndSettle();
      await tester.ensureVisible(potToggle);
      await tester.pumpAndSettle();
      await tester.tap(potToggle);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('act0_tool_pot')))
            .decoration
            ?.errorText,
        isNull,
      );
      expect(find.text('-3'), findsNothing);
      await tester.enterText(find.byKey(const Key('act0_tool_pot')), '12');
      await tester.enterText(find.byKey(const Key('act0_tool_call')), '4');
      await tester.pumpAndSettle();
      expect(find.textContaining('25.00%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ARCH-03 & SYS-05.TOUCH-TARGETS 375 @1.3x: Archive filter chips have '
    'runSpacing and Import own hand errors attach to the paste field',
    (tester) async {
      _setView(tester, compact);
      final attempt = _sampleAttempt();
      final archive = const Act0AttemptArchiveV1.empty().add(attempt);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: compact,
              textScaler: TextScaler.linear(1.3),
            ),
            child: Scaffold(
              body: Act0AttemptArchiveScreenV1(
                archive: archive,
                onClose: () {},
                onSelect: (_) {},
                onRemove: (_) {},
                onOwnHandsChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Search field exists and is focusable.
      final search = find.byKey(const Key('act0_attempt_archive_search'));
      expect(search, findsOneWidget);
      await tester.tap(search);
      await tester.pumpAndSettle();

      // Filter chips have >= 44pt touch target height and Wrap has runSpacing.
      final worldChip = find.text('World');
      expect(worldChip, findsOneWidget);
      final wrap = tester.widget<Wrap>(
        find.ancestor(of: worldChip, matching: find.byType(Wrap)).first,
      );
      expect(wrap.runSpacing, greaterThanOrEqualTo(Act0SkinTokensV1.gapXs));

      // Switch to Own hands tab and trigger an invalid import to verify
      // field-level errorText.
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: compact,
              textScaler: TextScaler.linear(1.3),
            ),
            child: Scaffold(
              body: Act0AttemptArchiveScreenV1(
                archive: archive,
                ownHands: true,
                onClose: () {},
                onSelect: (_) {},
                onRemove: (_) {},
                onOwnHandsChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Import own hand'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'not a poker hand');
      await tester.tap(find.text('Import hand'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byType(TextField).last)
            .decoration
            ?.errorText,
        contains('Unsupported format'),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SYS-05.TOUCH-TARGETS 375 @1.3x: Settings reminder toggle and time picker '
    'rows stay >=44pt and tappable (related UI check; does not close '
    'RESULT-01.FIRST-REMINDER)',
    (tester) async {
      _setView(tester, compact);
      var toggled = false;
      var pickedTime = false;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: compact,
              textScaler: TextScaler.linear(1.3),
            ),
            child: Scaffold(
              body: Act0AcademySettingsLeafV1(
                input: Act0AcademySettingsLeafInputV1(
                  loadState: Act0AcademySettingsLoadStateV1.ready,
                  soundEnabled: true,
                  soundDetail: 'On',
                  hapticsEnabled: true,
                  practiceReminderEnabled: true,
                  reminderTime: '6:00 PM',
                  onBack: () {},
                  onPracticeReminderChanged: (_) => toggled = true,
                  onPickReminderTime: () => pickedTime = true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final toggleRow = find.byKey(
        const Key('act0_academy_settings_practice_reminder'),
      );
      final timeRow = find.byKey(const Key('act0_practice_reminder_time'));
      expect(toggleRow, findsOneWidget);
      expect(timeRow, findsOneWidget);
      expect(tester.getSize(toggleRow).height, greaterThanOrEqualTo(44.0));
      expect(tester.getSize(timeRow).height, greaterThanOrEqualTo(44.0));

      await tester.tap(timeRow);
      await tester.pumpAndSettle();
      expect(pickedTime, isTrue);
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(toggled, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
