import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_repair_gap_adjudication_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_repair_intent_contract_v1.dart';

Act0RepairGoalContractV1 get _goal => act0RepairGoalContractForSourceV1(
  worldId: 'world_1',
  lessonId: 'what_poker_is',
  taskId: 'what_poker_is_find_hero',
  choiceId: 'top',
)!;

Act0RepairIntentV1 _staleIntent({
  String sourceTaskId = 'what_poker_is_find_hero',
  String choiceId = 'top',
  String targetWorldId = 'world_1',
  String targetLessonId = 'what_poker_is',
  String targetTaskId = 'first_table_guide_shared_cards_repair',
  String errorType = 'confused_private_board_cards',
  String missedSignalId = 'hero_button',
  String missedSignalLabel = 'Hero on the Button',
  bool withCurrentWitness = true,
  bool corruptSourceFingerprint = false,
  int? relationRevision,
}) {
  final goal = _goal;
  return Act0RepairIntentV1(
    repairOccurrenceId: 'r56-source-occurrence',
    goalId: withCurrentWitness ? goal.goalId : '',
    relationId: withCurrentWitness ? goal.relationId : '',
    relationRevision: withCurrentWitness
        ? relationRevision ?? goal.relationRevision
        : 0,
    sourceFingerprint: withCurrentWitness
        ? corruptSourceFingerprint
              ? 'not-the-current-source'
              : goal.sourceFingerprint
        : '',
    targetFingerprint: withCurrentWitness ? goal.targetFingerprint : '',
    sourceWorldId: 'world_1',
    sourceLessonId: 'what_poker_is',
    sourceTaskId: sourceTaskId,
    choiceId: choiceId,
    result: 'incorrect',
    errorType: errorType,
    missedSignalId: missedSignalId,
    missedSignalLabel: missedSignalLabel,
    skillAtomId: 'table_position_read',
    skillLabel: 'Table position read',
    targetWorldId: targetWorldId,
    targetLessonId: targetLessonId,
    targetTaskId: targetTaskId,
    mappingType: 'repair',
    reasonCode: 'same_signal_table_position_read_hero_button',
  );
}

void main() {
  const compatibleTargets =
      <
        ({
          String name,
          String world,
          String lesson,
          String task,
          String errorType,
          String signalLabel,
        })
      >[
        (
          name: 'legacy position checkpoint target',
          world: 'world_3',
          lesson: 'position_checkpoint',
          task: 'position_checkpoint_position_checkpoint_table_notice',
          errorType: 'confused_table_identity',
          signalLabel: 'Hero on the Button',
        ),
        (
          name: 'legacy BTN repair target',
          world: 'world_3',
          lesson: 'position_six_seats',
          task: 'position_six_seats_position_repair_seat_id_btn',
          errorType: 'confused_table_identity',
          signalLabel: 'Button',
        ),
        (
          name: 'current shared-card target',
          world: 'world_1',
          lesson: 'what_poker_is',
          task: 'first_table_guide_shared_cards_repair',
          errorType: 'confused_private_board_cards',
          signalLabel: 'Hero on the Button',
        ),
      ];

  for (final target in compatibleTargets) {
    test('${target.name} migrates only with the current source witness', () {
      final stale = _staleIntent(
        targetWorldId: target.world,
        targetLessonId: target.lesson,
        targetTaskId: target.task,
        errorType: target.errorType,
        missedSignalLabel: target.signalLabel,
      );

      final migrated = migrateAct0ConfirmedOpenR56RepairIntentV1(
        stale,
        isOpen: true,
      );

      expect(migrated, isNot(same(stale)));
      expect(migrated.schemaVersion, stale.schemaVersion);
      expect(migrated.repairOccurrenceId, stale.repairOccurrenceId);
      expect(migrated.sourceWorldId, stale.sourceWorldId);
      expect(migrated.sourceLessonId, stale.sourceLessonId);
      expect(migrated.sourceTaskId, stale.sourceTaskId);
      expect(migrated.choiceId, stale.choiceId);
      expect(migrated.result, stale.result);
      expect(migrated.mappingType, stale.mappingType);
      expect(migrated.goalId, _goal.goalId);
      expect(migrated.relationId, _goal.relationId);
      expect(migrated.relationRevision, _goal.relationRevision);
      expect(migrated.sourceFingerprint, _goal.sourceFingerprint);
      expect(migrated.targetFingerprint, _goal.targetFingerprint);
      expect(migrated.errorType, 'confused_private_board_cards');
      expect(migrated.missedSignalId, 'confused_private_board_cards');
      expect(migrated.missedSignalLabel, 'Private and shared cards');
      expect(migrated.skillAtomId, 'private_board_distinction');
      expect(migrated.skillLabel, 'Private and shared cards');
      expect(migrated.targetWorldId, _goal.targetWorldId);
      expect(migrated.targetLessonId, _goal.targetLessonId);
      expect(migrated.targetTaskId, _goal.targetTaskId);
      expect(
        migrated.reasonCode,
        'same_signal_private_board_distinction_confused_private_board_cards',
      );

      expect(
        migrateAct0ConfirmedOpenR56RepairIntentV1(migrated, isOpen: true),
        same(migrated),
        reason: 'migration must be idempotent',
      );
    });
  }

  test('closed or immutable history is never rewritten', () {
    final stale = _staleIntent();
    expect(
      migrateAct0ConfirmedOpenR56RepairIntentV1(stale, isOpen: false),
      same(stale),
    );
  });

  test('legacy target without the current authored witness is preserved', () {
    final stale = _staleIntent(
      targetWorldId: 'world_3',
      targetLessonId: 'position_checkpoint',
      targetTaskId: 'position_checkpoint_position_checkpoint_table_notice',
      withCurrentWitness: false,
    );
    expect(
      migrateAct0ConfirmedOpenR56RepairIntentV1(stale, isOpen: true),
      same(stale),
    );
  });

  test('suspicious or unrelated intents are preserved byte-for-byte', () {
    final suspicious = <Act0RepairIntentV1>[
      _staleIntent(corruptSourceFingerprint: true),
      _staleIntent(relationRevision: _goal.relationRevision - 1),
      _staleIntent(choiceId: 'random'),
      _staleIntent(sourceTaskId: 'what_poker_is_table_read_recheck'),
      _staleIntent(
        targetWorldId: 'world_8',
        targetLessonId: 'spr_and_commitment',
        targetTaskId: 'what_poker_is_side_pot_intro',
      ),
      _staleIntent(
        missedSignalId: 'board_cards',
        missedSignalLabel: 'Board cards',
      ),
    ];

    for (final intent in suspicious) {
      expect(
        migrateAct0ConfirmedOpenR56RepairIntentV1(intent, isOpen: true),
        same(intent),
        reason: intent.toPayload().toString(),
      );
    }
  });
}
