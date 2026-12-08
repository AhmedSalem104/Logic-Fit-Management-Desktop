import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/calendar_rules.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  late AppDatabase db;
  late GymRepository repository;
  late LocalStaffSession owner;
  final now = DateTime.utc(2026, 11, 21, 10);

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.seedApprovedPlans();
    owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
      username: 'owner.catalog',
      displayName: 'Catalog Owner',
      password: 'catalog-test-passphrase',
    );
    repository = GymRepository(db);
  });

  tearDown(() async => db.close());

  test(
    'seeds the approved twelve package and duration prices from the PDF matrix',
    () async {
      final entries = await repository.listPackagePrices(includeInactive: true);
      expect(entries, hasLength(12));
      final matrix = {
        for (final entry in entries)
          '${entry.plan.code}/${entry.type.code}': entry.price.priceMinor,
      };
      expect(matrix, {
        'gym_only/monthly': 35000,
        'gym_only/half_month': 18000,
        'gym_only/quarterly': 105000,
        'gym_only/semiannual': 210000,
        'gym_only/annual': 420000,
        'gym_only/two_month': 70000,
        'gym_cardio/monthly': 40000,
        'gym_cardio/half_month': 20000,
        'gym_cardio/quarterly': 120000,
        'gym_cardio/semiannual': 240000,
        'gym_cardio/annual': 480000,
        'gym_cardio/two_month': 80000,
      });
    },
  );

  test(
    'startup seeding tolerates and preserves inactive price history',
    () async {
      final package = (await db.select(db.membershipPlans).get()).firstWhere(
        (row) => row.code == 'gym_only',
      );
      final type = (await db.select(db.membershipTypes).get()).firstWhere(
        (row) => row.code == 'monthly',
      );
      final seededPrice =
          (await (db.select(db.planPrices)..where(
                (row) =>
                    row.planId.equals(package.id) &
                    row.membershipTypeId.equals(type.id),
              ))
              .getSingle());
      final changedAt = now.add(const Duration(days: 1));
      await (db.update(db.planPrices)
            ..where((row) => row.id.equals(seededPrice.id)))
          .write(const PlanPricesCompanion(isActive: Value(false)));
      await db
          .into(db.planPrices)
          .insert(
            PlanPricesCompanion.insert(
              id: 'archived-monthly-history',
              planId: package.id,
              membershipTypeId: type.id,
              priceMinor: 36000,
              isActive: const Value(false),
              createdAt: changedAt,
              updatedAt: changedAt,
              archivedAt: Value(changedAt),
            ),
          );

      await db.seedApprovedPlans();

      final rows =
          await (db.select(db.planPrices)..where(
                (row) =>
                    row.planId.equals(package.id) &
                    row.membershipTypeId.equals(type.id),
              ))
              .get();
      expect(rows, hasLength(2));
      expect(rows.every((row) => !row.isActive), isTrue);
      expect(rows.map((row) => row.priceMinor), containsAll([35000, 36000]));
    },
  );

  test(
    'duration definitions calculate inclusive boundaries and leap years',
    () {
      expect(
        membershipEndDateInclusive(DateTime(2024, 1, 31), 'months', 1),
        DateTime(2024, 2, 28),
      );
      expect(
        membershipEndDateInclusive(DateTime(2023, 1, 31), 'months', 1),
        DateTime(2023, 2, 27),
      );
      expect(
        membershipEndDateInclusive(DateTime(2024, 1, 31), 'months', 3),
        DateTime(2024, 4, 29),
      );
      expect(
        membershipEndDateInclusive(DateTime(2024, 2, 29), 'months', 12),
        DateTime(2025, 2, 27),
      );
      expect(
        membershipEndDateInclusive(DateTime(2024, 3, 1), 'days', 15),
        DateTime(2024, 3, 15),
      );
      expect(
        membershipEndDateInclusive(DateTime(2024, 1, 1), 'days', 60),
        DateTime(2024, 2, 29),
      );
      expect(
        () => membershipEndDateInclusive(DateTime(2024), 'days', 0),
        throwsArgumentError,
      );
    },
  );

  test('package and type CRUD persists audit and outbox events', () async {
    final packageId = await repository.createPackage(
      actor: owner.id,
      code: 'strength_lab',
      nameAr: 'قاعة القوة',
      description: 'وصف تجريبي',
    );
    final package = (await repository.listPackages(
      includeInactive: true,
    )).singleWhere((p) => p.id == packageId);
    expect(package.nameAr, 'قاعة القوة');
    await repository.updatePackage(
      actor: owner.id,
      id: packageId,
      code: 'strength_lab',
      nameAr: 'قاعة الأوزان',
      description: 'محدّث',
    );
    await repository.setPackageActive(
      actor: owner.id,
      id: packageId,
      active: false,
    );
    expect(
      (await db.select(db.membershipPlans).get())
          .singleWhere((p) => p.id == packageId)
          .isActive,
      isFalse,
    );
    await repository.setPackageActive(
      actor: owner.id,
      id: packageId,
      active: true,
    );
    await repository.deleteOrArchivePackage(actor: owner.id, id: packageId);
    expect(
      await (db.select(
        db.membershipPlans,
      )..where((p) => p.id.equals(packageId))).get(),
      isEmpty,
    );

    final typeId = await repository.createMembershipType(
      actor: owner.id,
      code: 'weekly',
      nameAr: 'أسبوعية',
      durationUnit: 'days',
      durationValue: 7,
    );
    await repository.updateMembershipType(
      actor: owner.id,
      id: typeId,
      code: 'weekly',
      nameAr: 'سبعة أيام',
      durationUnit: 'days',
      durationValue: 7,
    );
    await repository.setMembershipTypeActive(
      actor: owner.id,
      id: typeId,
      active: false,
    );
    await repository.setMembershipTypeActive(
      actor: owner.id,
      id: typeId,
      active: true,
    );
    await repository.deleteOrArchiveMembershipType(actor: owner.id, id: typeId);
    expect(
      await (db.select(
        db.membershipTypes,
      )..where((t) => t.id.equals(typeId))).get(),
      isEmpty,
    );

    final logs = await db.select(db.auditLogs).get();
    expect(
      logs.map((l) => l.entityType),
      containsAll(['membership_plan', 'membership_type']),
    );
    expect(
      (await db.select(db.syncOutbox).get()).length,
      logs.where((log) => log.action != 'auth.bootstrap').length,
    );
  });

  test(
    'price CRUD enforces one active pair and permits a replacement after deactivation',
    () async {
      final packageId = await repository.createPackage(
        actor: owner.id,
        code: 'price_test_pack',
        nameAr:
            '\u0628\u0627\u0642\u0629 \u0627\u062e\u062a\u0628\u0627\u0631 \u0627\u0644\u0633\u0639\u0631',
      );
      final typeId = await repository.createMembershipType(
        actor: owner.id,
        code: 'price_test_type',
        nameAr:
            '\u0645\u062f\u0629 \u0627\u062e\u062a\u0628\u0627\u0631 \u0627\u0644\u0633\u0639\u0631',
        durationUnit: 'days',
        durationValue: 4,
      );
      final id = await repository.createPrice(
        actor: owner.id,
        planId: packageId,
        membershipTypeId: typeId,
        priceMinor: 12345,
      );
      await expectLater(
        repository.createPrice(
          actor: owner.id,
          planId: packageId,
          membershipTypeId: typeId,
          priceMinor: 12345,
        ),
        throwsStateError,
      );
      await repository.updatePrice(actor: owner.id, id: id, priceMinor: 15000);
      await repository.setPriceActive(actor: owner.id, id: id, active: false);
      final replacement = await repository.createPrice(
        actor: owner.id,
        planId: packageId,
        membershipTypeId: typeId,
        priceMinor: 16000,
      );
      await expectLater(
        repository.setPriceActive(actor: owner.id, id: id, active: true),
        throwsStateError,
      );
      await repository.deleteOrArchivePrice(actor: owner.id, id: replacement);
      expect(
        await (db.select(
          db.planPrices,
        )..where((p) => p.id.equals(replacement))).get(),
        isEmpty,
      );
      await repository.setPriceActive(actor: owner.id, id: id, active: true);
      expect(
        (await db.select(db.planPrices).get())
            .singleWhere((p) => p.id == id)
            .isActive,
        isTrue,
      );
    },
  );

  test(
    'referenced package, type, and price are archived rather than destroyed',
    () async {
      final package = (await repository.listPackages()).firstWhere(
        (p) => p.code == 'gym_only',
      );
      final type = (await repository.listMembershipTypes()).firstWhere(
        (t) => t.code == 'monthly',
      );
      final price = (await repository.listPackagePrices())
          .firstWhere((p) => p.plan.id == package.id && p.type.id == type.id)
          .price;
      final member = await repository.createMember(
        actor: owner.id,
        memberCode: 'TG-HISTORY',
        name: 'Historical',
        phone: '01000001001',
      );
      final subscriptionId = await repository.createSubscription(
        memberId: member,
        planCode: package.code,
        membershipTypeCode: type.code,
        actor: owner.id,
        startDate: DateTime(2026, 11, 21),
        now: now,
      );
      final saved = await (db.select(
        db.subscriptions,
      )..where((s) => s.id.equals(subscriptionId))).getSingle();
      final newPriceId = await repository.updatePrice(
        actor: owner.id,
        id: price.id,
        priceMinor: 37000,
      );
      expect(newPriceId, isNot(price.id));
      await repository.deleteOrArchivePrice(actor: owner.id, id: price.id);
      await repository.deleteOrArchiveMembershipType(
        actor: owner.id,
        id: type.id,
      );
      await repository.deleteOrArchivePackage(actor: owner.id, id: package.id);
      final after = await (db.select(
        db.subscriptions,
      )..where((s) => s.id.equals(subscriptionId))).getSingle();
      expect(after.originalPriceMinor, 35000);
      expect(after.planPriceId, price.id);
      expect(after.durationUnitSnapshot, 'months');
      expect(after.durationValueSnapshot, 1);
      expect(after.membershipTypeCodeSnapshot, 'monthly');
      expect(after.endDateInclusive, saved.endDateInclusive);
      expect(
        (await (db.select(
          db.planPrices,
        )..where((p) => p.id.equals(price.id))).getSingle()).archivedAt,
        isNotNull,
      );
      expect(
        (await repository.listPackagePrices(
          includeArchived: true,
        )).any((entry) => entry.price.id == price.id),
        isTrue,
      );
      expect(
        (await (db.select(
          db.membershipTypes,
        )..where((t) => t.id.equals(type.id))).getSingle()).archivedAt,
        isNotNull,
      );
      expect(
        (await (db.select(
          db.membershipPlans,
        )..where((p) => p.id.equals(package.id))).getSingle()).archivedAt,
        isNotNull,
      );
      expect(
        (await repository.listPackages(
          includeInactive: true,
          includeArchived: true,
        )).any((plan) => plan.id == package.id),
        isTrue,
      );
    },
  );

  test(
    'registration is atomic and zero payment creates no payment row',
    () async {
      final beforeOutbox = (await db.select(db.syncOutbox).get()).length;
      final result = await repository.registerMember(
        actor: owner.id,
        name: 'Zero Advance',
        phone: '01100000000',
        registrationDate: now,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        startDate: now,
        now: now,
      );
      expect(result.memberCode, 'TG-000001');
      expect(
        await (db.select(
          db.members,
        )..where((m) => m.id.equals(result.memberId))).get(),
        hasLength(1),
      );
      expect(
        await (db.select(
          db.payments,
        )..where((p) => p.subscriptionId.equals(result.subscriptionId))).get(),
        isEmpty,
      );
      expect((await db.select(db.syncOutbox).get()).length, beforeOutbox + 2);
      await expectLater(
        repository.registerMember(
          actor: owner.id,
          name: 'Must Roll Back',
          phone: '01200000000',
          registrationDate: now,
          planCode: 'inactive_missing_package',
          membershipTypeCode: 'monthly',
          startDate: now,
          now: now,
        ),
        throwsStateError,
      );
      expect((await db.select(db.members).get()).length, 1);
      expect((await db.select(db.subscriptions).get()).length, 1);
      expect((await db.select(db.syncOutbox).get()).length, beforeOutbox + 2);
    },
  );

  test(
    'partial and full initial payments honor integer discounts and collection method',
    () async {
      final partial = await repository.registerMember(
        actor: owner.id,
        name: 'Partial',
        phone: '01100001001',
        registrationDate: now,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        startDate: now,
        now: now,
        discountType: DiscountType.amount,
        discountValue: 5000,
        authorizedDiscount: true,
        initialPaymentMinor: 10000,
        paymentMethod: PaymentMethod.transfer,
        collectedAt: DateTime.utc(2026, 11, 20, 10),
      );
      final partialSub = await (db.select(
        db.subscriptions,
      )..where((s) => s.id.equals(partial.subscriptionId))).getSingle();
      final partialPayment =
          await (db.select(db.payments)
                ..where((p) => p.subscriptionId.equals(partial.subscriptionId)))
              .getSingle();
      expect(partialSub.originalPriceMinor, 35000);
      expect(partialSub.discountValue, 5000);
      expect(partialSub.finalPriceMinor, 30000);
      expect(partialPayment.amountMinor, 10000);
      expect(partialPayment.method, 'transfer');
      expect(partialPayment.paidAt.toUtc(), DateTime.utc(2026, 11, 20, 10));
      final partialOutbox = await (db.select(
        db.syncOutbox,
      )..orderBy([(row) => OrderingTerm.asc(row.sequence)])).get();
      expect(partialOutbox.map((row) => row.operationType), [
        'member.create',
        'subscription.create',
        'payment.record',
      ]);

      final full = await repository.registerMember(
        actor: owner.id,
        name: 'Full',
        phone: '01100001002',
        registrationDate: now,
        planCode: 'gym_cardio',
        membershipTypeCode: 'half_month',
        startDate: now,
        now: now,
        discountType: DiscountType.percent,
        discountValue: 10,
        authorizedDiscount: true,
        initialPaymentMinor: 18000,
        paymentMethod: PaymentMethod.cash,
        collectedAt: now,
      );
      final fullSub = await (db.select(
        db.subscriptions,
      )..where((s) => s.id.equals(full.subscriptionId))).getSingle();
      expect(fullSub.originalPriceMinor, 20000);
      expect(fullSub.finalPriceMinor, 18000);
      expect(fullSub.endDateInclusive, DateTime(2026, 12, 5));
      expect(
        (await (db.select(db.payments)
                  ..where((p) => p.subscriptionId.equals(full.subscriptionId)))
                .getSingle())
            .method,
        'cash',
      );
    },
  );

  test(
    'invalid discounts, overpayments, duplicate member codes, and inactive catalog values are rejected',
    () async {
      await expectLater(
        repository.registerMember(
          actor: owner.id,
          name: 'Bad discount',
          phone: '01000001003',
          registrationDate: now,
          planCode: 'gym_only',
          membershipTypeCode: 'monthly',
          startDate: now,
          now: now,
          discountType: DiscountType.amount,
          discountValue: 35001,
          authorizedDiscount: true,
        ),
        throwsArgumentError,
      );
      await expectLater(
        repository.registerMember(
          actor: owner.id,
          name: 'Bad payment',
          phone: '01000001004',
          registrationDate: now,
          planCode: 'gym_only',
          membershipTypeCode: 'monthly',
          startDate: now,
          now: now,
          initialPaymentMinor: 35001,
          paymentMethod: PaymentMethod.cash,
        ),
        throwsArgumentError,
      );
      final id = await repository.createMember(
        actor: owner.id,
        memberCode: 'TG-DUP',
        name: 'Duplicate',
        phone: '01000001005',
      );
      expect(id, isNotEmpty);
      await expectLater(
        repository.createMember(
          actor: owner.id,
          memberCode: 'TG-DUP',
          name: 'Duplicate 2',
          phone: '01100001006',
        ),
        throwsA(anything),
      );
      await repository.setPackageActive(
        actor: owner.id,
        id: (await repository.listPackages()).first.id,
        active: false,
      );
      final inactive = (await db.select(db.membershipPlans).get()).firstWhere(
        (p) => !p.isActive,
      );
      await expectLater(
        repository.createSubscription(
          memberId: id,
          planCode: inactive.code,
          membershipTypeCode: 'monthly',
          actor: owner.id,
          startDate: now,
          now: now,
        ),
        throwsStateError,
      );
      expect((await db.select(db.subscriptions).get()), isEmpty);
    },
  );

  test(
    'unauthorized employee cannot modify packages, types, or prices',
    () async {
      final staff = await LocalAuthService(db, iterations: 10).provisionStaff(
        actor: owner,
        username: 'staff.catalog',
        displayName: 'Catalog Staff',
        password: 'catalog-staff-passphrase',
        role: StaffRole.staff,
      );
      await expectLater(
        repository.createPackage(
          actor: staff.id,
          code: 'unauthorized_pack',
          nameAr: 'مرفوض',
        ),
        throwsStateError,
      );
      await expectLater(
        repository.createMembershipType(
          actor: staff.id,
          code: 'unauthorized_type',
          nameAr: 'مرفوض',
          durationUnit: 'days',
          durationValue: 3,
        ),
        throwsStateError,
      );
      final package = (await repository.listPackages()).first;
      final type = (await repository.listMembershipTypes()).first;
      await expectLater(
        repository.createPrice(
          actor: staff.id,
          planId: package.id,
          membershipTypeId: type.id,
          priceMinor: 1,
        ),
        throwsStateError,
      );
      expect((await db.select(db.membershipPlans).get()).length, 2);
      expect((await db.select(db.membershipTypes).get()).length, 6);
    },
  );
}
