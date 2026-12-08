import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';

enum GymReportKind {
  members,
  subscriptions,
  collections,
  refunds,
  adjustments,
  balances,
  freezes,
  attendance,
  catalog,
  audit,
  sessions,
  expenses;

  String get title => localizedTitle(L10n.current);

  String localizedTitle(L10n strings) => [
    strings.message('members8beec9'),
    strings.message('subscriptionsRenewals12fb40'),
    strings.message('receipts5a1cd4'),
    strings.message('refundsd2279a'),
    strings.message('adjustments639b8c'),
    strings.message('outstandingBalances69bc28'),
    strings.message('freezec54209'),
    strings.message('attendanceCheckout9e99a9'),
    strings.message('membershipCatalog10ccd4'),
    strings.message('transactionHistory003826'),
    strings.message('sessionReport'),
    strings.message('expensesTitle'),
  ][index];

  bool get financial => const {
    subscriptions,
    collections,
    refunds,
    adjustments,
    balances,
    audit,
    expenses,
  }.contains(this);

  String get dateMeaning => localizedDateMeaning(L10n.current);

  String localizedDateMeaning(L10n strings) => switch (this) {
    members => strings.message('registrationDate53187a'),
    subscriptions => strings.message('membershipCreationDate155755'),
    collections => strings.message('actualCollectionDateb31ffd'),
    refunds => strings.message('refundDate456b40'),
    adjustments => strings.message('adjustmentDate18e4bb'),
    balances => strings.message('membershipStartDateCurrentBalance7c2e01'),
    freezes => strings.message('freezeStart24af0f'),
    attendance => strings.message('visitDateInCairoTime9af53a'),
    catalog => strings.message('lastModifiedSharedCatalogAcrossBranchesaea7d4'),
    audit => strings.message('transactionDateea54bc'),
    sessions => strings.message('transactionDateea54bc'),
    expenses => strings.message('expenseDate'),
  };

  List<String> get columns => localizedColumns(L10n.current);

  List<String> localizedColumns(L10n strings) => switch (this) {
    sessions => [
      for (final key in [
        'sessionId',
        'sessionVisitor',
        'phone760c65',
        'packagebcbc89',
        'sessionPrice',
        'sessionCollected',
        'sessionRefunded',
        'sessionDue',
        'dated94d70',
        'staffMember130fe1',
        'statusd63704',
        'method30bc75',
      ])
        strings.message(key),
    ],
    expenses => [
      strings.message('expenseDescription'),
      strings.message('expenseDate'),
      strings.message('method30bc75'),
      strings.message('amount070521'),
      strings.message('statusd63704'),
      strings.message('staffMember130fe1'),
      strings.message('notes480656'),
    ],
    members => [
      strings.message('member02e6a3'),
      strings.message('memberCode8522fb'),
      strings.message('phone760c65'),
      strings.message('registration26dded'),
      strings.message('statusd63704'),
    ],
    subscriptions => [
      strings.message('memberCode2f73db'),
      strings.message('packageDurationaebbaa'),
      strings.message('start76f96e'),
      strings.message('end4d4677'),
      strings.message('type033626'),
      strings.message('statusd63704'),
      strings.message('salesValuedae06b'),
    ],
    collections => [
      strings.message('memberCode2f73db'),
      strings.message('collections03c2fc'),
      strings.message('method30bc75'),
      strings.message('statusd63704'),
      strings.message('staffMember130fe1'),
      strings.message('amount070521'),
      strings.message('collectionSource'),
    ],
    refunds => [
      strings.message('memberCode2f73db'),
      strings.message('refund83e3bd'),
      strings.message('method30bc75'),
      strings.message('reasona2e93d'),
      strings.message('staffMember130fe1'),
      strings.message('statusd63704'),
      strings.message('amount070521'),
    ],
    adjustments => [
      strings.message('memberCode2f73db'),
      strings.message('dated94d70'),
      strings.message('type033626'),
      strings.message('reasona2e93d'),
      strings.message('staffMember130fe1'),
      strings.message('amount070521'),
    ],
    balances => [
      strings.message('memberCode2f73db'),
      strings.message('phone760c65'),
      strings.message('packagebcbc89'),
      strings.message('start76f96e'),
      strings.message('end4d4677'),
      strings.message('statusd63704'),
      strings.message('amountDuecfbd76'),
    ],
    freezes => [
      strings.message('memberCode2f73db'),
      strings.message('packagebcbc89'),
      strings.message('start76f96e'),
      strings.message('end4d4677'),
      strings.message('statusd63704'),
      strings.message('staffMember130fe1'),
    ],
    attendance => [
      strings.message('memberCode2f73db'),
      strings.message('packagebcbc89'),
      strings.message('visite3e096'),
      strings.message('checkIn3337f2'),
      strings.message('checkout642d83'),
      strings.message('minb03018'),
      strings.message('statusd63704'),
      strings.message('override458386'),
      strings.message('staffMember130fe1'),
    ],
    catalog => [
      strings.message('name0a9249'),
      strings.message('codeDuration5a2d62'),
      strings.message('type033626'),
      strings.message('statusd63704'),
      strings.message('lastModified2d56dc'),
      strings.message('priceb6aa0c'),
    ],
    audit => [
      strings.message('dated94d70'),
      strings.message('staffMember130fe1'),
      strings.message('operationf8046d'),
      strings.message('recordTypef69b2d'),
      strings.message('recordId386538'),
    ],
  };

