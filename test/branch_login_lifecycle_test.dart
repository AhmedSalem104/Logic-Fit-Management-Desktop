import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/app_root.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/features/branches/data/branch_repository.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  testWidgets('branch entry survives SQLite work spanning multiple frames', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final directory = Directory.systemTemp.createTempSync('logic_fit_login_');
    final db = AppDatabase.forTesting(
      NativeDatabase(File('${directory.path}/login.sqlite')),
    );
    final auth = LocalAuthService(db, iterations: 10);
    final owner = (await tester.runAsync(
      () => auth.createFirstOwner(
        username: 'lifecycle.owner',
        displayName: 'Lifecycle Owner',
        password: 'isolated-lifecycle-passphrase',
      ),
    ))!;
    await BranchRepository(
      db,
    ).createBranch(actorId: owner.id, code: 'SECOND', name: 'Second Branch');
    final repository = _PausedBranchRepository(db);
    addTearDown(() async {
      repository.resume();
      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
      directory.deleteSync(recursive: true);
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          localAuthServiceProvider.overrideWithValue(auth),
          branchRepositoryProvider.overrideWithValue(repository),
        ],
        child: const TopGymApp(),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TopGymApp)),
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'lifecycle.owner');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'isolated-lifecycle-passphrase',
    );
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    repository.pauseNextLoad();
    await tester.tap(find.byKey(const ValueKey('login-branch-continue')));
    // Allow real frames during the awaited branch query, unlike an instant
    // in-memory fixture which can finish before the login gate is disposed.
    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(container.read(branchSessionProvider).isLoading, isTrue);
    expect(
      find.byKey(const ValueKey('login-branch-continue')),
      findsOneWidget,
      reason: 'Startup must not replace the gate during branch selection.',
    );
    expect(repository.bootstrapCount, 1);
    repository.resume();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('top-workspace-header')), findsOneWidget);
    expect(container.read(staffSessionProvider)?.id, owner.id);
    expect(
      container.read(branchSessionProvider).activeBranchId,
      BranchBootstrap.mainId,
    );
    expect(
      await repository.preferredBranchId(owner.id),
      BranchBootstrap.mainId,
    );
    expect((await db.select(db.localStaffAccounts).get()).length, 1);
    expect(await db.select(db.members).get(), isEmpty);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('sign-out-button')));
    await tester.pumpAndSettle();
    expect(container.read(staffSessionProvider), isNull);
    expect(find.text('تسجيل دخول الموظفين'), findsOneWidget);
  });
}

class _PausedBranchRepository extends BranchRepository {
  _PausedBranchRepository(super.db);
  Completer<void>? _pause;
  int bootstrapCount = 0;

  void pauseNextLoad() => _pause = Completer<void>();

  void resume() {
    final pending = _pause;
    _pause = null;
    if (pending != null && !pending.isCompleted) pending.complete();
  }

  @override
  Future<void> ensureBootstrap() async {
    bootstrapCount++;
    if (bootstrapCount > 1) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    await super.ensureBootstrap();
  }

  @override
  Future<List<Branche>> listForUser(String userId) async {
    await _pause?.future;
    return super.listForUser(userId);
  }
}
