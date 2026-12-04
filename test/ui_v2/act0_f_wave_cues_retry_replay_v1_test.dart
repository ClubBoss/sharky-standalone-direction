import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_attempt_archive_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_attempt_archive_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_attempt_replay_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_completed_decision_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_learning_evidence_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';

/// Wave F regression guard for TABLE-03.CUES, TABLE-05.RETRY-CTA, and
/// TABLE-06.REPLAY-ENTRY across 375 @1.3x and 393/430.

Act0LessonTaskV1 _task(String worldId, String taskId) => Act0ShellStateV1.sample
    .worldById(worldId)
    .lessons
    .expand((lesson) => lesson.taskList)
    .firstWhere((task) => task.taskId == taskId);

Act0LessonCardV1 _lessonOf(String worldId, String taskId) => Act0ShellStateV1
    .sample
    .worldById(worldId)
    .lessons
    .firstWhere(
      (lesson) => lesson.taskList.any((task) => task.taskId == taskId),
    );

void _setView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Act0ArchivedAttemptV1 _sampleAttempt() {
  final evidence = Act0LearningEvidenceRecordV1(
    recordId: 'wavef-replay-1',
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
  );
  return Act0ArchivedAttemptV1.fromRecordedDecision(
    evidence,
    reflection: const Act0AttemptReflectionV1(
      confidence: Act0DecisionConfidenceV1.somewhatSure,
      openedClue: Act0CausalClueV1.callPrice,
    ),
    recordedTrail: const [
      Act0ActionTrailItemV1(
        label: 'Turn: CO bets 2 BB',
        displayLabel: 'CO bets 2 BB',
      ),
      Act0ActionTrailItemV1.note(label: 'Action returns to BB'),
    ],
    taskLabel:
        'If BB holds 7-6 and you bet, which result would make the bet a bluff?',
    choiceLabel: 'BB calls with a worse hand',
  )!;
}

class _RetryCueHost extends StatefulWidget {
  const _RetryCueHost({
    required this.size,
    required this.scale,
    required this.task,
    required this.recallStep,
  });

  final Size size;
  final double scale;
  final Act0LessonTaskV1 task;
  final Act0TeachingStepV1 recallStep;

  @override
  State<_RetryCueHost> createState() => _RetryCueHostState();
}

class _RetryCueHostState extends State<_RetryCueHost> {
  String? _selected;
  int _attempt = 0;

  @override
  Widget build(BuildContext context) {
    final lesson = _lessonOf('world_4', widget.task.taskId);
    final base = widget.task.runner.copyWith(
      phase: Act0LessonPhaseV1.drill,
      teachingStepIndex: widget.task.runner.teachingSteps.length,
    );
    final runner = _selected == null
        ? base
        : base.copyWith(
            phase: Act0LessonPhaseV1.review,
            selectedOptionId: _selected,
          );
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: widget.size,
          textScaler: TextScaler.linear(widget.scale),
        ),
        child: Scaffold(
          body: Act0LessonRunnerShellV1(
            key: ValueKey('${widget.task.taskId}|$_attempt'),
            runner: runner,
            worldNumber: 4,
            selectedWorldId: 'world_4',
            selectedLessonId: lesson.lessonId,
            selectedTaskId: widget.task.taskId,
            selectedTaskTitle: widget.task.title,
            selectedTaskFamily: widget.task.resolvedTaskFamily,
            compositionFamily: widget.task.resolvedCompositionFamily,
            tablePresentation: widget.task.tablePresentation,
            theoryRecallStep: widget.recallStep,
            progressLabel: 'Step 2 of 5',
            onBack: () {},
            onContinueTheory: () {},
            onChooseOption: (option) => setState(() => _selected = option.id),
            onContinueReview: () => setState(() {
              _selected = null;
              _attempt += 1;
            }),
          ),
        ),
      ),
    );
  }
}

