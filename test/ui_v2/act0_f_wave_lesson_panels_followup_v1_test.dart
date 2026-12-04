import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_completed_decision_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';

/// Follow-up wave for lesson-panel readability at large text:
/// question -> hint -> explanation -> next question on a compact phone, and
/// long theory on 393/430 wide phones. Everything here is source-driven; no
/// task or lesson id gets special treatment.

Act0LessonTaskV1 _task(String worldId, String taskId) => Act0ShellStateV1.sample
    .worldById(worldId)
    .lessons
    .expand((lesson) => lesson.taskList)
    .firstWhere((task) => task.taskId == taskId);

Act0LessonCardV1 _lessonOf(String worldId, String taskId) => Act0ShellStateV1
    .sample
    .worldById(worldId)
    .lessons
    .firstWhere(
      (lesson) => lesson.taskList.any((task) => task.taskId == taskId),
    );

void _setView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _scaled(Size size, double scale, Widget child) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
    child: Scaffold(body: child),
  ),
);

/// Question host: mirrors the parent contract (assistance is reported through
/// `onChoiceAssistance`, handed back as `initialChoiceAssistance`, and a
/// correct review advances while a wrong one retries the same task).
class _QuestionHost extends StatefulWidget {
  const _QuestionHost({
    required this.size,
    required this.scale,
    required this.tasks,
    required this.recallStep,
    required this.events,
  });

  final Size size;
  final double scale;
  final List<Act0LessonTaskV1> tasks;
  final Act0TeachingStepV1 recallStep;
  final List<String> events;

  @override
  State<_QuestionHost> createState() => _QuestionHostState();
}

class _QuestionHostState extends State<_QuestionHost> {
  int _index = 0;
  int _attempt = 0;
  String? _selected;
  Act0DecisionAssistanceV1 _assist = Act0DecisionAssistanceV1.none;

  Act0LessonTaskV1 get _current => widget.tasks[_index];

  @override
  Widget build(BuildContext context) {
    final task = _current;
    final base = task.runner.copyWith(
      phase: Act0LessonPhaseV1.drill,
      teachingStepIndex: task.runner.teachingSteps.length,
    );
    final runner = _selected == null
        ? base
        : base.copyWith(
            phase: Act0LessonPhaseV1.review,
            selectedOptionId: _selected,
          );
    final lesson = _lessonOf('world_4', task.taskId);
    return _scaled(
      widget.size,
      widget.scale,
      Act0LessonRunnerShellV1(
        key: ValueKey('${task.taskId}|$_attempt'),
        runner: runner,
        worldNumber: 4,
        selectedWorldId: 'world_4',
        selectedLessonId: lesson.lessonId,
        selectedTaskId: task.taskId,
        selectedTaskTitle: task.title,
        selectedTaskFamily: task.resolvedTaskFamily,
        compositionFamily: task.resolvedCompositionFamily,
        tablePresentation: task.tablePresentation,
        theoryRecallStep: widget.recallStep,
        progressLabel: 'Step ${_index + 2} of 5',
        isAssistedDecision:
            _assist == Act0DecisionAssistanceV1.quickHint ||
            _assist == Act0DecisionAssistanceV1.theoryRecall,
        initialChoiceAssistance: _assist,
        onBack: () {},
        onContinueTheory: () {},
        onChoiceAssistance: (kind) => _assist = kind,
        onChooseOption: (option) => setState(() => _selected = option.id),
        onCompletedDecision: (decision) => widget.events.add(
          'decision correct=${decision.isCorrect} '
          'help=${decision.assistanceKind.name}',
        ),
        onContinueReview: () => setState(() {
          final chosen = _selected;
          final correct = task.runner.options
              .firstWhere((option) => option.id == chosen)
              .isCorrect;
          _selected = null;
          _attempt += 1;
          if (correct && _index < widget.tasks.length - 1) {
            _index += 1;
            _assist = Act0DecisionAssistanceV1.none;
          }
        }),
      ),
    );
  }
}

Finder _key(String key) => find.byKey(Key(key));

