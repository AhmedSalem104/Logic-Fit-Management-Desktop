import '../features/sessions/presentation/sessions_screen.dart';
import '../features/store/presentation/store_screen.dart';
import '../features/expenses/presentation/expenses_screen.dart';
import '../features/sessions/presentation/session_dialogs.dart';
import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:top_gym_app/l10n/generated/app_localizations.dart';
import '../features/reports/presentation/reports_screen.dart';
import '../features/reports/domain/gym_report.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_zxing/flutter_zxing.dart'
    show Format, ReaderWidget, ResolutionPreset;

import 'members_screen.dart';
import 'widgets/attendance_scanner_panel.dart';
import 'member_registration_dialog.dart';
import '../data/local/app_database.dart';
import '../data/repositories/gym_repository.dart';
import '../cloud/sync_result.dart';
import '../security/local_auth_service.dart';
import '../security/app_permission_catalog.dart';
import '../domain/business_clock.dart';
import '../domain/calendar_rules.dart';
import '../domain/phone_validation_service.dart';
import '../domain/app_brand.dart';
import 'providers.dart';
import 'catalog_screens.dart';
import 'dashboard_analytics_panel.dart';
import 'dashboard_palette.dart';
import 'theme/top_gym_motion.dart';
import 'theme/top_gym_theme.dart';
import 'owner_portal.dart';
import 'widgets/compact_filter_tabs.dart';
import 'widgets/top_gym_notification.dart';
import 'widgets/workspace_list_toolbar.dart';
import 'widgets/workspace_page_heading.dart';
import 'widgets/workspace_header.dart';
import 'widgets/workspace_sidebar.dart';
import 'widgets/user_avatar.dart';
import 'widgets/top_workspace_tabs.dart';
import 'navigation/app_route_registry.dart';
import 'navigation/assistant_action_registry.dart';
import 'navigation/navigation_service.dart';
import 'navigation/guided_workflow_engine.dart';
import '../features/settings/presentation/system_settings_screen.dart';
import '../features/settings/domain/system_settings.dart';
import '../features/branches/domain/branch_constants.dart';
import '../features/branches/presentation/branches_screen.dart';
import '../features/users_access/presentation/users_access_screen.dart';
import '../features/users_access/presentation/user_security_dialogs.dart';
import '../features/training_catalog/presentation/training_catalog_screen.dart';
import '../features/training_catalog/domain/training_catalog_models.dart';
import '../features/training_catalog/data/training_catalog_repository.dart';
import '../features/programs/presentation/program_management_screen.dart';
import '../features/programs/data/program_repository.dart';
import '../features/programs/domain/program_models.dart';
import '../design_system/formatters/top_gym_display_format.dart';
import 'localization/top_gym_text.dart';

final _membersProvider = FutureProvider((ref) {
  final db = ref.watch(appDatabaseProvider);
  final branchId =
      ref.watch(branchSessionProvider).activeBranchId ?? BranchBootstrap.mainId;
  return (db.select(
    db.members,
  )..where((row) => row.branchId.equals(branchId))).get();
});
final _attendanceProvider = FutureProvider((ref) {
  final db = ref.watch(appDatabaseProvider);
  final branchId =
      ref.watch(branchSessionProvider).activeBranchId ?? BranchBootstrap.mainId;
  return (db.select(
    db.attendanceVisits,
  )..where((row) => row.branchId.equals(branchId))).get();
});
final _attendanceStaffNamesProvider = FutureProvider((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final accounts = await db.select(db.localStaffAccounts).get();
  return {for (final account in accounts) account.id: account.displayName};
});
final _attendanceSubscriptionsProvider = FutureProvider((ref) {
  final db = ref.watch(appDatabaseProvider);
  final branchId =
      ref.watch(branchSessionProvider).activeBranchId ?? BranchBootstrap.mainId;
  return (db.select(
    db.subscriptions,
  )..where((row) => row.branchId.equals(branchId))).get();
});
final _sidebarPendingOperationsProvider = FutureProvider<int>(
  (ref) => ref.watch(systemSettingsRepositoryProvider).pendingOperations(),
);
final _displayBusinessClock = BusinessClock();

enum _SyncUiState { idle, syncing, error }

final _syncUiStateProvider =
    NotifierProvider<_SyncUiStateController, _SyncUiState>(
      _SyncUiStateController.new,
    );

class _SyncUiStateController extends Notifier<_SyncUiState> {
  @override
  _SyncUiState build() => _SyncUiState.idle;

  void update(_SyncUiState value) => state = value;
}

