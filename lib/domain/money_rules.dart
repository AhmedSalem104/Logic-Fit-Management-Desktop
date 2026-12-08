enum PaymentMethod { cash, transfer }

enum DiscountType { amount, percent }

int discountedPrice({
  required int listPriceMinor,
  DiscountType? type,
  int discountValue = 0,
}) {
  if (listPriceMinor < 0 || discountValue < 0) {
    throw ArgumentError('Money values cannot be negative.');
  }
  if (type == null || discountValue == 0) return listPriceMinor;
  final discount = switch (type) {
    DiscountType.amount => discountValue,
    DiscountType.percent when discountValue <= 100 =>
      (listPriceMinor * discountValue) ~/ 100,
    DiscountType.percent => throw ArgumentError(
      'Percentage discount must be at most 100.',
    ),
  };
  if (discount > listPriceMinor) {
    throw ArgumentError('Discount cannot exceed the list price.');
  }
  return listPriceMinor - discount;
}
