import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/academy_leaves/act0_academy_leaf_style_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/skin/act0_skin_components_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/skin/act0_skin_tokens_v1.dart';

/// Wave F Packet 3 regression guard for ART-04 (shared UI typography, spacing,
/// states, icons), START-01.SPLASH-HANDOFF (storyboard <-> Flutter dark ink
/// parity), and SYS-05 (safe areas, 1.3x large text, Reduce Motion).

void _setView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  test(
    'START-01.SPLASH-HANDOFF: iOS LaunchScreen background matches Flutter ink',
    () {
      final storyboard = File(
        'ios/Runner/Base.lproj/LaunchScreen.storyboard',
      ).readAsStringSync();
      // LaunchScreen sRGB (0.007843, 0.054902, 0.074510) == #020E13.
      expect(storyboard, contains('red="0.007843"'));
      expect(storyboard, contains('green="0.054902"'));
      expect(storyboard, contains('blue="0.074510"'));
      expect(Act0SkinTokensV1.academyBackground, const Color(0xFF020E13));
      expect(Act0AcademyLeafPaletteV1.ink, const Color(0xFF020E13));
    },
  );

  testWidgets(
    'ART-04 & SYS-05 375x667 @1.3x: shared skin components keep >=44pt touch '
    'targets, clear enabled/disabled states, and zero overflow under safe area',
    (tester) async {
      const size = Size(375, 667);
      _setView(tester, size);
      var primaryTapped = false;
      var chipTapped = false;
      var rowTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(1.3),
              padding: EdgeInsets.only(top: 59, bottom: 34),
            ),
            child: Act0SkinDarkAreaV1(
              child: Scaffold(
                body: SafeArea(
                  child: ListView(
                    padding: const EdgeInsets.all(Act0SkinTokensV1.gapLg),
                    children: [
                      Act0SkinScreenHeaderV1(
                        backKey: const Key('art04_back'),
                        title: 'Shared UI check',
                        onBack: () {},
                      ),
                      const SizedBox(height: Act0SkinTokensV1.gapMd),
                      Act0SkinPrimaryButtonV1(
                        controlKey: const Key('art04_primary_enabled'),
                        label: 'Continue learning',
                        onPressed: () => primaryTapped = true,
                      ),
                      const SizedBox(height: Act0SkinTokensV1.gapSm),
                      const Act0SkinPrimaryButtonV1(
                        controlKey: Key('art04_primary_disabled'),
                        label: 'Unavailable action',
                        onPressed: null,
                      ),
                      const SizedBox(height: Act0SkinTokensV1.gapMd),
                      Wrap(
                        spacing: Act0SkinTokensV1.gapSm,
                        runSpacing: Act0SkinTokensV1.gapXs,
                        children: [
                          Act0SkinChipV1(
                            label: 'Selected filter',
                            selected: true,
                            onPressed: () => chipTapped = true,
                          ),
                          Act0SkinChipV1(
                            label: 'Default filter',
                            selected: false,
                            onPressed: () {},
                          ),
                        ],
                      ),
                      const SizedBox(height: Act0SkinTokensV1.gapMd),
                      Act0SkinListRowV1(
                        controlKey: const Key('art04_list_row'),
                        title: 'Attempt archive',
                        subtitle: 'Review saved decisions',
                        icon: Icons.history_rounded,
                        dark: true,
                        onTap: () => rowTapped = true,
                      ),
                      const SizedBox(height: Act0SkinTokensV1.gapMd),
                      const Act0SkinBannerV1(
                        message:
                            'Offline-first: all lessons work without network.',
                      ),
                      const SizedBox(height: Act0SkinTokensV1.gapMd),
                      const Act0SkinEmptyStateV1(
                        title: 'Nothing here yet',
                        description: 'Your saved items will appear here.',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // SafeArea keeps header strictly below the 59pt top inset.
      final backRect = tester.getRect(find.byKey(const Key('art04_back')));
      expect(backRect.top, greaterThanOrEqualTo(59.0));
      expect(backRect.height, greaterThanOrEqualTo(44.0));

      final enabledBtn = find.byKey(const Key('art04_primary_enabled'));
      final disabledBtn = find.byKey(const Key('art04_primary_disabled'));
      final listRow = find.byKey(const Key('art04_list_row'));
      expect(tester.getSize(enabledBtn).height, greaterThanOrEqualTo(44.0));
      expect(tester.getSize(disabledBtn).height, greaterThanOrEqualTo(44.0));
      expect(tester.getSize(listRow).height, greaterThanOrEqualTo(44.0));

      await tester.tap(enabledBtn);
      await tester.tap(find.text('Selected filter'));
      await tester.ensureVisible(listRow);
      await tester.tap(listRow);
      await tester.pumpAndSettle();
      expect(primaryTapped, isTrue);
      expect(chipTapped, isTrue);
      expect(rowTapped, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SYS-05 Reduce Motion: motionDuration collapses to Duration.zero and '
    'indeterminate progress freezes',
    (tester) async {
      late Duration reduced;
      late Duration normal;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Builder(
              builder: (context) {
                reduced = Act0SkinTokensV1.durationFor(
                  context,
                  Act0SkinTokensV1.motion,
                );
                return const Scaffold(body: Act0SkinProgressRingV1());
              },
            ),
          ),
        ),
      );
      expect(reduced, Duration.zero);
      final ring = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(ring.value, 0.0);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: false),
            child: Builder(
              builder: (context) {
                normal = Act0SkinTokensV1.durationFor(
                  context,
                  Act0SkinTokensV1.motion,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(normal, Act0SkinTokensV1.motion);
    },
  );
}
