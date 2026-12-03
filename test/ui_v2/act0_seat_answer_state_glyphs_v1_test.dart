import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_f7_scene_gate_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_home_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_scene_profile_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';

import '../support/act0_source_choreography_test_wait_v1.dart';

/// C/V7 TABLE-01.TURN-STATE / FOLD-STATE: a seat answer must end in a mark,
/// not in ring colour alone; an unpicked seat stops looking tappable while its
/// hit target stays; whose turn it is carries a word as well as a ring.
void main() {
  Future<Act0LessonTaskV1> pump(
    WidgetTester tester,
    String taskId, {
    Act0LessonPhaseV1 phase = Act0LessonPhaseV1.drill,
    String? selected,
    Size size = const Size(393, 852),
    double scale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    if (kAct0R58MasterTable) {
      await tester.runAsync(() async {
        await Act0F7SceneGateV1.masterTableStore.warmUp();
        await Act0F7SceneGateV1.premiumStore.warmUp();
      });
    }
    late Act0LessonTaskV1 task;
    late Act0WorldCardV1 world;
    late Act0LessonCardV1 lesson;
    for (final w in Act0ShellStateV1.sample.worlds) {
      for (final l in w.lessons) {
        for (final t in l.taskList) {
          if (t.taskId == taskId) {
            task = t;
            world = w;
            lesson = l;
          }
        }
      }
    }
    final source = task.runner;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        home: Scaffold(
          body: SafeArea(
            child: Act0LessonRunnerShellV1(
              runner: source.copyWith(
                phase: phase,
                teachingStepIndex: source.teachingSteps.length,
                selectedOptionId: selected,
              ),
              worldNumber: world.worldNumber,
              selectedWorldId: world.worldId,
              selectedLessonId: lesson.lessonId,
              selectedTaskId: taskId,
              selectedTaskFamily: task.resolvedTaskFamily,
              compositionFamily: task.resolvedCompositionFamily,
              tablePresentation: task.tablePresentation,
              onBack: () {},
              onContinueTheory: () {},
              onContinueReview: () {},
              onChooseOption: (_) {},
              onSelectSizingPreset: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await pumpSourceChoreographyToDecisionV1(tester, source.table);
    return task;
  }

  Finder glyph(String seatId, String name) =>
      find.byKey(Key('act0_shell_seat_glyph_${seatId}_$name'));

  Finder anyGlyph(String name) => find.byWidgetPredicate((w) {
    final key = w.key;
    return key is ValueKey<String> &&
        key.value.startsWith('act0_shell_seat_glyph_') &&
        key.value.endsWith('_$name');
  });

  const taskId = 'w11_first_in_seat';

  for (final size in const [Size(393, 852), Size(430, 932)]) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('offered seats carry the touch glyph, Folded included · '
          '${size.width} x$scale', (tester) async {
        final task = await pump(tester, taskId, size: size, scale: scale);
        final offered = task.runner.options
            .where((o) => o.seatId != null)
            .map((o) => o.seatId!)
            .toList();
        expect(offered.length, 3);
        final folded = task.runner.table.seats
            .where((s) => s.isFolded && offered.contains(s.seatId))
            .map((s) => s.seatId)
            .toList();
        expect(folded, isNotEmpty, reason: 'task must offer a Folded seat');
        for (final id in offered) {
          expect(glyph(id, 'offer'), findsOneWidget, reason: id);
          expect(find.byKey(Key('act0_shell_seat_tap_$id')), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'wrong pick ends in ✕, the answer in ✓, others stop offering · '
        '${size.width} x$scale',
        (tester) async {
          final probe = await pump(tester, taskId, size: size, scale: scale);
          final wrong = probe.runner.options.firstWhere(
            (o) => o.seatId != null && !o.isCorrect,
          );
          final right = probe.runner.options.firstWhere(
            (o) => o.seatId != null && o.isCorrect,
          );
          final other = probe.runner.options.firstWhere(
            (o) => o.seatId != null && !o.isCorrect && o.id != wrong.id,
          );
          await pump(
            tester,
            taskId,
            phase: Act0LessonPhaseV1.review,
            selected: wrong.id,
            size: size,
            scale: scale,
          );
          expect(glyph(wrong.seatId!, 'wrong'), findsOneWidget);
          expect(glyph(right.seatId!, 'answer'), findsOneWidget);
          expect(glyph(other.seatId!, 'seat'), findsOneWidget);
          expect(find.byIcon(Icons.touch_app_rounded), findsNothing);
          for (final o in [wrong, right, other]) {
            expect(
              find.byKey(Key('act0_shell_seat_tap_${o.seatId}')),
              findsOneWidget,
              reason: 'hit target of ${o.seatId} is unchanged',
            );
          }
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('right pick ends in ✓ and nothing else offers · '
          '${size.width} x$scale', (tester) async {
        final probe = await pump(tester, taskId, size: size, scale: scale);
        final right = probe.runner.options.firstWhere(
          (o) => o.seatId != null && o.isCorrect,
        );
        await pump(
          tester,
          taskId,
          phase: Act0LessonPhaseV1.review,
          selected: right.id,
          size: size,
          scale: scale,
        );
        expect(glyph(right.seatId!, 'right'), findsOneWidget);
        expect(anyGlyph('offer'), findsNothing);
        expect(anyGlyph('wrong'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
    'an opponent whose turn it is says so in words, not only a ring',
    (tester) async {
      await pump(tester, 'w4_checkpoint_table_purpose_price');
      final label = tester.widget<Text>(
        find.byKey(const Key('act0_shell_seat_sublabel_bb')),
      );
      expect(label.data, 'To act');
    },
  );
}
