import 'dart:io';
import 'dart:ui' as ui;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/app/app_root.dart';
import 'package:top_gym_app/app/navigation/navigation_service.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/features/store/data/store_repository.dart';
import 'package:top_gym_app/features/store/presentation/store_screen.dart';
import 'package:top_gym_app/features/store/presentation/store_components.dart';
import 'package:top_gym_app/features/store/presentation/store_dialogs.dart';
import 'package:top_gym_app/features/store/presentation/store_reversal_dialog.dart';
import 'package:top_gym_app/l10n/generated/app_localizations.dart';
import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:top_gym_app/security/local_auth_service.dart';
import 'package:top_gym_app/features/store/domain/store_rules.dart';
import 'package:top_gym_app/features/settings/domain/system_settings.dart';
import 'package:top_gym_app/app/services/logic_fit_print_service.dart';
import 'package:top_gym_app/features/store/presentation/store_format.dart';
import 'test_fonts.dart';

void main() => registerStoreWidgetTests();
void registerStoreWidgetTests({bool native = false}) {
  setUpAll(loadTopGymTestFonts);
  testWidgets(
    'Store real SQLite UI: all nine sections, responsive AR/EN, POS barcode, post once, PDF',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1366, 768);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final folder = Directory.systemTemp.createTempSync('logic-fit-store-ui-');
      final db = AppDatabase.forTesting(
        NativeDatabase(File('${folder.path}/ui.sqlite')),
      );
      late StoreRepository repo;
      late String sku, productId;
      late Set<String> permissions;
      await tester.runAsync(() async {
        await db.seedApprovedPlans();
        final owner = await LocalAuthService(db, iterations: 1000)
            .createFirstOwner(
              username: 'store.ui',
              displayName: 'Store QA',
              password: 'isolated-store-password',
            );
        permissions = owner.permissionCodes;
        repo = StoreRepository(
          db,
          actorId: owner.id,
          branchId: BranchBootstrap.mainId,
        );
        productId = await repo.saveProduct(
          operationId: 'test-product-001',
          nameAr: 'زجاجة رياضية',
          nameEn: 'Sports bottle',
          description: 'Synthetic QA product',
        );
        sku = await repo.saveSku(
          operationId: 'test-sku-001',
          productId: productId,
          code: 'BOTTLE',
          barcode: '123456789',
          priceMinor: 15000,
        );
        final supplier = await repo.saveParty(
          operationId: 'supplier-001',
          kind: 'supplier',
          name: 'QA supplier',
        );
        await repo.postInvoice(
          operationId: 'purchase-001',
          purchase: true,
          partyId: supplier,
          lines: [StoreLineInput(skuId: sku, quantity: 10, unitMinor: 10000)],
          payments: {'cash': 100000},
          moneyConfirmed: true,
        );
        await repo.transfer(
          operationId: 'transfer-001',
          from: repo.mainLocation,
          to: repo.retailLocation,
          quantities: {sku: 5},
        );
      });
      final capture = GlobalKey();
      Future<void> host(
        StoreSection section, {
        bool english = false,
        Brightness brightness = Brightness.light,
        AssistantRecordSelection? selection,
        String? quickCreateActionId,
        int quickCreateRequestId = 0,
      }) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWith((ref) => db),
              storeRepositoryProvider.overrideWithValue(repo),
            ],
            child: RepaintBoundary(
              key: capture,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                locale: Locale(english ? 'en' : 'ar'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                theme: buildTopGymTheme(brightness),
                home: Scaffold(
                  body: StoreScreen(
                    key: ValueKey('store-${section.name}'),
                    section: section,
                    role: StaffRole.owner,
                    permissions: permissions,
                    assistantRecordSelection: selection,
                    quickCreateActionId: quickCreateActionId,
                    quickCreateRequestId: quickCreateRequestId,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      Future<void> screenshot(String name) async => tester.runAsync(() async {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(find.byKey(capture))
            .toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        final out = Directory(
          '${const String.fromEnvironment('STORE_UI_EVIDENCE', defaultValue: 'dist/.evidence/store-v9')}/${native ? 'windows' : 'widgets'}',
        );
        await out.create(recursive: true);
        await File(
          '${out.path}/$name.png',
        ).writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
      for (final width in [1920.0, 1366.0, 1024.0, 600.0]) {
        tester.view.physicalSize = Size(width, 768);
        for (final section in StoreSection.values) {
          await host(
            section,
            english: width == 1024,
            brightness: width == 600 ? Brightness.dark : Brightness.light,
          );
          expect(
            find.text(L10n(width == 1024 ? 'en' : 'ar').message(section.key)),
            findsWidgets,
          );
          await screenshot('${section.name}-${width.toInt()}');
        }
      }
      tester.view.physicalSize = const Size(1366, 768);
      await host(
        StoreSection.products,
        selection: AssistantRecordSelection(
          id: productId,
          entityType: 'storeProduct',
          requestId: 17,
        ),
      );
      expect(
        GuideTargetRegistry.instance.find(
          'store.products.add',
          AppRouteId.storeProducts,
        ),
        isNotNull,
      );
      expect(find.text(L10n.arabic.message('storeAddSku')), findsOneWidget);
      await tester.tap(find.byTooltip(L10n.arabic.message('storeClose')).first);
      await tester.pumpAndSettle();
      await host(
        StoreSection.products,
        quickCreateActionId: 'store.product.create.form',
        quickCreateRequestId: 23,
      );
      expect(find.byType(StoreForm<String>), findsOneWidget);
      expect(
        GuideTargetRegistry.instance.find(
          'store.product.name',
          AppRouteId.storeProducts,
        ),
        isNotNull,
      );
      expect(
        GuideTargetRegistry.instance.find(
          'store.product.save',
          AppRouteId.storeProducts,
        ),
        isNotNull,
      );
      await tester.tap(find.text(L10n.arabic.message('storeCancel')));
      await tester.pumpAndSettle();
      await host(StoreSection.sales);
      await tester.tap(
        find.widgetWithText(FilledButton, L10n.arabic.message('storeNewSale')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(StoreForm<String>), findsOneWidget);
      for (final targetId in [
        'store.invoice.search',
        'store.invoice.cash',
        'store.invoice.confirm',
        'store.invoice.save',
      ]) {
        expect(
          GuideTargetRegistry.instance.find(targetId, AppRouteId.storeSales),
          isNotNull,
          reason: 'Expected the sale form target $targetId to be registered.',
        );
      }
      final search = find
          .descendant(
            of: find.byType(StoreForm<String>),
            matching: find.byType(TextField),
          )
          .first;
      await tester.enterText(search, '123456789');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.textContaining('BOTTLE'), findsWidgets);
      expect(
        GuideTargetRegistry.instance.find(
          'store.invoice.quantity',
          AppRouteId.storeSales,
        ),
        isNotNull,
      );
      final money = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.labelText == L10n.arabic.message('storeCash'),
      );
      await tester.ensureVisible(money);
      await tester.enterText(money, '150');
      final confirmation = find.byType(CheckboxListTile);
      await tester.ensureVisible(confirmation);
      await tester.tap(confirmation);
      await tester.pumpAndSettle();
      await screenshot('pos-before-post');
      final submit = find.widgetWithText(
        FilledButton,
        L10n.arabic.message('storeSave'),
      );
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.byType(StoreForm<String>), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        expect((await repo.documents(kind: 'sale')).length, 1);
        expect((await repo.skus()).single['retail_quantity'], 4);
        final report = await repo.report(StoreReportKind.sales);
        for (final locale in ['ar', 'en']) {
          final l = L10n(locale), settings = SystemSettings(locale: locale);
          final pdf = await const LogicFitPrintService().buildTablePdf(
            settings: settings,
            title: storeReportTitle(l, report.kind),
            scope: report.branchName,
            columns: report.columns.map((c) => storeLabel(l, c)).toList(),
            rows: report.rows
                .map(
                  (r) =>
                      report.columns.map((c) => storeCell(l, c, r[c])).toList(),
                )
                .toList(),
          );
          expect(pdf.length, greaterThan(5000));
          File(
            '${const String.fromEnvironment('STORE_UI_EVIDENCE', defaultValue: 'dist/.evidence/store-v9')}/store-sales-$locale.pdf',
          ).writeAsBytesSync(pdf);
        }
      });
      await screenshot('sale-posted');
      await tester.tap(
        find.byTooltip(L10n.arabic.message('storeDetails')).first,
      );
      await tester.pumpAndSettle();
      await screenshot('invoice-details');
      await tester.tap(
        find.widgetWithText(OutlinedButton, L10n.arabic.message('storeReturn')),
      );
      await tester.pumpAndSettle();
      Future<void> fill(String key, String value) async {
        final field = find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.decoration?.labelText == L10n.arabic.message(key),
        );
        await tester.ensureVisible(field.last);
        await tester.enterText(field.last, value);
        await tester.pump();
      }

      await fill('storeQuantity', '1');
      await fill('storeCash', '150');
      await fill('storeReason', 'Synthetic return acceptance');
      final received = find.widgetWithText(
        CheckboxListTile,
        L10n.arabic.message('storeMoneyConfirmed'),
      );
      await tester.ensureVisible(received);
      await tester.tap(received);
      await tester.pumpAndSettle();
      await screenshot('return-confirmation');
      await tester.tap(
        find.widgetWithText(FilledButton, L10n.arabic.message('storeSave')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        expect((await repo.skus()).single['retail_quantity'], 5);
        expect(
          (await repo.report(
            StoreReportKind.collections,
          )).metrics['net_collections_minor'],
          0,
        );
        expect(await repo.ledgerCheck(), isEmpty);
      });
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(L10n.arabic.message('storeClose')).first);
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(600, 768);
      await host(StoreSection.products);
      await tester.tap(
        find.widgetWithText(FilledButton, L10n.arabic.message('storeAdd')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, L10n.arabic.message('storeSave')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(StoreForm<String>), findsOneWidget);
      await fill('storeName', 'UI created product');
      await fill('storeSku', 'UI-SKU');
      await fill('storePrice', '25');
      await tester.pumpAndSettle();
      await screenshot('product-editor-600');
      await tester.tap(
        find.widgetWithText(FilledButton, L10n.arabic.message('storeSave')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(StoreForm<String>), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        expect(await repo.products(search: 'UI created'), hasLength(1));
      });
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(1366, 900);
      // Presentation regression: all report destinations and every shared editor
      // remain accessible after the redesign. All data stays in the fixture DB.
      await host(StoreSection.reports);
      for (final kind in StoreReportKind.values) {
        final tab = find.widgetWithText(
          ChoiceChip,
          storeReportTitle(L10n.arabic, kind),
        );
        await tester.ensureVisible(tab);
        await tester.tap(tab);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(StoreTable), findsWidgets);
      }
      final products = await tester.runAsync(repo.products);
      final skus = await tester.runAsync(repo.skus);
      final stock = await tester.runAsync(repo.stock);
      final sales = await tester.runAsync(() => repo.documents(kind: 'sale'));
      for (final width in [1366.0, 600.0]) {
        tester.view.physicalSize = Size(width, 768);
        await host(
          StoreSection.products,
          brightness: width == 600 ? Brightness.dark : Brightness.light,
        );
        final context = tester.element(find.byType(StoreScreen));
        final editors = <String, Future<String?> Function()>{
          'product-edit': () =>
              editStoreProduct(context, repo, row: products!.first),
          'sku-edit': () => editStoreSku(
            context,
            repo,
            skus!.first['product_id'] as String,
            row: skus.first,
          ),
          'category-edit': () => editStoreCategory(context, repo),
          'supplier-edit': () => editStoreParty(context, repo, 'supplier'),
          'customer-edit': () => editStoreParty(context, repo, 'customer'),
          'purchase-create': () =>
              createStoreInvoice(context, repo, purchase: true),
          'stock-transfer': () =>
              storeStockAction(context, repo, stock!.first, count: false),
          'stock-count': () =>
              storeStockAction(context, repo, stock!.first, count: true),
          'settlement': () =>
              settleStoreInvoice(context, repo, sales!.first['id'] as String),
          'payment-reversal': () =>
              reverseStorePayment(context, repo, 'visual-only-no-submit'),
        };
        for (final editor in editors.entries) {
          late Future<String?> pending;
          await tester.runAsync(() async {
            pending = editor.value();
            await Future<void>.delayed(const Duration(milliseconds: 40));
          });
          await tester.pumpAndSettle();
          expect(find.byType(Dialog), findsOneWidget, reason: editor.key);
          expect(tester.takeException(), isNull, reason: editor.key);
          await screenshot('${editor.key}-${width.toInt()}');
          await tester.tap(
            find.byTooltip(L10n.arabic.message('storeClose')).last,
          );
          await tester.pumpAndSettle();
          expect(find.byType(Dialog), findsNothing, reason: editor.key);
          expect(
            await tester.runAsync(
              () => pending.timeout(const Duration(seconds: 2)),
            ),
            isNull,
          );
          expect(tester.takeException(), isNull);
        }
      }
      // Every Store search category must open the exact branch-scoped record,
      // not merely switch to its section. Exercise the six registered types
      // against the isolated repository created above.
      var selectionRequest = 900;
      Future<void> openStoreRecord({
        required StoreSection section,
        required String entityType,
        required String id,
        required String visibleText,
      }) async {
        await host(
          section,
          selection: AssistantRecordSelection(
            id: id,
            entityType: entityType,
            requestId: selectionRequest++,
          ),
        );
        expect(find.byType(Dialog), findsOneWidget, reason: entityType);
        expect(
          find.textContaining(visibleText),
          findsWidgets,
          reason: entityType,
        );
        await tester.tap(
          find.byTooltip(L10n.arabic.message('storeClose')).first,
        );
        await tester.pumpAndSettle();
      }

      final exactCustomerId = await tester.runAsync(
        () => repo.saveParty(
          operationId: 'assistant-exact-customer',
          kind: 'customer',
          name: 'Assistant exact customer',
        ),
      );
      final customerRows = await tester.runAsync(
        () => repo.parties('customer', id: exactCustomerId),
      );
      await openStoreRecord(
        section: StoreSection.customers,
        entityType: 'storeCustomer',
        id: exactCustomerId!,
        visibleText: '${customerRows!.single['name']}',
      );

      final supplierRows = await tester.runAsync(
        () => repo.parties('supplier', search: 'QA supplier', limit: 1),
      );
      await openStoreRecord(
        section: StoreSection.suppliers,
        entityType: 'storeSupplier',
        id: '${supplierRows!.single['id']}',
        visibleText: 'QA supplier',
      );

      for (final (kind, section, entityType) in [
        ('sale', StoreSection.sales, 'storeSale'),
        ('purchase', StoreSection.purchases, 'storePurchase'),
        ('sale_return', StoreSection.returns, 'storeReturn'),
      ]) {
        final documents = await tester.runAsync(
          () => repo.documents(kind: kind),
        );
        final document = documents!.single;
        await openStoreRecord(
          section: section,
          entityType: entityType,
          id: '${document['id']}',
          visibleText: '#${document['number']}',
        );
      }

      // storeReturn is one search category for both sale and purchase
      // reversals. Verify the purchase-return variant also opens its exact
      // document instead of only navigating to the returns section.
      final purchaseDocuments = await tester.runAsync(
        () => repo.documents(kind: 'purchase'),
      );
      final purchaseDocument = purchaseDocuments!.single;
      final purchaseDetails = await tester.runAsync(
        () => repo.details('${purchaseDocument['id']}'),
      );
      final purchaseLines = purchaseDetails!['lines'] as List<StoreRow>;
      final purchaseLine = purchaseLines.single;
      final purchaseReturnId = await tester.runAsync(
        () => repo.postReturn(
          operationId: 'assistant-exact-purchase-return',
          sourceId: '${purchaseDocument['id']}',
          quantities: {purchaseLine['id'] as String: 1},
          refunds: const {'cash': 10000},
          moneyConfirmed: true,
          debtMinor: 0,
          creditMinor: 0,
          reason: 'Exact purchase-return search acceptance',
        ),
      );
      final purchaseReturnDocuments = await tester.runAsync(
        () => repo.documents(kind: 'purchase_return'),
      );
      final purchaseReturn = purchaseReturnDocuments!.singleWhere(
        (document) => document['id'] == purchaseReturnId,
      );
      await openStoreRecord(
        section: StoreSection.returns,
        entityType: 'storeReturn',
        id: '$purchaseReturnId',
        visibleText: '#${purchaseReturn['number']}',
      );

      tester.view.physicalSize = const Size(1366, 900);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => db),
            localAuthServiceProvider.overrideWith(
              (ref) => LocalAuthService(db, iterations: 1000),
            ),
          ],
          child: RepaintBoundary(key: capture, child: const TopGymApp()),
        ),
      );
      await tester.pumpAndSettle();
      final loginFields = find.byType(TextFormField);
      await tester.enterText(loginFields.at(0), 'store.ui');
      await tester.enterText(loginFields.at(1), 'isolated-store-password');
      await tester.tap(find.byType(FilledButton).first);
      await tester.pumpAndSettle();
      final branchContinue = find.byKey(
        const ValueKey('login-branch-continue'),
      );
      if (branchContinue.evaluate().isNotEmpty) {
        await tester.tap(branchContinue);
        await tester.pumpAndSettle();
      }
      for (final section in StoreSection.values) {
        final destination = find.byKey(
          ValueKey('sidebar-semantic-${section.key}'),
        );
        await tester.ensureVisible(destination);
        await tester.pumpAndSettle();
        await tester.tap(destination);
        await tester.pumpAndSettle();
        final screen = tester.widget<StoreScreen>(find.byType(StoreScreen));
        expect(screen.section, section);
        expect(screen.isActive, isTrue);
        expect(tester.takeException(), isNull);
        if (section == StoreSection.products ||
            section == StoreSection.dashboard) {
          await screenshot('installed-shell-${section.name}');
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.runAsync(db.close);
    },
  );
}
