part of 'store_repository.dart';

extension StoreReports on StoreRepository {
  Future<List<StoreRow>> audit(String id) async {
    await authorize(StoreAction.reports);
    await _one('store_documents', id);
    return _read(
      'SELECT a.*,u.display_name actor FROM audit_logs a LEFT JOIN local_staff_accounts u ON u.id=a.actor_id WHERE a.entity_id=? AND a.branch_id=? ORDER BY a.at,a.id',
      [id, branchId],
    );
  }

  Future<StoreRow> dashboard({
    required DateTime start,
    required DateTime end,
  }) async {
    await authorize(StoreAction.reports);
    final clock = BusinessClock(),
        today = clock.cairoDate(DateTime.now()),
        first = clock.cairoDate(start),
        last = clock.cairoDate(end.subtract(const Duration(seconds: 1)));
    if (last.difference(first).inDays > 3660) {
      throw const StoreFailure('storeInvalidDates');
    }
    final todayStart = clock.cairoDayStartUtc(today),
        todayEnd = clock.cairoNextDayStartUtc(today);
    final daySales = await report(
          StoreReportKind.sales,
          start: todayStart,
          end: todayEnd,
        ),
        dayMoney = await report(
          StoreReportKind.collections,
          start: todayStart,
          end: todayEnd,
        ),
        sales = await report(StoreReportKind.sales, start: start, end: end),
        money = await report(
          StoreReportKind.collections,
          start: start,
          end: end,
        ),
        stocks = await report(StoreReportKind.stock),
        due = await report(StoreReportKind.receivables),
        payable = await report(StoreReportKind.payables),
        returns = await report(StoreReportKind.returns, start: start, end: end),
        products = await report(
          StoreReportKind.products,
          start: start,
          end: end,
        );
    final values = <String>[], args = <Object>[];
    for (
      var day = first;
      !day.isAfter(last);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      values.add('(?,?,?)');
      args.addAll([
        day.toIso8601String().substring(0, 10),
        clock.cairoDayStartUtc(day).millisecondsSinceEpoch ~/ 1000,
        clock.cairoNextDayStartUtc(day).millisecondsSinceEpoch ~/ 1000,
      ]);
    }
    final daily = await _read(
      '''WITH calendar(day,start_at,end_at) AS (VALUES ${values.join(',')})
      SELECT c.day,
        COALESCE((SELECT SUM(CASE WHEN d.kind='sale' THEN d.total_minor ELSE -d.total_minor END) FROM store_documents d WHERE d.branch_id=? AND d.kind IN ('sale','sale_return') AND d.at>=c.start_at AND d.at<c.end_at),0) sales_minor,
        COALESCE((SELECT SUM(CASE WHEN m.kind='sale_collection' THEN m.amount_minor ELSE -m.amount_minor END) FROM store_valid_money_movements m
          WHERE m.branch_id=? AND m.kind IN ('sale_collection','customer_refund') AND m.at>=c.start_at AND m.at<c.end_at),0) collection_minor,
        COALESCE((SELECT SUM(d.total_minor) FROM store_documents d WHERE d.branch_id=? AND d.kind='purchase' AND d.at>=c.start_at AND d.at<c.end_at),0) purchase_minor
      FROM calendar c ORDER BY c.day''',
      [...args, branchId, branchId, branchId],
    );
    final methods = await _read(
      """SELECT method,SUM(CASE WHEN kind='sale_collection' THEN amount_minor ELSE -amount_minor END) amount_minor
      FROM store_valid_money_movements WHERE branch_id=? AND at>=? AND at<? AND kind IN ('sale_collection','customer_refund') GROUP BY method""",
      [
        branchId,
        start.millisecondsSinceEpoch ~/ 1000,
        end.millisecondsSinceEpoch ~/ 1000,
      ],
    );
    return {
      'today_sales': daySales,
      'today_money': dayMoney,
      'sales': sales,
      'money': money,
      'stock': stocks,
      'due': due,
      'payable': payable,
      'returns': returns,
      'products': products,
      'daily': daily,
      'methods': methods,
    };
  }

