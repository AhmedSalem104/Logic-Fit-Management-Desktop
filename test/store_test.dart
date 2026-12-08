import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/features/reports/domain/gym_report.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/features/store/data/store_repository.dart';
import 'package:top_gym_app/features/store/domain/store_rules.dart';
import 'package:top_gym_app/security/local_auth_service.dart';
import 'package:uuid/uuid.dart';

void main() {
  late AppDatabase db;
  late StoreRepository repo;
  late String product, sku, supplier, customer;
  String op() => const Uuid().v4();
  Future<String> buy({
    int quantity = 20,
    int price = 10000,
    int paid = 200000,
    int shipping = 0,
  }) => repo.postInvoice(
    operationId: op(),
    purchase: true,
    lines: [StoreLineInput(skuId: sku, quantity: quantity, unitMinor: price)],
    partyId: supplier,
    shippingMinor: shipping,
    payments: {'cash': paid},
    moneyConfirmed: true,
    dueDate: '2099-01-01',
  );
  Future<void> stock() async {
    await buy();
    await repo.transfer(
      operationId: op(),
      from: repo.mainLocation,
      to: repo.retailLocation,
      quantities: {sku: 10},
    );
  }

  Future<String> sell({
    String? operation,
    int quantity = 1,
    int paid = 15000,
    String? party,
    StoreDiscount discount = const StoreDiscount(),
  }) => repo.postInvoice(
    operationId: operation ?? op(),
    purchase: false,
    lines: [StoreLineInput(skuId: sku, quantity: quantity, unitMinor: 15000)],
    partyId: party,
    payments: {'cash': paid},
    moneyConfirmed: true,
    dueDate: '2099-01-01',
    discount: discount,
  );
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.seedApprovedPlans();
    final owner = await LocalAuthService(db, iterations: 1000).createFirstOwner(
      username: 'store.owner',
      displayName: 'Owner',
      password: 'store-test-password',
    );
    repo = StoreRepository(
      db,
      actorId: owner.id,
      branchId: BranchBootstrap.mainId,
    );
    product = await repo.saveProduct(operationId: op(), nameAr: 'Test product');
    sku = await repo.saveSku(
      operationId: op(),
      productId: product,
      code: 'SKU-1',
      barcode: '123456',
      priceMinor: 15000,
    );
    supplier = await repo.saveParty(
      operationId: op(),
      kind: 'supplier',
      name: 'Supplier',
    );
    customer = await repo.saveParty(
      operationId: op(),
      kind: 'customer',
      name: 'Customer',
    );
  });
  tearDown(() async => db.close());
  test(
    'assistant Store lookup uses bounded branch-scoped repository queries',
    () async {
      expect(
        (await repo.products(search: 'Test', limit: 1)).single['id'],
        product,
      );
      expect(
        (await repo.products(id: product, limit: 1)).single['id'],
        product,
      );
      expect(await repo.products(search: 'Test', limit: 0), isEmpty);

      expect(
        (await repo.parties(
          'customer',
          search: 'Customer',
          limit: 1,
        )).single['id'],
        customer,
      );
      expect(
        (await repo.parties('supplier', id: supplier, limit: 1)).single['id'],
        supplier,
      );
      expect(
        await repo.parties('supplier', search: 'Customer', limit: 1),
        isEmpty,
      );

      await stock();
      final saleId = await sell(party: customer);
      final matches = await repo.documents(
        kind: 'sale',
        search: 'Customer',
        limit: 1,
      );
      expect(matches.single['id'], saleId);
      expect((await repo.details(saleId))['document'], isNotNull);
    },
  );

  test(
    'payment reversal is append-only, idempotent, reconciles dues and general receipts',
    () async {
      await stock();
      final id = await sell(party: customer);
      final movement =
          ((await repo.details(id))['money'] as List).single['id'] as String;
      final operation = op();
      for (var i = 0; i < 2; i++) {
        await repo.reversePayment(
          operationId: operation,
          movementId: movement,
          dueDate: '2099-02-01',
          reason: 'Wrong recorded method',
        );
      }
      expect((await repo.details(id))['outstanding'], 15000);
      expect((await repo.details(id))['current_due'], '2099-02-01');
      expect((await repo.details(id))['money'], hasLength(1));
      expect((await repo.details(id))['reversals'], hasLength(1));
      expect(
        (await repo.parties('customer')).single['outstanding_minor'],
        15000,
      );
      expect(
        (await repo.partyStatement(customer)).last['outstanding_minor'],
        15000,
      );
      expect(
        (await repo.report(
          StoreReportKind.collections,
        )).metrics['net_collections_minor'],
        0,
      );
      expect(
        (await GymRepository(db, actorId: repo.actorId).readReport(
          const GymReportFilter(kind: GymReportKind.collections),
          actor: repo.actorId,
        )).totalMinor,
        0,
      );
      await expectLater(
        repo.reversePayment(
          operationId: op(),
          movementId: movement,
          dueDate: '2099-02-01',
          reason: 'Again',
        ),
        throwsA(isA<StoreFailure>()),
      );
      await repo.settle(
        operationId: op(),
        documentId: id,
        payments: {'transfer': 15000},
        moneyConfirmed: true,
      );
      expect((await repo.details(id))['outstanding'], 0);
      expect(
        (await repo.report(StoreReportKind.sales)).metrics['total_minor'],
        15000,
      );
      expect(
        (await repo.report(
          StoreReportKind.collections,
        )).metrics['net_collections_minor'],
        15000,
      );
    },
  );
  test(
    'reversal rejects walk-in, dependent returns and unauthorized staff',
    () async {
      await stock();
      final walk = await sell();
      final movement =
          ((await repo.details(walk))['money'] as List).single['id'] as String;
      await expectLater(
        repo.reversePayment(
          operationId: op(),
          movementId: movement,
          dueDate: '2099-02-01',
          reason: 'Wrong',
        ),
        throwsA(isA<StoreFailure>()),
      );
      final id = await sell(party: customer), data = await repo.details(id);
      await repo.postReturn(
        operationId: op(),
        sourceId: id,
        quantities: {(data['lines'] as List).single['id'] as String: 1},
        debtMinor: 0,
        creditMinor: 0,
        refunds: {'cash': 15000},
        moneyConfirmed: true,
        reason: 'Return',
      );
      await expectLater(
        repo.reversePayment(
          operationId: op(),
          movementId: (data['money'] as List).single['id'] as String,
          dueDate: '2099-02-01',
          reason: 'Wrong',
        ),
        throwsA(isA<StoreFailure>()),
      );
      await (db.update(db.localStaffAccounts)
            ..where((u) => u.id.equals(repo.actorId)))
          .write(const LocalStaffAccountsCompanion(role: Value('staff')));
      await expectLater(
        repo.reversePayment(
          operationId: op(),
          movementId: movement,
          dueDate: '2099-02-01',
          reason: 'Wrong',
        ),
        throwsA(isA<StoreFailure>()),
      );
    },
  );
  test(
    'returns of earlier invoices affect current period; dashboard today ignores period filters',
    () async {
      await stock();
      final clock = BusinessClock(), today = clock.cairoDate(DateTime.now());
      final previous = _DatedStore(
        db,
        actorId: repo.actorId,
        branchId: repo.branchId,
        epoch:
            clock
                .cairoDayStartUtc(today.subtract(const Duration(days: 2)))
                .millisecondsSinceEpoch ~/
            1000,
      );
      final id = await previous.postInvoice(
        operationId: op(),
        purchase: false,
        lines: [StoreLineInput(skuId: sku, quantity: 1, unitMinor: 15000)],
        payments: {'cash': 15000},
        moneyConfirmed: true,
      );
      final line =
          ((await repo.details(id))['lines'] as List).single['id'] as String;
      await repo.postReturn(
        operationId: op(),
        sourceId: id,
        quantities: {line: 1},
        debtMinor: 0,
        creditMinor: 0,
        refunds: {'cash': 15000},
        moneyConfirmed: true,
        reason: 'Today return',
      );
      final start = clock.cairoDayStartUtc(today),
          end = clock.cairoNextDayStartUtc(today);
      final report = await repo.report(
        StoreReportKind.sales,
        start: start,
        end: end,
      );
      expect(report.metrics['total_minor'], 0);
      expect(report.metrics['return_minor'], 15000);
      expect(report.metrics['net_sales_minor'], -15000);
      final dashboard = await repo.dashboard(
        start: start.subtract(const Duration(days: 30)),
        end: end,
      );
      expect(
        (dashboard['today_sales'] as StoreReport).metrics['net_sales_minor'],
        -15000,
      );
      expect((dashboard['sales'] as StoreReport).metrics['net_sales_minor'], 0);
      expect((dashboard['daily'] as List).last['collection_minor'], -15000);
    },
  );
  test(
    'report filters preserve rows, totals, labels and stock scope',
    () async {
      await stock();
      await sell(party: customer);
      final product = (await repo.products()).single['id'] as String;
      final other = await repo.saveProduct(operationId: op(), nameAr: 'Other');
      final report = await repo.report(
        StoreReportKind.sales,
        productId: product,
        partyId: customer,
        locationId: repo.retailLocation,
      );
      expect(report.rows, hasLength(1));
      expect(report.metrics['net_sales_minor'], 15000);
      expect(report.scopeText, contains('Customer'));
      expect(
        (await repo.report(StoreReportKind.sales, productId: other)).rows,
        isEmpty,
      );
      expect(
        (await repo.report(
          StoreReportKind.stock,
          productId: product,
          locationId: repo.retailLocation,
        )).metrics['quantity'],
        9,
      );
    },
  );
  test(
    'branch isolation rejects foreign documents, stock and unassigned staff reads',
    () async {
      final now = DateTime.now();
      await db
          .into(db.branches)
          .insert(
            BranchesCompanion.insert(
              id: 'store-other-branch',
              code: 'STORE-QA',
              name: 'Other',
              createdAt: now,
              updatedAt: now,
            ),
          );
      final other = StoreRepository(
        db,
        actorId: repo.actorId,
        branchId: 'store-other-branch',
      );
      expect(await other.products(), isEmpty);
      final id = await buy();
      await expectLater(other.details(id), throwsA(isA<StoreFailure>()));
      await expectLater(
        other.transfer(
          operationId: op(),
          from: repo.mainLocation,
          to: other.retailLocation,
          quantities: {sku: 1},
        ),
        throwsA(isA<StoreFailure>()),
      );
      await (db.update(db.localStaffAccounts)
            ..where((u) => u.id.equals(repo.actorId)))
          .write(const LocalStaffAccountsCompanion(role: Value('staff')));
      await expectLater(other.products(), throwsA(isA<StoreFailure>()));
      expect(await repo.products(), hasLength(1));
    },
  );
  test(
    'purchase, transfer, sale use distinct stock locations and immutable snapshots',
    () async {
      await stock();
      final id = await sell();
      final s = (await repo.skus()).single;
      expect(s['main_quantity'], 10);
      expect(s['retail_quantity'], 9);
      final details = await repo.details(id);
      expect((details['lines'] as List).single['cost_minor'], 10000);
      await repo.saveSku(
        operationId: op(),
        id: sku,
        productId: s['product_id'] as String,
        code: 'SKU-1',
        priceMinor: 18000,
      );
      expect(
        ((await repo.details(id))['lines'] as List).single['unit_minor'],
        15000,
      );
      expect(await repo.ledgerCheck(), isEmpty);
      expect(await db.select(db.members).get(), isEmpty);
      expect(await db.select(db.payments).get(), isEmpty);
    },
  );
  test(
    'invoice discount allocation and cumulative partial returns are exact',
    () {
      final q = StoreQuote([
        StoreLineInput(
          skuId: 'a',
          quantity: 3,
          unitMinor: 101,
          discount: const StoreDiscount(
            kind: StoreDiscountKind.percent,
            value: 1000,
          ),
        ),
        const StoreLineInput(skuId: 'b', quantity: 1, unitMinor: 99),
      ], const StoreDiscount(kind: StoreDiscountKind.amount, value: 101));
      expect(q.net, 271);
      expect(q.lines.fold(0, (n, l) => n + l.invoiceDiscount), 101);
      final net = q.lines.first.net;
      expect(
        [
          for (var i = 0; i < 3; i++)
            returnValue(originalNet: net, sold: 3, returned: i, quantity: 1),
        ].reduce((a, b) => a + b),
        net,
      );
      expect(storeMinor('١٢٣٫٤٥'), 12345);
    },
  );
  test('replay returns same document; changed replay is rejected', () async {
    await stock();
    final operation = op(), id = await sell(operation: operation);
    expect(await sell(operation: operation), id);
    await expectLater(
      sell(operation: operation, paid: 0, party: customer),
      throwsA(isA<StoreFailure>()),
    );
    expect((await repo.documents(kind: 'sale')).length, 1);
    expect((await repo.skus()).single['retail_quantity'], 9);
  });
  test(
    'insufficient stock rolls back invoice, money, outbox and audit',
    () async {
      final outbox = (await db.select(db.syncOutbox).get()).length;
      await expectLater(sell(), throwsA(isA<StoreFailure>()));
      expect(await repo.documents(kind: 'sale'), isEmpty);
      expect((await db.select(db.syncOutbox).get()).length, outbox);
      expect(
        await db.customSelect('SELECT * FROM store_money_movements').get(),
        isEmpty,
      );
    },
  );
  test(
    'credit requires customer and due date; collections never change sales',
    () async {
      await stock();
      await expectLater(sell(paid: 0), throwsA(isA<StoreFailure>()));
      final id = await sell(paid: 5000, party: customer);
      expect(await repo.balance(id), 10000);
      final operation = op();
      await repo.settle(
        operationId: operation,
        documentId: id,
        payments: {'transfer': 10000},
        moneyConfirmed: true,
      );
      await repo.settle(
        operationId: operation,
        documentId: id,
        payments: {'transfer': 10000},
        moneyConfirmed: true,
      );
      expect(await repo.balance(id), 0);
      expect(
        ((await repo.details(id))['document'] as Map)['total_minor'],
        15000,
      );
      await expectLater(
        repo.settle(
          operationId: op(),
          documentId: id,
          payments: {'cash': 1},
          moneyConfirmed: true,
        ),
        throwsA(isA<StoreFailure>()),
      );
    },
  );
  test(
    'partial return splits debt/refund/credit and blocks excess return',
    () async {
      await stock();
      final id = await sell(quantity: 2, paid: 10000, party: customer);
      final line =
          ((await repo.details(id))['lines'] as List).single['id'] as String;
      await repo.postReturn(
        operationId: op(),
        sourceId: id,
        quantities: {line: 1},
        debtMinor: 10000,
        creditMinor: 2000,
        refunds: {'cash': 3000},
        moneyConfirmed: true,
        reason: 'Return',
      );
      expect(await repo.balance(id), 10000);
      expect(await repo.availableCredit(customer), 2000);
      await repo.postReturn(
        operationId: op(),
        sourceId: id,
        quantities: {line: 1},
        debtMinor: 10000,
        creditMinor: 0,
        refunds: {'cash': 5000},
        moneyConfirmed: true,
        reason: 'Return',
      );
      expect(await repo.balance(id), 0);
      await expectLater(
        repo.postReturn(
          operationId: op(),
          sourceId: id,
          quantities: {line: 1},
          debtMinor: 0,
          creditMinor: 0,
          refunds: {'cash': 15000},
          moneyConfirmed: true,
          reason: 'Return',
        ),
        throwsA(isA<StoreFailure>()),
      );
      expect((await repo.skus()).single['retail_quantity'], 10);
      expect(await repo.ledgerCheck(), isEmpty);
    },
  );
  test('damaged return is quarantined and cannot be sold', () async {
    await stock();
    final id = await sell();
    final line =
        ((await repo.details(id))['lines'] as List).single['id'] as String;
    await repo.postReturn(
      operationId: op(),
      sourceId: id,
      quantities: {line: 1},
      damaged: true,
      debtMinor: 0,
      creditMinor: 0,
      refunds: {'cash': 15000},
      moneyConfirmed: true,
      reason: 'Damaged',
    );
    expect((await repo.skus()).single['retail_quantity'], 9);
    expect(
      (await repo.stock())
          .where((r) => r['condition'] == 'quarantine')
          .single['quantity'],
      1,
    );
  });
  test(
    'supplier return preserves shipping and supports payable reduction',
    () async {
      final id = await buy(quantity: 2, paid: 0, shipping: 500);
      final line =
          ((await repo.details(id))['lines'] as List).single['id'] as String;
      await repo.postReturn(
        operationId: op(),
        sourceId: id,
        quantities: {line: 2},
        debtMinor: 20000,
        creditMinor: 0,
        refunds: {},
        moneyConfirmed: false,
        reason: 'Supplier return',
      );
      expect(await repo.balance(id), 500);
      expect((await repo.skus()).single['main_quantity'], 0);
    },
  );
  test('count rejects stale revisions and appends adjustments', () async {
    await buy();
    await expectLater(
      repo.approveCount(
        operationId: op(),
        locationId: repo.mainLocation,
        skuId: sku,
        expectedRevision: 0,
        actualQuantity: 10,
        reason: 'Count',
      ),
      throwsA(isA<StoreFailure>()),
    );
    await repo.approveCount(
      operationId: op(),
      locationId: repo.mainLocation,
      skuId: sku,
      expectedRevision: 1,
      actualQuantity: 18,
      reason: 'Count discrepancy',
    );
    expect((await repo.skus()).single['main_quantity'], 18);
    expect(await repo.ledgerCheck(), isEmpty);
  });
  test('duplicate SKU and barcode rejected by repository and SQLite', () async {
    final p = await repo.saveProduct(operationId: op(), nameAr: 'Other');
    await expectLater(
      repo.saveSku(
        operationId: op(),
        productId: p,
        code: 'sku-1',
        priceMinor: 10,
      ),
      throwsA(isA<StoreFailure>()),
    );
    await expectLater(
      repo.saveSku(
        operationId: op(),
        productId: p,
        code: 'sku-2',
        barcode: '123456',
        priceMinor: 10,
      ),
      throwsA(isA<StoreFailure>()),
    );
  });
  test('posted invoice update/delete rejected at SQLite layer', () async {
    await stock();
    final id = await sell();
    await expectLater(
      db.customStatement(
        'UPDATE store_documents SET total_minor=0 WHERE id=?',
        [id],
      ),
      throwsA(anything),
    );
    await expectLater(
      db.customStatement('DELETE FROM store_documents WHERE id=?', [id]),
      throwsA(anything),
    );
  });
  test('disabled or nonexistent principal cannot read or write', () async {
    final invalid = StoreRepository(
      db,
      actorId: 'missing',
      branchId: repo.branchId,
    );
    await expectLater(invalid.skus(), throwsA(isA<StoreFailure>()));
    await expectLater(
      invalid.saveProduct(operationId: op(), nameAr: 'Bad'),
      throwsA(isA<StoreFailure>()),
    );
  });
  test(
    'all report queries reconcile with canonical ledgers and shared gym reports',
    () async {
      await stock();
      final id = await repo.postInvoice(
        operationId: op(),
        purchase: false,
        lines: [StoreLineInput(skuId: sku, quantity: 2, unitMinor: 15000)],
        payments: {'cash': 5000, 'transfer': 10000, 'wallet': 15000},
        moneyConfirmed: true,
      );
      final line =
          ((await repo.details(id))['lines'] as List).single['id'] as String;
      await repo.postReturn(
        operationId: op(),
        sourceId: id,
        quantities: {line: 1},
        debtMinor: 0,
        creditMinor: 0,
        refunds: {'wallet': 15000},
        moneyConfirmed: true,
        reason: 'Actual refund',
      );
      for (final kind in StoreReportKind.values) {
        final r = await repo.report(kind);
        expect(r.branchName, isNotEmpty);
      }
      final sales = await repo.report(StoreReportKind.sales);
      expect(sales.metrics['net_sales_minor'], 15000);
      final collections = await repo.report(StoreReportKind.collections);
      expect(collections.metrics['net_collections_minor'], 15000);
      expect(collections.metrics['supplier_outflow_minor'], 200000);
      expect(
        (await repo.report(
          StoreReportKind.products,
        )).metrics['estimated_profit_minor'],
        5000,
      );
      final clock = BusinessClock(),
          today = clock.cairoDate(DateTime.now()),
          gym = GymRepository(db, actorId: repo.actorId);
      final summary = await gym.getDashboardSummary(
        businessDate: today,
        nowUtc: DateTime.now().toUtc(),
        dayStartUtc: clock.cairoDayStartUtc(today),
        nextDayStartUtc: clock.cairoNextDayStartUtc(today),
      );
      expect(summary.netCollectionsMinor, 15000);
      expect(summary.walletReceiptsMinor, 15000);
      expect(summary.walletRefundsMinor, 15000);
      expect(
        (await gym.readReport(
          const GymReportFilter(kind: GymReportKind.collections),
          actor: repo.actorId,
        )).totalMinor,
        30000,
      );
      expect(
        (await gym.readReport(
          const GymReportFilter(kind: GymReportKind.refunds),
          actor: repo.actorId,
        )).totalMinor,
        15000,
      );
      expect(
        (await repo.report(
          StoreReportKind.sales,
          start: DateTime(2090),
          end: DateTime(2091),
        )).rows,
        isEmpty,
      );
    },
  );
  test(
    'staff can sell with discounts but cannot mutate stock, prices, purchases or returns',
    () async {
      await stock();
      await (db.update(db.localStaffAccounts)
            ..where((u) => u.id.equals(repo.actorId)))
          .write(const LocalStaffAccountsCompanion(role: Value('staff')));
      expect(
        (await repo.skus()).single.containsKey('reference_cost_minor'),
        isFalse,
      );
      final id = await sell(
        paid: 14000,
        discount: const StoreDiscount(
          kind: StoreDiscountKind.amount,
          value: 1000,
        ),
      );
      expect((await repo.details(id))['outstanding'], 0);
      await expectLater(buy(), throwsA(isA<StoreFailure>()));
      await expectLater(
        repo.report(StoreReportKind.products),
        throwsA(isA<StoreFailure>()),
      );
      await expectLater(
        repo.saveProduct(operationId: op(), nameAr: 'Blocked'),
        throwsA(isA<StoreFailure>()),
      );
      await expectLater(
        repo.transfer(
          operationId: op(),
          from: repo.mainLocation,
          to: repo.retailLocation,
          quantities: {sku: 1},
        ),
        throwsA(isA<StoreFailure>()),
      );
      await expectLater(
        StoreRepository(
          db,
          actorId: repo.actorId,
          branchId: 'unauthorized',
        ).skus(),
        throwsA(isA<StoreFailure>()),
      );
    },
  );
  test(
    'outbox failure rolls back stock, invoice and receipts; same operation retries',
    () async {
      await stock();
      final operation = op();
      await db.customStatement(
        "CREATE TRIGGER fail_store BEFORE INSERT ON sync_outbox WHEN NEW.operation_type='store.sale' BEGIN SELECT RAISE(ABORT,'test failure'); END",
      );
      await expectLater(sell(operation: operation), throwsA(anything));
      expect((await repo.skus()).single['retail_quantity'], 10);
      expect(await repo.documents(kind: 'sale'), isEmpty);
      await db.customStatement('DROP TRIGGER fail_store');
      await sell(operation: operation);
      expect((await repo.skus()).single['retail_quantity'], 9);
      final outbox = await db.select(db.syncOutbox).get();
      expect(outbox.where((o) => o.operationType == 'store.sale').length, 1);
      expect(outbox.every((o) => o.state == 'pending'), isTrue);
    },
  );
  test(
    'credit-funded sale, supplier credit and concurrent replay conserve value',
    () async {
      await stock();
      final id = await sell(party: customer);
      final line =
          ((await repo.details(id))['lines'] as List).single['id'] as String;
      await repo.postReturn(
        operationId: op(),
        sourceId: id,
        quantities: {line: 1},
        debtMinor: 0,
        creditMinor: 15000,
        refunds: {},
        moneyConfirmed: false,
        reason: 'Store credit',
      );
      final operation = op();
      Future<String> sale() => repo.postInvoice(
        operationId: operation,
        purchase: false,
        partyId: customer,
        lines: [StoreLineInput(skuId: sku, quantity: 1, unitMinor: 15000)],
        creditMinor: 15000,
      );
      final ids = await Future.wait([sale(), sale()]);
      expect(ids.toSet().length, 1);
      expect(await repo.availableCredit(customer), 0);
      expect(((await repo.details(ids.first))['money'] as List), isEmpty);
      final creditLine =
          ((await repo.details(ids.first))['lines'] as List).single['id']
              as String;
      await expectLater(
        repo.postReturn(
          operationId: op(),
          sourceId: ids.first,
          quantities: {creditLine: 1},
          debtMinor: 0,
          creditMinor: 0,
          refunds: {'cash': 15000},
          moneyConfirmed: true,
          reason: 'No cash received',
        ),
        throwsA(isA<StoreFailure>()),
      );
    },
  );
  test(
    'six variants have independent stock and duplicate attributes fail atomically',
    () async {
      final product = await repo.saveProduct(
        operationId: op(),
        nameAr: 'Shirt',
        kind: 'variants',
      );
      for (var i = 0; i < 6; i++) {
        await repo.saveSku(
          operationId: op(),
          productId: product,
          code: 'VAR-$i',
          priceMinor: 1000,
          attributes: {'size': '$i'},
        );
      }
      expect(await repo.skus(productId: product), hasLength(6));
      await expectLater(
        repo.saveSku(
          operationId: op(),
          productId: product,
          code: 'OTHER',
          priceMinor: 1000,
          attributes: {'size': '1'},
        ),
        throwsA(anything),
      );
      expect(await repo.skus(productId: product), hasLength(6));
    },
  );
  test(
    'discount ratios remain exact beyond 64 bit intermediate multiplication',
    () {
      final allocated = allocateMinor(8999999999999, [
        4500000000000,
        4500000000000,
      ]);
      expect(allocated.reduce((a, b) => a + b), 8999999999999);
      expect(allocated, [4500000000000, 4499999999999]);
      expect(
        const StoreDiscount(
          kind: StoreDiscountKind.percent,
          value: 9999,
        ).apply(1000000000000000),
        999900000000000,
      );
    },
  );
}

class _DatedStore extends StoreRepository {
  _DatedStore(
    super.db, {
    required super.actorId,
    required super.branchId,
    required this.epoch,
  });
  final int epoch;
  @override
  int get now => epoch;
}
