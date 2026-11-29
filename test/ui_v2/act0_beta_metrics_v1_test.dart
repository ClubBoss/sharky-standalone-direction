import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_beta_metrics_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_completed_decision_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_durable_learning_time_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_learning_evidence_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_release_support_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _first = DateTime.utc(2026, 11, 19, 12);

class _Clock implements Act0UtcClockV1 {
  DateTime time = _first;

  @override
  DateTime nowUtc() => time;
}

void main() {
  test('return windows are elapsed time and can be missed or still open', () {
    final start = DateTime.parse('2026-03-07T18:00:00-05:00');
    final beforeDay2 = DateTime.parse('2026-03-08T18:59:59-04:00');
    final atDay2 = DateTime.parse('2026-03-08T19:00:00-04:00');
    final day7 = start.add(const Duration(days: 6));
    final afterDay7 = start.add(const Duration(days: 7));
    final empty = Act0BetaActivityV1.firstVisit(start);
    expect(
      empty.visitAt(beforeDay2).day2At(beforeDay2),
      Act0BetaReturnV1.pending,
    );
    final returned = empty.visitAt(atDay2).visitAt(day7);
    expect(returned.day2At(afterDay7), Act0BetaReturnV1.returned);
    expect(returned.day7At(afterDay7), Act0BetaReturnV1.returned);
    expect(returned.visitAt(day7), same(returned));
    final late = empty.visitAt(afterDay7);
    expect(late.day2At(afterDay7), Act0BetaReturnV1.missed);
    expect(late.day7At(afterDay7), Act0BetaReturnV1.missed);
    expect(late.visitAt(atDay2), same(late));
    expect(late.day2At(start), Act0BetaReturnV1.missed);
    expect(
      empty.visitAt(start.subtract(const Duration(minutes: 1))),
      same(empty),
    );
    expect(
      empty.visitAt(start.add(const Duration(days: 2))).returnedDay2,
      isFalse,
    );
  });

  test('course numbers count earned tasks; route skips do not count', () {
    final w1 = Act0ShellStateV1.sample.worldById('world_1');
    final all = {
      for (final lesson in w1.lessons)
        ...lesson.taskList.map((task) => task.taskId),
    };
    final first = w1.lessons.first.taskList.map((task) => task.taskId).toSet();
    final started = Act0BetaLearningMetricsV1.fromProgress(
      firstWorld: w1,
      completedTaskIds: all.difference(first),
      correctedMistakes: 0,
    );
    expect(started.firstLessonCompleted, isFalse);
    expect(started.worldOneEntryObserved, isTrue);
    expect(started.worldOneCompleted, isFalse);
    final finished = Act0BetaLearningMetricsV1.fromProgress(
      firstWorld: w1,
      completedTaskIds: all,
      correctedMistakes: 3,
    );
    expect(finished.firstLessonCompleted, isTrue);
    expect(finished.worldOneEntryObserved, isTrue);
    expect(finished.worldOneCompleted, isTrue);
    expect(finished.correctedMistakes, 3);
  });

  test('W1 completion cohort requires durable W1 learning activity', () {
    final worlds = Act0ShellStateV1.sample.worlds;
    final w1 = worlds.firstWhere((world) => world.worldId == 'world_1');
    final w2 = worlds.firstWhere((world) => world.worldId == 'world_2');
    final firstW1TaskId = w1.lessons.first.courseTaskList.first.taskId;

    Act0BetaLearningMetricsV1 metrics({
      required int rulesScore,
      required String currentLessonId,
      Set<String> completedTaskIds = const {},
    }) => Act0BetaLearningMetricsV1.fromProgress(
      firstWorld: w1,
      courseWorlds: worlds,
      currentLessonId: currentLessonId,
      rulesBestScore: rulesScore,
      rulesCheckCompleted: true,
      completedTaskIds: completedTaskIds,
      correctedMistakes: 0,
    );

    // A fresh/default W1 cursor is not proof that the lesson was entered.
    expect(
      metrics(
        rulesScore: 0,
        currentLessonId: w1.lessons.first.lessonId,
      ).worldOneEntryObserved,
      isFalse,
    );
    // An 8/10 route selects W1 before any durable learning activity.
    expect(
      metrics(
        rulesScore: 8,
        currentLessonId: w1.lessons.first.lessonId,
      ).worldOneEntryObserved,
      isFalse,
    );
    // Completing the first ordinary W1 step makes the entry observable.
    expect(
      metrics(
        rulesScore: 8,
        currentLessonId: w1.lessons.first.lessonId,
        completedTaskIds: {firstW1TaskId},
      ).worldOneEntryObserved,
      isTrue,
    );
    expect(
      metrics(
        rulesScore: 9,
        currentLessonId: w2.lessons.first.lessonId,
      ).worldOneEntryObserved,
      isFalse,
    );

    final afterVoluntaryW1Entry = metrics(
      rulesScore: 9,
      currentLessonId: w2.lessons.first.lessonId,
      completedTaskIds: {firstW1TaskId},
    );
    expect(afterVoluntaryW1Entry.worldOneEntryObserved, isTrue);
    expect(afterVoluntaryW1Entry.worldOneCompleted, isFalse);

    final afterRestart = metrics(
      rulesScore: 9,
      currentLessonId: w2.lessons.first.lessonId,
      completedTaskIds: {firstW1TaskId},
    );
    expect(afterRestart.worldOneEntryObserved, isTrue);
    expect(afterRestart.worldOneCompleted, isFalse);
  });

  test('only bounded return and survey data survive reload', () async {
    SharedPreferences.setMockInitialValues({});
    await Act0BetaMetricsStoreV1.recordVisit(_first);
    await Future.wait([
      Act0BetaMetricsStoreV1.recordVisit(_first.add(const Duration(days: 1))),
      Act0BetaMetricsStoreV1.setAnswer(0, Act0BetaSurveyAnswerV1.yes),
      Act0BetaMetricsStoreV1.setAnswer(1, Act0BetaSurveyAnswerV1.unsure),
    ]);
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final raw = jsonDecode(prefs.getString(Act0BetaMetricsStoreV1.key)!) as Map;
    expect(raw.keys.toSet(), {
      'version',
      'firstVisitUtc',
      'observedDay',
      'returnedDay2',
      'returnedDay7',
      'answers',
    });
    final restored = (await Act0BetaMetricsStoreV1.read())!;
    expect(restored.returnedDay2, isTrue);
    expect(restored.answers, [
      Act0BetaSurveyAnswerV1.yes,
      Act0BetaSurveyAnswerV1.unsure,
      null,
      null,
      null,
    ]);
  });

  test(
    'older three surveys retain their answers when new prompts appear',
    () async {
      SharedPreferences.setMockInitialValues({
        Act0BetaMetricsStoreV1.key: jsonEncode({
          'version': 1,
          'firstVisitUtc': _first.toIso8601String(),
          'observedDay': 1,
          'returnedDay2': true,
          'returnedDay7': false,
          'answers': ['yes', 'unsure', null],
        }),
      });
      final before = (await Act0BetaMetricsStoreV1.read())!;
      expect(before.answers, [
        Act0BetaSurveyAnswerV1.yes,
        Act0BetaSurveyAnswerV1.unsure,
        null,
        null,
        null,
      ]);
      await Act0BetaMetricsStoreV1.setAnswer(3, Act0BetaSurveyAnswerV1.no);
      final after = (await Act0BetaMetricsStoreV1.read())!;
      expect(after.returnedDay2, isTrue);
      expect(after.answers[3], Act0BetaSurveyAnswerV1.no);
      expect(after.answers.first, Act0BetaSurveyAnswerV1.yes);
    },
  );

  test(
    'scores split first answers and count only new unassisted Day 7 reviews',
    () {
      final w1 = Act0ShellStateV1.sample.worldById('world_1');
      final lesson = w1.lessons.first;
      final ids = lesson.courseTaskList.map((task) => task.taskId).toList();
      Act0LearningEvidenceRecordV1 record(
        int order,
        String task, {
        required int hours,
        bool correct = true,
        Act0DecisionAssistanceV1 assistance = Act0DecisionAssistanceV1.none,
        Act0ReviewKindV1 kind = Act0ReviewKindV1.initialAssessment,
        String runKind = 'lesson',
      }) => Act0LearningEvidenceRecordV1(
        recordId: '$order',
        createdOrder: order,
        worldId: w1.worldId,
        lessonId: lesson.lessonId,
        taskId: task,
        choiceId: correct ? 'right' : 'miss',
        expectedChoiceId: 'right',
        isCorrect: correct,
        errorType: '',
        repairFocusId: '',
        skillAtomId: '',
        decisionTimeBucket: '',
        resultKind: correct ? 'correct' : 'incorrect',
        runKind: runKind,
        reviewKind: kind,
        assistanceKind: assistance,
        recordedAtUtc: _first.add(Duration(hours: hours)),
      );
      final history = Act0LearningEvidenceHistoryV1(
        records: [
          record(1, ids[1], hours: 1, correct: false),
          record(2, ids[1], hours: 2),
          record(
            3,
            ids[2],
            hours: 3,
            assistance: Act0DecisionAssistanceV1.quickHint,
          ),
          record(
            4,
            ids[3],
            hours: 4,
            assistance: Act0DecisionAssistanceV1.legacyUnknown,
          ),
          record(5, ids[0], hours: 24),
          record(
            6,
            'early',
            hours: 143,
            kind: Act0ReviewKindV1.unseenTransfer,
            runKind: 'spaced_review',
          ),
          record(
            7,
            ids[1],
            hours: 144,
            kind: Act0ReviewKindV1.unseenTransfer,
            runKind: 'spaced_review',
          ),
          record(
            8,
            'new_correct',
            hours: 144,
            kind: Act0ReviewKindV1.unseenTransfer,
            runKind: 'spaced_review',
          ),
          record(
            9,
            'new_wrong',
            hours: 167,
            correct: false,
            kind: Act0ReviewKindV1.unseenTransfer,
            runKind: 'spaced_review',
          ),
          record(
            10,
            'familiar',
            hours: 167,
            kind: Act0ReviewKindV1.exactReplay,
            runKind: 'spaced_review',
          ),
          record(
            11,
            'ordinary',
            hours: 167,
            kind: Act0ReviewKindV1.unseenTransfer,
          ),
          record(
            12,
            'late',
            hours: 168,
            kind: Act0ReviewKindV1.unseenTransfer,
            runKind: 'spaced_review',
          ),
        ],
      );
      final scores = Act0BetaLearningMetricsV1.fromProgress(
        firstWorld: w1,
        completedTaskIds: {},
        correctedMistakes: 0,
        history: history,
      ).decisionsSince(_first);
      expect(scores.onYourOwn, (correct: 0, total: 1));
      expect(scores.withHelp, (correct: 1, total: 1));
      expect(scores.day7NewReview, (correct: 1, total: 2));
    },
  );

  test(
    'invalid activity is unavailable instead of becoming a fresh cohort',
    () async {
      SharedPreferences.setMockInitialValues({
        Act0BetaMetricsStoreV1.key: '{"version":100}',
      });
      await Act0BetaMetricsStoreV1.recordVisit(_first);
      expect(await Act0BetaMetricsStoreV1.read(), isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(Act0BetaMetricsStoreV1.key), '{"version":100}');
    },
  );

  test(
    'summary exports only allowed values and counts recorded beta days',
    () async {
      SharedPreferences.setMockInitialValues({});
      await Act0BetaMetricsStoreV1.recordVisit(_first);
      final worlds = Act0ShellStateV1.sample.worlds;
      final world = worlds.first;
      final lesson = world.lessons.first;
      final now = _first.add(const Duration(hours: 27));
      await Future.wait([
        Act0BetaMetricsStoreV1.recordLesson(_first, lesson.lessonId),
        Act0BetaMetricsStoreV1.recordLesson(now, lesson.lessonId),
        Act0BetaMetricsStoreV1.recordPracticeStep(now),
        Act0BetaMetricsStoreV1.recordPracticeStep(now),
        Act0BetaMetricsStoreV1.recordPracticeStep(
          _first.subtract(const Duration(hours: 1)),
        ),
        Act0BetaMetricsStoreV1.recordPracticeStep(
          _first.add(const Duration(days: 8)),
        ),
        Act0BetaMetricsStoreV1.recordRulesCheckStarted(),
        Act0BetaMetricsStoreV1.setAnswer(1, Act0BetaSurveyAnswerV1.yes),
      ]);
      final taskId = lesson.courseTaskList.first.taskId;
      Act0LearningEvidenceRecordV1 answer(
        int order, {
        required bool correct,
        bool withHelp = false,
        String runKind = 'lesson',
        String? id,
      }) => Act0LearningEvidenceRecordV1(
        recordId: 'private-record-id-$order',
        createdOrder: order,
        worldId: world.worldId,
        lessonId: lesson.lessonId,
        taskId: id ?? taskId,
        choiceId: 'private-choice',
        expectedChoiceId: 'private-answer',
        isCorrect: correct,
        errorType: '',
        repairFocusId: '',
        skillAtomId: '',
        decisionTimeBucket: '',
        resultKind: correct ? 'correct' : 'incorrect',
        runKind: runKind,
        runId: 'private-run',
        sessionId: 'private-session',
        assistanceKind: withHelp
            ? Act0DecisionAssistanceV1.quickHint
            : Act0DecisionAssistanceV1.none,
        recordedAtUtc: _first.add(Duration(minutes: order)),
      );
      final learning = Act0BetaLearningMetricsV1.fromProgress(
        firstWorld: world,
        courseWorlds: worlds,
        completedTaskIds: lesson.courseTaskList
            .map((task) => task.taskId)
            .toSet(),
        currentLessonId: world.lessons[1].lessonId,
        rulesCheckCompleted: true,
        rulesBestScore: 0,
        correctedMistakes: 1,
        history: Act0LearningEvidenceHistoryV1(
          records: [
            answer(1, correct: false, withHelp: true),
            answer(2, correct: true),
            answer(3, correct: false, runKind: 'repair'),
            answer(4, correct: true, id: 'not-in-catalog'),
          ],
        ),
      );
      final activity = (await Act0BetaMetricsStoreV1.read())!;
      final summary = learning
          .summary(activity, now, reminderEnabled: false)
          .clipboard;
      expect(
        summary,
        [
          'Sharky beta summary v1',
          'Beta day: 1',
          'First lesson: Complete',
          'World 1 entry: Observed',
          'World 1: Incomplete',
          'Corrected mistakes: 1',
          'Day 2: pending',
          'Day 7: pending',
          'First lesson on your own: 0/0',
          'First lesson with help: 0/1',
          'Day 7 new review: 0/0',
          'Current lesson: W1 / ${world.lessons[1].lessonId}',
          'Farthest lesson reached: W1 / ${world.lessons[1].lessonId}',
          'Completed lessons: 1',
          'Completed route practice steps: 0',
          'W1 rules check: Best 0/10',
          'After a mistake: 1/2 correct on follow-up attempts',
          'Reminder now: Off',
          'Beta day 0: 1 lessons, 0 practice steps',
          'Beta day 1: 0 lessons, 2 practice steps',
          '${lesson.lessonId}: 1 first answers, 1 wrong, 1 with help',
          'Survey 1: unanswered',
          'Survey 2: yes',
          'Survey 3: unanswered',
          'Survey 4: unanswered',
          'Survey 5: unanswered',
        ].join('\n'),
      );
    },
  );

  testWidgets('persisted 8/10 W1 cursor is not reported as an observed entry', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'onboardingCompleted': true,
      'act0_shell_progress_v1': jsonEncode({
        'schemaVersion': 18,
        'completedTaskIds': <String>[],
        'completedLessonIds': <String>[],
        'skippedTaskIds': <String>[],
        'selectedWorldId': 'world_1',
        'selectedLessonId': 'what_poker_is',
        'selectedTaskId': 'what_poker_is_theory',
        'earnedXp': 80,
        'w1RulesBestScore': 8,
      }),
    });
    await tester.binding.setSurfaceSize(const Size(393, 852));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Act0ShellPreviewScreenV1(
          initialTab: Act0ShellTabV1.profile,
          showPlacementOnStart: false,
          enableBetaMetrics: true,
          clock: _Clock(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('act0_academy_you_leaf_settings')));
    await tester.pumpAndSettle();
    final entry = find.byKey(const Key('act0_settings_beta_activity'));
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.text('World 1 entry: Not observed'), findsOneWidget);
  });

  testWidgets(
    'Settings shows version and local support with Beta activity off',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      PackageInfo.setMockInitialValues(
        appName: 'Sharky',
        packageName: 'test.sharky',
        version: '1.2.3',
        buildNumber: '45',
        buildSignature: '',
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Act0ShellPreviewScreenV1(
            initialTab: Act0ShellTabV1.profile,
            showPlacementOnStart: false,
            enableBetaMetrics: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('act0_academy_you_leaf_settings')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('act0_settings_beta_activity')),
        findsNothing,
      );
      final settingsScroll = find.descendant(
        of: find.byKey(const Key('act0_academy_settings_leaf_scroll')),
        matching: find.byType(Scrollable),
      );
      final version = find.text('Version 1.2.3 (build 45)');
      await tester.scrollUntilVisible(version, 200, scrollable: settingsScroll);
      expect(version, findsOneWidget);
      final support = find.byKey(const Key('act0_settings_support'));
      await tester.scrollUntilVisible(
        support,
        -200,
        scrollable: settingsScroll,
      );
      await tester.tap(support);
      await tester.pumpAndSettle();

      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      String? copied;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.tap(find.text('Copy diagnostics'));
      await tester.pumpAndSettle();
      expect(copied, contains('Version 1.2.3 (build 45)'));
      expect(copied, contains('Framework errors this session: 0'));
      expect(copied, contains('Uncaught errors this session: 0'));
      expect(copied, isNot(contains('Survey')));
      expect(find.text('Copy summary'), findsNothing);
      expect(find.text('Diagnostics copied.'), findsOneWidget);
    },
  );

  testWidgets(
    'beta foreground records a return and Settings shows local feedback',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Future<void> settle() async {
        await tester.pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 3),
        );
      }

      final clock = _Clock();
      await tester.pumpWidget(
        MaterialApp(
          home: Act0ShellPreviewScreenV1(
            initialTab: Act0ShellTabV1.profile,
            showPlacementOnStart: false,
            enableBetaMetrics: true,
            clock: clock,
          ),
        ),
      );
      await settle();
      clock.time = _first.add(const Duration(days: 1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle();
      final interruption = await tester.runAsync(Act0BetaMetricsStoreV1.read);
      expect(interruption!.returnedDay2, isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle();

      await tester.tap(find.byKey(const Key('act0_academy_you_leaf_settings')));
      await settle();
      final entry = find.byKey(const Key('act0_settings_beta_activity'));
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await settle();
      if (act0SupportEmailV1.isEmpty) {
        expect(
          find.textContaining(
            'Open TestFlight, select Sharky, and tap Send Beta Feedback.',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'Paste the copied diagnostics into the comments field',
          ),
          findsOneWidget,
        );
        expect(find.text('Copy diagnostics'), findsOneWidget);
      }
      expect(find.text('Day 2: Returned'), findsOneWidget);
      expect(find.text('Day 7: Still open'), findsOneWidget);
      expect(find.text('World 1 entry: Observed'), findsOneWidget);
      expect(find.text('Corrected mistakes: 0'), findsOneWidget);

      final yes = find.widgetWithText(ChoiceChip, 'Yes').first;
      await tester.ensureVisible(yes);
      await tester.tap(yes);
      await settle();
      expect(tester.widget<ChoiceChip>(yes).selected, isTrue);
      final activity = await tester.runAsync(Act0BetaMetricsStoreV1.read);
      expect(activity!.answers.first, Act0BetaSurveyAnswerV1.yes);

      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      String? clipboard;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.tap(find.text('Copy summary'));
      await settle();
      expect(clipboard, startsWith('Sharky beta summary v1\nBeta day: 1'));
      expect(clipboard, contains('World 1 entry: Observed'));
      expect(clipboard, contains('Survey 1: yes'));
      expect(find.text('Summary copied.'), findsOneWidget);

      final prefs = await tester.runAsync(SharedPreferences.getInstance);
      expect(prefs!.containsKey('act0_shell_progress_v1_head'), isFalse);
    },
  );
}
