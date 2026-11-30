import 'dart:async' show unawaited;
import 'package:poker_analyzer/services/app_settings_service.dart';
import 'act0_shell/act0_local_data_deletion_v1.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kReleaseMode, visibleForTesting;
import 'package:poker_analyzer/l10n/app_localizations.dart';
import 'package:poker_analyzer/navigation/deep_link_target_v1.dart';
import 'package:poker_analyzer/services/progress_service.dart';
import 'package:poker_analyzer/services/app_language_controller.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/academy_leaves/act0_academy_leaf_style_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_telemetry_sink_v1.dart';
import 'package:poker_analyzer/ui_v2/onboarding/onboarding_preferences_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
export 'package:poker_analyzer/app/runtime_surface.dart' show appRoot;

const String _deepLinkTargetEnvKey = 'DEEPLINK_TARGET';
const String _deepLinkTargetRaw = String.fromEnvironment(
  _deepLinkTargetEnvKey,
  defaultValue: '',
);
const String _act0NativeCaptureSurfaceRaw = String.fromEnvironment(
  'SHARKY_CAPTURE_SURFACE',
  defaultValue: '',
);
// This is deliberately compile-time gated: normal and release builds never
// ask the host platform for an audit payload or alter their entry route.
const bool _sharkyVisualAuditEnabled = bool.fromEnvironment(
  'SHARKY_VISUAL_AUDIT',
  defaultValue: false,
);
const MethodChannel _sharkyVisualAuditChannel = MethodChannel(
  'com.clubboss.sharky/visual_audit_v1',
);
const bool _hnpTelemetryEnabled = bool.fromEnvironment(
  'HNP_TELEMETRY',
  defaultValue: false,
);
final DeepLinkTargetV1? _deepLinkTarget = parseDeepLinkTargetV1(
  _deepLinkTargetRaw,
);
const bool _allowLegacySurfaces = false;
const Set<String> _legacySurfaceRoutes = <String>{
  '/home',
  '/home_screen',
  '/modules',
  '/modules_screen',
  '/training_home',
  '/training',
  '/ui_v2/progress_map',
};

Act0ShellDebugHarnessEntryV1? _taskScopedCaptureEntryV1(
  Uri uri, {
  required Act0ControlledDemoCaptureSurfaceV1 surface,
}) {
  final worldId = (uri.queryParameters['world'] ?? '').trim();
  final lessonId = (uri.queryParameters['lesson'] ?? '').trim();
  final taskId = (uri.queryParameters['task'] ?? '').trim();
  if (worldId.isEmpty || lessonId.isEmpty || taskId.isEmpty) {
    return null;
  }
  return Act0ShellDebugHarnessEntryV1(
    mode: Act0ControlledDemoCaptureModeV1.directState,
    surface: surface,
    worldId: worldId,
    lessonId: lessonId,
    taskId: taskId,
    feedbackCorrect: uri.queryParameters['feedback'] == 'correct',
  );
}

