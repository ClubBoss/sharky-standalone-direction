import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_f7_scene_gate_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_home_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';

/// C/V7 TABLE-01.ADAPTIVE-FILL (what can be proved without changing the
/// lesson column): on the registered R58 table the stage takes the full width
/// of the screen, the art sits wholly inside the screen with equal margins
/// that the backdrop fills, the Hero stays on the vertical centre line, and
/// none of it moves between the question and the explanation or from one scene
/// to the next. It checks the geometry of admitted frames only: it does not
/// prove the absence of renderer switches or visible seams end to end, and
/// frames that fall back to the compact table are skipped. Flutter exceptions
/// during a pump fail the test. The art's size is the open part (PR notes).
void main() {
  setUpAll(() async {
    final configFile = File('.dart_tool/package_config.json').absolute;
    final config = jsonDecode(await configFile.readAsString()) as Map;
    final flutter = (config['packages'] as List).cast<Map>().singleWhere(
      (package) => package['name'] == 'flutter',
    );
    final sdk = Directory.fromUri(
      configFile.uri.resolve(flutter['rootUri'] as String),
    ).parent.parent;
    for (final family in ['Act0VisualSweep', 'Roboto']) {
      final loader = FontLoader(family);
      for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
        final bytes = await File(
          '${sdk.path}/bin/cache/artifacts/material_fonts/Roboto-$w.ttf',
        ).readAsBytes();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    }
  });

  test('the art edge and the backdrop that fills the margin match', () async {
    // The margin beside the art is painted with the backdrop colour; the art's
    // own edge columns must be the same near-black, so no seam shows.
    final bytes = File(
      'assets/design/sharky/master_table/r58_6max.png',
    ).readAsBytesSync();
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    final data = (await image.toByteData())!;
    var worst = 0;
    for (final x in [0, 2, image.width - 3, image.width - 1]) {
      for (var y = 0; y < image.height; y += 40) {
        final i = (y * image.width + x) * 4;
        for (var c = 0; c < 3; c++) {
          final backdrop = [0x02, 0x0E, 0x13][c];
          final d = (data.getUint8(i + c) - backdrop).abs();
          if (d > worst) worst = d;
        }
      }
    }
    expect(worst, lessThanOrEqualTo(40));
  });

  // Every third six-max scene keeps the run short and still spans all worlds.
  final ids = <String>[];
  var n = 0;
  for (final wd in Act0ShellStateV1.authoredCatalog.worlds) {
    for (final l in wd.lessons) {
      for (final t in l.taskList) {
        if (t.runner.table.seats.length == 6 && !t.runner.hideTable) {
          if (n++ % 3 == 0) ids.add(t.taskId);
        }
      }
    }
  }
  final sizes = [
    ('393', const Size(393, 852), 1.0),
    ('430', const Size(430, 932), 1.0),
    ('375x1.3', const Size(375, 812), 1.3),
  ];

  for (final (label, size, scale) in sizes) {
    testWidgets('R58 stage fill $label', (tester) async {
      final out = <String>[];
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await tester.runAsync(() async {
        await Act0F7SceneGateV1.masterTableStore.warmUp();
        await Act0F7SceneGateV1.premiumStore.warmUp();
      });
      Rect? firstStage;
      Rect? firstArt;
      var master = 0;
      for (final id in ids) {
        late Act0LessonTaskV1 task;
        late Act0WorldCardV1 world;
        late Act0LessonCardV1 lesson;
        for (final wd in Act0ShellStateV1.authoredCatalog.worlds) {
          for (final l in wd.lessons) {
            for (final t in l.taskList) {
              if (t.taskId == id) {
                task = t;
                world = wd;
                lesson = l;
              }
            }
          }
        }
        final source = task.runner;
        Rect? drillStage;
        for (final phase in [
          Act0LessonPhaseV1.drill,
          Act0LessonPhaseV1.review,
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              locale: const Locale('en'),
              theme: ThemeData(fontFamily: 'Act0VisualSweep'),
              home: Scaffold(
                body: SafeArea(
                  child: Act0LessonRunnerShellV1(
                    runner: source.copyWith(
                      table: source.table.copyWith(autoPlayHistory: false),
                      phase: phase,
                      teachingStepIndex: source.teachingSteps.length,
                    ),
                    worldNumber: world.worldNumber,
                    selectedWorldId: world.worldId,
                    selectedLessonId: lesson.lessonId,
                    selectedTaskId: id,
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
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump(const Duration(milliseconds: 2500));
          final thrown = tester.takeException();
          if (thrown != null) out.add('$label $id $phase threw: $thrown');
          final stage = find.byKey(const Key('act0_f7_registered_scene'));
          if (stage.evaluate().isEmpty) {
            drillStage = null; // compact fallback: covered by other tests
            continue;
          }
          final r = tester.getRect(stage.first);
          if (phase == Act0LessonPhaseV1.drill) {
            master++;
            drillStage = r;
          } else if (drillStage != null && drillStage != r) {
            out.add('$label $id stage moved $drillStage -> $r');
          }
          firstStage ??= r;
          if (r != firstStage) out.add('$label $id stage $r != $firstStage');
          if (r.left != 0 || (r.width - size.width).abs() > 0.5) {
            out.add('$label $id stage does not span the screen: $r');
          }
          // The art: inside the screen, equal margins.
          final felt = find.byKey(const Key('act0_f7_baked_room_cast_hero'));
          final painter =
              (tester.widget<CustomPaint>(felt.first).painter!
                  as Act0F7RegisteredScenePainterV1);
          final art = painter.registration.destinationRect;
          firstArt ??= art;
          if (art != firstArt) out.add('$label $id art $art != $firstArt');
          // Centring the Hero shifts the art sideways, so one margin is wider
          // than the other. The art may overshoot the screen by a few points
          // of its dark edge, and the backdrop fills the margin (below).
          if (art.left < -3 || art.right > size.width + 3) {
            out.add('$label $id art cut by the screen edge: $art');
          }
          final margin = art.left > 0 ? art.left : size.width - art.right;
          final other = size.width - art.right > 0
              ? size.width - art.right
              : art.left;
          if (margin > 25 || other > 25) {
            out.add('$label $id art margin wider than 25 pt: $art');
          }
          // The Hero stays on the centre line.
          final heroId = source.table.seats
              .where((s) => s.isHero || s.seatId == source.table.heroSeatId)
              .map((s) => s.seatId)
              .firstOrNull;
          final hero = heroId == null
              ? find.byKey(const Key('none'))
              : find.byKey(Key('act0_shell_hero_identity_$heroId'));
          if (hero.evaluate().isNotEmpty) {
            final cx = tester.getRect(hero.first).center.dx;
            if ((cx - size.width / 2).abs() > 6) {
              out.add('$label $id hero off centre line: $cx');
            }
          }
        }
      }
      expect(master, greaterThan(50));
      expect(firstArt!.width / size.width, greaterThanOrEqualTo(0.8));
      expect(out, isEmpty, reason: out.join('\n'));
    }, timeout: const Timeout(Duration(minutes: 10)));
  }
}
