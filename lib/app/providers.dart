import '../features/sessions/data/sessions_repository.dart';
import '../features/store/data/store_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/local/app_database.dart';
import '../data/repositories/gym_repository.dart';
import '../cloud/owner_access.dart';
import '../cloud/supabase_bootstrap.dart';
import '../cloud/sync_service.dart';
import '../domain/business_clock.dart';
import '../domain/calendar_rules.dart';
import '../security/local_auth_service.dart';
import '../features/settings/data/system_settings_repository.dart';
import '../features/settings/domain/system_settings.dart';
import '../features/branches/data/branch_repository.dart';
import '../features/branches/domain/branch_authorization_service.dart';
import '../features/branches/domain/branch_constants.dart';
import '../features/users_access/data/users_access_repository.dart';
import '../features/expenses/data/expenses_repository.dart';

final dashboardSummaryProvider =
    FutureProvider.family<DashboardSummary, DateTime>((ref, day) {
      final clock = ref.watch(businessClockProvider);
      final normalizedDay = DateTime(day.year, day.month, day.day);
      return ref
          .watch(gymRepositoryProvider)
          .getDashboardSummary(
            businessDate: normalizedDay,
            nowUtc: clock.nowUtc(),
            dayStartUtc: clock.cairoDayStartUtc(normalizedDay),
            nextDayStartUtc: clock.cairoNextDayStartUtc(normalizedDay),
          );
    });

typedef DashboardAnalyticsRange = ({
  DateTime start,
  DateTime end,
  int expiringWithinDays,
});

final dashboardAnalyticsProvider =
    FutureProvider.family<DashboardAnalytics, DashboardAnalyticsRange>((
      ref,
      range,
    ) {
      final clock = ref.watch(businessClockProvider);
      final today = dateOnly(clock.cairoDate(clock.nowUtc()));
      final start = dateOnly(range.start);
      final end = dateOnly(range.end);
      final days =
          <({DateTime day, DateTime startUtc, DateTime nextDayStartUtc})>[];
      for (
        var day = start;
        !day.isAfter(end);
        day = DateTime(day.year, day.month, day.day + 1)
      ) {
        days.add((
          day: day,
          startUtc: clock.cairoDayStartUtc(day),
          nextDayStartUtc: clock.cairoNextDayStartUtc(day),
        ));
      }
      return ref
          .watch(gymRepositoryProvider)
          .getDashboardAnalytics(
            calendarDays: days,
            asOfDate: today,
            expiringWithinDays: range.expiringWithinDays,
          );
    });

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

final gymRepositoryProvider = Provider<GymRepository>((ref) {
  final session = ref.watch(branchSessionProvider);
  return GymRepository(
    ref.watch(appDatabaseProvider),
    branchId: session.activeBranchId ?? BranchBootstrap.mainId,
    actorId: session.userId,
  );
});

final branchRepositoryProvider = Provider<BranchRepository>(
  (ref) => BranchRepository(ref.watch(appDatabaseProvider)),
);

final usersAccessRepositoryProvider = Provider<UsersAccessRepository>(
  (ref) => UsersAccessRepository(ref.watch(appDatabaseProvider)),
);

final expensesRepositoryProvider = Provider<ExpensesRepository>((ref) {
  final session = ref.watch(branchSessionProvider);
  return ExpensesRepository(
    ref.watch(appDatabaseProvider),
    branchId: session.activeBranchId ?? BranchBootstrap.mainId,
    actorId: session.userId ?? '',
  );
});

final branchSectionsProvider =
    FutureProvider.family<List<BranchSection>, String>(
      (ref, branchId) =>
          ref.watch(branchRepositoryProvider).listSections(branchId),
    );

final branchAuthorizationServiceProvider = Provider<BranchAuthorizationService>(
  (ref) => BranchAuthorizationService(ref.watch(appDatabaseProvider)),
);

final branchSessionProvider =
    NotifierProvider<BranchSessionController, BranchSessionState>(
      BranchSessionController.new,
    );