  Future<List<StoreRow>> partyStatement(String id) async {
    final party = await _one('store_parties', id);
    await authorize(
      party['kind'] == 'supplier' ? StoreAction.purchase : StoreAction.read,
    );
    return _read(
      '''WITH events AS (
      SELECT d.id document_id,d.id event_id,d.number,d.at,d.kind,0 priority,d.total_minor charge_minor,0 settlement_minor,0 credit_change_minor,'' method,0 cashflow_minor
        FROM store_documents d WHERE d.branch_id=? AND d.party_id=? AND d.kind IN ('sale','purchase')
      UNION ALL SELECT d.id,m.id,d.number,m.at,m.kind,1,0,
        CASE WHEN m.kind IN ('sale_collection','purchase_payment') THEN m.amount_minor ELSE 0 END,0,m.method,
        CASE WHEN m.kind IN ('sale_collection','supplier_refund') THEN m.amount_minor ELSE -m.amount_minor END
        FROM store_valid_money_movements m JOIN store_documents d ON d.id=m.document_id WHERE d.branch_id=? AND d.party_id=?
      UNION ALL SELECT d.id,d.id,d.number,d.at,d.kind,2,0,d.debt_settlement_minor,d.credit_settlement_minor,'',0
        FROM store_documents d WHERE d.branch_id=? AND d.party_id=? AND d.kind IN ('sale_return','purchase_return')
      UNION ALL SELECT d.id,u.id,d.number,u.at,'credit_use',3,0,u.amount_minor,-u.amount_minor,'',0
        FROM store_credit_uses u JOIN store_documents d ON d.id=u.document_id WHERE d.branch_id=? AND d.party_id=?
      ) SELECT *,SUM(charge_minor-settlement_minor) OVER(ORDER BY at,priority,event_id) outstanding_minor
        FROM events ORDER BY at,priority,event_id''',
      [
        for (var i = 0; i < 4; i++) ...[branchId, id],
      ],
    );
  }

  Future<List<StoreRow>> productAttachments(String id) async {
    await authorize(StoreAction.read);
    await _one('store_products', id);
    return _read(
      'SELECT * FROM store_attachments WHERE product_id=? AND branch_id=? ORDER BY at DESC',
      [id, branchId],
    );
  }

  Future<List<StoreRow>> returnableLines(String id) async {
    await authorize(StoreAction.returns);
    await _one('store_documents', id);
    return _read(
      '''SELECT l.*,COALESCE((SELECT SUM(r.quantity) FROM store_document_lines r WHERE r.source_line_id=l.id),0) returned
      FROM store_document_lines l WHERE l.document_id=? AND l.branch_id=?''',
      [id, branchId],
    );
  }

  Future<List<StoreRow>> productMovements(String id) async {
    await authorize(StoreAction.inventory);
    await _one('store_products', id);
    return _read(
      '''SELECT m.*,s.code,l.kind location,d.kind,a.display_name actor FROM store_stock_movements m
      JOIN store_skus s ON s.id=m.sku_id JOIN store_documents d ON d.id=m.document_id
      JOIN store_locations l ON l.id=m.location_id JOIN local_staff_accounts a ON a.id=m.actor_id
      WHERE s.product_id=? AND m.branch_id=? ORDER BY m.at DESC,m.id LIMIT 1000''',
      [id, branchId],
    );
  }

  Future<List<StoreRow>> partyDocuments(String id) async {
    final party = await _one('store_parties', id);
    await authorize(
      party['kind'] == 'supplier' ? StoreAction.purchase : StoreAction.read,
    );
    return documents(
      kind: party['kind'] == 'supplier' ? 'purchase' : 'sale',
      partyId: id,
    );
  }

