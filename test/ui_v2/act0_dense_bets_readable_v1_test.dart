import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_f7_scene_gate_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_home_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';

/// C/V7 TABLE-01.STACKS (dense simultaneous bets): every live villain seat of
/// every five-plus-seat scene is given a bet of a different length, using the
/// real catalog labels (shortest `0.5 BB`, longest `11.5 BB`; the catalog has
/// no longer one). Nothing may hide a bet amount, a stack or leave a bet
/// that reads as a neighbour's. Edge touches that hide nothing are not counted.
///
/// Measured, not a promise: this synthetic deal is denser than any authored
/// one (every live seat bets at once; authored scenes have one to three bets,
/// and the catalog's longest label is `11.5 BB`). The counts below are what it
/// finds; they may shrink but must not grow. At 350 a bet next to the BTN
/// dealer button shows up here (32 lines) and BTN's stack once meets it (2).
/// Neither is reachable in authored data: the catalog-wide
/// `act0_bet_amounts_readable_v1_test` passes at 350 on the real deals.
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

  final ids = [
    for (final wd in Act0ShellStateV1.authoredCatalog.worlds)
      for (final l in wd.lessons)
        for (final t in l.taskList)
          if (t.runner.table.seats.length >= 5 && !t.runner.hideTable) t.taskId,
  ];
  const amounts = [
    ('0.5 BB', Act0SeatBetKindV1.bet),
    ('2.5 BB', Act0SeatBetKindV1.raise),
    ('11.5 BB', Act0SeatBetKindV1.allIn),
  ];
  final sizes = [
    ('393', const Size(393, 852), 1.0),
    ('430', const Size(430, 932), 1.0),
    ('375x1.3', const Size(375, 812), 1.3),
    ('350', const Size(350, 740), 1.0),
  ];

  double area(Rect a, Rect b) {
    final i = a.intersect(b);
    return i.width > 0 && i.height > 0 ? i.width * i.height : 0;
  }

  /// True when [a] is painted after [b]: they diverge under a common parent
  /// whose children paint in order.
  bool paintsAfter(Element a, Element b) {
    List<Element> chain(Element e) {
      final l = <Element>[e];
      e.visitAncestorElements((x) {
        l.add(x);
        return true;
      });
      return l.reversed.toList();
    }

    final ca = chain(a);
    final cb = chain(b);
    var i = 0;
    while (i < ca.length && i < cb.length && ca[i] == cb[i]) {
      i++;
    }
    if (i == 0 || i >= ca.length || i >= cb.length) return false;
    final kids = <Element>[];
    ca[i - 1].visitChildren(kids.add);
    return kids.indexOf(ca[i]) > kids.indexOf(cb[i]);
  }

  for (final (label, size, scale) in sizes) {
    testWidgets(
      'dense bets stay readable $label',
      (tester) async {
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
        var checkedCards = 0;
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
          for (final phase in [
            Act0LessonPhaseV1.drill,
            Act0LessonPhaseV1.review,
          ]) {
            final source = task.runner;
            var n = 0;
            final dense = source.table.seats.map((s) {
              if (s.isHero || s.isFolded || !s.isInHand || !s.isOccupied) {
                return s;
              }
              final a = amounts[(n++ + id.length) % amounts.length];
              return Act0SeatStateV1(
                seatId: s.seatId,
                seatLabel: s.seatLabel,
                displayName: s.displayName,
                isDealerButton: s.isDealerButton,
                isSmallBlind: s.isSmallBlind,
                isBigBlind: s.isBigBlind,
                isActive: s.isActive,
                isTarget: s.isTarget,
                hasActed: s.hasActed,
                isLastAggressor: s.isLastAggressor,
                stackLabel: s.stackLabel,
                holeCards: s.holeCards,
                cardsVisibleMode: s.cardsVisibleMode,
                currentBetLabel: a.$1,
                bet: Act0SeatBetStateV1(
                  kind: a.$2,
                  label: a.$1,
                  amountLabel: a.$1,
                ),
              );
            }).toList();
            final tbl = source.table.copyWith(
              autoPlayHistory: false,
              seats: dense,
            );
            await tester.pumpWidget(
              MaterialApp(
                locale: const Locale('en'),
                theme: ThemeData(fontFamily: 'Act0VisualSweep'),
                home: Scaffold(
                  body: SafeArea(
                    child: Act0LessonRunnerShellV1(
                      runner: source.copyWith(
                        table: tbl,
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
            if (thrown != null) out.add('$label $id threw $thrown');
            final view = Offset.zero & size;
            final chipEls = <String, Element>{};
            final chipRect = <String, Rect>{};
            for (final s in tbl.seats) {
              final c = find.byKey(
                Key('act0_shell_bet_chip_owner_${s.seatId}'),
              );
              if (c.evaluate().isEmpty) continue;
              chipEls[s.seatId] = c.evaluate().first;
              chipRect[s.seatId] = tester.getRect(c.first);
            }
            final plates = <String, Rect>{};
            final over = <String, (Rect, Element)>{};
            void add(String k, Finder f) {
              final e = f.evaluate();
              if (e.isEmpty) return;
              over[k] = (tester.getRect(f.first), e.first);
            }

            for (var i = 0; i < tbl.boardCards.length; i++) {
              add('board$i', find.byKey(Key('act0_shell_card_board_$i')));
            }
            for (final s in tbl.seats) {
              final id0 = find.byKey(
                Key('act0_shell_seat_identity_${s.seatId}'),
              );
              final nd = find.byKey(Key('act0_shell_seat_node_${s.seatId}'));
              if (nd.evaluate().isNotEmpty) {
                plates[s.seatId] = tester.getRect(nd.first);
              }
              add('plate:${s.seatId}', id0);
              add(
                'tags:${s.seatId}',
                find.byKey(Key('act0_shell_marker_cluster_${s.seatId}')),
              );
              if (chipRect.containsKey(s.seatId)) {
                add(
                  'chip:${s.seatId}',
                  find.byKey(Key('act0_shell_bet_chip_owner_${s.seatId}')),
                );
              }
            }
            add(
              'dealer',
              find.byKey(const Key('act0_shell_wave1_dealer_marker')),
            );
            chipRect.forEach((seatId, r) {
              checkedCards++;
              final amount = Rect.fromLTRB(
                r.left,
                r.top + r.height * 0.55,
                r.right,
                r.bottom,
              );
              var hidden = 0.0;
              final by = <String>[];
              over.forEach((on, v) {
                if (on == 'chip:$seatId') return;
                if (!paintsAfter(v.$2, chipEls[seatId]!)) return;
                final share =
                    area(amount, v.$1) / (amount.width * amount.height);
                if (share > 0) by.add(on);
                hidden += share;
              });
              if (hidden > 0.3) {
                out.add(
                  '$label $id $phase chip:$seatId amount ${(hidden * 100).round()}% hidden by ${by.join(',')} chip=$r ${by.map((b) => '$b=${over[b]!.$1}').join(' ')}',
                );
              }
              if (!view.contains(r.topLeft) || !view.contains(r.bottomRight)) {
                out.add('$label $id $phase chip:$seatId off screen');
              }
              // Whose bet is it: the owner's plate is the nearest one, or the
              // chip names its owner.
              double gap(Rect a, Rect b) {
                final dx = a.left > b.right
                    ? a.left - b.right
                    : b.left > a.right
                    ? b.left - a.right
                    : 0.0;
                final dy = a.top > b.bottom
                    ? a.top - b.bottom
                    : b.top > a.bottom
                    ? b.top - a.bottom
                    : 0.0;
                return Offset(dx, dy).distance;
              }

              final own = plates[seatId];
              if (own != null) {
                final named = find
                    .descendant(
                      of: find.byKey(Key('act0_shell_bet_chip_owner_$seatId')),
                      matching: find.byKey(
                        const Key('act0_shell_bet_chip_owner_label'),
                      ),
                    )
                    .evaluate()
                    .isNotEmpty;
                plates.forEach((other, pr) {
                  if (other == seatId) return;
                  // A chip stacked straight under (or over) its owner, its centre inside
                  // the owner's width, reads as theirs even if a neighbour's corner is as near.
                  final aligned =
                      r.center.dx >= own.left && r.center.dx <= own.right;
                  if (!named && !aligned && gap(r, pr) + 0.5 < gap(r, own)) {
                    out.add(
                      '$label $id $phase chip:$seatId reads as $other\'s and is not named chip=$r own=$own other=$pr',
                    );
                  }
                });
              }
            });
            for (final s in tbl.seats) {
              final label0 = (s.stackLabel ?? '').trim();
              if (label0.isEmpty || !s.isOccupied) continue;
              final node = find.byKey(Key('act0_shell_seat_node_${s.seatId}'));
              if (node.evaluate().isEmpty) continue;
              final text = find.descendant(
                of: node,
                matching: find.text(label0),
              );
              if (text.evaluate().isEmpty) continue;
              checkedCards++;
              final r = tester.getRect(text.first);
              over.forEach((on, v) {
                if (on == 'plate:${s.seatId}' || on == 'tags:${s.seatId}')
                  return;
                if (!paintsAfter(v.$2, text.evaluate().first) &&
                    !on.startsWith('board'))
                  return;
                if (area(r, v.$1) > 1)
                  out.add(
                    '$label $id $phase stack ${s.seatId} "$label0" under $on',
                  );
              });
            }
          }
        }
        expect(checkedCards, greaterThan(200));
        int count(bool Function(String) f) => out.where(f).length;
        final named = count((l) => l.contains('is not named'));
        final amount = count((l) => l.contains('% hidden by'));
        final stack = count((l) => l.contains(' stack '));
        final offScreen = count((l) => l.contains('off screen'));
        final threw = count((l) => l.contains(' threw '));
        final pin = _pinned[label]!;
        expect(threw, 0, reason: out.join('\n'));
        expect(offScreen, 0, reason: out.join('\n'));
        expect(
          named,
          lessThanOrEqualTo(pin.$1),
          reason: 'unnamed look-alike bets grew: $named\n${out.join('\n')}',
        );
        expect(
          amount,
          lessThanOrEqualTo(pin.$2),
          reason: 'hidden bet amounts grew: $amount\n${out.join('\n')}',
        );
        expect(
          stack,
          lessThanOrEqualTo(pin.$3),
          reason: 'hidden stacks grew: $stack\n${out.join('\n')}',
        );
      },
      timeout: const Timeout(Duration(minutes: 10)),
    );
  }
}

/// (unnamed look-alike bets, hidden amounts, hidden stacks) per size.
const _pinned = <String, (int, int, int)>{
  '393': (12, 0, 0),
  '430': (10, 0, 0),
  '375x1.3': (38, 0, 0),
  '350': (0, 32, 2),
};
