import 'dart:async';
import 'dart:typed_data';

import 'package:image/image.dart' as image;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/catalog_screens.dart';
import 'package:top_gym_app/app/members_screen.dart';
import 'package:top_gym_app/app/widgets/member_management_components.dart';
import 'package:top_gym_app/app/navigation/navigation_service.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/features/reports/domain/gym_report.dart';
import 'package:top_gym_app/features/reports/presentation/reports_screen.dart';
import 'package:top_gym_app/features/sessions/data/sessions_repository.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/features/expenses/data/expenses_repository.dart';
import 'package:top_gym_app/features/expenses/presentation/expenses_screen.dart';
import 'package:top_gym_app/features/training_catalog/data/training_catalog_repository.dart';
import 'package:top_gym_app/features/training_catalog/data/training_media_repository.dart';
import 'package:top_gym_app/features/training_catalog/domain/training_catalog_models.dart';
import 'package:top_gym_app/features/training_catalog/presentation/training_catalog_screen.dart';
import 'package:top_gym_app/app/services/training_image_storage.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

class _MemoryImageStorage implements TrainingImageStorage {
  final Map<String, Uint8List> _images = {};

  @override
  Future<StoredTrainingImage> save(PreparedTrainingImage image) async {
    final path = 'memory://${image.sha256}.jpg';
    _images[path] = image.bytes;
    return StoredTrainingImage(
      bytes: image.bytes,
      sha256: image.sha256,
      width: image.width,
      height: image.height,
      path: path,
      createdNewFile: true,
    );
  }

  @override
  Future<Uint8List> read(String path) async => _images[path]!;

