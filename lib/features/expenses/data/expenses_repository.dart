import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../data/local/app_database.dart';
import '../../../data/local/outbox_sequence_allocator.dart';
import '../../../security/app_permission_catalog.dart';
import '../../branches/domain/branch_authorization_service.dart';

class ExpenseFailure implements Exception {
  const ExpenseFailure(this.key);
  final String key;
}

class ExpenseRecord {
  const ExpenseRecord({
    required this.id,
    required this.branchId,
    required this.description,
    required this.amountMinor,
    required this.method,
    required this.expenseAt,
    required this.createdBy,
    required this.createdAt,
    required this.updatedBy,
    required this.updatedAt,
    required this.rowVersion,
    this.notes,
    this.voidedAt,
    this.voidedBy,
    this.voidReason,
    this.staffName,
    this.updatedByName,
    this.voidedByName,
  });

  final String id, branchId, description, method, createdBy, updatedBy;
  final int amountMinor, rowVersion;
  final DateTime expenseAt, createdAt, updatedAt;
  final String? notes,
      voidedBy,
      voidReason,
      staffName,
      updatedByName,
      voidedByName;
  final DateTime? voidedAt;
  bool get isVoided => voidedAt != null;

  factory ExpenseRecord.fromRow(Map<String, Object?> row) => ExpenseRecord(
    id: row['id']! as String,
    branchId: row['branch_id']! as String,
    description: row['description']! as String,
    amountMinor: row['amount_minor']! as int,
    method: row['method']! as String,
    expenseAt: _date(row['expense_at']),
    createdBy: row['created_by']! as String,
    createdAt: _date(row['created_at']),
    updatedBy: row['updated_by']! as String,
    updatedAt: _date(row['updated_at']),
    rowVersion: row['row_version']! as int,
    notes: row['notes'] as String?,
    voidedAt: row['voided_at'] == null ? null : _date(row['voided_at']),
    voidedBy: row['voided_by'] as String?,
    voidReason: row['void_reason'] as String?,
    staffName: row['staff_name'] as String?,
    updatedByName: row['updated_by_name'] as String?,
    voidedByName: row['voided_by_name'] as String?,
  );

  static DateTime _date(Object? value) =>
      DateTime.fromMillisecondsSinceEpoch(value! as int, isUtc: true);
}

class ExpensePage {
  const ExpensePage({
    required this.rows,
    required this.count,
    required this.totalMinor,
    required this.cashMinor,
    required this.transferMinor,
  });
  final List<ExpenseRecord> rows;
  final int count, totalMinor, cashMinor, transferMinor;
}

/// Authenticated, branch-scoped offline expense ledger. The mutation, audit
/// record and sync outbox event commit in one SQLite transaction.
class ExpensesRepository {
  ExpensesRepository(this.db, {required this.branchId, required this.actorId});
  final AppDatabase db;
  final String branchId, actorId;
  static const _uuid = Uuid();

  Future<void> _authorize(String permission, {bool write = false}) async {
    try {
      await BranchAuthorizationService(
        db,
      ).requireAccess(userId: actorId, branchId: branchId, write: write);
      await PermissionAuthorizationService(db).require(actorId, permission);
    } on StateError {
      throw const ExpenseFailure('expensePermissionDenied');
    }
  }

