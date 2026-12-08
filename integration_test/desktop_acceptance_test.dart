import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:top_gym_app/app/app_root.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/features/users_access/data/users_access_repository.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('isolated Windows alpha acceptance workflow', (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final work = await Directory.systemTemp.createTemp('top_gym_acceptance_');
    final evidence = Directory(
      'dist/parity-evidence/windows_${DateTime.now().toUtc().toIso8601String().replaceAll(':', '-')}',
    )..createSync(recursive: true);
    final dbFile = File(
      '${work.path}${Platform.pathSeparator}acceptance.sqlite',
    );
    var db = AppDatabase.forTesting(NativeDatabase(dbFile));
    ProviderContainer? activeContainer;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      activeContainer?.dispose();
      await db.close();
      await work.delete(recursive: true);
    });

    var launchGeneration = 0;
    Future<void> launch(AppDatabase database) async {
      launchGeneration++;
      activeContainer = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => database),
          localAuthServiceProvider.overrideWith(
            (ref) => LocalAuthService(database, iterations: 1000),
          ),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: activeContainer!,
          child: RepaintBoundary(
            key: ValueKey('acceptance-capture-$launchGeneration'),
            child: const TopGymApp(),
          ),
        ),
      );
      await activeContainer!.read(databaseInitializationProvider.future);
      await tester.pumpAndSettle();
    }

    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(ValueKey('acceptance-capture-$launchGeneration')),
      );
      final image = await boundary.toImage(pixelRatio: 1);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await File(
        '${evidence.path}${Platform.pathSeparator}$name.png',
      ).writeAsBytes(png!.buffer.asUint8List());
    }

    await launch(db);
    expect(find.byKey(const ValueKey('primary-sidebar')), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('staff-login-username')),
      'alpha.owner',
    );
    await tester.enterText(
      find.byKey(const ValueKey('staff-login-display-name')),
      'Alpha Acceptance Owner',
    );
    await tester.enterText(
      find.byKey(const ValueKey('staff-login-password')),
      'acceptance-owner-passphrase',
    );
    await tester.tap(find.byKey(const ValueKey('bootstrap-security-ack')));
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('primary-sidebar')), findsOneWidget);
    _expectTopWorkspaceTabs(tester);

    final owner = (await db.select(db.localStaffAccounts).get()).single;
    await capture('01-dashboard');
    await tester.ensureVisible(
      find.byKey(const ValueKey('dashboard-chart-collections')),
    );
    await tester.pumpAndSettle();
    await capture('01-dashboard-analytics');
    await tester.drag(
      find.byKey(const ValueKey('dashboard-chart-collections')),
      const Offset(0, 1400),
    );
    await tester.pumpAndSettle();

    final auth = LocalAuthService(db, iterations: 1000);
    final ownerSession = await auth.authenticate(
      username: 'alpha.owner',
      password: 'acceptance-owner-passphrase',
    );
    final staff = await auth.provisionStaff(
      actor: ownerSession,
      username: 'acceptance.staff',
      displayName: 'Acceptance Staff',
      password: 'acceptance-staff-passphrase',
      role: StaffRole.staff,
    );
    final staffPermissions = AppPermissionCatalog.defaultsForRole('staff')
      ..remove(AppPermissionCatalog.membersCreate)
      ..remove('dashboard.addMember');
    await UsersAccessRepository(db).savePermissions(
      actorId: ownerSession.id,
      targetUserId: staff.id,
      allowedCodes: staffPermissions,
    );

    await tester.tap(find.byKey(const ValueKey('sign-out-button')));
    await tester.pumpAndSettle();
    var fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'acceptance.staff');
    await tester.enterText(fields.at(1), 'acceptance-staff-passphrase');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    _expectTopWorkspaceTabs(tester);

    await _goTo(tester, 1);
    expect(
      find.byKey(const ValueKey('members-add-button')).hitTestable(),
      findsNothing,
    );
    await expectLater(
      GymRepository(db).registerMember(
        actor: staff.id,
        name: 'Unauthorized Staff Sale',
        phone: '01000000002',
        registrationDate: DateTime.now(),
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        startDate: DateTime.now(),
        now: DateTime.now(),
      ),
      throwsStateError,
    );
    expect(await db.select(db.members).get(), isEmpty);

    await tester.tap(find.byKey(const ValueKey('sign-out-button')));
    await tester.pumpAndSettle();
    fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'alpha.owner');
    await tester.enterText(fields.at(1), 'acceptance-owner-passphrase');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    _expectTopWorkspaceTabs(tester);

    await _goTo(tester, 1);
    await tester.tap(find.byKey(const ValueKey('members-add-button')));
    await tester.pumpAndSettle();
    fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Parity Windows Member');
    await tester.enterText(fields.at(2), '01023456789');
    await capture('06-add-member-modal');
    await tester.tap(find.byIcon(Icons.person_add_alt_1_rounded).last);
    await tester.pumpAndSettle();
    expect(await db.select(db.members).get(), hasLength(1));
    expect(await db.select(db.subscriptions).get(), hasLength(1));
    expect(await db.select(db.payments).get(), isEmpty);
    await capture('02-members');

    final member = (await db.select(db.members).get()).single;
    final subscriptionForPayment =
        (await db.select(db.subscriptions).get()).single;
    var rowMenu = find.byKey(ValueKey('member-more-${member.id}'));
    await tester.tap(rowMenu);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is PopupMenuItem<String> && widget.value == 'payment',
      ),
    );
    await tester.pumpAndSettle();
    await capture('07-subscription-picker');
    await tester.tap(
      find.byKey(
        ValueKey('member-payment-subscription-${subscriptionForPayment.id}'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('member-finance-amount')), findsOneWidget);
    await capture('08-payment-dialog');
    await tester.enterText(
      find.byKey(const Key('member-finance-amount')),
      '50',
    );
    await tester.tap(find.byKey(const Key('member-finance-submit')));
    await tester.pumpAndSettle();
    expect((await db.select(db.payments).get()).single.amountMinor, 5000);
    final payment = (await db.select(db.payments).get()).single;
    final repository = GymRepository(db);
    await repository.refund(
      paymentId: payment.id,
      actor: owner.id,
      amountMinor: 1000,
      method: PaymentMethod.cash,
      reason: 'Windows acceptance refund snapshot',
      refundedAt: DateTime.now().toUtc(),
      authorized: true,
    );
    final originalSubscription =
        (await db.select(db.subscriptions).get()).single;
    await repository.updatePrice(
      actor: owner.id,
      id: originalSubscription.planPriceId!,
      priceMinor: originalSubscription.originalPriceMinor + 10000,
    );

    await tester.tap(find.text(member.name).first);
    await tester.pumpAndSettle();
    await capture('07-member-details');
    for (final tab in ['subscriptions', 'finance', 'freezes', 'attendance']) {
      await tester.tap(_memberDetailTab(tab));
      await tester.pumpAndSettle();
      await capture('member-management-tab-$tab');
    }
    await tester.tap(_memberDetailTab('qr'));
    await tester.pumpAndSettle();
    await capture('member-management-tab-qr');
    await tester.tap(_memberDetailTab('profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.qr_code_2).last);
    await tester.pumpAndSettle();
    await capture('08-member-qr');
    await tester.tap(_dialogAction(tester));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.print_outlined).first);
    await tester.pumpAndSettle();
    await capture('09-subscription-print-preview');
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextButton),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.edit).last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('member-edit-name')),
      'Parity Windows Member Edited',
    );
    await capture('10-edit-member-dialog');
    expect(find.byKey(const Key('member-edit-original-price')), findsOneWidget);
    expect(find.byKey(const Key('member-edit-total-payments')), findsOneWidget);
    expect(find.byKey(const Key('member-edit-total-refunds')), findsOneWidget);
    await tester.drag(
      find.byKey(const Key('member-edit-form-scroll')),
      const Offset(0, -650),
    );
    await tester.pumpAndSettle();
    await capture('10-edit-member-financial-snapshot');
    await tester.tap(find.byKey(const Key('member-edit-save')));
    await tester.pumpAndSettle();
    expect(
      (await (db.select(
        db.members,
      )..where((row) => row.id.equals(member.id))).getSingle()).name,
      'Parity Windows Member Edited',
    );
    final afterProfileEdit = (await (db.select(
      db.subscriptions,
    )..where((row) => row.id.equals(originalSubscription.id))).getSingle());
    expect(
      afterProfileEdit.originalPriceMinor,
      originalSubscription.originalPriceMinor,
    );
    expect(
      afterProfileEdit.finalPriceMinor,
      originalSubscription.finalPriceMinor,
    );
    expect(await db.select(db.payments).get(), hasLength(1));
    expect(await db.select(db.refunds).get(), hasLength(1));

    await tester.tap(find.byIcon(Icons.autorenew).last);
    await tester.pumpAndSettle();
    await capture('11-renew-subscription-dialog');
    await tester.tap(find.byIcon(Icons.save_outlined).last);
    await tester.pumpAndSettle();
    expect(await db.select(db.subscriptions).get(), hasLength(2));
    final renewalRecord =
        await (db.select(db.subscriptions)..where(
              (row) =>
                  row.memberId.equals(member.id) &
                  row.previousSubscriptionId.isNotNull(),
            ))
            .getSingle();
    await tester.tap(_memberDetailTab('subscriptions'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(Key('member-subscription-cancel-${renewalRecord.id}')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('member-action-reason')),
      'Acceptance correction',
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('member-action-reason-save')),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byKey(const ValueKey('member-action-reason-save')));
    await tester.pumpAndSettle();
    final afterCancel = await (db.select(
      db.subscriptions,
    )..where((row) => row.id.equals(renewalRecord.id))).getSingle();
    debugPrint('Acceptance cancel result: ${afterCancel.status}');
    final cancelledSubscription =
        await (db.select(db.subscriptions)..where(
              (row) =>
                  row.memberId.equals(member.id) &
                  row.status.equals('cancelled'),
            ))
            .getSingle();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    await capture('16-cancelled-subscription-details');
    expect(
      find.byKey(
        Key('member-subscription-restore-${cancelledSubscription.id}'),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(
        Key('member-subscription-restore-${cancelledSubscription.id}'),
      ),
    );
    await tester.pumpAndSettle();
    await _confirmDialogAction(tester);
    await tester.pumpAndSettle();
    expect(
      (await (db.select(db.subscriptions)
                ..where((row) => row.id.equals(cancelledSubscription.id)))
              .getSingle())
          .status,
      'queued',
    );
    expect(await db.select(db.payments).get(), hasLength(1));

    await tester.tap(_memberDetailTab('finance'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.currency_exchange).first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('member-finance-amount')),
      '20',
    );
    await tester.enterText(
      find.byKey(const Key('member-finance-reason')),
      'Acceptance partial refund',
    );
    await capture('12-refund-dialog');
    await tester.tap(find.byKey(const Key('member-finance-submit')));
    await tester.pumpAndSettle();
    final refundHistory = await db.select(db.refunds).get();
    expect(refundHistory, hasLength(2));
    expect(refundHistory.last.amountMinor, 2000);

    await tester.tap(find.byIcon(Icons.print_outlined).last);
    await tester.pumpAndSettle();
    await capture('13-payment-receipt-preview');
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextButton),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.account_balance).last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('member-finance-amount')),
      '10',
    );
    await tester.enterText(
      find.byKey(const Key('member-finance-reason')),
      'Acceptance documented waiver',
    );
    await tester.tap(find.byKey(const Key('member-finance-submit')));
    await tester.pumpAndSettle();
    expect(await db.select(db.financialAdjustments).get(), hasLength(1));

    await tester.tap(find.byIcon(Icons.pause_circle).last);
    await tester.pumpAndSettle();
    await capture('14-freeze-dialog');
    await tester.tap(find.byKey(const ValueKey('member-freeze-review')));
    await tester.pumpAndSettle();
    await _confirmDialogAction(tester);
    await tester.pumpAndSettle();
    var freezeHistory = await (db.select(
      db.membershipFreezes,
    )..where((row) => row.memberId.equals(member.id))).get();
    expect(freezeHistory, hasLength(1));
    expect(freezeHistory.single.status, 'active');
    await tester.tap(_memberDetailTab('freezes'));
    await tester.pumpAndSettle();
    await capture('15-member-freeze-history');
    await tester.tap(
      find.byKey(Key('member-freeze-resume-${freezeHistory.single.id}')),
    );
    await tester.pumpAndSettle();
    await _confirmDialogAction(tester);
    await tester.pumpAndSettle();
    expect(
      (await (db.select(db.membershipFreezes)
                ..where((row) => row.memberId.equals(member.id))
                ..orderBy([(row) => OrderingTerm.desc(row.createdAt)]))
              .get())
          .first
          .status,
      'resumed',
    );

    await tester.tap(find.byIcon(Icons.close).last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, member.memberCode);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('member-more-${member.id}')));
    await tester.pumpAndSettle();
    await tester.tap(_memberAction(tester, 'archive'));
    await tester.pumpAndSettle();
    await _confirmDialogAction(tester);
    await tester.pumpAndSettle();
    expect(
      (await (db.select(
        db.members,
      )..where((row) => row.id.equals(member.id))).getSingle()).archivedAt,
      isNotNull,
    );
    await tester.tap(
      find
          .descendant(
            of: find.byKey(const Key('member-status-filters')),
            matching: find.byType(ChoiceChip),
          )
          .last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('member-more-${member.id}')));
    await tester.pumpAndSettle();
    await tester.tap(_memberAction(tester, 'restore'));
    await tester.pumpAndSettle();
    await _confirmDialogAction(tester);
    await tester.pumpAndSettle();
    expect(
      (await (db.select(
        db.members,
      )..where((row) => row.id.equals(member.id))).getSingle()).archivedAt,
      isNull,
    );

    await _goTo(tester, 2);
    await tester.enterText(
      find.byKey(const Key('attendance-member-lookup')),
      member.memberCode,
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(ValueKey('attendance-result-action-${member.id}')),
    );
    await tester.pumpAndSettle();
    expect(await db.select(db.attendanceVisits).get(), hasLength(1));
    await capture('03-attendance-checked-in');
    final openVisit = (await db.select(db.attendanceVisits).get()).single;
    await tester.tap(find.byKey(Key('attendance-checkout-${openVisit.id}')));
    await tester.pumpAndSettle();
    final visit = (await db.select(db.attendanceVisits).get()).single;
    expect(visit.checkOutAt, isNotNull);
    expect(visit.checkoutType, 'manual');
    await capture('03-attendance-checked-out');
    final closedVisitAction = find.byKey(
      ValueKey('attendance-action-${member.id}'),
    );
    expect(closedVisitAction, findsOneWidget);
    expect(tester.widget<FilledButton>(closedVisitAction).onPressed, isNull);
    expect(await db.select(db.attendanceVisits).get(), hasLength(1));

    final repo = GymRepository(db);
    final clock = BusinessClock();
    final now = DateTime.now().toUtc();
    final expiredStart = clock.cairoDate(
      now.subtract(const Duration(days: 90)),
    );
    final expired = await repo.registerMember(
      actor: owner.id,
      name: 'Expired Override Acceptance Member',
      phone: '01023456781',
      registrationDate: expiredStart,
      planCode: 'gym_only',
      membershipTypeCode: 'monthly',
      startDate: expiredStart,
      now: now.subtract(const Duration(days: 90)),
    );
    final expiredMember = await (db.select(
      db.members,
    )..where((row) => row.id.equals(expired.memberId))).getSingle();
    final expiredSummary = (await repo.listMemberSummaries(
      businessDate: clock.cairoDate(now),
      includeArchived: true,
    )).singleWhere((row) => row.member.id == expiredMember.id);
    final expiredCandidates = await repo.findAttendanceMembers(
      expiredMember.memberCode,
    );
    expect(expiredSummary.status, 'expired');
    expect(expiredCandidates, hasLength(1));
    await tester.tap(find.byKey(const Key('attendance-member-lookup')));
    await tester.enterText(
      find.byKey(const Key('attendance-member-lookup')),
      expiredMember.memberCode,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('attendance-member-lookup')))
          .controller
          ?.text,
      expiredMember.memberCode,
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(ValueKey('attendance-action-${expiredMember.id}')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await capture('17-attendance-override-dialog');
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('موافقة على عضوية منتهية').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ),
    );
    await tester.pumpAndSettle();
    final overrideVisit = (await (db.select(
      db.attendanceVisits,
    )..where((row) => row.memberId.equals(expired.memberId))).get()).single;
    expect(overrideVisit.overrideReasonCode, 'expired_membership');
    expect(overrideVisit.staffId, owner.id);

    await _goTo(tester, 3);
    await tester.tap(find.byKey(const ValueKey('packages-add-button')));
    await tester.pumpAndSettle();
    fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Parity Package');
    await tester.enterText(fields.at(1), 'parity_package');
    await tester.enterText(fields.at(2), 'Windows acceptance test');
    await tester.tap(find.byIcon(Icons.save_outlined).last);
    await tester.pumpAndSettle();
    final parityPackage = await (db.select(
      db.membershipPlans,
    )..where((row) => row.code.equals('parity_package'))).getSingle();
    await tester.enterText(
      find.byKey(const ValueKey('packages-search')),
      'Parity Package',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('package-edit-${parityPackage.id}')));
    await tester.pumpAndSettle();
    fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Updated Parity Package');
    await tester.tap(find.byIcon(Icons.save_outlined).last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(ValueKey('package-toggle-${parityPackage.id}')),
    );
    await tester.pumpAndSettle();
    expect(
      (await (db.select(
            db.membershipPlans,
          )..where((row) => row.code.equals('parity_package'))).getSingle())
          .isActive,
      isFalse,
    );
    await tester.tap(
      find.byKey(ValueKey('package-toggle-${parityPackage.id}')),
    );
    await tester.pumpAndSettle();
    expect(
      (await (db.select(
            db.membershipPlans,
          )..where((row) => row.code.equals('parity_package'))).getSingle())
          .isActive,
      isTrue,
    );

    await _goTo(tester, 4);
    await tester.tap(find.byKey(const ValueKey('membership-types-add-button')));
    await tester.pumpAndSettle();
    fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Parity Duration');
    await tester.enterText(fields.at(1), 'parity_duration');
    await tester.enterText(fields.at(2), '1');
    await tester.tap(find.byIcon(Icons.save_outlined).last);
    await tester.pumpAndSettle();
    final parityType = await (db.select(
      db.membershipTypes,
    )..where((row) => row.code.equals('parity_duration'))).getSingle();
    await tester.enterText(
      find.byKey(const ValueKey('membership-types-search')),
      'Parity Duration',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('type-edit-${parityType.id}')));
    await tester.pumpAndSettle();
    fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Updated Parity Duration');
    await tester.tap(find.byIcon(Icons.save_outlined).last);
    await tester.pumpAndSettle();
    expect(
      (await (db.select(
            db.membershipTypes,
          )..where((row) => row.code.equals('parity_duration'))).getSingle())
          .nameAr,
      'Updated Parity Duration',
    );
    final updatedParityType = await (db.select(
      db.membershipTypes,
    )..where((row) => row.code.equals('parity_duration'))).getSingle();

    await _goToPrices(tester);
    await tester.enterText(
      find.byKey(const ValueKey('prices-search')),
      'Updated Parity',
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('prices-filter-tabs')),
        matching: find.text('الأسعار الناقصة'),
      ),
    );
    await tester.pumpAndSettle();
    await capture('04b-missing-prices-filter');
    await tester.tap(
      find.byKey(
        ValueKey(
          'missing-price-${parityPackage.code}-${updatedParityType.nameAr}',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    await capture('04a-price-dialog');
    final priceDialog = find.byType(Dialog);
    await tester.enterText(
      find
          .descendant(of: priceDialog, matching: find.byType(TextFormField))
          .first,
      '123',
    );
    await tester.tap(
      find.descendant(
        of: priceDialog,
        matching: find.byIcon(Icons.save_outlined),
      ),
    );
    await tester.pumpAndSettle();
    final parityPrice =
        await (db.select(db.planPrices)..where(
              (row) =>
                  row.planId.equals(parityPackage.id) &
                  row.membershipTypeId.equals(parityType.id),
            ))
            .getSingle();
    expect(parityPrice.priceMinor, 12300);
    await capture('04-packages-pricing');

    await _goTo(tester, 4);
    await capture('05-membership-types');

    await _goToPrices(tester);
    await tester.enterText(
      find.byKey(const ValueKey('prices-search')),
      'Updated Parity Package',
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('prices-filter-tabs')),
        matching: find.text('الكل'),
      ),
    );
    await tester.pumpAndSettle();
    final priceActionSuffix =
        '${parityPackage.code}-${updatedParityType.nameAr}';
    await tester.tap(find.byKey(ValueKey('price-edit-$priceActionSuffix')));
    await tester.pumpAndSettle();
    final editPriceDialog = find.byType(Dialog);
    await tester.enterText(
      find.descendant(
        of: editPriceDialog,
        matching: find.byType(TextFormField),
      ),
      '124',
    );
    await tester.tap(
      find.descendant(
        of: editPriceDialog,
        matching: find.byIcon(Icons.save_outlined),
      ),
    );
    await tester.pumpAndSettle();
    final priceEditDeadline = DateTime.now().add(const Duration(seconds: 3));
    var priceAfterEdit = await (db.select(
      db.planPrices,
    )..where((row) => row.id.equals(parityPrice.id))).getSingle();
    while (priceAfterEdit.priceMinor != 12400 &&
        DateTime.now().isBefore(priceEditDeadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));
      priceAfterEdit = await (db.select(
        db.planPrices,
      )..where((row) => row.id.equals(parityPrice.id))).getSingle();
    }
    expect(priceAfterEdit.priceMinor, 12400);
    await tester.tap(find.byKey(ValueKey('price-toggle-$priceActionSuffix')));
    await tester.pumpAndSettle();
    expect(
      (await (db.select(
        db.planPrices,
      )..where((row) => row.id.equals(parityPrice.id))).getSingle()).isActive,
      isFalse,
    );
    await tester.tap(find.byKey(ValueKey('price-toggle-$priceActionSuffix')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('price-delete-$priceActionSuffix')));
    await tester.pumpAndSettle();
    await _confirmCatalogDelete(tester);
    expect(
      await (db.select(
        db.planPrices,
      )..where((row) => row.id.equals(parityPrice.id))).getSingleOrNull(),
      isNull,
    );
    await _goTo(tester, 3);
    await tester.enterText(
      find.byKey(const ValueKey('packages-search')),
      'Updated Parity Package',
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(ValueKey('package-archive-${parityPackage.id}')),
    );
    await tester.pumpAndSettle();
    await _confirmCatalogDelete(tester);
    expect(
      await (db.select(
        db.membershipPlans,
      )..where((row) => row.id.equals(parityPackage.id))).getSingleOrNull(),
      isNull,
    );
    await _goTo(tester, 4);
    await tester.enterText(
      find.byKey(const ValueKey('membership-types-search')),
      'Updated Parity Duration',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('type-archive-${parityType.id}')));
    await tester.pumpAndSettle();
    await _confirmCatalogDelete(tester);
    expect(
      await (db.select(
        db.membershipTypes,
      )..where((row) => row.id.equals(parityType.id))).getSingleOrNull(),
      isNull,
    );

    // Leave an overdue open visit in SQLite and verify application startup
    // reconciles the durable deadline after the database is reopened.
    final overdueCheckIn = now.subtract(const Duration(minutes: 61));
    final overdueBusinessDate = clock.cairoDate(overdueCheckIn);
    final second = await repo.registerMember(
      actor: owner.id,
      name: 'Automatic Checkout Acceptance Member',
      phone: '01023456780',
      registrationDate: overdueBusinessDate,
      planCode: 'gym_only',
      membershipTypeCode: 'monthly',
      startDate: overdueBusinessDate,
      now: now,
    );
    final secondMember = await (db.select(
      db.members,
    )..where((row) => row.id.equals(second.memberId))).getSingle();
    await repo.checkIn(
      memberId: secondMember.id,
      instant: overdueCheckIn,
      businessDate: overdueBusinessDate,
      actor: owner.id,
      authorizedOverride: false,
    );
    final pendingVisit = (await (db.select(
      db.attendanceVisits,
    )..where((row) => row.memberId.equals(secondMember.id))).get()).single;
    expect(pendingVisit.checkOutAt, isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    activeContainer?.dispose();
    activeContainer = null;
    await db.close();
    db = AppDatabase.forTesting(NativeDatabase(dbFile));
    expect(await LocalAuthService(db, iterations: 1000).hasAccounts(), isTrue);
    expect(await db.select(db.members).get(), hasLength(3));
    expect(await db.select(db.subscriptions).get(), hasLength(4));
    expect(await db.select(db.payments).get(), hasLength(1));
    expect(await db.select(db.attendanceVisits).get(), hasLength(3));
    await launch(db);
    final autoVisit = (await (db.select(
      db.attendanceVisits,
    )..where((row) => row.memberId.equals(secondMember.id))).get()).single;
    expect(autoVisit.checkoutType, 'auto_estimated');
    expect(
      autoVisit.checkOutAt,
      autoVisit.checkInAt.add(const Duration(minutes: 60)),
    );
    fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'alpha.owner');
    await tester.enterText(fields.at(1), 'acceptance-owner-passphrase');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    _expectTopWorkspaceTabs(tester);
    await _goTo(tester, 0);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('dashboard-primary-members')),
        matching: find.text('\u20663\u2069'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('dashboard-primary-visits')),
        matching: find.text(
          '\u2066${(await db.select(db.attendanceVisits).get()).where((visit) => visit.businessDate == clock.cairoDate(now)).length}\u2069',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('dashboard-primary-occupancy')),
        matching: find.text('\u20661\u2069'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('dashboard-primary-collections')),
      findsOneWidget,
    );
    await capture('01-dashboard');
    await tester.ensureVisible(
      find.byKey(const ValueKey('dashboard-chart-collections')),
    );
    await tester.pumpAndSettle();
    await capture('18-dashboard-analytics-seeded-data');
    await tester.drag(
      find.byKey(const ValueKey('dashboard-chart-collections')),
      const Offset(0, 1400),
    );
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(1366, 768);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await capture('01-dashboard-1366x768');
    final beforeTheme = Theme.of(
      tester.element(find.byKey(const ValueKey('page-title-dashboard'))),
    ).brightness;
    await tester.tap(find.byKey(const ValueKey('theme-toggle')));
    await tester.pumpAndSettle();
    expect(
      Theme.of(
        tester.element(find.byKey(const ValueKey('page-title-dashboard'))),
      ).brightness,
      isNot(beforeTheme),
    );
    await capture('01-dashboard-light');

    tester.view.physicalSize = const Size(820, 600);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await capture('01-dashboard-compact');

    // The screenshot set is a test artifact; keep the isolated database in temp.
    expect(
      evidence.listSync().whereType<File>().length,
      greaterThanOrEqualTo(6),
    );
  });
}

