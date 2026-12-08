import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/domain/calendar_rules.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/domain/money_rules.dart';

void main() {
  group('inclusive calendar-month rules', () {
    test('clips January 31 before deriving inclusive end date', () {
      expect(inclusiveMonthlyEnd(DateTime(2025, 1, 31)), DateTime(2025, 2, 27));
      expect(inclusiveMonthlyEnd(DateTime(2024, 1, 31)), DateTime(2024, 2, 28));
    });

    test('keeps the last booked day when renewing early', () {
      expect(
        earlyRenewalStart([
          DateTime(2025, 4, 30),
          DateTime(2025, 6, 29),
        ], DateTime(2025, 5, 2)),
        DateTime(2025, 6, 30),
      );
      expect(
        earlyRenewalStart([DateTime(2025, 4, 30)], DateTime(2025, 5, 4)),
        DateTime(2025, 5, 4),
      );
    });
  });

  test('converts instants to the Africa/Cairo business date', () {
    final clock = BusinessClock();
    expect(clock.cairoDate(DateTime.utc(2025, 1, 1, 22)), DateTime(2025, 1, 2));
  });

  group('integer-piaster pricing', () {
    test(
      'calculates amount and percentage discounts in integer minor units',
      () {
        expect(
          discountedPrice(
            listPriceMinor: 35000,
            type: DiscountType.amount,
            discountValue: 1250,
          ),
          33750,
        );
        expect(
          discountedPrice(
            listPriceMinor: 40000,
            type: DiscountType.percent,
            discountValue: 10,
          ),
          36000,
        );
      },
    );

    test('rejects out-of-range discount', () {
      expect(
        () => discountedPrice(
          listPriceMinor: 35000,
          type: DiscountType.percent,
          discountValue: 101,
        ),
        throwsArgumentError,
      );
    });
  });
}