  Future<ExpensePage> list({
    String search = '',
    String status = 'active',
    String method = '',
    DateTime? startUtc,
    DateTime? endUtcExclusive,
    int page = 0,
    int pageSize = 5,
  }) async {
    await _authorize(AppPermissionCatalog.expensesView);
    if (page < 0 || !const [5, 10, 25, 50].contains(pageSize)) {
      throw const ExpenseFailure('expenseInvalidPage');
    }
    if (!const ['', 'active', 'voided'].contains(status) ||
        !const ['', 'cash', 'transfer'].contains(method) ||
        ((startUtc == null) != (endUtcExclusive == null)) ||
        (startUtc != null && !endUtcExclusive!.isAfter(startUtc))) {
      throw const ExpenseFailure('expenseInvalidFilter');
    }
    final where = <String>['e.branch_id = ?'];
    final variables = <Variable<Object>>[Variable.withString(branchId)];
    if (status == 'active') where.add('e.voided_at IS NULL');
    if (status == 'voided') where.add('e.voided_at IS NOT NULL');
    if (method.isNotEmpty) {
      where.add('e.method = ?');
      variables.add(Variable.withString(method));
    }
    if (startUtc != null) {
      where.add('e.expense_at >= ? AND e.expense_at < ?');
      variables
        ..add(Variable<int>(startUtc.toUtc().millisecondsSinceEpoch))
        ..add(Variable<int>(endUtcExclusive!.toUtc().millisecondsSinceEpoch));
    }
    final normalized = _normalizeSearch(search);
    if (normalized.isNotEmpty) {
      where.add('''instr(lower(e.description || ' ' || coalesce(e.notes,'')
        || ' ' || e.method || ' ' || coalesce(u.display_name,'')), ?) > 0''');
      variables.add(Variable.withString(normalized));
    }
    final clause = where.join(' AND ');
    final summary = await db.customSelect('''SELECT count(*) AS row_count,
            coalesce(sum(CASE WHEN e.voided_at IS NULL THEN e.amount_minor ELSE 0 END),0) total_minor,
            coalesce(sum(CASE WHEN e.voided_at IS NULL AND e.method='cash' THEN e.amount_minor ELSE 0 END),0) cash_minor,
            coalesce(sum(CASE WHEN e.voided_at IS NULL AND e.method='transfer' THEN e.amount_minor ELSE 0 END),0) transfer_minor
          FROM expenses e LEFT JOIN local_staff_accounts u ON u.id=e.created_by
          WHERE $clause''', variables: variables).getSingle();
    final rows = await db
        .customSelect(
          '''SELECT e.*,u.display_name staff_name,uu.display_name updated_by_name,
            vu.display_name voided_by_name
          FROM expenses e
          LEFT JOIN local_staff_accounts u ON u.id=e.created_by
          LEFT JOIN local_staff_accounts uu ON uu.id=e.updated_by
          LEFT JOIN local_staff_accounts vu ON vu.id=e.voided_by
          WHERE $clause ORDER BY e.expense_at DESC,e.id
          LIMIT ? OFFSET ?''',
          variables: [
            ...variables,
            Variable<int>(pageSize),
            Variable<int>(page * pageSize),
          ],
        )
        .get();
    return ExpensePage(
      rows: rows.map((row) => ExpenseRecord.fromRow(row.data)).toList(),
      count: summary.read<int>('row_count'),
      totalMinor: summary.read<int>('total_minor'),
      cashMinor: summary.read<int>('cash_minor'),
      transferMinor: summary.read<int>('transfer_minor'),
    );
  }

  Future<ExpenseRecord> details(String id) async {
    await _authorize(AppPermissionCatalog.expensesView);
    final row = await _read(id);
    if (row == null) throw const ExpenseFailure('expenseNotFound');
    return ExpenseRecord.fromRow(row);
  }

