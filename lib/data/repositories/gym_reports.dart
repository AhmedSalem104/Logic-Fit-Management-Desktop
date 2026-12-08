part of 'gym_repository.dart';

/// Authorized, read-only SQL reports. Export and pagination share one query.
extension GymReportQueries on GymRepository {
  Future<GymReport> readReport(
    GymReportFilter filter, {
    required String actor,
    bool exportAll = false,
  }) async {
    if (actorId != null && actorId != actor) {
      throw StateError('غير مصرح بقراءة تقارير موظف آخر.');
    }
    if ((filter.start == null) != (filter.end == null) ||
        (filter.start != null && filter.end!.isBefore(filter.start!)) ||
        filter.page < 0 ||
        (filter.recordId != null && filter.recordId!.length > 200) ||
        ![10, 25, 50].contains(filter.pageSize)) {
      throw ArgumentError('فترة أو ترقيم صفحات غير صالح.');
    }
    if (filter.status.isNotEmpty &&
        !filter.kind.statuses.containsKey(filter.status)) {
      throw ArgumentError('فلتر التقرير غير صالح.');
    }
    const validCatalogKinds = {'plan', 'type', 'price'};
    if ((filter.kind != GymReportKind.catalog &&
            filter.catalogKinds.isNotEmpty) ||
        !validCatalogKinds.containsAll(filter.catalogKinds)) {
      throw ArgumentError('Unsupported catalog search category.');
    }
    return db.transaction(() async {
      final staff =
          await (db.select(db.localStaffAccounts)
                ..where((s) => s.id.equals(actor) & s.enabled.equals(true)))
              .getSingleOrNull();
      if (staff == null) throw StateError('يلزم تسجيل الدخول لقراءة التقارير.');
      await BranchAuthorizationService(
        db,
      ).requireAccess(userId: actor, branchId: branchId);
      if (filter.kind.financial && !['owner', 'manager'].contains(staff.role)) {
        throw StateError('ليس لديك صلاحية الاطلاع على هذا التقرير.');
      }
      final spec = _reportSql(filter.kind);
      final now = _businessClock.nowUtc();
      final variables = <Variable>[
        Variable<String>(branchId),
        Variable<String>(_reportIso(_businessClock.cairoDate(now))),
        Variable<DateTime>(now),
      ];
      final conditions = <String>['1=1'];
      if (filter.start != null) {
        if (spec.dateOnly) {
          conditions.add('_date >= ? AND _date <= ?');
          variables.addAll([
            Variable<String>(_reportIso(filter.start!)),
            Variable<String>(_reportIso(filter.end!)),
          ]);
        } else if (filter.kind == GymReportKind.expenses) {
          conditions.add('_date >= ? AND _date < ?');
          variables.addAll([
            Variable<int>(
              _businessClock
                  .cairoDayStartUtc(filter.start!)
                  .millisecondsSinceEpoch,
            ),
            Variable<int>(
              _businessClock
                  .cairoNextDayStartUtc(filter.end!)
                  .millisecondsSinceEpoch,
            ),
          ]);
        } else {
          conditions.add('_date >= ? AND _date < ?');
          variables.addAll([
            Variable<DateTime>(_businessClock.cairoDayStartUtc(filter.start!)),
            Variable<DateTime>(
              _businessClock.cairoNextDayStartUtc(filter.end!),
            ),
          ]);
        }
      }
      if (filter.status.isNotEmpty) {
        conditions.add("instr(',' || _status || ',', ?) > 0");
        variables.add(Variable<String>(',${filter.status},'));
      }
      if (filter.recordId != null && filter.recordId!.isNotEmpty) {
        conditions.add('_id = ?');
        variables.add(Variable<String>(filter.recordId!));
      }
      if (filter.kind == GymReportKind.catalog &&
          filter.catalogKinds.isNotEmpty) {
        final selectedKinds = validCatalogKinds
            .where(filter.catalogKinds.contains)
            .toList(growable: false);
        conditions.add(
          '(${List.filled(selectedKinds.length, "instr(',' || _status || ',', ?) > 0").join(' OR ')})',
        );
        variables.addAll(
          selectedKinds.map((kind) => Variable<String>(',$kind,')),
        );
      }
      if (filter.kind == GymReportKind.sessions ||
          filter.kind == GymReportKind.expenses) {
        if (filter.planId.isNotEmpty) {
          conditions.add('_plan = ?');
          variables.add(Variable(filter.planId));
        }
        if (filter.staffId.isNotEmpty) {
          conditions.add('_staff = ?');
          variables.add(Variable(filter.staffId));
        }
      }
      var search = filter.search.trim().toLowerCase();
      for (var i = 0; i < 10; i++) {
        search = search
            .replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i')
            .replaceAll('۰۱۲۳۴۵۶۷۸۹'[i], '$i');
      }
      if (search.isNotEmpty) {
        conditions.add('instr(lower(_search), ?) > 0');
        variables.add(Variable<String>(search));
      }
      final common =
          '''WITH scope AS (SELECT ? AS branch, ? AS today, ? AS now),
        m AS (SELECT * FROM members WHERE branch_id = (SELECT branch FROM scope)),
        s AS (SELECT * FROM subscriptions WHERE branch_id = (SELECT branch FROM scope)),
        report AS (${spec.sql})''';
      final where = conditions.join(' AND ');
      final aggregate = await db
          .customSelect(
            '$common SELECT COUNT(*) AS n, COALESCE(SUM(_amount),0) AS total FROM report WHERE $where',
            variables: variables,
          )
          .getSingle();
      final count = aggregate.read<int>('n');
      // Avoid silently printing a truncated report or exhausting desktop memory.
      if (exportAll && count > 20000) {
        throw StateError('التقرير يتجاوز 20000 سجل. حدد فترة أصغر للطباعة.');
      }
      final rows = await db
          .customSelect(
            '$common SELECT * FROM report WHERE $where ORDER BY _date ${filter.ascending ? 'ASC' : 'DESC'}, _id LIMIT ? OFFSET ?',
            variables: [
              ...variables,
              Variable<int>(exportAll ? 20000 : filter.pageSize),
              Variable<int>(exportAll ? 0 : filter.page * filter.pageSize),
            ],
          )
          .get();
      final metrics = <String, int>{};
      final breakdowns = <String, Map<String, int>>{};
      if (filter.kind == GymReportKind.sessions) {
        final totals = await db
            .customSelect(
              '$common SELECT COUNT(*) n, COALESCE(SUM(_sales),0) sales, COALESCE(SUM(_amount),0) paid, COALESCE(SUM(_refund),0) refunded, COALESCE(SUM(_cash),0) cash, COALESCE(SUM(_transfer),0) transfer, COALESCE(SUM(_visit),0) visits, COALESCE(1.0*SUM(_sales)/NULLIF(SUM(_active),0),0) average FROM report WHERE $where',
              variables: variables,
            )
            .getSingle();
        metrics.addAll({
          'sessionCount': count,
          'sessionSales': totals.read<int>('sales'),
          'sessionCollected': totals.read<int>('paid'),
          'sessionRefunded': totals.read<int>('refunded'),
          'sessionNet': totals.read<int>('paid') - totals.read<int>('refunded'),
          'cashbaaa80': totals.read<int>('cash'),
          'transfer0326e4': totals.read<int>('transfer'),
          'sessionDue': 0,
          'sessionVisits': totals.read<int>('visits'),
          'sessionAverage': totals.read<double>('average').round(),
        });
        final groups = await db
            .customSelect(
              '$common SELECT MAX(c3) label,COUNT(*) n FROM report WHERE $where GROUP BY _plan',
              variables: variables,
            )
            .get();
        breakdowns['sessionByPackage'] = {
          for (final r in groups) r.read<String>('label'): r.read<int>('n'),
        };
        final days = await db
            .customSelect(
              '$common SELECT (_date / 3600) * 3600 AS _date,COUNT(*) n FROM report WHERE $where GROUP BY (_date / 3600)',
              variables: variables,
            )
            .get();
        final daily = <String, int>{};
        for (final r in days) {
          final day = GymReport.date(
            _businessClock.cairoDate(r.read<DateTime>('_date')),
          );
          daily[day] = (daily[day] ?? 0) + r.read<int>('n');
        }
        breakdowns['sessionDaily'] = daily;
      }
      final branch = await (db.select(
        db.branches,
      )..where((b) => b.id.equals(branchId))).getSingle();
      final appliedFilters = <String, String>{};
      if (filter.planId.isNotEmpty) {
        final selected = await (db.select(
          db.membershipPlans,
        )..where((p) => p.id.equals(filter.planId))).getSingleOrNull();
        if (selected != null) appliedFilters['packagebcbc89'] = selected.nameAr;
      }
      if (filter.staffId.isNotEmpty) {
        final selected = await (db.select(
          db.localStaffAccounts,
        )..where((p) => p.id.equals(filter.staffId))).getSingleOrNull();
        if (selected != null) {
          appliedFilters['staffMember130fe1'] = selected.displayName;
        }
      }
      return GymReport(
        appliedFilters: appliedFilters,
        filter: filter,
        count: count,
        metrics: metrics,
        breakdowns: breakdowns,
        branchName: branch.name,
        totalMinor: spec.hasTotal ? aggregate.read<int>('total') : null,
        rows: rows
            .map(
              (r) => GymReportRow(
                r.read<String>('_id'),
                [
                  for (var i = 0; i < spec.formats.length; i++)
                    _reportCell(r.data['c$i'], spec.formats[i]),
                ],
                rawCells: [
                  for (var i = 0; i < spec.formats.length; i++) r.data['c$i'],
                ],
                formats: spec.formats,
                category: r.read<String>('_status').split(',').first,
              ),
            )
            .toList(growable: false),
      );
    });
  }