  Map<String, String> get statuses => localizedStatuses(L10n.current);

  Map<String, String> localizedStatuses(L10n strings) => switch (this) {
    members => {
      'active': strings.message('currentMembers817e01'),
      'archived': strings.message('archivedMembersace474'),
    },
    subscriptions => {
      'new': strings.message('newSubscriptions470a2c'),
      'renewal': strings.message('renewals62636a'),
      'cancelled': strings.message('cancelled41273c'),
    },
    collections => {
      'cash': strings.message('cashbaaa80'),
      'transfer': strings.message('transfer0326e4'),
      'void': strings.message('reversed8dae5e'),
    },
    refunds => {
      'cash': strings.message('cashbaaa80'),
      'transfer': strings.message('transfer0326e4'),
    },
    adjustments => {
      'charge': strings.message('charge03cb19'),
      'waiver': strings.message('waiver1ebdf6'),
    },
    balances => {},
    freezes => {
      'active': strings.message('active939bb4'),
      'cancelled': strings.message('cancelled91b1e1'),
    },
    attendance => {
      'open': strings.message('insideGymdeff6d'),
      'manual': strings.message('manualCheckouts890c98'),
      'automatic': strings.message('automaticCheckouts8a9191'),
      'override': strings.message('override153b92'),
    },
    catalog => {
      'plan': strings.message('packagesbb94fc'),
      'type': strings.message('durations364c98'),
      'price': strings.message('pricesd3d452'),
      'archived': strings.message('archived5867aa'),
    },
    audit => {},
    sessions => {
      'paid': strings.message('sessionPaid'),
      'partial': strings.message('sessionPartial'),
      'unpaid': strings.message('sessionUnpaid'),
      'cancelled': strings.message('sessionCancelled'),
    },
    expenses => {
      'cash': strings.message('cashbaaa80'),
      'transfer': strings.message('transfer0326e4'),
      'active': strings.message('active41b054'),
      'voided': strings.message('expenseVoidedStatus'),
    },
  };
}

class GymReportFilter {
  const GymReportFilter({
    required this.kind,
    this.start,
    this.end,
    this.search = '',
    this.status = '',
    this.planId = '',
    this.staffId = '',
    this.ascending = false,
    this.page = 0,
    this.pageSize = 25,
    this.catalogKinds = const {},
    this.recordId,
  });
  final GymReportKind kind;
  final DateTime? start, end;
  final String search, status, planId, staffId;
  final bool ascending;
  final int page, pageSize;
  final String? recordId;

