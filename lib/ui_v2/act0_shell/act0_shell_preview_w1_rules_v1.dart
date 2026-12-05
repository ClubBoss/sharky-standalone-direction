part of 'act0_shell_preview_screen_v1.dart';

extension _PreviewW1RulesV1 on _Act0ShellPreviewScreenV1State {
  bool get _canTakeW1RulesCheckV1 => !_progressWorlds(
    _catalogStateV1,
  ).any((world) => world.worldId == 'world_2' && world.isSelectable);

  void _beginW1RulesCheckV1() {
    if (_w1RulesAnswersV1 != null || !_canTakeW1RulesCheckV1) return;
    _setStateV1(() {
      _rulesOriginTabV1 = _showW1StartV1 ? null : _tab;
      _showW1StartV1 = false;
      _showPlayHub = true;
      _w1RulesAnswersV1 = <int>[];
      _w1RulesResultV1 = null;
    });
    _recordBetaActivityV1(Act0BetaMetricsStoreV1.recordRulesCheckStarted);
    _recordW1RulesEventV1('w1_rules_check_started', 1);
  }

  void _closeW1RulesCheckV1() {
    final origin = _rulesOriginTabV1;
    final answers = _w1RulesAnswersV1;
    if (origin == null && answers != null) {
      // Leaving the initial check starts the normal W1 lesson with no award.
      // Settings/Learn retakes instead return to their originating tab.
      _openRulesStartLessonV1('world_1');
      return;
    }
    if (answers != null) {
      _recordW1RulesEventV1('w1_rules_check_abandoned', answers.length + 1);
    }
    _setStateV1(() {
      _w1RulesAnswersV1 = null;
      _w1RulesResultV1 = null;
      _rulesOriginTabV1 = null;
      _showW1StartV1 = origin == null;
      _tab = origin ?? Act0ShellTabV1.home;
      _showPlayHub = true;
    });
  }

  void _answerW1RulesCheckV1(int index, int answer) {
    final answers = _w1RulesAnswersV1;
    if (answers == null || answers.length != index) return;
    unawaited(UiHapticsV1.fire(UiHapticEventV1.answer));
    _setStateV1(() {
      answers.add(answer);
      if (answers.length != act0W1RulesQuestionsV1.length) return;
      final result = Act0W1RulesResultV1(answers);
      _w1RulesAnswersV1 = null;
      _w1RulesResultV1 = result;
      _w1StartChosenV1 = true;
      if (result.score > _w1RulesBestScoreV1) {
        _earnedXp +=
            result.xp -
            _w1RulesBestScoreV1 * Act0W1RulesResultV1.xpPerCorrectAnswer;
        _w1RulesBestScoreV1 = result.score;
      }
      final missed = result.passed
          ? const <Act0W1RulesQuestionV1>[]
          : result.missedQuestions.toList();
      _w1RulesFocusTaskIdsV1 = missed
          .map((question) => question.taskId)
          .toSet();
      _durableRetentionHistoryV1 = _durableRetentionHistoryV1
          .reconcileW1CheckMisses(missed, widget.clock.nowUtc());
      _selectRulesStartWorldV1(result.passed ? 'world_2' : 'world_1');
      _persistProgress();
      _recordW1RulesEventV1(
        result.passed ? 'w1_rules_check_passed' : 'w1_rules_check_failed',
        act0W1RulesQuestionsV1.length,
        score: result.score,
      );
    });
  }

  void _recordW1RulesEventV1(String name, int question, {int? score}) {
    _recordTelemetryEventV1(name, <String, Object?>{
      'schemaVersion': 1,
      'question': question,
      if (score != null) 'score': score,
    });
  }

  void _selectRulesStartWorldV1(String worldId) {
    final world = _worldById(_progressWorlds(_catalogStateV1), worldId);
    final lesson = _firstPlayableLesson(world);
    _selectedWorldId = world.worldId;
    _selectedLessonId = lesson.lessonId;
    _selectedTaskId = _firstIncompleteTask(lesson).taskId;
  }

