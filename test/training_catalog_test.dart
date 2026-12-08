import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as image;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/app/services/training_image_storage.dart';
import 'package:top_gym_app/features/training_catalog/data/training_catalog_repository.dart';
import 'package:top_gym_app/features/training_catalog/data/training_media_repository.dart';
import 'package:top_gym_app/features/training_catalog/domain/training_catalog_models.dart';
import 'package:top_gym_app/features/training_catalog/presentation/training_catalog_screen.dart';
import 'package:top_gym_app/l10n/generated/app_localizations.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

/// Widget tests run in fake-async time, so filesystem Futures never complete
/// unless explicitly bridged through WidgetTester.runAsync. Keep this UI test
/// deterministic with an in-memory image store; file persistence is covered by
/// the repository/storage tests above.
class _MemoryTrainingImageStorage implements TrainingImageStorage {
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
  Future<Uint8List> read(String path) async {
    final bytes = _images[path];
    if (bytes == null) throw StateError('Test image does not exist: $path');
    return bytes;
  }

  @override
  Future<void> delete(String path) async {
    _images.remove(path);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late LocalStaffSession owner;
  late Directory imageTestRoot;
  late TrainingMediaRepository mediaRepository;
  var imageIndex = 0;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    owner = await LocalAuthService(db, iterations: 1000).createFirstOwner(
      username: 'training.owner',
      displayName: 'Training Owner',
      password: 'training-test-passphrase',
    );
    final temp = await Directory.systemTemp.createTemp('training-media-test-');
    imageTestRoot = Directory(
      '${temp.path}${Platform.pathSeparator}LogicFit${Platform.pathSeparator}training-library',
    );
    mediaRepository = TrainingMediaRepository(
      db,
      actorId: owner.id,
      storage: TrainingImageStorage.local(rootPath: imageTestRoot.path),
    );
  });

  tearDown(() async {
    await db.close();
    final temp = imageTestRoot.parent.parent;
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  Future<List<TrainingMediaSelection>> images(
    TrainingCatalogKind kind,
    List<String> roles, {
    TrainingMediaRepository? repository,
  }) async {
    final selections = <TrainingMediaSelection>[];
    final media = repository ?? mediaRepository;
    for (final role in roles) {
      final canvas = image.Image(width: 8, height: 8);
      image.fill(
        canvas,
        color: image.ColorRgb8(20 + imageIndex++ % 200, 100, 180),
      );
      final asset = await media.importImage(
        bytes: Uint8List.fromList(image.encodePng(canvas)),
        nameAr: 'صورة $role $imageIndex',
        kind: kind,
        permissionCode: TrainingMediaRepository.createPermission(kind),
      );
      selections.add(TrainingMediaSelection(mediaFileId: asset.id, role: role));
    }
    return selections;
  }

  test('muscle, exercise and food CRUD is audited and local-only', () async {
    final repository = TrainingCatalogRepository(db, actorId: owner.id);
    final muscleImages = await images(TrainingCatalogKind.muscles, ['map']);
    final exerciseImages = await images(TrainingCatalogKind.exercises, [
      'start',
      'end',
    ]);
    final foodImages = await images(TrainingCatalogKind.foods, ['cover']);
    final outboxBefore = await db.select(db.syncOutbox).get();
    final auditBefore = (await db.select(db.auditLogs).get()).length;

    final muscleId = await repository.createMuscle(
      TrainingMuscleInput(
        nameAr: 'عضلات الصدر',
        nameEn: 'Chest',
        bodyPart: 'Upper body',
        media: muscleImages,
      ),
    );
    final exerciseId = await repository.createExercise(
      TrainingExerciseInput(
        nameAr: 'ضغط الصدر',
        nameEn: 'Chest press',
        targetMuscleId: muscleId,
        media: exerciseImages,
        setsRange: '3–4',
        repsRange: '8–12',
      ),
    );
    final exerciseSearch = await repository.searchExercises('Chest press');
    expect(exerciseSearch.map((item) => item.id), contains(exerciseId));
    expect(
      (await repository.getExerciseForNavigation(exerciseId))?.id,
      exerciseId,
    );
    await repository.updateExercise(
      id: exerciseId,
      input: TrainingExerciseInput(
        nameAr: 'ضغط الصدر المعدل',
        nameEn: 'Modified chest press',
        targetMuscleId: muscleId,
        media: exerciseImages,
      ),
    );
    await repository.setExerciseActive(exerciseId, false);
    expect(
      await repository.listExercises(query: 'معدل', status: 'active'),
      isEmpty,
    );
    expect(
      await repository.listExercises(query: 'معدل', status: 'inactive'),
      hasLength(1),
    );

    // A referenced muscle is archived so its historical exercise link remains.
    expect(await repository.deleteMuscle(muscleId), isTrue);
    expect(
      (await db.select(db.trainingExercises).getSingle()).targetMuscleId,
      muscleId,
    );
    expect(await repository.listMuscles(status: 'archived'), hasLength(1));

    final foodId = await repository.createFood(
      TrainingFoodInput(
        nameAr: 'شوفان',
        nameEn: 'Oats',
        category: 'Grains',
        servingSize: 100,
        servingUnit: 'g',
        calories: 389,
        protein: 16.9,
        media: foodImages,
      ),
    );
    final foodSearch = await repository.searchFoods('Oats');
    expect(foodSearch.map((item) => item.id), contains(foodId));
    expect((await repository.getFoodForNavigation(foodId))?.id, foodId);
    await repository.updateFood(
      id: foodId,
      input: TrainingFoodInput(
        nameAr: 'شوفان كامل',
        nameEn: 'Whole oats',
        calories: 380,
        media: foodImages,
      ),
    );
    await repository.setFoodActive(foodId, false);
    expect(await repository.listFoods(status: 'inactive'), hasLength(1));
    await repository.deleteFood(foodId);

    expect(await db.select(db.trainingFoods).get(), isEmpty);
    expect(await db.select(db.trainingExercises).get(), hasLength(1));
    expect(await db.select(db.auditLogs).get(), hasLength(auditBefore + 9));
    expect(await db.select(db.syncOutbox).get(), outboxBefore);
  });

  test(
    'authorization and transaction rollback protect catalog mutations',
    () async {
      final denied = TrainingCatalogRepository(db, actorId: 'missing-user');
      await expectLater(
        denied.createFood(TrainingFoodInput(nameAr: 'Denied')),
        throwsA(isA<StateError>()),
      );
      expect(await db.select(db.trainingFoods).get(), isEmpty);

      final foodImages = await images(TrainingCatalogKind.foods, ['cover']);
      final repository = TrainingCatalogRepository(db, actorId: owner.id);
      final foodId = await repository.createFood(
        TrainingFoodInput(nameAr: 'Before trigger', media: foodImages),
      );
      final auditBefore = (await db.select(db.auditLogs).get()).length;
      await db.customStatement('''
      CREATE TRIGGER fail_training_food_audit
      BEFORE INSERT ON audit_logs
      WHEN NEW.entity_type = 'training_food'
      BEGIN SELECT RAISE(ABORT, 'forced audit failure'); END
    ''');
      await expectLater(
        repository.updateFood(
          id: foodId,
          input: TrainingFoodInput(nameAr: 'Failed update', media: foodImages),
        ),
        throwsA(anything),
      );
      await db.customStatement('DROP TRIGGER fail_training_food_audit');
      expect(await db.select(db.trainingFoods).get(), hasLength(1));
      expect(
        (await db.select(db.trainingFoods).getSingle()).nameAr,
        'Before trigger',
      );
      expect(
        await db.select(db.auditLogs).get(),
        hasLength(auditBefore),
        reason: 'The catalog row and audit must roll back together.',
      );
    },
  );

  testWidgets('details show linked images for muscles, exercises and foods', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1366, 768);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = TrainingCatalogRepository(db, actorId: owner.id);
    await tester.runAsync(() async {
      final muscleImages = await images(TrainingCatalogKind.muscles, ['map']);
      final muscleId = await repository.createMuscle(
        TrainingMuscleInput(nameAr: 'عضلة تفاصيل اختبار', media: muscleImages),
      );
      final exerciseImages = await images(TrainingCatalogKind.exercises, [
        'start',
        'end',
      ]);
      await repository.createExercise(
        TrainingExerciseInput(
          nameAr: 'تمرين تفاصيل اختبار',
          targetMuscleId: muscleId,
          media: exerciseImages,
        ),
      );
      final foodImages = await images(TrainingCatalogKind.foods, ['cover']);
      await repository.createFood(
        TrainingFoodInput(nameAr: 'غذاء تفاصيل اختبار', media: foodImages),
      );
    });
    final permissions = AppPermissionCatalog.defaultsForRole('owner');

    Future<void> pumpUntilLoaded() async {
      for (var index = 0; index < 12; index++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump(const Duration(milliseconds: 30));
      }
    }

    for (final kind in TrainingCatalogKind.values) {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey('catalog-detail-${kind.name}'),
          overrides: [appDatabaseProvider.overrideWith((ref) => db)],
          child: MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            theme: buildTopGymTheme(Brightness.light),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: TrainingCatalogScreen(
                  kind: kind,
                  actorId: owner.id,
                  permissions: permissions,
                  mediaRepository: mediaRepository,
                ),
              ),
            ),
          ),
        ),
      );
      await pumpUntilLoaded();

      final context = tester.element(find.byType(TrainingCatalogScreen));
      final l10n = AppLocalizations.of(context);
      final detailsButton = find.byTooltip(l10n.trainingDetails).first;
      await tester.ensureVisible(detailsButton);
      await tester.tap(detailsButton);
      await pumpUntilLoaded();

      final expectedImages = kind == TrainingCatalogKind.exercises ? 2 : 1;
      final detailContext = tester.element(find.byType(TrainingCatalogScreen));
      final detailL10n = AppLocalizations.of(detailContext);
      expect(find.text(detailL10n.basicInfo), findsOneWidget);
      if (kind == TrainingCatalogKind.foods) {
        expect(find.text(detailL10n.foodNutritionValues), findsOneWidget);
      } else {
        expect(find.text(detailL10n.trainingDescriptions), findsOneWidget);
      }
      if (kind == TrainingCatalogKind.exercises) {
        expect(
          find.text(detailL10n.trainingInstructionsAndTips),
          findsOneWidget,
        );
      }
      expect(
        find.byType(Image),
        findsNWidgets(expectedImages),
        reason: '${kind.name} details must render its linked image(s).',
      );
      expect(
        find.byIcon(Icons.broken_image_outlined),
        findsNothing,
        reason: '${kind.name} image files must be readable and decodable.',
      );
      expect(tester.takeException(), isNull, reason: kind.name);

      await tester.tap(find.text(l10n.trainingCancel));
      await pumpUntilLoaded();
    }
  });

  testWidgets(
    'all three catalog screens render and open CRUD forms responsively',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = TrainingCatalogRepository(db, actorId: owner.id);
      final widgetMediaRepository = TrainingMediaRepository(
        db,
        actorId: owner.id,
        storage: _MemoryTrainingImageStorage(),
      );
      final muscleImages = await images(TrainingCatalogKind.muscles, [
        'map',
      ], repository: widgetMediaRepository);
      final exerciseImages = await images(TrainingCatalogKind.exercises, [
        'start',
        'end',
      ], repository: widgetMediaRepository);
      final foodImages = await images(TrainingCatalogKind.foods, [
        'cover',
      ], repository: widgetMediaRepository);
      final muscleId = await repository.createMuscle(
        TrainingMuscleInput(
          nameAr: 'Test muscle',
          nameEn: 'Test muscle',
          media: muscleImages,
        ),
      );
      await repository.createExercise(
        TrainingExerciseInput(
          nameAr: 'Test exercise',
          targetMuscleId: muscleId,
          media: exerciseImages,
        ),
      );
      await repository.createFood(
        TrainingFoodInput(
          nameAr: 'Test food',
          calories: 120,
          media: foodImages,
        ),
      );
      final permissions = AppPermissionCatalog.defaultsForRole('owner');

      for (final kind in TrainingCatalogKind.values) {
        for (final width in [1366.0, 1024.0, 600.0]) {
          tester.view.physicalSize = Size(width, 768);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [appDatabaseProvider.overrideWith((ref) => db)],
              child: MaterialApp(
                locale: const Locale('ar'),
                supportedLocales: const [Locale('ar'), Locale('en')],
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                theme: buildTopGymTheme(Brightness.light),
                home: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Scaffold(
                    body: TrainingCatalogScreen(
                      kind: kind,
                      actorId: owner.id,
                      permissions: permissions,
                      mediaRepository: widgetMediaRepository,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(ValueKey('training-catalog-title-${kind.name}')),
            findsOneWidget,
          );
          expect(
            find.byKey(ValueKey('training-catalog-add-${kind.name}')),
            findsOneWidget,
          );
          expect(find.byType(PaginatedDataTable), findsOneWidget);
          expect(find.byType(GridView), findsNothing);
          expect(
            tester.takeException(),
            isNull,
            reason: '${kind.name} at $width',
          );
        }
        tester.view.physicalSize = const Size(1366, 768);
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(TrainingCatalogScreen));
        final l10n = AppLocalizations.of(context);
        await tester.tap(
          find.byKey(ValueKey('training-catalog-add-${kind.name}')),
        );
        await tester.pumpAndSettle();
        final formFields = find.byType(TextFormField);
        expect(formFields, findsWidgets);
        await tester.ensureVisible(formFields.at(0));
        await tester.pumpAndSettle();
        final arabicNameRect = tester.getRect(formFields.at(0));
        final englishNameRect = tester.getRect(formFields.at(1));
        expect(
          (arabicNameRect.top - englishNameRect.top).abs(),
          lessThan(2),
          reason: '${kind.name} names should share a responsive form row.',
        );
        expect(
          (arabicNameRect.left - englishNameRect.left).abs(),
          greaterThan(100),
          reason: '${kind.name} fields should use two columns on desktop.',
        );
        expect(find.byType(Dialog), findsOneWidget);
        expect(
          tester
              .getSize(
                find.byKey(const ValueKey('training-catalog-dialog-content')),
              )
              .height,
          lessThan(652),
        );
        expect(find.text(l10n.trainingArabicName), findsWidgets);
        await tester.tap(find.byTooltip(l10n.trainingCancel));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);

        await tester.tap(find.byTooltip(l10n.trainingEdit).first);
        await tester.pumpAndSettle();
        final editFields = find.byType(TextFormField);
        expect(editFields, findsWidgets);
        await tester.ensureVisible(editFields.at(0));
        await tester.pumpAndSettle();
        final editArabicNameRect = tester.getRect(editFields.at(0));
        final editEnglishNameRect = tester.getRect(editFields.at(1));
        expect(
          (editArabicNameRect.top - editEnglishNameRect.top).abs(),
          lessThan(2),
          reason: '${kind.name} edit names should share a responsive form row.',
        );
        await tester.tap(find.byTooltip(l10n.trainingCancel));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
      }
    },
  );
}