void main() {
  late Act0LessonTaskV1 valueTask;
  late Act0TeachingStepV1 recallStep;

  setUpAll(() {
    valueTask = _task('world_4', 'w4_value_purpose');
    recallStep = _task(
      'world_4',
      'w4_purpose_intro',
    ).runner.teachingSteps.first;
  });

  for (final (size, scale) in const [
    (Size(393, 852), 1.0),
    (Size(430, 932), 1.0),
    (Size(375, 667), 1.3),
  ]) {
    final label = '${size.width.toInt()}x${size.height.toInt()} @${scale}x';

    testWidgets(
      'TABLE-03.CUES & TABLE-05.RETRY-CTA $label: wrong answer shows clear '
      'clue feedback and reachable Retry CTA',
      (tester) async {
        _setView(tester, size);
        await tester.pumpWidget(
          _RetryCueHost(
            size: size,
            scale: scale,
            task: valueTask,
            recallStep: recallStep,
          ),
        );
        await tester.pump(const Duration(seconds: 8));
        await tester.pumpAndSettle();

        final wrong = valueTask.runner.options.firstWhere((o) => !o.isCorrect);
        final right = valueTask.runner.options.firstWhere((o) => o.isCorrect);
        final wrongBtn = find.byKey(Key('act0_shell_option_${wrong.id}'));
        await tester.ensureVisible(wrongBtn);
        await tester.pumpAndSettle();
        await tester.tap(wrongBtn);
        await tester.pumpAndSettle();

        expect(find.text('MISSED CLUE'), findsOneWidget);
        final retryCta = find.byKey(
          const Key('act0_shell_feedback_continue_cta'),
        );
        expect(retryCta, findsOneWidget);
        expect(retryCta.hitTestable(), findsOneWidget);
        final retryRect = tester.getRect(retryCta);
        expect(retryRect.height, greaterThanOrEqualTo(44.0));
        expect(retryRect.bottom, lessThanOrEqualTo(size.height));

        await tester.tap(retryCta);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 8));
        await tester.pumpAndSettle();

        final rightBtn = find.byKey(Key('act0_shell_option_${right.id}'));
        await tester.ensureVisible(rightBtn);
        await tester.pumpAndSettle();
        await tester.tap(rightBtn);
        await tester.pumpAndSettle();

        expect(retryCta.hitTestable(), findsOneWidget);
        expect(tester.getRect(retryCta).height, greaterThanOrEqualTo(44.0));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'TABLE-06.REPLAY-ENTRY 375x667 @1.3x: Archive opens Replay with >=44pt '
    'controls and vertical separation between wrapped rows',
    (tester) async {
      const size = Size(375, 667);
      _setView(tester, size);
      final attempt = _sampleAttempt();
      final archive = const Act0AttemptArchiveV1.empty()
          .add(attempt)
          .select(attempt.id);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: size,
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

      final openReplay = find.byKey(
        const Key('act0_attempt_archive_open_replay'),
      );
      await tester.ensureVisible(openReplay);
      await tester.pumpAndSettle();
      expect(openReplay.hitTestable(), findsOneWidget);
      expect(tester.getSize(openReplay).height, greaterThanOrEqualTo(44.0));

      await tester.tap(openReplay);
      await tester.pumpAndSettle();
      expect(find.byType(Act0AttemptReplayScreenV1), findsOneWidget);

      final prev = find.byKey(const Key('act0_attempt_replay_previous'));
      final next = find.byKey(const Key('act0_attempt_replay_next'));
      final play = find.byKey(const Key('act0_attempt_replay_play_pause'));
      final reset = find.byKey(const Key('act0_attempt_replay_reset'));
      for (final control in [prev, next, play, reset]) {
        expect(control, findsOneWidget);
        expect(tester.getSize(control).height, greaterThanOrEqualTo(44.0));
      }

      // On 375pt at 1.3x, Reset must wrap onto a second row below Previous and
      // keep gapXs (4pt) vertical breathing room between rows.
      final prevRect = tester.getRect(prev);
      final resetRect = tester.getRect(reset);
      expect(
        resetRect.top,
        greaterThanOrEqualTo(prevRect.bottom),
        reason: 'Reset must wrap onto a second row at 375pt @1.3x.',
      );
      expect(
        resetRect.top - prevRect.bottom,
        greaterThanOrEqualTo(3.5),
        reason: 'Wrapped Replay controls must not touch vertically.',
      );

      await tester.ensureVisible(next);
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.text('Step 1 of 2'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('act0_attempt_replay_back_to_archive')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Act0AttemptReplayScreenV1), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
