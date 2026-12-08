import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../../data/local/app_database.dart';
import '../../../data/local/outbox_sequence_allocator.dart';
import '../../../domain/business_clock.dart';
import '../../../security/app_permission_catalog.dart';
import '../../branches/domain/branch_authorization_service.dart';
import '../domain/store_rules.dart';

part 'store_reports.dart';
part 'store_attachments.dart';

typedef StoreRow = Map<String, Object?>;

enum StoreReportKind {
  sales,
  collections,
  stock,
  purchases,
  receivables,
  payables,
  returns,
  counts,
  products,
}

class StoreReport {
  const StoreReport({
    required this.kind,
    required this.columns,
    required this.rows,
    required this.metrics,
    required this.branchName,
    required this.start,
    required this.end,
    this.scopeText = '',
  });
  final StoreReportKind kind;
  final List<String> columns;
  final List<StoreRow> rows;
  final Map<String, int> metrics;
  final String branchName;
  final DateTime? start, end;
  final String scopeText;
}

/// All Store writes enter a SQLite transaction, reauthorize, reserve a stable
/// request ID and append audit/outbox only after every ledger change succeeds.
class StoreRepository {
  StoreRepository(this.db, {required this.actorId, required this.branchId});
  final AppDatabase db;
  final String actorId, branchId;
  static const uuid = Uuid();
  String get mainLocation => '$branchId:store:main';
  String get retailLocation => '$branchId:store:retail';
  int get now => DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;

  Future<List<StoreRow>> _read(
    String sql, [
    List<Object> args = const [],
  ]) async =>
      (await db
              .customSelect(
                sql,
                variables: args.map((v) => Variable(v)).toList(),
              )
              .get())
          .map((r) => Map<String, Object?>.from(r.data))
          .toList();
  Future<int> _int(String sql, [List<Object> args = const []]) async =>
      ((await _read(sql, args)).first.values.first as num?)?.toInt() ?? 0;
  Future<void> _insert(String table, StoreRow row) => db.customStatement(
    'INSERT INTO $table (${row.keys.join(',')}) VALUES (${List.filled(row.length, '?').join(',')})',
    row.values.toList(),
  );
  Future<StoreRow> _one(String table, String id) async {
    final rows = await _read(
      'SELECT * FROM $table WHERE id=? AND branch_id=?',
      [id, branchId],
    );
    if (rows.isEmpty) throw const StoreFailure('storeNotFound');
    return rows.single;
  }

  Future<String> authorize(StoreAction action, {bool write = false}) async {
    try {
      await BranchAuthorizationService(
        db,
      ).requireAccess(userId: actorId, branchId: branchId, write: write);
    } on StateError {
      throw const StoreFailure('storePermissionDenied');
    }
    final role =
        (await _read(
              'SELECT role FROM local_staff_accounts WHERE id=? AND enabled=1',
              [actorId],
            )).single['role']
            as String;
    if (!['owner', 'manager', 'staff'].contains(role)) {
      throw const StoreFailure('storePermissionDenied');
    }
    final permission = switch (action) {
      StoreAction.read => null,
      StoreAction.sell => AppPermissionCatalog.storeSales,
      StoreAction.collect => AppPermissionCatalog.storeCollect,
      StoreAction.catalog => AppPermissionCatalog.storeProductsManage,
      StoreAction.purchase => AppPermissionCatalog.storePurchases,
      StoreAction.inventory => AppPermissionCatalog.storeInventory,
      StoreAction.returns => AppPermissionCatalog.storeReturns,
      StoreAction.count => null,
      StoreAction.reports => AppPermissionCatalog.storeReports,
    };
    try {
      if (action == StoreAction.count && role != 'owner') {
        throw StateError('Cycle count remains owner-only.');
      }
      if (permission != null) {
        await PermissionAuthorizationService(db).require(actorId, permission);
      }
    } on StateError {
      throw const StoreFailure('storePermissionDenied');
    }
    return role;
  }

  Future<String> _mutate(
    String op,
    StoreAction action,
    String type,
    StoreRow request,
    Future<String> Function() work,
  ) => db.transaction(() async {
    await authorize(action, write: true);
    if (!RegExp(r'^[a-zA-Z0-9_-]{8,100}$').hasMatch(op)) {
      throw const StoreFailure('storeInvalidOperation');
    }
    final hash = sha256
        .convert(
          utf8.encode(canonicalStoreJson({'type': type, 'request': request})),
        )
        .toString();
    final previous = await _read('SELECT * FROM store_operations WHERE id=?', [
      op,
    ]);
    if (previous.isNotEmpty) {
      final prior = previous.single;
      if (prior['branch_id'] != branchId ||
          prior['actor_id'] != actorId ||
          prior['request_hash'] != hash) {
        throw const StoreFailure('storeReplayConflict');
      }
      return prior['result_id'] as String;
    }
    final id = await work();
    await _insert('store_operations', {
      'id': op,
      'branch_id': branchId,
      'actor_id': actorId,
      'request_hash': hash,
      'result_id': id,
      'at': now,
    });
    final sequence = await allocateOutboxSequence(db);
    final state = await _snapshot(id, type);
    final payload = canonicalStoreJson({
      'version': 1,
      'operation_id': op,
      'actor_id': actorId,
      'branch_id': branchId,
      'entity_type': 'store',
      'entity_id': id,
      'action': type,
      'occurred_at': DateTime.now().toUtc().toIso8601String(),
      'request': request,
      'next': state,
    });
    await db
        .into(db.auditLogs)
        .insert(
          AuditLogsCompanion.insert(
            id: uuid.v4(),
            branchId: Value(branchId),
            actorId: actorId,
            action: 'store.$type',
            entityType: 'store',
            entityId: id,
            nextStateJson: payload,
            at: DateTime.now().toUtc(),
          ),
        );
    await db
        .into(db.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(
            operationId: op,
            branchId: Value(branchId),
            entityId: id,
            operationType: 'store.$type',
            payloadJson: payload,
            payloadHash: sha256.convert(utf8.encode(payload)).toString(),
            sequence: sequence,
            createdAt: DateTime.now().toUtc(),
          ),
        );
    return id;
  });
  Future<StoreRow> _snapshot(String id, String type) async {
    final docs = await _read(
      'SELECT * FROM store_documents WHERE id=? AND branch_id=?',
      [id, branchId],
    );
    if (docs.isNotEmpty) {
      return {
        'document': docs.single,
        'lines': await _read(
          'SELECT * FROM store_document_lines WHERE document_id=?',
          [id],
        ),
        'stock': await _read(
          'SELECT * FROM store_stock_movements WHERE document_id=?',
          [id],
        ),
        'money': await _read(
          'SELECT m.*,r.reason reversal_reason FROM store_money_movements m LEFT JOIN store_money_reversals r ON r.movement_id=m.id WHERE m.document_id=?',
          [id],
        ),
        'reversals': await _read(
          'SELECT r.* FROM store_money_reversals r JOIN store_money_movements m ON m.id=r.movement_id WHERE m.document_id=?',
          [id],
        ),
        'credits': await _read(
          'SELECT * FROM store_credits WHERE return_id=?',
          [id],
        ),
        'credit_uses': await _read(
          'SELECT * FROM store_credit_uses WHERE document_id=?',
          [id],
        ),
      };
    }
    final table = switch (type) {
      'category' => 'store_categories',
      'party' => 'store_parties',
      'sku' => 'store_skus',
      'attachment' => 'store_attachments',
      _ => 'store_products',
    };
    return {'record': await _one(table, id)};
  }