  /// Optional SQL-side category restriction for the mixed catalog report.
  /// Valid values are `plan`, `type`, and `price`.
  final Set<String> catalogKinds;
}

class GymReportRow {
  const GymReportRow(
    this.id,
    this.cells, {
    this.rawCells = const [],
    this.formats = const [],
    this.category = '',
  });
  final String id;
  final List<String> cells;
  final List<Object?> rawCells;
  final List<String> formats;
  final String category;
}

class GymReport {
  const GymReport({
    required this.filter,
    required this.rows,
    required this.count,
    required this.branchName,
    this.totalMinor,
    this.metrics = const {},
    this.breakdowns = const {},
    this.appliedFilters = const {},
  });
  final GymReportFilter filter;
  final List<GymReportRow> rows;
  final int count;
  final String branchName;
  final int? totalMinor;
  final Map<String, int> metrics;
  final Map<String, String> appliedFilters;
  final Map<String, Map<String, int>> breakdowns;
  static String money(int value, {String? locale, bool isolate = true}) =>
      TopGymDisplayFormat.moneyMinor(value, locale: locale, isolate: isolate);
  String get scopeLabel => localizedScopeLabel(L10n.current);
  String localizedScopeLabel(L10n strings) =>
      '${filter.kind.localizedDateMeaning(strings)} · ${filter.start == null ? strings.message('allDatesa214cd') : '${date(filter.start!)} — ${date(filter.end!)}'}';

  /// Translate application-owned enum/status columns only. Member, branch,
  /// package and staff names, notes and audit payloads remain exactly as stored.
  List<String> localizedCells(
    GymReportRow row,
    L10n strings, {
    bool isolateMoney = true,
  }) {
    final labelColumns = switch (filter.kind) {
      GymReportKind.members => {4},
      GymReportKind.subscriptions => {4, 5},
      GymReportKind.collections => {2, 3, 6},
      GymReportKind.refunds => {2, 5},
      GymReportKind.adjustments => {2},
      GymReportKind.balances => {5},
      GymReportKind.freezes => {4},
      GymReportKind.attendance => {6, 7},
      GymReportKind.catalog => {2, 3},
      GymReportKind.audit => <int>{},
      GymReportKind.sessions => {10, 11},
      GymReportKind.expenses => {2, 4},
    };
    return [
      for (var i = 0; i < row.cells.length; i++)
        if (i < row.formats.length &&
            row.formats[i] == 'money' &&
            i < row.rawCells.length &&
            row.rawCells[i] is num)
          money(
            (row.rawCells[i] as num).toInt(),
            locale: strings.strings.localeName,
            isolate: isolateMoney,
          )
        else if (i < row.formats.length &&
            row.formats[i] == 'actor' &&
            i < row.rawCells.length &&
            row.rawCells[i] == null)
          strings.known(row.cells[i])
        else if (filter.kind == GymReportKind.sessions && i == 10)
          strings.message(
            {
                  'paid': 'sessionPaid',
                  'partial': 'sessionPartial',
                  'unpaid': 'sessionUnpaid',
                  'cancelled': 'sessionCancelled',
                }[row.cells[i]] ??
                'sessionUnpaid',
          )
        else if (labelColumns.contains(i))
          strings.known(row.cells[i])
        else if (filter.kind == GymReportKind.catalog &&
            i == 1 &&
            row.cells.length > 2 &&
            row.cells[2] == L10n.arabic.message('duration5f08c1'))
          _durationCell(row.cells[i], strings)
        else
          row.cells[i],
    ];
  }

  static String _durationCell(String text, L10n strings) {
    if (!strings.isEnglish) return text;
    final parts = RegExp(r'^(\d+) (.+)$').firstMatch(text);
    return parts == null ? text : '${parts[1]} ${strings.known(parts[2]!)}';
  }

  static String date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}/${value.month.toString().padLeft(2, '0')}/${value.day.toString().padLeft(2, '0')}';
}
