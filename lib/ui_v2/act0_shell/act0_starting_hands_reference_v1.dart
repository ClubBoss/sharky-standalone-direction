import 'package:flutter/material.dart';
import 'package:poker_analyzer/models/poker_street.dart';

import 'act0_shell_state_v1.dart';
import 'act0_starting_chart_v1.dart';
import 'skin/act0_skin_components_v1.dart';
import 'skin/act0_skin_tokens_v1.dart';

/// No task currently declares that its chart is safe before answering.
/// Fail closed until a source-owned exemption exists; never infer one from copy.
Act0ChartSeatV1? act0StartingHandsSeatForResultV1(Act0RunnerStateV1 runner) {
  final table = runner.table;
  if (runner.phase != Act0LessonPhaseV1.review ||
      (runner.selectedOptionId?.trim().isEmpty ?? true) ||
      runner.hideTable ||
      table.tableFormat != Act0TableFormatV1.sixMax ||
      table.playerCount != 6 ||
      table.seats.length != 6 ||
      table.streetLabel.trim().toLowerCase() != 'preflop' ||
      table.boardCards.isNotEmpty ||
      (table.handTimelinePrefix != null &&
          table.handTimelinePrefix!.street != PokerStreet.preflop)) {
    return null;
  }
  final heroes = table.seats.where((seat) => seat.isHero && seat.isOccupied);
  if (heroes.length != 1) return null;
  final hero = heroes.single;
  final seat = Act0ChartSeatV1.values
      .where((seat) => seat.name == hero.seatLabel.trim().toLowerCase())
      .firstOrNull;
  if (seat == null || !_chartBacksTheAnswerV1(runner, hero, seat)) return null;
  return seat;
}

/// The chart is offered only where it is the lesson's own evidence: the hero
/// holds two cards, is first to enter the pot, and the answer marked correct is
/// the chart's action for that hand from that seat. Tasks about reading the
/// table, pots or blinds, and re-raise spots, do not get a chart.
bool _chartBacksTheAnswerV1(
  Act0RunnerStateV1 runner,
  Act0SeatStateV1 hero,
  Act0ChartSeatV1 seat,
) {
  final cards = hero.holeCards;
  if (cards.length != 2) return false;
  String rank(String value) => value == '10' ? 'T' : value.toUpperCase();
  var high = rank(cards[0].rank);
  var low = rank(cards[1].rank);
  if (act0ChartRanksV1.indexOf(high) > act0ChartRanksV1.indexOf(low)) {
    (high, low) = (low, high);
  }
  final hand = high == low
      ? '$high$low'
      : '$high$low${cards[0].suit == cards[1].suit ? 's' : 'o'}';
  if (!act0ChartHandsV1.contains(hand)) return false;
  double bet(Act0SeatStateV1 s) =>
      double.tryParse(
        RegExp(r'\d+(\.\d+)?').firstMatch(s.currentBetLabel ?? '')?.group(0) ??
            '',
      ) ??
      0;
  for (final other in runner.table.seats.where((s) => !s.isHero)) {
    final limit = other.isBigBlind
        ? 1.0
        : other.isSmallBlind
        ? 0.5
        : 0.0;
    if (other.isLastAggressor || bet(other) > limit) return false;
  }
  final action = act0ChartActionV1(hand, seat, Act0ChartPrefixV1.unopened);
  final correct = runner.options
      .where((o) => o.isCorrect)
      .map((o) => o.label.toLowerCase())
      .toList();
  return switch (action) {
    Act0ChartActionV1.raise => correct.any(
      (l) =>
          (l.contains('raise') && !l.contains('reraise')) || l.contains('open'),
    ),
    Act0ChartActionV1.fold => correct.any((l) => l.contains('fold')),
    _ => false,
  };
}

Future<void> showAct0StartingHandsReferenceV1(
  BuildContext context, {
  Act0ChartSeatV1? taskSeat,
}) => showModalBottomSheet<void>(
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
  builder: (_) => Act0StartingHandsReferenceV1(taskSeat: taskSeat),
);