  Future<String> create({
    required String idempotencyKey,
    required String description,
    required int amountMinor,
    required String method,
    required DateTime expenseAt,
    String? notes,
  }) => db.transaction(() async {
    await _authorize(AppPermissionCatalog.expensesCreate, write: true);
    final input = _validate(
      description: description,
      amountMinor: amountMinor,
      method: method,
      expenseAt: expenseAt,
      notes: notes,
    );
    final existing = await _read(idempotencyKey);
    if (existing != null) {
      final same =
          existing['description'] == input.description &&
          existing['amount_minor'] == input.amountMinor &&
          existing['method'] == input.method &&
          existing['expense_at'] == input.expenseAt.millisecondsSinceEpoch &&
          existing['notes'] == input.notes;
      if (same) return idempotencyKey;
      throw const ExpenseFailure('expenseIdempotencyConflict');
    }
    final now = DateTime.now().toUtc();
    await db.customStatement(
      '''INSERT INTO expenses(id,branch_id,description,amount_minor,method,
        expense_at,notes,created_by,created_at,updated_by,updated_at,row_version)
        VALUES(?,?,?,?,?,?,?,?,?,?,?,1)''',
      [
        idempotencyKey,
        branchId,
        input.description,
        input.amountMinor,
        input.method,
        input.expenseAt.millisecondsSinceEpoch,
        input.notes,
        actorId,
        now.millisecondsSinceEpoch,
        actorId,
        now.millisecondsSinceEpoch,
      ],
    );
    final next = await _read(idempotencyKey);
    await _record(
      id: idempotencyKey,
      action: 'create',
      prior: null,
      next: next,
      at: now,
    );
    return idempotencyKey;
  });

  Future<void> update({
    required String id,
    required int expectedVersion,
    required String description,
    required int amountMinor,
    required String method,
    required DateTime expenseAt,
    String? notes,
  }) => db.transaction(() async {
    await _authorize(AppPermissionCatalog.expensesEdit, write: true);
    final input = _validate(
      description: description,
      amountMinor: amountMinor,
      method: method,
      expenseAt: expenseAt,
      notes: notes,
    );
    final prior = await _read(id);
    if (prior == null) throw const ExpenseFailure('expenseNotFound');
    if (prior['voided_at'] != null) {
      throw const ExpenseFailure('expenseAlreadyVoided');
    }
    if (prior['row_version'] != expectedVersion) {
      throw const ExpenseFailure('expenseConflict');
    }
    final now = DateTime.now().toUtc();
    final changed = await db.customUpdate(
      '''UPDATE expenses SET description=?,amount_minor=?,method=?,expense_at=?,
        notes=?,updated_by=?,updated_at=?,row_version=row_version+1
        WHERE id=? AND branch_id=? AND row_version=? AND voided_at IS NULL''',
      variables: [
        Variable.withString(input.description),
        Variable<int>(input.amountMinor),
        Variable.withString(input.method),
        Variable<int>(input.expenseAt.millisecondsSinceEpoch),
        Variable.withString(input.notes ?? ''),
        Variable.withString(actorId),
        Variable<int>(now.millisecondsSinceEpoch),
        Variable.withString(id),
        Variable.withString(branchId),
        Variable<int>(expectedVersion),
      ],
      updates: const {},
    );
    if (changed != 1) throw const ExpenseFailure('expenseConflict');
    final next = await _read(id);
    await _record(id: id, action: 'update', prior: prior, next: next, at: now);
  });

  /// Financial delete is a soft void. The row stays immutable and excluded
  /// from totals, while its audit trail remains available for review.
  Future<void> voidExpense({required String id, required String reason}) =>
      db.transaction(() async {
        await _authorize(AppPermissionCatalog.expensesDelete, write: true);
        final trimmed = reason.trim();
        if (trimmed.isEmpty || trimmed.length > 240) {
          throw const ExpenseFailure('expenseInvalidVoidReason');
        }
        final prior = await _read(id);
        if (prior == null) throw const ExpenseFailure('expenseNotFound');
        if (prior['voided_at'] != null) {
          throw const ExpenseFailure('expenseAlreadyVoided');
        }
        final now = DateTime.now().toUtc();
        await db.customStatement(
          '''UPDATE expenses SET voided_at=?,voided_by=?,void_reason=?,
            updated_at=?,updated_by=?,row_version=row_version+1
            WHERE id=? AND branch_id=? AND voided_at IS NULL''',
          [
            now.millisecondsSinceEpoch,
            actorId,
            trimmed,
            now.millisecondsSinceEpoch,
            actorId,
            id,
            branchId,
          ],
        );
        final next = await _read(id);
        await _record(
          id: id,
          action: 'void',
          prior: prior,
          next: next,
          at: now,
        );
      });