@visibleForTesting
Act0ShellDebugHarnessEntryV1? parseAct0ControlledDemoHarnessEntryV1(Uri uri) {
  final rawCapture = (uri.queryParameters['act0_capture'] ?? '')
      .trim()
      .toLowerCase();
  switch (rawCapture) {
    case 'placement':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.walkthrough,
        surface: Act0ControlledDemoCaptureSurfaceV1.placement,
      );
    case 'welcome':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.walkthrough,
        surface: Act0ControlledDemoCaptureSurfaceV1.welcome,
      );
    case 'home':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.walkthrough,
        surface: Act0ControlledDemoCaptureSurfaceV1.home,
      );
    case 'learn':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.walkthrough,
        surface: Act0ControlledDemoCaptureSurfaceV1.learn,
      );
    case 'runner_theory':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.runnerTheory,
      );
    case 'runner_drill':
      final hasTaskSelector =
          uri.queryParameters.containsKey('world') ||
          uri.queryParameters.containsKey('lesson') ||
          uri.queryParameters.containsKey('task');
      if (hasTaskSelector) {
        return _taskScopedCaptureEntryV1(
          uri,
          surface: Act0ControlledDemoCaptureSurfaceV1.runnerDrill,
        );
      }
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.runnerDrill,
      );
    case 'runner_feedback':
      return _taskScopedCaptureEntryV1(
            uri,
            surface: Act0ControlledDemoCaptureSurfaceV1.runnerFeedback,
          ) ??
          const Act0ShellDebugHarnessEntryV1(
            mode: Act0ControlledDemoCaptureModeV1.directState,
            surface: Act0ControlledDemoCaptureSurfaceV1.runnerFeedback,
          );
    case 'runner_first_correct_feedback':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.runnerFirstCorrectFeedback,
      );
    case 'runner_first_wrong_feedback':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.runnerFirstWrongFeedback,
      );
    case 'repair_focus':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.repairFocus,
      );
    case 'repair_result':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.repairResult,
      );
    case 'session_repair':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.sessionRepair,
      );
    case 'first_week_home':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.firstWeekHome,
      );
    case 'wave2_home_fresh':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.wave2HomeFresh,
      );
    case 'wave2_home_progressed':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.wave2HomeProgressed,
      );
    case 'wave2_home_repair_return':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.wave2HomeRepairReturn,
      );
    case 'wave2_learn_fresh':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.wave2LearnFresh,
      );
    case 'wave2_learn_progressed':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.wave2LearnProgressed,
      );
    case 'wave2_practice_no_repair':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.wave2PracticeNoRepair,
      );
    case 'wave2_practice_active_repair_hub':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface:
            Act0ControlledDemoCaptureSurfaceV1.wave2PracticeActiveRepairHub,
      );
    case 'wave2_review_empty':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.wave2ReviewEmpty,
      );
    case 'wave2_review_miss':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.wave2ReviewMiss,
      );
    case 'wave2_profile_fresh':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.wave2ProfileFresh,
      );
    case 'wave2_profile_progressed':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.wave2ProfileProgressed,
      );
    case 'first_week_review':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.firstWeekReview,
      );
    case 'first_week_learn':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.firstWeekLearn,
      );
    case 'first_week_profile':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.firstWeekProfile,
      );
    case 'review':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.review,
      );
    case 'practice':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.practice,
      );
    case 'profile':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.profile,
      );
    case 'profile_evidence':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.profileEvidence,
      );
    case 'world_completion':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.worldCompletion,
      );
    case 'session_summary':
      return const Act0ShellDebugHarnessEntryV1(
        mode: Act0ControlledDemoCaptureModeV1.directState,
        surface: Act0ControlledDemoCaptureSurfaceV1.sessionSummary,
      );
    case 'runner':
      return _taskScopedCaptureEntryV1(
        uri,
        surface: Act0ControlledDemoCaptureSurfaceV1.runnerTheory,
      );
    default:
      return null;
  }
}

@visibleForTesting
Act0ShellDebugHarnessEntryV1? parseAct0NativeCaptureHarnessEntryV1(
  String rawSurface,
) {
  switch (rawSurface.trim().toLowerCase()) {
    case 'home':
    case 'learn':
    case 'practice':
    case 'review':
    case 'profile':
      return parseAct0ControlledDemoHarnessEntryV1(
        Uri(queryParameters: <String, String>{'act0_capture': rawSurface}),
      );
    default:
      return null;
  }
}

/// Resolves a capture-only state supplied by the iOS Simulator process.
///
/// The payload is a URI query (for example, `act0_capture=home`). It is read
/// only in an explicitly audit-enabled build, so it cannot affect production
/// startup or a release build.
@visibleForTesting
Act0ShellDebugHarnessEntryV1? parseAct0NativeVisualAuditEntryV1(
  String payload,
) {
  final trimmed = payload.trim();
  if (trimmed.isEmpty) return null;
  return parseAct0ControlledDemoHarnessEntryV1(Uri(query: trimmed));
}

@visibleForTesting
Locale? act0CommercialProofLocaleOverrideV1(Uri uri) {
  final hasCaptureEntry = parseAct0ControlledDemoHarnessEntryV1(uri) != null;
  if (!hasCaptureEntry) return null;

  final rawLocale = (uri.queryParameters['locale'] ?? '').trim().toLowerCase();
  return rawLocale == 'en' ? const Locale('en') : null;
}

Route<dynamic>? buildLegacySurfaceRedirectRoute(RouteSettings settings) {
  if (!_allowLegacySurfaces && _legacySurfaceRoutes.contains(settings.name)) {
    debugPrint(
      'Legacy route blocked: ${settings.name}; keeping the existing app root.',
    );
    return PageRouteBuilder<void>(
      settings: settings,
      opaque: false,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => const _LegacySurfaceRedirectV1(),
    );
  }
  return null;
}

class _LegacySurfaceRedirectV1 extends StatefulWidget {
  const _LegacySurfaceRedirectV1();