class TopGymApp extends ConsumerWidget {
  const TopGymApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(systemSettingsProvider);
    L10n.configure(settings.locale);
    final ready = ref.watch(databaseInitializationProvider);
    TopGymDisplayFormat.configure(
      date: settings.dateFormat,
      time24Hour: settings.use24HourTime,
      locale: settings.locale,
    );
    TopGymNotification.enabled = settings.inAppNotifications;
    return MaterialApp(
      title: AppBrand.name,
      debugShowCheckedModeBanner: false,
      locale: Locale(settings.locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: buildTopGymTheme(
        Brightness.light,
        primaryColor: Color(settings.primaryColor),
        secondaryColor: Color(settings.secondaryColor),
        compactDensity: settings.density == SettingsDensity.compact,
      ),
      darkTheme: buildTopGymTheme(
        Brightness.dark,
        primaryColor: Color(settings.primaryColor),
        secondaryColor: Color(settings.secondaryColor),
        compactDensity: settings.density == SettingsDensity.compact,
      ),
      themeMode: ref.watch(themeModeProvider),
      builder: (context, child) => Theme(
        data: TopGymMotion.applyToTheme(
          context,
          Theme.of(context),
          reduceMotion: settings.reduceMotion,
        ),
        child: TopGymMotionScope(
          reduceMotion: settings.reduceMotion,
          child: Directionality(
            textDirection: settings.locale == 'en'
                ? TextDirection.ltr
                : TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
      home: kIsWeb
          ? const OwnerPortal()
          : ready.when(
              loading: () => const _LoadingPage(),
              error: (error, _) => _ErrorPage(message: '$error'),
              data: (_) => _StaffGate(
                backgroundImageData: settings.loginBackgroundImageData,
              ),
            ),
    );
  }
}

class _StaffGate extends ConsumerStatefulWidget {
  const _StaffGate({required this.backgroundImageData});

  final String? backgroundImageData;

  @override
  ConsumerState<_StaffGate> createState() => _StaffGateState();
}

class _StaffGateState extends ConsumerState<_StaffGate> {
  bool? _hasAccounts;
  bool _busy = false;
  bool _workspaceLoading = false;
  bool _workspaceEntryPending = false;
  String? _error;
  String? _accountLoadError;
  LocalStaffSession? _pendingSession;
  LocalStaffSession? _passwordChangeSession;
  List<Branche> _availableBranches = const [];
  String? _selectedBranchId;
  Uint8List? _backgroundImageBytes;

  @override
  void initState() {
    super.initState();
    _decodeBackgroundImage();
    _loadAccounts();
  }

  @override
  void didUpdateWidget(covariant _StaffGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.backgroundImageData != widget.backgroundImageData) {
      _decodeBackgroundImage();
    }
  }

  void _decodeBackgroundImage() {
    final encoded = widget.backgroundImageData;
    try {
      _backgroundImageBytes = encoded == null ? null : base64Decode(encoded);
    } on FormatException {
      _backgroundImageBytes = null;
    }
  }

  Future<void> _loadAccounts() async {
    if (mounted) {
      setState(() {
        _accountLoadError = null;
        _error = null;
      });
    }
    try {
      final hasAccounts = await ref
          .read(localAuthServiceProvider)
          .hasAccounts()
          .timeout(const Duration(seconds: 20));
      if (mounted) setState(() => _hasAccounts = hasAccounts);
    } catch (_) {
      if (mounted) {
        setState(() {
          _hasAccounts = null;
          _accountLoadError = L10n.tr(
            context,
            'couldNotReadStaffAccountsFromb4fab8',
          );
        });
      }
    }
  }

  Future<void> _submit(
    String username,
    String displayName,
    String phone,
    String password,
  ) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = ref.read(localAuthServiceProvider);
      final firstSetup = _hasAccounts == false;
      final session = firstSetup
          ? await auth.createFirstOwner(
              username: username,
              displayName: displayName,
              password: password,
              phone: phone,
            )
          : await auth.authenticate(username: username, password: password);
      if (!mounted) return;
      // Any account row blocks public bootstrap, including legacy databases
      // whose owner state requires guarded recovery.
      setState(() {
        _hasAccounts = true;
        _workspaceLoading = !session.mustChangePassword;
      });
      if (session.mustChangePassword) {
        setState(() => _passwordChangeSession = session);
      } else {
        await _finishAuthenticatedSignIn(session);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _workspaceLoading = false;
          _workspaceEntryPending = false;
          _error = L10n.current.error(error);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finishAuthenticatedSignIn(LocalStaffSession session) async {
    if (mounted && !_workspaceLoading) {
      setState(() => _workspaceLoading = true);
    }
    final repository = ref.read(branchRepositoryProvider);
    final branches = (await repository.listForUser(session.id))
        .where((branch) => branch.isActive && branch.archivedAt == null)
        .toList(growable: false);
    if (branches.isEmpty) {
      throw StateError(L10n.t('noActiveBranchesAreAvailableTo4b8600'));
    }
    final preferred = await repository.preferredBranchId(session.id);
    final selected = branches.any((branch) => branch.id == preferred)
        ? preferred!
        : branches.any((branch) => branch.id == BranchBootstrap.mainId)
        ? BranchBootstrap.mainId
        : branches.first.id;
    if (branches.length == 1) {
      await repository.selectBranch(userId: session.id, branchId: selected);
      await ref.read(branchSessionProvider.notifier).loadForUser(session.id);
      if (!mounted) return;
      ref.read(staffSessionProvider.notifier).establish(session);
      setState(() {
        _workspaceEntryPending = true;
        _pendingSession = null;
        _availableBranches = const [];
        _selectedBranchId = null;
      });
      return;
    }
    if (mounted) {
      setState(() {
        _workspaceLoading = false;
        _pendingSession = session;
        _availableBranches = branches;
        _selectedBranchId = selected;
      });
    }
  }

  Future<void> _completeRequiredPasswordChange(
    String temporaryPassword,
    String newPassword,
  ) async {
    final session = _passwordChangeSession ?? ref.read(staffSessionProvider);
    if (session == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await ref
          .read(localAuthServiceProvider)
          .changeRequiredPassword(
            userId: session.id,
            currentPassword: temporaryPassword,
            newPassword: newPassword,
          );
      final current = ref.read(staffSessionProvider);
      if (current?.id == updated.id) {
        await ref.read(branchSessionProvider.notifier).refreshForCurrentUser();
        ref.read(staffSessionProvider.notifier).establish(updated);
        if (mounted) setState(() => _workspaceEntryPending = true);
      } else {
        await _finishAuthenticatedSignIn(updated);
      }
      if (mounted) setState(() => _passwordChangeSession = null);
    } on Object catch (error) {
      if (mounted) {
        final message = error.toString().toLowerCase();
        setState(() {
          _workspaceLoading = false;
          _error = message.contains('temporary password')
              ? L10n.tr(context, 'temporaryPasswordIncorrect')
              : L10n.tr(context, 'profileSaveFailed');
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _enterSelectedBranch() async {
    final session = _pendingSession;
    final branchId = _selectedBranchId;
    if (session == null || branchId == null || _busy) return;
    setState(() {
      _busy = true;
      _workspaceLoading = true;
      _error = null;
    });
    try {
      await ref
          .read(branchRepositoryProvider)
          .selectBranch(userId: session.id, branchId: branchId);
      await ref.read(branchSessionProvider.notifier).loadForUser(session.id);
      if (!mounted) return;
      ref.read(staffSessionProvider.notifier).establish(session);
      setState(() {
        _workspaceEntryPending = true;
        _pendingSession = null;
        _availableBranches = const [];
        _selectedBranchId = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _workspaceLoading = false;
          _workspaceEntryPending = false;
          _error = L10n.current.error(error);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _cancelBranchSelection() {
    if (_busy) return;
    setState(() {
      _pendingSession = null;
      _availableBranches = const [];
      _selectedBranchId = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasAccounts = _hasAccounts;
    if (hasAccounts == null) {
      final loadError = _accountLoadError;
      return loadError == null
          ? const _LoadingPage()
          : _AccountLoadErrorPage(message: loadError, onRetry: _loadAccounts);
    }
    final session = ref.watch(staffSessionProvider);
    late final Widget content;
    if (session != null && session.mustChangePassword) {
      content = RequiredPasswordChangePage(
        busy: _busy,
        error: _error,
        onSubmit: _completeRequiredPasswordChange,
      );
    } else if (session != null) {
      content = _PostLoginWorkspaceEntry(
        key: ValueKey('post-login-entry-${session.id}'),
        session: session,
        showInitialLoading: _workspaceEntryPending,
        onInitialLoadingComplete: () {
          if (mounted) {
            setState(() {
              _workspaceEntryPending = false;
              _workspaceLoading = false;
            });
          }
        },
        onSignOut: () {
          if (mounted) {
            setState(() {
              _workspaceEntryPending = false;
              _workspaceLoading = false;
            });
          }
          ref.read(staffSessionProvider.notifier).clear();
        },
      );
    } else if (_passwordChangeSession != null) {
      content = RequiredPasswordChangePage(
        busy: _busy,
        error: _error,
        onSubmit: _completeRequiredPasswordChange,
      );
    } else if (_pendingSession case final pending?) {
      content = _BranchSelectionPage(
        session: pending,
        branches: _availableBranches,
        selectedBranchId: _selectedBranchId,
        busy: _busy,
        error: _error,
        onBranchSelected: (id) => setState(() => _selectedBranchId = id),
        onContinue: _enterSelectedBranch,
        onCancel: _cancelBranchSelection,
      );
    } else {
      content = _StaffLoginPage(
        firstSetup: !hasAccounts,
        busy: _busy,
        error: _error,
        backgroundImageBytes: _backgroundImageBytes,
        onSubmit: _submit,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        content,
        _SmoothPostLoginLoadingOverlay(
          visible: _busy || _workspaceLoading || _workspaceEntryPending,
        ),
      ],
    );
  }
}

/// Keeps a branded loading surface visible while the authenticated workspace
/// mounts its first route. The workspace is already built underneath it, so
/// login never remains on screen during the handoff and no route is remounted.
class _PostLoginWorkspaceEntry extends StatefulWidget {
  const _PostLoginWorkspaceEntry({
    super.key,
    required this.session,
    required this.showInitialLoading,
    required this.onInitialLoadingComplete,
    required this.onSignOut,
  });

  final LocalStaffSession session;
  final bool showInitialLoading;
  final VoidCallback onInitialLoadingComplete;
  final VoidCallback onSignOut;

  @override
  State<_PostLoginWorkspaceEntry> createState() =>
      _PostLoginWorkspaceEntryState();
}

class _PostLoginWorkspaceEntryState extends State<_PostLoginWorkspaceEntry> {
  Timer? _readyTimer;
  bool _readyScheduled = false;
  bool _completionSent = false;

  @override
  void initState() {
    super.initState();
    _scheduleReadyNotification();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleReadyNotification();
  }

  void _scheduleReadyNotification() {
    if (!widget.showInitialLoading || _readyScheduled) return;
    _readyScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.showInitialLoading) return;
      final reducedMotion = TopGymMotion.isReduced(context);
      _readyTimer = Timer(
        reducedMotion ? Duration.zero : const Duration(milliseconds: 360),
        _completeEntry,
      );
    });
  }

  void _completeEntry() {
    if (_completionSent || !widget.showInitialLoading || !mounted) return;
    _completionSent = true;
    widget.onInitialLoadingComplete();
  }

  @override
  void didUpdateWidget(covariant _PostLoginWorkspaceEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showInitialLoading && !oldWidget.showInitialLoading) {
      _completionSent = false;
      _readyTimer?.cancel();
      _readyScheduled = false;
      _scheduleReadyNotification();
    } else if (!widget.showInitialLoading && oldWidget.showInitialLoading) {
      _readyTimer?.cancel();
    }
  }

  @override
  void dispose() {
    _readyTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _GymShell(session: widget.session, onSignOut: widget.onSignOut);
}

class _SmoothPostLoginLoadingOverlay extends StatefulWidget {
  const _SmoothPostLoginLoadingOverlay({required this.visible});

  final bool visible;

  @override
  State<_SmoothPostLoginLoadingOverlay> createState() =>
      _SmoothPostLoginLoadingOverlayState();
}

class _SmoothPostLoginLoadingOverlayState
    extends State<_SmoothPostLoginLoadingOverlay> {
  late bool _blocksInput;

  @override
  void initState() {
    super.initState();
    _blocksInput = widget.visible;
  }

  @override
  void didUpdateWidget(covariant _SmoothPostLoginLoadingOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible) _blocksInput = true;
  }

  void _onFadeEnd() {
    if (widget.visible || !_blocksInput || !mounted) return;
    setState(() => _blocksInput = false);
  }

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: Offstage(
      offstage: !widget.visible && !_blocksInput,
      child: AbsorbPointer(
        absorbing: _blocksInput,
        child: ExcludeSemantics(
          excluding: !widget.visible,
          child: TickerMode(
            enabled: _blocksInput,
            child: AnimatedOpacity(
              key: const ValueKey('post-login-loading-fade'),
              opacity: widget.visible ? 1 : 0,
              duration: TopGymMotion.duration(context, TopGymMotion.loading),
              curve: Curves.easeInOutCubic,
              onEnd: _onFadeEnd,
              child: _PostLoginLoadingScreen(visible: widget.visible),
            ),
          ),
        ),
      ),
    ),
  );
}

class _PostLoginLoadingScreen extends StatelessWidget {
  const _PostLoginLoadingScreen({required this.visible});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final english = L10n.of(context).isEnglish;
    final reduceMotion = TopGymMotion.isReduced(context);
    final primary = theme.colorScheme.primary;
    return ColoredBox(
      key: const ValueKey('post-login-loading-screen'),
      color: theme.scaffoldBackgroundColor,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topCenter,
            radius: 1.25,
            colors: [
              primary.withValues(
                alpha: theme.brightness == Brightness.dark ? .12 : .07,
              ),
              theme.scaffoldBackgroundColor,
            ],
          ),
        ),
        child: Center(
          child: AnimatedScale(
            scale: visible ? 1 : .97,
            duration: TopGymMotion.duration(context, TopGymMotion.loading),
            curve: Curves.easeInOutCubic,
            child: Semantics(
              liveRegion: true,
              label: english
                  ? 'Preparing your Logic Fit workspace'
                  : 'جارٍ تجهيز مساحة العمل في Logic Fit',
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 104,
                        height: 104,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant.withValues(
                              alpha: .55,
                            ),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: primary.withValues(alpha: .12),
                              blurRadius: 28,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (reduceMotion)
                              SizedBox.square(
                                dimension: 76,
                                child: CircularProgressIndicator(
                                  value: .28,
                                  strokeWidth: 2.8,
                                  color: primary,
                                  backgroundColor: primary.withValues(
                                    alpha: .12,
                                  ),
                                ),
                              )
                            else
                              SizedBox.square(
                                dimension: 76,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.8,
                                  color: primary,
                                  backgroundColor: primary.withValues(
                                    alpha: .12,
                                  ),
                                ),
                              ),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.asset(
                                'assets/branding/logic_fit_app_icon.png',
                                width: 48,
                                height: 48,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => Icon(
                                  Icons.fitness_center_rounded,
                                  color: primary,
                                  size: 30,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        AppBrand.name,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: .8,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        english
                            ? 'Preparing your workspace'
                            : 'جارٍ تجهيز مساحة العمل',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        english
                            ? 'Loading your workspace and opening the right screen…'
                            : 'نحمّل مساحة العمل ونفتح الشاشة المناسبة لك…',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: 188,
                        child: LinearProgressIndicator(
                          value: reduceMotion ? .28 : null,
                          minHeight: 3,
                          borderRadius: BorderRadius.circular(4),
                          color: primary,
                          backgroundColor: primary.withValues(alpha: .12),
                        ),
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

class _BranchSelectionPage extends StatelessWidget {
  const _BranchSelectionPage({
    required this.session,
    required this.branches,
    required this.selectedBranchId,
    required this.busy,
    required this.error,
    required this.onBranchSelected,
    required this.onContinue,
    required this.onCancel,
  });

  final LocalStaffSession session;
  final List<Branche> branches;
  final String? selectedBranchId;
  final bool busy;
  final String? error;
  final ValueChanged<String> onBranchSelected;
  final VoidCallback onContinue;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Image(
            image: AssetImage('assets/images/login_gym_background_v2.jpg'),
            fit: BoxFit.cover,
            semanticLabel: 'Logic Fit gym interior',
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [Color(0x280D1117), Color(0x660D1117)],
              ),
            ),
          ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Card(
                  color: colors.surface.withValues(alpha: .96),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(
                          Icons.storefront_rounded,
                          size: 42,
                          color: colors.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          L10n.tr(context, 'chooseABranch38cd78'),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          L10n.tr(
                            context,
                            'welcomeYourAccountPermissionsApplyToffb678',
                            [session.displayName],
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        RadioGroup<String>(
                          groupValue: selectedBranchId,
                          onChanged: (value) {
                            if (!busy && value != null) {
                              onBranchSelected(value);
                            }
                          },
                          child: Column(
                            children: [
                              for (final branch in branches)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: RadioListTile<String>(
                                    key: ValueKey(
                                      'login-branch-option-${branch.id}',
                                    ),
                                    value: branch.id,
                                    selected: branch.id == selectedBranchId,
                                    title: Text(
                                      branch.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      L10n.tr(context, 'branchCode86a30b', [
                                        branch.code,
                                      ]),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: BorderSide(
                                        color: branch.id == selectedBranchId
                                            ? colors.primary.withValues(
                                                alpha: .55,
                                              )
                                            : colors.outlineVariant,
                                      ),
                                    ),
                                    tileColor: colors.surface,
                                    selectedTileColor: colors.primary
                                        .withValues(alpha: .07),
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (error != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            error!,
                            key: const ValueKey('login-branch-error'),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: colors.error),
                          ),
                        ],
                        if (busy) ...[
                          const SizedBox(height: 10),
                          Text(
                            L10n.tr(context, 'openingBranchb31b13'),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                key: const ValueKey('login-branch-cancel'),
                                onPressed: busy ? null : onCancel,
                                icon: const Icon(Icons.arrow_back_rounded),
                                label: Text(
                                  L10n.tr(context, 'backToSignIn9f1666'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton.icon(
                                key: const ValueKey('login-branch-continue'),
                                onPressed: busy || selectedBranchId == null
                                    ? null
                                    : onContinue,
                                icon: busy
                                    ? const SizedBox.square(
                                        dimension: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.login_rounded),
                                label: Text(
                                  L10n.tr(context, 'enterBranche20ea0'),
                                ),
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
        ],
      ),
    );
  }
}

class _AccountLoadErrorPage extends StatelessWidget {
  const _AccountLoadErrorPage({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.storage_rounded,
                    size: 42,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    L10n.of(context).error(message),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    key: const ValueKey('login-account-load-retry'),
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(L10n.tr(context, 'retry2e47b5')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _StaffLoginPage extends StatefulWidget {
  const _StaffLoginPage({
    required this.firstSetup,
    required this.busy,
    required this.error,
    required this.backgroundImageBytes,
    required this.onSubmit,
  });
  final bool firstSetup;
  final bool busy;
  final String? error;
  final Uint8List? backgroundImageBytes;
  final Future<void> Function(
    String username,
    String displayName,
    String phone,
    String password,
  )
  onSubmit;
  @override
  State<_StaffLoginPage> createState() => _StaffLoginPageState();
}

class _StaffLoginPageState extends State<_StaffLoginPage> {
  final _username = TextEditingController();
  final _displayName = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _username.dispose();
    _displayName.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        widget.backgroundImageBytes == null
            ? const Image(
                image: AssetImage('assets/images/login_gym_background_v2.jpg'),
                fit: BoxFit.cover,
                semanticLabel:
                    '${AppBrand.name} bright and calm fitness club interior',
              )
            : Image.memory(
                widget.backgroundImageBytes!,
                fit: BoxFit.cover,
                semanticLabel: '${AppBrand.name} custom login background',
                errorBuilder: (context, error, stackTrace) => const Image(
                  image: AssetImage(
                    'assets/images/login_gym_background_v2.jpg',
                  ),
                  fit: BoxFit.cover,
                  semanticLabel:
                      '${AppBrand.name} bright and calm fitness club interior',
                ),
              ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [Color(0x180D1117), Color(0x330D1117)],
            ),
          ),
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              color: Theme.of(
                context,
              ).colorScheme.surface.withValues(alpha: .94),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Form(
                  key: _form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Image.asset(
                        'assets/branding/logic_fit_app_icon.png',
                        key: const ValueKey('login-brand-logo'),
                        height: 64,
                        width: 64,
                        fit: BoxFit.contain,
                        semanticLabel: AppBrand.name,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        AppBrand.name,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        widget.firstSetup
                            ? L10n.tr(context, 'setUpOwnerAccounta3e8a1')
                            : L10n.tr(context, 'staffSignIn94a222'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.firstSetup
                            ? L10n.tr(
                                context,
                                'createTheFirstLocalOwnerAccount9aaf84',
                              )
                            : L10n.tr(context, 'signInToContinueToLogic26e5d4'),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 22),
                      TextFormField(
                        key: const ValueKey('staff-login-username'),
                        controller: _username,
                        autofocus: true,
                        decoration: InputDecoration(
                          labelText: L10n.tr(context, 'username794f68'),
                        ),
                        validator: (value) =>
                            value == null || value.trim().length < 3
                            ? L10n.tr(context, 'enterAValidUsernameee51ab')
                            : null,
                      ),
                      if (widget.firstSetup) ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          key: const ValueKey('staff-login-display-name'),
                          controller: _displayName,
                          decoration: InputDecoration(
                            labelText: L10n.tr(context, 'displayName3caee8'),
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? L10n.tr(context, 'nameIsRequired0925fc')
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          key: const ValueKey('first-owner-phone'),
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: L10n.tr(context, 'phoneOptional'),
                            helperText: L10n.tr(
                              context,
                              'egyptianPhoneOptionalHint',
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return null;
                            }
                            return PhoneValidationService.validate(value) ==
                                    null
                                ? null
                                : L10n.tr(context, 'egyptianPhoneInvalid');
                          },
                        ),
                        const SizedBox(height: 8),
                        FormField<bool>(
                          key: const ValueKey('bootstrap-security-ack-field'),
                          initialValue: false,
                          validator: (value) => value == true
                              ? null
                              : L10n.tr(context, 'bootstrapAckRequired'),
                          builder: (field) => Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              CheckboxListTile(
                                key: const ValueKey('bootstrap-security-ack'),
                                value: field.value ?? false,
                                onChanged: (value) => field.didChange(value),
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                title: Text(
                                  L10n.tr(context, 'bootstrapCredentialNotice'),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              if (field.errorText != null)
                                Text(
                                  field.errorText!,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextFormField(
                        key: const ValueKey('staff-login-password'),
                        controller: _password,
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText: L10n.tr(context, 'password7ba22c'),
                          helperText: widget.firstSetup
                              ? L10n.tr(context, 'atLeastCharactersc995ab')
                              : null,
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return L10n.tr(context, 'passwordIsRequired0f7b7b');
                          }
                          // The 12-character minimum is a creation policy.
                          // Existing local accounts are verified against their
                          // stored hash and may predate that policy.
                          if (widget.firstSetup && value.length < 12) {
                            return L10n.tr(
                              context,
                              'passwordMustBeAtLeastCharactersa72123',
                            );
                          }
                          return null;
                        },
                      ),
                      if (widget.error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          widget.error!,
                          key: const ValueKey('login-error-message'),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      if (widget.busy) ...[
                        const SizedBox(height: 12),
                        Text(
                          L10n.tr(context, 'verifyingTheLocalAccount10bb7a'),
                          key: const ValueKey('login-progress-message'),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: widget.busy
                            ? null
                            : () {
                                if (_form.currentState!.validate()) {
                                  widget.onSubmit(
                                    _username.text,
                                    _displayName.text,
                                    _phone.text,
                                    _password.text,
                                  );
                                }
                              },
                        child: widget.busy
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                widget.firstSetup
                                    ? L10n.tr(
                                        context,
                                        'createOwnerAccountaa0f77',
                                      )
                                    : L10n.tr(context, 'signIn8c6117'),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _LoadingPage extends StatelessWidget {
  const _LoadingPage();
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _ErrorPage extends StatelessWidget {
  const _ErrorPage({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.storage_rounded, size: 48, color: Colors.orange),
            const SizedBox(height: 16),
            Text(
              L10n.tr(context, 'couldNotInitializeTheLocalDatabase7ae448'),
              style: TextStyle(fontSize: 20),
            ),
            const SizedBox(height: 8),
            SelectableText(
              L10n.of(context).error(message),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    ),
  );
}

class _GymShell extends ConsumerStatefulWidget {
  const _GymShell({required this.session, required this.onSignOut});
  final LocalStaffSession session;
  final VoidCallback onSignOut;
  @override
  ConsumerState<_GymShell> createState() => _GymShellState();
}

class _GymShellState extends ConsumerState<_GymShell> {
  late _Screen _screen;
  StoreSection _storeSection = StoreSection.dashboard;
  int _memberFilterRequest = 0;
  int _assistantRecordRequest = 0;
  AssistantRecordSelection? _assistantRecordSelection;
  String? _assistantQuickCreateActionId;
  int _assistantQuickCreateRequest = 0;
  String _requestedMemberFilter = 'all';
  final GlobalKey _dashboardAnalyticsKey = GlobalKey();
  Timer? _checkoutTimer;
  Timer? _syncTimer;
  Timer? _sessionValidationTimer;
  bool _validatingSession = false;

  @override
  void initState() {
    super.initState();
    final defaultPage = ref.read(systemSettingsProvider).defaultPageId;
    final initialRoute =
        WorkspaceLandingResolver.resolve(
          widget.session.permissionCodes,
          preferredPageId: defaultPage,
        ) ??
        AppRouteId.dashboard;
    _applyWorkspaceRoute(initialRoute);
    _checkoutTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      try {
        await ref
            .read(gymRepositoryProvider)
            .closeDueVisits(
              now: ref.read(businessClockProvider).nowUtc(),
              systemActor: 'system:auto-checkout',
            );
        _refresh();
      } catch (_) {
        // The next scheduler tick retries; durable due timestamps remain in SQLite.
      }
    });
    _syncTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      final service = ref.read(supabaseSyncServiceProvider);
      final cloudAuth = ref.read(supabaseOwnerAuthProvider);
      if (service == null || cloudAuth?.currentUser == null) return;
      try {
        ref.read(_syncUiStateProvider.notifier).update(_SyncUiState.syncing);
        final result = await service.flush();
        ref
            .read(_syncUiStateProvider.notifier)
            .update(
              result.disposition == SyncDisposition.acknowledged
                  ? _SyncUiState.idle
                  : _SyncUiState.error,
            );
        ref.invalidate(_sidebarPendingOperationsProvider);
        if (mounted && result.acknowledged > 0) _refresh();
      } catch (_) {
        ref.read(_syncUiStateProvider.notifier).update(_SyncUiState.error);
        ref.invalidate(_sidebarPendingOperationsProvider);
        // Due timestamps and outbox operations remain durable for the next retry.
      }
    });
    _sessionValidationTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _validateCurrentSession(),
    );
  }

  @override
  void didUpdateWidget(covariant _GymShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.role != widget.session.role ||
        !setEquals(
          oldWidget.session.permissionCodes,
          widget.session.permissionCodes,
        )) {
      final route = _routeForScreen();
      if (!widget.session.hasPermission(
        AppRouteRegistry.of(route).permissionCode,
      )) {
        final fallback = WorkspaceLandingResolver.resolve(
          widget.session.permissionCodes,
        );
        if (fallback != null) setState(() => _applyWorkspaceRoute(fallback));
      }
    }
  }

  void _applyWorkspaceRoute(AppRouteId route) {
    _screen = _screenForWorkspaceRoute(route);
    if (route.name.startsWith('store')) {
      _storeSection = StoreSection.values.firstWhere(
        (section) => section.key == route.name,
      );
    }
  }

  AppRouteId _routeForScreen() => switch (_screen) {
    _Screen.dashboard => AppRouteId.dashboard,
    _Screen.members =>
      _requestedMemberFilter == 'active'
          ? AppRouteId.activeSubscriptions
          : AppRouteId.members,
    _Screen.attendance => AppRouteId.attendance,
    _Screen.packages => AppRouteId.packages,
    _Screen.prices => AppRouteId.prices,
    _Screen.membershipTypes => AppRouteId.membershipTypes,
    _Screen.settings => AppRouteId.settings,
    _Screen.branches => AppRouteId.branches,
    _Screen.reports => AppRouteId.reports,
    _Screen.sessions => AppRouteId.sessions,
    _Screen.expenses => AppRouteId.expenses,
    _Screen.store => AppRouteId.values.byName(_storeSection.key),
    _Screen.usersAccess => AppRouteId.usersAccess,
    _Screen.exercises => AppRouteId.exercises,
    _Screen.muscles => AppRouteId.muscles,
    _Screen.foods => AppRouteId.foods,
    _Screen.workoutPlans => AppRouteId.workoutPlans,
    _Screen.nutritionPlans => AppRouteId.nutritionPlans,
  };

  Future<void> _validateCurrentSession() async {
    if (_validatingSession || !mounted) return;
    _validatingSession = true;
    try {
      final latest = await ref
          .read(localAuthServiceProvider)
          .currentSession(widget.session.id);
      if (!mounted) return;
      if (latest == null) {
        ref.read(staffSessionProvider.notifier).clear();
        return;
      }
      final changed =
          latest.role != widget.session.role ||
          latest.displayName != widget.session.displayName ||
          latest.mustChangePassword != widget.session.mustChangePassword ||
          !setEquals(latest.permissionCodes, widget.session.permissionCodes);
      if (!changed) return;
      if (latest.role != widget.session.role ||
          latest.mustChangePassword != widget.session.mustChangePassword) {
        try {
          await ref
              .read(branchSessionProvider.notifier)
              .refreshForCurrentUser();
        } on Object {
          if (mounted) ref.read(staffSessionProvider.notifier).clear();
          return;
        }
      }
      if (mounted) ref.read(staffSessionProvider.notifier).establish(latest);
    } on Object {
      // Temporary local read errors do not log out an otherwise valid session.
    } finally {
      _validatingSession = false;
    }
  }

  @override
  void dispose() {
    _checkoutTimer?.cancel();
    _syncTimer?.cancel();
    _sessionValidationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canManage = widget.session.hasPermission(
      AppPermissionCatalog.reportsFinancial,
    );
    final settings = ref.watch(systemSettingsProvider);
    final syncState = ref.watch(_syncUiStateProvider);
    final syncConfigured = ref.watch(supabaseSyncServiceProvider) != null;
    final canViewSync = widget.session.hasPermission(
      AppPermissionCatalog.settingsView,
    );
    final pendingOperations = canViewSync
        ? ref.watch(_sidebarPendingOperationsProvider).asData?.value
        : null;
    final syncLabel = !syncConfigured
        ? (L10n.of(context).isEnglish ? 'Local mode' : 'وضع محلي')
        : switch (syncState) {
            _SyncUiState.syncing =>
              L10n.of(context).isEnglish ? 'Syncing' : 'جارٍ المزامنة',
            _SyncUiState.error =>
              L10n.of(context).isEnglish ? 'Sync issue' : 'مشكلة مزامنة',
            _SyncUiState.idle =>
              L10n.of(context).isEnglish
                  ? 'Cloud configured'
                  : 'الاتصال السحابي مُعدّ',
          };
    final pageIdentityColor = Color(settings.primaryColor);
    final pages = <Widget>[
      TopGymPageIdentityScope(
        color: pageIdentityColor,
        child: _Dashboard(
          actorId: widget.session.id,
          canManageFinance: canManage,
          permissions: widget.session.permissionCodes,
          canCreateMember:
              widget.session.hasPermission('dashboard.addMember') &&
              widget.session.hasPermission(
                AppPermissionCatalog.membersCreate,
              ) &&
              widget.session.hasPermission(
                AppPermissionCatalog.subscriptionCreate,
              ),
          canAddSession:
              widget.session.hasPermission('dashboard.addSession') &&
              widget.session.hasPermission(AppPermissionCatalog.sessionsCreate),
          canAddExpense: widget.session.hasPermission(
            AppPermissionCatalog.expensesCreate,
          ),
          canQuickCheckIn:
              widget.session.hasPermission('dashboard.quickCheckIn') &&
              widget.session.hasPermission(
                AppPermissionCatalog.attendanceCheckIn,
              ),
          onNavigate: _selectScreen,
          onAddMember: _addMember,
          onAddExpense: _addExpense,
          analyticsKey: _dashboardAnalyticsKey,
        ),
      ),
      TopGymPageIdentityScope(
        color: pageIdentityColor,
        child: MembersScreen(
          key: const ValueKey('members-page'),
          actorId: widget.session.id,
          canManageFinance: widget.session.hasPermission(
            AppPermissionCatalog.membersPayment,
          ),
          permissions: widget.session.permissionCodes,
          defaultPageSize: settings.defaultPageSize,
          onRefresh: _refresh,
          filterRequest: _memberFilterRequest,
          requestedFilter: _requestedMemberFilter,
          assistantRecordSelection: _assistantRecordSelection,
        ),
      ),
      TopGymPageIdentityScope(
        color: pageIdentityColor,
        child: _AttendancePage(
          key: const ValueKey('attendance-page'),
          isActive: _screen == _Screen.attendance,
          onRefresh: _refresh,
          actorId: widget.session.id,
          permissions: widget.session.permissionCodes,
        ),
      ),
      TopGymPageIdentityScope(
        color: pageIdentityColor,
        child: PackagesManagementScreen(
          key: const ValueKey('packages-page'),
          actorId: widget.session.id,
          canManage: canManage,
          permissions: widget.session.permissionCodes,
          defaultPageSize: settings.defaultPageSize,
          assistantRecordSelection: _assistantRecordSelection,
          quickCreateActionId: _assistantQuickCreateActionId,
          quickCreateRequestId: _assistantQuickCreateRequest,
        ),
      ),
      TopGymPageIdentityScope(
        color: pageIdentityColor,
        child: PricingManagementScreen(
          key: const ValueKey('prices-page'),
          actorId: widget.session.id,
          canManage: canManage,
          permissions: widget.session.permissionCodes,
          defaultPageSize: settings.defaultPageSize,
          assistantRecordSelection: _assistantRecordSelection,
          quickCreateActionId: _assistantQuickCreateActionId,
          quickCreateRequestId: _assistantQuickCreateRequest,
        ),
      ),
      TopGymPageIdentityScope(
        color: pageIdentityColor,
        child: MembershipTypesManagementScreen(
          key: const ValueKey('membership-types-page'),
          actorId: widget.session.id,
          canManage: canManage,
          permissions: widget.session.permissionCodes,
          defaultPageSize: settings.defaultPageSize,
          assistantRecordSelection: _assistantRecordSelection,
          quickCreateActionId: _assistantQuickCreateActionId,
          quickCreateRequestId: _assistantQuickCreateRequest,
        ),
      ),
      TopGymPageIdentityScope(
        color: pageIdentityColor,
        child: SystemSettingsScreen(
          key: const ValueKey('system-settings-page'),
          actorId: widget.session.id,
          canManageProtected: widget.session.hasPermission(
            AppPermissionCatalog.settingsManage,
          ),
        ),
      ),
      TopGymPageIdentityScope(
        color: pageIdentityColor,
        child: BranchesScreen(
          key: const ValueKey('branches-page'),
          actorId: widget.session.id,
          role: widget.session.role,
        ),
      ),
      ReportsScreen(
        key: const ValueKey('reports-page'),
        isActive: _screen == _Screen.reports,
        actorId: widget.session.id,
        canManageFinance: widget.session.hasPermission(
          AppPermissionCatalog.reportsFinancial,
        ),
        permissions: widget.session.permissionCodes,
        assistantRecordSelection: _assistantRecordSelection,
      ),
      SessionsScreen(
        actorId: widget.session.id,
        permissions: widget.session.permissionCodes,
        isActive: _screen == _Screen.sessions,
        assistantRecordSelection: _assistantRecordSelection,
      ),
      StoreScreen(
        section: _storeSection,
        role: widget.session.role,
        permissions: widget.session.permissionCodes,
        assistantRecordSelection: _assistantRecordSelection,
        quickCreateActionId: _assistantQuickCreateActionId,
        quickCreateRequestId: _assistantQuickCreateRequest,
        isActive: _screen == _Screen.store,
      ),
      UsersAccessScreen(
        key: const ValueKey('users-access-page'),
        actor: widget.session,
        isActive: _screen == _Screen.usersAccess,
        assistantRecordSelection: _assistantRecordSelection,
      ),
      ExpensesScreen(
        key: const ValueKey('expenses-page'),
        canCreate: widget.session.hasPermission(
          AppPermissionCatalog.expensesCreate,
        ),
        canEdit: widget.session.hasPermission(
          AppPermissionCatalog.expensesEdit,
        ),
        canVoid: widget.session.hasPermission(
          AppPermissionCatalog.expensesDelete,
        ),
        assistantRecordSelection: _assistantRecordSelection,
      ),
      TrainingCatalogScreen(
        key: const ValueKey('training-exercises-page'),
        kind: TrainingCatalogKind.exercises,
        actorId: widget.session.id,
        permissions: widget.session.permissionCodes,
        assistantRecordSelection: _assistantRecordSelection,
      ),
      TrainingCatalogScreen(
        key: const ValueKey('training-muscles-page'),
        kind: TrainingCatalogKind.muscles,
        actorId: widget.session.id,
        permissions: widget.session.permissionCodes,
      ),
      TrainingCatalogScreen(
        key: const ValueKey('training-foods-page'),
        kind: TrainingCatalogKind.foods,
        actorId: widget.session.id,
        permissions: widget.session.permissionCodes,
        assistantRecordSelection: _assistantRecordSelection,
      ),
      ProgramManagementScreen(
        key: const ValueKey('workout-plans-page'),
        kind: ProgramKind.workout,
        actorId: widget.session.id,
        coachName: widget.session.displayName,
        branchId:
            ref.watch(branchSessionProvider).activeBranchId ??
            BranchBootstrap.mainId,
        permissions: widget.session.permissionCodes,
        assistantRecordSelection: _assistantRecordSelection,
        isActive: _screen == _Screen.workoutPlans,
        quickCreateActionId: _assistantQuickCreateActionId,
        quickCreateRequestId: _assistantQuickCreateRequest,
      ),
      ProgramManagementScreen(
        key: const ValueKey('nutrition-plans-page'),
        kind: ProgramKind.nutrition,
        actorId: widget.session.id,
        coachName: widget.session.displayName,
        branchId:
            ref.watch(branchSessionProvider).activeBranchId ??
            BranchBootstrap.mainId,
        permissions: widget.session.permissionCodes,
        assistantRecordSelection: _assistantRecordSelection,
        isActive: _screen == _Screen.nutritionPlans,
        quickCreateActionId: _assistantQuickCreateActionId,
        quickCreateRequestId: _assistantQuickCreateRequest,
      ),
    ];
    final authorizedPages = <Widget>[];
    for (var index = 0; index < pages.length; index++) {
      final routeId = switch (index) {
        0 => AppRouteId.dashboard,
        1 => AppRouteId.members,
        2 => AppRouteId.attendance,
        3 => AppRouteId.packages,
        4 => AppRouteId.prices,
        5 => AppRouteId.membershipTypes,
        6 => AppRouteId.settings,
        7 => AppRouteId.branches,
        8 => AppRouteId.reports,
        9 => AppRouteId.sessions,
        10 => AppRouteId.values.byName(_storeSection.key),
        11 => AppRouteId.usersAccess,
        12 => AppRouteId.expenses,
        13 => AppRouteId.exercises,
        14 => AppRouteId.muscles,
        15 => AppRouteId.foods,
        16 => AppRouteId.workoutPlans,
        17 => AppRouteId.nutritionPlans,
        _ => throw StateError('Unknown workspace page index: $index'),
      };
      authorizedPages.add(
        widget.session.hasPermission(
              AppRouteRegistry.of(routeId).permissionCode,
            )
            ? pages[index]
            : const SizedBox.shrink(),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: WorkspaceSidebarHost(
          key: const ValueKey('app-shell-layout'),
          clubName: settings.clubName,
          sidebarColor: settings.sidebarColor,
          primaryColor: settings.primaryColor,
          secondaryColor: settings.secondaryColor,
          activeRoute: _routeForScreen(),
          onSelect: _selectSidebarSection,
          permissions: widget.session.permissionCodes,
          userId: widget.session.id,
          workspaceId:
              ref.watch(branchSessionProvider).activeBranchId ??
              BranchBootstrap.mainId,
          reducedMotion: settings.reduceMotion,
          quickActions: AssistantActionRegistry.available(
            permissions: widget.session.permissionCodes,
            handlers: {
              'member.create.form': _addMember,
              'expense.create.form': _addExpense,
              'expense.edit.open': () async =>
                  _selectSidebarSection(AppRouteId.expenses.name),
              'expense.void.open': () async =>
                  _selectSidebarSection(AppRouteId.expenses.name),
              'session.create.form': _addSession,
              'sessions.price.configure.open': () async =>
                  _openSessionPriceGuide(),
              'attendance.checkin.open': () async =>
                  _selectSidebarSection('attendance'),
              'subscription.renew.open': () async =>
                  _openSubscriptionGuide('member.subscription.renew'),
              'subscription.freeze.open': () async =>
                  _openSubscriptionGuide('member.subscription.freeze'),
              'subscription.unfreeze.open': () async =>
                  _openSubscriptionGuide('member.subscription.unfreeze'),
              'subscription.cancel.open': () async =>
                  _openSubscriptionGuide('member.subscription.cancel'),
              'subscription.restore.open': () async =>
                  _openSubscriptionGuide('member.subscription.restore'),
              'workoutPlans.create.open': () async =>
                  _requestProgramQuickCreate(
                    'workoutPlans.create.open',
                    AppRouteId.workoutPlans,
                    'workout.plan.create',
                  ),
              'nutritionPlans.create.open': () async =>
                  _requestProgramQuickCreate(
                    'nutritionPlans.create.open',
                    AppRouteId.nutritionPlans,
                    'nutrition.plan.create',
                  ),
              'workoutPlans.edit.open': () async => _openProgramEditGuide(
                'workoutPlans.edit.open',
                AppRouteId.workoutPlans,
                'workout.plan.edit',
              ),
              'nutritionPlans.edit.open': () async => _openProgramEditGuide(
                'nutritionPlans.edit.open',
                AppRouteId.nutritionPlans,
                'nutrition.plan.edit',
              ),
              'workoutPlans.status.open': () async =>
                  _openProgramManagementGuide(
                    'workoutPlans.status.open',
                    AppRouteId.workoutPlans,
                    'workout.plan.status',
                  ),
              'nutritionPlans.status.open': () async =>
                  _openProgramManagementGuide(
                    'nutritionPlans.status.open',
                    AppRouteId.nutritionPlans,
                    'nutrition.plan.status',
                  ),
              'workoutPlans.archive.open': () async =>
                  _openProgramManagementGuide(
                    'workoutPlans.archive.open',
                    AppRouteId.workoutPlans,
                    'workout.plan.archive',
                  ),
              'nutritionPlans.archive.open': () async =>
                  _openProgramManagementGuide(
                    'nutritionPlans.archive.open',
                    AppRouteId.nutritionPlans,
                    'nutrition.plan.archive',
                  ),
              'workoutPlans.pdf.open': () async => _openProgramManagementGuide(
                'workoutPlans.pdf.open',
                AppRouteId.workoutPlans,
                'workout.plan.pdf',
              ),
              'nutritionPlans.pdf.open': () async =>
                  _openProgramManagementGuide(
                    'nutritionPlans.pdf.open',
                    AppRouteId.nutritionPlans,
                    'nutrition.plan.pdf',
                  ),
              'employee.create.open': () async => _openEmployeeGuide(),
              'employee.permissions.manage.open': () async =>
                  _openEmployeePermissionsGuide(),
              'employee.edit.open': () async => _openEmployeeWorkflow(
                workflowId: 'employee.account.edit',
                actionId: 'employee.edit.open',
              ),
              'employee.status.open': () async => _openEmployeeWorkflow(
                workflowId: 'employee.account.status',
                actionId: 'employee.status.open',
              ),
              'employee.password.reset.open': () async => _openEmployeeWorkflow(
                workflowId: 'employee.account.password.reset',
                actionId: 'employee.password.reset.open',
              ),
              'employee.audit.review.open': () async => _openEmployeeWorkflow(
                workflowId: 'employee.audit.review',
                actionId: 'employee.audit.review.open',
              ),
              'catalog.package.create.form': () async =>
                  _requestCatalogQuickCreate(
                    'catalog.package.create.form',
                    AppRouteId.packages,
                  ),
              'catalog.membershipType.create.form': () async =>
                  _requestCatalogQuickCreate(
                    'catalog.membershipType.create.form',
                    AppRouteId.membershipTypes,
                  ),
              'catalog.price.create.form': () async =>
                  _requestCatalogQuickCreate(
                    'catalog.price.create.form',
                    AppRouteId.prices,
                  ),
              'catalog.package.edit.open': () async => _openCatalogWorkflow(
                'catalog.package.edit.open',
                AppRouteId.packages,
              ),
              'catalog.package.status.open': () async => _openCatalogWorkflow(
                'catalog.package.status.open',
                AppRouteId.packages,
              ),
              'catalog.package.archive.open': () async => _openCatalogWorkflow(
                'catalog.package.archive.open',
                AppRouteId.packages,
              ),
              'catalog.membershipType.edit.open': () async =>
                  _openCatalogWorkflow(
                    'catalog.membershipType.edit.open',
                    AppRouteId.membershipTypes,
                  ),
              'catalog.membershipType.status.open': () async =>
                  _openCatalogWorkflow(
                    'catalog.membershipType.status.open',
                    AppRouteId.membershipTypes,
                  ),
              'catalog.membershipType.archive.open': () async =>
                  _openCatalogWorkflow(
                    'catalog.membershipType.archive.open',
                    AppRouteId.membershipTypes,
                  ),
              'catalog.price.edit.open': () async => _openCatalogWorkflow(
                'catalog.price.edit.open',
                AppRouteId.prices,
              ),
              'catalog.price.status.open': () async => _openCatalogWorkflow(
                'catalog.price.status.open',
                AppRouteId.prices,
              ),
              'catalog.price.archive.open': () async => _openCatalogWorkflow(
                'catalog.price.archive.open',
                AppRouteId.prices,
              ),
              'store.product.create.form': () async => _requestStoreQuickCreate(
                'store.product.create.form',
                AppRouteId.storeProducts,
              ),
              'store.customer.create.form': () async =>
                  _requestStoreQuickCreate(
                    'store.customer.create.form',
                    AppRouteId.storeCustomers,
                  ),
              'store.supplier.create.form': () async =>
                  _requestStoreQuickCreate(
                    'store.supplier.create.form',
                    AppRouteId.storeSuppliers,
                  ),
              'store.sale.create.form': () async => _requestStoreQuickCreate(
                'store.sale.create.form',
                AppRouteId.storeSales,
              ),
              'store.purchase.create.form': () async =>
                  _requestStoreQuickCreate(
                    'store.purchase.create.form',
                    AppRouteId.storePurchases,
                  ),
              'store.returns.open': () async =>
                  _selectSidebarSection(AppRouteId.storeReturns.name),
            },
          ),
          recordSearch: AssistantRecordSearchService(
            permissions: widget.session.permissionCodes,
            searchMembers: (query) => ref
                .read(gymRepositoryProvider)
                .readReport(
                  GymReportFilter(
                    kind: GymReportKind.members,
                    search: query,
                    pageSize: 10,
                  ),
                  actor: widget.session.id,
                ),
            searchSubscriptions: (query) async {
              final matches = await ref
                  .read(gymRepositoryProvider)
                  .searchSubscriptionsForAssistant(
                    query: query,
                    actor: widget.session.id,
                    limit: 10,
                  );
              return [
                for (final match in matches)
                  AssistantRecordResult(
                    id: match.subscription.id,
                    parentId: match.member.id,
                    entityType: 'subscription',
                    title: match.member.name,
                    subtitle:
                        '${match.subscription.planNameSnapshot} · '
                        '${match.subscription.membershipTypeNameSnapshot} · '
                        '${match.subscription.startDate}–'
                        '${match.subscription.endDateInclusive}',
                    destination: AppRouteId.activeSubscriptions,
                    categoryAr: 'اشتراك',
                    categoryEn: 'Subscription',
                  ),
              ];
            },
            searchCatalog: (query, categoryKinds) => ref
                .read(gymRepositoryProvider)
                .readReport(
                  GymReportFilter(
                    kind: GymReportKind.catalog,
                    search: query,
                    pageSize: 10,
                    catalogKinds: categoryKinds,
                  ),
                  actor: widget.session.id,
                ),
            searchTrainingLibrary: (query, entityTypes) async {
              final repository = TrainingCatalogRepository(
                ref.read(appDatabaseProvider),
                actorId: widget.session.id,
              );
              final matches = <AssistantRecordResult>[];
              if (entityTypes.contains('exercise')) {
                for (final item in await repository.searchExercises(
                  query,
                  limit: 10,
                )) {
                  matches.add(
                    AssistantRecordResult(
                      id: item.id,
                      entityType: 'exercise',
                      title: item.nameAr,
                      subtitle: [item.category, item.equipment]
                          .whereType<String>()
                          .where((part) => part.trim().isNotEmpty)
                          .join(' · '),
                      destination: AppRouteId.exercises,
                      categoryAr: '\u062a\u0645\u0631\u064a\u0646',
                      categoryEn: 'Exercise',
                    ),
                  );
                }
              }
              if (entityTypes.contains('food')) {
                for (final item in await repository.searchFoods(
                  query,
                  limit: 10,
                )) {
                  matches.add(
                    AssistantRecordResult(
                      id: item.id,
                      entityType: 'food',
                      title: item.nameAr,
                      subtitle: item.category ?? '',
                      destination: AppRouteId.foods,
                      categoryAr: '\u0637\u0639\u0627\u0645',
                      categoryEn: 'Food',
                    ),
                  );
                }
              }
              return matches;
            },
            searchExpenses: (query) async {
              final page = await ref
                  .read(expensesRepositoryProvider)
                  .list(search: query, status: '', pageSize: 10);
              return [
                for (final item in page.rows)
                  AssistantRecordResult(
                    id: item.id,
                    entityType: 'expense',
                    title: item.description,
                    subtitle: item.method,
                    destination: AppRouteId.expenses,
                    categoryAr: '\u0645\u0635\u0631\u0648\u0641',
                    categoryEn: 'Expense',
                  ),
              ];
            },
            searchReports: (query, kinds) async {
              final repository = ref.read(gymRepositoryProvider);
              final reports = await Future.wait([
                for (final kind in GymReportKind.values)
                  if (kinds.contains(kind))
                    repository.readReport(
                      GymReportFilter(kind: kind, search: query, pageSize: 10),
                      actor: widget.session.id,
                    ),
              ]);
              return [
                for (final report in reports)
                  for (final row in report.rows)
                    if (row.cells.isNotEmpty)
                      AssistantRecordResult(
                        id: row.id,
                        entityType: 'report:${report.filter.kind.name}',
                        title: row.cells.first,
                        subtitle: row.cells.length > 1 ? row.cells[1] : '',
                        destination: AppRouteId.reports,
                        categoryAr: switch (report.filter.kind) {
                          GymReportKind.subscriptions =>
                            '\u0627\u0634\u062a\u0631\u0627\u0643',
                          GymReportKind.collections =>
                            '\u062a\u062d\u0635\u064a\u0644',
                          GymReportKind.refunds =>
                            '\u0627\u0633\u062a\u0631\u062f\u0627\u062f',
                          GymReportKind.adjustments =>
                            '\u062a\u0633\u0648\u064a\u0629',
                          GymReportKind.balances =>
                            '\u0645\u0633\u062a\u062d\u0642',
                          GymReportKind.freezes =>
                            '\u062a\u062c\u0645\u064a\u062f',
                          GymReportKind.attendance =>
                            '\u062d\u0636\u0648\u0631',
                          GymReportKind.sessions => '\u062d\u0635\u0629',
                          _ => '\u0633\u062c\u0644',
                        },
                        categoryEn: report.filter.kind.name,
                        reportKind: report.filter.kind,
                      ),
              ];
            },
            searchPrograms: (query, programTypes) async {
              final repository = ProgramRepository(
                ref.read(appDatabaseProvider),
                actorId: widget.session.id,
                branchId:
                    ref.read(branchSessionProvider).activeBranchId ??
                    BranchBootstrap.mainId,
              );
              final matches = <AssistantRecordResult>[];
              if (programTypes.contains('workoutPlan')) {
                for (final plan in (await repository.listWorkoutPlans(
                  query: query,
                )).take(10)) {
                  matches.add(
                    AssistantRecordResult(
                      id: plan.id,
                      entityType: 'workoutPlan',
                      title: plan.title,
                      subtitle: plan.status,
                      destination: AppRouteId.workoutPlans,
                      categoryAr:
                          '\u0628\u0631\u0646\u0627\u0645\u062c \u062a\u062f\u0631\u064a\u0628',
                      categoryEn: 'Workout plan',
                    ),
                  );
                }
              }
              if (programTypes.contains('nutritionPlan')) {
                for (final plan in (await repository.listNutritionPlans(
                  query: query,
                )).take(10)) {
                  matches.add(
                    AssistantRecordResult(
                      id: plan.id,
                      entityType: 'nutritionPlan',
                      title: plan.title,
                      subtitle: plan.status,
                      destination: AppRouteId.nutritionPlans,
                      categoryAr:
                          '\u0628\u0631\u0646\u0627\u0645\u062c \u063a\u0630\u0627\u0626\u064a',
                      categoryEn: 'Nutrition plan',
                    ),
                  );
                }
              }
              return matches;
            },
            searchEmployees: (query) async {
              if (widget.session.role != StaffRole.owner) {
                return const <AssistantRecordResult>[];
              }
              final users = await ref
                  .read(usersAccessRepositoryProvider)
                  .searchAccounts(
                    actorId: widget.session.id,
                    query: query,
                    limit: 10,
                  );
              return [
                for (final user in users)
                  AssistantRecordResult(
                    id: user.id,
                    entityType: 'employee',
                    title: user.displayName,
                    subtitle: user.role,
                    destination: AppRouteId.usersAccess,
                    categoryAr: '\u0645\u0648\u0638\u0641',
                    categoryEn: 'Employee',
                  ),
              ];
            },
            searchSessionPrices: (query) async {
              final normalized = NavigationService.normalize(query);
              final prices = await ref
                  .read(sessionsRepositoryProvider)
                  .prices();
              return [
                for (final row in prices)
                  if (row['price_id'] is String &&
                      row['price_minor'] is int &&
                      NavigationService.normalize(
                        '${row['plan_name']}',
                      ).contains(normalized))
                    AssistantRecordResult(
                      id: row['price_id'] as String,
                      entityType: 'sessionPrice',
                      title: '${row['plan_name']}',
                      subtitle: GymReport.money(row['price_minor'] as int),
                      destination: AppRouteId.sessions,
                      categoryAr: '\u0633\u0639\u0631 \u062d\u0635\u0629',
                      categoryEn: 'Session price',
                    ),
              ].take(10).toList(growable: false);
            },
            searchStore: (query, entityTypes) async {
              final repository = ref.read(storeRepositoryProvider);
              final matches = <AssistantRecordResult>[];
              if (entityTypes.contains('storeProduct')) {
                for (final row in await repository.products(
                  search: query,
                  limit: 5,
                )) {
                  final name = '${row['name_ar'] ?? ''}'.trim();
                  if (name.isEmpty) continue;
                  matches.add(
                    AssistantRecordResult(
                      id: row['id'] as String,
                      entityType: 'storeProduct',
                      title: name,
                      subtitle: [row['brand'], row['code']]
                          .whereType<String>()
                          .where((value) => value.trim().isNotEmpty)
                          .join(' · '),
                      destination: AppRouteId.storeProducts,
                      categoryAr:
                          '\u0645\u0646\u062a\u062c \u0645\u062a\u062c\u0631',
                      categoryEn: 'Store product',
                    ),
                  );
                }
              }
              for (final entry in [
                (
                  type: 'storeCustomer',
                  partyKind: 'customer',
                  route: AppRouteId.storeCustomers,
                  categoryAr:
                      '\u0639\u0645\u064a\u0644 \u0645\u062a\u062c\u0631',
                  categoryEn: 'Store customer',
                ),
                (
                  type: 'storeSupplier',
                  partyKind: 'supplier',
                  route: AppRouteId.storeSuppliers,
                  categoryAr: '\u0645\u0648\u0631\u062f',
                  categoryEn: 'Supplier',
                ),
              ]) {
                if (!entityTypes.contains(entry.type)) continue;
                for (final row in await repository.parties(
                  entry.partyKind,
                  search: query,
                  limit: 5,
                )) {
                  matches.add(
                    AssistantRecordResult(
                      id: row['id'] as String,
                      entityType: entry.type,
                      title: '${row['name'] ?? ''}',
                      subtitle: '${row['phone'] ?? ''}',
                      destination: entry.route,
                      categoryAr: entry.categoryAr,
                      categoryEn: entry.categoryEn,
                    ),
                  );
                }
              }
              for (final entry in [
                (
                  type: 'storeSale',
                  kind: 'sale',
                  route: AppRouteId.storeSales,
                  categoryAr:
                      '\u0641\u0627\u062a\u0648\u0631\u0629 \u0628\u064a\u0639',
                  categoryEn: 'Store sale',
                ),
                (
                  type: 'storePurchase',
                  kind: 'purchase',
                  route: AppRouteId.storePurchases,
                  categoryAr:
                      '\u0641\u0627\u062a\u0648\u0631\u0629 \u0634\u0631\u0627\u0621',
                  categoryEn: 'Store purchase',
                ),
                (
                  type: 'storeReturn',
                  kind: 'sale_return',
                  route: AppRouteId.storeReturns,
                  categoryAr: '\u0645\u0631\u062a\u062c\u0639',
                  categoryEn: 'Store return',
                ),
                (
                  type: 'storeReturn',
                  kind: 'purchase_return',
                  route: AppRouteId.storeReturns,
                  categoryAr: '\u0645\u0631\u062a\u062c\u0639',
                  categoryEn: 'Store return',
                ),
              ]) {
                if (!entityTypes.contains(entry.type)) continue;
                for (final row in await repository.documents(
                  kind: entry.kind,
                  search: query,
                  limit: 5,
                )) {
                  final number = '${row['number'] ?? ''}';
                  final party = '${row['party_name'] ?? ''}'.trim();
                  matches.add(
                    AssistantRecordResult(
                      id: row['id'] as String,
                      entityType: entry.type,
                      title: '#$number${party.isEmpty ? '' : ' · $party'}',
                      subtitle: '${row['status'] ?? ''}',
                      destination: entry.route,
                      categoryAr: entry.categoryAr,
                      categoryEn: entry.categoryEn,
                    ),
                  );
                }
              }
              return matches;
            },
          ).search,
          onOpenRecord: _openAssistantRecord,
          syncStatusLabel: canViewSync ? syncLabel : null,
          pendingSyncOperations: pendingOperations,
          onOpenSyncStatus: canViewSync
              ? () => _selectSidebarSection('settings')
              : null,
          child: Column(
            children: [
              _TopAppHeader(
                currentUser: widget.session.displayName,
                currentUserPhotoPath: widget.session.photoPath,
                userId: widget.session.id,
                role: widget.session.role,
                navbarColor: settings.navbarColor,
                sidebarColor: settings.sidebarColor,
                onSelectScreen: _selectScreen,
                onRefresh: _refresh,
                onThemeToggle: () => _toggleTheme(Theme.of(context).brightness),
                onSignOut: widget.onSignOut,
              ),
              Expanded(
                child: TopGymMotionStack(
                  index: _screen.index,
                  routeIdentity: AppRouteRegistry.of(
                    _routeForScreen(),
                  ).routeName,
                  children: authorizedPages,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _selectScreen(_Screen screen) {
    final routeId = switch (screen) {
      _Screen.dashboard => AppRouteId.dashboard,
      _Screen.members => AppRouteId.members,
      _Screen.attendance => AppRouteId.attendance,
      _Screen.packages => AppRouteId.packages,
      _Screen.prices => AppRouteId.prices,
      _Screen.membershipTypes => AppRouteId.membershipTypes,
      _Screen.settings => AppRouteId.settings,
      _Screen.branches => AppRouteId.branches,
      _Screen.reports => AppRouteId.reports,
      _Screen.sessions => AppRouteId.sessions,
      _Screen.expenses => AppRouteId.expenses,
      _Screen.store => AppRouteId.values.byName(_storeSection.key),
      _Screen.usersAccess => AppRouteId.usersAccess,
      _Screen.exercises => AppRouteId.exercises,
      _Screen.muscles => AppRouteId.muscles,
      _Screen.foods => AppRouteId.foods,
      _Screen.workoutPlans => AppRouteId.workoutPlans,
      _Screen.nutritionPlans => AppRouteId.nutritionPlans,
    };
    final route = AppRouteRegistry.of(routeId);
    if (!widget.session.hasPermission(route.permissionCode)) return;
    setState(() {
      _screen = screen;
      if (screen == _Screen.members) {
        _requestedMemberFilter = 'all';
        _memberFilterRequest++;
      }
    });
  }

  void _requestStoreQuickCreate(String actionId, AppRouteId destination) {
    final action = AssistantActionRegistry.definitions
        .where((entry) => entry.id == actionId)
        .firstOrNull;
    final route = AppRouteRegistry.of(destination);
    if (action == null ||
        !widget.session.hasPermission(route.permissionCode) ||
        !action.requiredPermissions.every(widget.session.hasPermission)) {
      return;
    }
    setState(() {
      _storeSection = StoreSection.values.firstWhere(
        (section) => section.key == destination.name,
      );
      _screen = _Screen.store;
      _assistantQuickCreateActionId = actionId;
      _assistantQuickCreateRequest++;
    });
  }

  void _requestCatalogQuickCreate(String actionId, AppRouteId destination) {
    final action = AssistantActionRegistry.definitions
        .where((entry) => entry.id == actionId)
        .firstOrNull;
    final route = AppRouteRegistry.of(destination);
    if (action == null ||
        !widget.session.hasPermission(route.permissionCode) ||
        !action.requiredPermissions.every(widget.session.hasPermission)) {
      return;
    }
    setState(() {
      _screen = _screenForWorkspaceRoute(destination);
      _assistantQuickCreateActionId = actionId;
      _assistantQuickCreateRequest++;
    });
  }

  void _openCatalogWorkflow(String actionId, AppRouteId destination) {
    final action = AssistantActionRegistry.definitions
        .where((entry) => entry.id == actionId)
        .firstOrNull;
    final workflowId = action?.workflowId;
    final workflow = workflowId == null
        ? null
        : GuidedWorkflowRegistry.workflows
              .where((entry) => entry.id == workflowId)
              .firstOrNull;
    final route = AppRouteRegistry.of(destination);
    if (action == null ||
        workflow == null ||
        !widget.session.hasPermission(route.permissionCode) ||
        !action.requiredPermissions.every(widget.session.hasPermission) ||
        !workflow.requiredPermissions.every(widget.session.hasPermission)) {
      return;
    }
    AssistantWorkflowRuntime.session.start(workflow);
    _selectSidebarSection(route.sidebarKey);
  }

  void _requestProgramQuickCreate(
    String actionId,
    AppRouteId destination,
    String workflowId,
  ) {
    final action = AssistantActionRegistry.definitions
        .where((entry) => entry.id == actionId)
        .firstOrNull;
    final workflow = GuidedWorkflowRegistry.workflows
        .where((entry) => entry.id == workflowId)
        .firstOrNull;
    final route = AppRouteRegistry.of(destination);
    if (action == null ||
        workflow == null ||
        !widget.session.hasPermission(route.permissionCode) ||
        !action.requiredPermissions.every(widget.session.hasPermission) ||
        !workflow.requiredPermissions.every(widget.session.hasPermission)) {
      return;
    }
    AssistantWorkflowRuntime.session.start(workflow);
    setState(() {
      _screen = _screenForWorkspaceRoute(destination);
      _assistantQuickCreateActionId = actionId;
      _assistantQuickCreateRequest++;
    });
  }

  void _openProgramEditGuide(
    String actionId,
    AppRouteId destination,
    String workflowId,
  ) {
    final action = AssistantActionRegistry.definitions
        .where((entry) => entry.id == actionId)
        .firstOrNull;
    final workflow = GuidedWorkflowRegistry.workflows
        .where((entry) => entry.id == workflowId)
        .firstOrNull;
    final route = AppRouteRegistry.of(destination);
    if (action == null ||
        workflow == null ||
        !widget.session.hasPermission(route.permissionCode) ||
        !action.requiredPermissions.every(widget.session.hasPermission) ||
        !workflow.requiredPermissions.every(widget.session.hasPermission)) {
      return;
    }
    AssistantWorkflowRuntime.session.start(workflow);
    setState(() => _screen = _screenForWorkspaceRoute(destination));
  }

  void _openProgramManagementGuide(
    String actionId,
    AppRouteId destination,
    String workflowId,
  ) {
    final action = AssistantActionRegistry.definitions
        .where((entry) => entry.id == actionId)
        .firstOrNull;
    final workflow = GuidedWorkflowRegistry.workflows
        .where((entry) => entry.id == workflowId)
        .firstOrNull;
    final route = AppRouteRegistry.of(destination);
    if (action == null ||
        workflow == null ||
        !widget.session.hasPermission(route.permissionCode) ||
        !action.requiredPermissions.every(widget.session.hasPermission) ||
        !workflow.requiredPermissions.every(widget.session.hasPermission)) {
      return;
    }
    AssistantWorkflowRuntime.session.start(workflow);
    setState(() => _screen = _screenForWorkspaceRoute(destination));
  }

  void _openSubscriptionGuide(String workflowId) {
    final workflow = GuidedWorkflowRegistry.workflows
        .where((entry) => entry.id == workflowId)
        .firstOrNull;
    final actionId = switch (workflowId) {
      'member.subscription.renew' => 'subscription.renew.open',
      'member.subscription.freeze' => 'subscription.freeze.open',
      'member.subscription.unfreeze' => 'subscription.unfreeze.open',
      'member.subscription.cancel' => 'subscription.cancel.open',
      'member.subscription.restore' => 'subscription.restore.open',
      _ => null,
    };
    final action = AssistantActionRegistry.definitions
        .where((entry) => entry.id == actionId)
        .firstOrNull;
    final route = AppRouteRegistry.of(AppRouteId.members);
    if (workflow == null ||
        action == null ||
        !widget.session.hasPermission(route.permissionCode) ||
        !action.requiredPermissions.every(widget.session.hasPermission) ||
        !workflow.requiredPermissions.every(widget.session.hasPermission)) {
      return;
    }
    AssistantWorkflowRuntime.session.start(workflow);
    _selectScreen(_Screen.members);
  }

  void _openEmployeeGuide() {
    _openEmployeeWorkflow(
      workflowId: 'employee.account.create',
      actionId: 'employee.create.open',
    );
  }

  void _openEmployeePermissionsGuide() {
    _openEmployeeWorkflow(
      workflowId: 'employee.permissions.update',
      actionId: 'employee.permissions.manage.open',
    );
  }

  void _openEmployeeWorkflow({
    required String workflowId,
    required String actionId,
  }) {
    const routeId = AppRouteId.usersAccess;
    final route = AppRouteRegistry.of(routeId);
    final workflow = GuidedWorkflowRegistry.workflows
        .where((entry) => entry.id == workflowId)
        .firstOrNull;
    final action = AssistantActionRegistry.definitions
        .where((entry) => entry.id == actionId)
        .firstOrNull;
    if (widget.session.role != StaffRole.owner ||
        workflow == null ||
        action == null ||
        !widget.session.hasPermission(route.permissionCode) ||
        !action.requiredPermissions.every(widget.session.hasPermission) ||
        !workflow.requiredPermissions.every(widget.session.hasPermission)) {
      return;
    }
    AssistantWorkflowRuntime.session.start(workflow);
    _selectScreen(_Screen.usersAccess);
  }

  void _openSessionPriceGuide() {
    final action = AssistantActionRegistry.definitions
        .where((entry) => entry.id == 'sessions.price.configure.open')
        .firstOrNull;
    final workflow = GuidedWorkflowRegistry.workflows
        .where((entry) => entry.id == 'sessions.price.configure')
        .firstOrNull;
    final route = AppRouteRegistry.of(AppRouteId.sessions);
    if (action == null ||
        workflow == null ||
        !widget.session.hasPermission(route.permissionCode) ||
        !action.requiredPermissions.every(widget.session.hasPermission) ||
        !workflow.requiredPermissions.every(widget.session.hasPermission)) {
      return;
    }
    _selectSidebarSection(AppRouteId.sessions.name);
    AssistantWorkflowRuntime.session.start(workflow);
  }

  void _selectSidebarSection(String id) {
    final route = AppRouteRegistry.byLegacyId(id);
    if (!widget.session.hasPermission(route.permissionCode)) return;
    switch (route.id) {
      case AppRouteId.storeDashboard:
      case AppRouteId.storeProducts:
      case AppRouteId.storeSales:
      case AppRouteId.storePurchases:
      case AppRouteId.storeSuppliers:
      case AppRouteId.storeInventory:
      case AppRouteId.storeCustomers:
      case AppRouteId.storeReturns:
      case AppRouteId.storeReports:
        setState(() {
          _storeSection = StoreSection.values.firstWhere(
            (s) => s.key == route.id.name,
          );
          _screen = _Screen.store;
        });
      case AppRouteId.dashboard:
        _selectScreen(_Screen.dashboard);
      case AppRouteId.members:
        _selectScreen(_Screen.members);
      case AppRouteId.attendance:
        _selectScreen(_Screen.attendance);
      case AppRouteId.packages:
        _selectScreen(_Screen.packages);
      case AppRouteId.prices:
        _selectScreen(_Screen.prices);
      case AppRouteId.membershipTypes:
        _selectScreen(_Screen.membershipTypes);
      case AppRouteId.activeSubscriptions:
        setState(() {
          _screen = _Screen.members;
          _requestedMemberFilter = 'active';
          _memberFilterRequest++;
        });
      case AppRouteId.sessions:
        _selectScreen(_Screen.sessions);
      case AppRouteId.expenses:
        _selectScreen(_Screen.expenses);
      case AppRouteId.reports:
        _selectScreen(_Screen.reports);
      case AppRouteId.settings:
        _selectScreen(_Screen.settings);
      case AppRouteId.branches:
        _selectScreen(_Screen.branches);
      case AppRouteId.usersAccess:
        _selectScreen(_Screen.usersAccess);
      case AppRouteId.exercises:
        _selectScreen(_Screen.exercises);
      case AppRouteId.muscles:
        _selectScreen(_Screen.muscles);
      case AppRouteId.foods:
        _selectScreen(_Screen.foods);
      case AppRouteId.workoutPlans:
        _selectScreen(_Screen.workoutPlans);
      case AppRouteId.nutritionPlans:
        _selectScreen(_Screen.nutritionPlans);
    }
  }

  void _openAssistantRecord(AssistantRecordResult record) {
    final route = AppRouteRegistry.of(record.destination);
    if (!widget.session.hasPermission(route.permissionCode)) return;
    final reportKind = record.reportKind;
    if (reportKind != null) {
      final requiredPermission = switch (reportKind) {
        GymReportKind.attendance => AppPermissionCatalog.attendanceView,
        GymReportKind.sessions => AppPermissionCatalog.sessionsView,
        GymReportKind.freezes => AppPermissionCatalog.membersView,
        GymReportKind.subscriptions ||
        GymReportKind.collections ||
        GymReportKind.refunds ||
        GymReportKind.adjustments ||
        GymReportKind.balances => AppPermissionCatalog.reportsFinancial,
        _ => AppPermissionCatalog.reportsView,
      };
      if (!widget.session.hasPermission(requiredPermission)) return;
    }
    if (record.entityType == 'employee' &&
        widget.session.role != StaffRole.owner) {
      return;
    }
    final entityPermissions = switch (record.entityType) {
      'subscription' => {
        AppPermissionCatalog.subscriptionsView,
        AppPermissionCatalog.membersDetails,
      },
      'storeProduct' || 'storeCustomer' => const <String>{},
      'storeSupplier' => {AppPermissionCatalog.storePurchases},
      'storeSale' => {AppPermissionCatalog.storeSales},
      'storePurchase' => {
        AppPermissionCatalog.storePurchases,
        AppPermissionCatalog.storeReports,
      },
      'storeReturn' => {
        AppPermissionCatalog.storeReturns,
        AppPermissionCatalog.storeReports,
      },
      _ => null,
    };
    if (entityPermissions != null &&
        !entityPermissions.every(widget.session.hasPermission)) {
      return;
    }
    final expectedRoute =
        record.reportKind != null &&
            record.entityType == 'report:${record.reportKind!.name}'
        ? AppRouteId.reports
        : switch (record.entityType) {
            'member' => AppRouteId.members,
            'subscription' => AppRouteId.activeSubscriptions,
            'plan' => AppRouteId.packages,
            'type' => AppRouteId.membershipTypes,
            'price' => AppRouteId.prices,
            'exercise' => AppRouteId.exercises,
            'food' => AppRouteId.foods,
            'expense' => AppRouteId.expenses,
            'workoutPlan' => AppRouteId.workoutPlans,
            'nutritionPlan' => AppRouteId.nutritionPlans,
            'employee' => AppRouteId.usersAccess,
            'sessionPrice' => AppRouteId.sessions,
            'storeProduct' => AppRouteId.storeProducts,
            'storeCustomer' => AppRouteId.storeCustomers,
            'storeSupplier' => AppRouteId.storeSuppliers,
            'storeSale' => AppRouteId.storeSales,
            'storePurchase' => AppRouteId.storePurchases,
            'storeReturn' => AppRouteId.storeReturns,
            _ => null,
          };
    if (expectedRoute == null || expectedRoute != record.destination) return;
    // Search uses fresh repository queries while screens may still hold a
    // previously loaded Riverpod snapshot. Invalidate the destination's
    // existing list providers before asking that screen to select a stable
    // record ID, otherwise a recently added or changed record can appear as
    // unavailable until a manual refresh.
    switch (record.entityType) {
      case 'member':
        ref.invalidate(_membersProvider);
        ref.invalidate(memberSummariesProvider);
        break;
      case 'subscription':
        ref.invalidate(_membersProvider);
        ref.invalidate(memberSummariesProvider);
        break;
      case 'plan':
        ref.invalidate(packagesProvider);
        break;
      case 'type':
        ref.invalidate(membershipTypesProvider);
        break;
      case 'price':
        ref.invalidate(packagePricesProvider);
        break;
      default:
        break;
    }
    setState(() {
      _assistantRecordSelection = AssistantRecordSelection(
        id: record.id,
        entityType: record.entityType,
        parentId: record.parentId,
        requestId: ++_assistantRecordRequest,
        reportKind: record.reportKind,
      );
    });
    _selectSidebarSection(route.sidebarKey);
  }

  void _refresh() {
    ref.invalidate(_sidebarPendingOperationsProvider);
    final clock = ref.read(businessClockProvider);
    ref.invalidate(
      dashboardSummaryProvider(dateOnly(clock.cairoDate(clock.nowUtc()))),
    );
    ref.invalidate(_membersProvider);
    ref.invalidate(_attendanceProvider);
    ref.invalidate(memberSummariesProvider);
    ref.invalidate(dashboardAnalyticsProvider);
    ref.invalidate(packagesProvider);
    ref.invalidate(membershipTypesProvider);
    ref.invalidate(packagePricesProvider);
    ref.invalidate(expensesRepositoryProvider);
  }

  Future<void> _addMember() async {
    if (!widget.session.hasPermission('dashboard.addMember') ||
        !widget.session.hasPermission(AppPermissionCatalog.membersCreate) ||
        !widget.session.hasPermission(
          AppPermissionCatalog.subscriptionCreate,
        )) {
      return;
    }
    final result = await showMemberRegistrationDialog(
      context,
      repository: ref.read(gymRepositoryProvider),
      actorId: widget.session.id,
      canManageFinance: widget.session.hasPermission(
        AppPermissionCatalog.membersPayment,
      ),
      permissions: widget.session.permissionCodes,
      clock: ref.read(businessClockProvider),
    );
    if (!mounted || result == null) return;
    _refresh();
    TopGymNotification.show(
      context,
      L10n.t('memberRegistered936ee9', [result.memberCode]),
      type: TopGymNotificationType.success,
    );
  }

  Future<void> _addExpense() async {
    if (!widget.session.hasPermission(AppPermissionCatalog.expensesView) ||
        !widget.session.hasPermission(AppPermissionCatalog.expensesCreate)) {
      return;
    }
    AssistantWorkflowRuntime.session.completeEvent('expense.registration.open');
    final saved = await showExpenseFormDialog(
      context,
      repository: ref.read(expensesRepositoryProvider),
    );
    if (!mounted || saved != true) return;
    AssistantWorkflowRuntime.session.completeEvent(
      'expense.registration.saved',
    );
    _refresh();
    TopGymNotification.show(
      context,
      L10n.tr(context, 'expenseSaved'),
      type: TopGymNotificationType.success,
    );
  }

  Future<void> _addSession() async {
    if (!widget.session.hasPermission('dashboard.addSession') ||
        !widget.session.hasPermission(AppPermissionCatalog.sessionsCreate)) {
      return;
    }
    AssistantWorkflowRuntime.session.completeEvent('session.registration.open');
    final saved = await showQuickSession(
      context,
      ref.read(sessionsRepositoryProvider),
    );
    if (!mounted || saved != true) return;
    _refresh();
    TopGymNotification.show(context, L10n.tr(context, 'sessionSaved'));
  }

  Future<void> _toggleTheme(Brightness effectiveBrightness) async {
    final current = ref.read(themeModeProvider);
    final currentlyDark =
        current == ThemeMode.dark ||
        (current == ThemeMode.system && effectiveBrightness == Brightness.dark);
    final mode = currentlyDark ? ThemeMode.light : ThemeMode.dark;
    final settings = ref
        .read(systemSettingsProvider)
        .copyWith(themeMode: mode.name);
    ref.read(systemSettingsProvider.notifier).preview(settings);
    try {
      await ref
          .read(systemSettingsProvider.notifier)
          .save(actorId: widget.session.id, value: settings);
    } on Object {
      // Theme remains usable for this session if local persistence fails.
    }
  }
}

class _TopAppHeader extends ConsumerWidget {
  const _TopAppHeader({
    required this.currentUser,
    required this.currentUserPhotoPath,
    required this.userId,
    required this.role,
    required this.navbarColor,
    required this.sidebarColor,
    required this.onSelectScreen,
    required this.onRefresh,
    required this.onThemeToggle,
    required this.onSignOut,
  });

  final String currentUser;
  final String? currentUserPhotoPath;
  final String userId;
  final StaffRole role;
  final int navbarColor;
  final int sidebarColor;
  final ValueChanged<_Screen> onSelectScreen;
  final VoidCallback onRefresh;
  final VoidCallback onThemeToggle;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final surface = navbarColor != 0
        ? Color(navbarColor)
        : sidebarColor != 0
        ? Color(sidebarColor)
        : theme.colorScheme.surface;
    final foreground = surface.computeLuminance() > .48
        ? TopGymColors.lightText
        : TopGymColors.darkText;
    final themed = theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        surface: surface,
        onSurface: foreground,
        onSurfaceVariant: foreground.withValues(alpha: .76),
        outlineVariant: foreground.withValues(alpha: .14),
      ),
    );
    return Theme(
      data: themed,
      child: WorkspaceHeader(
        currentUser: currentUser,
        currentUserPhotoPath: currentUserPhotoPath,
        locale: ref.watch(systemSettingsProvider).locale,
        branchBuilder: (compact) => _BranchWorkspacePicker(
          userId: userId,
          compact: compact,
          onManageBranches: () => onSelectScreen(_Screen.branches),
        ),
        syncBuilder: (compact) => _SyncStatusBadge(compact: compact),
        onLocaleChanged: (locale) async {
          if (locale == ref.read(systemSettingsProvider).locale) return;
          try {
            // Preserve unsaved settings drafts: start from saved preferences.
            final saved = await ref
                .read(systemSettingsRepositoryProvider)
                .load();
            await ref
                .read(systemSettingsProvider.notifier)
                .save(
                  actorId: userId,
                  value: saved.copyWith(locale: locale),
                );
          } catch (error) {
            if (context.mounted) {
              TopGymNotification.show(
                context,
                L10n.tr(context, 'couldNotChangeLanguage5d15db', [
                  L10n.of(context).error(error),
                ]),
                type: TopGymNotificationType.error,
              );
            }
          }
        },
        onThemeToggle: onThemeToggle,
        onProfile: () => showMyProfileDialog(
          context: context,
          ref: ref,
          actor: LocalStaffSession(
            id: userId,
            username: '',
            displayName: currentUser,
            role: role,
            photoPath: currentUserPhotoPath,
          ),
          onUpdated: (updated) =>
              ref.read(staffSessionProvider.notifier).establish(updated),
        ),
        onRefresh: onRefresh,
        onSignOut: onSignOut,
        compactNavigation: MediaQuery.sizeOf(context).width < 720
            ? PopupMenuButton<_Screen>(
                key: const ValueKey('compact-navigation-menu'),
                tooltip: L10n.tr(context, 'navigateScreens5b2305'),
                onSelected: onSelectScreen,
                itemBuilder: (context) => [
                  for (final screen in _Screen.values)
                    PopupMenuItem(
                      value: screen,
                      child: Text(topGymRouteLabel(context, screen.name)),
                    ),
                ],
                padding: EdgeInsets.zero,
                child: const SizedBox.square(
                  dimension: TopGymShellMetrics.headerActionSize,
                  child: Center(
                    child: Icon(
                      Icons.grid_view_rounded,
                      size: TopGymShellMetrics.headerIconSize,
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

class _BranchWorkspacePicker extends ConsumerWidget {
  const _BranchWorkspacePicker({
    required this.userId,
    required this.compact,
    required this.onManageBranches,
  });

  final String userId;
  final bool compact;
  final VoidCallback onManageBranches;
  static const _manageBranches = 'action:manage-branches';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(branchSessionProvider);
    final branch = session.activeBranch;
    final foreground = Theme.of(context).colorScheme.onSurface;
    if (branch == null) {
      return Tooltip(
        message: session.error ?? 'Loading branch access for $userId',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Icon(
            session.isLoading
                ? Icons.sync_rounded
                : Icons.store_mall_directory_outlined,
            size: 20,
            color: foreground.withValues(alpha: .75),
          ),
        ),
      );
    }
    return PopupMenuButton<String>(
      key: const ValueKey('active-branch-picker'),
      tooltip: L10n.tr(context, 'activeBranch196287'),
      initialValue: session.activeBranchId,
      onSelected: (id) async {
        if (id == _manageBranches) {
          onManageBranches();
          return;
        }
        try {
          await ref.read(branchSessionProvider.notifier).select(id);
        } on Object catch (error) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  L10n.tr(context, 'couldNotSwitchBranchda8f26', [
                    L10n.of(context).error(error),
                  ]),
                ),
              ),
            );
          }
        }
      },
      itemBuilder: (context) => [
        for (final item in session.branches)
          PopupMenuItem<String>(
            value: item.id,
            child: Row(
              children: [
                Icon(
                  item.id == session.activeBranchId
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(item.name, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          key: const ValueKey('branch-picker-manage'),
          value: _manageBranches,
          child: Row(
            children: [
              const Icon(Icons.account_tree_outlined, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text(L10n.tr(context, 'manageBranchesSectionsc5c9c5')),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        constraints: BoxConstraints(maxWidth: compact ? 36 : 230),
        height: TopGymShellMetrics.headerActionSize,
        padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(TopGymRadius.small),
          border: Border.all(color: foreground.withValues(alpha: .12)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.storefront_outlined, size: 18, color: foreground),
            if (!compact) ...[
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  branch.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.expand_more_rounded, size: 17),
            ],
          ],
        ),
      ),
    );
  }
}

enum _Screen {
  dashboard,
  members,
  attendance,
  packages,
  prices,
  membershipTypes,
  settings,
  branches,
  reports,
  sessions,
  store,
  usersAccess,
  expenses,
  exercises,
  muscles,
  foods,
  workoutPlans,
  nutritionPlans,
}

_Screen _screenForWorkspaceRoute(AppRouteId route) => switch (route) {
  AppRouteId.dashboard => _Screen.dashboard,
  AppRouteId.members || AppRouteId.activeSubscriptions => _Screen.members,
  AppRouteId.attendance => _Screen.attendance,
  AppRouteId.packages => _Screen.packages,
  AppRouteId.prices => _Screen.prices,
  AppRouteId.membershipTypes => _Screen.membershipTypes,
  AppRouteId.settings => _Screen.settings,
  AppRouteId.branches => _Screen.branches,
  AppRouteId.reports => _Screen.reports,
  AppRouteId.sessions => _Screen.sessions,
  AppRouteId.expenses => _Screen.expenses,
  AppRouteId.usersAccess => _Screen.usersAccess,
  AppRouteId.exercises => _Screen.exercises,
  AppRouteId.muscles => _Screen.muscles,
  AppRouteId.foods => _Screen.foods,
  AppRouteId.workoutPlans => _Screen.workoutPlans,
  AppRouteId.nutritionPlans => _Screen.nutritionPlans,
  AppRouteId.storeDashboard ||
  AppRouteId.storeProducts ||
  AppRouteId.storeSales ||
  AppRouteId.storePurchases ||
  AppRouteId.storeSuppliers ||
  AppRouteId.storeInventory ||
  AppRouteId.storeCustomers ||
  AppRouteId.storeReturns ||
  AppRouteId.storeReports => _Screen.store,
};

class _PageFrame extends StatelessWidget {
  const _PageFrame({
    required this.title,
    required this.subtitle,
    required this.actions,
    required this.child,
    this.titleKey,
    this.dense = false,
  });
  final String title;
  final String subtitle;
  final List<Widget> actions;
  final Widget child;
  final Key? titleKey;
  final bool dense;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 900;
        final horizontalPadding = compact ? 14.0 : 28.0;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            dense
                ? 8
                : compact
                ? 10
                : 26,
            horizontalPadding,
            dense
                ? 8
                : compact
                ? 8
                : 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WorkspacePageHeading(
                title: title,
                subtitle: subtitle,
                titleKey: titleKey,
                actions: actions,
                dense: dense,
              ),
              SizedBox(
                height: dense
                    ? 10
                    : compact
                    ? 12
                    : 24,
              ),
              Expanded(child: child),
            ],
          ),
        );
      },
    ),
  );
}

class _SyncStatusBadge extends ConsumerWidget {
  const _SyncStatusBadge({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clock = ref.watch(businessClockProvider);
    final today = dateOnly(clock.cairoDate(clock.nowUtc()));
    final summary = ref.watch(dashboardSummaryProvider(today));
    final syncService = ref.watch(supabaseSyncServiceProvider);
    final cloudAuth = ref.watch(supabaseOwnerAuthProvider);
    final activity = ref.watch(_syncUiStateProvider);
    return summary.when(
      loading: () => _SyncStatusPill(
        text: L10n.tr(context, 'loading3f2dc4'),
        color: Theme.of(context).colorScheme.primary,
      ),
      error: (_, _) => _SyncStatusPill(
        text: L10n.tr(context, 'syncErrore46b4b'),
        color: Theme.of(context).colorScheme.error,
      ),
      data: (value) {
        final state = activity == _SyncUiState.syncing
            ? L10n.tr(context, 'synchronizing5a17a6')
            : activity == _SyncUiState.error ||
                  value.repairRequiredOperations > 0
            ? L10n.tr(context, 'syncErrore46b4b')
            : value.pendingSyncOperations > 0
            ? L10n.tr(context, 'pendingOperationse3982b', [
                value.pendingSyncOperations,
              ])
            : syncService == null || cloudAuth?.currentUser == null
            ? L10n.tr(context, 'localdd7793')
            : value.latestSuccessfulSyncAt == null
            ? L10n.tr(context, 'notSynchronizedca2f9c')
            : L10n.tr(context, 'lastSavedSync1e6fe4');
        final color = state == L10n.tr(context, 'syncErrore46b4b')
            ? Theme.of(context).colorScheme.error
            : state == L10n.tr(context, 'synchronizing5a17a6')
            ? Theme.of(context).colorScheme.primary
            : value.pendingSyncOperations > 0
            ? TopGymSemanticColors.warning
            : Theme.of(context).colorScheme.onSurfaceVariant;
        final lastSync = value.latestSuccessfulSyncAt;
        final lastSyncLabel = lastSync == null
            ? null
            : L10n.tr(context, 'lastSync859be3', [
                _shortDate(lastSync),
                clock.cairoTime(lastSync),
              ]);
        return _SyncStatusPill(
          text: compact && value.pendingSyncOperations > 0
              ? '${value.pendingSyncOperations}'
              : compact
              ? ''
              : state,
          color: color,
          tooltip: L10n.tr(context, 'syncDetails6a014e', [state]),
          onTap: () => showTopGymDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              scrollable: true,
              title: Text(L10n.tr(context, 'synchronizationStatus13ede8')),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(state),
                  const SizedBox(height: 8),
                  Text(
                    L10n.tr(context, 'pendingOperations8000a8', [
                      value.pendingSyncOperations,
                    ]),
                  ),
                  Text(
                    L10n.tr(context, 'operationsRequiringReviewf88af6', [
                      value.repairRequiredOperations,
                    ]),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    lastSyncLabel ??
                        L10n.tr(
                          context,
                          'noSuccessfulSyncHasBeenRecordedd3a517',
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    syncService == null
                        ? L10n.tr(
                            context,
                            'cloudAccessIsNotConfiguredData57b0d8',
                          )
                        : cloudAuth?.currentUser == null
                        ? L10n.tr(context, 'notSignedInToTheCloud30bb6e')
                        : L10n.tr(context, 'cloudAccountIsSignedInLiveeba75b'),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(L10n.tr(context, 'close5bf826')),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SyncStatusPill extends StatelessWidget {
  const _SyncStatusPill({
    required this.text,
    required this.color,
    this.tooltip,
    this.onTap,
  });

  final String text;
  final Color color;
  final String? tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip ?? text,
    child: InkWell(
      key: const ValueKey('header-sync-status'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 156, minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: .30)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_sync_outlined, size: 16, color: color),
            if (text.isNotEmpty) const SizedBox(width: 7),
            if (text.isNotEmpty)
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TopGymTypography.syncStatus.copyWith(color: color),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _Dashboard extends ConsumerWidget {
  const _Dashboard({
    required this.actorId,
    required this.canManageFinance,
    required this.permissions,
    required this.canCreateMember,
    required this.canAddSession,
    required this.canAddExpense,
    required this.canQuickCheckIn,
    required this.onNavigate,
    required this.onAddMember,
    required this.onAddExpense,
    required this.analyticsKey,
  });

  final String actorId;
  final bool canManageFinance;
  final Set<String> permissions;
  final bool canCreateMember;
  final bool canAddSession;
  final bool canAddExpense;
  final bool canQuickCheckIn;
  final ValueChanged<_Screen> onNavigate;
  final VoidCallback onAddMember;
  final VoidCallback onAddExpense;
  final GlobalKey analyticsKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clock = ref.watch(businessClockProvider);
    final today = dateOnly(clock.cairoDate(clock.nowUtc()));
    final totals = ref.watch(dashboardSummaryProvider(today));
    return _PageFrame(
      title: L10n.tr(context, 'operationsDashboardaa1e3f'),
      titleKey: const ValueKey('page-title-dashboard'),
      subtitle: L10n.tr(
        context,
        'dailyClubOperationsAndFinancialOverview6040b7',
      ),
      dense: true,
      actions: const [],
      child: totals.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Text(
            L10n.tr(context, 'couldNotLoadSummarya32e3a', [
              L10n.of(context).error(error),
            ]),
          ),
        ),
        data: (summary) => LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final columns = width >= 1000
                ? 6
                : width >= 700
                ? 3
                : width >= 460
                ? 2
                : 1;
            const gap = 8.0;
            final cardWidth = (width - gap * (columns - 1)) / columns;
            return SingleChildScrollView(
              key: const ValueKey('dashboard-scroll'),
              padding: const EdgeInsets.only(top: 16, bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _dashboardQuickActions(context, ref, today),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      _DashboardHeroCard(
                        key: const ValueKey('dashboard-primary-members'),
                        width: cardWidth,
                        title: L10n.tr(context, 'totalMembersb24e3a'),
                        value: TopGymDisplayFormat.number(summary.totalMembers),
                        helper: L10n.tr(
                          context,
                          'membersRegisteredAtTheGym6339ea',
                        ),
                        icon: Icons.groups_2_rounded,
                      ),
                      _DashboardHeroCard(
                        key: const ValueKey('dashboard-primary-active-members'),
                        width: cardWidth,
                        title: L10n.tr(context, 'activeMemberships348fd9'),
                        value: TopGymDisplayFormat.number(
                          summary.activeMembers,
                        ),
                        helper: L10n.tr(context, 'validAsOfTodayf802eb'),
                        icon: Icons.verified_user_outlined,
                        accent: DashboardPalette.success,
                      ),
                      _DashboardHeroCard(
                        key: const ValueKey('dashboard-primary-expiring'),
                        width: cardWidth,
                        title: L10n.tr(context, 'expiringSoon4b5b4a'),
                        value: TopGymDisplayFormat.number(
                          summary.expiringMembers,
                        ),
                        helper: L10n.tr(
                          context,
                          'withinTheCurrentAlertWindow5fd2a2',
                        ),
                        icon: Icons.hourglass_bottom_rounded,
                        accent: DashboardPalette.warning,
                      ),
                      _DashboardHeroCard(
                        key: const ValueKey('dashboard-primary-occupancy'),
                        width: cardWidth,
                        title: L10n.tr(context, 'currentlyInside2ca27b'),
                        value: TopGymDisplayFormat.number(summary.insideNow),
                        helper: L10n.tr(context, 'currentlyOpenVisits61b76b'),
                        icon: Icons.directions_run_rounded,
                        highlighted: true,
                      ),
                      _DashboardHeroCard(
                        key: const ValueKey('dashboard-primary-visits'),
                        width: cardWidth,
                        title: L10n.tr(context, 'todaySVisits91d82b'),
                        value: TopGymDisplayFormat.number(summary.visitsToday),
                        helper: L10n.tr(
                          context,
                          'totalMemberVisitsToday62e498',
                        ),
                        icon: Icons.qr_code_scanner_rounded,
                      ),
                      _DashboardHeroCard(
                        key: const ValueKey('dashboard-primary-collections'),
                        width: cardWidth,
                        title: L10n.tr(context, 'todaySNetCollections5ff3c4'),
                        value: _money(summary.netCollectionsMinor),
                        helper: L10n.tr(context, 'netAfterRefundsAndExpenses'),
                        icon: Icons.account_balance_wallet_outlined,
                        accent: DashboardPalette.success,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Semantics(
                    label: L10n.tr(context, 'otherMembershipStatusese6397a'),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Wrap(
                        key: const ValueKey('dashboard-summary-membership'),
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _DashboardStatusPill(
                            key: const ValueKey('dashboard-expired-members'),
                            label: L10n.tr(context, 'expired17a45a'),
                            value: TopGymDisplayFormat.number(
                              summary.expiredMembers,
                            ),
                            icon: Icons.event_busy_outlined,
                            color: DashboardPalette.error,
                          ),
                          _DashboardStatusPill(
                            key: const ValueKey('dashboard-frozen-members'),
                            label: L10n.tr(context, 'frozen682415'),
                            value: TopGymDisplayFormat.number(
                              summary.frozenMembers,
                            ),
                            icon: Icons.ac_unit_rounded,
                            color: const Color(0xFF5E8FCA),
                          ),
                          _DashboardStatusPill(
                            key: const ValueKey(
                              'dashboard-unsubscribed-members',
                            ),
                            label: L10n.tr(context, 'noActiveMembership6766c6'),
                            value: TopGymDisplayFormat.number(
                              summary.unsubscribedMembers,
                            ),
                            icon: Icons.person_off_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  DashboardAnalyticsPanel(
                    key: analyticsKey,
                    actorId: actorId,
                    canManageFinance: canManageFinance,
                    permissions: permissions,
                  ),
                  const SizedBox(height: 12),
                  _InfoBanner(
                    text: L10n.tr(
                      context,
                      'membershipsUseTheirStoredStatusAnda0d968',
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _dashboardQuickActions(
    BuildContext context,
    WidgetRef ref,
    DateTime today,
  ) {
    final actions = <Widget>[];
    const compactButtonSize = Size(0, 44);
    final compactPadding = const EdgeInsetsDirectional.symmetric(
      horizontal: 14,
    );
    if (canAddExpense) {
      actions.add(
        OutlinedButton.icon(
          key: const ValueKey('dashboard-add-expense'),
          style: OutlinedButton.styleFrom(
            minimumSize: compactButtonSize,
            padding: compactPadding,
          ),
          onPressed: onAddExpense,
          icon: const Icon(Icons.receipt_long_outlined, size: 19),
          label: Text(L10n.tr(context, 'expenseAdd')),
        ),
      );
    }
    if (canAddSession) {
      actions.add(
        OutlinedButton.icon(
          key: const ValueKey('dashboard-add-session'),
          style: OutlinedButton.styleFrom(
            minimumSize: compactButtonSize,
            padding: compactPadding,
          ),
          onPressed: () async {
            AssistantWorkflowRuntime.session.completeEvent(
              'session.registration.open',
            );
            final saved = await showQuickSession(
              context,
              ref.read(sessionsRepositoryProvider),
            );
            if (saved == true && context.mounted) {
              ref.invalidate(dashboardSummaryProvider);
              ref.invalidate(dashboardAnalyticsProvider);
              TopGymNotification.show(
                context,
                L10n.tr(context, 'sessionSaved'),
              );
            }
          },
          icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
          label: Text(L10n.tr(context, 'sessionAdd')),
        ),
      );
    }
    if (canCreateMember) {
      actions.add(
        FilledButton.icon(
          key: const ValueKey('dashboard-add-member-button'),
          style: FilledButton.styleFrom(
            minimumSize: compactButtonSize,
            padding: compactPadding,
          ),
          label: Text(L10n.tr(context, 'addMember37be3b')),
          icon: const Icon(Icons.person_add_alt_1, size: 19),
          onPressed: onAddMember,
        ),
      );
    }
    if (canQuickCheckIn) {
      actions.add(
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: compactButtonSize,
            padding: compactPadding,
          ),
          onPressed: () => onNavigate(_Screen.attendance),
          icon: const Icon(Icons.qr_code_scanner_rounded, size: 19),
          label: Text(L10n.tr(context, 'checkIn766900')),
        ),
      );
    }
    actions.add(
      IconButton.filledTonal(
        tooltip: L10n.tr(context, 'refreshDashboardData86ea3f'),
        onPressed: () {
          ref.invalidate(dashboardSummaryProvider(today));
          ref.invalidate(dashboardAnalyticsProvider);
        },
        icon: const Icon(Icons.refresh_rounded),
      ),
    );
    final heading = Row(
      key: const ValueKey('dashboard-today-heading'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.today_outlined,
          size: 19,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            L10n.tr(context, 'dashboardTodaySnapshot'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsetsDirectional.fromSTEB(9, 4, 9, 4),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            MaterialLocalizations.of(context).formatCompactDate(today),
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
    final actionWrap = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: actions,
    );
    return Container(
      key: const ValueKey('dashboard-quick-actions'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(14),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 960) {
            return Row(
              children: [
                Expanded(child: heading),
                const SizedBox(width: 12),
                actionWrap,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading,
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: actionWrap,
              ),
            ],
          );
        },
      ),
    );
  }

  String _money(int minor) {
    return TopGymDisplayFormat.moneyMinor(minor);
  }
}

class _DashboardStatusPill extends StatelessWidget {
  const _DashboardStatusPill({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsetsDirectional.fromSTEB(10, 5, 10, 5),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        border: Border.all(color: color.withValues(alpha: .24)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            topGymKnownText(context, label),
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardHeroCard extends StatelessWidget {
  const _DashboardHeroCard({
    super.key,
    required this.width,
    required this.title,
    required this.value,
    required this.helper,
    required this.icon,
    this.highlighted = false,
    this.accent,
  });

  final double width;
  final String title;
  final String value;
  final String helper;
  final IconData icon;
  final bool highlighted;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final foreground = highlighted
        ? Theme.of(context).colorScheme.onPrimary
        : Theme.of(context).colorScheme.onSurface;
    final secondary = highlighted
        ? Theme.of(context).colorScheme.onPrimary.withValues(alpha: .82)
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return SizedBox(
      width: width,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: highlighted
              ? LinearGradient(
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                  colors: [primary, Color.lerp(primary, Colors.black, .16)!],
                )
              : null,
          color: highlighted ? null : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: highlighted
              ? null
              : Border.all(
                  color: dark
                      ? Theme.of(context).colorScheme.outlineVariant
                      : DashboardPalette.border,
                ),
          boxShadow: highlighted || !dark
              ? [
                  BoxShadow(
                    color: (highlighted ? primary : Colors.black).withValues(
                      alpha: highlighted ? .17 : .035,
                    ),
                    blurRadius: highlighted ? 18 : 8,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      topGymKnownText(context, title),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: secondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    icon,
                    color: highlighted ? foreground : accent ?? primary,
                    size: 18,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                topGymKnownText(context, helper),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(color: secondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AttendancePage extends ConsumerStatefulWidget {
  const _AttendancePage({
    super.key,
    this.isActive = true,
    required this.onRefresh,
    required this.actorId,
    required this.permissions,
  });
  final bool isActive;
  final VoidCallback onRefresh;
  final String actorId;
  final Set<String> permissions;
  @override
  ConsumerState<_AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends ConsumerState<_AttendancePage> {
  bool _can(String permission) => widget.permissions.contains(permission);

  final _searchController = TextEditingController();
  final _historySearchController = TextEditingController();
  final _attendanceWorkspaceScrollController = ScrollController();
  final _scanFocus = FocusNode(debugLabel: 'USB QR scanner input');
  Timer? _attendanceLookupTimer;
  int _attendanceLookupGeneration = 0;
  List<MemberSummary> _attendanceMatches = const [];
  bool _lookupBusy = false;
  String? _lookupMessage;
  String? _result;
  MemberSummary? _recognizedMember;
  bool _busy = false;
  bool _scannerFocused = false;
  bool _scannerInputError = false;
  bool _todayOnly = true;
  String _historyStatus = 'all';
  String _historyPlan = 'all';

  @override
  void initState() {
    super.initState();
    _scanFocus.addListener(_onScannerFocusChanged);
    if (widget.isActive) _focusScannerAfterFrame();
  }

  void _onScannerFocusChanged() {
    if (!mounted || _scannerFocused == _scanFocus.hasFocus) return;
    setState(() => _scannerFocused = _scanFocus.hasFocus);
  }

  @override
  void didUpdateWidget(covariant _AttendancePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) _focusScannerAfterFrame();
  }

  void _focusScannerAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.isActive) _scanFocus.requestFocus();
    });
  }

  void _clearAttendanceSearch() {
    _attendanceLookupTimer?.cancel();
    _attendanceLookupGeneration++;
    _searchController.clear();
    setState(() {
      _attendanceMatches = const [];
      _lookupMessage = null;
      _lookupBusy = false;
      _result = null;
      _recognizedMember = null;
      _scannerInputError = false;
    });
    if (_attendanceWorkspaceScrollController.hasClients) {
      _attendanceWorkspaceScrollController.jumpTo(0);
    }
    _scanFocus.requestFocus();
  }

  @override
  void dispose() {
    _attendanceLookupTimer?.cancel();
    _scanFocus.removeListener(_onScannerFocusChanged);
    _searchController.dispose();
    _historySearchController.dispose();
    _attendanceWorkspaceScrollController.dispose();
    _scanFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visits = ref.watch(_attendanceProvider);
    final members = ref.watch(_membersProvider);
    final staffNames =
        ref.watch(_attendanceStaffNamesProvider).asData?.value ??
        const <String, String>{};
    final subscriptions =
        ref.watch(_attendanceSubscriptionsProvider).asData?.value ??
        const <Subscription>[];
    final subscriptionsById = {
      for (final subscription in subscriptions) subscription.id: subscription,
    };
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 640;
    final settings = ref.watch(systemSettingsProvider);
    final clock = ref.read(businessClockProvider);
    final today = clock.cairoDate(clock.nowUtc());
    final workspaceMaxHeight = compact ? 600.0 : 310.0;
    final visitRows = visits.asData?.value ?? const <AttendanceVisit>[];
    final todayVisits = visitRows
        .where(
          (visit) =>
              visit.businessDate.year == today.year &&
              visit.businessDate.month == today.month &&
              visit.businessDate.day == today.day,
        )
        .toList(growable: false);
    final visitsByMember = {
      for (final visit in todayVisits) visit.memberId: visit,
    };
    return _PageFrame(
      title: L10n.tr(context, 'attendanceCheckout9e99a9'),
      titleKey: const ValueKey('page-title-attendance'),
      dense: true,
      subtitle: L10n.tr(context, 'manageMemberCheckInsAndCheckouts5fe659'),
      actions: [
        Chip(
          avatar: Icon(Icons.storage_rounded, size: 16),
          label: Text(L10n.tr(context, 'localOperationSqlite7cbf72')),
        ),
      ],
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _AttendanceStatisticsStrip(
              visits: todayVisits,
              loading: visits.asData == null,
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: workspaceMaxHeight,
              child: LayoutBuilder(
                builder: (context, constraints) => _buildAttendanceWorkspace(
                  context,
                  availableWidth: constraints.maxWidth,
                  availableHeight: size.height,
                  workspaceHeight: workspaceMaxHeight,
                  settings: settings,
                  visitsByMember: visitsByMember,
                  visitsLoading: visits.isLoading,
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: compact ? 590 : 450,
              child: !_can(AppPermissionCatalog.attendanceHistory)
                  ? Center(
                      child: Text(
                        L10n.tr(context, 'youDoNotHavePermissionTo119831'),
                      ),
                    )
                  : visits.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) => Center(
                        child: Text(
                          L10n.tr(context, 'couldNotLoadVisits49662a', [
                            L10n.of(context).error(e),
                          ]),
                        ),
                      ),
                      data: (all) => members.when(
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (e, _) => Center(
                          child: Text(
                            L10n.tr(context, 'couldNotLoadMemberDataece66c', [
                              L10n.of(context).error(e),
                            ]),
                          ),
                        ),
                        data: (memberRows) {
                          final today = ref
                              .read(businessClockProvider)
                              .cairoDate(
                                ref.read(businessClockProvider).nowUtc(),
                              );
                          final memberById = {
                            for (final member in memberRows) member.id: member,
                          };
                          final query = _normalizeAttendance(
                            _historySearchController.text,
                          );
                          final planOptions = <String, String>{
                            for (final subscription in subscriptions)
                              subscription.planCodeSnapshot:
                                  subscription.planNameSnapshot,
                          };
                          final list =
                              all.where((visit) {
                                if (_todayOnly &&
                                    (visit.businessDate.year != today.year ||
                                        visit.businessDate.month !=
                                            today.month ||
                                        visit.businessDate.day != today.day)) {
                                  return false;
                                }
                                final statusMatches = switch (_historyStatus) {
                                  'inside' => visit.checkOutAt == null,
                                  'checked_out' =>
                                    visit.checkOutAt != null &&
                                        visit.checkoutType != 'auto_estimated',
                                  'auto' =>
                                    visit.checkoutType == 'auto_estimated',
                                  'override' =>
                                    visit.overrideReasonCode != null,
                                  _ => true,
                                };
                                if (!statusMatches) return false;
                                if (_historyPlan != 'all' &&
                                    subscriptionsById[visit.subscriptionId]
                                            ?.planCodeSnapshot !=
                                        _historyPlan) {
                                  return false;
                                }
                                if (query.isEmpty) return true;
                                final member = memberById[visit.memberId];
                                final searchable = _normalizeAttendance(
                                  '${member?.name ?? ''} ${member?.phone ?? ''} ${member?.memberCode ?? ''} ${visit.staffId}',
                                );
                                return searchable.contains(query);
                              }).toList()..sort(
                                (a, b) => b.checkInAt.compareTo(a.checkInAt),
                              );
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight:
                                      MediaQuery.sizeOf(context).height * .22,
                                ),
                                child: SingleChildScrollView(
                                  child: WorkspaceListToolbar(
                                    key: const ValueKey(
                                      'attendance-history-toolbar',
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Wrap(
                                          spacing: 12,
                                          runSpacing: 8,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            SizedBox(
                                              width: 300,
                                              child: TextField(
                                                controller:
                                                    _historySearchController,
                                                decoration: InputDecoration(
                                                  prefixIcon: Icon(
                                                    Icons.search,
                                                  ),
                                                  labelText: L10n.tr(
                                                    context,
                                                    'searchAttendanceHistorybeb5f0',
                                                  ),
                                                ),
                                                onChanged: (_) =>
                                                    setState(() {}),
                                              ),
                                            ),
                                            CompactFilterTabs<bool>(
                                              selectedValue: _todayOnly,
                                              onChanged: (value) => setState(
                                                () => _todayOnly = value,
                                              ),
                                              options: [
                                                FilterTabOption(
                                                  value: true,
                                                  label: L10n.tr(
                                                    context,
                                                    'todayOnlyebb4c1',
                                                  ),
                                                ),
                                                FilterTabOption(
                                                  value: false,
                                                  label: L10n.tr(
                                                    context,
                                                    'allHistory242aae',
                                                  ),
                                                ),
                                              ],
                                            ),
                                            Text(
                                              L10n.tr(context, 'visits808e6d', [
                                                list.length,
                                              ]),
                                            ),
                                            Tooltip(
                                              message: L10n.tr(
                                                context,
                                                'refreshAttendancef69797',
                                              ),
                                              child: IconButton(
                                                key: const ValueKey(
                                                  'attendance-history-refresh',
                                                ),
                                                onPressed: widget.onRefresh,
                                                icon: const Icon(
                                                  Icons.refresh_rounded,
                                                ),
                                                visualDensity:
                                                    VisualDensity.compact,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Align(
                                          alignment:
                                              AlignmentDirectional.centerStart,
                                          child: Wrap(
                                            spacing: 10,
                                            runSpacing: 8,
                                            children: [
                                              CompactFilterTabs<String>(
                                                selectedValue: _historyStatus,
                                                onChanged: (value) => setState(
                                                  () => _historyStatus = value,
                                                ),
                                                options: [
                                                  FilterTabOption(
                                                    value: 'all',
                                                    label: L10n.tr(
                                                      context,
                                                      'allStatuses8029f6',
                                                    ),
                                                  ),
                                                  FilterTabOption(
                                                    value: 'inside',
                                                    label: L10n.tr(
                                                      context,
                                                      'insideGymdeff6d',
                                                    ),
                                                  ),
                                                  FilterTabOption(
                                                    value: 'checked_out',
                                                    label: L10n.tr(
                                                      context,
                                                      'checkedOut638b15',
                                                    ),
                                                  ),
                                                  FilterTabOption(
                                                    value: 'auto',
                                                    label: L10n.tr(
                                                      context,
                                                      'automaticCheckouts8a9191',
                                                    ),
                                                  ),
                                                  FilterTabOption(
                                                    value: 'override',
                                                    label: L10n.tr(
                                                      context,
                                                      'overrides0b81f9',
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              CompactFilterTabs<String>(
                                                selectedValue: _historyPlan,
                                                onChanged: (value) => setState(
                                                  () => _historyPlan = value,
                                                ),
                                                options: [
                                                  FilterTabOption(
                                                    value: 'all',
                                                    label: L10n.tr(
                                                      context,
                                                      'allPackagesc52f37',
                                                    ),
                                                  ),
                                                  for (final entry
                                                      in planOptions.entries)
                                                    FilterTabOption(
                                                      value: entry.key,
                                                      label: entry.value,
                                                    ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Expanded(
                                child: Card(
                                  clipBehavior: Clip.antiAlias,
                                  child: list.isEmpty
                                      ? _EmptyState(
                                          icon: Icons.fact_check_outlined,
                                          title: _todayOnly
                                              ? L10n.tr(
                                                  context,
                                                  'noVisitsTodayefdcaf',
                                                )
                                              : L10n.tr(
                                                  context,
                                                  'noMatchingVisitsa4e40d',
                                                ),
                                          message: _todayOnly
                                              ? L10n.tr(
                                                  context,
                                                  'attendanceWillAppearHereAfterThe3d6714',
                                                )
                                              : L10n.tr(
                                                  context,
                                                  'tryAdjustingTheSearchOrSelected3093c8',
                                                ),
                                        )
                                      : _AttendanceHistoryTable(
                                          visits: list,
                                          membersById: memberById,
                                          staffNames: staffNames,
                                          subscriptionsById: subscriptionsById,
                                          canCheckout: _can(
                                            AppPermissionCatalog
                                                .attendanceCheckOut,
                                          ),
                                          onSelect: (visit, member) =>
                                              _showVisitDetails(visit, member),
                                          onCheckout: _checkout,
                                        ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendanceWorkspace(
    BuildContext context, {
    required double availableWidth,
    required double availableHeight,
    required double workspaceHeight,
    required SystemSettings settings,
    required Map<String, AttendanceVisit> visitsByMember,
    required bool visitsLoading,
  }) {
    final scannerPanel = AttendanceScannerPanel(
      focused: _scannerFocused,
      error: _scannerInputError,
      sidebarColor: settings.sidebarColor,
      onActivate: _activateAttendanceScanner,
      onCamera: _openAttendanceCamera,
    );

    final selectedMember = _recognizedMember;
    final selectedVisit = selectedMember == null
        ? null
        : visitsByMember[selectedMember.member.id];
    final alreadyClosed = selectedVisit?.checkOutAt != null;
    final canCheckIn = _can(AppPermissionCatalog.attendanceCheckIn);
    final canCheckOut = _can(AppPermissionCatalog.attendanceCheckOut);
    final canOverride = _can(AppPermissionCatalog.attendanceOverride);
    final isIneligible =
        selectedMember != null &&
        const {
          'expired',
          'frozen',
          'unsubscribed',
        }.contains(selectedMember.status);
    final archived = selectedMember?.status == 'archived';
    final needsManager = isIneligible && !canOverride;
    final missingActionPermission = selectedVisit == null
        ? !canCheckIn
        : !canCheckOut;
    final actionLabel = alreadyClosed
        ? L10n.tr(context, 'visitedToday36505b')
        : selectedVisit != null
        ? L10n.tr(context, 'checkOut9402ad')
        : L10n.tr(context, 'checkIn766900');
    final disabledReason = visitsLoading
        ? L10n.tr(context, 'loadingTodaySVisitsPleaseWait2cb96d')
        : alreadyClosed
        ? L10n.tr(context, 'thisMemberAlreadyVisitedTodayA86c53b')
        : archived
        ? L10n.tr(context, 'archivedMembersCannotCheckInd1d8a9')
        : missingActionPermission
        ? L10n.tr(context, 'youDoNotHavePermissionTo119831')
        : needsManager
        ? L10n.tr(context, 'expiredOrFrozenMembershipsRequireManagerf6b9ac')
        : null;
    final canAct =
        selectedMember != null &&
        !_busy &&
        !visitsLoading &&
        !alreadyClosed &&
        !archived &&
        !needsManager &&
        !missingActionPermission;
    final memberPanel = GuideTarget(
      id: 'attendance.recognized.action',
      route: AppRouteId.attendance,
      explanationEn:
          'Shows the selected member and the existing check-in or check-out action. Availability follows membership validation and effective permissions.',
      explanationAr:
          '\u064a\u0639\u0631\u0636 \u0627\u0644\u0639\u0636\u0648 \u0627\u0644\u0645\u062d\u062f\u062f \u0648\u0625\u062c\u0631\u0627\u0621 \u0627\u0644\u062d\u0636\u0648\u0631 \u0623\u0648 \u0627\u0644\u0627\u0646\u0635\u0631\u0627\u0641 \u0627\u0644\u0645\u0648\u062c\u0648\u062f. \u064a\u062a\u062d\u062f\u062f \u062a\u0641\u0639\u064a\u0644\u0647 \u062d\u0633\u0628 \u0627\u0644\u062a\u062d\u0642\u0642 \u0648\u0627\u0644\u0635\u0644\u0627\u062d\u064a\u0627\u062a.',
      child: selectedMember == null
          ? const _AttendanceMemberEmptyPanel()
          : _AttendanceRecognitionCard(
              key: const ValueKey('attendance-member-recognized-card'),
              summary: selectedMember,
              actionLabel: actionLabel,
              onAttendance: canAct
                  ? () => _performAttendanceAction(selectedMember)
                  : null,
              feedback: _result,
              disabledReason: disabledReason,
            ),
    );

    final searchPanel = GuideTarget(
      id: 'attendance.lookup.panel',
      route: AppRouteId.attendance,
      explanationEn:
          'Searches attendance-eligible member records by name, phone, or membership ID and displays current visit matches.',
      explanationAr:
          '\u064a\u0628\u062d\u062b \u0639\u0646 \u0645\u0644\u0641\u0627\u062a \u0627\u0644\u0623\u0639\u0636\u0627\u0621 \u0644\u062a\u0633\u062c\u064a\u0644 \u0627\u0644\u062d\u0636\u0648\u0631 \u0628\u0627\u0644\u0627\u0633\u0645 \u0623\u0648 \u0627\u0644\u0647\u0627\u062a\u0641 \u0623\u0648 \u0643\u0648\u062f \u0627\u0644\u0639\u0636\u0648\u064a\u0629.',
      child: _AttendanceLookupPanel(
        controller: _searchController,
        focusNode: _scanFocus,
        searchBusy: _lookupBusy,
        message: _lookupMessage,
        matches: _attendanceMatches,
        selectedMemberId: _recognizedMember?.member.id,
        visitsByMember: visitsByMember,
        onChanged: _onAttendanceQueryChanged,
        onSubmitted: _lookupAttendanceMembers,
        onClear: _clearAttendanceSearch,
        onSelect: (summary) {
          setState(() {
            _recognizedMember = summary;
            _result = null;
            _attendanceMatches = const [];
          });
          AssistantWorkflowRuntime.session.completeEvent(
            'attendance.member_selected',
          );
        },
        panelHeight: (workspaceHeight - 12).clamp(180.0, 320.0).toDouble(),
        memberPanel: memberPanel,
        canCheckIn: canCheckIn,
        canCheckOut: canCheckOut,
        canOverride: canOverride,
        actionBusy: _busy || visitsLoading,
        onAction: _performAttendanceAction,
        maxResultsHeight: (workspaceHeight * .55).clamp(90.0, 210.0).toDouble(),
      ),
    );
    if (availableWidth >= 680) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 2, child: searchPanel),
          const SizedBox(width: 12),
          Expanded(child: scannerPanel),
        ],
      );
    }
    return SingleChildScrollView(
      controller: _attendanceWorkspaceScrollController,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          searchPanel,
          const SizedBox(height: 12),
          SizedBox(height: 260, child: scannerPanel),
        ],
      ),
    );
  }

  Future<void> _showVisitDetails(
    AttendanceVisit visit,
    Member? member,
  ) => showTopGymDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(member?.name ?? L10n.t('visitDetails2eab70')),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _visitDetail(
              L10n.t('memberCode94741d'),
              member?.memberCode ?? visit.memberId,
            ),
            _visitDetail(L10n.t('phone760c65'), member?.phone ?? '—'),
            _visitDetail(
              L10n.t('visitDate1f21d3'),
              '${visit.businessDate.year.toString().padLeft(4, '0')}-${visit.businessDate.month.toString().padLeft(2, '0')}-${visit.businessDate.day.toString().padLeft(2, '0')}',
            ),
            _visitDetail(L10n.t('checkInTimed0b04b'), _time(visit.checkInAt)),
            _visitDetail(
              L10n.t('checkoutTimedc1d15'),
              visit.checkOutAt == null
                  ? L10n.t('stillInsideGym5f12fa')
                  : _time(visit.checkOutAt!),
            ),
            _visitDetail(
              L10n.t('checkoutTypede06f0'),
              visit.checkOutAt == null
                  ? L10n.t('notCheckedOutYete4dcc5')
                  : _checkoutTypeLabel(visit.checkoutType),
            ),
            _visitDetail(
              L10n.t('staffMember130fe1'),
              ref
                      .read(_attendanceStaffNamesProvider)
                      .asData
                      ?.value[visit.staffId] ??
                  L10n.t('staffMember510d61'),
            ),
            if (visit.overrideReasonCode != null)
              _visitDetail(
                L10n.t('overrideReasonad3296'),
                visit.overrideReasonCode!,
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(L10n.t('close5bf826')),
        ),
      ],
    ),
  );

  void _onAttendanceQueryChanged(String value) {
    _attendanceLookupTimer?.cancel();
    if (_attendanceWorkspaceScrollController.hasClients) {
      _attendanceWorkspaceScrollController.jumpTo(0);
    }
    final query = value.trim();
    final generation = ++_attendanceLookupGeneration;
    if (query.isEmpty) {
      setState(() {
        _attendanceMatches = const [];
        _lookupBusy = false;
        _lookupMessage = null;
        _result = null;
        _recognizedMember = null;
        _scannerInputError = false;
      });
      return;
    }
    setState(() {
      _attendanceMatches = const [];
      _lookupBusy = false;
      _lookupMessage = null;
      _result = null;
      _recognizedMember = null;
      _scannerInputError = false;
    });
    _attendanceLookupTimer = Timer(const Duration(milliseconds: 500), () {
      _runAttendanceLookup(query, generation);
    });
  }

  bool _cameraDialogOpen = false;
  Future<void> _openAttendanceCamera() async {
    if (!mounted || _cameraDialogOpen) return;
    _cameraDialogOpen = true;
    String? payload;
    var useUsb = false;
    try {
      payload = await showTopGymDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => _AttendanceCameraScanDialog(
          onUseUsb: () {
            useUsb = true;
            Navigator.of(dialogContext).pop();
          },
        ),
      );
    } finally {
      _cameraDialogOpen = false;
    }
    if (!mounted) return;
    if (useUsb) {
      await _activateAttendanceScanner();
      return;
    }
    if (payload == null || payload.trim().isEmpty) {
      _focusScannerAfterFrame();
      return;
    }
    _attendanceLookupTimer?.cancel();
    _searchController.text = payload.trim();
    await _lookupAttendanceMembers();
  }

  Future<void> _activateAttendanceScanner() async {
    final payload = await showTopGymDialog<String>(
      context: context,
      builder: (_) => AttendanceUsbScanDialog(onCamera: _openAttendanceCamera),
    );
    if (!mounted) return;
    if (payload != null && payload.trim().isNotEmpty) {
      _searchController.text = payload.trim();
      await _lookupAttendanceMembers();
    }
    _focusScannerAfterFrame();
  }

  Future<void> _lookupAttendanceMembers() async {
    _attendanceLookupTimer?.cancel();
    final query = _searchController.text.trim();
    final generation = ++_attendanceLookupGeneration;
    if (query.isEmpty) {
      setState(
        () => _lookupMessage = L10n.t('enterAMemberNamePhoneNumber4bb297'),
      );
      return;
    }
    await _runAttendanceLookup(query, generation);
  }

  Future<void> _runAttendanceLookup(String query, int generation) async {
    if (!mounted || generation != _attendanceLookupGeneration) return;
    setState(() {
      _lookupBusy = true;
      _lookupMessage = null;
      _attendanceMatches = const [];
      _result = null;
      _recognizedMember = null;
    });
    try {
      final repository = ref.read(gymRepositoryProvider);
      final candidates = await repository.findAttendanceMembers(query);
      if (!mounted || generation != _attendanceLookupGeneration) return;
      if (candidates.isEmpty) {
        final isQrPayload =
            query.toLowerCase().startsWith('topgym:') ||
            query.toLowerCase().startsWith('logicfit:');
        setState(() {
          _lookupMessage = isQrPayload
              ? L10n.t('unknownQrCodeOrNoMatching0bbdfe')
              : L10n.t('noMemberMatchesThisNamePhone3dcc21');
          _scannerInputError = true;
        });
        return;
      }
      final clock = ref.read(businessClockProvider);
      final now = clock.nowUtc();
      final day = clock.cairoDate(now);
      final summaries = await Future.wait(
        candidates.map(
          (member) => repository.getMemberSummaryById(
            memberId: member.id,
            actor: widget.actorId,
            businessDate: day,
            nowUtc: now,
          ),
        ),
      );
      if (!mounted || generation != _attendanceLookupGeneration) return;
      final byId = {
        for (final summary in summaries.whereType<MemberSummary>())
          summary.member.id: summary,
      };
      final matches = candidates
          .map((member) => byId[member.id])
          .whereType<MemberSummary>()
          .toList(growable: false);
      if (matches.isEmpty) {
        setState(
          () => _lookupMessage = L10n.t('couldNotLoadThisMemberRefreshb444e4'),
        );
        return;
      }
      setState(() {
        _attendanceMatches = matches;
        _recognizedMember = matches.length == 1 ? matches.single : null;
        _lookupMessage = null;
        _scannerInputError = false;
      });
      AssistantWorkflowRuntime.session.completeEvent('attendance.member_found');
      if (matches.length == 1) {
        AssistantWorkflowRuntime.session.completeEvent(
          'attendance.member_selected',
        );
      }
    } catch (_) {
      if (mounted && generation == _attendanceLookupGeneration) {
        setState(() {
          _lookupMessage = L10n.t('localSearchFailedPleaseTryAgainf58350');
          _scannerInputError = true;
        });
      }
    } finally {
      if (mounted && generation == _attendanceLookupGeneration) {
        setState(() => _lookupBusy = false);
      }
    }
  }

  Future<void> _performAttendanceAction(MemberSummary summary) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _result = null;
      _lookupMessage = null;
    });
    final member = summary.member;
    final repository = ref.read(gymRepositoryProvider);
    final clock = ref.read(businessClockProvider);
    final now = clock.nowUtc();
    final businessDate = clock.cairoDate(now);
    try {
      final existingVisit = await repository.findAttendanceVisitForDay(
        memberId: member.id,
        businessDate: businessDate,
      );
      if (existingVisit != null) {
        if (existingVisit.checkOutAt != null) {
          setState(() {
            _result = existingVisit.checkoutType == 'auto_estimated'
                ? L10n.t('todaySVisitWasAutomaticallyClosed370df4')
                : L10n.t('todaySVisitIsAlreadyClosed031391');
          });
          return;
        }
        if (!_can(AppPermissionCatalog.attendanceCheckOut)) {
          throw StateError(L10n.t('youDoNotHavePermissionTo119831'));
        }
        final closed = await repository.manualCheckout(
          visitId: existingVisit.id,
          actor: widget.actorId,
          at: now,
        );
        if (closed) {
          AssistantWorkflowRuntime.session.completeEvent(
            'attendance.checkout.saved',
          );
        }
        final finalVisit = await repository.findAttendanceVisitForDay(
          memberId: member.id,
          businessDate: businessDate,
        );
        if (!mounted) return;
        widget.onRefresh();
        _attendanceLookupTimer?.cancel();
        _searchController.clear();
        _scanFocus.requestFocus();
        setState(() {
          _result = !closed
              ? L10n.t('sVisitWasAutomaticallyClosedAfterbc438e', [member.name])
              : finalVisit?.checkoutType == 'auto_estimated'
              ? L10n.t('visitAutomaticallyClosedAfterMinutes95d4d1')
              : L10n.t('checkedOut169b94', [member.name]);
          _attendanceMatches = const [];
          _recognizedMember = summary;
        });
        return;
      }
      if (!_can(AppPermissionCatalog.attendanceCheckIn)) {
        throw StateError(L10n.t('youDoNotHavePermissionTo119831'));
      }
      if (summary.status == 'archived') {
        throw StateError(L10n.t('archivedMembersCannotCheckInd1d8a9'));
      }
      final needsOverride = const {
        'expired',
        'frozen',
        'unsubscribed',
      }.contains(summary.status);
      String? reasonCode;
      if (needsOverride) {
        if (!_can(AppPermissionCatalog.attendanceOverride)) {
          throw StateError(
            L10n.t('membershipIsAManagerMustAuthorize588e4e', [
              summary.status == 'frozen'
                  ? L10n.t('frozen415d68')
                  : L10n.t('expired17a45a'),
            ]),
          );
        }
        final reasons = await repository.listAttendanceOverrideOptions();
        if (!mounted) return;
        if (reasons.isEmpty) {
          throw StateError(
            L10n.t('noApprovedOverrideReasonsAreAvailableff7a83'),
          );
        }
        reasonCode = await showTopGymDialog<String>(
          context: context,
          builder: (context) => _AttendanceOverrideDialog(reasons: reasons),
        );
        if (!mounted || reasonCode == null) return;
      }
      await repository.checkIn(
        memberId: member.id,
        instant: now,
        businessDate: businessDate,
        actor: widget.actorId,
        overrideReasonCode: reasonCode,
        authorizedOverride:
            needsOverride && _can(AppPermissionCatalog.attendanceOverride),
      );
      AssistantWorkflowRuntime.session.completeEvent(
        'attendance.checkin.saved',
      );
      if (!mounted) return;
      widget.onRefresh();
      _attendanceLookupTimer?.cancel();
      _searchController.clear();
      _scanFocus.requestFocus();
      setState(() {
        _result = L10n.t('checkedInSuccessfullyaa6bef', [member.name]);
        _attendanceMatches = const [];
        _recognizedMember = summary;
      });
    } on StateError catch (e) {
      if (mounted) setState(() => _result = e.message.toString());
    } catch (_) {
      if (mounted) {
        setState(() => _result = L10n.t('couldNotCheckInAVisit874564'));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (widget.isActive) _focusScannerAfterFrame();
      }
    }
  }

  Future<void> _checkout(String visitId) async {
    if (_busy || !_can(AppPermissionCatalog.attendanceCheckOut)) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(gymRepositoryProvider)
          .manualCheckout(
            visitId: visitId,
            actor: widget.actorId,
            at: ref.read(businessClockProvider).nowUtc(),
          );
      widget.onRefresh();
    } catch (e) {
      if (mounted) {
        TopGymNotification.show(
          context,
          L10n.t('couldNotRecordCheckoute2a87f', [L10n.current.error(e)]),
          type: TopGymNotificationType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _AttendanceStatisticsStrip extends StatelessWidget {
  const _AttendanceStatisticsStrip({
    required this.visits,
    required this.loading,
  });

  final List<AttendanceVisit> visits;
  final bool loading;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 560
          ? 5
          : constraints.maxWidth >= 360
          ? 3
          : 2;
      const gap = 8.0;
      final cardWidth = (constraints.maxWidth - gap * (columns - 1)) / columns;
      final inside = visits.where((visit) => visit.checkOutAt == null).length;
      final manual = visits
          .where(
            (visit) =>
                visit.checkOutAt != null &&
                visit.checkoutType != 'auto_estimated',
          )
          .length;
      final automatic = visits
          .where((visit) => visit.checkoutType == 'auto_estimated')
          .length;
      final overrides = visits
          .where((visit) => visit.overrideReasonCode != null)
          .length;
      final items = [
        (
          L10n.tr(context, 'todaySVisits91d82b'),
          visits.length,
          Icons.groups_rounded,
          Theme.of(context).colorScheme.primary,
        ),
        (
          L10n.tr(context, 'insideGymdeff6d'),
          inside,
          Icons.directions_run_rounded,
          TopGymSemanticColors.success,
        ),
        (
          L10n.tr(context, 'manualCheckouts890c98'),
          manual,
          Icons.logout_rounded,
          Theme.of(context).colorScheme.secondary,
        ),
        (
          L10n.tr(context, 'automaticCheckouts8a9191'),
          automatic,
          Icons.schedule_rounded,
          TopGymSemanticColors.warning,
        ),
        (
          L10n.tr(context, 'overridesba959b'),
          overrides,
          Icons.rule_rounded,
          Theme.of(context).colorScheme.error,
        ),
      ];
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final item in items)
            SizedBox(
              width: cardWidth,
              child: _AttendanceMetricCard(
                label: item.$1,
                value: loading ? '—' : TopGymDisplayFormat.number(item.$2),
                icon: item.$3,
                accent: item.$4,
              ),
            ),
        ],
      );
    },
  );
}

class _AttendanceMetricCard extends StatelessWidget {
  const _AttendanceMetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 19, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _AttendanceHistoryTable extends StatefulWidget {
  const _AttendanceHistoryTable({
    required this.visits,
    required this.membersById,
    required this.staffNames,
    required this.subscriptionsById,
    required this.canCheckout,
    required this.onSelect,
    required this.onCheckout,
  });

  final List<AttendanceVisit> visits;
  final Map<String, Member> membersById;
  final Map<String, String> staffNames;
  final Map<String, Subscription> subscriptionsById;
  final bool canCheckout;
  final void Function(AttendanceVisit visit, Member? member) onSelect;
  final ValueChanged<String> onCheckout;

  @override
  State<_AttendanceHistoryTable> createState() =>
      _AttendanceHistoryTableState();
}

class _AttendanceHistoryTableState extends State<_AttendanceHistoryTable> {
  int _page = 0;
  static const _pageSize = 5;
  List<AttendanceVisit> get visits => widget.visits;
  Map<String, Member> get membersById => widget.membersById;
  Map<String, String> get staffNames => widget.staffNames;
  Map<String, Subscription> get subscriptionsById => widget.subscriptionsById;
  void onSelect(AttendanceVisit visit, Member? member) =>
      widget.onSelect(visit, member);
  void onCheckout(String id) => widget.onCheckout(id);
  @override
  void didUpdateWidget(covariant _AttendanceHistoryTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visits.map((v) => v.id).join() !=
        visits.map((v) => v.id).join()) {
      _page = 0;
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final theme = Theme.of(context);
      final pages = (visits.length / _pageSize).ceil().clamp(1, 1000000);
      final pageRows = visits.skip(_page * _pageSize).take(_pageSize).toList();
      final tableWidth = constraints.maxWidth < 1050
          ? 1050.0
          : constraints.maxWidth;
      final wide = tableWidth >= 940;
      return Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: tableWidth,
                height: constraints.maxHeight - 48,
                child: Column(
                  children: [
                    if (wide)
                      Container(
                        key: const ValueKey('attendance-history-table-header'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest
                              .withValues(
                                alpha: theme.brightness == Brightness.dark
                                    ? .58
                                    : .72,
                              ),
                          border: Border(
                            bottom: BorderSide(
                              color: theme.colorScheme.outlineVariant,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: _AttendanceTableHeading(
                                L10n.tr(context, 'member02e6a3'),
                              ),
                            ),
                            Expanded(
                              flex: 1,
                              child: _AttendanceTableHeading(
                                L10n.tr(context, 'memberCode8522fb'),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: _AttendanceTableHeading(
                                L10n.tr(context, 'packageDurationaebbaa'),
                              ),
                            ),
                            Expanded(
                              flex: 1,
                              child: _AttendanceTableHeading(
                                L10n.tr(context, 'dated94d70'),
                              ),
                            ),
                            Expanded(
                              flex: 1,
                              child: _AttendanceTableHeading(
                                L10n.tr(context, 'checkIn3337f2'),
                              ),
                            ),
                            Expanded(
                              flex: 1,
                              child: _AttendanceTableHeading(
                                L10n.tr(context, 'checkout642d83'),
                              ),
                            ),
                            Expanded(
                              flex: 1,
                              child: _AttendanceTableHeading(
                                L10n.tr(context, 'durationfbd816'),
                              ),
                            ),
                            Expanded(
                              flex: 1,
                              child: _AttendanceTableHeading(
                                L10n.tr(context, 'statusd63704'),
                              ),
                            ),
                            Expanded(
                              flex: 1,
                              child: _AttendanceTableHeading(
                                L10n.tr(context, 'staffMember130fe1'),
                              ),
                            ),
                            SizedBox(
                              width: 52,
                              child: _AttendanceTableHeading(
                                L10n.tr(context, 'action1cba3a'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: ListView.separated(
                        key: const ValueKey('attendance-history-rows'),
                        itemCount: pageRows.length,
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          thickness: 1,
                          color: theme.colorScheme.outlineVariant.withValues(
                            alpha: .55,
                          ),
                        ),
                        itemBuilder: (context, index) {
                          final visit = pageRows[index];
                          final member = membersById[visit.memberId];
                          return _AttendanceHistoryRow(
                            key: ValueKey('attendance-history-row-${visit.id}'),
                            visit: visit,
                            member: member,
                            wide: wide,
                            staffName: visit.staffId == 'system:auto-checkout'
                                ? L10n.tr(context, 'system1a543a')
                                : (staffNames[visit.staffId] ??
                                      L10n.tr(context, 'staffMember510d61')),
                            subscription: visit.subscriptionId == null
                                ? null
                                : subscriptionsById[visit.subscriptionId],
                            canCheckout: widget.canCheckout,
                            onTap: () => onSelect(visit, member),
                            onCheckout: () => onCheckout(visit.id),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: L10n.tr(context, 'previousPagef42b4e'),
                  onPressed: _page > 0 ? () => setState(() => _page--) : null,
                  icon: const Icon(Icons.chevron_right),
                ),
                Text(
                  '${TopGymDisplayFormat.number(_page + 1)} / ${TopGymDisplayFormat.number(pages)} | ${TopGymDisplayFormat.number(visits.length)}',
                ),
                IconButton(
                  tooltip: L10n.tr(context, 'nextPagedaebc8'),
                  onPressed: _page + 1 < pages
                      ? () => setState(() => _page++)
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _AttendanceTableHeading extends StatelessWidget {
  const _AttendanceTableHeading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    textAlign: TextAlign.center,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: Theme.of(context).textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w800,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

class _AttendanceHistoryRow extends StatelessWidget {
  const _AttendanceHistoryRow({
    super.key,
    required this.visit,
    required this.member,
    required this.wide,
    required this.staffName,
    required this.subscription,
    required this.canCheckout,
    required this.onTap,
    required this.onCheckout,
  });

  final AttendanceVisit visit;
  final Member? member;
  final bool wide;
  final String staffName;
  final Subscription? subscription;
  final bool canCheckout;
  final VoidCallback onTap;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final open = visit.checkOutAt == null;
    final automatic = visit.checkoutType == 'auto_estimated';
    final statusLabel = open
        ? L10n.tr(context, 'insideGymdeff6d')
        : automatic
        ? L10n.tr(context, 'automaticCheckouta213b8')
        : L10n.tr(context, 'checkedOut2b621a');
    final statusColor = open
        ? TopGymSemanticColors.warning
        : TopGymSemanticColors.success;
    final checkout = visit.checkOutAt == null
        ? L10n.tr(context, 'awaitingCheckout61fcb3')
        : '${_time(visit.checkOutAt!)} • ${_checkoutTypeLabel(visit.checkoutType)}';
    final memberName =
        member?.name ??
        L10n.tr(context, 'membere010be', [visit.memberId.substring(0, 8)]);
    final identity = member?.memberCode ?? '—';
    final package = subscription == null
        ? '—'
        : '${subscription!.planNameSnapshot} • ${subscription!.membershipTypeNameSnapshot}';
    final duration = visit.checkOutAt == null
        ? '—'
        : _attendanceDurationLabel(
            visit.checkOutAt!.difference(visit.checkInAt),
          );
    final staff = visit.overrideReasonCode == null
        ? staffName
        : '$staffName • ${visit.overrideReasonCode}';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        hoverColor: theme.colorScheme.primary.withValues(alpha: .035),
        focusColor: theme.colorScheme.primary.withValues(alpha: .07),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: wide ? 12 : 10,
            vertical: wide ? 7 : 9,
          ),
          child: wide
              ? Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: _AttendanceCell(
                        child: Text(
                          memberName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: _AttendanceCell(
                        child: Text(
                          identity,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: _AttendanceCell(
                        child: Text(
                          package,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: _AttendanceCell(
                        child: Text(
                          _shortDate(visit.businessDate),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: _AttendanceCell(
                        child: Text(
                          _time(visit.checkInAt),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: _AttendanceCell(
                        child: Text(
                          visit.checkOutAt == null
                              ? '—'
                              : _time(visit.checkOutAt!),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: _AttendanceCell(
                        child: Text(duration, style: theme.textTheme.bodySmall),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: _AttendanceCell(
                        child: _AttendanceVisitBadge(
                          label: statusLabel,
                          color: statusColor,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: _AttendanceCell(
                        child: Text(
                          staff,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: visit.overrideReasonCode == null
                                ? theme.colorScheme.onSurfaceVariant
                                : theme.colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 52,
                      child: open && canCheckout
                          ? Tooltip(
                              message: L10n.tr(
                                context,
                                'recordManualCheckout30e86d',
                              ),
                              child: IconButton(
                                key: ValueKey(
                                  'attendance-checkout-${visit.id}',
                                ),
                                onPressed: onCheckout,
                                icon: const Icon(Icons.logout_rounded),
                                visualDensity: VisualDensity.compact,
                                color: theme.colorScheme.primary,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  memberName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _AttendanceVisitBadge(
                                label: statusLabel,
                                color: statusColor,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${member?.memberCode ?? '—'} • ${member?.phone ?? '—'} • ${_shortDate(visit.businessDate)}',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            L10n.tr(context, 'inOutd9f69c', [
                              _time(visit.checkInAt),
                              checkout,
                            ]),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                          if (visit.overrideReasonCode != null) ...[
                            const SizedBox(height: 3),
                            Text(
                              L10n.tr(context, 'override379b79', [
                                visit.overrideReasonCode,
                              ]),
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.error,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (open) ...[
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        key: ValueKey('attendance-checkout-${visit.id}'),
                        onPressed: onCheckout,
                        icon: const Icon(Icons.logout_rounded, size: 17),
                        label: Text(L10n.tr(context, 'checkout106dfb')),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

class _AttendanceCell extends StatelessWidget {
  const _AttendanceCell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 5),
    child: Center(child: child),
  );
}

class _AttendanceVisitBadge extends StatelessWidget {
  const _AttendanceVisitBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .11),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: color,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _AttendanceCameraScanDialog extends StatefulWidget {
  const _AttendanceCameraScanDialog({required this.onUseUsb});
  final VoidCallback onUseUsb;

  @override
  State<_AttendanceCameraScanDialog> createState() =>
      _AttendanceCameraScanDialogState();
}

class _AttendanceCameraScanDialogState
    extends State<_AttendanceCameraScanDialog> {
  Timer? _availabilityTimer;
  String _status = L10n.t('lookingForAnAvailableCamera5b816a');
  bool _cameraUnavailable = false;
  bool _scanDelivered = false;

  @override
  void initState() {
    super.initState();
    _availabilityTimer = Timer(const Duration(seconds: 8), () {
      if (mounted && _status == L10n.t('lookingForAnAvailableCamera5b816a')) {
        setState(() {
          _status = L10n.t('noCameraFoundUseAUsba1c081');
          _cameraUnavailable = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _availabilityTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      key: const ValueKey('attendance-camera-dialog'),
      title: Row(
        children: [
          const Icon(Icons.qr_code_scanner_rounded),
          const SizedBox(width: 10),
          Expanded(child: Text(L10n.tr(context, 'scanQrWithCamerae4ea88'))),
          IconButton(
            tooltip: L10n.tr(context, 'close5bf826'),
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 320,
                width: double.infinity,
                child: ReaderWidget(
                  key: const ValueKey('attendance-camera-reader'),
                  codeFormat: Format.qrCode,
                  tryHarder: true,
                  resolution: ResolutionPreset.medium,
                  showGallery: false,
                  showFlashlight: false,
                  onControllerCreated: (controller, error) {
                    if (!mounted) return;
                    _availabilityTimer?.cancel();
                    setState(() {
                      _cameraUnavailable = controller == null || error != null;
                      _status = error != null
                          ? L10n.tr(context, 'couldNotStartCamera9b6640', [
                              error.toString(),
                            ])
                          : controller == null
                          ? L10n.tr(context, 'noAvailableCameraFound38e74d')
                          : L10n.tr(context, 'cameraIsActivePointItAtdc9d1b');
                    });
                  },
                  onScan: (code) {
                    final value = code.text?.trim();
                    if (!_scanDelivered &&
                        mounted &&
                        code.isValid &&
                        value != null &&
                        value.isNotEmpty) {
                      _scanDelivered = true;
                      Navigator.of(context).pop(value);
                    }
                  },
                  loading: const ColoredBox(
                    color: Color(0xff101a30),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  _cameraUnavailable
                      ? Icons.videocam_off_rounded
                      : Icons.videocam_rounded,
                  color: _cameraUnavailable
                      ? theme.colorScheme.error
                      : theme.colorScheme.primary,
                  size: 19,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _status,
                    key: const ValueKey('attendance-camera-status'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: _cameraUnavailable
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton.icon(
          key: const ValueKey('attendance-camera-usb-fallback'),
          onPressed: widget.onUseUsb,
          icon: const Icon(Icons.keyboard_outlined),
          label: Text(L10n.tr(context, 'usbReaderManualInput3af373')),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(L10n.tr(context, 'cancele776b0')),
        ),
      ],
    );
  }
}

class _AttendanceLookupPanel extends StatelessWidget {
  const _AttendanceLookupPanel({
    required this.controller,
    required this.focusNode,
    required this.searchBusy,
    required this.message,
    required this.matches,
    required this.selectedMemberId,
    required this.visitsByMember,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
    required this.onSelect,
    required this.panelHeight,
    required this.maxResultsHeight,
    required this.memberPanel,
    required this.onAction,
    required this.canCheckIn,
    required this.canCheckOut,
    required this.canOverride,
    required this.actionBusy,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool searchBusy;
  final String? message;
  final List<MemberSummary> matches;
  final String? selectedMemberId;
  final Map<String, AttendanceVisit> visitsByMember;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;
  final VoidCallback onClear;
  final ValueChanged<MemberSummary> onSelect;
  final double panelHeight;
  final double maxResultsHeight;
  final Widget memberPanel;
  final ValueChanged<MemberSummary> onAction;
  final bool canCheckIn;
  final bool canCheckOut;
  final bool canOverride;
  final bool actionBusy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: panelHeight,
      child: Card(
        clipBehavior: Clip.none,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      L10n.tr(context, 'findAMembera2ceab'),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const ValueKey('attendance-member-lookup'),
                      controller: controller,
                      focusNode: focusNode,
                      textInputAction: TextInputAction.done,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: IconButton(
                          tooltip: L10n.tr(context, 'clearSearch2d8ed6'),
                          onPressed: onClear,
                          icon: const Icon(Icons.clear_rounded),
                        ),
                        hintText: L10n.tr(
                          context,
                          'searchByNamePhoneMemberCodeaf05c7',
                        ),
                      ),
                      onChanged: onChanged,
                      onSubmitted: (_) => onSubmitted(),
                    ),
                    if (searchBusy) ...[
                      const SizedBox(height: 8),
                      const LinearProgressIndicator(
                        key: ValueKey('attendance-search-loading'),
                      ),
                    ],
                    if (message != null && matches.isEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        message!,
                        key: const ValueKey('attendance-search-feedback'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color:
                              message ==
                                      L10n.tr(
                                        context,
                                        'unknownQrCodeOrNoMatching0bbdfe',
                                      ) ||
                                  message!.startsWith(
                                    L10n.tr(context, 'failed99c695'),
                                  )
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Expanded(child: SingleChildScrollView(child: memberPanel)),
                  ],
                ),
              ),
            ),
            if (matches.isNotEmpty)
              PositionedDirectional(
                start: 12,
                end: 12,
                top: 112,
                child: Material(
                  key: const ValueKey('attendance-floating-search-panel'),
                  elevation: 4,
                  color: theme.colorScheme.surface,
                  shadowColor: theme.colorScheme.primary.withValues(alpha: .20),
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: maxResultsHeight),
                    child: ListView.separated(
                      key: const ValueKey('attendance-search-results'),
                      shrinkWrap: true,
                      primary: false,
                      padding: const EdgeInsets.all(8),
                      itemCount: matches.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final summary = matches[index];
                        final visit = visitsByMember[summary.member.id];
                        final visitStatus = visit == null
                            ? L10n.tr(context, 'noVisitToday82a5e3')
                            : visit.checkOutAt == null
                            ? L10n.tr(context, 'insideGymdeff6d')
                            : visit.checkoutType == 'auto_estimated'
                            ? L10n.tr(context, 'automaticCheckouta213b8')
                            : L10n.tr(context, 'checkedOut2b621a');
                        final ineligible = const {
                          'expired',
                          'frozen',
                          'unsubscribed',
                        }.contains(summary.status);
                        final permittedAction = visit == null
                            ? canCheckIn
                            : visit.checkOutAt == null && canCheckOut;
                        return _AttendanceSearchResultCard(
                          key: ValueKey(
                            'attendance-result-card-${summary.member.id}',
                          ),
                          summary: summary,
                          visitStatus: visitStatus,
                          selected: selectedMemberId == summary.member.id,
                          onTap: () => onSelect(summary),
                          actionLabel: visit?.checkOutAt != null
                              ? L10n.tr(context, 'visited9de1e6')
                              : visit != null
                              ? L10n.tr(context, 'checkOut9402ad')
                              : L10n.tr(context, 'checkIn766900'),
                          onAction:
                              !actionBusy &&
                                  permittedAction &&
                                  summary.status != 'archived' &&
                                  (!ineligible || canOverride)
                              ? () => onAction(summary)
                              : null,
                        );
                      },
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AttendanceSearchResultCard extends StatelessWidget {
  const _AttendanceSearchResultCard({
    super.key,
    required this.summary,
    required this.visitStatus,
    required this.selected,
    required this.onTap,
    required this.actionLabel,
    required this.onAction,
  });

  final MemberSummary summary;
  final String visitStatus;
  final String actionLabel;
  final VoidCallback? onAction;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final member = summary.member;
    final subscription =
        summary.currentSubscription ?? summary.latestSubscription;
    final statusColor = TopGymSemanticColors.subscriptionStatus(
      summary.status,
      dark: theme.brightness == Brightness.dark,
    );
    return Material(
      color: selected
          ? theme.colorScheme.primaryContainer.withValues(alpha: .40)
          : theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
        side: BorderSide(
          color: selected
              ? theme.colorScheme.primary.withValues(alpha: .70)
              : theme.dividerColor,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final identity = Row(
                children: [
                  UserAvatar(photoPath: summary.photoPath, size: 36),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          member.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${member.memberCode} • ${member.phone}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          '${subscription == null ? L10n.tr(context, 'noMembership45130e') : L10n.tr(context, 'expiresbae8d2', [_shortDate(subscription.endDateInclusive)])} • ${subscription?.planNameSnapshot ?? L10n.tr(context, 'noPackage668df4')} • ${subscription?.membershipTypeNameSnapshot ?? L10n.tr(context, 'noMembershipbc5f86')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
              final status = Row(
                children: [
                  _AttendanceCompactStatus(
                    label: _attendanceMembershipStatusLabel(summary.status),
                    color: statusColor,
                  ),
                  const SizedBox(width: 5),
                  _AttendanceCompactStatus(
                    label: visitStatus,
                    color: visitStatus == L10n.tr(context, 'insideGymdeff6d')
                        ? TopGymSemanticColors.success
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const Spacer(),
                  Tooltip(
                    message: onAction == null
                        ? L10n.tr(
                            context,
                            'thisActionIsUnavailableForThed9d93a',
                          )
                        : actionLabel,
                    child: IconButton(
                      key: ValueKey('attendance-result-action-${member.id}'),
                      onPressed: onAction,
                      icon: Icon(
                        visitStatus == L10n.tr(context, 'insideGymdeff6d')
                            ? Icons.logout_rounded
                            : Icons.login_rounded,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              );
              if (constraints.maxWidth < 720) {
                if (constraints.maxWidth < 360) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [identity, const SizedBox(height: 8), status],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [identity, const SizedBox(height: 8), status],
                );
              }
              return Row(
                children: [
                  Expanded(flex: 4, child: identity),
                  const SizedBox(width: 8),
                  Flexible(flex: 3, child: status),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _AttendanceCompactStatus extends StatelessWidget {
  const _AttendanceCompactStatus({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 110),
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: color,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _AttendanceMemberEmptyPanel extends StatelessWidget {
  const _AttendanceMemberEmptyPanel();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.badge_outlined,
            size: 38,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          Text(
            L10n.tr(context, 'memberDetails8df84a'),
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            L10n.tr(context, 'searchForAMemberAndSelectbc6945'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );
}

class _AttendanceRecognitionCard extends StatelessWidget {
  const _AttendanceRecognitionCard({
    super.key,
    required this.summary,
    required this.actionLabel,
    required this.onAttendance,
    this.feedback,
    this.disabledReason,
  });

  final MemberSummary summary;
  final String actionLabel;
  final VoidCallback? onAttendance;
  final String? feedback;
  final String? disabledReason;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final member = summary.member;
    final subscription =
        summary.currentSubscription ?? summary.latestSubscription;
    final statusColor = TopGymSemanticColors.subscriptionStatus(
      summary.status,
      dark: theme.brightness == Brightness.dark,
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              UserAvatar(photoPath: summary.photoPath, size: 36),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.name,
                      key: const ValueKey('attendance-recognized-name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${member.memberCode} • ${member.phone}',
                      key: const ValueKey('attendance-recognized-identity'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                key: const ValueKey('attendance-recognized-status'),
                child: _AttendanceCompactStatus(
                  label: _attendanceMembershipStatusLabel(summary.status),
                  color: statusColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                subscription?.planNameSnapshot ??
                    L10n.tr(context, 'noMembership45130e'),
                key: const ValueKey('attendance-recognized-plan'),
                style: theme.textTheme.bodySmall,
              ),
              Text(
                subscription?.membershipTypeNameSnapshot ?? '—',
                key: const ValueKey('attendance-recognized-type'),
                style: theme.textTheme.bodySmall,
              ),
              Text(
                subscription == null
                    ? '—'
                    : '${_shortDate(subscription.startDate)} — ${_shortDate(subscription.endDateInclusive)}',
                key: const ValueKey('attendance-recognized-date-range'),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Tooltip(
            message: disabledReason ?? actionLabel,
            child: FilledButton.icon(
              key: ValueKey('attendance-action-${member.id}'),
              onPressed: onAttendance,
              icon: Icon(
                actionLabel == L10n.tr(context, 'checkOut9402ad')
                    ? Icons.logout_rounded
                    : Icons.login_rounded,
                size: 18,
              ),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 36)),
              label: Text(actionLabel),
            ),
          ),
          if (disabledReason != null || feedback != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                L10n.of(context).feedback(feedback ?? disabledReason!),
                key: feedback != null
                    ? const ValueKey('attendance-action-feedback')
                    : ValueKey('attendance-action-disabled-${member.id}'),
                style: theme.textTheme.labelSmall,
              ),
            ),
        ],
      ),
    );
  }
}

String _attendanceMembershipStatusLabel(String status) => switch (status) {
  'active' => L10n.t('active6cf44b'),
  'expiring' => L10n.t('expiringSoon64a41a'),
  'expired' => L10n.t('expired17a45a'),
  'frozen' => L10n.t('frozen415d68'),
  'unsubscribed' => L10n.t('noActiveMembership820349'),
  'archived' => L10n.t('archived9742be'),
  _ => status,
};

class _AttendanceOverrideDialog extends StatefulWidget {
  const _AttendanceOverrideDialog({required this.reasons});
  final List<AttendanceOverrideOption> reasons;

  @override
  State<_AttendanceOverrideDialog> createState() =>
      _AttendanceOverrideDialogState();
}

class _AttendanceOverrideDialogState extends State<_AttendanceOverrideDialog> {
  String? code;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(L10n.tr(context, 'authorizeAttendanceOverridea1f07a')),
    content: SizedBox(
      width: 360,
      child: DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: code,
        decoration: InputDecoration(
          labelText: L10n.tr(context, 'overrideReasonRequired44eca5'),
        ),
        items: widget.reasons
            .map(
              (reason) => DropdownMenuItem(
                value: reason.code,
                child: Text(
                  L10n.of(context).known(reason.labelAr),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(),
        onChanged: (value) => setState(() => code = value),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(L10n.tr(context, 'cancele776b0')),
      ),
      FilledButton(
        onPressed: code == null ? null : () => Navigator.pop(context, code),
        child: Text(L10n.tr(context, 'confirmAndRecord4a76f6')),
      ),
    ],
  );
}

String _normalizeAttendance(String value) {
  var normalized = value.toLowerCase().replaceAll(RegExp(r'\s+'), '');
  const digits = <String, String>{
    '٠': '0',
    '١': '1',
    '٢': '2',
    '٣': '3',
    '٤': '4',
    '٥': '5',
    '٦': '6',
    '٧': '7',
    '٨': '8',
    '٩': '9',
  };
  digits.forEach(
    (digit, ascii) => normalized = normalized.replaceAll(digit, ascii),
  );
  for (var index = 0; index < 10; index++) {
    normalized = normalized.replaceAll(
      String.fromCharCode(0x06f0 + index),
      '$index',
    );
  }
  return normalized
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ى', 'ي');
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });
  final IconData icon;
  final String title, message;
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 42,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(TopGymRadius.medium),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(
            Icons.info_outline,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    ),
  );
}

String _checkoutTypeLabel(String? value) => value == 'manual'
    ? L10n.t('manualff83aa')
    : value == 'auto_estimated'
    ? L10n.t('automaticbbf6d1')
    : L10n.t('notRecorded217215');

Widget _visitDetail(String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 5),
  child: Row(
    children: [
      SizedBox(width: 115, child: Text(label)),
      const SizedBox(width: 10),
      Expanded(child: Text(value, textAlign: TextAlign.end)),
    ],
  ),
);

String _time(DateTime value) =>
    TopGymDisplayFormat.time(_displayBusinessClock.cairoLocalDateTime(value));

String _attendanceDurationLabel(Duration value) {
  final minutes = value.inMinutes;
  if (minutes < 60) return L10n.t('minfaf1ec', [minutes]);
  final hours = minutes ~/ 60;
  final remainder = minutes % 60;
  return remainder == 0
      ? L10n.t('hoursa189bf', [hours])
      : L10n.t('hMin64eca9', [hours, remainder]);
}

String _shortDate(DateTime value) => TopGymDisplayFormat.date(value);