  String _reportCell(Object? value, String format) {
    if (format == 'actor' && value == null) return 'موظف سابق';
    if (value == null || value == '') return '—';
    if (format == 'money') return GymReport.money((value as num).toInt());
    if (format == 'instant' || format == 'time') {
      final seconds = (value as num).toInt();
      if (seconds <= 0) return '—';
      final instant = DateTime.fromMillisecondsSinceEpoch(
        seconds * 1000,
        isUtc: true,
      );
      final local = _businessClock.cairoLocalDateTime(instant);
      final time =
          '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
      return format == 'time' ? time : '${GymReport.date(local)} $time';
    }
    return '$value';
  }
}

String _reportIso(DateTime day) => day.toIso8601String().substring(0, 10);

class _ReportSql {
  const _ReportSql(
    this.sql,
    this.formats, {
    this.dateOnly = false,
    this.hasTotal = false,
  });
  final String sql;
  final List<String> formats;
  final bool dateOnly, hasTotal;
}

const _reportBalance = '''s.final_price_minor
 + COALESCE((SELECT SUM(CASE WHEN type='charge' THEN amount_minor ELSE -amount_minor END) FROM financial_adjustments a WHERE a.subscription_id=s.id),0)
 - COALESCE((SELECT SUM(amount_minor) FROM payments p WHERE p.subscription_id=s.id AND p.voided_at IS NULL),0)
 + COALESCE((SELECT SUM(r.amount_minor) FROM refunds r JOIN payments p ON p.id=r.payment_id WHERE r.subscription_id=s.id AND p.voided_at IS NULL),0)''';

