import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_multi_repair_queue_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_practice_repair_queue_projection_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_queue_resolution_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_repair_gap_adjudication_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_repair_intent_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_repair_outcome_projection_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/app_root.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _progressKey = 'act0_shell_progress_v1';

Act0RepairGoalContractV1 get _goal => act0RepairGoalContractForSourceV1(
  worldId: 'world_1',
  lessonId: 'what_poker_is',
  taskId: 'what_poker_is_find_hero',
  choiceId: 'top',
)!;

Act0RepairIntentV1 _staleIntent({
  required String targetWorldId,
  required String targetLessonId,
  required String targetTaskId,
  String occurrence = 'r56-open-occurrence',
}) {
  final goal = _goal;
  return Act0RepairIntentV1(
    repairOccurrenceId: occurrence,
    goalId: goal.goalId,
    relationId: goal.relationId,
    relationRevision: goal.relationRevision,
    sourceFingerprint: goal.sourceFingerprint,
    targetFingerprint: goal.targetFingerprint,
    sourceWorldId: goal.sourceWorldId,
    sourceLessonId: goal.sourceLessonId,
    sourceTaskId: goal.sourceTaskId,
    choiceId: goal.sourceChoiceId,
    result: 'incorrect',
    errorType: targetWorldId == 'world_3'
        ? 'confused_table_identity'
        : 'confused_private_board_cards',
    missedSignalId: 'hero_button',
    missedSignalLabel: 'Hero on the Button',
    skillAtomId: 'table_position_read',
    skillLabel: 'Table position read',
    targetWorldId: targetWorldId,
    targetLessonId: targetLessonId,
    targetTaskId: targetTaskId,
    mappingType: 'repair',
    reasonCode: 'same_signal_table_position_read_hero_button',
  );
}

Act0RepairIntentV1 _unrelatedIntent() => const Act0RepairIntentV1(
  repairOccurrenceId: 'unrelated-open-occurrence',
  sourceWorldId: 'world_1',
  sourceLessonId: 'what_poker_is',
  sourceTaskId: 'what_poker_is_table_read_transfer',
  choiceId: 'not_sure_yet',
  result: 'suboptimal',
  errorType: 'confused_table_identity',
  missedSignalId: 'hero_cards_board_pot',
  missedSignalLabel: 'Hero cards, board, and pot',
  skillAtomId: 'table_read',
  skillLabel: 'Table read',
  targetWorldId: 'world_1',
  targetLessonId: 'what_poker_is',
  targetTaskId: 'what_poker_is_table_read_recheck',
  mappingType: 'repair',
  reasonCode: 'same_signal_table_read_hero_cards_board_pot',
);

Act0MultiRepairQueueEntryV1 _entry(
  Act0RepairIntentV1 intent, {
  required int created,
  required int updated,
  required int attempts,
  required String state,
  String? sessionId,
}) => Act0MultiRepairQueueEntryV1(
  queueItemId: queueItemIdForAct0RepairIntentV1(intent),
  sourceRepairIdentity: repairQueueIdentityKeyForAct0RepairIntentV1(intent),
  conceptFamilyId: intent.missedSignalId,
  sourceTaskId: intent.sourceTaskId,
  sourceSessionId: sessionId,
  createdAtOrder: created,
  lastUpdatedAtOrder: updated,
  attemptCount: attempts,
  resolutionState: state,
  repairIntent: intent,
);

Future<Map<String, dynamic>> _persisted(WidgetTester tester) async {
  final dynamic state = tester.state(find.byType(Act0ShellPreviewScreenV1));
  state.debugPersistProgressV1();
  await tester.pump(const Duration(milliseconds: 350));
  final prefs = await SharedPreferences.getInstance();
  return jsonDecode(prefs.getString(_progressKey)!) as Map<String, dynamic>;
}

