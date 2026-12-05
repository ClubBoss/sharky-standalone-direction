import 'package:flutter/material.dart';

import 'act0_poker_reference_tools_v1.dart';
import 'act0_task_help_policy_v1.dart';
import 'act0_starting_chart_v1.dart';
import 'act0_starting_hands_reference_v1.dart';
import 'skin/act0_skin_components_v1.dart';
import 'skin/act0_skin_tokens_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_glossary_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';

/// Only current learner-visible copy; never future teaching, hidden hints,
/// graded choices or feedback. Option definitions can themselves be answers.
String act0GlossaryTaskTextV1(Act0RunnerStateV1 runner, {String? question}) => [
  runner.caption,
  question ?? runner.question,
  if (runner.activeTeachingStep case final step?) '${step.title} ${step.body}',
].join(' ');

/// The same rule runs in every runner composition and task family.
Set<Act0TaskHelpToolV1> act0TaskHelpToolsForRunnerV1(
  Act0RunnerStateV1 runner, {
  String? question,
}) => act0TaskHelpToolsV1(
  question: question ?? runner.question,
  context: act0GlossaryTaskTextV1(runner, question: question),
  hasExposedOpponentCards: runner.table.seats.any(
    (seat) =>
        !seat.isHero &&
        seat.holeCards.isNotEmpty &&
        seat.cardsVisibleMode == Act0CardsVisibleModeV1.faceUp,
  ),
  canDraw:
      runner.table.boardCards.length == 3 ||
      runner.table.boardCards.length == 4,
);

/// Glossary terms used in [taskText], in dictionary order.
List<Act0GlossaryTermV1> act0GlossaryTermsInV1(String taskText) => [
  for (final t in act0GlossaryTermsV1)
    if (t.usedIn(taskText)) t,
];

Future<void> showAct0GlossarySheetV1(
  BuildContext context, {
  required String taskText,
  required Set<Act0TaskHelpToolV1> tools,
  Future<bool> Function()? onNumericHelp,
  bool allowGlossary = true,
  bool initialFromFlop = true,
  bool allowHandRanks = false,
  Act0ChartSeatV1? startingHandsSeat,
  List<String> assessmentOptions = const [],
}) {
  return showModalBottomSheet<void>(
    context: context,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Act0SkinTokensV1.academyRaised,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(Act0SkinTokensV1.radiusSheet),
      ),
      side: BorderSide(color: Act0SkinTokensV1.academyLine),
    ),
    builder: (_) => Act0GlossarySheetV1(
      taskText: taskText,
      tools: tools,
      onNumericHelp: onNumericHelp,
      allowGlossary: allowGlossary,
      initialFromFlop: initialFromFlop,
      allowHandRanks: allowHandRanks,
      startingHandsSeat: startingHandsSeat,
      assessmentOptions: assessmentOptions,
    ),
  );
}

class Act0GlossarySheetV1 extends StatelessWidget {
  const Act0GlossarySheetV1({
    super.key,
    required this.taskText,
    required this.tools,
    this.onNumericHelp,
    this.allowGlossary = true,
    this.initialFromFlop = true,
    this.allowHandRanks = false,
    this.startingHandsSeat,
    this.assessmentOptions = const [],
  });

  final String taskText;
  final Set<Act0TaskHelpToolV1> tools;
  final Future<bool> Function()? onNumericHelp;
  final bool allowGlossary;
  final bool initialFromFlop;
  final bool allowHandRanks;
  final Act0ChartSeatV1? startingHandsSeat;
  final List<String> assessmentOptions;

