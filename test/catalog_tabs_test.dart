import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/catalog_screens.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

int _catalogCardCount(WidgetTester tester, String key) => tester
    .widgetList<Card>(
      find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(Card),
      ),
    )
    .length;

void _expectCatalogTargetHelp(
  String id,
  AppRouteId route, {
  String? arabicContains,
  String? englishContains,
}) {
  final target = GuideTargetRegistry.instance.find(id, route);
  expect(target, isNotNull, reason: 'Missing stable target: $id');
  expect(target!.explanationAr, isNotEmpty, reason: 'Missing Arabic help: $id');
  expect(target.explanationEn, isNotEmpty, reason: 'Missing English help: $id');
  if (arabicContains != null) {
    expect(target.explanationAr, contains(arabicContains));
  }
  if (englishContains != null) {
    expect(target.explanationEn, contains(englishContains));
  }
}

void main() {
  testWidgets('package guide follows real fields and repository save result', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'catalog.guide.owner',
          displayName: 'Catalog Guide Owner',
          password: 'catalog-guide-passphrase',
        );
    final repository = GymRepository(database);
    final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
      (entry) => entry.id == 'catalog.package.create',
    );
    final session = AssistantWorkflowRuntime.session..start(workflow);
    addTearDown(session.cancel);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) => database)],
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: PackagesManagementScreen(
                actorId: owner.id,
                canManage: true,
                permissions: {
                  'route.packages.view',
                  'packages.create',
                  'packages.edit',
                  'packages.status',
                  'packages.deleteArchive',
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('packages-add-button')));
    // The focused field's caret and the guide's initial target lookup can keep
    // scheduled frames active, so advance a bounded interval rather than
    // waiting for an idle frame that should not occur while the dialog is open.
    await tester.pump(const Duration(milliseconds: 500));
    expect(session.step?.targetId, 'catalog.package.name');
    _expectCatalogTargetHelp(
      'catalog.package.form.close',
      AppRouteId.packages,
      englishContains: 'Close the form',
    );
    _expectCatalogTargetHelp(
      'catalog.package.form.cancel',
      AppRouteId.packages,
      englishContains: 'Cancel and close the form',
    );
    final packageNameHelp = GuideTargetRegistry.instance.find(
      'catalog.package.name',
      AppRouteId.packages,
    );
    expect(packageNameHelp?.explanationAr, contains('الاسم العربي'));
    expect(packageNameHelp?.explanationEn, contains('Required Arabic'));
    _expectCatalogTargetHelp(
      'catalog.package.code',
      AppRouteId.packages,
      arabicContains: 'كودًا فريدًا',
      englishContains: 'unique code',
    );
    _expectCatalogTargetHelp(
      'catalog.package.description',
      AppRouteId.packages,
      arabicContains: 'اختياري',
      englishContains: 'Optional package description',
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Guide Package');
    await tester.pump();
    expect(session.step?.targetId, 'catalog.package.code');
    await tester.enterText(fields.at(1), 'invalid-code!');
    await tester.pump();
    expect(session.step?.targetId, 'catalog.package.code');
    await tester.enterText(fields.at(1), 'guide_package');
    await tester.pump();
    expect(session.step?.targetId, 'catalog.package.description');
    expect(session.advanceEducationalStep(), isTrue);
    await tester.pump();
    expect(session.step?.targetId, 'catalog.package.save');

    await tester.tap(find.byKey(const ValueKey('catalog-dialog-save')));
    await tester.pumpAndSettle();
    expect(session.completed, isTrue);
    expect(
      (await repository.listPackages()).any(
        (package) => package.code == 'guide_package',
      ),
      isTrue,
    );
  });

  testWidgets('catalog Explain Element identifies actions without executing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'catalog.explain.element',
          displayName: 'Catalog Explain Element',
          password: 'catalog-guide-passphrase',
        );
    final repository = GymRepository(database);
    final package = (await repository.listPackages()).first;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) => database)],
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: PackagesManagementScreen(
                actorId: owner.id,
                canManage: true,
                permissions: {'route.packages.view', 'packages.deleteArchive'},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final field in ['name', 'code', 'status', 'description']) {
      _expectCatalogTargetHelp(
        'catalog.package.record.$field:${package.id}',
        AppRouteId.packages,
      );
    }
    GuideTargetRegistry.instance.setExplainMode(true);
    await tester.pump();
    await tester.tap(
      find.byKey(
        ValueKey('guide-target-catalog.package.record.name:${package.id}'),
      ),
    );
    await tester.pump();
    expect(
      GuideTargetRegistry.instance.takePendingExplanation()?.id,
      'catalog.package.record.name:${package.id}',
    );
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      (await repository.listPackages()).any((row) => row.id == package.id),
      isTrue,
      reason: 'Selecting a package value in Explain Mode must be read-only.',
    );
    await tester.tap(find.byKey(ValueKey('package-view-${package.id}')));
    await tester.pumpAndSettle();
    _expectCatalogTargetHelp(
      'catalog.package.details.code',
      AppRouteId.packages,
      englishContains: 'internal code',
    );
    _expectCatalogTargetHelp(
      'catalog.package.details.close',
      AppRouteId.packages,
      englishContains: 'Close package details',
    );
    GuideTargetRegistry.instance.setExplainMode(true);
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey('guide-target-catalog.package.details.code')),
    );
    await tester.pump();
    expect(
      GuideTargetRegistry.instance.takePendingExplanation()?.id,
      'catalog.package.details.code',
    );
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('إغلاق').last);
    await tester.pumpAndSettle();
    final targetId = 'catalog.package.archive:${package.id}';
    _expectCatalogTargetHelp(
      'catalog.package.search',
      AppRouteId.packages,
      englishContains: 'Search packages',
    );
    _expectCatalogTargetHelp(
      'catalog.package.filter.status',
      AppRouteId.packages,
      englishContains: 'Filter packages',
    );
    final packageCountBeforeFilterExplanation = _catalogCardCount(
      tester,
      'packages-card-grid',
    );
    GuideTargetRegistry.instance.setExplainMode(true);
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey('guide-target-catalog.package.filter.status')),
    );
    await tester.pump();
    expect(
      GuideTargetRegistry.instance.takePendingExplanation()?.id,
      'catalog.package.filter.status',
    );
    expect(GuideTargetRegistry.instance.explainMode, isFalse);
    expect(
      _catalogCardCount(tester, 'packages-card-grid'),
      packageCountBeforeFilterExplanation,
    );
    expect(
      tester
          .widgetList<ChoiceChip>(
            find.descendant(
              of: find.byKey(const ValueKey('packages-filter-tabs')),
              matching: find.byType(ChoiceChip),
            ),
          )
          .first
          .selected,
      isTrue,
      reason: 'Explaining a filter must not select a different filter value.',
    );
    _expectCatalogTargetHelp(
      'catalog.package.refresh',
      AppRouteId.packages,
      englishContains: 'Reload package data',
    );
    final target = GuideTargetRegistry.instance.find(
      targetId,
      AppRouteId.packages,
    );
    expect(target, isNotNull);
    expect(target!.explanationAr, contains('تأكيد أرشفة الباقة'));
    expect(target.explanationEn, contains('archive confirmation'));

    GuideTargetRegistry.instance.setExplainMode(true);
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey('guide-target-catalog.package.search')),
    );
    await tester.pump();
    expect(
      GuideTargetRegistry.instance.takePendingExplanation()?.id,
      'catalog.package.search',
    );
    expect(find.byKey(const ValueKey('packages-search')), findsOneWidget);
    GuideTargetRegistry.instance.setExplainMode(true);
    await tester.pump();
    await tester.tap(find.byKey(ValueKey('package-archive-${package.id}')));
    await tester.pump();

    expect(GuideTargetRegistry.instance.explainMode, isFalse);
    expect(GuideTargetRegistry.instance.takePendingExplanation()?.id, targetId);
    expect(
      (await repository.listPackages()).any((row) => row.id == package.id),
      isTrue,
    );
  });

  testWidgets('package guide does not complete after repository save failure', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'catalog.guide.duplicate',
          displayName: 'Catalog Guide Duplicate',
          password: 'catalog-guide-passphrase',
        );
    final repository = GymRepository(database);
    await repository.createPackage(
      actor: owner.id,
      code: 'existing_package',
      nameAr: 'Existing package',
    );
    final session = AssistantWorkflowRuntime.session
      ..start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (entry) => entry.id == 'catalog.package.create',
        ),
      );
    addTearDown(session.cancel);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) => database)],
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: PackagesManagementScreen(
                actorId: owner.id,
                canManage: true,
                permissions: {'route.packages.view', 'packages.create'},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('packages-add-button')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(TextFormField).at(0), 'Duplicate');
    await tester.pump();
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'existing_package',
    );
    await tester.pump();
    expect(session.step?.targetId, 'catalog.package.description');
    session.advanceEducationalStep();
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('catalog-dialog-save')));
    await tester.pumpAndSettle();

    expect(session.completed, isFalse);
    expect(session.workflow, isNull);
    expect(await repository.listPackages(), hasLength(3));
  });

  testWidgets('membership type guide follows valid fields and real save', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'catalog.guide.type',
          displayName: 'Catalog Guide Type',
          password: 'catalog-guide-passphrase',
        );
    final repository = GymRepository(database);
    final session = AssistantWorkflowRuntime.session
      ..start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (entry) => entry.id == 'catalog.membershipType.create',
        ),
      );
    addTearDown(session.cancel);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) => database)],
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: MembershipTypesManagementScreen(
                actorId: owner.id,
                canManage: true,
                permissions: {
                  'route.membershipTypes.view',
                  'membershipTypes.create',
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('membership-types-add-button')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(session.step?.targetId, 'catalog.membershipType.name');
    _expectCatalogTargetHelp(
      'catalog.membershipType.form.cancel',
      AppRouteId.membershipTypes,
      englishContains: 'Cancel and close the form',
    );
    for (final field in [
      'catalog.membershipType.name',
      'catalog.membershipType.code',
      'catalog.membershipType.duration',
      'catalog.membershipType.unit',
    ]) {
      _expectCatalogTargetHelp(field, AppRouteId.membershipTypes);
    }
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Guide duration');
    await tester.pump();
    await tester.enterText(fields.at(1), 'guide_duration');
    await tester.pump();
    await tester.enterText(fields.at(2), '12');
    await tester.pump();
    expect(session.step?.targetId, 'catalog.membershipType.unit');
    session.advanceEducationalStep();
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('catalog-dialog-save')));
    await tester.pumpAndSettle();

    expect(session.completed, isTrue);
    expect(
      (await repository.listMembershipTypes()).any(
        (type) => type.code == 'guide_duration',
      ),
      isTrue,
    );
  });

  testWidgets('membership type edit guide validates fields and saves', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'catalog.guide.type.edit',
          displayName: 'Catalog Type Edit Guide',
          password: 'catalog-guide-passphrase',
        );
    final repository = GymRepository(database);
    final type = (await repository.listMembershipTypes()).first;
    final session = AssistantWorkflowRuntime.session
      ..start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (entry) => entry.id == 'catalog.membershipType.edit',
        ),
      );
    addTearDown(session.cancel);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) => database)],
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: MembershipTypesManagementScreen(
                actorId: owner.id,
                canManage: true,
                permissions: {
                  'route.membershipTypes.view',
                  'membershipTypes.edit',
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(session.step?.targetId, 'catalog.membershipType.list');
    await tester.tap(find.byKey(ValueKey('type-edit-${type.id}')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(session.step?.targetId, 'catalog.membershipType.name');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Edited duration');
    await tester.pump();
    expect(session.step?.targetId, 'catalog.membershipType.code');
    await tester.enterText(fields.at(1), 'edited_${type.code}');
    await tester.pump();
    expect(session.step?.targetId, 'catalog.membershipType.duration');
    await tester.enterText(fields.at(2), '13');
    await tester.pump();
    expect(session.step?.targetId, 'catalog.membershipType.save');
    await tester.tap(find.byKey(const ValueKey('catalog-dialog-save')));
    await tester.pumpAndSettle();

    expect(session.completed, isTrue);
    final updated = (await repository.listMembershipTypes()).singleWhere(
      (row) => row.id == type.id,
    );
    expect(updated.nameAr, 'Edited duration');
    expect(updated.code, 'edited_${type.code}');
    expect(updated.durationValue, 13);
  });

  testWidgets('subscription price edit guide saves repository result', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'catalog.guide.price.edit',
          displayName: 'Catalog Price Edit Guide',
          password: 'catalog-guide-passphrase',
        );
    final repository = GymRepository(database);
    final oldPrice = (await repository.listPackagePrices()).first;
    final session = AssistantWorkflowRuntime.session
      ..start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (entry) => entry.id == 'catalog.price.edit',
        ),
      );
    addTearDown(session.cancel);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) => database)],
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: PricingManagementScreen(
                actorId: owner.id,
                canManage: true,
                permissions: {'route.prices.view', 'prices.edit'},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(session.step?.targetId, 'catalog.price.list');
    await tester.tap(
      find.byKey(
        ValueKey('price-edit-${oldPrice.plan.code}-${oldPrice.type.nameAr}'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(session.step?.targetId, 'catalog.price.amount');
    await tester.enterText(
      find.byKey(const ValueKey('catalog-price-amount-field')),
      '123.00',
    );
    await tester.pump();
    expect(session.step?.targetId, 'catalog.price.save');
    await tester.tap(find.byKey(const ValueKey('catalog-dialog-save')));
    await tester.pumpAndSettle();

    expect(session.completed, isTrue);
    expect(
      (await repository.listPackagePrices()).any(
        (entry) =>
            entry.plan.id == oldPrice.plan.id &&
            entry.type.id == oldPrice.type.id &&
            entry.price.priceMinor == 12300,
      ),
      isTrue,
    );
  });

  testWidgets('subscription price create guide saves a selected pair', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'catalog.guide.price.create',
          displayName: 'Catalog Price Create Guide',
          password: 'catalog-guide-passphrase',
        );
    final repository = GymRepository(database);
    final type = (await repository.listMembershipTypes()).first;
    await repository.createPackage(
      actor: owner.id,
      code: 'guide_price_package',
      nameAr: 'Guide price package',
    );
    final package = (await repository.listPackages()).singleWhere(
      (entry) => entry.code == 'guide_price_package',
    );
    final pair = (package: package, type: type);
    final session = AssistantWorkflowRuntime.session
      ..start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (entry) => entry.id == 'catalog.price.create',
        ),
      );
    addTearDown(session.cancel);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) => database)],
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: PricingManagementScreen(
                actorId: owner.id,
                canManage: true,
                permissions: {'route.prices.view', 'prices.create'},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final missingPairButton = find.byKey(
      ValueKey('missing-price-${pair.package.code}-${pair.type.nameAr}'),
    );
    await tester.ensureVisible(missingPairButton);
    await tester.tap(missingPairButton);
    await tester.pump(const Duration(milliseconds: 500));
    expect(session.step?.targetId, 'catalog.price.package');
    _expectCatalogTargetHelp(
      'catalog.price.form.cancel',
      AppRouteId.prices,
      englishContains: 'Cancel and close the form',
    );
    for (final field in [
      'catalog.price.package',
      'catalog.price.type',
      'catalog.price.amount',
    ]) {
      _expectCatalogTargetHelp(field, AppRouteId.prices);
    }
    expect(package.id, pair.package.id);
    expect(type.id, pair.type.id);
    session.advanceEducationalStep();
    await tester.pump();
    expect(session.step?.targetId, 'catalog.price.type');
    session.advanceEducationalStep();
    await tester.pump();
    expect(session.step?.targetId, 'catalog.price.amount');
    await tester.enterText(
      find.byKey(const ValueKey('catalog-price-amount-field')),
      '275.50',
    );
    await tester.pump();
    expect(session.step?.targetId, 'catalog.price.save');
    await tester.tap(find.byKey(const ValueKey('catalog-dialog-save')));
    await tester.pumpAndSettle();

    expect(session.completed, isTrue);
    expect(
      (await repository.listPackagePrices()).any(
        (entry) =>
            entry.plan.id == pair.package.id &&
            entry.type.id == pair.type.id &&
            entry.price.priceMinor == 27550,
      ),
      isTrue,
    );
  });

  testWidgets('membership type status and archive guides await real outcomes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'catalog.guide.type.maintenance',
          displayName: 'Catalog Type Maintenance Guide',
          password: 'catalog-guide-passphrase',
        );
    final repository = GymRepository(database);
    final type = (await repository.listMembershipTypes()).first;
    final session = AssistantWorkflowRuntime.session
      ..start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (entry) => entry.id == 'catalog.membershipType.status',
        ),
      );
    addTearDown(session.cancel);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) => database)],
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: MembershipTypesManagementScreen(
                actorId: owner.id,
                canManage: true,
                permissions: {
                  'route.membershipTypes.view',
                  'membershipTypes.status',
                  'membershipTypes.deleteArchive',
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    _expectCatalogTargetHelp(
      'catalog.membershipType.status:${type.id}',
      AppRouteId.membershipTypes,
    );
    await tester.tap(find.byKey(ValueKey('type-toggle-${type.id}')));
    await tester.pumpAndSettle();
    expect(session.completed, isTrue);
    expect(
      (await repository.listMembershipTypes(
        includeInactive: true,
      )).singleWhere((row) => row.id == type.id).isActive,
      isFalse,
    );

    session.start(
      GuidedWorkflowRegistry.workflows.singleWhere(
        (entry) => entry.id == 'catalog.membershipType.status',
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(ValueKey('type-toggle-${type.id}')));
    await tester.pumpAndSettle();
    expect(session.completed, isTrue);
    expect(
      (await repository.listMembershipTypes())
          .singleWhere((row) => row.id == type.id)
          .isActive,
      isTrue,
    );

    session.start(
      GuidedWorkflowRegistry.workflows.singleWhere(
        (entry) => entry.id == 'catalog.membershipType.archive',
      ),
    );
    await tester.pump();
    _expectCatalogTargetHelp(
      'catalog.membershipType.archive:${type.id}',
      AppRouteId.membershipTypes,
    );
    await tester.tap(find.byKey(ValueKey('type-archive-${type.id}')));
    await tester.pumpAndSettle();
    expect(session.completed, isFalse);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();

    expect(session.completed, isTrue);
    expect(
      (await repository.listMembershipTypes(
        includeInactive: true,
        includeArchived: true,
      )).any((row) => row.id == type.id),
      isFalse,
    );
  });

  testWidgets('subscription price status and archive guides await outcomes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'catalog.guide.price.maintenance',
          displayName: 'Catalog Price Maintenance Guide',
          password: 'catalog-guide-passphrase',
        );
    final repository = GymRepository(database);
    final price = (await repository.listPackagePrices()).first;
    final session = AssistantWorkflowRuntime.session
      ..start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (entry) => entry.id == 'catalog.price.status',
        ),
      );
    addTearDown(session.cancel);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) => database)],
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: PricingManagementScreen(
                actorId: owner.id,
                canManage: true,
                permissions: {
                  'route.prices.view',
                  'prices.status',
                  'prices.deleteArchive',
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    _expectCatalogTargetHelp(
      'catalog.price.status:${price.plan.code}:${price.type.nameAr}',
      AppRouteId.prices,
    );
    final typeName = price.type.nameAr;
    final toggleKey = ValueKey('price-toggle-${price.plan.code}-$typeName');
    await tester.tap(find.byKey(toggleKey));
    await tester.pumpAndSettle();
    expect(session.completed, isTrue);
    expect(
      (await repository.listPackagePrices(includeInactive: true))
          .singleWhere((entry) => entry.price.id == price.price.id)
          .price
          .isActive,
      isFalse,
    );

    session.start(
      GuidedWorkflowRegistry.workflows.singleWhere(
        (entry) => entry.id == 'catalog.price.status',
      ),
    );
    await tester.pump();
    await tester.tap(
      find.byKey(ValueKey('price-toggle-${price.plan.code}-$typeName')),
    );
    await tester.pumpAndSettle();
    expect(session.completed, isTrue);
    expect(
      (await repository.listPackagePrices())
          .singleWhere((entry) => entry.price.id == price.price.id)
          .price
          .isActive,
      isTrue,
    );

    session.start(
      GuidedWorkflowRegistry.workflows.singleWhere(
        (entry) => entry.id == 'catalog.price.archive',
      ),
    );
    await tester.pump();
    _expectCatalogTargetHelp(
      'catalog.price.archive:${price.plan.code}:$typeName',
      AppRouteId.prices,
    );
    await tester.tap(
      find.byKey(ValueKey('price-delete-${price.plan.code}-$typeName')),
    );
    await tester.pumpAndSettle();
    expect(session.completed, isFalse);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();

    expect(session.completed, isTrue);
    expect(
      (await repository.listPackagePrices(
        includeInactive: true,
        includeArchived: true,
      )).any((entry) => entry.price.id == price.price.id),
      isFalse,
    );
  });

  testWidgets(
    'package edit guide completes only after actual repository save',
    (tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await database.seedApprovedPlans();
      final owner = await LocalAuthService(database, iterations: 1000)
          .createFirstOwner(
            username: 'catalog.guide.edit',
            displayName: 'Catalog Guide Edit',
            password: 'catalog-guide-passphrase',
          );
      final repository = GymRepository(database);
      final package = (await repository.listPackages()).first;
      final session = AssistantWorkflowRuntime.session
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (entry) => entry.id == 'catalog.package.edit',
          ),
        );
      addTearDown(session.cancel);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWith((ref) => database)],
          child: MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: PackagesManagementScreen(
                  actorId: owner.id,
                  canManage: true,
                  permissions: {'route.packages.view', 'packages.edit'},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(session.step?.targetId, 'catalog.package.list');
      await tester.tap(find.byKey(ValueKey('package-edit-${package.id}')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(session.step?.targetId, 'catalog.package.name');
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Edited package',
      );
      await tester.pump();
      expect(session.step?.targetId, 'catalog.package.code');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'edited_${package.code}',
      );
      await tester.pump();
      expect(session.step?.targetId, 'catalog.package.save');
      await tester.tap(find.byKey(const ValueKey('catalog-dialog-save')));
      await tester.pumpAndSettle();

      expect(session.completed, isTrue);
      final updated = (await repository.listPackages()).singleWhere(
        (row) => row.id == package.id,
      );
      expect(updated.nameAr, 'Edited package');
      expect(updated.code, 'edited_${package.code}');
    },
  );

  testWidgets('package status guide completes after repository mutation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'catalog.guide.status',
          displayName: 'Catalog Guide Status',
          password: 'catalog-guide-passphrase',
        );
    final repository = GymRepository(database);
    final package = (await repository.listPackages()).first;
    final session = AssistantWorkflowRuntime.session
      ..start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (entry) => entry.id == 'catalog.package.status',
        ),
      );
    addTearDown(session.cancel);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) => database)],
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: PackagesManagementScreen(
                actorId: owner.id,
                canManage: true,
                permissions: {'route.packages.view', 'packages.status'},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(session.step?.targetId, 'catalog.package.list');
    await tester.tap(find.byKey(ValueKey('package-toggle-${package.id}')));
    await tester.pumpAndSettle();

    expect(session.completed, isTrue);
    final updated = (await repository.listPackages(
      includeInactive: true,
    )).singleWhere((row) => row.id == package.id);
    expect(updated.isActive, isFalse);

    session.start(
      GuidedWorkflowRegistry.workflows.singleWhere(
        (entry) => entry.id == 'catalog.package.status',
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(ValueKey('package-toggle-${package.id}')));
    await tester.pumpAndSettle();
    expect(session.completed, isTrue);
    expect(
      (await repository.listPackages())
          .singleWhere((row) => row.id == package.id)
          .isActive,
      isTrue,
    );
  });

  testWidgets(
    'package archive guide waits for confirmation and action result',
    (tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await database.seedApprovedPlans();
      final owner = await LocalAuthService(database, iterations: 1000)
          .createFirstOwner(
            username: 'catalog.guide.archive',
            displayName: 'Catalog Guide Archive',
            password: 'catalog-guide-passphrase',
          );
      final repository = GymRepository(database);
      final package = (await repository.listPackages()).first;
      final session = AssistantWorkflowRuntime.session
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (entry) => entry.id == 'catalog.package.archive',
          ),
        );
      addTearDown(session.cancel);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWith((ref) => database)],
          child: MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: PackagesManagementScreen(
                  actorId: owner.id,
                  canManage: true,
                  permissions: {
                    'route.packages.view',
                    'packages.deleteArchive',
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(session.step?.targetId, 'catalog.package.list');
      await tester.tap(find.byKey(ValueKey('package-archive-${package.id}')));
      await tester.pumpAndSettle();
      expect(session.completed, isFalse);
      expect(find.byType(AlertDialog), findsOneWidget);
      _expectCatalogTargetHelp(
        'catalog.package.archive.confirmation.confirm',
        AppRouteId.packages,
        englishContains: 'Confirm the operation',
      );
      GuideTargetRegistry.instance.setExplainMode(true);
      await tester.pump();
      await tester.tap(
        find.byKey(
          const ValueKey(
            'guide-target-catalog.package.archive.confirmation.confirm',
          ),
        ),
      );
      await tester.pump();
      expect(
        GuideTargetRegistry.instance.takePendingExplanation()?.id,
        'catalog.package.archive.confirmation.confirm',
      );
      expect(
        (await repository.listPackages(
          includeInactive: true,
          includeArchived: true,
        )).any((row) => row.id == package.id),
        isTrue,
        reason: 'Explain Element must not confirm an archive operation.',
      );
      await tester.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();
      expect(session.completed, isFalse);
      expect(
        (await repository.listPackages(
          includeInactive: true,
          includeArchived: true,
        )).any((row) => row.id == package.id),
        isTrue,
        reason: 'Canceling the confirmation must preserve the package.',
      );
      await tester.tap(find.byKey(ValueKey('package-archive-${package.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton).last);
      await tester.pumpAndSettle();

      expect(session.completed, isTrue);
      final remaining = await repository.listPackages(
        includeInactive: true,
        includeArchived: true,
      );
      expect(remaining.any((row) => row.id == package.id), isFalse);
    },
  );

  testWidgets(
    'packages show all matching cards without sorting or pagination',
    (tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await database.seedApprovedPlans();
      final owner = await LocalAuthService(database, iterations: 1000)
          .createFirstOwner(
            username: 'paging.catalog',
            displayName: 'Paging Owner',
            password: 'paging-catalog-passphrase',
          );
      final repository = GymRepository(database);
      for (var i = 1; i <= 5; i++) {
        await repository.createPackage(
          actor: owner.id,
          code: 'test_package_$i',
          nameAr: 'باقة تجريبية $i',
        );
      }
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWith((ref) => database)],
          child: MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: PackagesManagementScreen(
                  actorId: owner.id,
                  canManage: true,
                  permissions: owner.permissionCodes,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_catalogCardCount(tester, 'packages-card-grid'), 7);
      expect(find.text('1 / 2'), findsNothing);
      expect(find.text('عدد الصفوف'), findsNothing);
      expect(find.byKey(const ValueKey('packages-sort-tabs')), findsNothing);
      expect(
        find.byKey(const ValueKey('packages-page-size-tabs')),
        findsNothing,
      );
      await tester.enterText(
        find.byKey(const ValueKey('packages-search')),
        'test_package_1',
      );
      await tester.pumpAndSettle();
      expect(_catalogCardCount(tester, 'packages-card-grid'), 1);
      expect(find.text('1 / 1'), findsNothing);
      expect(_catalogCardCount(tester, 'packages-card-grid'), 1);
    },
  );

  testWidgets('package and price dialogs fit short windows in both themes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'catalog.popup.owner',
          displayName: 'Catalog Owner',
          password: 'catalog-popup-password',
        );

    Future<void> pumpCatalog(
      Brightness brightness, {
      required bool prices,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWith((ref) => database)],
          child: MaterialApp(
            theme: buildTopGymTheme(brightness),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: prices
                    ? PricingManagementScreen(
                        actorId: owner.id,
                        canManage: true,
                        permissions: owner.permissionCodes,
                      )
                    : PackagesManagementScreen(
                        actorId: owner.id,
                        canManage: true,
                        permissions: owner.permissionCodes,
                      ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> checkSizes(String label) async {
      for (final size in [
        const Size(1366, 768),
        const Size(720, 500),
        const Size(600, 500),
        const Size(520, 420),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$label at $size');
      }
      tester.view.physicalSize = const Size(1366, 768);
      await tester.pumpAndSettle();
    }

    for (final brightness in [Brightness.light, Brightness.dark]) {
      tester.view.physicalSize = const Size(1366, 768);
      await pumpCatalog(brightness, prices: false);
      await checkSizes('packages page');
      await tester.tap(find.byKey(const ValueKey('packages-add-button')));
      await tester.pumpAndSettle();
      await checkSizes('package form');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();

      await pumpCatalog(brightness, prices: true);
      await checkSizes('pricing page');
      await tester.tap(find.byKey(const ValueKey('prices-add-button')));
      await tester.pumpAndSettle();
      await checkSizes('price form');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('catalog forms remain usable on short windows with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'compact.owner',
          displayName: 'Compact Owner',
          password: 'compact-test-passphrase',
        );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) => database)],
        child: MaterialApp(
          theme: buildTopGymTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.25)),
            child: child!,
          ),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: MembershipTypesManagementScreen(
                actorId: owner.id,
                canManage: true,
                permissions: owner.permissionCodes,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة نوع عضوية'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'opening membership form');
    await tester.tap(find.text('حفظ').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'validation messages');
    expect(find.text('هذا الحقل مطلوب'), findsWidgets);
    await tester.tap(find.byTooltip('إغلاق').last);
    await tester.pumpAndSettle();
  });

  testWidgets('package and price records never require horizontal scrolling', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'catalog.no-side-scroll',
          displayName: 'Catalog Owner',
          password: 'catalog-no-side-scroll-password',
        );

    for (final page in [
      PackagesManagementScreen(
        actorId: owner.id,
        canManage: true,
        permissions: owner.permissionCodes,
      ),
      PricingManagementScreen(
        actorId: owner.id,
        canManage: true,
        permissions: owner.permissionCodes,
      ),
    ]) {
      for (final size in [
        const Size(1920, 1080),
        const Size(1366, 768),
        const Size(1024, 768),
        const Size(600, 500),
        const Size(720, 600),
        const Size(520, 500),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWith((ref) => database)],
            child: MaterialApp(
              theme: buildTopGymTheme(Brightness.light),
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(body: page),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final grid = find.byKey(
          ValueKey(
            page is PricingManagementScreen
                ? 'prices-card-grid'
                : 'packages-card-grid',
          ),
        );
        expect(grid, findsOneWidget, reason: 'Catalog cards at $size');
        final scrollables = tester.widgetList<Scrollable>(
          find.descendant(of: grid, matching: find.byType(Scrollable)),
        );
        expect(scrollables, isNotEmpty, reason: 'Scrollable cards at $size');
        expect(
          scrollables.where(
            (scrollable) =>
                scrollable.axisDirection == AxisDirection.left ||
                scrollable.axisDirection == AxisDirection.right,
          ),
          isEmpty,
          reason: 'No horizontal scrolling at $size',
        );
        expect(tester.takeException(), isNull, reason: 'No overflow at $size');
      }
    }
  });

  testWidgets(
    'package and pricing cards use compact status and duration tabs',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await database.seedApprovedPlans();
      final owner = await LocalAuthService(database, iterations: 1000)
          .createFirstOwner(
            username: 'catalog.separate.owner',
            displayName: 'Catalog Owner',
            password: 'catalog-separate-password',
          );
      final repository = GymRepository(database);
      final seededPrices = await repository.listPackagePrices();
      final price = seededPrices.first;
      await (database.delete(
        database.planPrices,
      )..where((row) => row.id.equals(price.price.id))).go();
      final archivedPrice = seededPrices[1];
      await (database.update(
        database.planPrices,
      )..where((row) => row.id.equals(archivedPrice.price.id))).write(
        PlanPricesCompanion(
          isActive: const Value(false),
          archivedAt: Value(DateTime.utc(2026, 11, 23)),
        ),
      );

      Future<void> pumpPage(
        Widget page, {
        Brightness brightness = Brightness.light,
      }) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWith((ref) => database)],
            child: MaterialApp(
              theme: buildTopGymTheme(brightness),
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(body: page),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pumpPage(
        PackagesManagementScreen(
          actorId: owner.id,
          canManage: true,
          permissions: owner.permissionCodes,
        ),
      );
      expect(find.byKey(const ValueKey('page-title-packages')), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
      expect(find.byKey(const ValueKey('prices-duration-tabs')), findsNothing);
      expect(find.byKey(const ValueKey('packages-card-grid')), findsOneWidget);
      expect(_catalogCardCount(tester, 'packages-card-grid'), 2);
      expect(
        find.byKey(const ValueKey('packages-filter-tabs')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('packages-sort-tabs')), findsNothing);
      expect(
        find.byKey(const ValueKey('packages-page-size-tabs')),
        findsNothing,
      );
      expect(find.text('عدد الصفوف'), findsNothing);
      expect(find.text('ترتيب حسب'), findsNothing);
      expect(find.byKey(const ValueKey('packages-add-button')), findsOneWidget);
      expect(find.byType(DropdownButtonFormField<dynamic>), findsNothing);

      await pumpPage(
        PricingManagementScreen(
          actorId: owner.id,
          canManage: true,
          permissions: owner.permissionCodes,
        ),
      );
      expect(find.byKey(const ValueKey('page-title-prices')), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
      expect(
        find.byKey(const ValueKey('prices-duration-tabs')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('prices-sort-tabs')), findsNothing);
      expect(find.byKey(const ValueKey('prices-page-size-tabs')), findsNothing);
      expect(find.byKey(const ValueKey('prices-card-grid')), findsOneWidget);
      expect(_catalogCardCount(tester, 'prices-card-grid'), 12);
      expect(find.text('عدد الصفوف'), findsNothing);
      expect(find.text('ترتيب حسب'), findsNothing);
      expect(find.byType(DropdownButtonFormField<dynamic>), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'نصف شهر'));
      await tester.pumpAndSettle();
      expect(_catalogCardCount(tester, 'prices-card-grid'), 2);
      await tester.tap(find.widgetWithText(ChoiceChip, 'كل المدد'));
      await tester.pumpAndSettle();

      final statusChips = find.descendant(
        of: find.byKey(const ValueKey('prices-filter-tabs')),
        matching: find.byType(ChoiceChip),
      );
      await tester.tap(statusChips.at(3));
      await tester.pumpAndSettle();
      expect(_catalogCardCount(tester, 'prices-card-grid'), 1);
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('إضافة سعر لهذه الباقة والمدة'), findsOneWidget);
      expect(find.byTooltip('تحديث الأسعار'), findsOneWidget);
      await tester.tap(statusChips.at(4));
      await tester.pumpAndSettle();
      expect(_catalogCardCount(tester, 'prices-card-grid'), 1);
      expect(find.byTooltip('عرض تفاصيل السعر'), findsOneWidget);

      await pumpPage(
        MembershipTypesManagementScreen(
          actorId: owner.id,
          canManage: true,
          permissions: owner.permissionCodes,
        ),
        brightness: Brightness.dark,
      );
      expect(
        find.byKey(const ValueKey('membership-types-sort-tabs')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('membership-types-status-tabs')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('membership-types-page-size-tabs')),
        findsNothing,
      );
      expect(find.byType(DropdownButtonFormField<dynamic>), findsNothing);
      expect(
        find.byKey(const ValueKey('membership-types-card-grid')),
        findsOneWidget,
      );
      expect(_catalogCardCount(tester, 'membership-types-card-grid'), 6);
      expect(find.byTooltip('عرض تفاصيل نوع العضوية'), findsNWidgets(6));
      expect(find.byTooltip('تعديل نوع العضوية'), findsNWidgets(6));
      expect(find.byTooltip('تحديث أنواع العضويات'), findsOneWidget);
      expect(find.text('المدة المعتمدة'), findsWidgets);

      await tester.enterText(
        find.byKey(const ValueKey('membership-types-search')),
        'monthly',
      );
      await tester.pumpAndSettle();
      expect(_catalogCardCount(tester, 'membership-types-card-grid'), 1);
      await tester.enterText(
        find.byKey(const ValueKey('membership-types-search')),
        '',
      );
      await tester.pumpAndSettle();
      for (final size in [
        const Size(1366, 768),
        const Size(1024, 768),
        const Size(600, 700),
        const Size(520, 700),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Membership types at $size',
        );
        expect(
          find.byKey(const ValueKey('membership-types-search')),
          findsOneWidget,
        );
      }
    },
  );

  testWidgets('package cards use icon-only actions and honor permissions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'catalog.links.owner',
          displayName: 'Catalog Owner',
          password: 'catalog-links-password',
        );
    final package = (await GymRepository(database).listPackages()).first;

    Future<void> pumpPackages({required bool canManage}) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWith((ref) => database)],
          child: MaterialApp(
            theme: buildTopGymTheme(Brightness.light),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: PackagesManagementScreen(
                  actorId: owner.id,
                  canManage: canManage,
                  permissions: canManage
                      ? owner.permissionCodes
                      : const {'route.packages.view'},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpPackages(canManage: true);
    final card = find.byKey(ValueKey('catalog-card-package-${package.id}'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.byType(PopupMenuButton)),
      findsNothing,
    );
    expect(
      find.descendant(of: card, matching: find.byType(IconButton)),
      findsNWidgets(4),
    );
    final actionLabels = [
      'عرض تفاصيل الباقة',
      'تعديل الباقة',
      'إيقاف الباقة',
      'حذف أو أرشفة الباقة',
    ];
    for (final label in actionLabels) {
      expect(
        find.descendant(of: card, matching: find.byTooltip(label)),
        findsOneWidget,
      );
    }
    await tester.tap(
      find.descendant(of: card, matching: find.byTooltip('عرض تفاصيل الباقة')),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(package.nameAr),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('إغلاق'));
    await tester.pumpAndSettle();

    await pumpPackages(canManage: false);
    final readOnlyCard = find.byKey(
      ValueKey('catalog-card-package-${package.id}'),
    );
    expect(
      find.descendant(
        of: readOnlyCard,
        matching: find.byTooltip('عرض تفاصيل الباقة'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: readOnlyCard,
        matching: find.byTooltip('تعديل الباقة'),
      ),
      findsNothing,
    );
    expect(find.text('عرض فقط'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('price card icon actions are connected to existing workflows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'price.actions.owner',
          displayName: 'Price Actions Owner',
          password: 'price-actions-password',
        );
    final repository = GymRepository(database);
    final entry = (await repository.listPackagePrices()).first;
    final card = find.byKey(ValueKey('catalog-card-price-${entry.price.id}'));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) => database)],
        child: MaterialApp(
          theme: buildTopGymTheme(Brightness.light),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: PricingManagementScreen(
                actorId: owner.id,
                canManage: true,
                permissions: owner.permissionCodes,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);
    for (final field in [
      'package',
      'packageCode',
      'status',
      'membershipType',
      'duration',
      'amount',
    ]) {
      _expectCatalogTargetHelp(
        'catalog.price.record.$field:${entry.price.id}',
        AppRouteId.prices,
      );
    }
    GuideTargetRegistry.instance.setExplainMode(true);
    await tester.pump();
    await tester.tap(
      find.byKey(
        ValueKey('guide-target-catalog.price.record.amount:${entry.price.id}'),
      ),
    );
    await tester.pump();
    expect(
      GuideTargetRegistry.instance.takePendingExplanation()?.id,
      'catalog.price.record.amount:${entry.price.id}',
    );
    expect(find.byType(AlertDialog), findsNothing);
    GuideTargetRegistry.instance.setExplainMode(false);
    await tester.pump();
    for (final tooltip in [
      'عرض تفاصيل السعر',
      'تعديل السعر',
      'إيقاف السعر',
      'حذف أو أرشفة السعر',
    ]) {
      expect(
        find.descendant(of: card, matching: find.byTooltip(tooltip)),
        findsOneWidget,
      );
    }
    expect(
      find.descendant(of: card, matching: find.byType(IconButton)),
      findsNWidgets(4),
    );

    await tester.tap(find.byTooltip('عرض تفاصيل السعر').first);
    await tester.pumpAndSettle();
    expect(find.text(entry.plan.nameAr), findsWidgets);
    await tester.tap(find.text('إغلاق').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('تعديل السعر').first);
    await tester.pumpAndSettle();
    expect(find.text('تعديل السعر'), findsWidgets);
    await tester.tap(find.text('إلغاء').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('إيقاف السعر').first);
    await tester.pumpAndSettle();
    final afterToggle = await repository.listPackagePrices();
    expect(
      afterToggle
          .singleWhere((row) => row.price.id == entry.price.id)
          .price
          .isActive,
      isFalse,
    );
    expect(find.byTooltip('تفعيل السعر'), findsWidgets);

    await tester.tap(find.byTooltip('حذف أو أرشفة السعر').first);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('حذف أو أرشفة'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'membership type cards retain read-only visibility for unauthorized staff',
    (tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await database.seedApprovedPlans();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWith((ref) => database)],
          child: MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: const Scaffold(
                body: MembershipTypesManagementScreen(
                  actorId: 'read-only-staff',
                  canManage: false,
                  permissions: {'route.membershipTypes.view'},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_catalogCardCount(tester, 'membership-types-card-grid'), 6);
      final type = (await GymRepository(database).listMembershipTypes()).first;
      for (final field in ['name', 'code', 'status', 'duration', 'dateRule']) {
        _expectCatalogTargetHelp(
          'catalog.membershipType.record.$field:${type.id}',
          AppRouteId.membershipTypes,
        );
      }
      expect(find.byTooltip('عرض تفاصيل نوع العضوية'), findsNWidgets(6));
      expect(find.byTooltip('تعديل نوع العضوية'), findsNothing);
      expect(find.byTooltip('إيقاف نوع العضوية'), findsNothing);
      expect(find.byTooltip('حذف أو أرشفة نوع العضوية'), findsNothing);
      expect(
        find.byKey(const ValueKey('membership-types-add-button')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'catalog explicit view-only permissions cannot expose or mutate write actions',
    (tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await database.seedApprovedPlans();
      final owner = await LocalAuthService(database, iterations: 1000)
          .createFirstOwner(
            username: 'catalog.explicit.read.only',
            displayName: 'Catalog Explicit Read Only',
            password: 'catalog-read-only-passphrase',
          );
      final repository = GymRepository(database);
      final package = (await repository.listPackages()).first;
      final type = (await repository.listMembershipTypes()).first;
      final price = (await repository.listPackagePrices()).first;

      Future<void> pumpCatalog(Widget screen) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWith((ref) => database)],
            child: MaterialApp(
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(body: screen),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pumpCatalog(
        PackagesManagementScreen(
          actorId: owner.id,
          canManage: true,
          permissions: const {'route.packages.view'},
        ),
      );
      final packageCard = find.byKey(
        ValueKey('catalog-card-package-${package.id}'),
      );
      expect(packageCard, findsOneWidget);
      expect(
        find.descendant(
          of: packageCard,
          matching: find.byTooltip('عرض تفاصيل الباقة'),
        ),
        findsOneWidget,
      );
      for (final label in [
        'تعديل الباقة',
        'إيقاف الباقة',
        'حذف أو أرشفة الباقة',
      ]) {
        expect(
          find.descendant(of: packageCard, matching: find.byTooltip(label)),
          findsNothing,
        );
      }
      expect(find.byKey(const ValueKey('packages-add-button')), findsNothing);

      await pumpCatalog(
        MembershipTypesManagementScreen(
          actorId: owner.id,
          canManage: true,
          permissions: const {'route.membershipTypes.view'},
        ),
      );
      final typeCard = find.byKey(ValueKey('catalog-card-type-${type.id}'));
      expect(typeCard, findsOneWidget);
      expect(find.byTooltip('عرض تفاصيل نوع العضوية'), findsWidgets);
      expect(find.byTooltip('تعديل نوع العضوية'), findsNothing);
      expect(find.byTooltip('إيقاف نوع العضوية'), findsNothing);
      expect(find.byTooltip('حذف أو أرشفة نوع العضوية'), findsNothing);
      expect(
        find.byKey(const ValueKey('membership-types-add-button')),
        findsNothing,
      );

      await pumpCatalog(
        PackagesManagementScreen(
          actorId: owner.id,
          canManage: true,
          section: CatalogSection.prices,
          permissions: const {'route.prices.view'},
        ),
      );
      final priceCard = find.byKey(
        ValueKey('catalog-card-price-${price.price.id}'),
      );
      expect(priceCard, findsOneWidget);
      expect(
        find.descendant(
          of: priceCard,
          matching: find.byTooltip('عرض تفاصيل السعر'),
        ),
        findsOneWidget,
      );
      for (final label in [
        'تعديل السعر',
        'إيقاف السعر',
        'حذف أو أرشفة السعر',
      ]) {
        expect(
          find.descendant(of: priceCard, matching: find.byTooltip(label)),
          findsNothing,
        );
      }
      expect(find.byKey(const ValueKey('prices-add-button')), findsNothing);

      expect(
        (await repository.listPackages())
            .singleWhere((row) => row.id == package.id)
            .isActive,
        package.isActive,
      );
      expect(
        (await repository.listMembershipTypes())
            .singleWhere((row) => row.id == type.id)
            .isActive,
        type.isActive,
      );
      expect(
        (await repository.listPackagePrices())
            .singleWhere((row) => row.price.id == price.price.id)
            .price
            .isActive,
        price.price.isActive,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
