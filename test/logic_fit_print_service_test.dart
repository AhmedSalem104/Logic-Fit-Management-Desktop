import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/services/logic_fit_print_service.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/features/settings/domain/system_settings.dart';
import 'package:top_gym_app/features/reports/domain/gym_report.dart';
import 'package:top_gym_app/l10n/logic_fit_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final member = Member(
    id: 'member-print-1',
    memberCode: 'TG-000321',
    qrToken: 'opaque-member-token-321',
    name: 'Synthetic Print Member',
    phone: '01000000321',
    createdAt: DateTime.utc(2026, 11, 23),
    archivedAt: null,
    rowVersion: 1,
  );
  final subscription = Subscription(
    id: 'subscription-print-1',
    memberId: member.id,
    planId: 'plan-1',
    planNameSnapshot: 'جيم',
    planCodeSnapshot: 'gym_only',
    membershipTypeNameSnapshot: 'شهرية',
    membershipTypeCodeSnapshot: 'monthly',
    durationUnitSnapshot: 'months',
    durationValueSnapshot: 1,
    startDate: DateTime(2026, 11, 1),
    endDateInclusive: DateTime(2026, 11, 30),
    originalPriceMinor: 35000,
    discountType: 'percent',
    discountValue: 10,
    finalPriceMinor: 31500,
    status: 'active',
    createdAt: DateTime.utc(2026, 11, 1),
    rowVersion: 1,
  );
  final payment = Payment(
    id: 'payment-print-1',
    subscriptionId: subscription.id,
    amountMinor: 15000,
    method: 'cash',
    paidAt: DateTime.utc(2026, 11, 23, 10),
    recordedBy: 'staff-print-1',
  );
  const settings = SystemSettings(
    primaryColor: 0xff26385a,
    secondaryColor: 0xff37a989,
    clubName: 'Logic Fit — Test Branch',
    clubPhone: '01000000000',
    clubAddress: 'Cairo',
  );

  test('creates branded QR, membership, and payment PDF documents', () async {
    const service = LogicFitPrintService();

    final qr = await service.buildMemberQrPdf(
      member: member,
      settings: settings,
    );
    final membership = await service.buildSubscriptionPdf(
      member: member,
      subscription: subscription,
      settings: settings,
    );
    final receipt = await service.buildPaymentReceiptPdf(
      member: member,
      subscription: subscription,
      payment: payment,
      settings: settings,
    );

    for (final bytes in [qr, membership, receipt]) {
      expect(utf8.decode(bytes.take(5).toList()), '%PDF-');
      expect(bytes.length, greaterThan(5000));
    }
  });

  test(
    'QR scan payload is opaque and does not contain member phone details',
    () async {
      const service = LogicFitPrintService();
      final payload = service.memberQrPayload(member);
      expect(payload, 'TOPGYM:opaque-member-token-321');
      expect(payload, isNot(contains(member.phone)));
    },
  );

  test(
    'English PDFs use captured document locale for every output type',
    () async {
      L10n.configure('ar');
      const service = LogicFitPrintService();
      final output = Directory('dist/.staging/settings-1.0.33-evidence/pdf');
      await output.create(recursive: true);
      final english = settings.copyWith(locale: 'en');
      final documents = {
        'qr-en': await service.buildMemberQrPdf(
          member: member,
          settings: english,
        ),
        'membership-en': await service.buildSubscriptionPdf(
          member: member,
          subscription: subscription,
          settings: english,
        ),
        'receipt-en': await service.buildPaymentReceiptPdf(
          member: member,
          subscription: subscription,
          payment: payment,
          settings: english,
        ),
      };
      for (final kind in GymReportKind.values) {
        final report = GymReport(
          filter: GymReportFilter(kind: kind),
          rows: const [],
          count: 0,
          branchName: 'Isolated branch',
          totalMinor: kind.financial ? 0 : null,
        );
        documents['report-${kind.name}-en'] = await service.buildReportPdf(
          report: report,
          settings: english,
        );
      }
      for (final entry in documents.entries) {
        expect(utf8.decode(entry.value.take(5).toList()), '%PDF-');
        await File('${output.path}/${entry.key}.pdf').writeAsBytes(entry.value);
      }
      expect(
        L10n.current.isEnglish,
        isFalse,
        reason: 'Printing must not mutate the application locale',
      );
    },
  );
}