  static String _text(String value, {int max = 180, bool required = true}) {
    final v = value.trim();
    if ((required && v.isEmpty) || v.length > max) {
      throw const StoreFailure('storeInvalidText');
    }
    return v;
  }

  Future<String> saveCategory({
    required String operationId,
    String? id,
    required String name,
    bool active = true,
  }) => _mutate(
    operationId,
    StoreAction.catalog,
    'category',
    {'id': id, 'name': name, 'active': active},
    () async {
      final value = _text(name, max: 100), key = id ?? uuid.v4();
      if (id == null) {
        await _insert('store_categories', {
          'id': key,
          'branch_id': branchId,
          'name': value,
          'active': active ? 1 : 0,
          'created_at': now,
          'updated_at': now,
        });
      } else {
        await _one('store_categories', id);
        await db.customStatement(
          'UPDATE store_categories SET name=?,active=?,updated_at=? WHERE id=? AND branch_id=?',
          [value, active ? 1 : 0, now, id, branchId],
        );
      }
      return key;
    },
  );
  Future<String> saveProduct({
    required String operationId,
    String? id,
    required String nameAr,
    String nameEn = '',
    String brand = '',
    String description = '',
    String? categoryId,
    String kind = 'simple',
    bool active = true,
  }) => _mutate(
    operationId,
    StoreAction.catalog,
    'product',
    {
      'id': id,
      'name_ar': nameAr,
      'name_en': nameEn,
      'brand': brand,
      'description': description,
      'category': categoryId,
      'kind': kind,
      'active': active,
    },
    () async {
      if (!['simple', 'variants'].contains(kind)) {
        throw const StoreFailure('storeInvalidLine');
      }
      if (categoryId != null) await _one('store_categories', categoryId);
      final values = {
        'name_ar': _text(nameAr),
        'name_en': _text(nameEn, required: false),
        'brand': _text(brand, required: false),
        'description': _text(description, max: 2000, required: false),
        'category_id': categoryId,
        'kind': kind,
        'active': active ? 1 : 0,
        'updated_at': now,
      };
      final key = id ?? uuid.v4();
      if (id == null) {
        await _insert('store_products', {
          'id': key,
          'branch_id': branchId,
          'created_at': now,
          ...values,
        });
      } else {
        await _one('store_products', id);
        if (kind == 'simple' &&
            await _int('SELECT count(*) FROM store_skus WHERE product_id=?', [
                  id,
                ]) >
                1) {
          throw const StoreFailure('storeHasVariants');
        }
        await db.customStatement(
          'UPDATE store_products SET ${values.keys.map((k) => '$k=?').join(',')} WHERE id=? AND branch_id=?',
          [...values.values, id, branchId],
        );
      }
      return key;
    },
  );
  Future<String> saveSku({
    required String operationId,
    String? id,
    required String productId,
    required String code,
    String? barcode,
    Map<String, String> attributes = const {},
    required int priceMinor,
    int reorderPoint = 0,
    String unit = 'piece',
    bool active = true,
  }) => _mutate(
    operationId,
    StoreAction.catalog,
    'sku',
    {
      'id': id,
      'product': productId,
      'code': code,
      'barcode': barcode,
      'attributes': attributes,
      'price': priceMinor,
      'reorder': reorderPoint,
      'unit': unit,
      'active': active,
    },
    () async {
      final product = await _one('store_products', productId);
      if (!['piece', 'box', 'bottle', 'pack'].contains(unit)) {
        throw const StoreFailure('storeInvalidLine');
      }
      if (priceMinor < 0 ||
          priceMinor > 1000000000 ||
          reorderPoint < 0 ||
          reorderPoint > 1000000) {
        throw const StoreFailure('storeInvalidMoney');
      }
      final sku = _text(code, max: 80).toUpperCase(), bar = barcode?.trim();
      if (bar != null &&
          bar.isNotEmpty &&
          !RegExp(r'^[a-zA-Z0-9_.:/-]{3,100}$').hasMatch(bar)) {
        throw const StoreFailure('storeInvalidBarcode');
      }
      if (attributes.length > 8 ||
          attributes.entries.any(
            (e) =>
                e.key.trim().isEmpty ||
                e.key.length > 50 ||
                e.value.trim().isEmpty ||
                e.value.length > 100,
          )) {
        throw const StoreFailure('storeInvalidText');
      }
      final attr = canonicalStoreJson(
        product['kind'] == 'simple' ? <String, String>{} : attributes,
      );
      if (product['kind'] == 'variants' && attributes.isEmpty) {
        throw const StoreFailure('storeVariantRequired');
      }
      if (await _int(
            'SELECT count(*) FROM store_skus WHERE branch_id=? AND id<>? AND (code=? COLLATE NOCASE OR (?<>\'\' AND barcode=? COLLATE NOCASE))',
            [branchId, id ?? '', sku, bar ?? '', bar ?? ''],
          ) >
          0) {
        throw const StoreFailure('storeDuplicateSku');
      }
      final key = id ?? uuid.v4(),
          old = id == null ? null : await _one('store_skus', id);
      if (old != null &&
          old['unit'] != unit &&
          await _int(
                'SELECT count(*) FROM store_document_lines WHERE sku_id=?',
                [id!],
              ) >
              0) {
        throw const StoreFailure('storeUnitHistory');
      }
      if (old != null && old['product_id'] != productId) {
        throw const StoreFailure('storeInvalidLine');
      }
      final values = {
        'code': sku,
        'barcode': bar == null || bar.isEmpty ? null : bar,
        'attributes_json': attr,
        'price_minor': priceMinor,
        'reorder_point': reorderPoint,
        'unit': unit,
        'active': active ? 1 : 0,
        'updated_at': now,
      };
      if (id == null) {
        await _insert('store_skus', {
          'id': key,
          'branch_id': branchId,
          'product_id': productId,
          'created_at': now,
          ...values,
        });
      } else {
        await db.customStatement(
          'UPDATE store_skus SET ${values.keys.map((k) => '$k=?').join(',')} WHERE id=? AND branch_id=?',
          [...values.values, id, branchId],
        );
      }
      if (old == null || old['price_minor'] != priceMinor) {
        await _insert('store_price_history', {
          'id': uuid.v4(),
          'sku_id': key,
          'old_minor': old?['price_minor'],
          'new_minor': priceMinor,
          'actor_id': actorId,
          'at': now,
        });
      }
      return key;
    },
  );
  Future<String> saveParty({
    required String operationId,
    String? id,
    required String kind,
    required String name,
    String phone = '',
    String email = '',
    String address = '',
    String? memberId,
    bool active = true,
  }) => _mutate(
    operationId,
    kind == 'supplier' ? StoreAction.purchase : StoreAction.sell,
    'party',
    {
      'id': id,
      'kind': kind,
      'name': name,
      'phone': phone,
      'email': email,
      'address': address,
      'member': memberId,
      'active': active,
    },
    () async {
      if (!['supplier', 'customer'].contains(kind)) {
        throw const StoreFailure('storeInvalidLine');
      }
      if (memberId != null) await _one('members', memberId);
      final key = id ?? uuid.v4(),
          values = {
            'name': _text(name),
            'phone': _text(phone, max: 40, required: false),
            'email': _text(email, max: 160, required: false),
            'address': _text(address, max: 400, required: false),
            'member_id': memberId,
            'active': active ? 1 : 0,
            'updated_at': now,
          };
      if (id == null) {
        await _insert('store_parties', {
          'id': key,
          'branch_id': branchId,
          'kind': kind,
          'created_at': now,
          ...values,
        });
      } else {
        final old = await _one('store_parties', id);
        if (old['kind'] != kind) throw const StoreFailure('storeInvalidLine');
        await db.customStatement(
          'UPDATE store_parties SET ${values.keys.map((k) => '$k=?').join(',')} WHERE id=? AND branch_id=?',
          [...values.values, id, branchId],
        );
      }
      return key;
    },
  );
  Future<List<StoreRow>> categories() async {
    await authorize(StoreAction.read);
    return _read(
      'SELECT * FROM store_categories WHERE branch_id=? ORDER BY name',
      [branchId],
    );
  }

