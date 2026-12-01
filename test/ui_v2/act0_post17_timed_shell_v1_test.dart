import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_curriculum_pilot_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_timed_decision_shell_v1.dart';

import '../support/act0_catalog_snapshot_v1.dart';

const _limit = Duration(seconds: 10);

Act0LessonTaskV1 get _task => catalogTasks
    .singleWhere((row) => row.task.taskId == 'w4_good_price_call')
    .task;

Act0RunnerOptionV1 get _preferred =>
    _task.runner.options.singleWhere(act0RunnerOptionIsPreferredV1);

Widget _app({
  required Duration Function() elapsedNow,
  required ValueChanged<Act0TimedDecisionResolutionV1> onResolved,
  String attemptId = 'attempt-1',
  Widget fallback = const Text('ordinary untimed path'),
  MediaQueryData? mediaQueryData,
}) {
  return MaterialApp(
    builder: mediaQueryData == null
        ? null
        : (context, child) => MediaQuery(data: mediaQueryData, child: child!),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 280,
          child: Act0TimedDecisionShellV1(
            attemptId: attemptId,
            task: _task,
            timeLimit: _limit,
            fallback: fallback,
            elapsedNow: elapsedNow,
            tickInterval: const Duration(milliseconds: 10),
            onResolved: onResolved,
            builder: (context, state, submit) => ElevatedButton(
              key: const ValueKey('timed-answer'),
              onPressed: submit == null ? null : () => submit(_preferred.id),
              child: Text(state.phase.name),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  test('remaining time formatting rounds up and clamps at zero', () {
    expect(act0FormatTimedDecisionRemainingV1(_limit), '0:10');
    expect(
      act0FormatTimedDecisionRemainingV1(
        const Duration(minutes: 2, milliseconds: 1),
      ),
      '2:01',
    );
    expect(
      act0FormatTimedDecisionRemainingV1(const Duration(microseconds: 1)),
      '0:01',
    );
    expect(act0FormatTimedDecisionRemainingV1(Duration.zero), '0:00');
    expect(
      act0FormatTimedDecisionRemainingV1(const Duration(seconds: -1)),
      '0:00',
    );
  });

  testWidgets(
    'default build preserves fallback and starts no clock',
    (tester) async {
      var clockReads = 0;
      final resolutions = <Act0TimedDecisionResolutionV1>[];
      await tester.pumpWidget(
        _app(
          elapsedNow: () {
            clockReads++;
            return const Duration(days: 1);
          },
          onResolved: resolutions.add,
        ),
      );
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('ordinary untimed path'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('act0_post17_timer_semantics')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('timed-answer')), findsNothing);
      expect(clockReads, 0);
      expect(resolutions, isEmpty);
    },
    skip: act0CurriculumPilotEnabledV1,
  );

  testWidgets(
    'pilot expiry is announced once and disables submission',
    (tester) async {
      var elapsed = Duration.zero;
      final resolutions = <Act0TimedDecisionResolutionV1>[];
      await tester.pumpWidget(
        _app(elapsedNow: () => elapsed, onResolved: resolutions.add),
      );

      expect(find.text('0:10'), findsOneWidget);
      var semantics = tester.getSemantics(
        find.byKey(const ValueKey('act0_post17_timer_semantics')),
      );
      expect(semantics.label, contains('Time remaining'));
      expect(semantics.value, contains('10 seconds'));
      expect(semantics.flagsCollection.isLiveRegion, isFalse);

      elapsed = const Duration(milliseconds: 9100);
      await tester.pump(const Duration(milliseconds: 10));
      expect(find.text('0:01'), findsOneWidget);

      elapsed = _limit;
      await tester.pump(const Duration(milliseconds: 10));
      expect(resolutions, hasLength(1));
      expect(resolutions.single.expired, isTrue);
      expect(resolutions.single.optionId, isNull);
      expect(resolutions.single.quality, Act0FeedbackQualityV1.wrong);
      expect(find.text('Time expired'), findsOneWidget);
      expect(
        tester
            .widget<ElevatedButton>(find.byKey(const ValueKey('timed-answer')))
            .onPressed,
        isNull,
      );
      semantics = tester.getSemantics(
        find.byKey(const ValueKey('act0_post17_timer_semantics')),
      );
      expect(semantics.label, contains('Time expired'));
      expect(semantics.value, contains('Decision closed'));
      expect(semantics.flagsCollection.isLiveRegion, isTrue);

      elapsed = const Duration(minutes: 1);
      await tester.pump(const Duration(seconds: 1));
      expect(resolutions, hasLength(1));
    },
    skip: !act0CurriculumPilotEnabledV1,
  );

  testWidgets(
    'authored grade wins before expiry but never at deadline',
    (tester) async {
      var elapsed = const Duration(milliseconds: 9999);
      final resolutions = <Act0TimedDecisionResolutionV1>[];
      await tester.pumpWidget(
        _app(elapsedNow: () => elapsed, onResolved: resolutions.add),
      );
      await tester.tap(find.byKey(const ValueKey('timed-answer')));
      await tester.pump();

      expect(resolutions, hasLength(1));
      expect(resolutions.single.expired, isFalse);
      expect(resolutions.single.optionId, _preferred.id);
      expect(resolutions.single.quality, _preferred.quality);

      await tester.pumpWidget(const SizedBox.shrink());
      resolutions.clear();
      elapsed = _limit;
      await tester.pumpWidget(
        _app(elapsedNow: () => elapsed, onResolved: resolutions.add),
      );
      await tester.tap(find.byKey(const ValueKey('timed-answer')));
      await tester.pump();

      expect(resolutions, hasLength(1));
      expect(resolutions.single.expired, isTrue);
      expect(resolutions.single.optionId, _preferred.id);
      expect(resolutions.single.quality, Act0FeedbackQualityV1.wrong);
    },
    skip: !act0CurriculumPilotEnabledV1,
  );

  testWidgets(
    'stale submit cannot resolve replacement and current submit stays valid',
    (tester) async {
      var elapsed = Duration.zero;
      var attemptId = 'attempt-1';
      late StateSetter rebuild;
      ValueChanged<String>? firstSubmit;
      ValueChanged<String>? currentSubmit;
      final resolutions = <Act0TimedDecisionResolutionV1>[];

      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return Act0TimedDecisionShellV1(
                attemptId: attemptId,
                task: _task,
                timeLimit: _limit,
                fallback: const Text('fallback'),
                elapsedNow: () => elapsed,
                tickInterval: const Duration(milliseconds: 10),
                onResolved: resolutions.add,
                builder: (context, state, submit) {
                  if (submit != null) {
                    if (attemptId == 'attempt-1') {
                      firstSubmit ??= submit;
                    } else {
                      currentSubmit = submit;
                    }
                  }
                  return Text(state.phase.name);
                },
              );
            },
          ),
        ),
      );

      elapsed = const Duration(seconds: 9);
      await tester.pump(const Duration(milliseconds: 10));
      rebuild(() {
        attemptId = 'attempt-2';
        elapsed = Duration.zero;
      });
      await tester.pump();
      expect(find.text('0:10'), findsOneWidget);
      expect(resolutions, isEmpty);

      expect(() => firstSubmit!(_preferred.id), returnsNormally);
      await tester.pump();
      expect(resolutions, isEmpty);
      expect(find.text('active'), findsOneWidget);

      expect(() => currentSubmit!(_preferred.id), returnsNormally);
      await tester.pump();
      expect(resolutions, hasLength(1));
      expect(resolutions.single.expired, isFalse);
      expect(resolutions.single.optionId, _preferred.id);
      expect(resolutions.single.quality, _preferred.quality);

      expect(() => currentSubmit!(_preferred.id), returnsNormally);
      await tester.pump();
      expect(resolutions, hasLength(1));
    },
    skip: !act0CurriculumPilotEnabledV1,
  );

  testWidgets(
    'held submit callback is inert after disposal',
    (tester) async {
      var elapsed = Duration.zero;
      ValueChanged<String>? heldSubmit;
      final resolutions = <Act0TimedDecisionResolutionV1>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Act0TimedDecisionShellV1(
            attemptId: 'disposed-attempt',
            task: _task,
            timeLimit: _limit,
            fallback: const Text('fallback'),
            elapsedNow: () => elapsed,
            tickInterval: const Duration(milliseconds: 10),
            onResolved: resolutions.add,
            builder: (context, state, submit) {
              heldSubmit ??= submit;
              return Text(state.phase.name);
            },
          ),
        ),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      elapsed = const Duration(seconds: 1);
      expect(() => heldSubmit!(_preferred.id), returnsNormally);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(resolutions, isEmpty);
    },
    skip: !act0CurriculumPilotEnabledV1,
  );

  testWidgets(
    'large text and reduced motion keep timer readable',
    (tester) async {
      await tester.pumpWidget(
        _app(
          elapsedNow: () => Duration.zero,
          onResolved: (_) {},
          mediaQueryData: const MediaQueryData(
            textScaler: TextScaler.linear(2),
            disableAnimations: true,
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Time remaining'), findsOneWidget);
      expect(find.text('0:10'), findsOneWidget);
    },
    skip: !act0CurriculumPilotEnabledV1,
  );
}
