import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/owner_portal.dart';
import 'package:top_gym_app/app/providers.dart';

void main() {
  testWidgets('owner portal fails closed when Supabase is not configured', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseOwnerAuthProvider.overrideWith((ref) => null),
          supabaseOwnerReadRepositoryProvider.overrideWith((ref) => null),
        ],
        child: const MaterialApp(home: OwnerPortal()),
      ),
    );

    expect(find.text('بوابة المالك غير مهيأة'), findsOneWidget);
    expect(find.text('تسجيل الدخول'), findsNothing);
    expect(find.text('إنشاء حساب'), findsNothing);
  });
}
