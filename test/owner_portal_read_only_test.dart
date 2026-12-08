import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/owner_portal.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/cloud/owner_access.dart';
import 'package:top_gym_app/domain/business_clock.dart';

void main() {
  testWidgets('owner signs in and reads member and attendance views only', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = _TestOwnerAuth();
    final repository = _TestOwnerRepository();
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildTopGymTheme(Brightness.light),
          home: OwnerPortal(auth: auth, repository: repository),
        ),
      ),
    );

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'owner@topgym.invalid',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Local-test-passphrase',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'تسجيل الدخول'));
    await tester.pumpAndSettle();

    expect(auth.isAuthenticated, isTrue);
    expect(find.text('بوابة المالك'), findsOneWidget);
    expect(find.text('فرع الاختبار'), findsOneWidget);
    expect(find.textContaining('بيانات للعرض فقط'), findsOneWidget);
    expect(find.text('عضو سحابي'), findsNothing);

    await tester.tap(find.text('الأعضاء').last);
    await tester.pumpAndSettle();
    expect(find.text('عضو سحابي'), findsOneWidget);
    expect(find.text('TG-OWNER-01'), findsOneWidget);
    expect(find.text('جيم فقط'), findsOneWidget);
    final memberTable = tester.widget<DataTable>(find.byType(DataTable));
    expect(
      memberTable.columns.every(
        (column) => column.headingRowAlignment == MainAxisAlignment.center,
      ),
      isTrue,
    );
    expect(find.byIcon(Icons.edit), findsNothing);
    expect(find.widgetWithText(FilledButton, 'إضافة عضو'), findsNothing);

    await tester.tap(find.text('الحضور').last);
    await tester.pumpAndSettle();
    expect(find.text('عضو سحابي'), findsOneWidget);
    expect(find.text('داخل النادي'), findsOneWidget);
    expect(find.byIcon(Icons.logout), findsWidgets); // Sign-out only.

    await tester.tap(find.byTooltip('تسجيل الخروج'));
    await tester.pumpAndSettle();
    expect(auth.isAuthenticated, isFalse);
    expect(find.text('تسجيل الدخول'), findsOneWidget);
    expect(find.text('عضو سحابي'), findsNothing);
    await auth.dispose();
  });
}

class _TestOwnerAuth implements OwnerPortalAuth {
  final _signOut = StreamController<void>.broadcast();
  @override
  bool isAuthenticated = false;

  @override
  Stream<void> get signedOut => _signOut.stream;

  @override
  Future<void> signIn({required String email, required String password}) async {
    if (email != 'owner@topgym.invalid' || password.length < 12) {
      throw StateError('Invalid local widget-test credentials.');
    }
    isAuthenticated = true;
  }

  @override
  Future<void> signOut() async {
    isAuthenticated = false;
    _signOut.add(null);
  }

  Future<void> dispose() => _signOut.close();
}

class _TestOwnerRepository implements OwnerPortalReadRepository {
  _TestOwnerRepository() {
    final now = DateTime.now().toUtc();
    final today = BusinessClock().cairoDate(now);
    final todayKey = _dateKey(today);
    final expiry = _dateKey(today.add(const Duration(days: 30)));
    _members = [
      {
        'entity_type': 'member',
        'entity_id': _memberId,
        'state': {
          'member_code': 'TG-OWNER-01',
          'name': 'عضو سحابي',
          'phone': '01000000000',
        },
        'row_version': 1,
        'updated_at': now.toIso8601String(),
      },
    ];
    _subscriptions = [
      {
        'entity_type': 'subscription',
        'entity_id': '335890b5-4f87-4c96-a5c4-f523f57e7345',
        'state': {
          'member_id': _memberId,
          'plan_name': 'جيم فقط',
          'status': 'active',
          'start_date': todayKey,
          'end_date_inclusive': expiry,
        },
        'row_version': 1,
        'updated_at': now.toIso8601String(),
      },
    ];
    _visits = [
      {
        'entity_type': 'attendance_visit',
        'entity_id': '6d312155-edb4-42a5-bc92-dfd2068da531',
        'state': {
          'member_id': _memberId,
          'business_date': todayKey,
          'check_in_at': now.toIso8601String(),
          'auto_checkout_due_at': now
              .add(const Duration(minutes: 60))
              .toIso8601String(),
          'check_out_at': null,
        },
        'row_version': 1,
        'updated_at': now.toIso8601String(),
      },
    ];
    _lastSync = now;
  }

  static const _organizationId = '9cf9712e-733f-4a9c-9f40-e28ef9279da0';
  static const _memberId = '643f913a-d409-407d-bf8c-4cb854f7a88d';
  late final List<Map<String, dynamic>> _members;
  late final List<Map<String, dynamic>> _subscriptions;
  late final List<Map<String, dynamic>> _visits;
  late final DateTime _lastSync;

  @override
  Future<List<Map<String, dynamic>>> organizations() async => [
    {'id': _organizationId, 'name': 'فرع الاختبار'},
  ];

  @override
  Future<List<Map<String, dynamic>>> entities({
    required String organizationId,
    String? entityType,
    int limit = 100,
  }) async {
    if (organizationId != _organizationId) return [];
    final rows = switch (entityType) {
      'member' => _members,
      'subscription' => _subscriptions,
      'attendance_visit' => _visits,
      _ => <Map<String, dynamic>>[],
    };
    return rows.take(limit).toList();
  }

  @override
  Future<DateTime?> lastSuccessfulSync(String organizationId) async =>
      organizationId == _organizationId ? _lastSync : null;
}

String _dateKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