class BranchSessionState {
  const BranchSessionState({
    this.userId,
    this.branches = const [],
    this.activeBranchId,
    this.isLoading = false,
    this.error,
  });

  final String? userId;
  final List<Branche> branches;
  final String? activeBranchId;
  final bool isLoading;
  final String? error;

  Branche? get activeBranch {
    for (final branch in branches) {
      if (branch.id == activeBranchId) return branch;
    }
    return null;
  }

  BranchSessionState copyWith({
    String? userId,
    List<Branche>? branches,
    String? activeBranchId,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) => BranchSessionState(
    userId: userId ?? this.userId,
    branches: branches ?? this.branches,
    activeBranchId: activeBranchId ?? this.activeBranchId,
    isLoading: isLoading ?? this.isLoading,
    error: clearError ? null : error ?? this.error,
  );
}

class BranchSessionController extends Notifier<BranchSessionState> {
  @override
  BranchSessionState build() => const BranchSessionState();

  Future<void> loadForUser(String userId) async {
    state = state.copyWith(userId: userId, isLoading: true, clearError: true);
    try {
      final repository = ref.read(branchRepositoryProvider);
      final branches = await repository.listForUser(userId);
      final active = branches.where((branch) => branch.isActive).toList();
      if (active.isEmpty) {
        throw StateError('No active branch is assigned to this account.');
      }
      final preferred = await repository.preferredBranchId(userId);
      final selected = active.any((branch) => branch.id == preferred)
          ? preferred!
          : active.any((branch) => branch.id == BranchBootstrap.mainId)
          ? BranchBootstrap.mainId
          : active.first.id;
      if (preferred != selected) {
        await repository.selectBranch(userId: userId, branchId: selected);
      }
      state = BranchSessionState(
        userId: userId,
        branches: active,
        activeBranchId: selected,
      );
    } on Object catch (error) {
      state = state.copyWith(isLoading: false, error: error.toString());
      rethrow;
    }
  }

  /// Refreshes branch choices without reinitializing the authenticated staff
  /// context. Administrative edits should not behave like another login.
  Future<void> refreshForCurrentUser() async {
    final userId = state.userId;
    if (userId == null) return;

    final previous = state;
    try {
      final repository = ref.read(branchRepositoryProvider);
      final branches = await repository.listForUser(userId);
      final active = branches.where((branch) => branch.isActive).toList();
      if (active.isEmpty) {
        throw StateError('No active branch is assigned to this account.');
      }

      final current = previous.activeBranchId;
      final selected = active.any((branch) => branch.id == current)
          ? current!
          : active.any((branch) => branch.id == BranchBootstrap.mainId)
          ? BranchBootstrap.mainId
          : active.first.id;
      final preferred = await repository.preferredBranchId(userId);
      if (preferred != selected) {
        await repository.selectBranch(userId: userId, branchId: selected);
      }

      state = previous.copyWith(
        branches: active,
        activeBranchId: selected,
        isLoading: false,
        clearError: true,
      );
    } on Object catch (error) {
      // Keep the last valid branch context while reporting the refresh error.
      // A settings save must not briefly invalidate the active shell context.
      state = previous.copyWith(error: error.toString());
      rethrow;
    }
  }

  Future<void> select(String branchId) async {
    final userId = state.userId;
    if (userId == null) throw StateError('No authenticated employee session.');
    final prior = state;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ref
          .read(branchRepositoryProvider)
          .selectBranch(userId: userId, branchId: branchId);
      state = prior.copyWith(activeBranchId: branchId, clearError: true);
    } on Object catch (error) {
      state = prior.copyWith(error: error.toString());
      rethrow;
    }
  }
}

final systemSettingsRepositoryProvider = Provider<SystemSettingsRepository>(
  (ref) => SystemSettingsRepository(ref.watch(appDatabaseProvider)),
);

final systemSettingsProvider =
    NotifierProvider<SystemSettingsController, SystemSettings>(
      SystemSettingsController.new,
    );