  Future<Map<String, Object?>?> _read(String id) async =>
      (await db
              .customSelect(
                '''SELECT e.*,u.display_name staff_name,uu.display_name updated_by_name,
              vu.display_name voided_by_name
            FROM expenses e
            LEFT JOIN local_staff_accounts u ON u.id=e.created_by
            LEFT JOIN local_staff_accounts uu ON uu.id=e.updated_by
            LEFT JOIN local_staff_accounts vu ON vu.id=e.voided_by
            WHERE e.id=? AND e.branch_id=?''',
                variables: [
                  Variable.withString(id),
                  Variable.withString(branchId),
                ],
              )
              .getSingleOrNull())
          ?.data;

  Future<void> _record({
    required String id,
    required String action,
    required Map<String, Object?>? prior,
    required Map<String, Object?>? next,
    required DateTime at,
  }) async {
    final operation = 'expenses.$action';
    final operationId = _uuid.v4();
    final sequence = await allocateOutboxSequence(db);
    final payload = jsonEncode({
      'version': 1,
      'operation_id': operationId,
      'actor_id': actorId,
      'branch_id': branchId,
      'entity_id': id,
      'entity_type': 'expense',
      'action': action,
      'occurred_at': at.toIso8601String(),
      'prior': prior,
      'next': next,
    });
    await db.customStatement(
      '''INSERT INTO audit_logs(id,branch_id,actor_id,action,entity_type,entity_id,
        prior_state_json,next_state_json,at) VALUES(?,?,?,?,?,?,?,?,?)''',
      [
        _uuid.v4(),
        branchId,
        actorId,
        operation,
        'expense',
        id,
        prior == null ? null : jsonEncode(prior),
        jsonEncode(next),
        at.millisecondsSinceEpoch,
      ],
    );
    await db.customStatement(
      '''INSERT INTO sync_outbox(operation_id,branch_id,entity_id,operation_type,
        payload_version,payload_json,payload_hash,sequence,created_at)
        VALUES(?,?,?,?,1,?,?,?,?)''',
      [
        operationId,
        branchId,
        id,
        operation,
        payload,
        sha256.convert(utf8.encode(payload)).toString(),
        sequence,
        at.millisecondsSinceEpoch,
      ],
    );
  }

  static _ExpenseInput _validate({
    required String description,
    required int amountMinor,
    required String method,
    required DateTime expenseAt,
    String? notes,
  }) {
    final name = description.trim();
    final note = notes?.trim();
    if (name.isEmpty ||
        name.length > 180 ||
        (note != null && note.length > 1000)) {
      throw const ExpenseFailure('expenseInvalidDescription');
    }
    if (amountMinor <= 0 || amountMinor > 9000000000000000) {
      throw const ExpenseFailure('expenseInvalidAmount');
    }
    if (!const {'cash', 'transfer'}.contains(method)) {
      throw const ExpenseFailure('expenseInvalidMethod');
    }
    if (expenseAt.isAfter(
      DateTime.now().toUtc().add(const Duration(minutes: 1)),
    )) {
      throw const ExpenseFailure('expenseFutureDate');
    }
    return _ExpenseInput(
      name,
      amountMinor,
      method,
      expenseAt.toUtc(),
      note == null || note.isEmpty ? null : note,
    );
  }

  static String _normalizeSearch(String value) {
    var normalized = value.trim().toLowerCase();
    for (var i = 0; i < 10; i++) {
      normalized = normalized
          .replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i')
          .replaceAll('۰۱۲۳۴۵۶۷۸۹'[i], '$i');
    }
    return normalized;
  }
}

class _ExpenseInput {
  const _ExpenseInput(
    this.description,
    this.amountMinor,
    this.method,
    this.expenseAt,
    this.notes,
  );
  final String description, method;
  final int amountMinor;
  final DateTime expenseAt;
  final String? notes;
}
