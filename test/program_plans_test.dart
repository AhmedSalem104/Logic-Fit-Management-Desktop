import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/app/navigation/navigation_service.dart';
import 'package:top_gym_app/app/services/logic_fit_print_service.dart';
import 'package:top_gym_app/app/widgets/workspace_sidebar.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/features/programs/data/program_repository.dart';
import 'package:top_gym_app/features/programs/domain/nutrition_calculator.dart';
import 'package:top_gym_app/features/programs/domain/program_models.dart';
import 'package:top_gym_app/features/programs/domain/program_print_models.dart';
import 'package:top_gym_app/features/programs/presentation/nutrition_pdf_factory.dart';
import 'package:top_gym_app/features/programs/presentation/nutrition_meal_builder.dart';
import 'package:top_gym_app/features/programs/presentation/program_editor_dialog.dart';
import 'package:top_gym_app/features/programs/presentation/program_management_screen.dart';
import 'package:top_gym_app/features/programs/presentation/program_pdf_dialog.dart';
import 'package:top_gym_app/features/settings/domain/system_settings.dart';
import 'package:top_gym_app/features/users_access/data/users_access_repository.dart';
import 'package:top_gym_app/l10n/generated/app_localizations.dart';
import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('nutrition calculator', () {
    const male = NutritionInputs(
      sex: BiologicalSex.male,
      ageYears: 30,
      weightKg: 80,
      heightCm: 180,
      bodyFatPercent: 20,
    );

    test('compares all four equations using explicit requirements', () {
      final results = NutritionCalculator.compare(male);
      expect(results.map((e) => e.kcalPerDay).toList(), [
        1780,
        closeTo(1853.632, .001),
        closeTo(1752.4, .001),
        1908,
      ]);
      expect(
        NutritionCalculator.compare(
          const NutritionInputs(
            sex: BiologicalSex.male,
            ageYears: 30,
            weightKg: 80,
            heightCm: 180,
          ),
        ).map((e) => e.isAvailable).toList(),
        [true, true, false, false],
      );
    });

    test('calculates activity, targets, macro percentages and gram totals', () {
      expect(
        NutritionCalculator.tdee(1780, ActivityLevel.moderate),
        closeTo(2759, .01),
      );
      expect(
        NutritionCalculator.targetCalories(
          tdeeKcal: 2759,
          goal: NutritionGoal.fatLoss,
          adjustmentKcal: -350,
        ),
        2409,
      );
      final macro = NutritionCalculator.macrosFromPercentages(
        targetCaloriesKcal: 2000,
        proteinPercent: 30,
        carbsPercent: 40,
        fatPercent: 30,
      );
      expect(macro.proteinGrams, 150);
      expect(macro.carbsGrams, 200);
      expect(macro.calculatedCaloriesKcal, closeTo(2000, .01));
      expect(macro.percentagesSumToHundred, isTrue);
      final grams = NutritionCalculator.macrosFromGrams(
        targetCaloriesKcal: 2000,
        proteinGrams: 150,
        carbsGrams: 200,
        fatGrams: 66.6667,
      );
      expect(grams.caloriesMatch, isTrue);
      expect(grams.calorieDifferenceKcal, closeTo(0, .01));
    });

    test(
      'food grams scale only when catalog serving units are known grams',
      () {
        const food = FoodNutrition(
          name: 'Oats',
          servingSize: 100,
          servingUnit: 'g',
          calories: 380,
          proteinGrams: 13,
          carbsGrams: 68,
          fatGrams: 7,
        );
        expect(food.scale(50, unit: 'g').calories, 190);
        const unknownUnit = FoodNutrition(
          name: 'Rice cup',
          servingSize: 1,
          servingUnit: 'cup',
          calories: 200,
        );
        expect(unknownUnit.scale(100, unit: 'g').calories, isNull);
        expect(unknownUnit.scale(1, unit: 'serving').calories, 200);
      },
    );
  });

  group('nutrition meal builder snapshots and print profiles', () {
    test(
      'stable meal and food ids round trip with timing and alternatives',
      () {
        const source = NutritionMealPlan(
          id: 'meal-breakfast',
          name: 'Breakfast',
          time: '08:30',
          items: [
            NutritionFoodItemPlan(
              itemId: 'item-oats',
              foodId: 'food-oats',
              nameAr: 'شوفان',
              nameEn: 'Oats',
              quantity: 50,
              quantityUnit: 'g',
              servingSize: 100,
              servingUnit: 'g',
              caloriesPerServing: 380,
              proteinPerServing: 13,
              carbsPerServing: 68,
              fatPerServing: 7,
              alternatives: [
                NutritionFoodAlternative(
                  foodId: 'food-rice',
                  nameAr: 'أرز',
                  nameEn: 'Rice',
                  caloriesPerServing: 130,
                ),
              ],
            ),
          ],
        );
        final restored = NutritionMealPlan.fromJson(
          Map<String, dynamic>.from(
            jsonDecode(jsonEncode(source.toJson())) as Map,
          ),
        );
        expect(restored.id, 'meal-breakfast');
        expect(restored.time, '08:30');
        expect(restored.items.single.itemId, 'item-oats');
        expect(restored.items.single.alternatives.single.foodId, 'food-rice');
        expect(restored.items.single.nutrition.calories, 190);
      },
    );

    test('client and professional PDF sections use actual snapshot data', () {
      final draft = NutritionPlanDraft(
        personId: 'person-1',
        title: 'Plan',
        goal: NutritionGoal.maintenance,
        startDate: DateTime(2026, 11, 30),
        inputs: const NutritionInputs(
          sex: BiologicalSex.male,
          ageYears: 30,
          weightKg: 80,
          heightCm: 180,
        ),
        selectedMethod: BmrMethod.mifflinStJeor,
        activity: ActivityLevel.moderate,
        goalAdjustmentKcal: 0,
        macros: NutritionCalculator.macrosFromPercentages(
          targetCaloriesKcal: 2759,
          proteinPercent: 30,
          carbsPercent: 40,
          fatPercent: 30,
        ),
        macroMode: MacroInputMode.percentages,
        meals: const [
          NutritionMealPlan(
            id: 'meal-1',
            name: 'Breakfast',
            time: '08:00',
            items: [
              NutritionFoodItemPlan(
                itemId: 'food-1',
                nameAr: 'شوفان',
                nameEn: 'Oats',
                quantity: 50,
                quantityUnit: 'g',
                servingSize: 100,
                servingUnit: 'g',
                caloriesPerServing: 380,
                proteinPerServing: 13,
                carbsPerServing: 68,
                fatPerServing: 7,
              ),
            ],
          ),
        ],
      );
      final sections = buildNutritionPrintSections(
        draft: draft,
        isEnglish: true,
        translate: L10n.english.message,
      );
      final clientSections = sections
          .where((section) => !section.professionalOnly)
          .toList();
      final proSections = sections
          .where((section) => section.professionalOnly)
          .toList();
      expect(
        clientSections.map((section) => section.title),
        contains('Breakfast'),
      );
      expect(
        clientSections
            .singleWhere((section) => section.title == 'Breakfast')
            .foodRows
            .single
            .cells
            .first,
        contains('Oats'),
      );
      expect(
        proSections.single.title,
        L10n.english.message('programPdfCalculations'),
      );
      expect(
        proSections.single.details.any((detail) => detail.$2.contains('1,780')),
        isTrue,
      );

      final emptyDraft = draft.copyWith(meals: const [], status: 'draft');
      final emptySections = buildNutritionPrintSections(
        draft: emptyDraft,
        isEnglish: true,
        translate: L10n.english.message,
      );
      expect(
        emptySections.any(
          (section) =>
              section.description ==
              L10n.english.message('nutritionDraftNoMeals'),
        ),
        isTrue,
      );
      expect(
        emptySections.any(
          (section) =>
              section.description?.contains(
                'Add items from the food library',
              ) ==
              true,
        ),
        isFalse,
      );
    });
  });

  testWidgets('sidebar route and section labels follow the selected locale', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Widget host(Locale locale) => MaterialApp(
      key: ValueKey('sidebar-host-${locale.languageCode}'),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Row(
          children: [
            WorkspaceSidebar(
              collapsed: false,
              pinned: true,
              clubName: 'Logic Fit',
              sidebarColor: 0xFF10203E,
              primaryColor: 0xFFE59500,
              secondaryColor: 0xFF4F9CF9,
              activeSection: 'dashboard',
              onTogglePinned: () {},
              onSelect: (_) {},
              permissions: {
                for (final route in AppRouteRegistry.routes)
                  route.permissionCode,
              },
            ),
            const Expanded(child: SizedBox()),
          ],
        ),
      ),
    );

    const orderedKeys = [
      'workspace81c6aa',
      'dashboard2d36ae',
      'members8beec9',
      'attendanceCheckout9e99a9',
      'memberships004eb9',
      'packagesbb94fc',
      'pricesd3d452',
      'sessionsTitle',
      'expensesTitle',
      'membershipTypes07f04a',
      'overview90a91c',
      'reportsAnalytics610438',
      'branchesSectionsbbfe90',
      'settings90b6c8',
      'usersAndAccess',
      'trainingAndNutrition',
      'trainingExercises',
      'trainingMuscles',
      'trainingFoods',
      'workoutPlansTitle',
      'nutritionPlansTitle',
      'storeSectionTitle',
      'storeDashboard',
      'storeProducts',
      'storeSales',
      'storePurchases',
      'storeSuppliers',
      'storeInventory',
      'storeCustomers',
      'storeReturns',
      'storeReports',
    ];

    Future<void> expectLabels(Locale locale, L10n strings) async {
      await tester.pumpWidget(host(locale));
      await tester.pumpAndSettle();
      final scrollable = find
          .descendant(
            of: find.byKey(const PageStorageKey('workspace-sidebar-scroll')),
            matching: find.byType(Scrollable),
          )
          .first;
      for (final key in orderedKeys) {
        final label = strings.message(key);
        try {
          await tester.scrollUntilVisible(
            find.text(label),
            120,
            scrollable: scrollable,
          );
        } on Object {
          fail('Could not scroll to sidebar key $key for $locale: $label');
        }
        expect(find.text(label), findsOneWidget, reason: '$locale: $key');
      }
      expect(tester.takeException(), isNull);
    }

    await expectLabels(const Locale('ar'), L10n.arabic);
    await expectLabels(const Locale('en'), L10n.english);
  });

  group('local program persistence', () {
    late AppDatabase db;
    late LocalStaffSession owner;
    late ProgramRepository repository;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
        username: 'program.owner',
        displayName: 'Program Owner',
        password: 'program-test-passphrase',
      );
      repository = ProgramRepository(
        db,
        actorId: owner.id,
        branchId: BranchBootstrap.mainId,
      );
    });

    tearDown(() async => db.close());

    test(
      'program person creation and existing demographic edits require distinct permissions',
      () async {
        final member = await repository.createExternalPerson(
          kind: ProgramKind.nutrition,
          displayName: 'Existing Nutrition Client',
          gender: BiologicalSex.female,
        );
        final staff = await LocalAuthService(db, iterations: 10).provisionStaff(
          actor: owner,
          username: 'program.create-only',
          displayName: 'Nutrition Create Only',
          password: 'program-create-only-passphrase',
          role: StaffRole.manager,
        );
        final access = UsersAccessRepository(db);
        final viewPermission = AppPermissionCatalog.nutritionPlansView;
        const createPermission = ProgramRepository.nutritionCreate;
        const editPermission = ProgramRepository.nutritionEdit;
        await access.savePermissions(
          actorId: owner.id,
          targetUserId: staff.id,
          allowedCodes: {viewPermission, createPermission},
        );
        final staffRepository = ProgramRepository(
          db,
          actorId: staff.id,
          branchId: BranchBootstrap.mainId,
        );

        await expectLater(
          staffRepository.updatePersonDemographics(
            personId: member,
            kind: ProgramKind.nutrition,
            gender: BiologicalSex.male,
          ),
          throwsA(isA<StateError>()),
        );
        expect(
          (await staffRepository.getPerson(
            member,
            kind: ProgramKind.nutrition,
          )).gender,
          'female',
        );

        await access.savePermissions(
          actorId: owner.id,
          targetUserId: staff.id,
          allowedCodes: {viewPermission, editPermission},
        );
        await expectLater(
          staffRepository.createExternalPerson(
            kind: ProgramKind.nutrition,
            displayName: 'Unauthorized New Client',
          ),
          throwsA(isA<StateError>()),
        );
        await staffRepository.updatePersonDemographics(
          personId: member,
          kind: ProgramKind.nutrition,
          gender: BiologicalSex.male,
        );
        expect(
          (await staffRepository.getPerson(
            member,
            kind: ProgramKind.nutrition,
          )).gender,
          'male',
        );
      },
    );

    testWidgets(
      'meal editor preserves undo history and adapts to compact width',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1366, 768));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var meals = <NutritionMealPlan>[];
        var selectedIndex = 0;
        final now = DateTime.now().toUtc();
        await db
            .into(db.trainingFoods)
            .insert(
              TrainingFoodsCompanion.insert(
                id: 'food-oats-test',
                nameAr: 'Oats',
                nameEn: const Value('Oats'),
                servingSize: const Value(100),
                servingUnit: const Value('g'),
                calories: const Value(380),
                protein: const Value(13),
                carbs: const Value(68),
                fat: const Value(7),
                createdAt: now,
                updatedAt: now,
              ),
            );

        Widget host() => MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setParent) => NutritionMealBuilder(
                repository: repository,
                meals: meals,
                selectedMealIndex: selectedIndex,
                targetCalories: 2200,
                targetProtein: 140,
                targetCarbs: 240,
                targetFat: 70,
                canViewFoods: true,
                canViewTemplates: false,
                canSaveTemplates: false,
                isEnglish: true,
                translate: L10n.english.message,
                onSelectionChanged: (index) =>
                    setParent(() => selectedIndex = index),
                onChanged: (value, index) => setParent(() {
                  meals = value;
                  selectedIndex = index;
                }),
              ),
            ),
          ),
        );

        await tester.pumpWidget(host());
        await tester.pumpAndSettle();
        final libraryPanel = find.byKey(
          const ValueKey('nutrition-food-library'),
        );
        expect(libraryPanel, findsOneWidget);
        expect(
          find.byKey(const ValueKey('nutrition-meal-panel-divider')),
          findsOneWidget,
        );
        final defaultLibraryWidth = tester.getSize(libraryPanel).width;
        await tester.drag(
          find.byKey(const ValueKey('nutrition-library-panel-divider')),
          const Offset(36, 0),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getSize(libraryPanel).width,
          lessThan(defaultLibraryWidth),
        );
        final libraryDivider = find.byKey(
          const ValueKey('nutrition-library-panel-divider'),
        );
        final dividerCenter = tester.getCenter(libraryDivider);
        final firstTap = await tester.startGesture(dividerCenter);
        await firstTap.up();
        await tester.pump(const Duration(milliseconds: 40));
        final secondTap = await tester.startGesture(dividerCenter);
        await secondTap.up();
        await tester.pumpAndSettle();
        expect(
          tester.getSize(libraryPanel).width,
          greaterThan(defaultLibraryWidth - 36),
        );
        expect(
          tester.getSize(libraryPanel).width,
          closeTo(defaultLibraryWidth, 20),
        );
        await tester.tap(
          find.byKey(const ValueKey('nutrition-food-list-view')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('nutrition-food-library-list')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('nutrition-food-grid-view')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('nutrition-food-library-grid')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('nutrition-add-meal')));
        await tester.pumpAndSettle();
        expect(meals, hasLength(1));
        await tester.tap(find.byKey(const ValueKey('nutrition-undo')));
        await tester.pumpAndSettle();
        expect(meals, isEmpty);

        await tester.tap(find.byKey(const ValueKey('nutrition-add-meal')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('nutrition-library-food-food-oats-test')),
        );
        await tester.pumpAndSettle();
        expect(meals.single.items, hasLength(1));
        final originalItemId = meals.single.items.single.itemId;
        await tester.tap(find.byTooltip('Food actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Duplicate food item'));
        await tester.pumpAndSettle();
        expect(meals.single.items, hasLength(2));
        expect(
          meals.single.items[0].itemId,
          isNot(meals.single.items[1].itemId),
        );
        expect(meals.single.items[0].itemId, originalItemId);
        final frequentShelf = find.byKey(
          const ValueKey('nutrition-food-shelf-frequent'),
        );
        await tester.ensureVisible(frequentShelf);
        await tester.tap(frequentShelf);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('nutrition-library-food-food-oats-test')),
          findsOneWidget,
        );

        await tester.binding.setSurfaceSize(const Size(600, 768));
        await tester.pumpWidget(host());
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('nutrition-meal-view-mode')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'external person plans version atomically and stay out of gym flows',
      () async {
        final personId = await repository.createExternalPerson(
          kind: ProgramKind.workout,
          displayName: 'Independent Client',
          phone: null,
          gender: BiologicalSex.male,
          birthDate: DateTime(1996, 5, 12),
        );
        final now = DateTime.now().toUtc();
        await db
            .into(db.trainingExercises)
            .insert(
              TrainingExercisesCompanion.insert(
                id: 'exercise-test-squat',
                nameAr: 'Squat',
                nameEn: const Value('Squat'),
                createdAt: now,
                updatedAt: now,
              ),
            );
        final draft = WorkoutPlanDraft(
          personId: personId,
          title: 'Strength block',
          goalCode: 'strength',
          level: 'beginner',
          startDate: DateTime(2026, 11, 28),
          durationDays: 28,
          daysPerWeek: 1,
          days: [
            WorkoutDayPlan(
              weekday: 1,
              title: 'Day 1',
              exercises: [
                const WorkoutExercisePlan(
                  exerciseId: 'exercise-test-squat',
                  nameAr: 'Squat',
                  nameEn: 'Squat',
                  sets: 3,
                  reps: '8-10',
                  restSeconds: 90,
                ),
              ],
            ),
            const WorkoutDayPlan(weekday: 2, title: 'Rest', isRestDay: true),
          ],
        );
        final planId = await repository.saveWorkout(draft: draft);
        await repository.saveWorkout(
          planId: planId,
          draft: draft.copyWith(title: 'Strength block updated'),
        );
        final plan = await repository.loadWorkoutPlan(planId);
        expect(plan.plan.currentVersion, 2);
        expect(plan.draft.title, 'Strength block updated');
        expect(await repository.workoutHistory(planId), hasLength(2));
        final prior =
            await (db.select(db.workoutPlanVersions)..where(
                  (row) =>
                      row.planId.equals(planId) & row.versionNumber.equals(1),
                ))
                .getSingle();
        expect(
          WorkoutPlanDraft.fromJson(
            Map<String, dynamic>.from((jsonDecode(prior.snapshotJson) as Map)),
          ).title,
          'Strength block',
        );

        expect(await db.select(db.members).get(), isEmpty);
        expect(await db.select(db.subscriptions).get(), isEmpty);
        expect(await db.select(db.attendanceVisits).get(), isEmpty);
        expect(await db.select(db.syncOutbox).get(), isEmpty);
        expect(await db.select(db.auditLogs).get(), isNotEmpty);
      },
    );

    test(
      'nutrition plan stores selected equation, measurement and food snapshots',
      () async {
        final personId = await repository.createExternalPerson(
          kind: ProgramKind.nutrition,
          displayName: 'Nutrition Client',
          gender: BiologicalSex.male,
          birthDate: DateTime(1996, 5, 12),
        );
        await repository.addMeasurement(
          personId: personId,
          input: BodyMeasurementInput(
            measuredAt: DateTime(2026, 11, 28),
            weightKg: 80,
            heightCm: 180,
            bodyFatPercent: 20,
          ),
        );
        final now = DateTime.now().toUtc();
        await db
            .into(db.trainingFoods)
            .insert(
              TrainingFoodsCompanion.insert(
                id: 'food-test-oats',
                nameAr: 'Oats',
                nameEn: const Value('Oats'),
                servingSize: const Value(100),
                servingUnit: const Value('g'),
                calories: const Value(380),
                protein: const Value(13),
                carbs: const Value(68),
                fat: const Value(7),
                createdAt: now,
                updatedAt: now,
              ),
            );
        const inputs = NutritionInputs(
          sex: BiologicalSex.male,
          ageYears: 30,
          weightKg: 80,
          heightCm: 180,
          bodyFatPercent: 20,
        );
        final bmr = NutritionCalculator.compare(inputs).first.kcalPerDay!;
        final target = NutritionCalculator.tdee(bmr, ActivityLevel.moderate);
        final draft = NutritionPlanDraft(
          personId: personId,
          title: 'Maintenance day',
          goal: NutritionGoal.maintenance,
          startDate: DateTime(2026, 11, 28),
          inputs: inputs,
          selectedMethod: BmrMethod.mifflinStJeor,
          activity: ActivityLevel.moderate,
          goalAdjustmentKcal: 0,
          macros: NutritionCalculator.macrosFromPercentages(
            targetCaloriesKcal: target,
            proteinPercent: 30,
            carbsPercent: 40,
            fatPercent: 30,
          ),
          macroMode: MacroInputMode.percentages,
          meals: [
            const NutritionMealPlan(
              name: 'Breakfast',
              items: [
                NutritionFoodItemPlan(
                  foodId: 'food-test-oats',
                  nameAr: 'Oats',
                  nameEn: 'Oats',
                  quantity: 50,
                  quantityUnit: 'g',
                  servingSize: 100,
                  servingUnit: 'g',
                  caloriesPerServing: 380,
                  proteinPerServing: 13,
                  carbsPerServing: 68,
                  fatPerServing: 7,
                ),
              ],
            ),
          ],
        );
        final id = await repository.saveNutrition(draft: draft);
        final loaded = await repository.loadNutritionPlan(id);
        final restored = NutritionPlanDraft.fromJson(loaded.draftJson);
        expect(restored.selectedMethod, BmrMethod.mifflinStJeor);
        expect(restored.calculationSnapshot()['selectedBmrKcal'], 1780);
        expect(restored.meals.single.items.single.nutrition.calories, 190);
        expect(await repository.nutritionHistory(id), hasLength(1));
        expect(await db.select(db.members).get(), isEmpty);
        expect(await db.select(db.subscriptions).get(), isEmpty);
        expect(await db.select(db.attendanceVisits).get(), isEmpty);
      },
    );

    test(
      'staff without plan permissions cannot create program records',
      () async {
        final personId = await repository.createExternalPerson(
          kind: ProgramKind.workout,
          displayName: 'Permission Client',
        );
        final staff = await LocalAuthService(db, iterations: 10).provisionStaff(
          actor: owner,
          username: 'program.staff',
          displayName: 'Program Staff',
          password: 'program-staff-passphrase',
          role: StaffRole.staff,
        );
        final staffRepository = ProgramRepository(
          db,
          actorId: staff.id,
          branchId: BranchBootstrap.mainId,
        );
        final existingPlanId = await repository.saveWorkout(
          draft: WorkoutPlanDraft(
            personId: personId,
            title: 'Owner plan',
            goalCode: 'general_fitness',
            level: 'beginner',
            startDate: DateTime(2026, 11, 28),
            durationDays: 7,
            daysPerWeek: 1,
            days: const [WorkoutDayPlan(weekday: 1, title: 'Day 1')],
          ),
        );
        await expectLater(
          staffRepository.saveWorkout(
            draft: WorkoutPlanDraft(
              personId: personId,
              title: 'Denied',
              goalCode: 'general_fitness',
              level: 'beginner',
              startDate: DateTime(2026, 11, 28),
              durationDays: 7,
              daysPerWeek: 1,
              days: const [WorkoutDayPlan(weekday: 1, title: 'Day 1')],
            ),
          ),
          throwsA(isA<StateError>()),
        );
        await expectLater(
          staffRepository.deleteWorkoutPlanPermanently(existingPlanId),
          throwsA(isA<StateError>()),
        );
        expect(await db.select(db.workoutPlans).get(), hasLength(1));
      },
    );

    test(
      'plan hard-delete permissions are denied by default and owner-delegable',
      () async {
        final personId = await repository.createExternalPerson(
          kind: ProgramKind.workout,
          displayName: 'Delegated Delete Client',
        );
        final planId = await repository.saveWorkout(
          draft: WorkoutPlanDraft(
            personId: personId,
            title: 'Delegated delete plan',
            goalCode: 'general_fitness',
            level: 'beginner',
            startDate: DateTime(2026, 11, 28),
            durationDays: 7,
            daysPerWeek: 1,
            days: const [],
          ),
        );
        final manager = await LocalAuthService(db, iterations: 10)
            .provisionStaff(
              actor: owner,
              username: 'program.delete.manager',
              displayName: 'Program Delete Manager',
              password: 'program-delete-passphrase',
              role: StaffRole.manager,
            );
        final defaults = AppPermissionCatalog.defaultsForRole('manager');
        expect(defaults, isNot(contains(ProgramRepository.workoutDelete)));
        final managerRepository = ProgramRepository(
          db,
          actorId: manager.id,
          branchId: BranchBootstrap.mainId,
        );
        await expectLater(
          managerRepository.deleteWorkoutPlanPermanently(planId),
          throwsA(isA<StateError>()),
        );

        await UsersAccessRepository(db).savePermissions(
          actorId: owner.id,
          targetUserId: manager.id,
          allowedCodes: {...defaults, ProgramRepository.workoutDelete},
        );
        expect(
          await PermissionAuthorizationService(
            db,
          ).hasPermission(manager.id, ProgramRepository.workoutDelete),
          isTrue,
        );
        await managerRepository.deleteWorkoutPlanPermanently(planId);
        expect(
          await (db.select(
            db.workoutPlans,
          )..where((row) => row.id.equals(planId))).get(),
          isEmpty,
        );
      },
    );

    test(
      'permanent workout deletion cascades versions and keeps the person and audit',
      () async {
        final personId = await repository.createExternalPerson(
          kind: ProgramKind.workout,
          displayName: 'Workout Delete Client',
        );
        final now = DateTime.now().toUtc();
        await db
            .into(db.trainingExercises)
            .insert(
              TrainingExercisesCompanion.insert(
                id: 'exercise-hard-delete',
                nameAr: 'Squat',
                nameEn: const Value('Squat'),
                createdAt: now,
                updatedAt: now,
              ),
            );
        final draft = WorkoutPlanDraft(
          personId: personId,
          title: 'Delete this workout plan',
          goalCode: 'strength',
          level: 'beginner',
          startDate: DateTime(2026, 11, 28),
          durationDays: 14,
          daysPerWeek: 1,
          days: const [
            WorkoutDayPlan(
              weekday: 1,
              title: 'Strength day',
              exercises: [
                WorkoutExercisePlan(
                  exerciseId: 'exercise-hard-delete',
                  nameAr: 'Squat',
                  sets: 3,
                  reps: '8',
                ),
              ],
            ),
            WorkoutDayPlan(weekday: 2, title: 'Rest', isRestDay: true),
          ],
        );
        final planId = await repository.saveWorkout(draft: draft);
        await repository.saveWorkout(
          planId: planId,
          draft: draft.copyWith(title: 'Delete this workout plan v2'),
        );
        expect(await repository.workoutHistory(planId), hasLength(2));

        final outboxBefore = await db.select(db.syncOutbox).get();
        await repository.deleteWorkoutPlanPermanently(planId);

        expect(
          await (db.select(
            db.workoutPlans,
          )..where((row) => row.id.equals(planId))).get(),
          isEmpty,
        );
        expect(
          await (db.select(
            db.workoutPlanVersions,
          )..where((row) => row.planId.equals(planId))).get(),
          isEmpty,
        );
        expect(await db.select(db.workoutPlanDays).get(), isEmpty);
        expect(await db.select(db.workoutPlanExercises).get(), isEmpty);
        expect(
          await (db.select(
            db.programPeople,
          )..where((row) => row.id.equals(personId))).get(),
          hasLength(1),
        );
        final deletionAudit =
            await (db.select(db.auditLogs)..where(
                  (row) =>
                      row.entityType.equals('workout_plan') &
                      row.entityId.equals(planId) &
                      row.action.equals('workout_plan.delete'),
                ))
                .get();
        expect(deletionAudit, hasLength(1));
        expect(deletionAudit.single.priorStateJson, contains('versionCount'));
        expect(await db.select(db.syncOutbox).get(), outboxBefore);
        expect(
          (await db.customSelect('PRAGMA integrity_check').getSingle())
              .read<String>('integrity_check'),
          'ok',
        );
        expect(
          await db.customSelect('PRAGMA foreign_key_check').get(),
          isEmpty,
        );
      },
    );

    test(
      'permanent nutrition deletion cascades meals and food items without deleting the client',
      () async {
        final personId = await repository.createExternalPerson(
          kind: ProgramKind.nutrition,
          displayName: 'Nutrition Delete Client',
          gender: BiologicalSex.male,
          birthDate: DateTime(1996, 5, 12),
        );
        await repository.addMeasurement(
          personId: personId,
          input: BodyMeasurementInput(
            measuredAt: DateTime(2026, 11, 28),
            weightKg: 80,
            heightCm: 180,
            bodyFatPercent: 20,
          ),
        );
        final now = DateTime.now().toUtc();
        await db
            .into(db.trainingFoods)
            .insert(
              TrainingFoodsCompanion.insert(
                id: 'food-hard-delete',
                nameAr: 'Oats',
                nameEn: const Value('Oats'),
                servingSize: const Value(100),
                servingUnit: const Value('g'),
                calories: const Value(380),
                protein: const Value(13),
                carbs: const Value(68),
                fat: const Value(7),
                createdAt: now,
                updatedAt: now,
              ),
            );
        const inputs = NutritionInputs(
          sex: BiologicalSex.male,
          ageYears: 30,
          weightKg: 80,
          heightCm: 180,
          bodyFatPercent: 20,
        );
        final bmr = NutritionCalculator.compare(inputs).first.kcalPerDay!;
        final target = NutritionCalculator.tdee(bmr, ActivityLevel.moderate);
        final draft = NutritionPlanDraft(
          personId: personId,
          title: 'Delete this nutrition plan',
          goal: NutritionGoal.maintenance,
          startDate: DateTime(2026, 11, 28),
          inputs: inputs,
          selectedMethod: BmrMethod.mifflinStJeor,
          activity: ActivityLevel.moderate,
          goalAdjustmentKcal: 0,
          macros: NutritionCalculator.macrosFromPercentages(
            targetCaloriesKcal: target,
            proteinPercent: 30,
            carbsPercent: 40,
            fatPercent: 30,
          ),
          macroMode: MacroInputMode.percentages,
          meals: const [
            NutritionMealPlan(
              name: 'Breakfast',
              items: [
                NutritionFoodItemPlan(
                  foodId: 'food-hard-delete',
                  nameAr: 'Oats',
                  nameEn: 'Oats',
                  quantity: 50,
                  quantityUnit: 'g',
                  servingSize: 100,
                  servingUnit: 'g',
                  caloriesPerServing: 380,
                  proteinPerServing: 13,
                  carbsPerServing: 68,
                  fatPerServing: 7,
                ),
              ],
            ),
          ],
        );
        final planId = await repository.saveNutrition(draft: draft);
        await repository.saveNutrition(
          planId: planId,
          draft: draft.copyWith(title: 'Delete this nutrition plan v2'),
        );
        expect(await repository.nutritionHistory(planId), hasLength(2));

        await repository.deleteNutritionPlanPermanently(planId);

        expect(
          await (db.select(
            db.nutritionPlans,
          )..where((row) => row.id.equals(planId))).get(),
          isEmpty,
        );
        expect(
          await (db.select(
            db.nutritionPlanVersions,
          )..where((row) => row.planId.equals(planId))).get(),
          isEmpty,
        );
        expect(await db.select(db.nutritionPlanMeals).get(), isEmpty);
        expect(await db.select(db.nutritionPlanItems).get(), isEmpty);
        expect(
          await (db.select(
            db.programPeople,
          )..where((row) => row.id.equals(personId))).get(),
          hasLength(1),
        );
        expect(
          await (db.select(db.auditLogs)..where(
                (row) =>
                    row.entityType.equals('nutrition_plan') &
                    row.entityId.equals(planId) &
                    row.action.equals('nutrition_plan.delete'),
              ))
              .get(),
          hasLength(1),
        );
        expect(
          await db.customSelect('PRAGMA foreign_key_check').get(),
          isEmpty,
        );
      },
    );
  });

  test(
    'v17 file migration creates program tables without changing outbox',
    () async {
      final directory = await Directory.systemTemp.createTemp('logic-fit-v18-');
      final path = '${directory.path}${Platform.pathSeparator}migration.sqlite';
      var db = AppDatabase.forTesting(NativeDatabase(File(path)));
      final owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
        username: 'migration.owner',
        displayName: 'Migration Owner',
        password: 'migration-test-passphrase',
      );
      await db
          .into(db.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              operationId: 'outbox-pending-test',
              entityId: 'entity-test',
              operationType: 'member.profile.update',
              payloadJson: '{"test":true}',
              payloadHash: 'stable-test-hash',
              sequence: 1,
              createdAt: DateTime.utc(2026, 11, 28),
            ),
          );
      final auditBefore = await db.select(db.auditLogs).get();
      await db.close();

      final raw = sqlite.sqlite3.open(path);
      raw.execute('PRAGMA foreign_keys = OFF');
      for (final table in [
        'nutrition_plan_items',
        'nutrition_plan_meals',
        'nutrition_plan_versions',
        'nutrition_plans',
        'workout_plan_exercises',
        'workout_plan_days',
        'workout_plan_versions',
        'workout_plans',
        'program_measurements',
        'program_templates',
        'program_people',
      ]) {
        raw.execute('DROP TABLE IF EXISTS $table');
      }
      raw.execute('PRAGMA user_version = 17');
      raw.close();

      db = AppDatabase.forTesting(NativeDatabase(File(path)));
      expect(db.schemaVersion, 18);
      final outbox = await db.select(db.syncOutbox).get();
      expect(outbox, hasLength(1));
      expect(outbox.single.operationId, 'outbox-pending-test');
      expect(outbox.single.state, 'pending');
      expect((await db.select(db.auditLogs).get()).length, auditBefore.length);
      expect(
        (await db.select(db.localStaffAccounts).get()).single.id,
        owner.id,
      );
      expect(
        await db.customSelect('PRAGMA integrity_check').getSingle(),
        isNotNull,
      );
      final integrity = await db
          .customSelect('PRAGMA integrity_check')
          .getSingle();
      expect(integrity.read<String>('integrity_check'), 'ok');
      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
      expect(
        (await db
                .customSelect(
                  "SELECT COUNT(*) AS count FROM sqlite_master WHERE type='table' AND name IN ('program_people','program_measurements','workout_plans','nutrition_plans','program_templates')",
                )
                .getSingle())
            .read<int>('count'),
        5,
      );
      await db.close();
      await directory.delete(recursive: true);
    },
  );

  testWidgets('program editors fit compact and desktop window widths', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
      username: 'program.widget.owner',
      displayName: 'Program Widget Owner',
      password: 'program-widget-passphrase',
    );
    final repository = ProgramRepository(
      db,
      actorId: owner.id,
      branchId: BranchBootstrap.mainId,
    );
    final now = DateTime.now().toUtc();
    await db
        .into(db.trainingMuscles)
        .insert(
          TrainingMusclesCompanion.insert(
            id: 'muscle-test-chest',
            nameAr: 'الصدر',
            nameEn: const Value('Chest'),
            createdAt: now,
            updatedAt: now,
          ),
        );
    final people = <ProgramKind, ProgramPeopleData>{};
    for (final kind in ProgramKind.values) {
      final id = await repository.createExternalPerson(
        kind: kind,
        displayName: 'Independent Client ${kind.name}',
        gender: BiologicalSex.male,
        birthDate: DateTime(1996, 5, 12),
      );
      await repository.addMeasurement(
        personId: id,
        input: BodyMeasurementInput(
          measuredAt: DateTime(2026, 11, 28),
          weightKg: 80,
          heightCm: 180,
          bodyFatPercent: 20,
        ),
      );
      people[kind] = await repository.getPerson(id, kind: kind);
    }
    expect(
      await repository.listMeasurements(people[ProgramKind.nutrition]!.id),
      hasLength(1),
    );

    for (final size in [
      const Size(1366, 768),
      const Size(1024, 768),
      const Size(600, 768),
    ]) {
      await tester.binding.setSurfaceSize(size);
      for (final kind in ProgramKind.values) {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(size: size),
                child: ProgramEditorDialog(
                  key: ValueKey('program-editor-${kind.name}'),
                  repository: repository,
                  kind: kind,
                  permissions: owner.permissionCodes,
                  initialPerson: people[kind],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final initialException = tester.takeException();
        expect(initialException, isNull, reason: '${kind.name} at $size');
        final stepCount = kind == ProgramKind.workout ? '4' : '6';
        expect(
          find.text(
            L10n.english.message('programWorkflowStep', ['1', stepCount]),
          ),
          findsOneWidget,
        );
        if (size.width < 720) {
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('program-step-3')),
            120,
            scrollable: find
                .descendant(
                  of: find.byKey(
                    const ValueKey('program-workflow-steps-scroll'),
                  ),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
        }
        await tester.tap(find.byKey(const ValueKey('program-step-3')));
        await tester.pumpAndSettle();
        expect(
          find.text(L10n.english.message('programTitleRequired')),
          findsOneWidget,
          reason: 'The wizard cannot skip plan details at $size',
        );
        await tester.tap(find.text(L10n.english.message('programNextStep')));
        await tester.pumpAndSettle();
        expect(
          find.text(
            L10n.english.message('programWorkflowStep', ['2', stepCount]),
          ),
          findsOneWidget,
        );
        await tester.tap(find.text(L10n.english.message('programNextStep')));
        await tester.pumpAndSettle();
        expect(
          find.text(L10n.english.message('programTitleRequired')),
          findsOneWidget,
        );
        if (kind == ProgramKind.workout) {
          final strengthGoal = find.byKey(
            const ValueKey('workout-goal-strength'),
          );
          await tester.ensureVisible(strengthGoal);
          await tester.tap(strengthGoal);
          await tester.pumpAndSettle();
          expect(strengthGoal, findsOneWidget);
        }
        if (size.width < 720) {
          await tester.drag(
            find.byKey(
              ValueKey(
                kind == ProgramKind.workout
                    ? 'workout-plan-details-scroll'
                    : 'nutrition-plan-details-scroll',
              ),
            ),
            const Offset(0, -800),
          );
          await tester.pumpAndSettle();
        }
        await tester.enterText(find.byType(TextFormField).first, 'Plan QA');
        await tester.tap(find.text(L10n.english.message('programNextStep')));
        await tester.pumpAndSettle();
        expect(
          find.text(
            L10n.english.message('programWorkflowStep', ['3', stepCount]),
          ),
          findsOneWidget,
        );
        if (kind == ProgramKind.workout) {
          expect(
            find.byKey(const ValueKey('workout-schedule-empty')),
            findsOneWidget,
          );
          expect(
            find.byTooltip(L10n.english.message('programAddDay')),
            findsOneWidget,
          );
          await tester.ensureVisible(
            find.byKey(const ValueKey('workout-add-training-day')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('workout-add-training-day')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('workout-weekly-schedule-table')),
            findsOneWidget,
            reason: 'Adding the first training day at $size',
          );
          if (size.width >= 1024) {
            expect(
              find.byKey(const ValueKey('workout-schedule-layout-wide')),
              findsOneWidget,
              reason:
                  'The day editor and week index should sit side by side at $size',
            );
          }
          if (size.width >= 1240) {
            expect(
              find.byKey(const ValueKey('workout-schedule-resizer')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('workout-library-resizer')),
              findsOneWidget,
            );
            final schedulePanel = find.byKey(
              const ValueKey('workout-schedule-panel'),
            );
            final beforeResize = tester.getSize(schedulePanel).width;
            await tester.drag(
              find.byKey(const ValueKey('workout-schedule-resizer')),
              const Offset(24, 0),
            );
            await tester.pumpAndSettle();
            expect(
              tester.getSize(schedulePanel).width,
              isNot(beforeResize),
              reason: 'Workout day navigation is resizable at $size',
            );
          }
          expect(
            find.byKey(const ValueKey('workout-summary-training-days')),
            findsOneWidget,
            reason: 'The live workout summary should remain visible at $size',
          );
          expect(
            find.byKey(const ValueKey('workout-summary-exercises')),
            findsOneWidget,
          );
          expect(
            find.text('\u20661\u2069 / \u20667\u2069'),
            findsOneWidget,
            reason: 'The training-day count remains legible inside its ring',
          );
          expect(find.byType(FilterChip), findsNothing);
          if (size.width < 720) {
            expect(tester.takeException(), isNull, reason: '$kind at $size');
            continue;
          }
          final muscleButton = find.byKey(
            const ValueKey('day-target-muscles-button-0'),
          );
          await tester.ensureVisible(muscleButton);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('workout-selected-day-panel')),
            findsOneWidget,
          );
          await tester.tap(muscleButton);
          await tester.pumpAndSettle();
          expect(find.text('Chest'), findsOneWidget);
          await tester.enterText(
            find.byKey(const ValueKey('muscle-selection-search')),
            'Chest',
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('muscle-option-muscle-test-chest')),
          );
          await tester.tap(
            find.byKey(const ValueKey('muscle-selection-apply')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Chest'), findsOneWidget);
        } else {
          await tester.scrollUntilVisible(
            find.text(L10n.english.message('nutritionMifflin')),
            180,
            scrollable: find
                .descendant(
                  of: find.byKey(
                    const ValueKey('nutrition-measurements-scroll'),
                  ),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          expect(
            find.text(L10n.english.message('nutritionMifflin')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('nutrition-equation-mifflinStJeor')),
            findsOneWidget,
          );
          final equationCard = find.byKey(
            const ValueKey('nutrition-equation-mifflinStJeor'),
          );
          await tester.ensureVisible(equationCard);
          await tester.pumpAndSettle();
          final equationName = find.text(
            L10n.english.message('nutritionMifflin'),
          );
          await tester.ensureVisible(equationName);
          await tester.tap(equationName);
          await tester.pumpAndSettle();
          expect(
            find.byIcon(Icons.radio_button_checked_rounded),
            findsOneWidget,
          );
          final equationDetails = find.byKey(
            const ValueKey('nutrition-equation-details-mifflinStJeor'),
          );
          await tester.scrollUntilVisible(
            equationDetails,
            140,
            scrollable: find
                .descendant(
                  of: find.byKey(
                    const ValueKey('nutrition-measurements-scroll'),
                  ),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.tap(equationDetails);
          await tester.pumpAndSettle();
          expect(find.textContaining('Equation formula'), findsWidgets);
          expect(find.textContaining('10 \u00d7 80'), findsWidgets);
          expect(
            tester.takeException(),
            isNull,
            reason: 'nutrition equation details at $size',
          );
          if (size.width < 720) {
            expect(find.textContaining('kcal/day'), findsAtLeastNWidgets(2));
            expect(tester.takeException(), isNull, reason: '$kind at $size');
            continue;
          }
          await tester.tap(find.text(L10n.english.message('programNextStep')));
          await tester.pumpAndSettle();
          expect(
            find.text(
              L10n.english.message('programWorkflowStep', ['4', stepCount]),
            ),
            findsOneWidget,
          );
          expect(
            find.text(L10n.english.message('nutritionTdee')),
            findsWidgets,
          );
          expect(
            find.byKey(const ValueKey('nutrition-target-summary')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('nutrition-macro-energy-summary')),
            findsOneWidget,
          );
          final tdeeException = tester.takeException();
          expect(tdeeException, isNull, reason: 'nutrition targets at $size');
          final gramsMode = find.byKey(
            const ValueKey('nutrition-macro-mode-grams'),
          );
          await tester.scrollUntilVisible(
            gramsMode,
            140,
            scrollable: find
                .descendant(
                  of: find.byKey(const ValueKey('nutrition-targets-scroll')),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();
          expect(gramsMode, findsOneWidget);
          await tester.tap(gramsMode);
          await tester.pumpAndSettle();
          await tester.tap(find.text(L10n.english.message('programNextStep')));
          await tester.pumpAndSettle();
          expect(
            find.text(
              L10n.english.message('programWorkflowStep', ['5', stepCount]),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('nutrition-add-meal')),
            findsOneWidget,
          );
          expect(
            find.text(L10n.english.message('nutritionDayTotals')),
            findsOneWidget,
          );
          final caloriesProgress = find.byKey(
            const ValueKey('nutrition-progress-calories'),
          );
          expect(caloriesProgress, findsOneWidget);
          expect(
            find.byKey(const ValueKey('nutrition-live-summary')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('nutrition-progress-protein')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('nutrition-add-meal')),
            findsOneWidget,
          );
          expect(
            find.text(L10n.english.message('nutritionMealAdd')),
            findsWidgets,
            reason: 'Add Meal remains a visible labeled action',
          );
          final addMealButton = find.byKey(
            const ValueKey('nutrition-add-meal'),
          );
          await tester.tap(addMealButton);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('nutrition-meal-index-panel')),
            findsOneWidget,
            reason: 'The meal navigation remains available after selection.',
          );
          expect(
            find.byTooltip(L10n.english.message('nutritionMealActions')),
            findsWidgets,
          );
          if (size.width >= 1024) {
            expect(
              find.byKey(const ValueKey('nutrition-meals-layout-wide')),
              findsOneWidget,
              reason:
                  'Meal index and meal editor should sit side by side at $size',
            );
          }
          await tester.tap(addMealButton);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('nutrition-meal-name-1')),
            findsOneWidget,
            reason: 'Adding a meal selects its independent editor',
          );
          expect(
            find.byKey(const ValueKey('nutrition-meal-index-panel')),
            findsOneWidget,
          );
        }
        final interactionException = tester.takeException();
        expect(interactionException, isNull, reason: '${kind.name} at $size');
      }
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('program guides attach coachmarks to editor stages', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
      username: 'program.guide.owner',
      displayName: 'Program Guide Owner',
      password: 'program-guide-passphrase',
    );
    final session = AssistantWorkflowRuntime.session;
    addTearDown(session.cancel);
    for (final kind in ProgramKind.values) {
      final prefix = kind == ProgramKind.workout ? 'workout' : 'nutrition';
      final workflowId = '$prefix.plan.create';
      session.start(
        GuidedWorkflowRegistry.workflows.firstWhere(
          (item) => item.id == workflowId,
        ),
      );
      session.completeEvent('$workflowId.opened');
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 1000,
              height: 740,
              child: ProgramEditorDialog(
                key: ValueKey('guided-program-editor-${kind.name}'),
                repository: ProgramRepository(
                  db,
                  actorId: owner.id,
                  branchId: BranchBootstrap.mainId,
                ),
                kind: kind,
                permissions: owner.permissionCodes,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final targetId = 'program.$prefix.stage.0';
      final route = kind == ProgramKind.workout
          ? AppRouteId.workoutPlans
          : AppRouteId.nutritionPlans;
      expect(session.step?.targetId, targetId);
      expect(find.text('Choose the beneficiary'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('guided-coachmark-card')),
        findsOneWidget,
      );
      expect(
        GuideTargetRegistry.instance.find(targetId, route)?.key.currentContext,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
      session.cancel();
      await tester.pumpAndSettle();
    }
  });

  testWidgets(
    'program guides retain drafts after failure and complete draft or activation saves',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
        username: 'program.guide.complete',
        displayName: 'Program Guide Owner',
        password: 'program-guide-passphrase',
      );
      final repository = ProgramRepository(
        db,
        actorId: owner.id,
        branchId: BranchBootstrap.mainId,
      );
      final people = <ProgramKind, ProgramPeopleData>{};
      for (final kind in ProgramKind.values) {
        final personId = await repository.createExternalPerson(
          kind: kind,
          displayName: 'Guide Beneficiary ${kind.name}',
          gender: BiologicalSex.male,
          birthDate: DateTime(1996, 5, 12),
        );
        await repository.addMeasurement(
          personId: personId,
          input: BodyMeasurementInput(
            measuredAt: DateTime(2026, 12, 1),
            weightKg: 80,
            heightCm: 180,
            bodyFatPercent: 20,
          ),
        );
        people[kind] = await repository.getPerson(personId, kind: kind);
      }
      final catalogTime = DateTime.now().toUtc();
      for (final food in [
        ('guide-food-oats', 'Guided Oats'),
        ('guide-food-banana', 'Guided Banana'),
      ]) {
        await db
            .into(db.trainingFoods)
            .insert(
              TrainingFoodsCompanion.insert(
                id: food.$1,
                nameAr: food.$2,
                nameEn: Value(food.$2),
                servingSize: const Value(100),
                servingUnit: const Value('g'),
                calories: const Value(100),
                protein: const Value(10),
                carbs: const Value(10),
                fat: const Value(2),
                createdAt: catalogTime,
                updatedAt: catalogTime,
              ),
            );
      }
      for (final exercise in [
        ('guide-exercise-squat', 'Guided Squat'),
        ('guide-exercise-row', 'Guided Row'),
      ]) {
        await db
            .into(db.trainingExercises)
            .insert(
              TrainingExercisesCompanion.insert(
                id: exercise.$1,
                nameAr: exercise.$2,
                nameEn: Value(exercise.$2),
                createdAt: catalogTime,
                updatedAt: catalogTime,
              ),
            );
      }

      final session = AssistantWorkflowRuntime.session;
      addTearDown(session.cancel);
      for (final kind in ProgramKind.values) {
        final prefix = kind == ProgramKind.workout ? 'workout' : 'nutrition';
        final workflowId = '$prefix.plan.create';
        final title = 'Guided ${kind.name} draft';
        session.start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (item) => item.id == workflowId,
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: GuideTarget(
                    id: 'program.$prefix.create',
                    route: kind == ProgramKind.workout
                        ? AppRouteId.workoutPlans
                        : AppRouteId.nutritionPlans,
                    child: FilledButton(
                      key: ValueKey('open-guided-editor-${kind.name}'),
                      onPressed: () async {
                        final closed = showDialog<void>(
                          context: context,
                          builder: (_) => ProgramEditorDialog(
                            key: ValueKey('complete-guide-editor-${kind.name}'),
                            repository: repository,
                            kind: kind,
                            permissions: owner.permissionCodes,
                            initialPerson: people[kind],
                          ),
                        );
                        session.completeEvent('$workflowId.opened');
                        await closed;
                      },
                      child: const Text('Open editor'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(ValueKey('open-guided-editor-${kind.name}')),
        );
        await tester.pumpAndSettle();
        expect(session.step?.targetId, 'program.$prefix.stage.0');
        await tester.tap(find.byKey(const ValueKey('guided-coachmark-next')));
        await tester.pumpAndSettle();
        expect(session.step?.targetId, 'program.$prefix.stage.1');
        await tester.enterText(find.byType(TextFormField).first, title);
        await tester.tap(find.byKey(const ValueKey('guided-coachmark-next')));
        await tester.pumpAndSettle();
        expect(session.step?.targetId, 'program.$prefix.stage.2');

        if (kind == ProgramKind.workout) {
          await tester.tap(
            find.byKey(const ValueKey('workout-add-training-day')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('workout-weekly-schedule-table')),
            findsOneWidget,
          );
        } else {
          await tester.tap(find.text(L10n.english.message('nutritionMifflin')));
          await tester.pumpAndSettle();
        }

        if (kind == ProgramKind.workout) {
          await tester.tap(find.byKey(const ValueKey('guided-coachmark-next')));
          await tester.pumpAndSettle();
          expect(session.step?.targetId, 'program.workout.exercise.add');
          await tester.enterText(
            find.byKey(const ValueKey('workout-exercise-search')),
            'Guided Squat',
          );
          await tester.pumpAndSettle();
          final squatAdd = find.byKey(
            const ValueKey('workout-add-exercise-guide-exercise-squat'),
          );
          final squatGuideTarget = find.byWidgetPredicate(
            (widget) =>
                widget is GuideTarget &&
                widget.id == 'program.workout.exercise.add',
          );
          expect(squatGuideTarget, findsOneWidget);
          expect(tester.widget<IconButton>(squatAdd).onPressed, isNotNull);
          expect(tester.getRect(squatGuideTarget), tester.getRect(squatAdd));
          await tester.ensureVisible(squatAdd);
          await tester.pumpAndSettle();
          expect(tester.getRect(squatGuideTarget), tester.getRect(squatAdd));
          await tester.tap(squatAdd);
          await tester.pumpAndSettle();
          expect(
            session.step?.targetId,
            'program.workout.exercise.prescription',
          );
          session.previous();
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey('workout-exercise-search')),
            'Guided Row',
          );
          await tester.pumpAndSettle();
          final rowAdd = find.byKey(
            const ValueKey('workout-add-exercise-guide-exercise-row'),
          );
          expect(tester.widget<IconButton>(rowAdd).onPressed, isNotNull);
          await tester.ensureVisible(rowAdd);
          await tester.pumpAndSettle();
          await tester.tap(rowAdd);
          await tester.pumpAndSettle();
          expect(
            session.step?.targetId,
            'program.workout.exercise.prescription',
          );
          final exerciseCard = find.byType(ExpansionTile).first;
          await tester.ensureVisible(exerciseCard);
          await tester.pumpAndSettle();
          await tester.tap(exerciseCard);
          await tester.pumpAndSettle();
          final setsField = find.byKey(const ValueKey('ex-0-0-sets'));
          await tester.ensureVisible(setsField);
          await tester.pumpAndSettle();
          await tester.enterText(setsField, '');
          await tester.pumpAndSettle();
          expect(
            session.step?.targetId,
            'program.workout.exercise.prescription',
            reason: 'an empty prescription must not complete the guide step',
          );
          await tester.enterText(setsField, '4');
          await tester.pumpAndSettle();
          expect(session.step?.targetId, 'program.workout.exercise.order');
          final exerciseList = find.byKey(
            const ValueKey('workout-exercise-order-list-0'),
          );
          final exerciseHandles = find.descendant(
            of: exerciseList,
            matching: find.byType(ReorderableDragStartListener),
          );
          expect(exerciseHandles, findsNWidgets(2));
          final orderTarget = find.byWidgetPredicate(
            (widget) =>
                widget is GuideTarget &&
                widget.id == 'program.workout.exercise.order',
          );
          expect(
            tester
                .getRect(orderTarget)
                .contains(tester.getCenter(exerciseHandles.first)),
            isTrue,
          );
          expect(
            tester
                .getRect(find.byKey(const ValueKey('guided-coachmark-card')))
                .overlaps(tester.getRect(exerciseHandles.first)),
            isFalse,
          );
          tester.widget<ReorderableListView>(exerciseList).onReorderItem!(0, 1);
          await tester.pumpAndSettle();
          expect(session.advanceEducationalStep(), isTrue);
          await tester.pumpAndSettle();
        } else {
          await tester.tap(find.byKey(const ValueKey('guided-coachmark-next')));
          await tester.pumpAndSettle();
          expect(session.step?.targetId, 'program.nutrition.stage.3');
          await tester.tap(find.byKey(const ValueKey('guided-coachmark-next')));
          await tester.pumpAndSettle();
          expect(session.step?.targetId, 'program.nutrition.meal.add');
          await tester.tap(find.byKey(const ValueKey('guided-coachmark-next')));
          await tester.pumpAndSettle();
          expect(session.step?.targetId, 'program.nutrition.meal.add');
          await tester.tap(find.byKey(const ValueKey('nutrition-add-meal')));
          await tester.pumpAndSettle();
          expect(session.step?.targetId, 'program.nutrition.food.add');
          session.previous();
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('nutrition-add-meal')));
          await tester.pumpAndSettle();
          expect(session.step?.targetId, 'program.nutrition.food.add');
          final oats = find.byKey(
            const ValueKey('nutrition-library-food-guide-food-oats'),
          );
          await tester.ensureVisible(oats);
          await tester.pumpAndSettle();
          await tester.tap(oats);
          await tester.pumpAndSettle();
          expect(session.step?.targetId, 'program.nutrition.food.quantity');
          session.previous();
          await tester.pumpAndSettle();
          final banana = find.byKey(
            const ValueKey('nutrition-library-food-guide-food-banana'),
          );
          await tester.ensureVisible(banana);
          await tester.pumpAndSettle();
          await tester.tap(banana);
          await tester.pumpAndSettle();
          final quantity = find.byKey(
            const ValueKey('nutrition-quantity-1-guide-food-banana-1'),
          );
          await tester.ensureVisible(quantity);
          await tester.pumpAndSettle();
          await tester.enterText(quantity, '2');
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pumpAndSettle();
          expect(session.step?.targetId, 'program.nutrition.food.order');
          final foodList = find.byType(ReorderableListView).last;
          final foodHandles = find.descendant(
            of: foodList,
            matching: find.byType(ReorderableDragStartListener),
          );
          expect(foodHandles, findsNWidgets(2));
          tester.widget<ReorderableListView>(foodList).onReorderItem!(0, 1);
          await tester.pumpAndSettle();
          expect(session.advanceEducationalStep(), isTrue);
          await tester.pumpAndSettle();
          expect(session.step?.targetId, 'program.nutrition.meal.order');
          final mealList = find.byKey(
            const ValueKey('nutrition-meal-order-list'),
          );
          final mealHandles = find.descendant(
            of: mealList,
            matching: find.byType(ReorderableDragStartListener),
          );
          expect(mealHandles, findsNWidgets(2));
          tester.widget<ReorderableListView>(mealList).onReorderItem!(0, 1);
          await tester.pumpAndSettle();
          expect(session.advanceEducationalStep(), isTrue);
          await tester.pumpAndSettle();
          expect(session.step?.targetId, 'program.nutrition.stage.5');
          expect(session.advanceEducationalStep(), isTrue);
          await tester.pumpAndSettle();
        }
        expect(session.step?.targetId, 'program.$prefix.save');
        expect(session.completed, isFalse);
        final operation = kind == ProgramKind.workout
            ? 'workout_plan.create'
            : 'nutrition_plan.create';
        final triggerName = 'reject_${prefix}_plan_audit';
        await db.customStatement('''
        CREATE TRIGGER $triggerName
        BEFORE INSERT ON audit_logs
        WHEN NEW.action = '$operation'
        BEGIN SELECT RAISE(ABORT, 'forced program save failure'); END
      ''');
        final saveStatus = kind == ProgramKind.nutrition ? 'active' : 'draft';
        final saveLabel = saveStatus == 'active'
            ? 'programSaveActive'
            : 'programSaveDraft';
        await tester.tap(find.text(L10n.english.message(saveLabel)));
        await tester.pumpAndSettle();
        expect(session.completed, isFalse);
        expect(session.step?.targetId, 'program.$prefix.save');
        expect(
          find.byKey(ValueKey('complete-guide-editor-${kind.name}')),
          findsOneWidget,
        );
        if (kind == ProgramKind.workout) {
          expect(await repository.listWorkoutPlans(query: title), isEmpty);
        } else {
          expect(await repository.listNutritionPlans(query: title), isEmpty);
        }
        await db.customStatement('DROP TRIGGER $triggerName');
        await tester.tap(find.text(L10n.english.message(saveLabel)));
        await tester.pumpAndSettle();
        expect(session.completed, isTrue);

        if (kind == ProgramKind.workout) {
          final saved = await repository.listWorkoutPlans(query: title);
          expect(saved, hasLength(1));
          expect(saved.single.status, 'draft');
          final plan = await repository.loadWorkoutPlan(saved.single.id);
          expect(plan.draft.days.first.exercises, hasLength(2));
          final squat = plan.draft.days.first.exercises.singleWhere(
            (item) => item.nameEn == 'Guided Squat',
          );
          expect(squat.sets, 4);
          expect(plan.draft.days.first.exercises.map((item) => item.nameEn), [
            'Guided Row',
            'Guided Squat',
          ]);
        } else {
          final saved = await repository.listNutritionPlans(query: title);
          expect(saved, hasLength(1));
          expect(saved.single.status, 'active');
          final savedPlan = await repository.loadNutritionPlan(saved.single.id);
          final draft = NutritionPlanDraft.fromJson(savedPlan.draftJson);
          expect(draft.meals, hasLength(2));
          expect(draft.meals.first.name, 'Snack');
          expect(draft.meals.last.name, 'Breakfast');
          expect(draft.meals.first.items, hasLength(2));
          expect(draft.meals.first.items.first.quantity, 2);
          expect(draft.meals.first.items.map((item) => item.nameEn), [
            'Guided Banana',
            'Guided Oats',
          ]);
        }
        session.cancel();
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'program edit guide selects an exact plan and completes after saved version',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await tester.binding.setSurfaceSize(const Size(1366, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
        username: 'program.edit.guide.owner',
        displayName: 'Program Edit Guide Owner',
        password: 'program-edit-guide-passphrase',
      );
      final repository = ProgramRepository(
        db,
        actorId: owner.id,
        branchId: BranchBootstrap.mainId,
      );
      final personId = await repository.createExternalPerson(
        kind: ProgramKind.workout,
        displayName: 'Edit Guide Beneficiary',
        gender: BiologicalSex.male,
        birthDate: DateTime(1996, 5, 12),
      );
      final planId = await repository.saveWorkout(
        draft: WorkoutPlanDraft(
          personId: personId,
          title: 'Existing Strength Plan',
          goalCode: 'strength',
          level: 'beginner',
          startDate: DateTime(2026, 11, 28),
          durationDays: 28,
          daysPerWeek: 3,
          days: const [],
        ),
      );
      final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
        (item) => item.id == 'workout.plan.edit',
      );
      final session = AssistantWorkflowRuntime.session..start(workflow);
      addTearDown(session.cancel);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ProgramManagementScreen(
                kind: ProgramKind.workout,
                actorId: owner.id,
                coachName: owner.displayName,
                branchId: BranchBootstrap.mainId,
                permissions: owner.permissionCodes,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        GuideTargetRegistry.instance
            .find('program.workout.plans.search', AppRouteId.workoutPlans)
            ?.key
            .currentContext,
        isNotNull,
      );

      final editAction = find.byTooltip(L10n.english.message('programEdit'));
      expect(editAction, findsOneWidget);
      await tester.ensureVisible(editAction);
      await tester.tap(editAction);
      await tester.pumpAndSettle();
      expect(session.step?.targetId, 'program.workout.stage.0');
      expect(find.byType(ProgramEditorDialog), findsOneWidget);

      for (var stage = 0; stage < 3; stage++) {
        expect(session.step?.targetId, 'program.workout.stage.$stage');
        expect(session.advanceEducationalStep(), isTrue);
        await tester.pumpAndSettle();
      }
      expect(session.step?.targetId, 'program.workout.save');
      expect(session.completed, isFalse);
      await tester.tap(find.text(L10n.english.message('programSaveDraft')));
      await tester.pumpAndSettle();
      expect(session.completed, isTrue);
      final saved = await repository.loadWorkoutPlan(planId);
      expect(saved.version.versionNumber, greaterThan(1));

      session.cancel();
      final nutritionPersonId = await repository.createExternalPerson(
        kind: ProgramKind.nutrition,
        displayName: 'Nutrition Edit Guide Beneficiary',
        gender: BiologicalSex.male,
        birthDate: DateTime(1996, 5, 12),
      );
      const nutritionInputs = NutritionInputs(
        sex: BiologicalSex.male,
        ageYears: 30,
        weightKg: 80,
        heightCm: 180,
      );
      final nutritionTarget = NutritionCalculator.tdee(
        1780,
        ActivityLevel.moderate,
      );
      final nutritionPlanId = await repository.saveNutrition(
        draft: NutritionPlanDraft(
          personId: nutritionPersonId,
          title: 'Existing Maintenance Plan',
          goal: NutritionGoal.maintenance,
          startDate: DateTime(2026, 11, 28),
          inputs: nutritionInputs,
          selectedMethod: BmrMethod.mifflinStJeor,
          activity: ActivityLevel.moderate,
          goalAdjustmentKcal: 0,
          macros: NutritionCalculator.macrosFromPercentages(
            targetCaloriesKcal: nutritionTarget,
            proteinPercent: 30,
            carbsPercent: 40,
            fatPercent: 30,
          ),
          macroMode: MacroInputMode.percentages,
          meals: const [],
        ),
      );
      final nutritionWorkflow = GuidedWorkflowRegistry.workflows.singleWhere(
        (item) => item.id == 'nutrition.plan.edit',
      );
      session.start(nutritionWorkflow);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ProgramManagementScreen(
                kind: ProgramKind.nutrition,
                actorId: owner.id,
                coachName: owner.displayName,
                branchId: BranchBootstrap.mainId,
                permissions: owner.permissionCodes,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        GuideTargetRegistry.instance
            .find('program.nutrition.plans.search', AppRouteId.nutritionPlans)
            ?.key
            .currentContext,
        isNotNull,
      );
      final nutritionEditAction = find.byTooltip(
        L10n.english.message('programEdit'),
      );
      expect(nutritionEditAction, findsOneWidget);
      await tester.ensureVisible(nutritionEditAction);
      await tester.tap(nutritionEditAction);
      await tester.pumpAndSettle();
      expect(session.step?.targetId, 'program.nutrition.stage.0');
      expect(find.byType(ProgramEditorDialog), findsOneWidget);
      for (var stage = 0; stage < 6; stage++) {
        expect(session.step?.targetId, 'program.nutrition.stage.$stage');
        expect(session.advanceEducationalStep(), isTrue);
        await tester.pumpAndSettle();
      }
      expect(session.step?.targetId, 'program.nutrition.save');
      expect(session.completed, isFalse);
      await tester.tap(find.text(L10n.english.message('programSaveDraft')));
      await tester.pumpAndSettle();
      expect(session.completed, isTrue);
      final savedNutrition = await repository.loadNutritionPlan(
        nutritionPlanId,
      );
      expect(savedNutrition.version.versionNumber, greaterThan(1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'workout and nutrition status and archive guides wait for real repository success',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await tester.binding.setSurfaceSize(const Size(1366, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
        username: 'program.manage.guide.owner',
        displayName: 'Program Manage Guide Owner',
        password: 'program-manage-guide-passphrase',
      );
      final repository = ProgramRepository(
        db,
        actorId: owner.id,
        branchId: BranchBootstrap.mainId,
      );
      final workoutPerson = await repository.createExternalPerson(
        kind: ProgramKind.workout,
        displayName: 'Managed Workout Beneficiary',
        gender: BiologicalSex.male,
        birthDate: DateTime(1996, 5, 12),
      );
      final workoutId = await repository.saveWorkout(
        draft: WorkoutPlanDraft(
          personId: workoutPerson,
          title: 'Managed Workout Plan',
          goalCode: 'strength',
          level: 'beginner',
          startDate: DateTime(2026, 11, 28),
          durationDays: 28,
          daysPerWeek: 3,
          days: const [],
        ),
      );
      final nutritionPerson = await repository.createExternalPerson(
        kind: ProgramKind.nutrition,
        displayName: 'Managed Nutrition Beneficiary',
        gender: BiologicalSex.male,
        birthDate: DateTime(1996, 5, 12),
      );
      const inputs = NutritionInputs(
        sex: BiologicalSex.male,
        ageYears: 30,
        weightKg: 80,
        heightCm: 180,
      );
      final targetCalories = NutritionCalculator.tdee(
        1780,
        ActivityLevel.moderate,
      );
      final nutritionId = await repository.saveNutrition(
        draft: NutritionPlanDraft(
          personId: nutritionPerson,
          title: 'Managed Nutrition Plan',
          goal: NutritionGoal.maintenance,
          startDate: DateTime(2026, 11, 28),
          inputs: inputs,
          selectedMethod: BmrMethod.mifflinStJeor,
          activity: ActivityLevel.moderate,
          goalAdjustmentKcal: 0,
          macros: NutritionCalculator.macrosFromPercentages(
            targetCaloriesKcal: targetCalories,
            proteinPercent: 30,
            carbsPercent: 40,
            fatPercent: 30,
          ),
          macroMode: MacroInputMode.percentages,
          meals: const [],
        ),
      );

      final session = AssistantWorkflowRuntime.session;
      addTearDown(session.cancel);
      for (final (kind, prefix, planId) in [
        (ProgramKind.workout, 'workout', workoutId),
        (ProgramKind.nutrition, 'nutrition', nutritionId),
      ]) {
        Future<void> mount() async {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [appDatabaseProvider.overrideWithValue(db)],
              child: MaterialApp(
                locale: const Locale('en'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: ProgramManagementScreen(
                    kind: kind,
                    actorId: owner.id,
                    coachName: owner.displayName,
                    branchId: BranchBootstrap.mainId,
                    permissions: owner.permissionCodes,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        final statusGuide = GuidedWorkflowRegistry.workflows.singleWhere(
          (item) => item.id == '$prefix.plan.status',
        );
        session.start(statusGuide);
        await mount();
        expect(
          GuideTargetRegistry.instance
              .find(
                'program.$prefix.management.list',
                kind == ProgramKind.workout
                    ? AppRouteId.workoutPlans
                    : AppRouteId.nutritionPlans,
              )
              ?.key
              .currentContext,
          isNotNull,
        );
        expect(session.advanceEducationalStep(), isTrue);
        final statusAction = find.byTooltip(
          L10n.english.message('programStatus'),
        );
        await tester.ensureVisible(statusAction);
        await tester.tap(statusAction);
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(L10n.english.message('programCompleted')).last,
        );
        await tester.pumpAndSettle();
        expect(session.completed, isTrue);
        if (kind == ProgramKind.workout) {
          expect(
            (await repository.loadWorkoutPlan(planId)).plan.status,
            'completed',
          );
        } else {
          expect(
            (await repository.loadNutritionPlan(planId)).plan.status,
            'completed',
          );
        }

        final archiveGuide = GuidedWorkflowRegistry.workflows.singleWhere(
          (item) => item.id == '$prefix.plan.archive',
        );
        session.start(archiveGuide);
        expect(session.advanceEducationalStep(), isTrue);
        expect(
          session.step?.requiredCompletionEvent,
          '$prefix.plan.archive.archived',
        );
        final archiveAction = find.byTooltip(
          L10n.english.message('programArchive'),
        );
        await tester.ensureVisible(archiveAction);
        await tester.tap(archiveAction);
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(
            FilledButton,
            L10n.english.message('programArchive'),
          ),
        );
        await tester.pumpAndSettle();
        if (kind == ProgramKind.workout) {
          expect(
            await repository.listWorkoutPlans(query: 'Managed Workout'),
            isEmpty,
          );
        } else {
          expect(
            await repository.listNutritionPlans(query: 'Managed Nutrition'),
            isEmpty,
          );
        }
        expect(session.completed, isTrue);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('program index uses a responsive table instead of plan cards', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.binding.setSurfaceSize(const Size(1920, 1080));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
      username: 'program.index.owner',
      displayName: 'Program Index Owner',
      password: 'program-index-test-passphrase',
    );
    final repository = ProgramRepository(
      db,
      actorId: owner.id,
      branchId: BranchBootstrap.mainId,
    );
    final personId = await repository.createExternalPerson(
      kind: ProgramKind.workout,
      displayName: 'Index Table Client',
      gender: BiologicalSex.male,
      birthDate: DateTime(1996, 5, 12),
    );
    final planId = await repository.saveWorkout(
      draft: WorkoutPlanDraft(
        personId: personId,
        title: 'Strength Block',
        goalCode: 'strength',
        level: 'beginner',
        startDate: DateTime(2026, 11, 28),
        durationDays: 28,
        daysPerWeek: 3,
        days: const [],
      ),
    );
    final nutritionPersonId = await repository.createExternalPerson(
      kind: ProgramKind.nutrition,
      displayName: 'Exact Nutrition Client',
      gender: BiologicalSex.female,
      birthDate: DateTime(1994, 7, 12),
    );
    final nutritionPlanId = await repository.saveNutrition(
      draft: NutritionPlanDraft(
        personId: nutritionPersonId,
        title: 'Exact Nutrition Search Plan',
        goal: NutritionGoal.maintenance,
        startDate: DateTime(2026, 11, 28),
        inputs: const NutritionInputs(
          sex: BiologicalSex.female,
          ageYears: 32,
          weightKg: 65,
          heightCm: 165,
        ),
        selectedMethod: BmrMethod.mifflinStJeor,
        activity: ActivityLevel.moderate,
        goalAdjustmentKcal: 0,
        macros: NutritionCalculator.macrosFromPercentages(
          targetCaloriesKcal: 1900,
          proteinPercent: 30,
          carbsPercent: 40,
          fatPercent: 30,
        ),
        macroMode: MacroInputMode.percentages,
        meals: const [],
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ProgramManagementScreen(
              kind: ProgramKind.workout,
              actorId: owner.id,
              coachName: owner.displayName,
              branchId: BranchBootstrap.mainId,
              permissions: owner.permissionCodes,
              assistantRecordSelection: AssistantRecordSelection(
                id: planId,
                entityType: 'workoutPlan',
                requestId: 1,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'workout exact selection');
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Strength Block'), findsWidgets);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('program-plan-table')), findsOneWidget);
    expect(find.text('Strength Block'), findsOneWidget);
    expect(find.text('Index Table Client'), findsOneWidget);
    expect(find.byKey(const ValueKey('program-plan-grid')), findsNothing);
    final deleteLabel = L10n.arabic.message('programHardDelete');
    final deleteAction = find.byTooltip(deleteLabel);
    expect(deleteAction, findsOneWidget);
    await tester.ensureVisible(deleteAction);
    await tester.pumpAndSettle();
    await tester.tap(deleteAction);
    await tester.pumpAndSettle();
    expect(
      find.text(L10n.arabic.message('programHardDeleteConfirm')),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, deleteLabel));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'workout delete');
    expect(find.text('Strength Block'), findsNothing);
    expect(
      find.text(L10n.arabic.message('programHardDeleteSuccess')),
      findsOneWidget,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ProgramManagementScreen(
              kind: ProgramKind.nutrition,
              actorId: owner.id,
              coachName: owner.displayName,
              branchId: BranchBootstrap.mainId,
              permissions: owner.permissionCodes,
              assistantRecordSelection: AssistantRecordSelection(
                id: nutritionPlanId,
                entityType: 'nutritionPlan',
                requestId: 2,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Exact Nutrition Search Plan'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  test('program PDF generation supports Arabic and English A4 layouts', () async {
    const service = LogicFitPrintService();
    final startImage = img.Image(width: 96, height: 64);
    img.fill(startImage, color: img.ColorRgb8(30, 105, 150));
    final endImage = img.Image(width: 96, height: 64);
    img.fill(endImage, color: img.ColorRgb8(225, 149, 0));
    final startBytes = Uint8List.fromList(img.encodePng(startImage));
    final endBytes = Uint8List.fromList(img.encodePng(endImage));
    for (final locale in ['ar', 'en']) {
      final language = locale == 'en' ? L10n.english : L10n.arabic;
      final bytes = await service.buildProgramPdf(
        settings: SystemSettings(locale: locale, clubName: 'Logic Fit'),
        title: language.message('workoutPlansTitle'),
        subject: locale == 'ar' ? 'متدرب تجريبي' : 'Test client',
        branchName: locale == 'ar' ? 'الفرع الرئيسي' : 'Main branch',
        coachName: locale == 'ar' ? 'المدرب' : 'Coach',
        version: 2,
        details: [
          (
            language.message('programGoal'),
            language.message('programGoalStrength'),
          ),
        ],
        sections: [
          ProgramPrintSection(
            title: language.message('programWeeklySchedule'),
            headers: [
              language.message('programDayName'),
              language.message('programExercises'),
              language.message('programPdfSetsReps'),
              language.message('programTargetWeight'),
              '${language.message('programRestSeconds')} / '
                  '${language.message('programDurationSeconds')}',
              language.message('programPdfTempoNotes'),
            ],
            rows: [
              for (var row = 0; row < 12; row++)
                [
                  locale == 'ar'
                      ? 'اليوم الأول\nإحماء 5 · كارديو 10'
                      : 'Day 1\nWarm-up 5 · Cardio 10',
                  locale == 'ar' ? 'تمرين ${row + 1}' : 'Exercise ${row + 1}',
                  '${row % 4 + 3} × 8-12',
                  '25 kg',
                  '60 / —',
                  '${language.message('programTempo')}: 2-1-2\n'
                      '${locale == 'ar' ? 'حافظ على وضعية الظهر' : 'Keep a neutral back'}',
                ],
            ],
            images: [
              for (var index = 0; index < 2; index++)
                ProgramPrintImagePair(
                  label: 'Movement ${index + 1}',
                  startBytes: startBytes,
                  endBytes: endBytes,
                ),
            ],
          ),
        ],
        landscape: true,
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, greaterThan(5000));
      final temp = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}logic-fit-program-$locale.pdf',
      );
      await temp.writeAsBytes(bytes, flush: true);
    }
  });

  test(
    'nutrition PDF uses a compact nutrition summary and meal table in AR/EN',
    () async {
      const service = LogicFitPrintService();
      final image = img.Image(width: 72, height: 72);
      img.fill(image, color: img.ColorRgb8(80, 160, 110));
      final imageBytes = Uint8List.fromList(img.encodePng(image));
      for (final locale in ['ar', 'en']) {
        final language = locale == 'en' ? L10n.english : L10n.arabic;
        final bytes = await service.buildProgramPdf(
          settings: SystemSettings(locale: locale, clubName: 'Logic Fit'),
          title: language.message('nutritionPlansTitle'),
          subject: 'QA profile',
          branchName: 'Main branch',
          coachName: 'Coach',
          version: 1,
          details: [
            (language.message('programPerson'), 'QA profile'),
            (
              language.message('programStatus'),
              language.message('programActive'),
            ),
          ],
          sections: [
            ProgramPrintSection(
              title: language.message('programPdfCalculations'),
              details: [
                (
                  language.message('nutritionMethod'),
                  language.message('nutritionMifflin'),
                ),
                (language.message('nutritionTdee'), '2,200 kcal/day'),
              ],
              headers: [
                language.message('programPdfMetric'),
                language.message('nutritionMacroTarget'),
                language.message('nutritionMacroActual'),
                language.message('nutritionRemaining'),
              ],
              rows: [
                [
                  language.message('nutritionTargetCalories'),
                  '1,950 kcal',
                  '1,870 kcal',
                  '80 kcal',
                ],
                [language.message('nutritionProtein'), '140 g', '132 g', '8 g'],
              ],
            ),
            ProgramPrintSection(
              title: language.message('nutritionMealPlan'),
              headers: [
                language.message('programPdfMealFood'),
                language.message('nutritionFoodQuantity'),
                language.message('programPdfCalories'),
                '${language.message('nutritionProtein')} / '
                    '${language.message('nutritionCarbs')}',
                language.message('nutritionFat'),
              ],
              foodNameColumn: 0,
              foodRows: [
                for (var food = 1; food <= 12; food++)
                  ProgramPrintFoodRow(
                    cells: [
                      '${language.message('nutritionMealName')}  •  Food $food',
                      '100 g',
                      '${food * 90} kcal',
                      '${food * 4} g / ${food * 12} g',
                      '${food * 2} g',
                    ],
                    imageBytes: food == 1 ? imageBytes : null,
                  ),
              ],
            ),
          ],
          landscape: false,
        );
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
        expect(bytes.length, greaterThan(5000));
        final temp = File(
          '${Directory.systemTemp.path}${Platform.pathSeparator}logic-fit-nutrition-$locale.pdf',
        );
        await temp.writeAsBytes(bytes, flush: true);
      }
    },
  );

  final migrationFixture =
      Platform.environment['LOGIC_FIT_PROGRAM_MIGRATION_FIXTURE'];
  if (migrationFixture != null && migrationFixture.isNotEmpty) {
    test(
      'forward migration preserves the verified Alpha database copy',
      () async {
        final baselinePath =
            Platform.environment['LOGIC_FIT_PROGRAM_MIGRATION_BASELINE'];
        if (baselinePath == null || baselinePath.isEmpty) {
          throw StateError('Migration baseline manifest is required.');
        }
        final baseline = Map<String, dynamic>.from(
          jsonDecode(await File(baselinePath).readAsString()) as Map,
        );
        final db = AppDatabase.forTesting(
          NativeDatabase(File(migrationFixture)),
        );
        try {
          expect(db.schemaVersion, 18);
          expect(
            (await db.customSelect('PRAGMA integrity_check').getSingle())
                .read<String>('integrity_check'),
            'ok',
          );
          expect(
            await db.customSelect('PRAGMA foreign_key_check').get(),
            isEmpty,
          );
          final tables = Map<String, dynamic>.from(baseline['counts'] as Map);
          for (final table in tables.keys) {
            final count = await db
                .customSelect('SELECT COUNT(*) AS count FROM $table')
                .getSingle();
            expect(count.read<int>('count'), tables[table], reason: table);
          }
          final paymentTotals = await db.customSelect('''
          SELECT COUNT(*) AS count,
                 COALESCE(SUM(CASE WHEN voided_at IS NULL THEN amount_minor ELSE 0 END), 0) AS valid_total
          FROM payments
        ''').getSingle();
          expect(paymentTotals.read<int>('count'), baseline['paymentsCount']);
          expect(
            paymentTotals.read<int>('valid_total'),
            baseline['validPaymentsMinor'],
          );
          final refunds = await db.customSelect('''
          SELECT COUNT(*) AS count, COALESCE(SUM(amount_minor), 0) AS total
          FROM refunds
        ''').getSingle();
          expect(refunds.read<int>('count'), baseline['refundsCount']);
          expect(refunds.read<int>('total'), baseline['refundsMinor']);
          final outbox = await db.customSelect('''
          SELECT operation_id, state, payload_hash, sequence
          FROM sync_outbox ORDER BY sequence, operation_id
        ''').get();
          final canonical = outbox
              .map(
                (row) => [
                  row.read<String>('operation_id'),
                  row.read<String>('state'),
                  row.read<String>('payload_hash'),
                  row.read<int>('sequence'),
                ].join('|'),
              )
              .join('\n');
          expect(outbox.length, baseline['outboxCount']);
          expect(
            outbox
                .where((row) => row.read<String>('state') == 'pending')
                .length,
            baseline['pendingOutboxCount'],
          );
          expect(
            sha256.convert(utf8.encode(canonical)).toString(),
            baseline['outboxSha256'],
          );
        } finally {
          await db.close();
        }
      },
    );
  }

  testWidgets(
    'nutrition and workout PDF guides expose preview and complete after export',
    (tester) async {
      final session = AssistantWorkflowRuntime.session;
      addTearDown(session.cancel);
      for (final prefix in ['workout', 'nutrition']) {
        final route = prefix == 'workout'
            ? AppRouteId.workoutPlans
            : AppRouteId.nutritionPlans;
        final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
          (item) => item.id == '$prefix.plan.pdf',
        );
        final printService = _RetryingPdfSaveService();
        session.start(workflow);
        expect(session.completeEvent('$prefix.plan.pdf.opened'), isTrue);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: TextButton(
                    onPressed: () => showProgramPdfDialog(
                      context,
                      settings: const SystemSettings(),
                      title: '$prefix plan',
                      subject: 'QA beneficiary',
                      personPhone: null,
                      branchName: 'Test branch',
                      coachName: 'Test coach',
                      version: 1,
                      startDate: DateTime(2026, 12, 1),
                      endDate: DateTime(2026, 12, 28),
                      details: const [],
                      sections: const [
                        ProgramPrintSection(
                          title: 'Plan summary',
                          headers: ['Field', 'Value'],
                          rows: [
                            ['Goal', 'QA'],
                          ],
                        ),
                      ],
                      workoutExportProfiles: prefix == 'workout',
                      nutritionExportProfiles: prefix == 'nutrition',
                      assistantWorkflowPrefix: prefix,
                      onPdfOperationSucceeded: () =>
                          session.completeEvent('$prefix.plan.pdf.exported'),
                      printService: printService,
                    ),
                    child: const Text('Open PDF preview'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open PDF preview'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
        expect(session.step?.targetId, 'program.$prefix.pdf.preview');
        expect(
          GuideTargetRegistry.instance
              .find('program.$prefix.pdf.preview', route)
              ?.key
              .currentContext,
          isNotNull,
        );
        expect(session.advanceEducationalStep(), isTrue);
        expect(session.step?.targetId, 'program.$prefix.pdf.actions');
        await tester.tap(find.text(L10n.english.message('programPdfSave')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
        expect(session.completed, isFalse);
        expect(printService.saveAttempts, 1);
        await tester.tap(find.text(L10n.english.message('programPdfSave')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
        expect(session.completed, isTrue);
        expect(printService.saveAttempts, 2);
        await tester.tap(find.byTooltip(L10n.english.message('programCancel')));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    },
  );
}

class _RetryingPdfSaveService extends LogicFitPrintService {
  int saveAttempts = 0;

  @override
  Future<String?> savePdf({
    required Uint8List bytes,
    required String suggestedName,
  }) async {
    saveAttempts++;
    if (saveAttempts == 1) throw StateError('Transient export failure.');
    return bytes.isNotEmpty ? 'qa-plan.pdf' : null;
  }
}