Future<void> _goTo(WidgetTester tester, int index) async {
  const ids = [
    'dashboard',
    'members',
    'attendance',
    'packages',
    'membership-types',
  ];
  final target = find.byKey(ValueKey('workspace-tab-${ids[index]}'));
  if (index >= 3 && target.evaluate().isEmpty) {
    await tester.tap(find.byKey(const ValueKey('workspace-tab-subscriptions')));
    await tester.pumpAndSettle();
    final collapsedItem = find.byWidgetPredicate(
      (widget) => widget is PopupMenuItem<String> && widget.value == ids[index],
    );
    if (collapsedItem.evaluate().isNotEmpty) {
      await tester.tap(collapsedItem);
    } else {
      await tester.tap(target);
    }
  } else {
    await tester.tap(target);
  }
  await tester.pumpAndSettle();
}

Future<void> _goToPrices(WidgetTester tester) async {
  const id = 'prices';
  final target = find.byKey(const ValueKey('workspace-tab-prices'));
  if (target.evaluate().isEmpty) {
    await tester.tap(find.byKey(const ValueKey('workspace-tab-subscriptions')));
    await tester.pumpAndSettle();
    final collapsedItem = find.byWidgetPredicate(
      (widget) => widget is PopupMenuItem<String> && widget.value == id,
    );
    if (collapsedItem.evaluate().isNotEmpty) {
      await tester.tap(collapsedItem);
    } else {
      await tester.tap(target);
    }
  } else {
    await tester.tap(target);
  }
  await tester.pumpAndSettle();
}

void _expectTopWorkspaceTabs(WidgetTester tester) {
  expect(find.byKey(const ValueKey('primary-sidebar')), findsOneWidget);
  expect(find.byType(NavigationBar), findsNothing);
  for (final id in [
    'dashboard',
    'members',
    'attendance',
    'active-subscriptions',
    'reports',
    'settings',
  ]) {
    expect(find.byKey(ValueKey('workspace-tab-$id')), findsOneWidget);
  }
}

Future<void> _confirmCatalogDelete(WidgetTester tester) async {
  final confirm = find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(FilledButton),
  );
  await tester.tap(confirm);
  await tester.pumpAndSettle();
}

Finder _dialogAction(WidgetTester tester) => find
    .descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(FilledButton),
    )
    .last;

Future<void> _confirmDialogAction(WidgetTester tester) async {
  await tester.tap(_dialogAction(tester));
}

Finder _memberAction(WidgetTester tester, String value) =>
    find.byWidgetPredicate(
      (widget) => widget is PopupMenuItem<String> && widget.value == value,
    );

Finder _memberDetailTab(String tab) =>
    find.byKey(ValueKey('member-detail-tab-$tab'));
