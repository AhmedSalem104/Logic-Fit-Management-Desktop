import 'package:drift/drift.dart';

/// Additive v9 Store schema. Existing gym tables and rows are never rebuilt.
abstract final class StoreSchema {
  static Future<void> create(GeneratedDatabase db) async {
    for (final sql in statements) {
      await db.customStatement(sql);
    }
  }

  static final statements = <String>[
    '''CREATE TABLE IF NOT EXISTS store_categories (
      id TEXT PRIMARY KEY, branch_id TEXT NOT NULL REFERENCES branches(id),
      name TEXT NOT NULL CHECK(length(trim(name)) BETWEEN 1 AND 100),
      active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)),
      created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL,
      UNIQUE(id,branch_id), UNIQUE(branch_id,name COLLATE NOCASE))''',
    '''CREATE TABLE IF NOT EXISTS store_products (
      id TEXT PRIMARY KEY, branch_id TEXT NOT NULL REFERENCES branches(id),
      category_id TEXT, name_ar TEXT NOT NULL CHECK(length(trim(name_ar)) BETWEEN 1 AND 180),
      name_en TEXT NOT NULL DEFAULT '', brand TEXT NOT NULL DEFAULT '', description TEXT NOT NULL DEFAULT '',
      kind TEXT NOT NULL CHECK(kind IN ('simple','variants')), active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)),
      created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, UNIQUE(id,branch_id),
      FOREIGN KEY(category_id,branch_id) REFERENCES store_categories(id,branch_id))''',
    '''CREATE TABLE IF NOT EXISTS store_skus (
      id TEXT PRIMARY KEY, branch_id TEXT NOT NULL REFERENCES branches(id), product_id TEXT NOT NULL,
      code TEXT NOT NULL CHECK(length(trim(code)) BETWEEN 1 AND 80), barcode TEXT,
      attributes_json TEXT NOT NULL DEFAULT '{}', unit TEXT NOT NULL DEFAULT 'piece',
      price_minor INTEGER NOT NULL CHECK(price_minor >= 0), reference_cost_minor INTEGER CHECK(reference_cost_minor >= 0),
      reorder_point INTEGER NOT NULL DEFAULT 0 CHECK(reorder_point >= 0),
      active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)), created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL,
      UNIQUE(id,branch_id), UNIQUE(branch_id,code COLLATE NOCASE), UNIQUE(branch_id,barcode COLLATE NOCASE),
      UNIQUE(product_id,attributes_json), FOREIGN KEY(product_id,branch_id) REFERENCES store_products(id,branch_id))''',
    '''CREATE TABLE IF NOT EXISTS store_price_history (
      id TEXT PRIMARY KEY, sku_id TEXT NOT NULL REFERENCES store_skus(id),
      old_minor INTEGER, new_minor INTEGER NOT NULL CHECK(new_minor >= 0),
      actor_id TEXT NOT NULL REFERENCES local_staff_accounts(id), at INTEGER NOT NULL)''',
    '''CREATE TABLE IF NOT EXISTS store_parties (
      id TEXT PRIMARY KEY, branch_id TEXT NOT NULL REFERENCES branches(id),
      kind TEXT NOT NULL CHECK(kind IN ('customer','supplier')), name TEXT NOT NULL CHECK(length(trim(name)) BETWEEN 1 AND 180),
      phone TEXT NOT NULL DEFAULT '', email TEXT NOT NULL DEFAULT '', address TEXT NOT NULL DEFAULT '',
      member_id TEXT REFERENCES members(id), active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)),
      created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, UNIQUE(id,branch_id))''',
    '''CREATE TABLE IF NOT EXISTS store_locations (
      id TEXT PRIMARY KEY, branch_id TEXT NOT NULL REFERENCES branches(id),
      kind TEXT NOT NULL CHECK(kind IN ('main','retail')), UNIQUE(branch_id,kind), UNIQUE(id,branch_id))''',
    '''INSERT OR IGNORE INTO store_locations(id,branch_id,kind) SELECT id||':store:main',id,'main' FROM branches''',
    '''INSERT OR IGNORE INTO store_locations(id,branch_id,kind) SELECT id||':store:retail',id,'retail' FROM branches''',
    '''CREATE TRIGGER IF NOT EXISTS store_branch_locations AFTER INSERT ON branches BEGIN
      INSERT INTO store_locations VALUES(NEW.id||':store:main',NEW.id,'main');
      INSERT INTO store_locations VALUES(NEW.id||':store:retail',NEW.id,'retail'); END''',
    '''CREATE TABLE IF NOT EXISTS store_documents (
      id TEXT PRIMARY KEY, branch_id TEXT NOT NULL REFERENCES branches(id),
      kind TEXT NOT NULL CHECK(kind IN ('sale','purchase','sale_return','purchase_return','transfer','count')),
      number INTEGER NOT NULL, party_id TEXT, source_id TEXT, location_id TEXT, destination_id TEXT,
      gross_minor INTEGER NOT NULL DEFAULT 0 CHECK(gross_minor>=0), line_discount_minor INTEGER NOT NULL DEFAULT 0 CHECK(line_discount_minor>=0),
      invoice_discount_minor INTEGER NOT NULL DEFAULT 0 CHECK(invoice_discount_minor>=0),
      discount_json TEXT NOT NULL DEFAULT '{}', shipping_minor INTEGER NOT NULL DEFAULT 0 CHECK(shipping_minor>=0),
      total_minor INTEGER NOT NULL DEFAULT 0 CHECK(total_minor>=0), due_date TEXT,
      cash_settlement_minor INTEGER NOT NULL DEFAULT 0 CHECK(cash_settlement_minor>=0),
      debt_settlement_minor INTEGER NOT NULL DEFAULT 0 CHECK(debt_settlement_minor>=0),
      credit_settlement_minor INTEGER NOT NULL DEFAULT 0 CHECK(credit_settlement_minor>=0),
      notes TEXT NOT NULL DEFAULT '', actor_id TEXT NOT NULL REFERENCES local_staff_accounts(id), at INTEGER NOT NULL,
      UNIQUE(id,branch_id), UNIQUE(branch_id,kind,number),
      FOREIGN KEY(party_id,branch_id) REFERENCES store_parties(id,branch_id),
      FOREIGN KEY(source_id,branch_id) REFERENCES store_documents(id,branch_id),
      FOREIGN KEY(location_id,branch_id) REFERENCES store_locations(id,branch_id),
      FOREIGN KEY(destination_id,branch_id) REFERENCES store_locations(id,branch_id))''',
    '''CREATE TABLE IF NOT EXISTS store_document_lines (
      id TEXT PRIMARY KEY, document_id TEXT NOT NULL, branch_id TEXT NOT NULL,
      sku_id TEXT NOT NULL, source_line_id TEXT REFERENCES store_document_lines(id),
      name_snapshot TEXT NOT NULL, sku_snapshot TEXT NOT NULL, attributes_snapshot TEXT NOT NULL DEFAULT '{}',
      quantity INTEGER NOT NULL CHECK(quantity>0), unit_minor INTEGER NOT NULL DEFAULT 0 CHECK(unit_minor>=0),
      line_discount_minor INTEGER NOT NULL DEFAULT 0 CHECK(line_discount_minor>=0), invoice_discount_minor INTEGER NOT NULL DEFAULT 0 CHECK(invoice_discount_minor>=0),
      discount_json TEXT NOT NULL DEFAULT '{}', net_minor INTEGER NOT NULL DEFAULT 0 CHECK(net_minor>=0),
      cost_minor INTEGER CHECK(cost_minor>=0), condition TEXT NOT NULL DEFAULT 'saleable' CHECK(condition IN ('saleable','quarantine')),
      expected_quantity INTEGER, actual_quantity INTEGER, UNIQUE(document_id,sku_id),
      FOREIGN KEY(document_id,branch_id) REFERENCES store_documents(id,branch_id),
      FOREIGN KEY(sku_id,branch_id) REFERENCES store_skus(id,branch_id))''',
    '''CREATE TABLE IF NOT EXISTS store_stock_balances (
      branch_id TEXT NOT NULL, location_id TEXT NOT NULL, sku_id TEXT NOT NULL,
      condition TEXT NOT NULL CHECK(condition IN ('saleable','quarantine')),
      quantity INTEGER NOT NULL DEFAULT 0 CHECK(quantity>=0), revision INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY(location_id,sku_id,condition),
      FOREIGN KEY(location_id,branch_id) REFERENCES store_locations(id,branch_id),
      FOREIGN KEY(sku_id,branch_id) REFERENCES store_skus(id,branch_id))''',
    '''CREATE TABLE IF NOT EXISTS store_stock_movements (
      id TEXT PRIMARY KEY, branch_id TEXT NOT NULL, location_id TEXT NOT NULL, sku_id TEXT NOT NULL, document_id TEXT NOT NULL,
      condition TEXT NOT NULL CHECK(condition IN ('saleable','quarantine')), delta INTEGER NOT NULL CHECK(delta<>0),
      actor_id TEXT NOT NULL REFERENCES local_staff_accounts(id), at INTEGER NOT NULL,
      FOREIGN KEY(location_id,branch_id) REFERENCES store_locations(id,branch_id),
      FOREIGN KEY(sku_id,branch_id) REFERENCES store_skus(id,branch_id),
      FOREIGN KEY(document_id,branch_id) REFERENCES store_documents(id,branch_id))''',
    '''CREATE TABLE IF NOT EXISTS store_money_movements (
      id TEXT PRIMARY KEY, branch_id TEXT NOT NULL, document_id TEXT NOT NULL,
      kind TEXT NOT NULL CHECK(kind IN ('sale_collection','purchase_payment','customer_refund','supplier_refund')),
      amount_minor INTEGER NOT NULL CHECK(amount_minor>0), method TEXT NOT NULL CHECK(method IN ('cash','transfer','wallet')),
      reference TEXT NOT NULL DEFAULT '', actor_id TEXT NOT NULL REFERENCES local_staff_accounts(id), at INTEGER NOT NULL,
      FOREIGN KEY(document_id,branch_id) REFERENCES store_documents(id,branch_id))''',
    '''CREATE TABLE IF NOT EXISTS store_money_reversals (
      id TEXT PRIMARY KEY, branch_id TEXT NOT NULL REFERENCES branches(id), movement_id TEXT NOT NULL UNIQUE REFERENCES store_money_movements(id),
      reason TEXT NOT NULL CHECK(length(trim(reason))>0), due_date TEXT NOT NULL,
      actor_id TEXT NOT NULL REFERENCES local_staff_accounts(id), at INTEGER NOT NULL)''',
    '''CREATE TABLE IF NOT EXISTS store_credits (
      id TEXT PRIMARY KEY, branch_id TEXT NOT NULL, party_id TEXT NOT NULL, return_id TEXT NOT NULL UNIQUE,
      amount_minor INTEGER NOT NULL CHECK(amount_minor>0), at INTEGER NOT NULL,
      FOREIGN KEY(party_id,branch_id) REFERENCES store_parties(id,branch_id),
      FOREIGN KEY(return_id,branch_id) REFERENCES store_documents(id,branch_id))''',
    '''CREATE TABLE IF NOT EXISTS store_credit_uses (
      id TEXT PRIMARY KEY, credit_id TEXT NOT NULL REFERENCES store_credits(id), document_id TEXT NOT NULL REFERENCES store_documents(id),
      amount_minor INTEGER NOT NULL CHECK(amount_minor>0), actor_id TEXT NOT NULL REFERENCES local_staff_accounts(id), at INTEGER NOT NULL)''',
    '''CREATE TABLE IF NOT EXISTS store_operations (
      id TEXT PRIMARY KEY, branch_id TEXT NOT NULL REFERENCES branches(id), actor_id TEXT NOT NULL REFERENCES local_staff_accounts(id),
      request_hash TEXT NOT NULL, result_id TEXT NOT NULL, at INTEGER NOT NULL)''',
    '''CREATE TABLE IF NOT EXISTS store_attachments (
      id TEXT PRIMARY KEY, branch_id TEXT NOT NULL REFERENCES branches(id), document_id TEXT REFERENCES store_documents(id),
      product_id TEXT REFERENCES store_products(id), relative_path TEXT NOT NULL,
      name TEXT NOT NULL, mime TEXT NOT NULL, sha256 TEXT NOT NULL, bytes INTEGER NOT NULL CHECK(bytes>0),
      actor_id TEXT NOT NULL REFERENCES local_staff_accounts(id), at INTEGER NOT NULL,
      CHECK((document_id IS NOT NULL)+(product_id IS NOT NULL)=1))''',
    'CREATE INDEX IF NOT EXISTS store_docs_period ON store_documents(branch_id,kind,at)',
    'CREATE INDEX IF NOT EXISTS store_docs_party ON store_documents(branch_id,party_id,at)',
    'CREATE INDEX IF NOT EXISTS store_return_source ON store_documents(source_id)',
    'CREATE INDEX IF NOT EXISTS store_moves_source ON store_stock_movements(branch_id,sku_id,at)',
    'CREATE INDEX IF NOT EXISTS store_money_period ON store_money_movements(branch_id,at)',
    'CREATE INDEX IF NOT EXISTS store_money_doc ON store_money_movements(document_id)',
    'CREATE INDEX IF NOT EXISTS store_lines_source ON store_document_lines(source_line_id)',
    '''CREATE VIEW IF NOT EXISTS store_valid_money_movements AS SELECT m.* FROM store_money_movements m
      WHERE NOT EXISTS(SELECT 1 FROM store_money_reversals r WHERE r.movement_id=m.id)''',
    '''CREATE VIEW IF NOT EXISTS store_invoice_due AS SELECT d.id,COALESCE((SELECT r.due_date FROM store_money_reversals r
      JOIN store_money_movements m ON m.id=r.movement_id WHERE m.document_id=d.id ORDER BY r.at DESC,r.id DESC LIMIT 1),d.due_date) due_date FROM store_documents d''',
    '''CREATE VIEW IF NOT EXISTS logic_collections AS
      SELECT id,branch_id,amount_minor,method,paid_at,voided_at FROM payments
      UNION ALL SELECT id,branch_id,amount_minor,method,at,NULL FROM store_money_movements m WHERE kind='sale_collection'
        AND NOT EXISTS(SELECT 1 FROM store_money_reversals r WHERE r.movement_id=m.id) ''',
    '''CREATE VIEW IF NOT EXISTS logic_refunds AS
      SELECT r.id,r.branch_id,r.amount_minor,r.method,r.refunded_at FROM refunds r
        JOIN payments p ON p.id=r.payment_id WHERE p.voided_at IS NULL
      UNION ALL SELECT id,branch_id,amount_minor,method,at FROM store_money_movements WHERE kind='customer_refund' ''',
    '''CREATE TRIGGER IF NOT EXISTS store_docs_immutable BEFORE UPDATE ON store_documents BEGIN SELECT RAISE(ABORT,'Posted Store documents are immutable'); END''',
    '''CREATE TRIGGER IF NOT EXISTS store_docs_no_delete BEFORE DELETE ON store_documents BEGIN SELECT RAISE(ABORT,'Posted Store documents cannot be deleted'); END''',
    for (final table in [
      'store_document_lines',
      'store_stock_movements',
      'store_money_movements',
      'store_credits',
      'store_credit_uses',
      'store_operations',
      'store_price_history',
      'store_money_reversals',
    ]) ...[
      'CREATE TRIGGER IF NOT EXISTS ${table}_immutable BEFORE UPDATE ON $table BEGIN SELECT RAISE(ABORT,\'Immutable Store history\'); END',
      'CREATE TRIGGER IF NOT EXISTS ${table}_no_delete BEFORE DELETE ON $table BEGIN SELECT RAISE(ABORT,\'Immutable Store history\'); END',
    ],
  ];
}
