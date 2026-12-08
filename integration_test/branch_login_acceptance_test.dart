import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:top_gym_app/app/app_root.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Windows login enters branch and survives restart', (
    tester,
  ) async {
    final work = await Directory.systemTemp.createTemp(
      'logic_fit_branch_login_',
    );
    final databaseFile = File('${work.path}/acceptance.sqlite');
    final evidence = Directory('dist/.staging/login-1.0.25-evidence')
      ..createSync(recursive: true);
    var db = AppDatabase.forTesting(
      NativeDatabase.createInBackground(databaseFile),
    );
    ProviderContainer? container;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      container?.dispose();
      await db.close();
    });
    // Synthetic local account, with the same hashing work factor as release.
    final owner = await LocalAuthService(db).createFirstOwner(
      username: 'acceptance.owner',
      displayName: 'Windows Acceptance Owner',
      password: 'isolated-branch-acceptance-password',
    );

    Future<void> launch() async {
      container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container!,
          child: const RepaintBoundary(
            key: ValueKey('login-acceptance-capture'),
            child: TopGymApp(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> capture(String name) async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('login-acceptance-capture')),
      );
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await File(
        '${evidence.path}/$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    }

    Future<void> signInAndEnterBranch(String screenshotPrefix) async {
      expect(find.text('تسجيل دخول الموظفين'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'acceptance.owner',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'isolated-branch-acceptance-password',
      );
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('login-branch-continue')),
        findsOneWidget,
      );
      await capture('$screenshotPrefix-branch');
      await tester.tap(find.byKey(const ValueKey('login-branch-continue')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('top-workspace-header')),
        findsOneWidget,
      );
      expect(find.text('تسجيل دخول الموظفين'), findsNothing);
      expect(container!.read(staffSessionProvider)?.id, owner.id);
      expect(
        container!.read(branchSessionProvider).activeBranchId,
        BranchBootstrap.mainId,
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('top-workspace-header')),
        findsOneWidget,
      );
      await capture('$screenshotPrefix-dashboard');
      expect(tester.takeException(), isNull);
    }

    await launch();
    await signInAndEnterBranch('01');
    await tester.tap(find.byKey(const ValueKey('sign-out-button')));
    await tester.pumpAndSettle();
    await signInAndEnterBranch('02-relogin');

    await tester.pumpWidget(const SizedBox.shrink());
    container!.dispose();
    container = null;
    await db.close();
    db = AppDatabase.forTesting(
      NativeDatabase.createInBackground(databaseFile),
    );
    await launch();
    await signInAndEnterBranch('03-restart');
    expect((await db.select(db.localStaffAccounts).get()).single.id, owner.id);
    expect(await db.select(db.members).get(), isEmpty);
    expect(await db.select(db.syncOutbox).get(), isEmpty);
    await File('${evidence.path}/windows-acceptance.txt').writeAsString(
      'PASS: Windows integration login, branch entry, logout/login, database reopen, '
      'persistent account, unchanged empty members/outbox.\n'
      'Database: ${databaseFile.path}\n',
    );
  });
}