  void _openRulesStartLessonV1(String worldId) {
    final answers = _w1RulesAnswersV1;
    if (answers != null) {
      _recordW1RulesEventV1('w1_rules_check_abandoned', answers.length + 1);
    }
    _setStateV1(() {
      _w1StartChosenV1 = true;
      _rulesOriginTabV1 = null;
      _showW1StartV1 = false;
      _w1RulesAnswersV1 = null;
      _w1RulesResultV1 = null;
      _showPlacement = false;
      _showWelcome = false;
      _selectRulesStartWorldV1(worldId);
      final world = _worldById(_progressWorlds(_catalogStateV1), worldId);
      _startTaskByIds(world, _selectedLessonId, _selectedTaskId);
    });
  }

  Widget _buildW1RulesFlowV1() {
    final view = Act0W1RulesViewModelV1(
      answers: _w1RulesAnswersV1,
      result: _w1RulesResultV1,
    );
    final result = view.result;
    final Widget body;
    if (view.question case final question?) {
      final index = view.index;
      final runner = question.runner(index);
      body = Act0LessonRunnerShellV1(
        key: ValueKey(question.taskId),
        runner: runner,
        worldNumber: 1,
        selectedWorldId: 'world_1',
        selectedLessonId: question.lessonId,
        selectedTaskId: question.taskId,
        selectedTaskFamily: Act0TaskFamilyV1.decision,
        showDecisionCoach: false,
        progressLabel: 'Rules check · ${index + 1} of ${view.total}',
        onBack: _closeW1RulesCheckV1,
        onContinueTheory: () {},
        onChooseOption: (option) => _answerW1RulesCheckV1(
          index,
          runner.options.indexWhere((candidate) => candidate.id == option.id),
        ),
        onContinueReview: () {},
      );
    } else if (result != null) {
      final missed = view.missed;
      final missedTopics = missed.map((question) => question.topic).toSet();
      body = Padding(
        padding: const EdgeInsets.fromLTRB(
          Act0SkinTokensV1.screenGutter,
          Act0SkinTokensV1.gapMd,
          Act0SkinTokensV1.screenGutter,
          Act0SkinTokensV1.gapLg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Act0SkinScreenHeaderV1(
              onBack: _closeW1RulesCheckV1,
              title: 'Your start',
            ),
            const SizedBox(height: Act0SkinTokensV1.gapMd),
            Container(
              padding: const EdgeInsets.all(Act0SkinTokensV1.cardPadding),
              decoration: Act0SkinTokensV1.cardDecoration(
                color: Act0SkinTokensV1.academyRaised,
                borderColor: result.passed
                    ? Act0SkinTokensV1.ok.withValues(alpha: 0.45)
                    : Act0SkinTokensV1.academyLine,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Act0SkinSharkyExpressionV1(
                    moment: result.passed
                        ? Act0SkinSharkyMomentV1.milestone
                        : Act0SkinSharkyMomentV1.hint,
                    useApprovedReaction: true,
                    size: 52,
                  ),
                  const SizedBox(width: Act0SkinTokensV1.gapMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          result.passed
                              ? 'W1 passed by test. You start at W2.'
                              : 'Start with W1.',
                          style: Act0SkinTokensV1.headline.copyWith(
                            color: Act0SkinTokensV1.academyOnSurface,
                          ),
                        ),
                        const SizedBox(height: Act0SkinTokensV1.gapXs),
                        Text(
                          '${result.score} of ${view.total} correct',
                          style: Act0SkinTokensV1.secondary.copyWith(
                            color: result.passed
                                ? Act0SkinTokensV1.ok
                                : Act0SkinTokensV1.academyAccentSoft,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (missed.isNotEmpty && !result.passed) ...[
                          const SizedBox(height: Act0SkinTokensV1.gapSm),
                          Text(
                            missedTopics.length <= 3
                                ? 'Focus: ${missedTopics.join(', ')}'
                                : '${missedTopics.length} topics to build in World 1',
                            style: Act0SkinTokensV1.secondary.copyWith(
                              color: Act0SkinTokensV1.academyMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Act0SkinTokensV1.gapMd),
            if (missed.isEmpty)
              const Spacer()
            else
              Expanded(
                child: ListView.separated(
                  itemCount: missed.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: Act0SkinTokensV1.gapSm),
                  itemBuilder: (_, index) {
                    final question = missed[index];
                    return Container(
                      padding: const EdgeInsets.all(Act0SkinTokensV1.gapMd),
                      decoration: Act0SkinTokensV1.cardDecoration(
                        color: Act0SkinTokensV1.academyRaised,
                        borderColor: Act0SkinTokensV1.academyLine,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            question.topic,
                            style: Act0SkinTokensV1.sectionLabel.copyWith(
                              color: Act0SkinTokensV1.academyAccentSoft,
                            ),
                          ),
                          const SizedBox(height: Act0SkinTokensV1.gapXs),
                          Text(
                            question.reason,
                            style: Act0SkinTokensV1.secondary.copyWith(
                              color: Act0SkinTokensV1.academyOnSurface,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: Act0SkinTokensV1.gapMd),
            Act0SkinPrimaryButtonV1(
              controlKey: const Key('act0_shell_w1_rules_continue'),
              onPressed: () => _openRulesStartLessonV1(view.landingWorldId),
              label: result.passed ? 'Start World 2' : 'Start World 1',
            ),
          ],
        ),
      );
    } else {
      body = LayoutBuilder(
        builder: (context, viewport) {
          final largeText = MediaQuery.textScalerOf(context).scale(16) >= 20;
          final photoHeight = (viewport.maxHeight * (largeText ? .25 : .41))
              .clamp(120.0, 320.0);
          return SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ExcludeSemantics(
                      child: SizedBox(
                        height: photoHeight,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              act0AcademyLeafLoungeBackdropAssetV1,
                              fit: BoxFit.cover,
                              alignment: const Alignment(.78, .52),
                              errorBuilder: (_, _, _) => const ColoredBox(
                                color: Act0SkinTokensV1.academyRaised,
                              ),
                            ),
                            ColoredBox(
                              color: Act0SkinTokensV1.academyBackground
                                  .withValues(alpha: 115 / 255),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(
                                top: Act0SkinTokensV1.gapMd,
                              ),
                              child: FittedBox(
                                child: ClipRect(
                                  child: Align(
                                    alignment: const Alignment(0, -.12),
                                    widthFactor: .59,
                                    heightFactor: .79,
                                    child: Image.asset(
                                      'assets/images/mascot/sharky_welcome_r41_evolution.png',
                                      errorBuilder: (_, _, _) =>
                                          const SizedBox.shrink(),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  stops: [0.55, 1.0],
                                  colors: [
                                    Colors.transparent,
                                    Act0SkinTokensV1.academyBackground,
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Act0SkinTokensV1.gapXl,
                        Act0SkinTokensV1.gapXs,
                        Act0SkinTokensV1.gapXl,
                        Act0SkinTokensV1.gapXl,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            header: true,
                            child: const Text(
                              'Sharky Poker',
                              style: Act0SkinTokensV1.figure,
                            ),
                          ),
                          const SizedBox(height: Act0SkinTokensV1.gapXl),
                          Act0SkinPrimaryButtonV1(
                            controlKey: const Key('act0_shell_w1_start_basics'),
                            onPressed: () => _openRulesStartLessonV1('world_1'),
                            label: 'Start with the basics',
                          ),
                          const SizedBox(height: Act0SkinTokensV1.gapSm),
                          OutlinedButton(
                            key: const Key('act0_shell_w1_start_check'),
                            onPressed: _beginW1RulesCheckV1,
                            style: OutlinedButton.styleFrom(
                              foregroundColor:
                                  Act0SkinTokensV1.academyOnSurface,
                              minimumSize: const Size.fromHeight(
                                Act0SkinTokensV1.minTouch,
                              ),
                              padding: const EdgeInsets.all(
                                Act0SkinTokensV1.gapMd,
                              ),
                              side: const BorderSide(
                                color: Act0SkinTokensV1.academyLine,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  Act0SkinTokensV1.radiusControl,
                                ),
                              ),
                            ),
                            child: const Text(
                              'I already play — take the 10-question rules check',
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(height: Act0SkinTokensV1.gapMd),
                          const Text(
                            'Stop any time, no penalty',
                            textAlign: TextAlign.center,
                            style: Act0SkinTokensV1.secondary,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }
    return Scaffold(
      key: const Key('act0_shell_preview_screen'),
      backgroundColor: Act0AcademyLeafPaletteV1.ink,
      body: SafeArea(
        child: Column(
          children: [
            _progressSaveNoticeV1(),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
