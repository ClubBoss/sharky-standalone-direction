import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import 'act0_curriculum_pilot_v1.dart';
import 'act0_shell_state_v1.dart';
import 'act0_shell_tokens_v1.dart';
import 'act0_timed_decision_v1.dart';

typedef Act0TimedDecisionShellBuilderV1 =
    Widget Function(
      BuildContext context,
      Act0TimedDecisionShellStateV1 state,
      ValueChanged<String>? submit,
    );

enum Act0TimedDecisionShellPhaseV1 { active, answered, expired }

@immutable
class Act0TimedDecisionShellStateV1 {
  const Act0TimedDecisionShellStateV1({
    required this.phase,
    required this.remaining,
  });

  final Act0TimedDecisionShellPhaseV1 phase;
  final Duration remaining;

  bool get isTerminal => phase != Act0TimedDecisionShellPhaseV1.active;

  String get visibleLabel => switch (phase) {
    Act0TimedDecisionShellPhaseV1.active => 'Time remaining',
    Act0TimedDecisionShellPhaseV1.answered => 'Decision submitted',
    Act0TimedDecisionShellPhaseV1.expired => 'Time expired',
  };

  String get formattedRemaining =>
      act0FormatTimedDecisionRemainingV1(remaining);

  String get semanticValue {
    if (phase == Act0TimedDecisionShellPhaseV1.answered) {
      return 'Timer stopped';
    }
    if (phase == Act0TimedDecisionShellPhaseV1.expired) {
      return 'Decision closed';
    }
    final seconds = act0TimedDecisionRemainingSecondsV1(remaining);
    return '$seconds ${seconds == 1 ? 'second' : 'seconds'}';
  }
}

@immutable
class Act0TimedDecisionResolutionV1 {
  const Act0TimedDecisionResolutionV1({
    required this.quality,
    required this.elapsed,
    required this.expired,
    this.optionId,
  });

  final Act0FeedbackQualityV1 quality;
  final Duration elapsed;
  final bool expired;
  final String? optionId;
}

int act0TimedDecisionRemainingSecondsV1(Duration remaining) {
  if (remaining <= Duration.zero) return 0;
  return (remaining.inMicroseconds + Duration.microsecondsPerSecond - 1) ~/
      Duration.microsecondsPerSecond;
}