  Future<List<StoreRow>> products({
    String search = '',
    bool? active,
    String? id,
    int? limit,
  }) async {
    await authorize(StoreAction.read);
    return _read(
      '''SELECT p.*,c.name category_name,(SELECT count(*) FROM store_skus s WHERE s.product_id=p.id) sku_count,
      (SELECT MIN(price_minor) FROM store_skus s WHERE s.product_id=p.id) price_minor,
      (SELECT code FROM store_skus s WHERE s.product_id=p.id ORDER BY created_at LIMIT 1) code,
      (SELECT barcode FROM store_skus s WHERE s.product_id=p.id ORDER BY created_at LIMIT 1) barcode,
      (SELECT id FROM store_attachments a WHERE a.product_id=p.id ORDER BY at DESC LIMIT 1) image_id,
      COALESCE((SELECT SUM(b.quantity) FROM store_stock_balances b JOIN store_skus s ON s.id=b.sku_id JOIN store_locations l ON l.id=b.location_id
        WHERE s.product_id=p.id AND l.kind='main' AND b.condition='saleable'),0) main_quantity,
      COALESCE((SELECT SUM(b.quantity) FROM store_stock_balances b JOIN store_skus s ON s.id=b.sku_id JOIN store_locations l ON l.id=b.location_id
        WHERE s.product_id=p.id AND l.kind='retail' AND b.condition='saleable'),0) retail_quantity
      FROM store_products p LEFT JOIN store_categories c ON c.id=p.category_id
      WHERE p.branch_id=? AND (?=-1 OR p.active=?) AND (p.name_ar LIKE ? OR p.name_en LIKE ? OR p.brand LIKE ?
        OR EXISTS(SELECT 1 FROM store_skus s WHERE s.product_id=p.id AND (s.code LIKE ? OR s.barcode LIKE ?)))
      AND (?='' OR p.id=?) ORDER BY p.name_ar${limit == null ? '' : ' LIMIT ?'}''',
      [
        branchId,
        active == null
            ? -1
            : active
            ? 1
            : 0,
        active == true ? 1 : 0,
        ...List.filled(5, '%$search%'),
        id ?? '',
        id ?? '',
        ?limit,
      ],
    );
  }