class Act0StartingHandsReferenceV1 extends StatefulWidget {
  const Act0StartingHandsReferenceV1({super.key, this.taskSeat});

  /// In Help the position is fixed to Hero; Learn allows browsing positions.
  final Act0ChartSeatV1? taskSeat;

  @override
  State<Act0StartingHandsReferenceV1> createState() =>
      _Act0StartingHandsReferenceV1State();
}

class _Act0StartingHandsReferenceV1State
    extends State<Act0StartingHandsReferenceV1> {
  late Act0ChartSeatV1 _seat = widget.taskSeat ?? Act0ChartSeatV1.utg;

  Act0ChartActionV1 _action(String hand) =>
      act0ChartActionV1(hand, _seat, Act0ChartPrefixV1.unopened);

  @override
  Widget build(BuildContext context) {
    final covered = _action('AA') != Act0ChartActionV1.notCovered;
    final ranks = act0ChartRanksV1;
    final seatLabel = _seat.name.toUpperCase();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(Act0SkinTokensV1.screenGutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Act0SkinSheetHeaderV1(
              title: 'Starting hands',
              subtitle: '6-max · $seatLabel · First in',
              trailing: IconButton(
                key: const Key('act0_starting_hands_close'),
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
                color: Act0SkinTokensV1.muted,
              ),
            ),
            if (widget.taskSeat == null)
              Wrap(
                spacing: Act0SkinTokensV1.gapSm,
                children: [
                  for (final seat in Act0ChartSeatV1.values)
                    Act0SkinChipV1(
                      key: Key('act0_starting_hands_seat_${seat.name}'),
                      label: seat.name.toUpperCase(),
                      selected: seat == _seat,
                      tone: seat == _seat
                          ? Act0SkinChipToneV1.brass
                          : Act0SkinChipToneV1.neutral,
                      onPressed: () => setState(() => _seat = seat),
                    ),
                ],
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  const Text(
                    'Sharky course chart: only when everyone before you folds. '
                    'Not a response to a raise, limp or short-stack situation.',
                    style: Act0SkinTokensV1.secondary,
                  ),
                  if (!covered)
                    Padding(
                      padding: const EdgeInsets.only(
                        top: Act0SkinTokensV1.gapMd,
                      ),
                      child: Text(
                        'The first-in chart does not cover this blind position.',
                        style: Act0SkinTokensV1.body.copyWith(
                          color: Act0SkinTokensV1.academyOnSurface,
                        ),
                      ),
                    )
                  else ...[
                    const SizedBox(height: Act0SkinTokensV1.gapSm),
                    Wrap(
                      spacing: Act0SkinTokensV1.gapMd,
                      runSpacing: Act0SkinTokensV1.gapXs,
                      children: [
                        for (final action in _presentActions())
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: _actionFill(action),
                                  borderRadius: BorderRadius.circular(
                                    Act0SkinTokensV1.gapXs,
                                  ),
                                  border: Border.all(
                                    color: _actionTextColor(action),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _actionLabel(action),
                                style: Act0SkinTokensV1.captionStyle.copyWith(
                                  color: Act0SkinTokensV1.academyMuted,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: Act0SkinTokensV1.gapXs),
                    Text(
                      's = suited · o = offsuit. Scroll sideways for all hands.',
                      style: Act0SkinTokensV1.secondary.copyWith(
                        color: Act0SkinTokensV1.academyMuted,
                      ),
                    ),
                    const SizedBox(height: Act0SkinTokensV1.gapSm),
                    Container(
                      padding: const EdgeInsets.all(Act0SkinTokensV1.gapXs),
                      decoration: BoxDecoration(
                        color: Act0SkinTokensV1.academyBackground,
                        borderRadius: BorderRadius.circular(
                          Act0SkinTokensV1.radiusControl,
                        ),
                        border: Border.all(color: Act0SkinTokensV1.academyLine),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Table(
                          defaultColumnWidth: const FixedColumnWidth(54),
                          children: [
                            for (var row = 0; row < ranks.length; row++)
                              TableRow(
                                children: [
                                  for (var col = 0; col < ranks.length; col++)
                                    _cell(act0StartingHandsCellV1(row, col)),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                    for (final action in _presentActions()) ...[
                      const SizedBox(height: Act0SkinTokensV1.gapMd),
                      Semantics(
                        header: true,
                        child: Text(
                          _actionLabel(action).toUpperCase(),
                          style: Act0SkinTokensV1.sectionLabel.copyWith(
                            color: _actionTextColor(action),
                          ),
                        ),
                      ),
                      const SizedBox(height: Act0SkinTokensV1.gapXs),
                      Text(
                        act0ChartHandsV1
                            .where((hand) => _action(hand) == action)
                            .join(', '),
                        key: Key('act0_starting_hands_${action.name}'),
                        style: Act0SkinTokensV1.secondary.copyWith(
                          color: Act0SkinTokensV1.academyOnSurface,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Act0ChartActionV1> _presentActions() => [
    for (final action in Act0ChartActionV1.values)
      if (act0ChartHandsV1.any((hand) => _action(hand) == action)) action,
  ];

  String _actionLabel(Act0ChartActionV1 action) => switch (action) {
    Act0ChartActionV1.raise => 'Raise',
    Act0ChartActionV1.call => 'Call',
    Act0ChartActionV1.fold => 'Fold',
    Act0ChartActionV1.priceDecision => 'Price decision',
    Act0ChartActionV1.notCovered => 'Not covered',
  };

  Color _actionTextColor(Act0ChartActionV1 action) => switch (action) {
    Act0ChartActionV1.raise => Act0SkinTokensV1.ok,
    Act0ChartActionV1.call => Act0SkinTokensV1.academyAccentSoft,
    Act0ChartActionV1.priceDecision => Act0SkinTokensV1.accent,
    Act0ChartActionV1.fold => Act0SkinTokensV1.academyMuted,
    Act0ChartActionV1.notCovered => Act0SkinTokensV1.caption,
  };

  Color _actionFill(Act0ChartActionV1 action) => switch (action) {
    Act0ChartActionV1.raise => Act0SkinTokensV1.ok.withValues(alpha: 0.16),
    Act0ChartActionV1.call => Act0SkinTokensV1.academyAccentSoft.withValues(
      alpha: 0.14,
    ),
    Act0ChartActionV1.priceDecision => Act0SkinTokensV1.accentSoft,
    Act0ChartActionV1.fold => Act0SkinTokensV1.academyRaised,
    Act0ChartActionV1.notCovered => Colors.transparent,
  };

  Widget _cell(String hand) {
    final action = _action(hand);
    final fg = _actionTextColor(action);
    return Semantics(
      label: '$hand, ${action.name}',
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.all(Act0SkinTokensV1.gapXs / 2),
        padding: const EdgeInsets.all(Act0SkinTokensV1.gapXs),
        decoration: BoxDecoration(
          color: _actionFill(action),
          borderRadius: BorderRadius.circular(Act0SkinTokensV1.gapXs),
          border: Border.all(
            color: action == Act0ChartActionV1.fold
                ? Act0SkinTokensV1.academyLine.withValues(alpha: 0.55)
                : fg.withValues(alpha: 0.45),
          ),
        ),
        child: Text(
          '$hand\n${action.name}',
          key: Key('act0_starting_hand_$hand'),
          textAlign: TextAlign.center,
          style: Act0SkinTokensV1.captionStyle.copyWith(
            color: fg,
            fontSize: 11,
            fontWeight: action == Act0ChartActionV1.raise
                ? FontWeight.w700
                : FontWeight.w500,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}