String act0FormatTimedDecisionRemainingV1(Duration remaining) {
  final totalSeconds = act0TimedDecisionRemainingSecondsV1(remaining);
  final minutes = totalSeconds ~/ Duration.secondsPerMinute;
  final seconds = totalSeconds % Duration.secondsPerMinute;
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

/// An isolated, pilot-only timing and presentation shell around the accepted
/// [Act0TimedDecisionV1] outcome contract.
///
/// This widget deliberately owns no route, progress, reward, grading, or
/// curriculum admission. With the pilot disabled it returns [fallback]
/// unchanged and creates no timer. A future explicitly admitted learner entry
/// can use [builder] without creating a second timeout/grading implementation.
class Act0TimedDecisionShellV1 extends StatefulWidget {
  const Act0TimedDecisionShellV1({
    required this.attemptId,
    required this.task,
    required this.timeLimit,
    required this.fallback,
    required this.builder,
    required this.onResolved,
    this.tickInterval = const Duration(milliseconds: 100),
    this.elapsedNow,
    super.key,
  }) : assert(tickInterval > Duration.zero);

  final String attemptId;
  final Act0LessonTaskV1 task;
  final Duration timeLimit;
  final Widget fallback;
  final Act0TimedDecisionShellBuilderV1 builder;
  final ValueChanged<Act0TimedDecisionResolutionV1> onResolved;
  final Duration tickInterval;

  /// Test/harness clock. Production callers should use the monotonic default.
  final Duration Function()? elapsedNow;

  @override
  State<Act0TimedDecisionShellV1> createState() =>
      _Act0TimedDecisionShellV1State();
}

class _Act0TimedDecisionShellV1State extends State<Act0TimedDecisionShellV1> {
  Timer? _timer;
  Stopwatch? _stopwatch;
  late Act0TimedDecisionV1 _decision;
  late Act0TimedDecisionShellStateV1 _shellState;
  Act0TimedDecisionResolutionV1? _resolution;
  var _attemptGeneration = 0;

  @override
  void initState() {
    super.initState();
    if (act0CurriculumPilotEnabledV1) _startAttempt();
  }

  @override
  void didUpdateWidget(covariant Act0TimedDecisionShellV1 oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!act0CurriculumPilotEnabledV1) return;
    if (widget.attemptId != oldWidget.attemptId ||
        widget.task.taskId != oldWidget.task.taskId ||
        widget.timeLimit != oldWidget.timeLimit) {
      _startAttempt();
    }
  }

  void _startAttempt() {
    _timer?.cancel();
    _stopwatch?.stop();
    final generation = ++_attemptGeneration;
    _resolution = null;
    _decision = Act0TimedDecisionV1(
      task: widget.task,
      timeLimit: widget.timeLimit,
    );
    if (widget.elapsedNow == null) {
      _stopwatch = Stopwatch()..start();
    } else {
      _stopwatch = null;
    }
    _shellState = Act0TimedDecisionShellStateV1(
      phase: Act0TimedDecisionShellPhaseV1.active,
      remaining: widget.timeLimit,
    );
    _timer = Timer.periodic(widget.tickInterval, (_) => _tick(generation));
  }

  Duration _elapsed() => widget.elapsedNow?.call() ?? _stopwatch!.elapsed;

  Duration _remaining(Duration elapsed) {
    final remaining = widget.timeLimit - elapsed;
    return remaining > Duration.zero ? remaining : Duration.zero;
  }

  void _tick(int generation) {
    if (!mounted || generation != _attemptGeneration || _resolution != null) {
      return;
    }
    final elapsed = _elapsed();
    final quality = _decision.resolve(elapsed: elapsed);
    if (quality != null) {
      _finish(
        generation: generation,
        quality: quality,
        elapsed: elapsed,
        optionId: null,
      );
      return;
    }
    final next = Act0TimedDecisionShellStateV1(
      phase: Act0TimedDecisionShellPhaseV1.active,
      remaining: _remaining(elapsed),
    );
    if (next.formattedRemaining != _shellState.formattedRemaining) {
      setState(() => _shellState = next);
    }
  }

  void _submit(int generation, String optionId) {
    if (!mounted || generation != _attemptGeneration || _resolution != null) {
      return;
    }
    final elapsed = _elapsed();
    final quality = _decision.resolve(elapsed: elapsed, optionId: optionId);
    if (quality == null) return;
    _finish(
      generation: generation,
      quality: quality,
      elapsed: elapsed,
      optionId: optionId,
    );
  }

  void _finish({
    required int generation,
    required Act0FeedbackQualityV1 quality,
    required Duration elapsed,
    required String? optionId,
  }) {
    if (!mounted || generation != _attemptGeneration || _resolution != null) {
      return;
    }
    final expired = elapsed >= widget.timeLimit;
    final resolution = Act0TimedDecisionResolutionV1(
      quality: quality,
      elapsed: elapsed,
      expired: expired,
      optionId: optionId,
    );
    _resolution = resolution;
    _timer?.cancel();
    _stopwatch?.stop();
    setState(() {
      _shellState = Act0TimedDecisionShellStateV1(
        phase: expired
            ? Act0TimedDecisionShellPhaseV1.expired
            : Act0TimedDecisionShellPhaseV1.answered,
        remaining: _remaining(elapsed),
      );
    });
    widget.onResolved(resolution);
  }

  @override
  void dispose() {
    _attemptGeneration++;
    _timer?.cancel();
    _stopwatch?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!act0CurriculumPilotEnabledV1) return widget.fallback;

    final terminal = _shellState.isTerminal;
    final generation = _attemptGeneration;
    final ValueChanged<String>? submit = terminal
        ? null
        : (optionId) => _submit(generation, optionId);
    final color = _shellState.phase == Act0TimedDecisionShellPhaseV1.expired
        ? Act0ShellTokensV1.danger
        : Act0ShellTokensV1.info;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          key: const ValueKey('act0_post17_timer_semantics'),
          container: true,
          label: _shellState.visibleLabel,
          value: _shellState.semanticValue,
          liveRegion:
              _shellState.phase == Act0TimedDecisionShellPhaseV1.expired,
          child: ExcludeSemantics(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Act0ShellTokensV1.gapMd,
                vertical: Act0ShellTokensV1.gapSm,
              ),
              decoration: BoxDecoration(
                color: Act0ShellTokensV1.surface2,
                borderRadius: BorderRadius.circular(
                  Act0ShellTokensV1.radiusBase,
                ),
                border: Border.all(color: color.withOpacity(0.72)),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      _shellState.visibleLabel,
                      style: Act0ShellTokensV1.body.copyWith(color: color),
                    ),
                  ),
                  if (!terminal)
                    Text(
                      _shellState.formattedRemaining,
                      key: const ValueKey('act0_post17_timer_value'),
                      style: Act0ShellTokensV1.sectionTitle.copyWith(
                        color: color,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: Act0ShellTokensV1.gapMd),
        widget.builder(context, _shellState, submit),
      ],
    );
  }
}