class SystemSettingsController extends Notifier<SystemSettings> {
  @override
  SystemSettings build() => const SystemSettings();

  Future<void> load() async {
    state = await ref.read(systemSettingsRepositoryProvider).load();
  }

  void preview(SystemSettings value) {
    if (value.isValid) {
      state = value;
      ref
          .read(themeModeProvider.notifier)
          .setMode(ThemeMode.values.byName(value.themeMode));
    }
  }

  Future<void> save({
    required String actorId,
    required SystemSettings value,
  }) async {
    await ref
        .read(systemSettingsRepositoryProvider)
        .save(actorId: actorId, settings: value);
    preview(value);
  }
}

final businessClockProvider = Provider<BusinessClock>((ref) => BusinessClock());

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.system;

  void setMode(ThemeMode mode) => state = mode;

  void toggle({Brightness effectiveBrightness = Brightness.light}) {
    final currentlyDark =
        state == ThemeMode.dark ||
        (state == ThemeMode.system && effectiveBrightness == Brightness.dark);
    state = currentlyDark ? ThemeMode.light : ThemeMode.dark;
  }
}

final localAuthServiceProvider = Provider<LocalAuthService>(
  (ref) => LocalAuthService(ref.watch(appDatabaseProvider)),
);

/// Holds the authenticated local employee in application scope so a rebuild of
/// the login gate cannot discard a session while entering the selected branch.
final staffSessionProvider =
    NotifierProvider<StaffSessionController, LocalStaffSession?>(
      StaffSessionController.new,
    );

class StaffSessionController extends Notifier<LocalStaffSession?> {
  @override
  LocalStaffSession? build() => null;

  void establish(LocalStaffSession session) => state = session;

  void clear() => state = null;
}

final supabaseSyncServiceProvider = Provider<SupabaseSyncService?>((ref) {
  final client = SupabaseBootstrap.client;
  if (client == null) return null;
  return SupabaseSyncService(ref.watch(appDatabaseProvider), client);
});

final supabaseOwnerAuthProvider = Provider<SupabaseOwnerAuth?>((ref) {
  final client = SupabaseBootstrap.client;
  return client == null ? null : SupabaseOwnerAuth(client);
});

final supabaseOwnerReadRepositoryProvider =
    Provider<SupabaseOwnerReadRepository?>((ref) {
      final client = SupabaseBootstrap.client;
      return client == null ? null : SupabaseOwnerReadRepository(client);
    });

final databaseInitializationProvider = FutureProvider<void>((ref) async {
  if (kIsWeb) return;
  final database = ref.watch(appDatabaseProvider);
  await ref.watch(branchRepositoryProvider).ensureBootstrap();
  await database.seedApprovedPlans();
  await ref.read(systemSettingsProvider.notifier).load();
  ref
      .read(themeModeProvider.notifier)
      .setMode(
        ThemeMode.values.byName(ref.read(systemSettingsProvider).themeMode),
      );
  // Startup belongs to the database lifetime, not the selected branch. Watching
  // the branch-scoped repository here restarts initialization during login and
  // can dispose the gate before it commits the authenticated staff session.
  // Reconciliation already processes overdue visits across every branch.
  await GymRepository(database).closeDueVisits(
    now: ref.read(businessClockProvider).nowUtc(),
    systemActor: 'system:auto-checkout',
  );
});

final storeRepositoryProvider = Provider<StoreRepository>((ref) {
  final session = ref.watch(branchSessionProvider);
  return StoreRepository(
    ref.watch(appDatabaseProvider),
    branchId: session.activeBranchId ?? BranchBootstrap.mainId,
    actorId: session.userId ?? '',
  );
});

final sessionsRepositoryProvider = Provider<SessionsRepository>((ref) {
  final session = ref.watch(branchSessionProvider);
  return SessionsRepository(
    ref.watch(appDatabaseProvider),
    branchId: session.activeBranchId ?? BranchBootstrap.mainId,
    actorId: session.userId ?? '',
  );
});