  @override
  Widget build(BuildContext context) {
    final inTask = allowGlossary
        ? act0GlossaryTermsInV1(taskText).where((term) {
            // Do not define any offered answer, regardless of its grade.
            return !assessmentOptions.any(
              (option) =>
                  term.usedIn(option) ||
                  (option.trim().length > 4 &&
                      term.definition.toLowerCase().contains(
                        option.trim().toLowerCase(),
                      )),
            );
          }).toList()
        : <Act0GlossaryTermV1>[];
    final showRanks =
        allowHandRanks &&
        RegExp(
          r'\bhand (?:ranks?|hierarchy|strength)\b|\bwhich hand (?:wins|is stronger)\b|\b(?:royal flush|straight flush|four of a kind|full house|two pair|high card)\b',
          caseSensitive: false,
        ).hasMatch(taskText);
    String slug(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    Widget entry(String title, String body, String key) => Padding(
      key: Key(key),
      padding: const EdgeInsets.symmetric(vertical: Act0SkinTokensV1.gapSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Act0SkinTokensV1.headline.copyWith(
              color: Act0SkinTokensV1.academyOnSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            body,
            style: Act0SkinTokensV1.secondary.copyWith(
              color: Act0SkinTokensV1.academyMuted,
            ),
          ),
        ],
      ),
    );
    // Term-only help sizes to its content (scrolling past the cap); only
    // interactive references (tools, ranks, chart) get the tall draggable sheet.
    final isLongReference =
        tools.isNotEmpty || showRanks || startingHandsSeat != null;
    final sheetHeader = Act0SkinSheetHeaderV1(
      title: 'Help',
      trailing: IconButton(
        key: const Key('act0_glossary_close'),
        tooltip: 'Close',
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.close_rounded),
        color: Act0SkinTokensV1.academyMuted,
      ),
    );
    if (!isLongReference) {
      final maxCompactHeight =
          MediaQuery.sizeOf(context).height * (inTask.length > 2 ? 0.68 : 0.45);
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxCompactHeight),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Act0SkinTokensV1.screenGutter,
                Act0SkinTokensV1.gapMd,
                Act0SkinTokensV1.screenGutter,
                Act0SkinTokensV1.gapLg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  sheetHeader,
                  const SizedBox(height: Act0SkinTokensV1.gapXs),
                  Flexible(
                    child: SingleChildScrollView(
                      key: const Key('act0_glossary_sheet'),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Act0SkinSharkyExpressionV1(
                              moment: Act0SkinSharkyMomentV1.hint,
                              useApprovedReaction: true,
                              size: Act0SkinSharkyExpressionV1.coachSizeOf(
                                context,
                                compactSize: 48,
                              ),
                            ),
                          ),
                          const SizedBox(width: Act0SkinTokensV1.gapMd),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (inTask.isNotEmpty) ...[
                                  Text(
                                    'IN THIS TASK',
                                    key: const Key('act0_glossary_in_task'),
                                    style: Act0SkinTokensV1.sectionLabel
                                        .copyWith(
                                          color: Act0SkinTokensV1
                                              .academyAccentSoft,
                                        ),
                                  ),
                                  for (final term in inTask)
                                    entry(
                                      term.name,
                                      term.definition,
                                      'act0_glossary_term_${slug(term.name)}',
                                    ),
                                ] else
                                  Text(
                                    'Use the question and visible facts to make your decision.',
                                    style: Act0SkinTokensV1.secondary.copyWith(
                                      color: Act0SkinTokensV1.academyMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.68,
        maxChildSize: 0.92,
        builder: (context, controller) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(Act0SkinTokensV1.screenGutter),
            child: Column(
              children: [
                sheetHeader,
                Expanded(
                  child: ListView(
                    key: const Key('act0_glossary_sheet'),
                    controller: controller,
                    children: [
                      if (startingHandsSeat != null)
                        Act0SkinListRowV1(
                          title: 'Starting hands',
                          controlKey: const Key('act0_help_starting_hands'),
                          dark: true,
                          onTap: () => showAct0StartingHandsReferenceV1(
                            context,
                            taskSeat: startingHandsSeat,
                          ),
                        ),
                      if (tools.isNotEmpty)
                        Act0PokerReferenceToolsV1(
                          tools: tools,
                          onOpen: onNumericHelp,
                          initialFromFlop: initialFromFlop,
                        ),
                      if (inTask.isNotEmpty) ...[
                        Text(
                          'IN THIS TASK',
                          key: const Key('act0_glossary_in_task'),
                          style: Act0SkinTokensV1.sectionLabel.copyWith(
                            color: Act0SkinTokensV1.academyAccentSoft,
                          ),
                        ),
                        for (final term in inTask)
                          entry(
                            term.name,
                            term.definition,
                            'act0_glossary_term_${slug(term.name)}',
                          ),
                      ],
                      if (showRanks) ...[
                        Text(
                          'HAND RANKS, BEST FIRST',
                          key: const Key('act0_glossary_hand_ranks'),
                          style: Act0SkinTokensV1.sectionLabel.copyWith(
                            color: Act0SkinTokensV1.academyAccentSoft,
                          ),
                        ),
                        for (final (i, rank) in act0HandRanksV1.indexed)
                          entry(
                            '${i + 1}. ${rank.name}',
                            '${rank.example}. ${rank.definition}',
                            'act0_glossary_rank_${slug(rank.name)}',
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