  Future<List<StoreRow>> skus({
    String search = '',
    String? productId,
    bool activeOnly = false,
  }) async {
    final role = await authorize(StoreAction.read);
    final rows = await _read(
      '''SELECT s.*,p.name_ar,p.name_en,p.brand,p.description,p.active product_active,
      COALESCE((SELECT quantity FROM store_stock_balances b WHERE b.sku_id=s.id AND b.location_id=? AND b.condition='saleable'),0) main_quantity,
      COALESCE((SELECT quantity FROM store_stock_balances b WHERE b.sku_id=s.id AND b.location_id=? AND b.condition='saleable'),0) retail_quantity
      FROM store_skus s JOIN store_products p ON p.id=s.product_id WHERE s.branch_id=?
      AND (?='' OR s.product_id=?) AND (?=0 OR (s.active=1 AND p.active=1))
      AND (p.name_ar LIKE ? OR p.name_en LIKE ? OR s.code LIKE ? OR s.barcode LIKE ?) ORDER BY p.name_ar,s.code''',
      [
        mainLocation,
        retailLocation,
        branchId,
        productId ?? '',
        productId ?? '',
        activeOnly ? 1 : 0,
        ...List.filled(4, '%$search%'),
      ],
    );
    if (role == 'staff') {
      for (final row in rows) {
        row.remove('reference_cost_minor');
      }
    }
    return rows;
  }

  Future<List<StoreRow>> parties(
    String kind, {
    String search = '',
    String? id,
    int? limit,
  }) async {
    await authorize(
      kind == 'supplier' ? StoreAction.purchase : StoreAction.read,
    );
    return _read(
      '''SELECT p.*,
      COALESCE((SELECT SUM(d.total_minor) FROM store_documents d WHERE d.party_id=p.id AND d.kind IN ('sale','purchase')),0) total_minor,
      COALESCE((SELECT SUM(m.amount_minor) FROM store_valid_money_movements m JOIN store_documents d ON d.id=m.document_id WHERE d.party_id=p.id AND m.kind IN ('sale_collection','purchase_payment')),0) paid_minor,
      COALESCE((SELECT SUM(d.total_minor
        -COALESCE((SELECT SUM(m.amount_minor) FROM store_valid_money_movements m WHERE m.document_id=d.id AND m.kind IN ('sale_collection','purchase_payment')),0)
        -COALESCE((SELECT SUM(c.amount_minor) FROM store_credit_uses c WHERE c.document_id=d.id),0)
        -COALESCE((SELECT SUM(r.debt_settlement_minor) FROM store_documents r WHERE r.source_id=d.id),0))
        FROM store_documents d WHERE d.party_id=p.id AND d.kind IN ('sale','purchase')),0) outstanding_minor
      FROM store_parties p WHERE p.branch_id=? AND p.kind=?
      AND (?='' OR p.name LIKE ? OR COALESCE(p.phone,'') LIKE ? OR COALESCE(p.email,'') LIKE ?)
      AND (?='' OR p.id=?) ORDER BY p.name${limit == null ? '' : ' LIMIT ?'}''',
      [
        branchId,
        kind,
        search,
        ...List.filled(3, '%$search%'),
        id ?? '',
        id ?? '',
        ?limit,
      ],
    );
  }

  Future<List<StoreRow>> priceHistory(String skuId) async {
    await authorize(StoreAction.catalog);
    await _one('store_skus', skuId);
    return _read(
      'SELECT h.*,a.display_name actor_name FROM store_price_history h JOIN local_staff_accounts a ON a.id=h.actor_id WHERE sku_id=? ORDER BY at DESC',
      [skuId],
    );
  }

  Future<void> _party(String? id, String kind, {bool active = true}) async {
    if (id == null) return;
    final p = await _one('store_parties', id);
    if (p['kind'] != kind || (active && p['active'] != 1)) {
      throw const StoreFailure('storePartyRequired');
    }
  }

  Future<int> _number(String kind) => _int(
    'SELECT COALESCE(MAX(number),0)+1 FROM store_documents WHERE branch_id=? AND kind=?',
    [branchId, kind],
  );
  Future<void> _document(String id, String kind, StoreRow values) async =>
      _insert('store_documents', {
        'id': id,
        'branch_id': branchId,
        'kind': kind,
        'number': await _number(kind),
        'actor_id': actorId,
        'at': now,
        ...values,
      });
  Future<void> _stock(
    String doc,
    String sku,
    String location,
    int delta, {
    String condition = 'saleable',
  }) async {
    await _one('store_locations', location);
    if (!['saleable', 'quarantine'].contains(condition)) {
      throw const StoreFailure('storeInvalidLine');
    }
    if (delta == 0) return;
    await db.customStatement(
      '''INSERT INTO store_stock_balances(branch_id,location_id,sku_id,condition,quantity,revision)
      VALUES(?,?,?,?,0,0) ON CONFLICT DO NOTHING''',
      [branchId, location, sku, condition],
    );
    final old = await _int(
      'SELECT quantity FROM store_stock_balances WHERE location_id=? AND sku_id=? AND condition=?',
      [location, sku, condition],
    );
    if (old + delta < 0) throw const StoreFailure('storeInsufficientStock');
    await db.customStatement(
      'UPDATE store_stock_balances SET quantity=quantity+?,revision=revision+1 WHERE branch_id=? AND location_id=? AND sku_id=? AND condition=?',
      [delta, branchId, location, sku, condition],
    );
    await _insert('store_stock_movements', {
      'id': uuid.v4(),
      'branch_id': branchId,
      'location_id': location,
      'sku_id': sku,
      'document_id': doc,
      'condition': condition,
      'delta': delta,
      'actor_id': actorId,
      'at': now,
    });
  }

  static int _paymentTotal(Map<String, int> payments) {
    if (payments.keys.any((k) => !['cash', 'transfer', 'wallet'].contains(k)) ||
        payments.values.any((v) => v < 0 || v > 9000000000000)) {
      throw const StoreFailure('storeInvalidMoney');
    }
    return payments.values.fold(0, (a, b) => a + b);
  }

  Future<void> _money(
    String doc,
    String kind,
    Map<String, int> payments, {
    String reference = '',
  }) async {
    _paymentTotal(payments);
    for (final entry in payments.entries.where((e) => e.value > 0)) {
      await _insert('store_money_movements', {
        'id': uuid.v4(),
        'branch_id': branchId,
        'document_id': doc,
        'kind': kind,
        'amount_minor': entry.value,
        'method': entry.key,
        'reference': _text(reference, max: 500, required: false),
        'actor_id': actorId,
        'at': now,
      });
    }
  }