  @override
  State<_LegacySurfaceRedirectV1> createState() =>
      _LegacySurfaceRedirectV1State();
}

class _LegacySurfaceRedirectV1State extends State<_LegacySurfaceRedirectV1> {
  bool _removalScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_removalScheduled) return;
    final route = ModalRoute.of<void>(context);
    final navigator = Navigator.maybeOf(context);
    if (route == null || navigator == null) return;
    _removalScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !route.isActive ||
          !identical(route.navigator, navigator)) {
        return;
      }
      navigator.removeRoute(route);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class AppRoot extends StatefulWidget {
  const AppRoot({
    super.key,
    this.navigatorKey,
    this.debugLegacyPlacementOnStart = false,
  });

  final bool debugLegacyPlacementOnStart;

  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  State<AppRoot> createState() => _AppRootState();

  // ---------------------------------------------------------------------------
  // 🚨 STUB API SURFACE (CRITICAL FOR COMPILATION)
  // These members are kept to satisfy static analysis in other parts of the
  // codebase that might reference AppRoot types.
  // DO NOT REMOVE until the Release/Fusion layers are fully restored.
  // ---------------------------------------------------------------------------
  bool get isV4Active => true;
  final Map<String, dynamic> exportInlineExplanationBinderV4 = const {};

  Widget provideV4HelpInfoIcon(String id) => const SizedBox();
  Widget provideV4ExplainSurface(String id) => const SizedBox();
}

class _AppRootState extends State<AppRoot> {
  late final AppLanguageController _languageController;

  @override
  void initState() {
    super.initState();
    _languageController = AppLanguageController()
      ..addListener(_onLocaleChanged);
    unawaited(_languageController.initialize());
  }

