import 'package:drift/drift.dart';

import '../../../data/local/app_database.dart';

/// Applies role and branch grants together. UI visibility is not an authority.
class BranchAuthorizationService {
  const BranchAuthorizationService(this.db);

  final AppDatabase db;

  Future<void> requireAccess({
    required String userId,
    required String branchId,
    bool write = false,
  }) async {
    final account =
        await (db.select(
              db.localStaffAccounts,
            )..where((row) => row.id.equals(userId) & row.enabled.equals(true)))
            .getSingleOrNull();
    if (account == null) {
      throw StateError('الحساب غير مفعل أو غير موجود.');
    }

    final branch = await (db.select(
      db.branches,
    )..where((row) => row.id.equals(branchId))).getSingleOrNull();
    if (branch == null || branch.archivedAt != null) {
      throw StateError('الفرع غير موجود أو مؤرشف.');
    }
    if (write && !branch.isActive) {
      throw StateError('لا يمكن إجراء تغييرات على فرع موقوف.');
    }

    // Owner is intentionally an all-branches role. Other roles need an
    // explicit assignment, even when the UI happens to show the branch.
    if (account.role == 'owner') return;

    final assignment =
        await (db.select(db.userBranchAssignments)..where(
              (row) =>
                  row.userId.equals(userId) & row.branchId.equals(branchId),
            ))
            .getSingleOrNull();
    if (assignment == null) {
      throw StateError('لا يملك المستخدم صلاحية الوصول إلى هذا الفرع.');
    }
  }

  Future<List<Branche>> accessibleBranches(String userId) async {
    final account =
        await (db.select(
              db.localStaffAccounts,
            )..where((row) => row.id.equals(userId) & row.enabled.equals(true)))
            .getSingleOrNull();
    if (account == null) throw StateError('الحساب غير مفعل أو غير موجود.');

    if (account.role == 'owner') {
      return (db.select(
        db.branches,
      )..where((row) => row.archivedAt.isNull())).get();
    }

    final query = db.select(db.branches).join([
      innerJoin(
        db.userBranchAssignments,
        db.userBranchAssignments.branchId.equalsExp(db.branches.id) &
            db.userBranchAssignments.userId.equals(userId),
      ),
    ])..where(db.branches.archivedAt.isNull());
    final rows = await query.get();
    return rows.map((row) => row.readTable(db.branches)).toList();
  }
}