  Future<String> postInvoice({
    required String operationId,
    required bool purchase,
    required List<StoreLineInput> lines,
    StoreDiscount discount = const StoreDiscount(),
    String? partyId,
    String? dueDate,
    int shippingMinor = 0,
    Map<String, int> payments = const {},
    bool moneyConfirmed = false,
    int creditMinor = 0,
    String notes = '',
  }) => _mutate(
    operationId,
    purchase ? StoreAction.purchase : StoreAction.sell,
    purchase ? 'purchase' : 'sale',
    {
      'purchase': purchase,
      'lines': lines.map((e) => e.toJson()).toList(),
      'discount': discount.toJson(),
      'party': partyId,
      'due': dueDate,
      'shipping': shippingMinor,
      'payments': payments,
      'confirmed': moneyConfirmed,
      'credit': creditMinor,
      'notes': notes,
    },
    () async {
      final quote = StoreQuote(lines, discount), paid = _paymentTotal(payments);
      if ((paid > 0 && !moneyConfirmed) ||
          shippingMinor < 0 ||
          shippingMinor > 1000000000 ||
          (!purchase && shippingMinor != 0) ||
          creditMinor < 0) {
        throw const StoreFailure('storeConfirmMoney');
      }
      final total = quote.net + shippingMinor;
      if (paid + creditMinor > total) {
        throw const StoreFailure('storeOverpayment');
      }
      await _party(partyId, purchase ? 'supplier' : 'customer');
      if ((purchase || paid + creditMinor < total || creditMinor > 0) &&
          partyId == null) {
        throw const StoreFailure('storePartyRequired');
      }
      if (paid + creditMinor < total) {
        final due = DateTime.tryParse(dueDate ?? ''),
            today = BusinessClock().cairoDate(DateTime.now());
        if (due == null ||
            dueDate != due.toIso8601String().substring(0, 10) ||
            due.isBefore(today)) {
          throw const StoreFailure('storeDueRequired');
        }
      }
      final id = uuid.v4(),
          kind = purchase ? 'purchase' : 'sale',
          location = purchase ? mainLocation : retailLocation;
      await _document(id, kind, {
        'party_id': partyId,
        'location_id': location,
        'gross_minor': quote.gross,
        'line_discount_minor': quote.lineDiscount,
        'invoice_discount_minor': quote.invoiceDiscount,
        'discount_json': jsonEncode(discount.toJson()),
        'shipping_minor': shippingMinor,
        'total_minor': total,
        'due_date': paid + creditMinor < total ? dueDate : null,
        'notes': _text(notes, max: 2000, required: false),
      });
      for (final line in quote.lines) {
        final sku = await _one('store_skus', line.input.skuId),
            product = await _one('store_products', sku['product_id'] as String);
        if (sku['active'] != 1 || product['active'] != 1) {
          throw const StoreFailure('storeInactiveProduct');
        }
        if (!purchase && sku['price_minor'] != line.input.unitMinor) {
          throw const StoreFailure('storePriceChanged');
        }
        await _insert('store_document_lines', {
          'id': uuid.v4(),
          'document_id': id,
          'branch_id': branchId,
          'sku_id': sku['id'],
          'name_snapshot': product['name_ar'],
          'sku_snapshot': sku['code'],
          'attributes_snapshot': sku['attributes_json'],
          'quantity': line.input.quantity,
          'unit_minor': line.input.unitMinor,
          'line_discount_minor': line.lineDiscount,
          'invoice_discount_minor': line.invoiceDiscount,
          'discount_json': jsonEncode(line.input.discount.toJson()),
          'net_minor': line.net,
          'cost_minor': purchase
              ? line.net ~/ line.input.quantity
              : sku['reference_cost_minor'],
        });
        await _stock(
          id,
          sku['id'] as String,
          location,
          line.input.quantity * (purchase ? 1 : -1),
        );
        if (purchase) {
          await db.customStatement(
            'UPDATE store_skus SET reference_cost_minor=?,updated_at=? WHERE id=? AND branch_id=?',
            [line.net ~/ line.input.quantity, now, sku['id'], branchId],
          );
        }
      }
      await _money(
        id,
        purchase ? 'purchase_payment' : 'sale_collection',
        payments,
      );
      if (creditMinor > 0) await _consumeCredit(id, partyId!, creditMinor);
      return id;
    },
  );
  Future<int> balance(String id) async {
    await authorize(StoreAction.read);
    final doc = await _one('store_documents', id);
    if (doc['kind'] == 'purchase') await authorize(StoreAction.purchase);
    return _balance(id);
  }

  Future<int> _balance(String id) async => _int(
    '''SELECT CASE WHEN d.kind IN ('sale','purchase') THEN d.total_minor
      -COALESCE((SELECT SUM(amount_minor) FROM store_valid_money_movements m WHERE m.document_id=d.id AND m.kind IN ('sale_collection','purchase_payment')),0)
      -COALESCE((SELECT SUM(amount_minor) FROM store_credit_uses c WHERE c.document_id=d.id),0)
      -COALESCE((SELECT SUM(debt_settlement_minor) FROM store_documents r WHERE r.source_id=d.id),0) ELSE 0 END
      FROM store_documents d WHERE d.id=? AND d.branch_id=?''',
    [id, branchId],
  );
  Future<int> availableCredit(String partyId) async {
    final p = await _one('store_parties', partyId);
    await authorize(
      p['kind'] == 'supplier' ? StoreAction.purchase : StoreAction.read,
    );
    return _int(
      '''SELECT COALESCE(SUM(c.amount_minor-COALESCE((SELECT SUM(u.amount_minor) FROM store_credit_uses u WHERE u.credit_id=c.id),0)),0)
      FROM store_credits c WHERE c.party_id=? AND c.branch_id=?''',
      [partyId, branchId],
    );
  }