void main() {
  const targets = <({String name, String world, String lesson, String task})>[
    (
      name: 'old position target',
      world: 'world_3',
      lesson: 'position_checkpoint',
      task: 'position_checkpoint_position_checkpoint_table_notice',
    ),
    (
      name: 'current shared-card target',
      world: 'world_1',
      lesson: 'what_poker_is',
      task: 'first_table_guide_shared_cards_repair',
    ),
  ];

  for (final target in targets) {
    testWidgets(
      'AppRoot cold restore repairs ${target.name} once and preserves truth',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final stale = _staleIntent(
          targetWorldId: target.world,
          targetLessonId: target.lesson,
          targetTaskId: target.task,
        );
        final corrected = migrateAct0ConfirmedOpenR56RepairIntentV1(
          stale,
          isOpen: true,
        );
        final staleEntry = _entry(
          stale,
          created: 1,
          updated: 4,
          attempts: 2,
          state: act0MultiRepairQueueStateUnresolvedV1,
          sessionId: 'stale-session',
        );
        final correctedEntry = _entry(
          corrected,
          created: 2,
          updated: 5,
          attempts: 3,
          state: act0MultiRepairQueueStateAttemptedNotResolvedV1,
          sessionId: 'current-session',
        );
        final unrelatedEntry = _entry(
          _unrelatedIntent(),
          created: 3,
          updated: 3,
          attempts: 1,
          state: act0MultiRepairQueueStateUnresolvedV1,
        );
        final historicalIntent = _staleIntent(
          targetWorldId: 'world_3',
          targetLessonId: 'position_checkpoint',
          targetTaskId: 'position_checkpoint_position_checkpoint_table_notice',
          occurrence: 'completed-history-occurrence',
        );
        final completedHistory = Act0RepairOutcomeV1(
          repairOccurrenceId: historicalIntent.repairOccurrenceId,
          repairIntent: historicalIntent,
          sourceTaskId: historicalIntent.sourceTaskId,
          repairTaskId: historicalIntent.targetTaskId,
          repairFocusKey: historicalIntent.missedSignalId,
          queueItemId: queueItemIdForAct0RepairIntentV1(historicalIntent),
          targetWorldId: historicalIntent.targetWorldId,
          targetLessonId: historicalIntent.targetLessonId,
          targetTaskId: historicalIntent.targetTaskId,
          selectedChoiceId: 'bottom',
          correctChoiceId: 'bottom',
          isCorrect: true,
          outcomeState: act0RepairOutcomeStateCorrectV1,
          sequence: 9,
          sourceType: act0PracticeRepairQueueSourceActiveRepairV1,
          sessionId: 'completed-session',
        ).toPayload();
        final snapshot = <String, Object?>{
          'schemaVersion': 18,
          'completedTaskIds': <String>['what_poker_is_theory'],
          'skippedTaskIds': <String>[],
          'completedLessonIds': <String>[],
          'selectedWorldId': 'world_1',
          'selectedLessonId': 'what_poker_is',
          'selectedTaskId': 'what_poker_is_find_hero',
          'earnedXp': 7,
          'openRepairIntents': <Object>[
            stale.toPayload(),
            corrected.toPayload(),
            unrelatedEntry.repairIntent.toPayload(),
          ],
          'multiRepairQueue': <String, Object?>{
            'schemaVersion': 1,
            'maxActiveItems': 3,
            'entries': <Object>[
              staleEntry.toPayload(),
              correctedEntry.toPayload(),
              unrelatedEntry.toPayload(),
            ],
          },
          'multiRepairQueueOrder': 5,
          'learningEvidenceHistory': <Object>[],
          'reviewResolutionReceipts': <Object>[],
          'reviewMistakeHistory': <Object>[],
          'repairOutcomeProjection': <Object>[completedHistory],
        };
        SharedPreferences.setMockInitialValues(<String, Object>{
          'act0_welcome_completed_v1': true,
          'intake_completed_v1': true,
          _progressKey: jsonEncode(snapshot),
        });

        await tester.pumpWidget(
          const AppRoot(debugLegacyPlacementOnStart: true),
        );
        await tester.pumpAndSettle();
        expect(find.byType(Act0ShellPreviewScreenV1), findsOneWidget);
        final first = await _persisted(tester);
        final firstEntries =
            ((first['multiRepairQueue'] as Map)['entries'] as List).cast<Map>();
        expect(firstEntries, hasLength(2));
        final repaired = firstEntries.singleWhere(
          (entry) => entry['sourceTaskId'] == 'what_poker_is_find_hero',
        );
        expect(
          repaired['queueItemId'],
          queueItemIdForAct0RepairIntentV1(corrected),
        );
        expect(
          repaired['sourceRepairIdentity'],
          repairQueueIdentityKeyForAct0RepairIntentV1(corrected),
        );
        expect(repaired['conceptFamilyId'], 'confused_private_board_cards');
        expect(repaired['createdAtOrder'], 1);
        expect(repaired['lastUpdatedAtOrder'], 5);
        expect(repaired['attemptCount'], 5);
        expect(
          repaired['resolutionState'],
          act0MultiRepairQueueStateAttemptedNotResolvedV1,
        );
        expect(repaired['sourceSessionId'], 'current-session');
        expect(repaired['repairIntent'], corrected.toPayload());
        expect(
          firstEntries.singleWhere(
            (entry) =>
                entry['sourceTaskId'] == 'what_poker_is_table_read_transfer',
          ),
          unrelatedEntry.toPayload(),
        );
        expect(first['completedTaskIds'], ['what_poker_is_theory']);
        expect(first['earnedXp'], 7);
        expect(first['repairOutcomeProjection'], [completedHistory]);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          const AppRoot(debugLegacyPlacementOnStart: true),
        );
        await tester.pumpAndSettle();
        final second = await _persisted(tester);
        expect(second['multiRepairQueue'], first['multiRepairQueue']);
        expect(second['repairOutcomeProjection'], [completedHistory]);
        expect(second['completedTaskIds'], first['completedTaskIds']);
        expect(second['earnedXp'], first['earnedXp']);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