  void _onLocaleChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _languageController
      ..removeListener(_onLocaleChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final proofLocaleOverride = kReleaseMode
        ? null
        : act0CommercialProofLocaleOverrideV1(Uri.base);
    return ChangeNotifierProvider<AppLanguageController>.value(
      value: _languageController,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: kReleaseMode
            ? const Locale('en')
            : proofLocaleOverride ?? _languageController.currentLocale,
        // Academy dark theme so root-overlay dialogs, sheets, and snackbars
        // share the same Midnight Teal palette instead of default M3 lilac.
        theme: ThemeData.dark(useMaterial3: true).copyWith(
          splashFactory: InkRipple.splashFactory,
          scaffoldBackgroundColor: Act0AcademyLeafPaletteV1.ink,
          colorScheme: const ColorScheme.dark(
            primary: Act0AcademyLeafPaletteV1.aqua,
            onPrimary: Act0AcademyLeafPaletteV1.ink,
            secondary: Act0AcademyLeafPaletteV1.aquaSoft,
            onSecondary: Act0AcademyLeafPaletteV1.ink,
            surface: Act0AcademyLeafPaletteV1.inkRaised,
            onSurface: Act0AcademyLeafPaletteV1.text,
            onSurfaceVariant: Act0AcademyLeafPaletteV1.textMuted,
            outline: Act0AcademyLeafPaletteV1.rule,
            outlineVariant: Act0AcademyLeafPaletteV1.rule,
          ),
          dialogTheme: DialogThemeData(
            backgroundColor: Act0AcademyLeafPaletteV1.inkRaised,
            surfaceTintColor: Colors.transparent,
            titleTextStyle: const TextStyle(
              color: Act0AcademyLeafPaletteV1.text,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
            contentTextStyle: const TextStyle(
              color: Act0AcademyLeafPaletteV1.textMuted,
              fontSize: 14,
              height: 1.4,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: Act0AcademyLeafPaletteV1.rule),
            ),
          ),
          bottomSheetTheme: const BottomSheetThemeData(
            backgroundColor: Act0AcademyLeafPaletteV1.inkRaised,
            surfaceTintColor: Colors.transparent,
          ),
          snackBarTheme: const SnackBarThemeData(
            backgroundColor: Act0AcademyLeafPaletteV1.inkRaised,
            contentTextStyle: TextStyle(
              color: Act0AcademyLeafPaletteV1.text,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: kReleaseMode
            ? const [Locale('en')]
            : AppLocalizations.supportedLocales,
        builder: (context, child) {
          if (child == null) {
            return const NonBlankFallbackSurfaceV1(
              title: 'Screen is unavailable',
              message: 'Please retry or go back.',
              retryLabel: null,
            );
          }
          final media = MediaQuery.of(context);
          final clamped = media.copyWith(
            textScaleFactor: media.textScaleFactor.clamp(1.0, 1.4),
          );
          return _ErrorWidgetBuilderScope(
            child: MediaQuery(data: clamped, child: child),
          );
        },
        navigatorKey: widget.navigatorKey,
        onGenerateRoute: buildLegacySurfaceRedirectRoute,
        home: _EntryGate(
          navigatorKey: widget.navigatorKey,
          debugLegacyPlacementOnStart: widget.debugLegacyPlacementOnStart,
        ),
      ),
    );
  }
}

class _ErrorWidgetBuilderScope extends StatefulWidget {
  const _ErrorWidgetBuilderScope({required this.child});

  final Widget child;

  @override
  State<_ErrorWidgetBuilderScope> createState() =>
      _ErrorWidgetBuilderScopeState();
}

class _ErrorWidgetBuilderScopeState extends State<_ErrorWidgetBuilderScope> {
  late final ErrorWidgetBuilder _previousBuilder;

  @override
  void initState() {
    super.initState();
    _previousBuilder = ErrorWidget.builder;
    ErrorWidget.builder = (FlutterErrorDetails details) {
      return _GlobalRenderFallbackPanel(details: details);
    };
  }

  @override
  void dispose() {
    ErrorWidget.builder = _previousBuilder;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _GlobalRenderFallbackPanel extends StatelessWidget {
  const _GlobalRenderFallbackPanel({required this.details});

  final FlutterErrorDetails details;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF0E1624),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF13233D),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF3A537A)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Something went wrong',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Please retry or go back.',
                        style: const TextStyle(
                          color: Color(0xFFCDD8EA),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (!kReleaseMode) ...[
                        const SizedBox(height: 8),
                        Text(
                          details.exception.runtimeType.toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF98B4DE),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                if (!context.mounted) return;
                                // ErrorWidget.builder replaces the failed
                                // component's child with this panel. Rebuild
                                // that component, preserving its State and
                                // the Navigator/learner state around it.
                                context.visitAncestorElements((element) {
                                  element.markNeedsBuild();
                                  return false;
                                });
                              },
                              child: const Text('Retry'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextButton(
                              onPressed: () {
                                if (context.mounted) {
                                  Navigator.maybeOf(context)?.maybePop();
                                }
                              },
                              child: const Text('Back'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class NonBlankFallbackSurfaceV1 extends StatelessWidget {
  const NonBlankFallbackSurfaceV1({
    super.key,
    required this.title,
    required this.message,
    this.retryLabel = 'Retry',
    this.onRetry,
  });

  final String title;
  final String message;
  final String? retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        key: const Key('non_blank_fallback_surface_v1'),
        color: const Color(0xFF0E1624),
        alignment: Alignment.center,
        child: SafeArea(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF13233D),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF3A537A)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: Color(0xFF98B4DE),
                        size: 22,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        message,
                        style: const TextStyle(
                          color: Color(0xFFCDD8EA),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          if (onRetry != null && retryLabel != null) ...[
                            Expanded(
                              child: OutlinedButton(
                                onPressed: onRetry,
                                child: Text(retryLabel!),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: TextButton(
                              onPressed: () {
                                Navigator.of(context).maybePop();
                              },
                              child: const Text('Back'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EntryGate extends StatefulWidget {
  const _EntryGate({
    this.navigatorKey,
    required this.debugLegacyPlacementOnStart,
  });

  final bool debugLegacyPlacementOnStart;

  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  State<_EntryGate> createState() => _EntryGateState();
}

class _EntryGateState extends State<_EntryGate> {
  // Production entry is AppRoot (_EntryGate) -> Act0ShellPreviewScreenV1.
  // See docs/_reviews/active_act0_route_authority_hardening_v1.md before
  // treating campaign or compatibility surfaces as a production entry.
  bool _checked = false;
  bool _entryReady = false;
  bool _deletionFailed = false;
  bool _showPlacementOnStart = true;
  Act0ShellDebugHarnessEntryV1? _debugHarnessEntry;
  bool _deepLinkHandled = false;
  final Set<String> _entryErrorsLogged = <String>{};

  Future<void> _safeStart(String label, Future<void> Function() action) async {
    try {
      await action();
    } catch (error, stack) {
      if (_entryErrorsLogged.add(label)) {
        debugPrint('$label entry failed: $error');
        debugPrint(stack.toString());
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_checked) return;
    _checked = true;
    unawaited(_bootstrapEntrySurface());
  }

  Future<void> _bootstrapEntrySurface() async {
    try {
      final before = Act0LocalDataDeletionV1.generation;
      await Act0LocalDataDeletionV1.resumePending();
      if (mounted && before != Act0LocalDataDeletionV1.generation) {
        await Provider.of<AppLanguageController>(
          context,
          listen: false,
        ).resetAfterLocalDeletion();
      }
    } catch (_) {
      if (mounted) setState(() => _deletionFailed = true);
      return;
    }
    try {
      await AppSettingsService.instance.load();
    } catch (_) {
      // Settings owns its explicit retry; unavailable preferences cannot
      // prevent opening the learning route when no erase is pending.
    }
    if (!mounted) return;
    setState(() => _deletionFailed = false);
    final onboardingCompleted =
        await OnboardingPreferencesService.hasCompletedOnboarding();
    final showPlacementOnStart = !onboardingCompleted;
    final nativeVisualAuditEntry = await _readNativeVisualAuditEntry();
    final debugHarnessEntry = kReleaseMode
        ? null
        : parseAct0ControlledDemoHarnessEntryV1(Uri.base) ??
              parseAct0NativeCaptureHarnessEntryV1(
                _act0NativeCaptureSurfaceRaw,
              ) ??
              nativeVisualAuditEntry;
    if (!mounted) return;
    setState(() {
      _debugHarnessEntry = debugHarnessEntry;
      _showPlacementOnStart = debugHarnessEntry == null
          ? showPlacementOnStart
          : false;
      _entryReady = true;
    });
    if (_sharkyVisualAuditEnabled && nativeVisualAuditEntry != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        debugPrint(
          'SHARKY_VISUAL_CAPTURE_READY:${_nativeVisualAuditStateId ?? 'unknown'}',
        );
      });
    }
    await _safeStart('Deep link', _maybeHandleDeepLink);
  }

  String? _nativeVisualAuditStateId;
  double? _nativeVisualAuditTextScale;
  bool _nativeVisualAuditReducedMotion = false;

  Future<Act0ShellDebugHarnessEntryV1?> _readNativeVisualAuditEntry() async {
    if (!_sharkyVisualAuditEnabled || kReleaseMode) return null;
    try {
      final payload = await _sharkyVisualAuditChannel
          .invokeMapMethod<String, String>('visualAuditPayload');
      _nativeVisualAuditStateId = payload?['visual_state_id'];
      final uri = Uri(query: payload?['query'] ?? '');
      _nativeVisualAuditTextScale = double.tryParse(
        uri.queryParameters['text_scale'] ?? '',
      );
      _nativeVisualAuditReducedMotion =
          uri.queryParameters['reduced_motion'] == 'true';
      return parseAct0ControlledDemoHarnessEntryV1(uri);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (error) {
      debugPrint('Native visual audit payload unavailable: ${error.code}');
      return null;
    }
  }

  Future<void> _maybeHandleDeepLink() async {
    if (_deepLinkHandled || _deepLinkTarget == null) return;
    _deepLinkHandled = true;
    debugPrint(
      'Deep link target ignored during World1 campaign surface lock: $_deepLinkTargetRaw',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_deletionFailed) {
      return NonBlankFallbackSurfaceV1(
        title: 'Data deletion unfinished',
        message: 'Keep Sharky open and retry to finish deleting local data.',
        retryLabel: 'Retry deletion',
        onRetry: _bootstrapEntrySurface,
      );
    }
    if (!_entryReady) {
      return const AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: Act0AcademyLeafPaletteV1.ink,
          body: Center(
            child: CircularProgressIndicator(
              color: Act0AcademyLeafPaletteV1.aqua,
            ),
          ),
        ),
      );
    }
    final shell = Act0ShellPreviewScreenV1(
      debugHarnessEntry: _debugHarnessEntry,
      showPlacementOnStart: _showPlacementOnStart,
      debugLegacyPlacementOnStart: widget.debugLegacyPlacementOnStart,
      telemetrySink: act0CanonicalTelemetrySinkV1(
        hnpEnabled: _hnpTelemetryEnabled,
        isReleaseMode: kReleaseMode,
      ),
    );
    if (!_sharkyVisualAuditEnabled || _debugHarnessEntry == null) return shell;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: _nativeVisualAuditTextScale == null
            ? null
            : TextScaler.linear(_nativeVisualAuditTextScale!),
        disableAnimations: _nativeVisualAuditReducedMotion,
      ),
      child: shell,
    );
  }
}