  Future<void> _consumeCredit(String doc, String party, int amount) async {
    if (amount > await availableCredit(party)) {
      throw const StoreFailure('storeInsufficientCredit');
    }
    final credits = await _read(
      '''SELECT c.*,c.amount_minor-COALESCE((SELECT SUM(u.amount_minor) FROM store_credit_uses u WHERE u.credit_id=c.id),0) remaining
      FROM store_credits c WHERE c.party_id=? AND c.branch_id=? ORDER BY c.at,c.id''',
      [party, branchId],
    );
    var left = amount;
    for (final c in credits) {
      final remaining = c['remaining'] as int,
          use = left < remaining ? left : remaining;
      if (use <= 0) continue;
      await _insert('store_credit_uses', {
        'id': uuid.v4(),
        'credit_id': c['id'],
        'document_id': doc,
        'amount_minor': use,
        'actor_id': actorId,
        'at': now,
      });
      left -= use;
      if (left == 0) break;
    }
  }

  Future<String> settle({
    required String operationId,
    required String documentId,
    required Map<String, int> payments,
    required bool moneyConfirmed,
    int creditMinor = 0,
    String reference = '',
  }) => _mutate(
    operationId,
    StoreAction.collect,
    'settle',
    {
      'document': documentId,
      'payments': payments,
      'confirmed': moneyConfirmed,
      'credit': creditMinor,
      'reference': reference,
    },
    () async {
      final doc = await _one('store_documents', documentId),
          purchase = doc['kind'] == 'purchase';
      if (purchase) await authorize(StoreAction.purchase, write: true);
      if (!['sale', 'purchase'].contains(doc['kind'])) {
        throw const StoreFailure('storeInvalidLine');
      }
      final total = _paymentTotal(payments);
      if ((total > 0 && !moneyConfirmed) ||
          creditMinor < 0 ||
          total + creditMinor <= 0) {
        throw const StoreFailure('storeConfirmMoney');
      }
      if (total + creditMinor > await _balance(documentId)) {
        throw const StoreFailure('storeOverpayment');
      }
      await _money(
        documentId,
        purchase ? 'purchase_payment' : 'sale_collection',
        payments,
        reference: reference,
      );
      if (creditMinor > 0) {
        if (doc['party_id'] == null) {
          throw const StoreFailure('storePartyRequired');
        }
        await _consumeCredit(
          documentId,
          doc['party_id'] as String,
          creditMinor,
        );
      }
      return documentId;
    },
  );
  Future<String> reversePayment({
    required String operationId,
    required String movementId,
    required String dueDate,
    required String reason,
  }) => _mutate(
    operationId,
    StoreAction.returns,
    'reverse_payment',
    {'movement': movementId, 'due': dueDate, 'reason': reason},
    () async {
      final movement = await _one('store_money_movements', movementId),
          doc = await _one(
            'store_documents',
            movement['document_id'] as String,
          );
      if (!['sale_collection', 'purchase_payment'].contains(movement['kind']) ||
          doc['party_id'] == null ||
          await _int('SELECT count(*) FROM store_documents WHERE source_id=?', [
                doc['id']!,
              ]) >
              0) {
        throw const StoreFailure('storeCannotReverse');
      }
      if (await _int(
            'SELECT count(*) FROM store_money_reversals WHERE movement_id=?',
            [movementId],
          ) >
          0) {
        throw const StoreFailure('storeAlreadyReversed');
      }
      final date = DateTime.tryParse(dueDate),
          today = BusinessClock().cairoDate(DateTime.now());
      if (date == null ||
          dueDate != date.toIso8601String().substring(0, 10) ||
          date.isBefore(today)) {
        throw const StoreFailure('storeDueRequired');
      }
      await _insert('store_money_reversals', {
        'id': uuid.v4(),
        'branch_id': branchId,
        'movement_id': movementId,
        'reason': _text(reason, max: 2000),
        'due_date': dueDate,
        'actor_id': actorId,
        'at': now,
      });
      return doc['id'] as String;
    },
  );

