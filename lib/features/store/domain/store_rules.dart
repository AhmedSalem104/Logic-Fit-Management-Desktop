import 'dart:convert';
import '../../../design_system/formatters/top_gym_display_format.dart';

class StoreFailure implements Exception {
  const StoreFailure(this.key);
  final String key;
  @override
  String toString() => key;
}

enum StoreAction {
  read,
  sell,
  collect,
  catalog,
  purchase,
  inventory,
  returns,
  count,
  reports,
}

enum StoreDiscountKind { none, amount, percent }

/// Percent values use basis points (12.50% = 1250); money is always piasters.
class StoreDiscount {
  const StoreDiscount({this.kind = StoreDiscountKind.none, this.value = 0});
  final StoreDiscountKind kind;
  final int value;
  int apply(int basis) {
    if (basis < 0 || value < 0) throw const StoreFailure('storeInvalidMoney');
    final discount = switch (kind) {
      StoreDiscountKind.none => 0,
      StoreDiscountKind.amount => value,
      StoreDiscountKind.percent when value <= 10000 =>
        (BigInt.from(basis) * BigInt.from(value) ~/ BigInt.from(10000)).toInt(),
      _ => throw const StoreFailure('storeInvalidDiscount'),
    };
    if (discount > basis) throw const StoreFailure('storeInvalidDiscount');
    return discount;
  }

  Map<String, Object?> toJson() => {'kind': kind.name, 'value': value};
}

class StoreLineInput {
  const StoreLineInput({
    required this.skuId,
    required this.quantity,
    required this.unitMinor,
    this.discount = const StoreDiscount(),
  });
  final String skuId;
  final int quantity, unitMinor;
  final StoreDiscount discount;
  Map<String, Object?> toJson() => {
    'sku': skuId,
    'quantity': quantity,
    'unit': unitMinor,
    'discount': discount.toJson(),
  };
}

class StoreQuoteLine {
  const StoreQuoteLine(
    this.input,
    this.gross,
    this.lineDiscount,
    this.invoiceDiscount,
  );
  final StoreLineInput input;
  final int gross, lineDiscount, invoiceDiscount;
  int get net => gross - lineDiscount - invoiceDiscount;
}

class StoreQuote {
  StoreQuote(List<StoreLineInput> items, StoreDiscount discount) {
    if (items.isEmpty || items.length > 250) {
      throw const StoreFailure('storeEmptyCart');
    }
    final ids = <String>{};
    for (final item in items) {
      if (!ids.add(item.skuId) ||
          item.quantity <= 0 ||
          item.quantity > 1000000 ||
          item.unitMinor < 0 ||
          item.unitMinor > 1000000000) {
        throw const StoreFailure('storeInvalidLine');
      }
    }
    final gross = items.map((i) => i.quantity * i.unitMinor).toList();
    if (gross.fold(0, (a, b) => a + b) > 9000000000000) {
      throw const StoreFailure('storeInvalidMoney');
    }
    final individual = [
      for (var i = 0; i < items.length; i++) items[i].discount.apply(gross[i]),
    ];
    final weights = [
      for (var i = 0; i < items.length; i++) gross[i] - individual[i],
    ];
    final invoice = discount.apply(weights.fold(0, (a, b) => a + b));
    final allocated = allocateMinor(invoice, weights);
    lines = [
      for (var i = 0; i < items.length; i++)
        StoreQuoteLine(items[i], gross[i], individual[i], allocated[i]),
    ];
    if (net > 9000000000000) throw const StoreFailure('storeInvalidMoney');
  }
  late final List<StoreQuoteLine> lines;
  int get gross => lines.fold(0, (a, b) => a + b.gross);
  int get lineDiscount => lines.fold(0, (a, b) => a + b.lineDiscount);
  int get invoiceDiscount => lines.fold(0, (a, b) => a + b.invoiceDiscount);
  int get net => lines.fold(0, (a, b) => a + b.net);
}

/// Largest remainders, stable input order resolves ties. Exact sum, no floats.
List<int> allocateMinor(int amount, List<int> weights) {
  final total = weights.fold(0, (a, b) => a + b);
  if (amount < 0 || weights.any((w) => w < 0) || amount > total) {
    throw const StoreFailure('storeInvalidDiscount');
  }
  if (total == 0) return List.filled(weights.length, 0);
  final denominator = BigInt.from(total), numerator = BigInt.from(amount);
  final result = weights
      .map((w) => (numerator * BigInt.from(w) ~/ denominator).toInt())
      .toList();
  final order = List.generate(weights.length, (i) => i)
    ..sort((a, b) {
      final compare = (numerator * BigInt.from(weights[b]) % denominator)
          .compareTo(numerator * BigInt.from(weights[a]) % denominator);
      return compare == 0 ? a.compareTo(b) : compare;
    });
  final remainder = amount - result.fold(0, (a, b) => a + b);
  for (var i = 0; i < remainder; i++) {
    result[order[i]]++;
  }
  return result;
}

/// Consecutive partial returns exhaust the original net exactly once.
int returnValue({
  required int originalNet,
  required int sold,
  required int returned,
  required int quantity,
}) {
  if (sold <= 0 ||
      returned < 0 ||
      quantity <= 0 ||
      returned + quantity > sold) {
    throw const StoreFailure('storeReturnQuantity');
  }
  final value = BigInt.from(originalNet), units = BigInt.from(sold);
  return (value * BigInt.from(returned + quantity) ~/ units -
          value * BigInt.from(returned) ~/ units)
      .toInt();
}

int? storeMinor(String text) {
  final parsed = TopGymDisplayFormat.parseMoneyMinor(text);
  return parsed == null || parsed.abs() > 999999999999 ? null : parsed;
}

String canonicalStoreJson(Object? value) {
  Object? normalize(Object? v) {
    if (v is Map) {
      final keys = v.keys.map((e) => e.toString()).toList()..sort();
      return {for (final k in keys) k: normalize(v[k])};
    }
    if (v is List) return v.map(normalize).toList();
    return v;
  }

  return jsonEncode(normalize(value));
}
