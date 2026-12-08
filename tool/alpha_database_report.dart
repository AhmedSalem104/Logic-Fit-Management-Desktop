import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

void main(List<String> args) {
  if (args.length != 1) {
    throw ArgumentError('Pass one SQLite database path.');
  }

  final database = sqlite3.open(args.single, mode: OpenMode.readOnly);
  try {
    int count(String table, [String? where]) =>
        database
                .select('SELECT COUNT(*) AS count FROM $table${where ?? ''}')
                .single['count']
            as int;

    int sum(String table, String column, [String? where]) =>
        database
                .select(
                  'SELECT COALESCE(SUM($column), 0) AS total FROM $table${where ?? ''}',
                )
                .single['total']
            as int;

    final integrity = database
        .select('PRAGMA integrity_check')
        .single
        .values
        .first;
    final report = <String, Object?>{
      'integrity': integrity,
      'members': count('members'),
      'subscriptions': count('subscriptions'),
      'payments': count('payments'),
      'validPaymentsMinor': sum(
        'payments',
        'amount_minor',
        ' WHERE voided_at IS NULL',
      ),
      'refunds': count('refunds'),
      'refundsMinor': sum('refunds', 'amount_minor'),
      'financialAdjustments': count('financial_adjustments'),
      'attendanceVisits': count('attendance_visits'),
      'auditLogs': count('audit_logs'),
      'pendingOutbox': count('sync_outbox', " WHERE state = 'pending'"),
      'outboxOperations': count('sync_outbox'),
    };
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(report));
  } finally {
    database.close();
  }
}