  Future<String> postReturn({
    required String operationId,
    required String sourceId,
    required Map<String, int> quantities,
    bool damaged = false,
    String? locationId,
    required int debtMinor,
    required int creditMinor,
    required Map<String, int> refunds,
    required bool moneyConfirmed,
    required String reason,
  }) => _mutate(
    operationId,
    StoreAction.returns,
    'return',
    {
      'source': sourceId,
      'quantities': quantities,
      'damaged': damaged,
      'location': locationId,
      'debt': debtMinor,
      'credit': creditMinor,
      'refunds': refunds,
      'confirmed': moneyConfirmed,
      'reason': reason,
    },
    () async {
      final source = await _one('store_documents', sourceId),
          purchase = source['kind'] == 'purchase';
      if (!['sale', 'purchase'].contains(source['kind']) ||
          quantities.isEmpty ||
          quantities.length > 250) {
        throw const StoreFailure('storeInvalidLine');
      }
      final cash = _paymentTotal(refunds);
      if (debtMinor < 0 || creditMinor < 0 || (cash > 0 && !moneyConfirmed)) {
        throw const StoreFailure('storeConfirmMoney');
      }
      if (creditMinor > 0 && source['party_id'] == null) {
        throw const StoreFailure('storePartyRequired');
      }
      final rows = <StoreRow>[];
      var total = 0;
      for (final item in quantities.entries) {
        final line = (await _read(
          'SELECT * FROM store_document_lines WHERE id=? AND document_id=? AND branch_id=?',
          [item.key, sourceId, branchId],
        ));
        if (line.isEmpty) throw const StoreFailure('storeNotFound');
        final l = line.single;
        final returned = await _int(
          'SELECT COALESCE(SUM(quantity),0) FROM store_document_lines WHERE source_line_id=?',
          [item.key],
        );
        final value = returnValue(
          originalNet: l['net_minor'] as int,
          sold: l['quantity'] as int,
          returned: returned,
          quantity: item.value,
        );
        rows.add({...l, 'return_quantity': item.value, 'return_net': value});
        total += value;
      }
      if (cash + debtMinor + creditMinor != total) {
        throw const StoreFailure('storeReturnSettlement');
      }
      final remaining = await _balance(sourceId);
      if (debtMinor > remaining) throw const StoreFailure('storeOverpayment');
      final backed = await _int(
        '''SELECT
      COALESCE((SELECT SUM(amount_minor) FROM store_valid_money_movements WHERE document_id=? AND kind IN ('sale_collection','purchase_payment')),0)
      +COALESCE((SELECT SUM(amount_minor) FROM store_credit_uses WHERE document_id=?),0)
      -COALESCE((SELECT SUM(cash_settlement_minor+credit_settlement_minor) FROM store_documents WHERE source_id=?),0)''',
        [sourceId, sourceId, sourceId],
      );
      // A refund paid from a credit-funded invoice may only go back to credit:
      // money refunds are limited to actual monetary receipts, less previous cash.
      final cashBacked = await _int(
        '''SELECT COALESCE((SELECT SUM(amount_minor) FROM store_valid_money_movements
      WHERE document_id=? AND kind IN ('sale_collection','purchase_payment')),0)
      -COALESCE((SELECT SUM(cash_settlement_minor) FROM store_documents WHERE source_id=?),0)''',
        [sourceId, sourceId],
      );
      if (cash + creditMinor > backed || cash > cashBacked) {
        throw const StoreFailure('storeReturnSettlement');
      }
      final id = uuid.v4(),
          location = locationId ?? (purchase ? mainLocation : retailLocation);
      if (!purchase && location != retailLocation) {
        throw const StoreFailure('storeInvalidLine');
      }
      await _one('store_locations', location);
      await _document(id, purchase ? 'purchase_return' : 'sale_return', {
        'source_id': sourceId,
        'party_id': source['party_id'],
        'location_id': location,
        'total_minor': total,
        'gross_minor': total,
        'cash_settlement_minor': cash,
        'debt_settlement_minor': debtMinor,
        'credit_settlement_minor': creditMinor,
        'notes': _text(reason, max: 2000),
      });
      for (final l in rows) {
        await _insert('store_document_lines', {
          'id': uuid.v4(),
          'document_id': id,
          'branch_id': branchId,
          'sku_id': l['sku_id'],
          'source_line_id': l['id'],
          'name_snapshot': l['name_snapshot'],
          'sku_snapshot': l['sku_snapshot'],
          'attributes_snapshot': l['attributes_snapshot'],
          'quantity': l['return_quantity'],
          'unit_minor': l['unit_minor'],
          'net_minor': l['return_net'],
          'cost_minor': l['cost_minor'],
          'condition': damaged ? 'quarantine' : 'saleable',
        });
        await _stock(
          id,
          l['sku_id'] as String,
          location,
          (l['return_quantity'] as int) * (purchase ? -1 : 1),
          condition: damaged ? 'quarantine' : 'saleable',
        );
      }
      await _money(
        id,
        purchase ? 'supplier_refund' : 'customer_refund',
        refunds,
      );
      if (creditMinor > 0) {
        await _insert('store_credits', {
          'id': uuid.v4(),
          'branch_id': branchId,
          'party_id': source['party_id'],
          'return_id': id,
          'amount_minor': creditMinor,
          'at': now,
        });
      }
      return id;
    },
  );
  Future<String> transfer({
    required String operationId,
    required String from,
    required String to,
    required Map<String, int> quantities,
    String condition = 'saleable',
    String notes = '',
  }) => _mutate(
    operationId,
    StoreAction.inventory,
    'transfer',
    {
      'from': from,
      'to': to,
      'quantities': quantities,
      'condition': condition,
      'notes': notes,
    },
    () async {
      if (from == to || quantities.isEmpty || quantities.length > 250) {
        throw const StoreFailure('storeInvalidLine');
      }
      await _one('store_locations', from);
      await _one('store_locations', to);
      final id = uuid.v4();
      await _document(id, 'transfer', {
        'location_id': from,
        'destination_id': to,
        'notes': _text(notes, max: 2000, required: false),
      });
      for (final entry in quantities.entries) {
        if (entry.value <= 0 || entry.value > 1000000) {
          throw const StoreFailure('storeInvalidLine');
        }
        final sku = await _one('store_skus', entry.key),
            p = await _one('store_products', sku['product_id'] as String);
        await _insert('store_document_lines', {
          'id': uuid.v4(),
          'document_id': id,
          'branch_id': branchId,
          'sku_id': entry.key,
          'name_snapshot': p['name_ar'],
          'sku_snapshot': sku['code'],
          'attributes_snapshot': sku['attributes_json'],
          'quantity': entry.value,
          'condition': condition,
        });
        await _stock(id, entry.key, from, -entry.value, condition: condition);
        await _stock(id, entry.key, to, entry.value, condition: condition);
      }
      return id;
    },
  );
  Future<String> approveCount({
    required String operationId,
    required String locationId,
    required String skuId,
    required int expectedRevision,
    required int actualQuantity,
    required String reason,
    String condition = 'saleable',
  }) => _mutate(
    operationId,
    StoreAction.count,
    'count',
    {
      'location': locationId,
      'sku': skuId,
      'revision': expectedRevision,
      'actual': actualQuantity,
      'reason': reason,
      'condition': condition,
    },
    () async {
      if (actualQuantity < 0 || actualQuantity > 1000000) {
        throw const StoreFailure('storeInvalidLine');
      }
      await _one('store_locations', locationId);
      final sku = await _one('store_skus', skuId),
          p = await _one('store_products', sku['product_id'] as String);
      final b = await _read(
        'SELECT * FROM store_stock_balances WHERE location_id=? AND sku_id=? AND condition=?',
        [locationId, skuId, condition],
      );
      final previous = b.isEmpty ? 0 : b.single['quantity'] as int,
          revision = b.isEmpty ? 0 : b.single['revision'] as int;
      if (revision != expectedRevision) {
        throw const StoreFailure('storeCountChanged');
      }
      final id = uuid.v4();
      await _document(id, 'count', {
        'location_id': locationId,
        'notes': _text(reason, max: 2000),
      });
      await _insert('store_document_lines', {
        'id': uuid.v4(),
        'document_id': id,
        'branch_id': branchId,
        'sku_id': skuId,
        'name_snapshot': p['name_ar'],
        'sku_snapshot': sku['code'],
        'attributes_snapshot': sku['attributes_json'],
        'quantity': (actualQuantity - previous).abs() == 0
            ? 1
            : (actualQuantity - previous).abs(),
        'condition': condition,
        'expected_quantity': previous,
        'actual_quantity': actualQuantity,
      });
      await _stock(
        id,
        skuId,
        locationId,
        actualQuantity - previous,
        condition: condition,
      );
      return id;
    },
  );
  Future<List<StoreRow>> stock({String search = ''}) async {
    await authorize(StoreAction.inventory);
    return _read(
      '''SELECT s.id sku_id,s.code,p.name_ar,p.category_id,s.reorder_point,l.id location_id,l.kind location,
      COALESCE(b.condition,'saleable') condition,COALESCE(b.quantity,0) quantity,COALESCE(b.revision,0) revision
      FROM store_skus s JOIN store_products p ON p.id=s.product_id JOIN store_locations l ON l.branch_id=s.branch_id
      LEFT JOIN store_stock_balances b ON b.sku_id=s.id AND b.location_id=l.id WHERE s.branch_id=?
      AND (s.code LIKE ? OR p.name_ar LIKE ?) ORDER BY p.name_ar,l.kind''',
      [branchId, '%$search%', '%$search%'],
    );
  }

