import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_f7_scene_gate_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_w1_rules_check_v1.dart';

/// TABLE-01.CARDS scope guard: the "marker cluster hangs beside the plate"
/// rule belongs to the compact emergency table only. The ordinary, unregistered
/// table scene (hand view, `Act0TableSceneV1` without the runner's fallback
/// flags) keeps its accepted anchor on the plate's corner, so each cluster still
/// overlaps its own plate horizontally.
void main() {
  testWidgets('ordinary table scene keeps markers anchored on the plate', (
    tester,
  ) async {
    await tester.runAsync(() => Act0F7SceneGateV1.masterTableStore.warmUp());
    await tester.binding.setSurfaceSize(const Size(393, 852));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final base = act0W1RulesQuestionsV1
        .firstWhere((q) => q.id == 'check_behind')
        .runner(0)
        .table;
    // Give two villain seats aggressor tags so non-hero clusters exist.
    final table = base.copyWith(
      seats: [
        for (final s in base.seats)
          if (!s.isHero && (s.seatId == 'utg' || s.seatId == 'co'))
            Act0SeatStateV1(
              seatId: s.seatId,
              seatLabel: s.seatLabel,
              displayName: s.displayName,
              isLastAggressor: true,
              stackLabel: s.stackLabel,
              isOccupied: s.isOccupied,
            )
          else
            s,
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 393,
            height: 420,
            child: Act0TableSceneV1(table: table),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('act0_f7_registered_scene')), findsNothing);
    var checked = 0;
    for (final seat in table.seats) {
      final cluster = find.byKey(
        Key('act0_shell_marker_cluster_${seat.seatId}'),
      );
      final plate = find.byKey(Key('act0_shell_seat_identity_${seat.seatId}'));
      if (seat.isHero) continue;
      if (cluster.evaluate().isEmpty || plate.evaluate().isEmpty) continue;
      final c = tester.getRect(cluster.first);
      final p = tester.getRect(plate.first);
      checked++;
      expect(
        c.right > p.left && c.left < p.right,
        isTrue,
        reason: '${seat.seatId}: cluster $c should still overlap plate $p',
      );
    }
    expect(checked, greaterThan(0));
  });
}