  Future<StoreReport> report(
    StoreReportKind kind, {
    DateTime? start,
    DateTime? end,
    String search = '',
    String? partyId,
    String? productId,
    String? categoryId,
    String? locationId,
    String? method,
  }) async {
    await authorize(StoreAction.reports);
    final from = start?.millisecondsSinceEpoch == null
            ? 0
            : start!.millisecondsSinceEpoch ~/ 1000,
        until = end?.millisecondsSinceEpoch == null
            ? 99999999999
            : end!.millisecondsSinceEpoch ~/ 1000;
    if (until <= from) throw const StoreFailure('storeInvalidDates');
    final scope = [
      branchId,
      from,
      until,
      ...List.filled(3, '%$search%'),
      partyId ?? '',
      partyId ?? '',
    ];
    const documentFilters =
        """ AND (?='' OR EXISTS(SELECT 1 FROM store_document_lines fl JOIN store_skus fs ON fs.id=fl.sku_id WHERE fl.document_id=d.id AND fs.product_id=?))
      AND (?='' OR EXISTS(SELECT 1 FROM store_document_lines fl JOIN store_skus fs ON fs.id=fl.sku_id JOIN store_products fp ON fp.id=fs.product_id WHERE fl.document_id=d.id AND fp.category_id=?))
      AND (?='' OR d.location_id=?)""";
    scope.addAll([
      productId ?? '',
      productId ?? '',
      categoryId ?? '',
      categoryId ?? '',
      locationId ?? '',
      locationId ?? '',
    ]);
    const where =
        "d.branch_id=? AND d.at>=? AND d.at<? AND (CAST(d.number AS TEXT) LIKE ? OR COALESCE(p.name,'') LIKE ? OR d.notes LIKE ?) AND (?='' OR d.party_id=?)$documentFilters";
    const joins =
        'FROM store_documents d LEFT JOIN store_parties p ON p.id=d.party_id JOIN local_staff_accounts a ON a.id=d.actor_id';
    const balance = """d.total_minor
      -COALESCE((SELECT SUM(amount_minor) FROM store_valid_money_movements m WHERE m.document_id=d.id AND m.kind IN ('sale_collection','purchase_payment')),0)
      -COALESCE((SELECT SUM(amount_minor) FROM store_credit_uses c WHERE c.document_id=d.id),0)
      -COALESCE((SELECT SUM(debt_settlement_minor) FROM store_documents r WHERE r.source_id=d.id),0)""";
    late List<StoreRow> rows;
    late List<String> columns;
    final metrics = <String, int>{};
    switch (kind) {
      case StoreReportKind.sales:
      case StoreReportKind.purchases:
      case StoreReportKind.receivables:
      case StoreReportKind.payables:
        final sale =
            kind == StoreReportKind.sales ||
            kind == StoreReportKind.receivables;
        rows = await _read(
          """SELECT d.id,d.number,COALESCE(p.name,'') party,d.at,a.display_name actor,d.gross_minor,d.line_discount_minor+d.invoice_discount_minor discount_minor,
          d.shipping_minor,d.total_minor,COALESCE((SELECT SUM(r.total_minor) FROM store_documents r WHERE r.source_id=d.id),0) return_minor,
          COALESCE((SELECT SUM(m.amount_minor) FROM store_valid_money_movements m WHERE m.document_id=d.id AND m.kind IN ('sale_collection','purchase_payment')),0) paid_minor,
          $balance outstanding_minor,(SELECT due_date FROM store_invoice_due x WHERE x.id=d.id) due_date $joins WHERE $where AND d.kind=? ORDER BY d.at DESC,d.number DESC""",
          [...scope, sale ? 'sale' : 'purchase'],
        );
        if (kind == StoreReportKind.receivables ||
            kind == StoreReportKind.payables) {
          rows = rows
              .where((r) => (r['outstanding_minor'] as int) > 0)
              .toList();
        }
        columns = [
          'number',
          'party',
          'at',
          'total_minor',
          'return_minor',
          'paid_minor',
          'outstanding_minor',
          'due_date',
        ];
        for (final col in [
          'gross_minor',
          'discount_minor',
          'shipping_minor',
          'total_minor',
          'return_minor',
          'paid_minor',
          'outstanding_minor',
        ]) {
          metrics[col] = rows.fold(0, (sum, r) => sum + (r[col] as int));
        }
        // Period revenue uses returns on their actual posting date, including
        // returns of older invoices. Row balances/return history stay current.
        if (kind == StoreReportKind.sales ||
            kind == StoreReportKind.purchases) {
          metrics['return_minor'] = await _int(
            """SELECT COALESCE(SUM(d.total_minor),0) $joins WHERE $where AND d.kind=?""",
            [...scope, sale ? 'sale_return' : 'purchase_return'],
          );
        }
        metrics['net_sales_minor'] =
            metrics['total_minor']! - metrics['return_minor']!;
      case StoreReportKind.collections:
        rows = await _read(
          """SELECT m.id,d.id document_id,d.number,COALESCE(p.name,'') party,m.at,m.kind,m.method,m.amount_minor,a.display_name actor
          FROM store_valid_money_movements m JOIN store_documents d ON d.id=m.document_id LEFT JOIN store_parties p ON p.id=d.party_id
          JOIN local_staff_accounts a ON a.id=m.actor_id
          WHERE m.branch_id=? AND m.at>=? AND m.at<? AND (CAST(d.number AS TEXT) LIKE ? OR COALESCE(p.name,'') LIKE ? OR m.reference LIKE ?)
          AND (?='' OR d.party_id=?) $documentFilters ORDER BY m.at DESC,m.id""",
          scope,
        );
        if (method != null) {
          rows = rows.where((r) => r['method'] == method).toList();
        }
        columns = [
          'number',
          'party',
          'at',
          'kind',
          'method',
          'amount_minor',
          'actor',
        ];
        for (final row in rows) {
          final k = row['kind'] as String;
          metrics[k] = (metrics[k] ?? 0) + (row['amount_minor'] as int);
        }
        metrics['net_collections_minor'] =
            (metrics['sale_collection'] ?? 0) -
            (metrics['customer_refund'] ?? 0);
        metrics['supplier_outflow_minor'] =
            (metrics['purchase_payment'] ?? 0) -
            (metrics['supplier_refund'] ?? 0);
      case StoreReportKind.stock:
        rows = await stock(search: search);
        final productSkus = productId == null
            ? null
            : (await skus(productId: productId)).map((r) => r['id']).toSet();
        rows = rows
            .where(
              (r) =>
                  (categoryId == null || r['category_id'] == categoryId) &&
                  (locationId == null || r['location_id'] == locationId) &&
                  (productSkus == null || productSkus.contains(r['sku_id'])),
            )
            .toList();
        columns = [
          'name_ar',
          'code',
          'location',
          'condition',
          'quantity',
          'reorder_point',
        ];
        metrics['quantity'] = rows.fold(
          0,
          (sum, r) => sum + (r['quantity'] as int),
        );
        metrics['low_stock'] = rows
            .where(
              (r) =>
                  r['condition'] == 'saleable' &&
                  (r['quantity'] as int) <= (r['reorder_point'] as int),
            )
            .length;
      case StoreReportKind.returns:
        rows = await _read(
          """SELECT d.id,d.number,COALESCE(p.name,'') party,d.kind,d.at,d.total_minor,d.cash_settlement_minor,d.debt_settlement_minor,d.credit_settlement_minor,d.notes,a.display_name actor
          $joins WHERE $where AND d.kind IN ('sale_return','purchase_return') ORDER BY d.at DESC""",
          scope,
        );
        columns = [
          'number',
          'party',
          'kind',
          'at',
          'total_minor',
          'cash_settlement_minor',
          'debt_settlement_minor',
          'credit_settlement_minor',
        ];
        for (final col in [
          'total_minor',
          'cash_settlement_minor',
          'debt_settlement_minor',
          'credit_settlement_minor',
        ]) {
          metrics[col] = rows.fold(0, (sum, r) => sum + (r[col] as int));
        }
      case StoreReportKind.counts:
        rows = await _read(
          """SELECT d.id,d.number,d.at,l.name_snapshot name_ar,l.sku_snapshot code,x.kind location,l.condition,l.expected_quantity,l.actual_quantity,
          l.actual_quantity-l.expected_quantity difference,d.notes,a.display_name actor $joins
          JOIN store_document_lines l ON l.document_id=d.id JOIN store_locations x ON x.id=d.location_id
          WHERE $where AND d.kind='count' ORDER BY d.at DESC""",
          scope,
        );
        columns = [
          'number',
          'name_ar',
          'code',
          'location',
          'expected_quantity',
          'actual_quantity',
          'difference',
          'notes',
          'actor',
        ];
        metrics['difference'] = rows.fold(
          0,
          (sum, r) => sum + (r['difference'] as int),
        );
      case StoreReportKind.products:
        rows = await _read(
          """SELECT s.id sku_id,s.code,p.name_ar,COALESCE(SUM(CASE WHEN d.kind='sale' THEN l.quantity ELSE -l.quantity END),0) quantity,
          COALESCE(SUM(CASE WHEN d.kind='sale' THEN l.net_minor ELSE -l.net_minor END),0) net_sales_minor,
          COALESCE(SUM(CASE WHEN l.cost_minor IS NOT NULL THEN (CASE WHEN d.kind='sale' THEN 1 ELSE -1 END)*(l.net_minor-l.cost_minor*l.quantity) ELSE 0 END),0) estimated_profit_minor,
          COALESCE(SUM(CASE WHEN l.id IS NOT NULL AND l.cost_minor IS NULL THEN l.quantity ELSE 0 END),0) unknown_cost_units,
          MAX(CASE WHEN d.kind='sale' THEN d.at END) last_sale
          FROM store_skus s JOIN store_products p ON p.id=s.product_id
          LEFT JOIN store_document_lines l ON l.sku_id=s.id AND l.document_id IN (SELECT id FROM store_documents WHERE kind IN ('sale','sale_return') AND at>=? AND at<?)
          LEFT JOIN store_documents d ON d.id=l.document_id WHERE s.branch_id=? AND (p.name_ar LIKE ? OR s.code LIKE ?)
            AND (?='' OR p.id=?) AND (?='' OR p.category_id=?) GROUP BY s.id ORDER BY quantity DESC,s.code""",
          [
            from,
            until,
            branchId,
            '%$search%',
            '%$search%',
            productId ?? '',
            productId ?? '',
            categoryId ?? '',
            categoryId ?? '',
          ],
        );
        columns = [
          'name_ar',
          'code',
          'quantity',
          'net_sales_minor',
          'estimated_profit_minor',
          'unknown_cost_units',
          'last_sale',
        ];
        for (final col in [
          'quantity',
          'net_sales_minor',
          'estimated_profit_minor',
          'unknown_cost_units',
        ]) {
          metrics[col] = rows.fold(0, (sum, r) => sum + (r[col] as int));
        }
    }
    metrics['records'] = rows.length;
    final branch = (await _read('SELECT name FROM branches WHERE id=?', [
      branchId,
    ])).single;
    return StoreReport(
      kind: kind,
      columns: columns,
      rows: rows,
      metrics: metrics,
      branchName: branch['name'] as String,
      start: start,
      end: end,
      scopeText: [
        ?method,
        if (search.isNotEmpty) search,
        if (partyId != null) (await _one('store_parties', partyId))['name'],
        if (productId != null)
          (await _one('store_products', productId))['name_ar'],
        if (categoryId != null)
          (await _one('store_categories', categoryId))['name'],
        if (locationId != null)
          (await _one('store_locations', locationId))['kind'],
      ].join(' · '),
    );
  }
}