Finder _option(Act0RunnerOptionV1 option) =>
    find.byKey(Key('act0_shell_option_${option.id}'));

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> _tapRevealed(WidgetTester tester, Finder finder) async {
  await _reveal(tester, finder);
  expect(finder.hitTestable(), findsOneWidget, reason: '$finder hit-testable');
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void _expectReachable(
  WidgetTester tester,
  Finder finder,
  double viewportHeight, {
  String? reason,
}) {
  expect(finder, findsOneWidget, reason: 'exists: $reason');
  expect(finder.hitTestable(), findsOneWidget, reason: reason);
  final rect = tester.getRect(finder);
  expect(rect.top, greaterThanOrEqualTo(0), reason: reason);
  expect(rect.bottom, lessThanOrEqualTo(viewportHeight), reason: reason);
  expect(rect.height, greaterThanOrEqualTo(44.0), reason: reason);
}

FocusNode _focusInside(WidgetTester tester, Finder control) {
  final inner = find.descendant(
    of: control,
    matching: find.byWidgetPredicate((w) => w is Icon || w is Text),
  );
  final node = Focus.of(tester.element(inner.first));
  node.requestFocus();
  return node;
}

/// Theory host: one page per (task, teaching step), `Next`/`Previous` move the
/// page, and [redraw] forces an ordinary rebuild of the same page.
class _TheoryHost extends StatefulWidget {
  const _TheoryHost({
    required this.size,
    required this.scale,
    required this.pages,
    required this.redraw,
  });

  final Size size;
  final double scale;
  final List<(Act0LessonTaskV1, int)> pages;
  final ValueNotifier<int> redraw;

  @override
  State<_TheoryHost> createState() => _TheoryHostState();
}

class _TheoryHostState extends State<_TheoryHost> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final (task, step) = widget.pages[_page];
    final lesson = _lessonOf('world_1', widget.pages.first.$1.taskId);
    return ValueListenableBuilder<int>(
      valueListenable: widget.redraw,
      builder: (context, tick, _) => _scaled(
        widget.size,
        widget.scale,
        Act0LessonRunnerShellV1(
          runner: task.runner.copyWith(
            phase: step < task.runner.teachingSteps.length
                ? task.entryPhase
                : Act0LessonPhaseV1.drill,
            teachingStepIndex: step,
          ),
          worldNumber: 1,
          selectedWorldId: 'world_1',
          selectedLessonId: lesson.lessonId,
          selectedTaskId: task.taskId,
          selectedTaskTitle: task.title,
          selectedTaskFamily: task.resolvedTaskFamily,
          compositionFamily: task.resolvedCompositionFamily,
          tablePresentation: task.tablePresentation,
          onBack: () {},
          onPreviousTheory: () => setState(() => _page = _page - 1),
          onContinueTheory: () => setState(() => _page = _page + 1),
          onContinueReview: () {},
          onChooseOption: (_) {},
        ),
      ),
    );
  }
}

ScrollPosition _supportScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: _key('act0_learning_scene_v3_theory_support_scroll'),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

String _supportText(WidgetTester tester) =>
    tester.widget<Text>(_key('act0_learning_scene_v3_support')).data!;