_ReportSql _reportSql(GymReportKind kind) {
  const member = "m.name || ' / ' || m.member_code";
  const search = "m.name || ' ' || m.member_code || ' ' || m.phone";
  const actor = 'u.display_name';
  const method = "CASE p.method WHEN 'cash' THEN 'نقدي' ELSE 'تحويل' END";
  switch (kind) {
    case GymReportKind.sessions:
      return _ReportSql(
        '''SELECT x.id _id,x.created_at _date,COALESCE(p.amount_minor,0) _amount,
        CASE WHEN x.cancelled_at IS NOT NULL THEN 'cancelled' ELSE x.collection_status END _status,
        COALESCE(x.trainee_name,'') || ' ' || COALESCE(x.phone,'') || ' ' || x.plan_name_snapshot || ' ' || x.id _search,
        x.plan_id _plan,x.actor_id _staff,CASE WHEN x.cancelled_at IS NULL THEN 1 ELSE 0 END _active,CASE WHEN x.cancelled_at IS NULL THEN x.price_minor ELSE 0 END _sales,
        COALESCE((SELECT SUM(r.amount_minor) FROM refunds r WHERE r.payment_id=p.id),0) _refund,
        CASE WHEN p.method='cash' THEN p.amount_minor ELSE 0 END _cash,
        CASE WHEN p.method='transfer' THEN p.amount_minor ELSE 0 END _transfer,
        CASE WHEN x.cancelled_at IS NULL THEN x.actual_visit ELSE 0 END _visit,
        x.id c0,COALESCE(x.trainee_name,'—') c1,x.phone c2,x.plan_name_snapshot c3,x.price_minor c4,
        COALESCE(p.amount_minor,0) c5,COALESCE((SELECT SUM(r.amount_minor) FROM refunds r WHERE r.payment_id=p.id),0) c6,
        0 c7,x.created_at c8,u.display_name c9,
        CASE WHEN x.cancelled_at IS NOT NULL THEN 'cancelled' ELSE x.collection_status END c10,
        CASE p.method WHEN 'cash' THEN 'نقدي' WHEN 'transfer' THEN 'تحويل' ELSE '—' END c11
        FROM single_sessions x LEFT JOIN payments p ON p.session_id=x.id AND p.voided_at IS NULL
        LEFT JOIN local_staff_accounts u ON u.id=x.actor_id WHERE x.branch_id=(SELECT branch FROM scope)''',
        [
          'text',
          'text',
          'text',
          'text',
          'money',
          'money',
          'money',
          'money',
          'instant',
          'actor',
          'text',
          'text',
        ],
        hasTotal: true,
      );

    case GymReportKind.expenses:
      return _ReportSql(
        '''SELECT e.id _id,e.expense_at _date,
          CASE WHEN e.voided_at IS NULL THEN e.amount_minor ELSE 0 END _amount,
          e.method || CASE WHEN e.voided_at IS NULL THEN ',active' ELSE ',voided' END _status,
          e.description || ' ' || coalesce(e.notes,'') || ' ' || coalesce(u.display_name,'') _search,
          e.description c0,e.expense_at c1,e.method c2,e.amount_minor c3,
          CASE WHEN e.voided_at IS NULL THEN 'active' ELSE 'voided' END c4,
          u.display_name c5,coalesce(e.notes,e.void_reason,'') c6,
          e.created_by _staff
          FROM expenses e LEFT JOIN local_staff_accounts u ON u.id=e.created_by
          WHERE e.branch_id=(SELECT branch FROM scope)''',
        ['text', 'instant', 'text', 'money', 'text', 'actor', 'text'],
        hasTotal: true,
      );
    case GymReportKind.members:
      return _ReportSql(
        '''SELECT id _id,created_at _date,0 _amount,
        CASE WHEN archived_at IS NULL THEN 'active' ELSE 'archived' END _status,
        name || ' ' || member_code || ' ' || phone _search,
        name c0,member_code c1,phone c2,created_at c3,
        CASE WHEN archived_at IS NULL THEN 'حالي' ELSE 'محذوف' END c4 FROM m''',
        ['text', 'text', 'text', 'instant', 'text'],
      );
    case GymReportKind.subscriptions:
      return _ReportSql(
        '''SELECT s.id _id,s.created_at _date,s.final_price_minor _amount,
        CASE WHEN s.status='cancelled' THEN 'cancelled,' ELSE '' END || CASE WHEN s.previous_subscription_id IS NULL THEN 'new' ELSE 'renewal' END _status,
        $search || ' ' || s.plan_name_snapshot || ' ' || s.membership_type_name_snapshot _search,
        $member c0,s.plan_name_snapshot || ' / ' || s.membership_type_name_snapshot c1,
        s.start_date c2,s.end_date_inclusive c3,CASE WHEN s.previous_subscription_id IS NULL THEN 'جديد' ELSE 'تجديد' END c4,
        CASE WHEN s.status='cancelled' AND (s.cancelled_effective_at IS NULL OR s.cancelled_effective_at <= (SELECT now FROM scope)) THEN 'ملغي'
        WHEN s.start_date > (SELECT today FROM scope) THEN 'قادم'
        WHEN s.end_date_inclusive < (SELECT today FROM scope) THEN 'منتهي'
        WHEN EXISTS(SELECT 1 FROM membership_freezes f WHERE f.subscription_id=s.id AND f.status='active' AND f.start_date <= (SELECT today FROM scope) AND f.end_date >= (SELECT today FROM scope)) THEN 'مجمد'
        ELSE 'ساري' END c5,s.final_price_minor c6 FROM s JOIN m ON m.id=s.member_id''',
        ['text', 'text', 'text', 'text', 'text', 'text', 'money'],
        hasTotal: true,
      );
    case GymReportKind.collections:
      return _ReportSql(
        '''SELECT p.id _id,p.paid_at _date,CASE WHEN p.voided_at IS NULL THEN p.amount_minor ELSE 0 END _amount,
        p.method || CASE WHEN p.voided_at IS NOT NULL THEN ',void' ELSE '' END _status,COALESCE($search, x.trainee_name || ' ' || COALESCE(x.phone,''), x.id) _search,
        COALESCE($member,x.trainee_name,x.id) c0,p.paid_at c1,$method c2,CASE WHEN p.voided_at IS NULL THEN 'صحيح' ELSE 'معكوس' END c3,$actor c4,p.amount_minor c5,CASE WHEN p.session_id IS NULL THEN 'اشتراك' ELSE 'حصة فردية' END c6
        FROM payments p LEFT JOIN s ON s.id=p.subscription_id LEFT JOIN m ON m.id=s.member_id LEFT JOIN single_sessions x ON x.id=p.session_id LEFT JOIN local_staff_accounts u ON u.id=p.recorded_by WHERE p.branch_id=(SELECT branch FROM scope)
        UNION ALL SELECT sm.id,sm.at,sm.amount_minor,sm.method,
          COALESCE(sp.name,'')||' '||d.number,
          COALESCE(sp.name,'#'||d.number),sm.at,
          CASE sm.method WHEN 'cash' THEN 'نقدي' WHEN 'transfer' THEN 'تحويل' ELSE 'محفظة — تسجيل يدوي' END,
          'صحيح',COALESCE(u.display_name,sm.actor_id),sm.amount_minor,'المتجر'
        FROM store_valid_money_movements sm JOIN store_documents d ON d.id=sm.document_id
        LEFT JOIN store_parties sp ON sp.id=d.party_id LEFT JOIN local_staff_accounts u ON u.id=sm.actor_id
        WHERE sm.branch_id=(SELECT branch FROM scope) AND sm.kind='sale_collection' ''',
        ['text', 'instant', 'text', 'text', 'actor', 'money', 'text'],
        hasTotal: true,
      );
    case GymReportKind.refunds:
      return _ReportSql(
        '''SELECT r.id _id,r.refunded_at _date,CASE WHEN p.voided_at IS NULL THEN r.amount_minor ELSE 0 END _amount,r.method _status,COALESCE($search,x.trainee_name,x.id) || ' ' || r.reason _search,
        COALESCE($member,x.trainee_name,x.id) c0,r.refunded_at c1,CASE r.method WHEN 'cash' THEN 'نقدي' ELSE 'تحويل' END c2,r.reason c3,$actor c4,
        CASE WHEN p.voided_at IS NULL THEN 'صحيح' ELSE 'دفعة معكوسة' END c5,r.amount_minor c6
        FROM refunds r JOIN payments p ON p.id=r.payment_id LEFT JOIN s ON s.id=r.subscription_id LEFT JOIN m ON m.id=s.member_id LEFT JOIN single_sessions x ON x.id=p.session_id LEFT JOIN local_staff_accounts u ON u.id=r.recorded_by WHERE r.branch_id=(SELECT branch FROM scope)
        UNION ALL SELECT sm.id,sm.at,sm.amount_minor,sm.method,
          COALESCE(sp.name,'')||' '||d.number||' '||d.notes,
          COALESCE(sp.name,'#'||d.number),sm.at,
          CASE sm.method WHEN 'cash' THEN 'نقدي' WHEN 'transfer' THEN 'تحويل' ELSE 'محفظة — تسجيل يدوي' END,
          d.notes,COALESCE(u.display_name,sm.actor_id),'صحيح',sm.amount_minor
        FROM store_valid_money_movements sm JOIN store_documents d ON d.id=sm.document_id
        LEFT JOIN store_parties sp ON sp.id=d.party_id LEFT JOIN local_staff_accounts u ON u.id=sm.actor_id
        WHERE sm.branch_id=(SELECT branch FROM scope) AND sm.kind='customer_refund' ''',
        ['text', 'instant', 'text', 'text', 'actor', 'text', 'money'],
        hasTotal: true,
      );
    case GymReportKind.adjustments:
      return _ReportSql(
        '''SELECT a.id _id,a.created_at _date,CASE a.type WHEN 'charge' THEN a.amount_minor ELSE -a.amount_minor END _amount,a.type _status,$search || ' ' || a.reason _search,
        $member c0,a.created_at c1,CASE a.type WHEN 'charge' THEN 'مديونية' ELSE 'إعفاء' END c2,a.reason c3,$actor c4,a.amount_minor c5
        FROM financial_adjustments a JOIN s ON s.id=a.subscription_id JOIN m ON m.id=s.member_id LEFT JOIN local_staff_accounts u ON u.id=a.actor_id''',
        ['text', 'instant', 'text', 'text', 'actor', 'money'],
        hasTotal: true,
      );
    case GymReportKind.balances:
      return _ReportSql(
        '''SELECT s.id _id,s.start_date _date,($_reportBalance) _amount,s.status _status,$search _search,
        $member c0,m.phone c1,s.plan_name_snapshot c2,s.start_date c3,s.end_date_inclusive c4,
        CASE WHEN s.status='cancelled' THEN 'اشتراك ملغي' ELSE 'محفوظ' END c5,($_reportBalance) c6 FROM s JOIN m ON m.id=s.member_id WHERE ($_reportBalance)>0''',
        ['text', 'text', 'text', 'text', 'text', 'text', 'money'],
        dateOnly: true,
        hasTotal: true,
      );
    case GymReportKind.freezes:
      return _ReportSql(
        '''SELECT f.id _id,f.start_date _date,0 _amount,f.status _status,$search _search,
        $member c0,s.plan_name_snapshot c1,f.start_date c2,f.end_date c3,CASE f.status WHEN 'active' THEN 'مسجل' ELSE 'ملغي' END c4,$actor c5
        FROM membership_freezes f JOIN s ON s.id=f.subscription_id JOIN m ON m.id=f.member_id LEFT JOIN local_staff_accounts u ON u.id=f.created_by''',
        ['text', 'text', 'text', 'text', 'text', 'actor'],
        dateOnly: true,
      );
    case GymReportKind.attendance:
      return _ReportSql(
        '''SELECT a.id _id,a.business_date _date,0 _amount,
        CASE WHEN a.check_out_at IS NULL THEN 'open' ELSE COALESCE(a.checkout_type,'') END || CASE WHEN a.override_reason_code IS NULL THEN '' ELSE ',override' END _status,$search || ' ' || COALESCE(u.display_name,'') _search,
        $member c0,s.plan_name_snapshot c1,a.business_date c2,a.check_in_at c3,a.check_out_at c4,
        CASE WHEN a.check_out_at IS NULL THEN NULL ELSE CAST((a.check_out_at-a.check_in_at)/60 AS INTEGER) END c5,
        CASE WHEN a.check_out_at IS NULL THEN 'داخل الجيم' WHEN a.checkout_type='automatic' THEN 'إغلاق تلقائي' ELSE 'انصراف يدوي' END c6,
        COALESCE(o.label_ar,a.override_reason_code,'—') c7,$actor c8
        FROM attendance_visits a JOIN m ON m.id=a.member_id LEFT JOIN s ON s.id=a.subscription_id
        LEFT JOIN local_staff_accounts u ON u.id=a.staff_id LEFT JOIN attendance_override_reasons o ON o.code=a.override_reason_code
        WHERE a.branch_id=(SELECT branch FROM scope)''',
        [
          'text',
          'text',
          'text',
          'time',
          'time',
          'text',
          'text',
          'text',
          'actor',
        ],
        dateOnly: true,
      );
    case GymReportKind.catalog:
      return _ReportSql(
        '''SELECT id _id,updated_at _date,0 _amount,'plan' || CASE WHEN archived_at IS NOT NULL THEN ',archived' ELSE '' END _status,name_ar || ' ' || code _search,
        name_ar c0,code c1,'باقة' c2,CASE WHEN archived_at IS NOT NULL THEN 'مؤرشف' WHEN is_active=1 THEN 'نشط' ELSE 'موقوف' END c3,updated_at c4,NULL c5 FROM membership_plans
        UNION ALL SELECT id,updated_at,0,'type' || CASE WHEN archived_at IS NOT NULL THEN ',archived' ELSE '' END,name_ar || ' ' || code,
        name_ar,duration_value || CASE duration_unit WHEN 'months' THEN ' شهر تقويمي' ELSE ' يوم' END,'مدة',CASE WHEN archived_at IS NOT NULL THEN 'مؤرشف' WHEN is_active=1 THEN 'نشط' ELSE 'موقوف' END,updated_at,NULL FROM membership_types
        UNION ALL SELECT p.id,p.updated_at,0,'price' || CASE WHEN p.archived_at IS NOT NULL THEN ',archived' ELSE '' END,n.name_ar || ' ' || t.name_ar,
        n.name_ar,t.name_ar,'سعر',CASE WHEN p.archived_at IS NOT NULL THEN 'مؤرشف' WHEN p.is_active=1 THEN 'نشط' ELSE 'موقوف' END,p.updated_at,p.price_minor
        FROM plan_prices p JOIN membership_plans n ON n.id=p.plan_id JOIN membership_types t ON t.id=p.membership_type_id''',
        ['text', 'text', 'text', 'text', 'instant', 'money'],
      );
    case GymReportKind.audit:
      return _ReportSql(
        '''SELECT a.id _id,a.at _date,0 _amount,'' _status,a.action || ' ' || a.entity_type || ' ' || a.entity_id || ' ' || COALESCE(u.display_name,'') _search,
        a.at c0,$actor c1,a.action c2,a.entity_type c3,a.entity_id c4 FROM audit_logs a LEFT JOIN local_staff_accounts u ON u.id=a.actor_id WHERE a.branch_id=(SELECT branch FROM scope)''',
        ['instant', 'actor', 'text', 'text', 'text'],
      );
  }
}