  Future<List<StoreRow>> documents({
    String? kind,
    String search = '',
    String? partyId,
    DateTime? start,
    DateTime? end,
    int? limit,
  }) async {
    await authorize(kind == 'sale' ? StoreAction.read : StoreAction.reports);
    final rows = await _read(
      '''SELECT d.*,p.name party_name,a.display_name actor_name,
      COALESCE((SELECT SUM(amount_minor) FROM store_valid_money_movements m WHERE m.document_id=d.id AND m.kind IN ('sale_collection','purchase_payment')),0) paid_minor,
      (SELECT GROUP_CONCAT(DISTINCT method) FROM store_valid_money_movements m WHERE m.document_id=d.id) methods,
      COALESCE((SELECT SUM(quantity) FROM store_document_lines l WHERE l.document_id=d.id),0) sold_quantity,
      COALESCE((SELECT SUM(l.quantity) FROM store_document_lines l JOIN store_documents r ON r.id=l.document_id WHERE r.source_id=d.id),0) returned_quantity,
      d.total_minor-COALESCE((SELECT SUM(amount_minor) FROM store_valid_money_movements m WHERE m.document_id=d.id AND m.kind IN ('sale_collection','purchase_payment')),0)
      -COALESCE((SELECT SUM(amount_minor) FROM store_credit_uses c WHERE c.document_id=d.id),0)
      -COALESCE((SELECT SUM(debt_settlement_minor) FROM store_documents r WHERE r.source_id=d.id),0) outstanding
      FROM store_documents d LEFT JOIN store_parties p ON p.id=d.party_id JOIN local_staff_accounts a ON a.id=d.actor_id
      WHERE d.branch_id=? AND (?='' OR d.kind=?) AND (?='' OR d.party_id=?)
      AND (CAST(d.number AS TEXT) LIKE ? OR p.name LIKE ? OR d.notes LIKE ?) AND d.at>=? AND d.at<?
      ORDER BY d.at DESC,d.number DESC${limit == null ? '' : ' LIMIT ?'}''',
      [
        branchId,
        kind ?? '',
        kind ?? '',
        partyId ?? '',
        partyId ?? '',
        ...List.filled(3, '%$search%'),
        start == null ? 0 : start.millisecondsSinceEpoch ~/ 1000,
        end == null ? 99999999999 : end.millisecondsSinceEpoch ~/ 1000,
        ?limit,
      ],
    );
    for (final row in rows) {
      row['status'] = (row['returned_quantity'] as int) > 0
          ? ((row['returned_quantity'] as int) >= (row['sold_quantity'] as int)
                ? 'returned'
                : 'partial_return')
          : row['outstanding'] == 0
          ? 'paid'
          : row['outstanding'] == row['total_minor']
          ? 'credit'
          : 'partial';
    }
    return rows;
  }

  Future<StoreRow> details(String id) async {
    await authorize(StoreAction.read);
    final doc = await _one('store_documents', id);
    if (doc['kind'] != 'sale') await authorize(StoreAction.reports);
    final result = await _snapshot(id, '');
    if ((await authorize(StoreAction.read)) == 'staff') {
      for (final l in result['lines'] as List<StoreRow>) {
        l.remove('cost_minor');
      }
    }
    return {
      ...result,
      'branch_name': (await _read('SELECT name FROM branches WHERE id=?', [
        branchId,
      ])).single['name'],
      'outstanding': await _balance(id),
      'returns': await _read(
        'SELECT * FROM store_documents WHERE source_id=? AND branch_id=?',
        [id, branchId],
      ),
      'attachments': await _read(
        'SELECT * FROM store_attachments WHERE document_id=? AND branch_id=?',
        [id, branchId],
      ),
      'current_due': (await _read(
        'SELECT due_date FROM store_invoice_due WHERE id=?',
        [id],
      )).single['due_date'],
      'actor_name': (await _read(
        'SELECT display_name FROM local_staff_accounts WHERE id=?',
        [doc['actor_id']!],
      )).single['display_name'],
      'party_name': doc['party_id'] == null
          ? null
          : (await _one('store_parties', doc['party_id'] as String))['name'],
    };
  }

  Future<List<StoreRow>> ledgerCheck() async {
    await authorize(StoreAction.reports);
    return _read(
      '''SELECT b.* FROM store_stock_balances b WHERE b.branch_id=? AND b.quantity<>
      COALESCE((SELECT SUM(m.delta) FROM store_stock_movements m WHERE m.location_id=b.location_id AND m.sku_id=b.sku_id AND m.condition=b.condition),0)''',
      [branchId],
    );
  }
}