void main() {
  const compact = Size(375, 667);
  const scale = 1.3;

  late Act0LessonTaskV1 valueTask;
  late Act0LessonTaskV1 bluffTask;
  late Act0TeachingStepV1 recallStep;

  setUpAll(() {
    valueTask = _task('world_4', 'w4_value_purpose');
    bluffTask = _task('world_4', 'w4_bluff_purpose');
    recallStep = _task(
      'world_4',
      'w4_purpose_intro',
    ).runner.teachingSteps.first;
  });

  Future<List<String>> pumpHost(
    WidgetTester tester, {
    required List<Act0LessonTaskV1> tasks,
  }) async {
    _setView(tester, compact);
    final events = <String>[];
    await tester.pumpWidget(
      _QuestionHost(
        size: compact,
        scale: scale,
        tasks: tasks,
        recallStep: recallStep,
        events: events,
      ),
    );
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    return events;
  }

  testWidgets(
    'PART1 375 @1.3x: opening the hint swaps the trigger for the card, keeps '
    'the card and Back reachable, and Back restores the choices',
    (tester) async {
      await pumpHost(tester, tasks: [valueTask]);

      final trigger = _key('act0_shell_theory_recall_cta');
      await _reveal(tester, trigger);
      expect(tester.getSize(trigger).height, greaterThanOrEqualTo(44.0));
      for (final option in valueTask.runner.options) {
        expect(_option(option), findsOneWidget, reason: option.label);
      }

      await tester.tap(trigger);
      await tester.pumpAndSettle();

      final sheet = _key('act0_shell_theory_recall_sheet');
      expect(sheet, findsOneWidget);
      expect(
        trigger,
        findsNothing,
        reason: 'The inert duplicate trigger must not sit above the card.',
      );
      expect(_key('act0_shell_hint_title'), findsOneWidget);
      expect(_key('act0_shell_hint_body'), findsOneWidget);
      _expectReachable(
        tester,
        _key('act0_shell_theory_recall_close_cta'),
        compact.height,
        reason: 'Back to choices after opening the hint',
      );

      final fullIdea = _key('act0_shell_review_full_idea_cta');
      if (fullIdea.evaluate().isNotEmpty) {
        await _tapRevealed(tester, fullIdea);
        expect(sheet, findsOneWidget);
        await _reveal(tester, _key('act0_shell_theory_recall_close_cta'));
        expect(
          _key('act0_shell_theory_recall_close_cta').hitTestable(),
          findsOneWidget,
          reason: 'Back stays reachable after the full idea opens',
        );
      }

      await _tapRevealed(tester, _key('act0_shell_theory_recall_close_cta'));
      expect(sheet, findsNothing);
      expect(trigger, findsOneWidget);
      for (final option in valueTask.runner.options) {
        expect(_option(option), findsOneWidget, reason: option.label);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PART1 375 @1.3x: second graded question exposes choices and a hint that '
    'opens, closes, and only then grades as help',
    (tester) async {
      final events = await pumpHost(tester, tasks: [valueTask, bluffTask]);

      // Question 1: wrong -> explanation -> retry -> correct -> continue.
      final wrong = valueTask.runner.options.firstWhere((o) => !o.isCorrect);
      final right = valueTask.runner.options.firstWhere((o) => o.isCorrect);
      await _tapRevealed(tester, _option(wrong));
      final proceed = _key('act0_shell_feedback_continue_cta');
      _expectReachable(
        tester,
        proceed,
        compact.height,
        reason: 'primary CTA after a wrong answer',
      );
      final more = _key('act0_shell_feedback_full_explanation');
      if (more.evaluate().isNotEmpty) {
        expect(tester.getSize(more).height, greaterThanOrEqualTo(44.0));
        await _tapRevealed(tester, more);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
      }
      await tester.tap(proceed);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      await _tapRevealed(tester, _option(right));
      await _tapRevealed(tester, proceed);
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();

      // Question 2 is the graded one.
      expect(find.text('Step 3 of 5'), findsOneWidget);
      final correct = bluffTask.runner.options.firstWhere((o) => o.isCorrect);
      for (final option in bluffTask.runner.options) {
        await _reveal(tester, _option(option));
        expect(_option(option).hitTestable(), findsOneWidget);
      }
      final trigger = _key('act0_shell_theory_recall_cta');
      await _reveal(tester, trigger);
      expect(trigger.hitTestable(), findsOneWidget);
      expect(tester.getSize(trigger).height, greaterThanOrEqualTo(44.0));

      // No help claimed before the hint is actually opened.
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      expect(_key('act0_shell_theory_recall_sheet'), findsOneWidget);
      _expectReachable(
        tester,
        _key('act0_shell_theory_recall_close_cta'),
        compact.height,
        reason: 'Back to choices on the second question',
      );
      await tester.tap(_key('act0_shell_theory_recall_close_cta'));
      await tester.pumpAndSettle();

      await _tapRevealed(tester, _option(correct));
      expect(find.text('CORRECT WITH HELP'), findsOneWidget);
      expect(find.text('CORRECT READ'), findsNothing);
      _expectReachable(
        tester,
        _key('act0_shell_feedback_continue_cta'),
        compact.height,
        reason: 'primary CTA after an assisted win',
      );
      expect(
        events.last,
        'decision correct=true help=quickHint',
        reason: 'The recorded assistance must match the opened hint.',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PART1 375 @1.3x: closing the hint drops focus inside the hint panel '
    'without stealing focus from elements outside the panel',
    (tester) async {
      _setView(tester, compact);
      final externalFocus = FocusNode(debugLabel: 'external_host_control');
      addTearDown(externalFocus.dispose);
      final events = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: compact,
              textScaler: TextScaler.linear(scale),
            ),
            child: Scaffold(
              body: Column(
                children: [
                  SizedBox(
                    height: 1,
                    child: Focus(
                      focusNode: externalFocus,
                      child: const SizedBox.shrink(),
                    ),
                  ),
                  Expanded(
                    child: Act0LessonRunnerShellV1(
                      runner: valueTask.runner.copyWith(
                        phase: Act0LessonPhaseV1.drill,
                        teachingStepIndex:
                            valueTask.runner.teachingSteps.length,
                      ),
                      worldNumber: 4,
                      selectedWorldId: 'world_4',
                      selectedLessonId: _lessonOf(
                        'world_4',
                        valueTask.taskId,
                      ).lessonId,
                      selectedTaskId: valueTask.taskId,
                      selectedTaskTitle: valueTask.title,
                      selectedTaskFamily: valueTask.resolvedTaskFamily,
                      compositionFamily: valueTask.resolvedCompositionFamily,
                      tablePresentation: valueTask.tablePresentation,
                      theoryRecallStep: recallStep,
                      progressLabel: 'Step 2 of 5',
                      onBack: () {},
                      onContinueTheory: () {},
                      onContinueReview: () {},
                      onChooseOption: (_) {},
                      onCompletedDecision: (d) =>
                          events.add(d.assistanceKind.name),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();

      // Case 1: focus inside the hint panel is dropped when closing the hint.
      final trigger = _key('act0_shell_theory_recall_cta');
      await _tapRevealed(tester, trigger);
      final closeBtn = _key('act0_shell_theory_recall_close_cta');
      expect(closeBtn, findsOneWidget);
      final insideFocus = _focusInside(tester, closeBtn);
      await tester.pump();
      expect(insideFocus.hasPrimaryFocus, isTrue);

      await _tapRevealed(tester, closeBtn);
      expect(_key('act0_shell_theory_recall_sheet'), findsNothing);
      expect(insideFocus.hasPrimaryFocus, isFalse);

      // Case 2: focus outside the hint panel is preserved when closing the hint.
      await _tapRevealed(tester, trigger);
      expect(_key('act0_shell_theory_recall_sheet'), findsOneWidget);
      externalFocus.requestFocus();
      await tester.pump();
      expect(externalFocus.hasPrimaryFocus, isTrue);

      // Invoke close directly (simulating programmatic or non-focus-stealing
      // dismissal while an external control holds focus).
      final closeWidget = tester.widget<TextButton>(closeBtn);
      closeWidget.onPressed!.call();
      await tester.pumpAndSettle();
      expect(_key('act0_shell_theory_recall_sheet'), findsNothing);
      expect(
        externalFocus.hasPrimaryFocus,
        isTrue,
        reason: 'Closing the hint must not unfocus controls outside its panel.',
      );
      expect(tester.takeException(), isNull);
    },
  );

  // ---------------------------------------------------------------------------
  // PART 2: long theory on 393 / 430 at 1.3x
  // ---------------------------------------------------------------------------
  for (final size in const [Size(393, 852), Size(430, 932)]) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    Future<ValueNotifier<int>> pumpTheory(
      WidgetTester tester,
      List<(Act0LessonTaskV1, int)> pages,
    ) async {
      _setView(tester, size);
      final redraw = ValueNotifier<int>(0);
      addTearDown(redraw.dispose);
      await tester.pumpWidget(
        _TheoryHost(size: size, scale: 1.3, pages: pages, redraw: redraw),
      );
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      return redraw;
    }

    testWidgets(
      'PART2 $label @1.3x: Hand rankings 1 long theory is fully readable, '
      'survives a redraw, and Next opens the next page at the top',
      (tester) async {
        final theory = _task('world_1', 'hand_rankings_theory');
        final next = _task('world_1', 'hand_rankings_pair_drill');
        final redraw = await pumpTheory(tester, [
          (theory, 0),
          (next, next.runner.teachingSteps.length),
        ]);

        final body = theory.runner.teachingSteps.first.body;
        expect(_supportText(tester), body, reason: 'full authored text');
        expect(
          find.text(theory.runner.teachingSteps.first.title),
          findsOneWidget,
        );
        final position = _supportScroll(tester);
        expect(position.pixels, 0.0);
        expect(
          position.maxScrollExtent,
          greaterThan(0),
          reason: 'A 264-char page at 1.3x must scroll rather than clip.',
        );
        _expectReachable(
          tester,
          _key('act0_shell_continue_cta'),
          size.height,
          reason: 'Next on the long theory page',
        );

        // Read to the very end by dragging the text itself.
        final scroll = _key('act0_learning_scene_v3_theory_support_scroll');
        for (
          var i = 0;
          i < 6 && position.pixels < position.maxScrollExtent;
          i++
        ) {
          await tester.drag(scroll, const Offset(0, -40));
          await tester.pumpAndSettle();
        }
        expect(position.pixels, position.maxScrollExtent);

        // An ordinary rebuild of the same page keeps the reading position.
        final read = position.pixels;
        redraw.value += 1;
        await tester.pumpAndSettle();
        expect(_supportScroll(tester).pixels, closeTo(read, 0.01));
        expect(_supportText(tester), body);

        // Next opens the following page from the top.
        await tester.tap(_key('act0_shell_continue_cta'));
        await tester.pump(const Duration(seconds: 8));
        await tester.pumpAndSettle();
        expect(
          find.text(theory.runner.teachingSteps.first.title),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'PART2 $label @1.3x: Seats and blinds paging keeps reading on redraw '
      'and always opens a page at the top',
      (tester) async {
        final task = _task('world_1', 'positions_theory');
        final redraw = await pumpTheory(tester, [(task, 0), (task, 1)]);
        final first = task.runner.teachingSteps[0];
        final second = task.runner.teachingSteps[1];

        expect(find.text(first.title), findsOneWidget);
        expect(_supportScroll(tester).pixels, 0.0);
        _expectReachable(tester, _key('act0_shell_continue_cta'), size.height);
        await tester.tap(_key('act0_shell_continue_cta'));
        await tester.pump(const Duration(seconds: 8));
        await tester.pumpAndSettle();

        // Page 2: nothing clipped away, Back/Next both comfortable targets.
        expect(find.text(second.title), findsOneWidget);
        expect(_supportText(tester), second.body);
        _expectReachable(tester, _key('act0_shell_previous_cta'), size.height);
        expect(
          tester.getSize(_key('act0_shell_previous_cta')).width,
          greaterThanOrEqualTo(44.0),
        );
        _expectReachable(tester, _key('act0_shell_continue_cta'), size.height);
        final position = _supportScroll(tester);
        expect(position.pixels, 0.0);
        if (position.maxScrollExtent > 0) {
          position.jumpTo(position.maxScrollExtent);
          await tester.pumpAndSettle();
          final read = _supportScroll(tester).pixels;
          redraw.value += 1;
          await tester.pumpAndSettle();
          expect(_supportScroll(tester).pixels, closeTo(read, 0.01));
        }

        // Back then Next again: the page starts at the top, not mid-text.
        await tester.tap(_key('act0_shell_previous_cta'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 8));
        await tester.pumpAndSettle();
        expect(find.text(first.title), findsOneWidget);
        await tester.tap(_key('act0_shell_continue_cta'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 8));
        await tester.pumpAndSettle();
        expect(find.text(second.title), findsOneWidget);
        expect(_supportScroll(tester).pixels, 0.0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'PART2 $label @1.3x: a new task opens at the top even when the runner '
      'interaction identity is unchanged',
      (tester) async {
        final theory = _task('world_1', 'hand_rankings_theory');
        final sibling = Act0LessonTaskV1(
          taskId: 'zz_same_runner_sibling',
          title: 'Sibling',
          phase: theory.phase,
          runner: theory.runner,
          rewardXp: theory.rewardXp,
          stepKind: theory.stepKind,
        );
        _setView(tester, size);
        // Same runner, different task identity.
        final pages = [(theory, 0), (sibling, 0)];
        final redraw = ValueNotifier<int>(0);
        addTearDown(redraw.dispose);
        await tester.pumpWidget(
          _TheoryHost(size: size, scale: 1.3, pages: pages, redraw: redraw),
        );
        await tester.pump(const Duration(seconds: 8));
        await tester.pumpAndSettle();
        final position = _supportScroll(tester);
        position.jumpTo(position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(_supportScroll(tester).pixels, greaterThan(0));
        await tester.tap(_key('act0_shell_continue_cta'));
        await tester.pump(const Duration(seconds: 8));
        await tester.pumpAndSettle();
        expect(_supportScroll(tester).pixels, 0.0);
      },
    );
  }
}
