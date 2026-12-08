import '../../../l10n/logic_fit_localizations.dart';
import '../../../domain/business_clock.dart';
import '../data/store_repository.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';

String storeLabel(L10n l, String key) => l.message(
  {
        'number': 'storeNumber',
        'reversal_reason': 'storePaymentReversal',
        'action': 'storeAudit',
        'status': 'statusd63704',
        'methods': 'storeMethod',
        'out_of_stock': 'storeOutOfStock',
        'skus': 'storeProducts',
        'cashflow_minor': 'storeCollections',
        'charge_minor': 'storeTotal',
        'settlement_minor': 'storePaid',
        'credit_change_minor': 'storeCredit',
        'price_minor': 'storePrice',
        'reference_cost_minor': 'storeReferenceCost',
        'unit_minor': 'storePrice',
        'net_minor': 'storeTotal',
        'main_quantity': 'storeMain',
        'retail_quantity': 'storeRetail',
        'party': 'storeCustomer',
        'at': 'storeDate',
        'actor': 'storeActor',
        'kind': 'storeKind',
        'method': 'storeMethod',
        'name_ar': 'storeName',
        'code': 'storeSku',
        'location': 'storeLocation',
        'condition': 'storeCondition',
        'quantity': 'storeQuantity',
        'reorder_point': 'storeReorder',
        'total_minor': 'storeTotal',
        'return_minor': 'storeRefunds',
        'paid_minor': 'storePaid',
        'outstanding_minor': 'storeOutstanding',
        'due_date': 'storeDue',
        'amount_minor': 'storeValue',
        'cash_settlement_minor': 'storeRefund',
        'debt_settlement_minor': 'storeDebtReduction',
        'credit_settlement_minor': 'storeCredit',
        'expected_quantity': 'storeExpected',
        'actual_quantity': 'storeActual',
        'difference': 'storeDifference',
        'notes': 'storeNotes',
        'net_sales_minor': 'storeNet',
        'estimated_profit_minor': 'storeProfit',
        'unknown_cost_units': 'storeUnknownCost',
        'last_sale': 'storeLastSale',
        'gross_minor': 'storeGross',
        'discount_minor': 'storeDiscounts',
        'shipping_minor': 'storeShipping',
        'records': 'storeRecords',
        'net_collections_minor': 'storeNetCollections',
        'supplier_outflow_minor': 'storeSupplierOutflow',
        'low_stock': 'storeLowStock',
        'sale_collection': 'storePaid',
        'purchase_payment': 'storePaid',
        'customer_refund': 'storeRefund',
        'supplier_refund': 'storeRefund',
        'old_minor': 'storeOldPrice',
        'new_minor': 'storeNewPrice',
      }[key] ??
      key,
);
String storeMoney(int value, L10n l) =>
    TopGymDisplayFormat.moneyMinor(value, locale: l.isEnglish ? 'en' : 'ar');
String storeCell(L10n l, String column, Object? value) {
  if (value == null || value == '') return '—';
  if (column == 'action') {
    final key = {
      'store.product': 'storeProducts',
      'store.category': 'storeCategories',
      'store.sku': 'storeSku',
      'store.party': 'storeCustomer',
      'store.sale': 'storeSale',
      'store.purchase': 'storePurchase',
      'store.return': 'storeReturn',
      'store.transfer': 'storeStockTransfer',
      'store.count': 'storeStockCount',
      'store.settle': 'storeReceipt',
      'store.reverse_payment': 'storePaymentReversal',
      'store.attachment': 'storeAttachments',
    }[value];
    return key == null ? '$value' : l.message(key);
  }
  if (column == 'methods') {
    return '$value'
        .split(',')
        .map((v) => storeCell(l, 'method', v))
        .join(' / ');
  }
  if (column == 'status') {
    return l.message(
      {
            'paid': 'storeInvoicePaid',
            'partial': 'storeInvoicePartial',
            'credit': 'storeInvoiceCredit',
            'returned': 'storeInvoiceReturned',
            'partial_return': 'storeInvoicePartialReturn',
          }[value] ??
          'storeNone',
    );
  }
  if (column.endsWith('_minor') ||
      [
        'sale_collection',
        'purchase_payment',
        'customer_refund',
        'supplier_refund',
      ].contains(column)) {
    return storeMoney(value as int, l);
  }
  if (value is num &&
      const {
        'quantity',
        'expected_quantity',
        'actual_quantity',
        'difference',
        'main_quantity',
        'retail_quantity',
        'reorder_point',
        'low_stock',
        'unknown_cost_units',
        'records',
      }.contains(column)) {
    return TopGymDisplayFormat.number(value, locale: l.isEnglish ? 'en' : 'ar');
  }
  if (['at', 'last_sale'].contains(column)) {
    final date = BusinessClock().cairoLocalDateTime(
      DateTime.fromMillisecondsSinceEpoch((value as int) * 1000, isUtc: true),
    );
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
  if (['kind', 'method', 'location', 'condition'].contains(column)) {
    if (column == 'method' && value == 'transfer') {
      return l.message('storeTransfer');
    }
    return l.message(
      {
            'sale': 'storeSale',
            'credit_use': 'storeCreditUse',
            'purchase': 'storePurchase',
            'sale_return': 'storeSaleReturn',
            'purchase_return': 'storePurchaseReturn',
            'transfer': 'storeStockTransfer',
            'count': 'storeStockCount',
            'cash': 'storeCash',
            'wallet': 'storeWallet',
            'main': 'storeMain',
            'retail': 'storeRetail',
            'saleable': 'storeSaleable',
            'quarantine': 'storeQuarantine',
            'sale_collection': 'storePaid',
            'purchase_payment': 'storePaid',
            'customer_refund': 'storeRefund',
            'supplier_refund': 'storeRefund',
          }[value] ??
          'storeTransfer',
    );
  }
  return '$value';
}

String storeReportTitle(L10n l, StoreReportKind kind) => l.message(
  {
    StoreReportKind.sales: 'storeSales',
    StoreReportKind.collections: 'storeCollections',
    StoreReportKind.stock: 'storeInventory',
    StoreReportKind.purchases: 'storePurchases',
    StoreReportKind.receivables: 'storeReceivables',
    StoreReportKind.payables: 'storePayables',
    StoreReportKind.returns: 'storeReturns',
    StoreReportKind.counts: 'storeCount',
    StoreReportKind.products: 'storePerformance',
  }[kind]!,
);