  @override
  Future<void> delete(String path) async => _images.remove(path);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('assistant record results open the exact existing details UI', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final auth = LocalAuthService(database, iterations: 1000);
    final owner = await auth.createFirstOwner(
      username: 'assistant.records',
      displayName: 'Assistant Records Owner',
      password: 'assistant-records-passphrase',
    );
    final repository = GymRepository(database);
    final memberId = await repository.createMember(
      actor: owner.id,
      memberCode: 'LF-ASSIST-001',
      name: 'Assistant Search Member',
      phone: '01000000011',
    );
    final packageId = await repository.createPackage(
      actor: owner.id,
      code: 'assistant_records_package',
      nameAr: 'باقة نتائج البحث',
    );
    final typeId = await repository.createMembershipType(
      actor: owner.id,
      code: 'assistant_records_type',
      nameAr: 'مدة نتائج البحث',
      durationUnit: 'days',
      durationValue: 12,
    );
    final priceId = await repository.createPrice(
      actor: owner.id,
      planId: packageId,
      membershipTypeId: typeId,
      priceMinor: 125000,
    );
    final subscriptionId = await repository.createSubscription(
      memberId: memberId,
      planCode: 'assistant_records_package',
      membershipTypeCode: 'assistant_records_type',
      actor: owner.id,
      startDate: DateTime(2026, 12, 1),
      now: DateTime.utc(2026, 12, 1),
    );
    final subscriptionMatches = await repository
        .searchSubscriptionsForAssistant(
          query: 'Assistant Search Member',
          actor: owner.id,
        );
    expect(subscriptionMatches, hasLength(1));
    expect(subscriptionMatches.single.subscription.id, subscriptionId);
    expect(subscriptionMatches.single.member.id, memberId);
    expect(
      await repository.memberIdForAssistantSubscription(
        subscriptionId: subscriptionId,
        expectedMemberId: 'different-member',
        actor: owner.id,
      ),
      isNull,
      reason: 'A selected subscription cannot be rebound to another member.',
    );
    expect(
      await repository.memberIdForAssistantSubscription(
        subscriptionId: 'deleted-subscription',
        expectedMemberId: memberId,
        actor: owner.id,
      ),
      isNull,
      reason: 'A stale search result must not open a different record.',
    );
    final otherBranchRepository = GymRepository(
      database,
      branchId: 'unauthorized-branch',
      actorId: owner.id,
    );
    await expectLater(
      otherBranchRepository.searchSubscriptionsForAssistant(
        query: 'Assistant Search Member',
        actor: owner.id,
      ),
      throwsA(isA<StateError>()),
    );
    final expenses = ExpensesRepository(
      database,
      branchId: BranchBootstrap.mainId,
      actorId: owner.id,
    );
    final memberListPending = Completer<List<MemberSummary>>();
    final expenseId = await expenses.create(
      idempotencyKey: 'assistant-expense-search',
      description: 'Exact assistant expense record',
      amountMinor: 12345,
      method: 'cash',
      expenseAt: DateTime.utc(2026, 12, 1),
    );
    final imageStorage = _MemoryImageStorage();
    final sessions = SessionsRepository(
      database,
      branchId: BranchBootstrap.mainId,
      actorId: owner.id,
    );
    final trainingMedia = TrainingMediaRepository(
      database,
      actorId: owner.id,
      storage: imageStorage,
    );
    Future<TrainingMediaSelection> imageSelection(
      TrainingCatalogKind kind,
      String role,
      int seed,
    ) async {
      final canvas = image.Image(width: 8, height: 8);
      image.fill(canvas, color: image.ColorRgb8(seed, 100, 180));
      final asset = await trainingMedia.importImage(
        bytes: Uint8List.fromList(image.encodePng(canvas)),
        nameAr: 'Test media $seed',
        kind: kind,
        permissionCode: TrainingMediaRepository.createPermission(kind),
      );
      return TrainingMediaSelection(mediaFileId: asset.id, role: role);
    }

    final trainingCatalog = TrainingCatalogRepository(
      database,
      actorId: owner.id,
    );
    final exerciseStart = await imageSelection(
      TrainingCatalogKind.exercises,
      'start',
      21,
    );
    final exerciseEnd = await imageSelection(
      TrainingCatalogKind.exercises,
      'end',
      22,
    );
    final exerciseId = await trainingCatalog.createExercise(
      TrainingExerciseInput(
        nameAr: 'Exercise for exact lookup',
        nameEn: 'Exact search exercise',
        media: [exerciseStart, exerciseEnd],
      ),
    );
    final foodCover = await imageSelection(
      TrainingCatalogKind.foods,
      'cover',
      23,
    );
    final foodId = await trainingCatalog.createFood(
      TrainingFoodInput(
        nameAr: 'Food for exact lookup',
        nameEn: 'Exact search food',
        media: [foodCover],
      ),
    );

    Future<void> pump(Widget child) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => database),
            localAuthServiceProvider.overrideWith((ref) => auth),
            expensesRepositoryProvider.overrideWith((ref) => expenses),
            gymRepositoryProvider.overrideWith((ref) => repository),
            sessionsRepositoryProvider.overrideWith((ref) => sessions),
            businessClockProvider.overrideWith((ref) => BusinessClock()),
            memberSummariesProvider.overrideWith(
              (ref, day) => memberListPending.future,
            ),
          ],
          child: MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(body: child),
            ),
          ),
        ),
      );
      // The catalog can show an indeterminate progress indicator while its
      // SQLite-backed list and exact-record lookup resolve. Wait a bounded
      // period for those operations instead of requiring global quiescence.
      for (var tick = 0; tick < 12; tick++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump(const Duration(milliseconds: 30));
      }
      expect(tester.takeException(), isNull);
    }

    Future<void> closeDetails() async {
      final close = find.byType(TextButton).last;
      expect(close, findsOneWidget);
      await tester.tap(close);
      await tester.pump(const Duration(milliseconds: 250));
    }

    await pump(
      MembersScreen(
        actorId: owner.id,
        canManageFinance: true,
        permissions: owner.permissionCodes,
        onRefresh: () {},
        assistantRecordSelection: AssistantRecordSelection(
          id: memberId,
          entityType: 'member',
          requestId: 2,
        ),
      ),
    );
    expect(find.text('Assistant Search Member'), findsWidgets);
    expect(find.byType(Dialog), findsOneWidget);
    expect(
      memberListPending.isCompleted,
      isFalse,
      reason: 'Exact member navigation must not wait for the full member list.',
    );
    memberListPending.complete(const []);
    await tester.pump(const Duration(milliseconds: 1));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();

    await pump(
      MembersScreen(
        actorId: owner.id,
        canManageFinance: true,
        permissions: owner.permissionCodes,
        onRefresh: () {},
        assistantRecordSelection: AssistantRecordSelection(
          id: subscriptionId,
          parentId: memberId,
          entityType: 'subscription',
          requestId: 20,
        ),
      ),
    );
    expect(find.byType(Dialog), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey('member-detail-tab-subscriptions')),
          )
          .selected,
      isTrue,
    );
    expect(
      find.byKey(ValueKey('member-subscription-record-$subscriptionId')),
      findsOneWidget,
      reason: 'The exact subscription should be highlighted in its history.',
    );
    expect(
      tester
          .widget<MemberHistoryCard>(
            find.byKey(ValueKey('member-subscription-record-$subscriptionId')),
          )
          .selected,
      isTrue,
    );
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();

    final packages = await repository.listPackages(
      includeInactive: true,
      includeArchived: true,
    );
    final package = packages.singleWhere((item) => item.id == packageId);
    await pump(
      PackagesManagementScreen(
        actorId: owner.id,
        canManage: true,
        assistantRecordSelection: AssistantRecordSelection(
          id: packageId,
          entityType: 'plan',
          requestId: 3,
        ),
      ),
    );
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(package.nameAr), findsWidgets);
    await closeDetails();

    final types = await repository.listMembershipTypes(
      includeInactive: true,
      includeArchived: true,
    );
    final type = types.singleWhere((item) => item.id == typeId);
    await pump(
      MembershipTypesManagementScreen(
        actorId: owner.id,
        canManage: true,
        assistantRecordSelection: AssistantRecordSelection(
          id: typeId,
          entityType: 'type',
          requestId: 4,
        ),
      ),
    );
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(type.nameAr), findsWidgets);
    await closeDetails();

    await pump(
      PricingManagementScreen(
        actorId: owner.id,
        canManage: true,
        assistantRecordSelection: AssistantRecordSelection(
          id: priceId,
          entityType: 'price',
          requestId: 5,
        ),
      ),
    );
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(package.nameAr), findsWidgets);
    expect(find.text(type.nameAr), findsWidgets);
    await closeDetails();

    await pump(
      ExpensesScreen(
        canCreate: false,
        canEdit: false,
        canVoid: false,
        assistantRecordSelection: AssistantRecordSelection(
          id: expenseId,
          entityType: 'expense',
          requestId: 6,
        ),
      ),
    );
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Exact assistant expense record'), findsWidgets);
    await closeDetails();

    await pump(
      TrainingCatalogScreen(
        kind: TrainingCatalogKind.exercises,
        actorId: owner.id,
        permissions: owner.permissionCodes,
        assistantRecordSelection: AssistantRecordSelection(
          id: exerciseId,
          entityType: 'exercise',
          requestId: 7,
        ),
      ),
    );
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Exercise for exact lookup'), findsWidgets);
    await closeDetails();

    await pump(
      TrainingCatalogScreen(
        kind: TrainingCatalogKind.foods,
        actorId: owner.id,
        permissions: owner.permissionCodes,
        assistantRecordSelection: AssistantRecordSelection(
          id: foodId,
          entityType: 'food',
          requestId: 8,
        ),
      ),
    );
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Food for exact lookup'), findsWidgets);

    final secondMemberId = await repository.createMember(
      actor: owner.id,
      memberCode: 'LF-ASSIST-002',
      name: 'Other report result',
      phone: '01000000012',
    );
    final secondSubscriptionId = await repository.createSubscription(
      memberId: secondMemberId,
      planCode: 'assistant_records_package',
      membershipTypeCode: 'assistant_records_type',
      actor: owner.id,
      startDate: DateTime(2026, 12, 1),
      now: DateTime.utc(2026, 12, 1),
    );
    await pump(
      ReportsScreen(
        actorId: owner.id,
        canManageFinance: true,
        permissions: owner.permissionCodes,
        assistantRecordSelection: AssistantRecordSelection(
          id: subscriptionId,
          entityType: 'report:subscriptions',
          reportKind: GymReportKind.subscriptions,
          requestId: 90,
        ),
      ),
    );
    expect(find.byKey(ValueKey('report-row-$subscriptionId')), findsOneWidget);
    expect(
      find.byKey(ValueKey('report-row-$secondSubscriptionId')),
      findsNothing,
    );
  });
}
