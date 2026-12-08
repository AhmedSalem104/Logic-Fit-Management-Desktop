import '../../../data/local/app_database.dart';

/// Local expense ledger schema. Expenses are financial events, so deletion is
/// represented by a void record and never removes the original row.
abstract final class ExpenseSchema {
  static Future<void> create(AppDatabase db) async {
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS expenses (
        id TEXT PRIMARY KEY NOT NULL,
        branch_id TEXT NOT NULL REFERENCES branches(id),
        description TEXT NOT NULL CHECK(length(trim(description)) BETWEEN 1 AND 180),
        amount_minor INTEGER NOT NULL CHECK(amount_minor > 0),
        method TEXT NOT NULL CHECK(method IN ('cash', 'transfer')),
        expense_at INTEGER NOT NULL,
        notes TEXT,
        created_by TEXT NOT NULL REFERENCES local_staff_accounts(id),
        created_at INTEGER NOT NULL,
        updated_by TEXT NOT NULL REFERENCES local_staff_accounts(id),
        updated_at INTEGER NOT NULL,
        row_version INTEGER NOT NULL DEFAULT 1 CHECK(row_version > 0),
        voided_at INTEGER,
        voided_by TEXT REFERENCES local_staff_accounts(id),
        void_reason TEXT,
        CHECK((voided_at IS NULL AND voided_by IS NULL AND void_reason IS NULL)
          OR (voided_at IS NOT NULL AND voided_by IS NOT NULL
            AND length(trim(void_reason)) > 0))
      )
    ''');
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS expenses_branch_date_idx '
      'ON expenses(branch_id, expense_at DESC, voided_at)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS expenses_branch_method_idx '
      'ON expenses(branch_id, method, expense_at DESC)',
    );
    await db.customStatement('''
      CREATE TRIGGER IF NOT EXISTS expenses_branch_insert_guard
      BEFORE INSERT ON expenses
      WHEN NOT EXISTS (SELECT 1 FROM branches b WHERE b.id=NEW.branch_id
        AND b.is_active=1 AND b.archived_at IS NULL)
        OR NOT EXISTS (SELECT 1 FROM local_staff_accounts u
          WHERE u.id=NEW.created_by AND u.enabled=1)
      BEGIN SELECT RAISE(ABORT, 'expense branch or actor is not active'); END
    ''');
    await db.customStatement('''
      CREATE TRIGGER IF NOT EXISTS expenses_branch_immutable
      BEFORE UPDATE OF branch_id ON expenses
      WHEN NEW.branch_id IS NOT OLD.branch_id
      BEGIN SELECT RAISE(ABORT, 'expense branch is immutable'); END
    ''');
    await db.customStatement('''
      CREATE TRIGGER IF NOT EXISTS expenses_void_immutable
      BEFORE UPDATE ON expenses WHEN OLD.voided_at IS NOT NULL
      BEGIN SELECT RAISE(ABORT, 'voided expense is immutable'); END
    ''');
    await db.customStatement('''
      CREATE TRIGGER IF NOT EXISTS expenses_no_physical_delete
      BEFORE DELETE ON expenses
      BEGIN SELECT RAISE(ABORT, 'expenses must be voided, not deleted'); END
    ''');
  }
}
