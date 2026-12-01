import 'package:poker_analyzer/ui_v2/act0_shell/act0_learning_evidence_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_authored_source_proof_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import '../support/act0_shell_presentation_finders_v1.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_learn_path_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_durable_learning_time_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_multi_repair_queue_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_repair_intent_contract_v1.dart';

void main() {
  const progressKey = 'act0_shell_progress_v1';

  Widget host({Act0UtcClockV1? clock}) => MaterialApp(
    home: Act0ShellPreviewScreenV1(
      showPlacementOnStart: false,
      clock: clock ?? const Act0SystemUtcClockV1(),
    ),
  );

  testWidgets(
    'native placement repair debts survive restore and unrelated task progress',
    (tester) async {
      // Exact source/target families from the preserved October 8 native
      // schema-17 before/after snapshots. The placement stream contains
      // repair intents without a source-task retention-memory entry.
      const sourceTaskId = 'what_poker_is_table_read_transfer';
      final nativeSignals =
          <
            ({
              String signal,
              String skill,
              String choice,
              String targetLesson,
              String targetTask,
              String reason,
            })
          >[
            (
              signal: 'hero_cards_board_pot',
              skill: 'table_read',
              choice: 'not_sure_yet',
              targetLesson: 'what_poker_is',
              targetTask: 'what_poker_is_table_read_recheck',
              reason: 'same_signal_table_read_hero_cards_board_pot',
            ),
            (
              signal: 'board_cards',
              skill: 'board_read',
              choice: 'not_sure_yet',
              targetLesson: 'cards_ranks_suits',
              targetTask: 'cards_ranks_suits_board_count',
              reason: 'same_signal_board_read_board_cards',
            ),
            (
              signal: 'no_bet_yet',
              skill: 'action_read',
              choice: 'raise',
              targetLesson: 'fold_check_call_raise',
              targetTask: 'actions_check_drill',
              reason: 'same_signal_action_read_no_bet_yet',
            ),
          ];
      var queue = const Act0MultiRepairQueueV1();
      for (var index = 0; index < nativeSignals.length; index++) {
        final signal = nativeSignals[index];
        final intent = Act0RepairIntentV1(
          sourceWorldId: 'world_1',
          sourceLessonId: 'what_poker_is',
          sourceTaskId: sourceTaskId,
          choiceId: signal.choice,
          result: index == 2 ? 'incorrect' : 'suboptimal',
          errorType: 'confused_table_identity',
          missedSignalId: signal.signal,
          missedSignalLabel: signal.signal,
          skillAtomId: signal.skill,
          skillLabel: signal.skill,
          targetWorldId: 'world_1',
          targetLessonId: signal.targetLesson,
          targetTaskId: signal.targetTask,
          mappingType: 'repair',
          reasonCode: signal.reason,
        );
        queue = queue.upsertIntent(intent, order: index + 1);
      }
      final expectedIds = queue.entries.map((e) => e.queueItemId).toSet();
      expect(expectedIds, hasLength(3));
      final snapshot = <String, Object?>{
        'schemaVersion': 17,
        'completedTaskIds': <String>[
          'what_poker_is_find_hero',
          'what_poker_is_theory',
        ],
        'skippedTaskIds': <String>[],
        'completedLessonIds': <String>[],
        'selectedWorldId': 'world_1',
        'selectedLessonId': 'what_poker_is',
        'selectedTaskId': 'what_poker_is_find_hero',
        'earnedXp': 10,
        'dailyCompletedRepCount': 0,
        'retentionMemory': <Object>[
          <String, Object>{
            'taskId': 'what_poker_is_find_hero',
            'lessonId': 'what_poker_is',
            'worldId': 'world_1',
            'status': 'fixedRecent',
            'attempts': 1,
            'fixedAtSequence': 1,
            'lastRecheckSequence': 0,
            'successfulRecheckCount': 0,
          },
        ],
        'openRepairIntents': queue
            .activeRepairIntents()
            .map((intent) => intent.toPayload())
            .toList(),
        'multiRepairQueue': queue.toPayload(),
        'multiRepairQueueOrder': 4,
        'repairOutcomeProjection': <Object>[],
        'reviewResolutionReceipts': <Object>[],
        'reviewMistakeHistory': <Object>[],
        'learningEvidenceHistory': <Object>[],
      };
      SharedPreferences.setMockInitialValues(<String, Object>{
        progressKey: jsonEncode(snapshot),
      });

      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      final dynamic state = tester.state(find.byType(Act0ShellPreviewScreenV1));
      state.debugPersistProgressV1(); // unrelated persistence, no repair.
      await tester.pump(const Duration(milliseconds: 250));
      final prefs = await SharedPreferences.getInstance();
      final persisted =
          jsonDecode(prefs.getString(progressKey)!) as Map<String, dynamic>;
      final restoredQueue =
          persisted['multiRepairQueue'] as Map<String, dynamic>;
      final entries = restoredQueue['entries'] as List<dynamic>;
      final actualIds = entries
          .map((e) => (e as Map<String, dynamic>)['queueItemId'])
          .toSet();
      expect(
        actualIds,
        expectedIds,
        reason: 'Unrelated progress must not erase unresolved repair debt.',
      );
      expect((persisted['openRepairIntents'] as List).length, 3);
      expect(persisted['reviewResolutionReceipts'], isEmpty);

      // A real mount boundary must not lose the same still-unresolved debt.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      final dynamic reloaded = tester.state(
        find.byType(Act0ShellPreviewScreenV1),
      );
      reloaded.debugPersistProgressV1();
      await tester.pump(const Duration(milliseconds: 250));
      final second =
          jsonDecode(prefs.getString(progressKey)!) as Map<String, dynamic>;
      final secondIds = ((second['multiRepairQueue'] as Map)['entries'] as List)
          .map((e) => (e as Map)['queueItemId'])
          .toSet();
      expect(secondIds, expectedIds);
    },
  );

  testWidgets('Act0 persistence restores a deterministic current snapshot', (
    tester,
  ) async {
    final snapshot = <String, Object>{
      'schemaVersion': 16,
      'completedTaskIds': <String>['actions_terms_intro'],
      'skippedTaskIds': <String>[],
      'completedLessonIds': <String>[],
      'selectedWorldId': 'world_1',
      'selectedLessonId': 'fold_check_call_raise',
      'selectedTaskId': 'actions_check_drill',
      'earnedXp': 10,
      'sessionIdentityState': <String, Object>{
        'schemaVersion': 1,
        'nextSessionOrdinal': 3,
        'currentSession': <String, Object>{
          'schemaVersion': 1,
          'sessionId': 'session_v1|2',
          'startedAtOrder': 4,
          'startedWorldId': 'world_1',
          'startedLessonId': 'fold_check_call_raise',
          'status': 'active',
        },
      },
      'reviewMistakeHistory': <Object>[],
      'reviewResolutionReceipts': <Object>[],
      'learningEvidenceHistory': <Object>[],
      'conceptFamilyStateHistory': <Object>[],
      'repairOutcomeProjection': <String, Object>{'schemaVersion': 1},
      'openRepairIntents': <Object>[],
      'multiRepairQueue': <String, Object>{
        'schemaVersion': 1,
        'items': <Object>[],
      },
    };
    SharedPreferences.setMockInitialValues(<String, Object>{
      progressKey: jsonEncode(snapshot),
    });

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      act0ShellPresentationFinderV1('act0_shell_home_screen'),
      findsOneWidget,
    );

    final prefs = await SharedPreferences.getInstance();
    final firstLoad =
        jsonDecode(prefs.getString(progressKey)!) as Map<String, dynamic>;
    expect(firstLoad['selectedWorldId'], 'world_1');
    expect(firstLoad['selectedLessonId'], 'fold_check_call_raise');
    expect(firstLoad['selectedTaskId'], 'actions_check_drill');
    expect(
      firstLoad['sessionIdentityState']['currentSession']['sessionId'],
      'session_v1|2',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));
    final secondLoad =
        jsonDecode(prefs.getString(progressKey)!) as Map<String, dynamic>;
    expect(secondLoad['selectedWorldId'], firstLoad['selectedWorldId']);
    expect(secondLoad['selectedLessonId'], firstLoad['selectedLessonId']);
    expect(secondLoad['selectedTaskId'], firstLoad['selectedTaskId']);
    expect(
      secondLoad['sessionIdentityState']['currentSession']['sessionId'],
      firstLoad['sessionIdentityState']['currentSession']['sessionId'],
      reason: 'a repeated load must not replace the active session identity',
    );
  });

  testWidgets('Act0 fails closed on corrupt or unsupported persistence', (
    tester,
  ) async {
    for (final raw in <String>[
      '{bad',
      jsonEncode(<String, Object>{'schemaVersion': 999}),
      for (final study in <Object?>[
        null,
        {},
        [
          <String, Object>{'schemaVersion': 99},
        ],
        [
          <String, Object>{'schemaVersion': 1, 'role': 'teaching'},
        ],
      ])
        jsonEncode(<String, Object?>{
          'schemaVersion': 17,
          'completedTaskIds': <String>[],
          'skippedTaskIds': <String>[],
          'completedLessonIds': <String>[],
          'selectedWorldId': 'world_1',
          'selectedLessonId': 'what_poker_is',
          'selectedTaskId': 'what_poker_is_theory',
          'earnedXp': 0,
          'studyObservations': study,
        }),
    ]) {
      SharedPreferences.setMockInitialValues(<String, Object>{
        progressKey: raw,
      });
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      expect(
        find.text('Your saved progress could not be read.'),
        findsOneWidget,
      );
      expect(
        act0ShellPresentationFinderV1('act0_shell_home_screen'),
        findsNothing,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(progressKey),
        raw,
        reason: 'unreadable bytes are preserved',
      );
    }
  });

  testWidgets('schema-16 evidence migrates without fabricated timestamps', (
    tester,
  ) async {
    final snapshot = <String, Object>{
      'schemaVersion': 16,
      'completedTaskIds': <String>[],
      'skippedTaskIds': <String>[],
      'completedLessonIds': <String>[],
      'selectedWorldId': 'world_1',
      'selectedLessonId': 'fold_check_call_raise',
      'selectedTaskId': 'actions_check_drill',
      'earnedXp': 0,
      'learningEvidenceHistory': <Object>[
        <String, Object>{
          'schemaVersion': 1,
          'recordId': 'legacy-miss',
          'createdOrder': 1,
          'worldId': 'world_1',
          'lessonId': 'fold_check_call_raise',
          'taskId': 'actions_check_drill',
          'choiceId': 'fold',
          'expectedChoiceId': 'check',
          'isCorrect': false,
          'errorType': 'missed_action_read',
          'conceptFamilyId': 'no_bet_yet',
          'repairFocusId': 'no_bet_yet',
          'skillAtomId': 'action_read',
          'decisionTimeBucket': '3_to_10s',
          'resultKind': 'incorrect',
          'sessionId': 'session_v1|1',
        },
      ],
    };
    SharedPreferences.setMockInitialValues(<String, Object>{
      progressKey: jsonEncode(snapshot),
    });

    await tester.pumpWidget(
      host(clock: Act0FixedUtcClockV1(DateTime.utc(2026, 7, 18))),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));

    final dynamic state = tester.state(find.byType(Act0ShellPreviewScreenV1));
    final retention =
        state.debugDurableRetentionPayloadV1() as List<Map<String, Object?>>;
    expect(retention, hasLength(1));
    expect(retention.single['incorrectCount'], 1);
    expect(retention.single['hasLegacyUnspacedEvidence'], isTrue);
    expect(retention.single, isNot(contains('nextDueAtUtc')));
    expect(retention.single, isNot(contains('lastRecordedAtUtc')));

    state.debugPersistProgressV1();
    await tester.pump(const Duration(milliseconds: 100));
    final prefs = await SharedPreferences.getInstance();
    final migrated =
        jsonDecode(prefs.getString(progressKey)!) as Map<String, dynamic>;
    expect(migrated['schemaVersion'], 20);
    expect(migrated['pendingDecisionAssistance'], isEmpty);
    expect(migrated['durableRetentionHistory'], hasLength(1));
    expect(
      migrated['learningEvidenceHistory'][0],
      isNot(contains('recordedAtUtc')),
    );
  });

  testWidgets(
    'study revisions and legacy completion survive without promoted status',
    (tester) async {
      final task = Act0ShellStateV1.sample
          .lessonById('blinds_action_order')
          .taskList
          .singleWhere((t) => t.taskId == 'positions_theory');
      final observation = Act0StudyObservationV1(
        worldId: 'world_1',
        lessonId: 'blinds_action_order',
        taskId: task.taskId,
        sourceRevision: act0AuthoredStudyRevisionV1(
          worldId: 'world_1',
          lessonId: 'blinds_action_order',
          task: task,
        )!,
        sessionId: 'preserved-study-session',
        recordedAtUtc: DateTime.utc(2026, 1, 1),
      );
      for (final includeStudy in [false, true]) {
        final snapshot = <String, Object?>{
          'schemaVersion': 17,
          'completedTaskIds': [task.taskId],
          'skippedTaskIds': <String>[],
          'completedLessonIds': <String>[],
          'selectedWorldId': 'world_1',
          'selectedLessonId': 'blinds_action_order',
          'selectedTaskId': 'positions_utg',
          'earnedXp': 123,
          if (includeStudy) 'studyObservations': [observation.toPayload()],
        };
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        SharedPreferences.setMockInitialValues({
          progressKey: jsonEncode(snapshot),
        });
        await tester.pumpWidget(host());
        await tester.pumpAndSettle();
        final dynamic state = tester.state(
          find.byType(Act0ShellPreviewScreenV1),
        );
        state.debugPersistProgressV1();
        await tester.pump(const Duration(milliseconds: 100));
        final prefs = await SharedPreferences.getInstance();
        final restored = jsonDecode(prefs.getString(progressKey)!) as Map;
        expect(restored['earnedXp'], 123);
        expect(restored['completedTaskIds'], contains(task.taskId));
        expect(restored['learningEvidenceHistory'], isEmpty);
        expect(
          restored['studyObservations'],
          includeStudy ? [observation.toPayload()] : isEmpty,
        );
      }
    },
  );

  testWidgets(
    'current schema study corruption preserves graded history and original bytes',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      final dynamic initial = tester.state(
        find.byType(Act0ShellPreviewScreenV1),
      );
      initial.debugPersistProgressV1();
      await tester.pump(const Duration(milliseconds: 100));
      final prefs = await SharedPreferences.getInstance();
      final current = Map<String, Object?>.from(
        jsonDecode(prefs.getString(progressKey)!) as Map,
      );
      expect(current['schemaVersion'], 20);
      final history = Act0LearningEvidenceHistoryV1(
        records: [
          Act0LearningEvidenceRecordV1(
            recordId: 'preserved-answer',
            createdOrder: 1,
            worldId: 'world_1',
            lessonId: 'fold_check_call_raise',
            taskId: 'actions_check_drill',
            choiceId: 'check',
            expectedChoiceId: 'check',
            isCorrect: true,
            errorType: 'none',
            repairFocusId: 'no_bet_yet',
            skillAtomId: 'action_read',
            decisionTimeBucket: 'under_3s',
            resultKind: 'correct',
          ),
        ],
      );
      current['learningEvidenceHistory'] = history.toPayload();
      current['learningEvidenceLineage'] = history.lineagePayload();
      current['earnedXp'] = 47;
      current['studyObservations'] = <Object?>[];
      final validRaw = jsonEncode(current);
      Future<void> mountRaw(String raw) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        SharedPreferences.setMockInitialValues({progressKey: raw});
        await tester.pumpWidget(host());
        await tester.pumpAndSettle();
      }

      await mountRaw(validRaw);
      expect(
        act0ShellPresentationFinderV1('act0_shell_home_screen'),
        findsOneWidget,
      );
      for (final bad in [
        <Object?>[
          {'schemaVersion': 99, 'role': 'teaching'},
        ],
        <Object?>[
          {
            'schemaVersion': 1,
            'role': 'teaching',
            'taskId': 'positions_theory',
          },
        ],
      ]) {
        final corrupt = jsonEncode({...current, 'studyObservations': bad});
        await mountRaw(corrupt);
        expect(
          find.text('Your saved progress could not be read.'),
          findsOneWidget,
        );
        final disk = await SharedPreferences.getInstance();
        expect(disk.getString(progressKey), corrupt);
        final preserved = jsonDecode(disk.getString(progressKey)!) as Map;
        expect(preserved['learningEvidenceHistory'], history.toPayload());
        expect(preserved['learningEvidenceLineage'], history.lineagePayload());
        expect(preserved['earnedXp'], 47);
      }
    },
  );

  testWidgets('clean install writes schema 20 with explicit defaults', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      host(clock: Act0FixedUtcClockV1(DateTime.utc(2026, 7, 18))),
    );
    await tester.pumpAndSettle();
    final dynamic state = tester.state(find.byType(Act0ShellPreviewScreenV1));

    state.debugPersistProgressV1();
    await tester.pump(const Duration(milliseconds: 100));
    final prefs = await SharedPreferences.getInstance();
    final stored =
        jsonDecode(prefs.getString(progressKey)!) as Map<String, dynamic>;
    expect(stored['schemaVersion'], 20);
    expect(stored['pendingDecisionAssistance'], isEmpty);
    expect(stored['learningEvidenceHistory'], isEmpty);
    expect(stored['studyObservations'], isEmpty);
    expect(stored['durableRetentionHistory'], isEmpty);
    expect(stored['retainedAccessWorldIds'], ['world_1']);
    expect(stored, isNot(contains('suspendedLessonResume')));
  });

  testWidgets('invalid suspended lesson resumes fail closed', (tester) async {
    final catalog = Act0ShellStateV1.sample;
    final firstWorld = catalog.worldById('world_1');
    final addedLesson = firstWorld.lessons[7];
    final addedTask = addedLesson.courseTaskList.first;
    final completedTasks = <String>[
      for (final lesson in firstWorld.lessons)
        if (lesson.lessonId != addedLesson.lessonId)
          for (final task in lesson.courseTaskList) task.taskId,
    ];
    final completedLessons = <String>[
      for (final lesson in firstWorld.lessons)
        if (lesson.lessonId != addedLesson.lessonId) lesson.lessonId,
    ];
    for (final invalidResume in <Object?>[
      'not-a-resume',
      <String, Object?>{
        'worldId': 'missing_world',
        'lessonId': 'missing_lesson',
        'taskId': 'missing_task',
        'phase': 'theory',
        'teachingStepIndex': 0,
        'selectedOptionId': null,
      },
    ]) {
      SharedPreferences.setMockInitialValues(<String, Object>{
        progressKey: jsonEncode(<String, Object?>{
          'schemaVersion': 17,
          'completedTaskIds': completedTasks,
          'skippedTaskIds': <String>[],
          'completedLessonIds': completedLessons,
          'completedWorldIds': <String>['world_1'],
          'retainedAccessWorldIds': <String>['world_1', 'world_2'],
          'selectedWorldId': firstWorld.worldId,
          'selectedLessonId': addedLesson.lessonId,
          'selectedTaskId': addedTask.taskId,
          'earnedXp': 0,
          'lessonResume': <String, Object?>{
            'worldId': firstWorld.worldId,
            'lessonId': addedLesson.lessonId,
            'taskId': addedTask.taskId,
            'phase': 'theory',
            'teachingStepIndex': 0,
            'selectedOptionId': null,
          },
          'suspendedLessonResume': invalidResume,
          'reviewMistakeHistory': <Object>[],
          'reviewResolutionReceipts': <Object>[],
          'learningEvidenceHistory': <Object>[],
        }),
      });

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      final dynamic state = tester.state(find.byType(Act0ShellPreviewScreenV1));
      state.debugPersistProgressV1();
      await tester.pump(const Duration(milliseconds: 100));
      final prefs = await SharedPreferences.getInstance();
      final stored =
          jsonDecode(prefs.getString(progressKey)!) as Map<String, dynamic>;
      expect(stored['lessonResume']['lessonId'], addedLesson.lessonId);
      expect(stored, isNot(contains('suspendedLessonResume')));
    }
  });

  testWidgets('legacy cursors cannot grant world completion or access', (
    tester,
  ) async {
    final catalog = Act0ShellStateV1.sample;
    for (final worldId in const ['world_2', 'world_12']) {
      final selectedWorld = catalog.worldById(worldId);
      final selectedLesson = selectedWorld.lessons.first;
      final selectedTask = selectedLesson.courseTaskList.first;
      SharedPreferences.setMockInitialValues(<String, Object>{
        'intake_completed_v1': true,
        'act0_welcome_completed_v1': true,
        progressKey: jsonEncode(<String, Object>{
          'schemaVersion': 17,
          'completedTaskIds': <String>[],
          'skippedTaskIds': <String>[],
          'completedLessonIds': <String>[],
          'selectedWorldId': worldId,
          'selectedLessonId': selectedLesson.lessonId,
          'selectedTaskId': selectedTask.taskId,
          'earnedXp': 0,
          'reviewMistakeHistory': <Object>[],
          'reviewResolutionReceipts': <Object>[],
          'learningEvidenceHistory': <Object>[],
        }),
      });

      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      final dynamic shell = tester.state(find.byType(Act0ShellPreviewScreenV1));
      expect(shell.debugSelectedWorldIdV1(), 'world_1');
      shell.debugPersistProgressV1();
      await tester.pump(const Duration(milliseconds: 100));
      final prefs = await SharedPreferences.getInstance();
      final stored =
          jsonDecode(prefs.getString(progressKey)!) as Map<String, dynamic>;
      expect(stored['completedWorldIds'], isEmpty, reason: worldId);
      expect(stored['retainedAccessWorldIds'], ['world_1'], reason: worldId);
      expect(stored['earnedXp'], 0, reason: worldId);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });

  testWidgets('sparse retained world IDs fail closed on restore', (
    tester,
  ) async {
    final catalog = Act0ShellStateV1.sample;
    final selectedWorld = catalog.worldById('world_12');
    final selectedLesson = selectedWorld.lessons.first;
    final selectedTask = selectedLesson.courseTaskList.first;
    SharedPreferences.setMockInitialValues(<String, Object>{
      'intake_completed_v1': true,
      'act0_welcome_completed_v1': true,
      progressKey: jsonEncode(<String, Object>{
        'schemaVersion': 17,
        'completedTaskIds': <String>[],
        'skippedTaskIds': <String>[],
        'completedLessonIds': <String>[],
        'completedWorldIds': <String>['world_12'],
        'retainedAccessWorldIds': <String>['world_1', 'world_12', 'world_999'],
        'selectedWorldId': selectedWorld.worldId,
        'selectedLessonId': selectedLesson.lessonId,
        'selectedTaskId': selectedTask.taskId,
        'earnedXp': 0,
        'reviewMistakeHistory': <Object>[],
        'reviewResolutionReceipts': <Object>[],
        'learningEvidenceHistory': <Object>[],
      }),
    });

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    final dynamic shell = tester.state(find.byType(Act0ShellPreviewScreenV1));
    expect(shell.debugSelectedWorldIdV1(), 'world_1');
    shell.debugPersistProgressV1();
    await tester.pump(const Duration(milliseconds: 100));
    final prefs = await SharedPreferences.getInstance();
    final stored =
        jsonDecode(prefs.getString(progressKey)!) as Map<String, dynamic>;
    expect(stored['completedWorldIds'], isEmpty);
    expect(stored['retainedAccessWorldIds'], ['world_1']);
    expect(stored['earnedXp'], 0);
  });

  testWidgets('Placement skips retain access without earning completion', (
    tester,
  ) async {
    final catalog = Act0ShellStateV1.sample;
    final firstWorld = catalog.worldById('world_1');
    final nextWorld = catalog.worldById('world_2');
    final nextLesson = nextWorld.lessons.first;
    final nextTask = nextLesson.courseTaskList.first;
    final placementSkippedTaskIds = <String>[
      for (final lesson in firstWorld.lessons)
        for (final task in lesson.courseTaskList) task.taskId,
    ];
    SharedPreferences.setMockInitialValues(<String, Object>{
      'intake_completed_v1': true,
      'act0_welcome_completed_v1': true,
      progressKey: jsonEncode(<String, Object>{
        'schemaVersion': 17,
        'completedTaskIds': <String>[],
        'skippedTaskIds': placementSkippedTaskIds,
        'completedLessonIds': <String>[],
        'selectedWorldId': nextWorld.worldId,
        'selectedLessonId': nextLesson.lessonId,
        'selectedTaskId': nextTask.taskId,
        'earnedXp': 0,
        'reviewMistakeHistory': <Object>[],
        'reviewResolutionReceipts': <Object>[],
        'learningEvidenceHistory': <Object>[],
      }),
    });

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    final dynamic shell = tester.state(find.byType(Act0ShellPreviewScreenV1));
    expect(shell.debugSelectedWorldIdV1(), nextWorld.worldId);
    shell.debugPersistProgressV1();
    await tester.pump(const Duration(milliseconds: 100));
    final prefs = await SharedPreferences.getInstance();
    final stored =
        jsonDecode(prefs.getString(progressKey)!) as Map<String, dynamic>;
    expect(stored['completedWorldIds'], isEmpty);
    expect(stored['completedLessonIds'], isEmpty);
    expect(stored['retainedAccessWorldIds'], ['world_1', 'world_2']);
    expect(stored['earnedXp'], 0);
    expect(
      shell.debugProfileWorldsClearedCountV1(),
      0,
      reason: 'Placement-only route closure is not a profile world clear.',
    );
  });

  testWidgets(
    'catalog growth keeps the exact unfinished next-world teaching step',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final catalog = Act0ShellStateV1.sample;
      final firstWorld = catalog.worldById('world_1');
      final addedLesson = firstWorld.lessons[7];
      final nextWorld = catalog.worldById('world_2');
      final nextLesson = nextWorld.lessons.first;
      final nextTask = nextLesson.courseTaskList.first;
      expect(nextTask.runner.teachingSteps.length, greaterThan(1));
      final completedTasks = <String>{
        for (final lesson in firstWorld.lessons)
          if (lesson.lessonId != addedLesson.lessonId)
            for (final task in lesson.courseTaskList) task.taskId,
      };
      final completedLessons = <String>{
        for (final lesson in firstWorld.lessons)
          if (lesson.lessonId != addedLesson.lessonId) lesson.lessonId,
      };
      final retainedXp = firstWorld.lessons
          .where((lesson) => lesson.lessonId != addedLesson.lessonId)
          .expand((lesson) => lesson.courseTaskList)
          .fold<int>(0, (sum, task) => sum + task.rewardXp);
      final evidence = Act0LearningEvidenceHistoryV1(
        records: const [
          Act0LearningEvidenceRecordV1(
            recordId: 'catalog-growth-existing-answer',
            createdOrder: 1,
            worldId: 'world_1',
            lessonId: 'what_poker_is',
            taskId: 'what_poker_is_find_hero',
            choiceId: 'hero',
            expectedChoiceId: 'hero',
            isCorrect: true,
            errorType: 'none',
            repairFocusId: 'hero_seat',
            skillAtomId: 'table_read',
            decisionTimeBucket: 'under_3s',
            resultKind: 'correct',
          ),
        ],
      );
      SharedPreferences.setMockInitialValues(<String, Object>{
        'intake_completed_v1': true,
        'act0_welcome_completed_v1': true,
        progressKey: jsonEncode(<String, Object?>{
          'schemaVersion': 17,
          'completedTaskIds': completedTasks.toList(),
          'skippedTaskIds': <String>[],
          'completedLessonIds': completedLessons.toList(),
          'completedWorldIds': <String>['world_1'],
          'retainedAccessWorldIds': <String>['world_1', 'world_2'],
          'selectedWorldId': nextWorld.worldId,
          'selectedLessonId': nextLesson.lessonId,
          'selectedTaskId': nextTask.taskId,
          'earnedXp': retainedXp,
          'lessonResume': <String, Object?>{
            'worldId': nextWorld.worldId,
            'lessonId': nextLesson.lessonId,
            'taskId': nextTask.taskId,
            'phase': 'theory',
            'teachingStepIndex': 1,
            'selectedOptionId': null,
          },
          'reviewMistakeHistory': <Object>[],
          'reviewResolutionReceipts': <Object>[],
          'learningEvidenceHistory': evidence.toPayload(),
        }),
      });

      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('act0_academy_home_leaf_cta')).hitTestable(),
      );
      await tester.pumpAndSettle();

      final runner = tester.widget<Act0LessonRunnerShellV1>(
        find.byType(Act0LessonRunnerShellV1),
      );
      expect(runner.selectedLessonId, nextLesson.lessonId);
      expect(runner.selectedTaskId, nextTask.taskId);
      expect(runner.runner.phase, Act0LessonPhaseV1.theory);
      expect(runner.runner.teachingStepIndex, 1);

      await tester.tap(
        find.byKey(const Key('act0_shell_runner_back')).hitTestable(),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Learn').last);
      await tester.pumpAndSettle();
      final allLessons = find.widgetWithText(TextButton, 'All lessons');
      if (allLessons.evaluate().isNotEmpty) {
        await tester.tap(allLessons.hitTestable());
        await tester.pumpAndSettle();
      }
      await tester.tap(
        find.byKey(const Key('act0_shell_levels_menu_button')).hitTestable(),
      );
      await tester.pumpAndSettle();
      final firstWorldNode = find.byKey(const Key('act0_shell_world_1'));
      await tester.scrollUntilVisible(
        firstWorldNode,
        -240,
        scrollable: find.descendant(
          of: find.byKey(const Key('act0_shell_worlds_content_scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      await Scrollable.ensureVisible(
        tester.element(firstWorldNode),
        alignment: 0.5,
        duration: Duration.zero,
      );
      await tester.pump();
      await tester.tap(firstWorldNode.hitTestable());
      await tester.pumpAndSettle();
      expect(find.text(addedLesson.title), findsWidgets);
      await _tapCatalogGrowthKeyV1(
        tester,
        'act0_shell_lesson_${addedLesson.title}',
      );
      expect(find.text('New material'), findsOneWidget);

      final dynamic shell = tester.state(find.byType(Act0ShellPreviewScreenV1));
      shell.debugPersistProgressV1();
      await tester.pump(const Duration(milliseconds: 100));
      final prefs = await SharedPreferences.getInstance();
      final restored =
          jsonDecode(prefs.getString(progressKey)!) as Map<String, dynamic>;
      expect(restored['earnedXp'], retainedXp);
      expect(
        (restored['completedTaskIds'] as List).toSet(),
        containsAll(completedTasks),
      );
      expect(restored['completedWorldIds'], contains('world_1'));
      expect(restored['retainedAccessWorldIds'], contains('world_2'));
      expect(restored['learningEvidenceHistory'], evidence.toPayload());
      expect(restored['lessonResume'], <String, Object?>{
        'worldId': nextWorld.worldId,
        'lessonId': nextLesson.lessonId,
        'taskId': nextTask.taskId,
        'phase': 'theory',
        'teachingStepIndex': 1,
        'selectedOptionId': null,
      });

      tester
          .widget<Act0LearnPathShellV1>(find.byType(Act0LearnPathShellV1))
          .onStartTask(
            addedLesson.lessonId,
            addedLesson.courseTaskList.first.taskId,
          );
      await tester.pumpAndSettle();
      await _advanceCatalogGrowthToPromptV1(tester);
      final detourRunner = _catalogGrowthRunnerV1(tester);
      final detourPhase = detourRunner.runner.phase.name;
      final detourStep = detourRunner.runner.teachingStepIndex;
      expect(detourRunner.selectedLessonId, addedLesson.lessonId);

      shell.debugPersistProgressV1();
      await tester.pump(const Duration(milliseconds: 100));
      final detourSaved =
          jsonDecode(prefs.getString(progressKey)!) as Map<String, dynamic>;
      expect(detourSaved['lessonResume']['lessonId'], addedLesson.lessonId);
      expect(
        detourSaved['suspendedLessonResume']['lessonId'],
        nextLesson.lessonId,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('act0_academy_home_leaf_cta')).hitTestable(),
      );
      await tester.pumpAndSettle();
      final coldDetourRunner = _catalogGrowthRunnerV1(tester);
      expect(coldDetourRunner.selectedLessonId, addedLesson.lessonId);
      expect(coldDetourRunner.runner.phase.name, detourPhase);
      expect(coldDetourRunner.runner.teachingStepIndex, detourStep);

      await _finishCatalogGrowthLessonV1(tester, addedLesson.lessonId);
      await tester.pump(const Duration(milliseconds: 100));
      final completedDetour =
          jsonDecode(prefs.getString(progressKey)!) as Map<String, dynamic>;
      final addedLessonXp = addedLesson.courseTaskList.fold<int>(
        0,
        (sum, task) => sum + task.rewardXp,
      );
      expect(completedDetour['earnedXp'], retainedXp + addedLessonXp);
      expect(
        (completedDetour['completedTaskIds'] as List).toSet(),
        containsAll(addedLesson.courseTaskList.map((task) => task.taskId)),
      );
      expect(
        completedDetour['completedLessonIds'],
        contains(addedLesson.lessonId),
      );
      expect(completedDetour, isNot(contains('suspendedLessonResume')));
      expect(completedDetour['lessonResume']['lessonId'], nextLesson.lessonId);
      final evidenceTaskIds =
          (completedDetour['learningEvidenceHistory'] as List)
              .map((row) => (row as Map)['taskId'])
              .toSet();
      expect(evidenceTaskIds, contains('what_poker_is_find_hero'));
      expect(
        evidenceTaskIds,
        containsAll(addedLesson.courseTaskList.map((task) => task.taskId)),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('act0_academy_home_leaf_cta')).hitTestable(),
      );
      await tester.pumpAndSettle();
      final returnedRunner = _catalogGrowthRunnerV1(tester);
      expect(returnedRunner.selectedLessonId, nextLesson.lessonId);
      expect(returnedRunner.selectedTaskId, nextTask.taskId);
      expect(returnedRunner.runner.phase, Act0LessonPhaseV1.theory);
      expect(returnedRunner.runner.teachingStepIndex, 1);

      final dynamic returnedShell = tester.state(
        find.byType(Act0ShellPreviewScreenV1),
      );
      returnedShell.debugPersistProgressV1();
      await tester.pump(const Duration(milliseconds: 100));
      final repeated =
          jsonDecode(prefs.getString(progressKey)!) as Map<String, dynamic>;
      expect(repeated['earnedXp'], retainedXp + addedLessonXp);
      expect(repeated, isNot(contains('suspendedLessonResume')));
    },
  );

  testWidgets(
    'a newly added lesson stays visible without revoking completed-world access',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final catalog = Act0ShellStateV1.sample;
      final completedWorld = catalog.worldById('world_1');
      final addedLesson = completedWorld.lessons[7];
      final nextWorld = catalog.worldById('world_2');
      final completedTasks = <String>{
        for (final lesson in completedWorld.lessons)
          for (final task in lesson.courseTaskList) task.taskId,
      };
      final completedLessons = <String>{
        for (final lesson in completedWorld.lessons) lesson.lessonId,
      };
      final earnedXp = completedWorld.lessons
          .expand((lesson) => lesson.courseTaskList)
          .fold<int>(0, (sum, task) => sum + task.rewardXp);
      final addedLessonXp = addedLesson.courseTaskList.fold<int>(
        0,
        (sum, task) => sum + task.rewardXp,
      );
      final retainedXp = earnedXp - addedLessonXp;
      final nextLesson = nextWorld.lessons.first;
      final nextTask = nextLesson.courseTaskList.first;
      SharedPreferences.setMockInitialValues(<String, Object>{
        'intake_completed_v1': true,
        'act0_welcome_completed_v1': true,
        progressKey: jsonEncode(<String, Object>{
          'schemaVersion': 17,
          'completedTaskIds': completedTasks.toList(),
          'skippedTaskIds': <String>[],
          'completedLessonIds': completedLessons.toList(),
          'selectedWorldId': nextWorld.worldId,
          'selectedLessonId': nextLesson.lessonId,
          'selectedTaskId': nextTask.taskId,
          'earnedXp': earnedXp,
          'reviewMistakeHistory': <Object>[],
          'reviewResolutionReceipts': <Object>[],
          'learningEvidenceHistory': <Object>[],
        }),
      });

      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      dynamic shell = tester.state(find.byType(Act0ShellPreviewScreenV1));
      shell.debugPersistProgressV1();
      await tester.pump(const Duration(milliseconds: 100));
      final prefs = await SharedPreferences.getInstance();
      final beforeUpdate =
          jsonDecode(prefs.getString(progressKey)!) as Map<String, dynamic>;
      expect(beforeUpdate['completedWorldIds'], contains('world_1'));
      expect(
        beforeUpdate['retainedAccessWorldIds'],
        containsAll(<String>['world_1', 'world_2']),
      );

      final afterUpdate = Map<String, dynamic>.from(beforeUpdate);
      afterUpdate['completedTaskIds'] =
          (beforeUpdate['completedTaskIds'] as List)
              .where(
                (id) => !addedLesson.courseTaskList.any(
                  (task) => task.taskId == id,
                ),
              )
              .toList();
      afterUpdate['completedLessonIds'] =
          (beforeUpdate['completedLessonIds'] as List)
              .where((id) => id != addedLesson.lessonId)
              .toList();
      afterUpdate['earnedXp'] = retainedXp;
      final retainedTaskCount =
          (afterUpdate['completedTaskIds'] as List).length;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      SharedPreferences.setMockInitialValues(<String, Object>{
        'intake_completed_v1': true,
        'act0_welcome_completed_v1': true,
        progressKey: jsonEncode(afterUpdate),
      });
      final updatedPrefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      expect(find.text(addedLesson.title), findsWidgets);
      expect(find.textContaining('New material'), findsOneWidget);
      expect(
        find.text(
          '${completedWorld.lessons.length - 1} of '
          '${completedWorld.lessons.length} lessons complete',
        ),
        findsWidgets,
      );
      await tester.tap(
        find.byKey(const Key('act0_academy_home_leaf_cta')).hitTestable(),
      );
      await tester.pumpAndSettle();
      final runner = tester.widget<Act0LessonRunnerShellV1>(
        find.byType(Act0LessonRunnerShellV1),
      );
      expect(runner.selectedLessonId, addedLesson.lessonId);
      expect(runner.selectedTaskId, addedLesson.courseTaskList.first.taskId);

      await tester.tap(
        find.byKey(const Key('act0_shell_runner_back')).hitTestable(),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Learn').last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('act0_shell_levels_menu_button')).hitTestable(),
      );
      await tester.pumpAndSettle();
      final nextWorldNode = find.byKey(
        Key('act0_shell_world_${nextWorld.worldNumber}'),
      );
      await tester.scrollUntilVisible(
        nextWorldNode,
        240,
        scrollable: find.descendant(
          of: find.byKey(const Key('act0_shell_worlds_content_scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      await Scrollable.ensureVisible(
        tester.element(nextWorldNode),
        alignment: 0.5,
        duration: Duration.zero,
      );
      await tester.pump();
      await tester.tap(nextWorldNode.hitTestable());
      await tester.pumpAndSettle();
      shell = tester.state(find.byType(Act0ShellPreviewScreenV1));
      expect(shell.debugSelectedWorldIdV1(), nextWorld.worldId);

      await tester.tap(find.text('You').last);
      await tester.pumpAndSettle();
      expect(
        find.text('$retainedTaskCount tasks completed'),
        findsOneWidget,
        reason: 'Previously earned course progress must remain visible.',
      );
      expect(
        shell.debugProfileWorldsClearedCountV1(),
        1,
        reason: 'The previously earned world clear remains profile evidence.',
      );

      shell.debugPersistProgressV1();
      await tester.pump(const Duration(milliseconds: 100));
      final restored =
          jsonDecode(updatedPrefs.getString(progressKey)!)
              as Map<String, dynamic>;
      expect(restored['earnedXp'], retainedXp);
      expect(
        (restored['completedLessonIds'] as List).toSet(),
        containsAll(completedLessons.difference({addedLesson.lessonId})),
      );
      expect(restored['completedWorldIds'], contains('world_1'));
      expect(restored['retainedAccessWorldIds'], contains('world_2'));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      expect(find.text(addedLesson.title), findsWidgets);
      expect(
        find.text(
          '${completedWorld.lessons.length - 1} of '
          '${completedWorld.lessons.length} lessons complete',
        ),
        findsWidgets,
      );
    },
  );
}

Act0LessonRunnerShellV1 _catalogGrowthRunnerV1(WidgetTester tester) => tester
    .widget<Act0LessonRunnerShellV1>(find.byType(Act0LessonRunnerShellV1));

Future<void> _tapCatalogGrowthKeyV1(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  expect(target, findsOneWidget);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _advanceCatalogGrowthToPromptV1(WidgetTester tester) async {
  for (var step = 0; step < 16; step++) {
    final runner = _catalogGrowthRunnerV1(tester).runner;
    if (runner.activeTeachingStep == null &&
        runner.phase == Act0LessonPhaseV1.drill) {
      return;
    }
    final theory = find.byKey(const Key('act0_shell_theory_continue_cta'));
    await _tapCatalogGrowthKeyV1(
      tester,
      theory.evaluate().isNotEmpty
          ? 'act0_shell_theory_continue_cta'
          : 'act0_shell_continue_cta',
    );
  }
  fail('Catalog-growth lesson did not reach its decision prompt.');
}

Future<void> _finishCatalogGrowthLessonV1(
  WidgetTester tester,
  String lessonId,
) async {
  for (var step = 0; step < 80; step++) {
    if (find
            .byKey(const Key('act0_shell_block_summary_continue_cta'))
            .evaluate()
            .isNotEmpty ||
        find
            .byKey(const Key('act0_shell_result_close'))
            .evaluate()
            .isNotEmpty) {
      return;
    }
    final runnerFinder = find.byType(Act0LessonRunnerShellV1);
    if (runnerFinder.evaluate().isEmpty) return;
    final shell = _catalogGrowthRunnerV1(tester);
    if (shell.selectedLessonId != lessonId) return;
    final runner = shell.runner;
    final feedback = find.byKey(const Key('act0_shell_feedback_continue_cta'));
    if (feedback.evaluate().isNotEmpty) {
      await _tapCatalogGrowthKeyV1(tester, 'act0_shell_feedback_continue_cta');
      continue;
    }
    if (runner.selectedOptionId == null && runner.options.isNotEmpty) {
      final correct = runner.options.firstWhere((option) => option.isCorrect);
      final choiceKey = correct.seatId == null
          ? 'act0_shell_option_${correct.id}'
          : 'act0_shell_seat_tap_${correct.seatId}';
      if (find.byKey(Key(choiceKey)).evaluate().isNotEmpty) {
        await _tapCatalogGrowthKeyV1(tester, choiceKey);
        continue;
      }
    }
    final theory = find.byKey(const Key('act0_shell_theory_continue_cta'));
    final regular = find.byKey(const Key('act0_shell_continue_cta'));
    if (theory.evaluate().isNotEmpty || regular.evaluate().isNotEmpty) {
      await _tapCatalogGrowthKeyV1(
        tester,
        theory.evaluate().isNotEmpty
            ? 'act0_shell_theory_continue_cta'
            : 'act0_shell_continue_cta',
      );
      continue;
    }
    fail(
      'Catalog-growth route has no visible action at step $step: '
      '${shell.selectedTaskId}/${runner.phase.name}/'
      '${runner.teachingStepIndex}/${runner.selectedOptionId}.',
    );
  }
  fail('Catalog-growth lesson did not complete within the bounded route.');
}
