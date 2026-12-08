import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:file_selector/file_selector.dart';
import '../../../app/services/logic_fit_print_service.dart';
import '../../../app/theme/top_gym_motion.dart';
import '../../../app/navigation/app_route_registry.dart';
import '../../../app/navigation/guided_workflow_engine.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../../../domain/business_clock.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';
import '../../settings/domain/system_settings.dart';
import '../data/store_repository.dart';
import '../domain/store_rules.dart';
import 'store_components.dart';
import 'store_format.dart';

int readStoreMoney(TextEditingController c) =>
    storeMinor(c.text) ?? (throw const StoreFailure('storeInvalidMoney'));
TextEditingController _controller(Object? value) =>
    TextEditingController(text: value?.toString() ?? '');
TextEditingController _money(Object? minor) =>
    _controller(TopGymDisplayFormat.editableMoneyMinor(minor as int? ?? 0));
String _t(BuildContext c, String key) => L10n.tr(c, key);
Widget _gap() => const SizedBox(height: 16);

Widget _storeGuideTarget(
  String id,
  AppRouteId route,
  Widget child, {
  required String explanationAr,
  required String explanationEn,
}) => GuideTarget(
  id: id,
  route: route,
  explanationAr: explanationAr,
  explanationEn: explanationEn,
  child: child,
);

Future<String?> editStoreCategory(
  BuildContext context,
  StoreRepository repo, {
  StoreRow? row,
}) async {
  final name = _controller(row?['name']);
  final op = StoreRepository.uuid.v4();
  try {
    return await storeForm(
      context,
      title: _t(context, 'storeCategory'),
      builder: (_) => storeField(context, 'storeName', name, required: true),
      save: () => repo.saveCategory(
        operationId: op,
        id: row?['id'] as String?,
        name: name.text,
        active: row?['active'] != 0,
      ),
    );
  } finally {
    name.dispose();
  }
}

Future<String?> editStoreProduct(
  BuildContext context,
  StoreRepository repo, {
  StoreRow? row,
}) async {
  final categories = await repo.categories();
  if (!context.mounted) return null;
  final name = _controller(row?['name_ar']),
      english = _controller(row?['name_en']),
      brand = _controller(row?['brand']),
      description = _controller(row?['description']);
  final code = _controller(null),
      barcode = _controller(null),
      price = _money(0);
  var kind = row?['kind'] as String? ?? 'simple',
      category = row?['category_id'] as String?;
  final op = StoreRepository.uuid.v4();
  try {
    return await storeForm<String>(
      context,
      title: _t(context, row == null ? 'storeProducts' : 'storeEdit'),
      openedEvent: row == null ? 'store.product.form.open' : null,
      guidedWorkflowId: row == null ? 'store.product.registration' : null,
      saveTargetId: row == null ? 'store.product.save' : null,
      saveTargetRoute: row == null ? AppRouteId.storeProducts : null,
      builder: (s) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StoreSectionHeading(
            title: _t(context, 'storeProfileSection'),
            icon: Icons.inventory_2_outlined,
          ),
          storeFields([
            _storeGuideTarget(
              'store.product.name',
              AppRouteId.storeProducts,
              storeField(context, 'storeName', name, required: true),
              explanationAr: 'اسم المنتج مطلوب في النموذج الحالي.',
              explanationEn: 'The current form requires a product name.',
            ),
            storeField(context, 'storeNameEn', english),
            storeField(context, 'storeBrand', brand),
            storeSelect(
              context,
              'storeCategory',
              category,
              {
                for (final c in categories)
                  c['id'] as String: c['name'] as String,
              },
              (v) {
                category = v;
                s.changed();
              },
            ),
            storeSelect(
              context,
              'storeKind',
              kind,
              {
                'simple': _t(context, 'storeSimple'),
                'variants': _t(context, 'storeVariants'),
              },
              (v) {
                kind = v!;
                s.changed();
              },
            ),
            storeField(context, 'storeDescription', description, lines: 2),
          ]),
          if (row == null && kind == 'simple') ...[
            _gap(),
            StoreSectionHeading(
              title: _t(context, 'storeCatalogSection'),
              icon: Icons.qr_code_2,
            ),
            storeFields([
              _storeGuideTarget(
                'store.product.sku',
                AppRouteId.storeProducts,
                storeField(context, 'storeSku', code, required: true),
                explanationAr:
                    'كود SKU يعرّف وحدة البيع ويجب أن يكون صالحًا وفريدًا وفق قواعد المتجر.',
                explanationEn:
                    'The SKU code identifies a sale unit and must satisfy the store’s existing uniqueness rules.',
              ),
              storeField(context, 'storeBarcode', barcode),
              _storeGuideTarget(
                'store.product.price',
                AppRouteId.storeProducts,
                storeField(context, 'storePrice', price, money: true),
                explanationAr: 'سعر البيع يُدخل لوحدة SKU في المنتج البسيط.',
                explanationEn:
                    'The sale price is entered for the SKU on a simple product.',
              ),
            ]),
          ],
        ],
      ),
      save: () => repo.db.transaction(() async {
        final id = await repo.saveProduct(
          operationId: op,
          id: row?['id'] as String?,
          nameAr: name.text,
          nameEn: english.text,
          brand: brand.text,
          description: description.text,
          categoryId: category,
          kind: kind,
          active: row?['active'] != 0,
        );
        if (row == null && kind == 'simple') {
          await repo.saveSku(
            operationId: '${op}_sku',
            productId: id,
            code: code.text,
            barcode: barcode.text,
            priceMinor: readStoreMoney(price),
          );
        }
        return id;
      }),
    );
  } finally {
    for (final c in [name, english, brand, description, code, barcode, price]) {
      c.dispose();
    }
  }
}

Future<String?> editStoreSku(
  BuildContext context,
  StoreRepository repo,
  String productId, {
  StoreRow? row,
}) async {
  final code = _controller(row?['code']),
      barcode = _controller(row?['barcode']),
      price = _money(row?['price_minor']),
      reorder = _controller(row?['reorder_point'] ?? 0);
  final attrs = _controller(
    row == null
        ? ''
        : (jsonDecode(row['attributes_json'] as String) as Map).entries
              .map((e) => '${e.key}=${e.value}')
              .join(', '),
  );
  var unit = row?['unit'] as String? ?? 'piece';
  final op = StoreRepository.uuid.v4();
  try {
    return await storeForm(
      context,
      title: _t(context, 'storeAddSku'),
      builder: (s) => storeFields([
        storeField(context, 'storeSku', code, required: true),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            storeField(context, 'storeBarcode', barcode),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () {
                  barcode.text =
                      'LF${StoreRepository.uuid.v4().replaceAll('-', '').substring(0, 16).toUpperCase()}';
                  s.changed();
                },
                icon: const Icon(Icons.qr_code_2),
                label: Text(_t(context, 'storeGenerateBarcode')),
              ),
            ),
          ],
        ),
        storeSelect(
          context,
          'storeUnit',
          unit,
          {
            for (final u in ['piece', 'box', 'bottle', 'pack'])
              u: _t(context, 'storeUnit${u[0].toUpperCase()}${u.substring(1)}'),
          },
          (v) {
            unit = v!;
            s.changed();
          },
        ),
        storeField(context, 'storePrice', price, money: true),
        storeField(context, 'storeReorder', reorder, integer: true),
        storeField(context, 'storeAttributes', attrs),
      ]),
      save: () {
        final attributes = <String, String>{};
        if (attrs.text.trim().isNotEmpty) {
          for (final pair in attrs.text.split(RegExp('[,،]'))) {
            final parts = pair.split('=');
            if (parts.length != 2) {
              throw const StoreFailure('storeVariantRequired');
            }
            attributes[parts[0].trim()] = parts[1].trim();
          }
        }
        return repo.saveSku(
          operationId: op,
          id: row?['id'] as String?,
          productId: productId,
          code: code.text,
          barcode: barcode.text,
          attributes: attributes,
          priceMinor: readStoreMoney(price),
          reorderPoint: int.parse(reorder.text),
          unit: unit,
          active: row?['active'] != 0,
        );
      },
    );
  } finally {
    for (final c in [code, barcode, price, reorder, attrs]) {
      c.dispose();
    }
  }
}

Future<String?> editStoreParty(
  BuildContext context,
  StoreRepository repo,
  String kind, {
  StoreRow? row,
}) async {
  final name = _controller(row?['name']),
      phone = _controller(row?['phone']),
      email = _controller(row?['email']),
      address = _controller(row?['address']);
  final op = StoreRepository.uuid.v4();
  final route = kind == 'customer'
      ? AppRouteId.storeCustomers
      : AppRouteId.storeSuppliers;
  final entity = kind == 'customer' ? 'customer' : 'supplier';
  try {
    return await storeForm(
      context,
      title: _t(
        context,
        kind == 'customer' ? 'storeCustomer' : 'storeSupplier',
      ),
      openedEvent: row == null ? 'store.$entity.form.open' : null,
      guidedWorkflowId: row == null ? 'store.$entity.registration' : null,
      saveTargetId: row == null ? 'store.$entity.save' : null,
      saveTargetRoute: row == null ? route : null,
      builder: (_) => storeFields([
        _storeGuideTarget(
          'store.$entity.name',
          route,
          storeField(context, 'storeName', name, required: true),
          explanationAr:
              'الاسم مطلوب؛ بيانات التواصل اختيارية في النموذج الحالي.',
          explanationEn:
              'Name is required; contact details are optional in the current form.',
        ),
        storeField(context, 'storePhone', phone),
        storeField(context, 'storeEmail', email),
        storeField(context, 'storeAddress', address, lines: 2),
      ]),
      save: () => repo.saveParty(
        operationId: op,
        id: row?['id'] as String?,
        kind: kind,
        name: name.text,
        phone: phone.text,
        email: email.text,
        address: address.text,
        memberId: row?['member_id'] as String?,
        active: row?['active'] != 0,
      ),
    );
  } finally {
    for (final c in [name, phone, email, address]) {
      c.dispose();
    }
  }
}

class _CartItem {
  _CartItem(this.sku, bool purchase)
    : quantity = _controller(1),
      price = _money(
        purchase ? sku['reference_cost_minor'] : sku['price_minor'],
      ),
      discount = _money(0);
  final StoreRow sku;
  final TextEditingController quantity, price, discount;
  StoreDiscountKind discountKind = StoreDiscountKind.none;
  StoreLineInput input() => StoreLineInput(
    skuId: sku['id'] as String,
    quantity: int.tryParse(quantity.text) ?? 0,
    unitMinor: readStoreMoney(price),
    discount: StoreDiscount(
      kind: discountKind,
      value: readStoreMoney(discount),
    ),
  );
  void dispose() {
    quantity.dispose();
    price.dispose();
    discount.dispose();
  }
}

Map<String, String> _discountOptions(BuildContext c) => {
  for (final v in StoreDiscountKind.values)
    v.name: _t(c, switch (v) {
      StoreDiscountKind.none => 'storeNone',
      StoreDiscountKind.amount => 'storeAmount',
      StoreDiscountKind.percent => 'storePercent',
    }),
};

Future<String?> createStoreInvoice(
  BuildContext context,
  StoreRepository repo, {
  required bool purchase,
}) async {
  final skus = await repo.skus(activeOnly: true),
      parties = await repo.parties(purchase ? 'supplier' : 'customer');
  if (!context.mounted) return null;
  final search = _controller(null),
      cash = _money(0),
      transfer = _money(0),
      wallet = _money(0),
      credit = _money(0),
      shipping = _money(0),
      discount = _money(0),
      notes = _controller(null),
      due = _controller(null);
  final items = <_CartItem>[],
      retired = <_CartItem>[],
      op = StoreRepository.uuid.v4();
  final route = purchase ? AppRouteId.storePurchases : AppRouteId.storeSales;
  String? party;
  var confirmed = false, discountKind = StoreDiscountKind.none;
  String? scanError;
  StoreQuote quote() => StoreQuote(
    items.map((e) => e.input()).toList(),
    StoreDiscount(kind: discountKind, value: readStoreMoney(discount)),
  );
  try {
    return await storeForm<String>(
      context,
      title: _t(context, purchase ? 'storeNewPurchase' : 'storeNewSale'),
      width: 1100,
      openedEvent: purchase
          ? 'store.purchase.form.open'
          : 'store.sale.form.open',
      guidedWorkflowId: purchase
          ? 'store.purchase.registration'
          : 'store.sale.registration',
      saveTargetId: 'store.invoice.save',
      saveTargetRoute: route,
      builder: (s) {
        final strings = L10n.of(context);
        void add(StoreRow row) {
          final existing = items
              .where((e) => e.sku['id'] == row['id'])
              .firstOrNull;
          if (existing == null) {
            items.add(_CartItem(row, purchase));
          } else {
            existing.quantity.text =
                '${(int.tryParse(existing.quantity.text) ?? 0) + 1}';
          }
          search.clear();
          scanError = null;
          s.changed();
        }

        int total = 0, gross = 0, lineDiscount = 0, invoiceDiscount = 0;
        try {
          if (items.isNotEmpty) {
            final value = quote();
            gross = value.gross;
            lineDiscount = value.lineDiscount;
            invoiceDiscount = value.invoiceDiscount;
          }
          total =
              (items.isEmpty ? 0 : quote().net) +
              (purchase ? readStoreMoney(shipping) : 0);
        } on StoreFailure {
          /* Inline validation on submit. */
        }
        final query = search.text.trim().toLowerCase();
        final matches = skus
            .where(
              (r) => [
                'name_ar',
                'name_en',
                'code',
                'barcode',
              ].any((k) => '${r[k] ?? ''}'.toLowerCase().contains(query)),
            )
            .take(12);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            StoreSectionHeading(
              title: _t(context, 'storeInvoiceSection'),
              icon: Icons.receipt_long_outlined,
            ),
            purchase
                ? _storeGuideTarget(
                    'store.purchase.supplier',
                    route,
                    storeSelect(
                      context,
                      'storeSupplier',
                      party,
                      {
                        for (final p in parties.where((p) => p['active'] == 1))
                          p['id'] as String: p['name'] as String,
                      },
                      (v) {
                        party = v;
                        s.changed();
                      },
                      required: true,
                    ),
                    explanationAr: 'اختيار المورد مطلوب لفاتورة الشراء.',
                    explanationEn:
                        'A supplier is required for a purchase invoice.',
                  )
                : storeSelect(
                    context,
                    'storeCustomer',
                    party,
                    {
                      '': _t(context, 'storeWalkIn'),
                      for (final p in parties.where((p) => p['active'] == 1))
                        p['id'] as String: p['name'] as String,
                    },
                    (v) {
                      party = v == '' ? null : v;
                      s.changed();
                    },
                  ),
            _gap(),
            StoreSectionHeading(
              title: _t(context, 'storeItemsSection'),
              icon: Icons.shopping_bag_outlined,
            ),
            _storeGuideTarget(
              'store.invoice.search',
              route,
              TextField(
                controller: search,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: _t(context, 'storeSearch'),
                  prefixIcon: const Icon(Icons.qr_code_scanner),
                ),
                onChanged: (_) => s.changed(),
                onSubmitted: (value) {
                  final found = skus
                      .where(
                        (r) => ['barcode', 'code'].any(
                          (k) =>
                              '${r[k] ?? ''}'.toLowerCase() ==
                              value.trim().toLowerCase(),
                        ),
                      )
                      .toList();
                  if (found.length == 1) {
                    add(found.single);
                  } else {
                    scanError = _t(context, 'storeNotFound');
                    s.changed();
                  }
                },
              ),
              explanationAr:
                  'ابحث بالاسم أو الكود أو الباركود، ثم اختر وحدة البيع المتاحة.',
              explanationEn:
                  'Search by name, SKU, or barcode, then choose an available sale unit.',
            ),
            if (scanError != null)
              Text(
                scanError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (query.isNotEmpty || items.isEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final row in matches)
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 18),
                      label: Text(
                        '${row['name_ar']} · ${row['code']} · ${purchase ? row['main_quantity'] : row['retail_quantity']}',
                      ),
                      onPressed: () => add(row),
                    ),
                ],
              ),
              if (matches.isEmpty) Text(_t(context, 'storeEmpty')),
            ],
            _gap(),
            for (final item in items) ...[
              StorePanel(
                padding: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${item.sku['name_ar']} · ${item.sku['code']}',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        IconButton(
                          tooltip: _t(context, 'storeRemove'),
                          onPressed: () {
                            items.remove(item);
                            retired.add(item);
                            s.changed();
                          },
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    storeFields([
                      if (items.isNotEmpty && identical(items.first, item))
                        _storeGuideTarget(
                          'store.invoice.quantity',
                          route,
                          storeField(
                            context,
                            'storeQuantity',
                            item.quantity,
                            integer: true,
                            onChanged: (_) => s.changed(),
                          ),
                          explanationAr:
                              'أدخل كمية موجبة لا تتجاوز المخزون المتاح في الموقع.',
                          explanationEn:
                              'Enter a positive quantity within the available stock at the selected location.',
                        )
                      else
                        storeField(
                          context,
                          'storeQuantity',
                          item.quantity,
                          integer: true,
                          onChanged: (_) => s.changed(),
                        ),
                      storeField(
                        context,
                        purchase ? 'storeCost' : 'storePrice',
                        item.price,
                        money: true,
                        readOnly: !purchase,
                        onChanged: (_) => s.changed(),
                      ),
                      if (!purchase)
                        storeSelect(
                          context,
                          'storeLineDiscount',
                          item.discountKind.name,
                          _discountOptions(context),
                          (v) {
                            item.discountKind = StoreDiscountKind.values.byName(
                              v!,
                            );
                            s.changed();
                          },
                        ),
                      if (!purchase &&
                          item.discountKind != StoreDiscountKind.none)
                        storeField(
                          context,
                          'storeValue',
                          item.discount,
                          money: true,
                          onChanged: (_) => s.changed(),
                        ),
                    ]),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            StoreSectionHeading(
              title: _t(context, 'storePaymentSection'),
              icon: Icons.account_balance_wallet_outlined,
            ),
            storeFields([
              if (!purchase)
                storeSelect(
                  context,
                  'storeDiscount',
                  discountKind.name,
                  _discountOptions(context),
                  (v) {
                    discountKind = StoreDiscountKind.values.byName(v!);
                    s.changed();
                  },
                ),
              if (!purchase && discountKind != StoreDiscountKind.none)
                storeField(
                  context,
                  'storeValue',
                  discount,
                  money: true,
                  onChanged: (_) => s.changed(),
                ),
              if (purchase)
                storeField(
                  context,
                  'storeShipping',
                  shipping,
                  money: true,
                  onChanged: (_) => s.changed(),
                ),
              _storeGuideTarget(
                'store.invoice.cash',
                route,
                storeField(
                  context,
                  'storeCash',
                  cash,
                  money: true,
                  onChanged: (_) => s.changed(),
                ),
                explanationAr:
                    'أدخل الجزء النقدي من المبلغ المستلم؛ استخدم حقول التحويل أو المحفظة لوسائل أخرى.',
                explanationEn:
                    'Enter the cash portion received; use transfer or wallet fields for other methods.',
              ),
              storeField(
                context,
                'storeTransfer',
                transfer,
                money: true,
                onChanged: (_) => s.changed(),
              ),
              storeField(
                context,
                'storeWallet',
                wallet,
                money: true,
                onChanged: (_) => s.changed(),
              ),
              storeField(
                context,
                'storeCreditUse',
                credit,
                money: true,
                onChanged: (_) => s.changed(),
              ),
              TextFormField(
                controller: due,
                readOnly: true,
                decoration: InputDecoration(
                  labelText: _t(context, 'storeDue'),
                  suffixIcon: const Icon(Icons.calendar_month),
                ),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    firstDate: DateTime.now(),
                    lastDate: DateTime(2100),
                    initialDate: DateTime.now(),
                  );
                  if (d != null) {
                    due.text = d.toIso8601String().substring(0, 10);
                    s.changed();
                  }
                },
              ),
              storeField(context, 'storeNotes', notes),
            ]),
            _gap(),
            StorePanel(
              tonal: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StoreSectionHeading(
                    title: _t(context, 'storeSummarySection'),
                    icon: Icons.receipt_outlined,
                  ),
                  StoreMetricGrid(
                    minimumWidth: 210,
                    children: [
                      StoreValue(
                        label: _t(context, 'storeGross'),
                        value: storeMoney(gross, strings),
                      ),
                      StoreValue(
                        label: _t(context, 'storeLineDiscount'),
                        value: storeMoney(lineDiscount, strings),
                      ),
                      StoreValue(
                        label: _t(context, 'storeInvoiceDiscount'),
                        value: storeMoney(invoiceDiscount, strings),
                      ),
                      StoreValue(
                        label: _t(context, 'storePaid'),
                        value: storeMoney(
                          (storeMinor(cash.text) ?? 0) +
                              (storeMinor(transfer.text) ?? 0) +
                              (storeMinor(wallet.text) ?? 0),
                          strings,
                        ),
                        emphasize: true,
                      ),
                      StoreValue(
                        label: _t(context, 'storeTotal'),
                        value: storeMoney(total, strings),
                        emphasize: true,
                      ),
                      StoreValue(
                        label: _t(context, 'storeOutstanding'),
                        value: storeMoney(
                          total -
                              (storeMinor(cash.text) ?? 0) -
                              (storeMinor(transfer.text) ?? 0) -
                              (storeMinor(wallet.text) ?? 0) -
                              (storeMinor(credit.text) ?? 0),
                          strings,
                        ),
                        emphasize: true,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            _gap(),
            _storeGuideTarget(
              'store.invoice.confirm',
              route,
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: confirmed,
                onChanged: (v) {
                  confirmed = v!;
                  s.changed();
                },
                title: Text(_t(context, 'storeMoneyConfirmed')),
              ),
              explanationAr: 'أكد مراجعة المبلغ المستلم قبل حفظ الفاتورة.',
              explanationEn:
                  'Confirm that the received amount has been reviewed before saving.',
            ),
          ],
        );
      },
      save: () => repo.postInvoice(
        operationId: op,
        purchase: purchase,
        lines: items.map((e) => e.input()).toList(),
        partyId: party,
        dueDate: due.text,
        shippingMinor: purchase ? readStoreMoney(shipping) : 0,
        discount: StoreDiscount(
          kind: discountKind,
          value: readStoreMoney(discount),
        ),
        payments: {
          'cash': readStoreMoney(cash),
          'transfer': readStoreMoney(transfer),
          'wallet': readStoreMoney(wallet),
        },
        moneyConfirmed: confirmed,
        creditMinor: readStoreMoney(credit),
        notes: notes.text,
      ),
    );
  } finally {
    for (final c in [
      search,
      cash,
      transfer,
      wallet,
      credit,
      shipping,
      discount,
      notes,
      due,
    ]) {
      c.dispose();
    }
    for (final item in [...items, ...retired]) {
      item.dispose();
    }
  }
}

Future<String?> settleStoreInvoice(
  BuildContext context,
  StoreRepository repo,
  String id,
) async {
  final balance = await repo.balance(id);
  if (!context.mounted) return null;
  final cash = _money(0),
      transfer = _money(0),
      wallet = _money(0),
      credit = _money(0),
      reference = _controller(null),
      op = StoreRepository.uuid.v4();
  var confirmed = false;
  try {
    return await storeForm(
      context,
      title: _t(context, 'storeReceipt'),
      builder: (s) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          StorePanel(
            tonal: true,
            child: StoreValue(
              label: _t(context, 'storeOutstanding'),
              value: storeMoney(balance, L10n.of(context)),
              emphasize: true,
            ),
          ),
          _gap(),
          storeFields([
            storeField(context, 'storeCash', cash, money: true),
            storeField(context, 'storeTransfer', transfer, money: true),
            storeField(context, 'storeWallet', wallet, money: true),
            storeField(context, 'storeCreditUse', credit, money: true),
            storeField(context, 'storeNotes', reference),
          ]),
          CheckboxListTile(
            value: confirmed,
            onChanged: (v) {
              confirmed = v!;
              s.changed();
            },
            title: Text(_t(context, 'storeMoneyConfirmed')),
          ),
        ],
      ),
      save: () => repo.settle(
        operationId: op,
        documentId: id,
        payments: {
          'cash': readStoreMoney(cash),
          'transfer': readStoreMoney(transfer),
          'wallet': readStoreMoney(wallet),
        },
        moneyConfirmed: confirmed,
        creditMinor: readStoreMoney(credit),
        reference: reference.text,
      ),
    );
  } finally {
    for (final c in [cash, transfer, wallet, credit, reference]) {
      c.dispose();
    }
  }
}

Future<String?> returnStoreInvoice(
  BuildContext context,
  StoreRepository repo,
  String id,
) async {
  final details = await repo.details(id),
      available = await repo.returnableLines(id);
  if (!context.mounted) return null;
  final quantities = {
        for (final row in available) row['id'] as String: _controller(0),
      },
      cash = _money(0),
      transfer = _money(0),
      wallet = _money(0),
      credit = _money(0),
      debt = _money(0),
      reason = _controller(null);
  final op = StoreRepository.uuid.v4();
  var confirmed = false, damaged = false;
  final purchase = (details['document'] as StoreRow)['kind'] == 'purchase';
  var location = purchase ? repo.mainLocation : repo.retailLocation;
  int returnTotal() => available.fold(0, (sum, r) {
    final q = int.tryParse(quantities[r['id']]!.text) ?? 0;
    if (q == 0) return sum;
    return sum +
        returnValue(
          originalNet: r['net_minor'] as int,
          sold: r['quantity'] as int,
          returned: r['returned'] as int,
          quantity: q,
        );
  });
  try {
    return await storeForm(
      context,
      title: _t(context, 'storeReturn'),
      builder: (s) {
        String total;
        try {
          total = storeMoney(returnTotal(), L10n.of(context));
        } catch (_) {
          total = _t(context, 'storeReturnQuantity');
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StorePanel(
              tonal: true,
              child: Text(_t(context, 'storeReturnHint')),
            ),
            if (purchase) ...[
              _gap(),
              storeSelect(
                context,
                'storeFrom',
                location,
                {
                  repo.mainLocation: _t(context, 'storeMain'),
                  repo.retailLocation: _t(context, 'storeRetail'),
                },
                (v) {
                  location = v!;
                  s.changed();
                },
              ),
            ],
            _gap(),
            StoreSectionHeading(
              title: _t(context, 'storeItemsSection'),
              icon: Icons.assignment_return_outlined,
            ),
            for (final row in available) ...[
              StorePanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${row['name_snapshot']} · ${row['sku_snapshot']}',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_t(context, 'storeReturned')}: ${row['returned']}/${row['quantity']}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    storeField(
                      context,
                      'storeQuantity',
                      quantities[row['id']]!,
                      integer: true,
                      onChanged: (_) => s.changed(),
                    ),
                  ],
                ),
              ),
              _gap(),
            ],
            StorePanel(
              tonal: true,
              child: storeFields([
                StoreValue(
                  label: _t(context, 'storeReturnValue'),
                  value: total,
                  emphasize: true,
                ),
                StoreValue(
                  label: _t(context, 'storeOutstanding'),
                  value: storeMoney(
                    details['outstanding'] as int,
                    L10n.of(context),
                  ),
                  emphasize: true,
                ),
              ]),
            ),
            _gap(),
            StoreSectionHeading(
              title: _t(context, 'storePaymentSection'),
              icon: Icons.account_balance_wallet_outlined,
            ),
            _gap(),
            storeFields([
              storeField(context, 'storeCash', cash, money: true),
              storeField(context, 'storeTransfer', transfer, money: true),
              storeField(context, 'storeWallet', wallet, money: true),
              storeField(context, 'storeDebtReduction', debt, money: true),
              storeField(context, 'storeCredit', credit, money: true),
              storeField(context, 'storeReason', reason, required: true),
            ]),
            CheckboxListTile(
              value: damaged,
              onChanged: (v) {
                damaged = v!;
                s.changed();
              },
              title: Text(_t(context, 'storeDamaged')),
            ),
            CheckboxListTile(
              value: confirmed,
              onChanged: (v) {
                confirmed = v!;
                s.changed();
              },
              title: Text(_t(context, 'storeMoneyConfirmed')),
            ),
          ],
        );
      },
      save: () => repo.postReturn(
        operationId: op,
        sourceId: id,
        quantities: {
          for (final e in quantities.entries)
            if ((int.tryParse(e.value.text) ?? 0) > 0)
              e.key: int.parse(e.value.text),
        },
        debtMinor: readStoreMoney(debt),
        creditMinor: readStoreMoney(credit),
        refunds: {
          'cash': readStoreMoney(cash),
          'transfer': readStoreMoney(transfer),
          'wallet': readStoreMoney(wallet),
        },
        moneyConfirmed: confirmed,
        damaged: damaged,
        locationId: location,
        reason: reason.text,
      ),
    );
  } finally {
    for (final c in [
      ...quantities.values,
      cash,
      transfer,
      wallet,
      credit,
      debt,
      reason,
    ]) {
      c.dispose();
    }
  }
}

Future<String?> storeStockAction(
  BuildContext context,
  StoreRepository repo,
  StoreRow row, {
  required bool count,
}) async {
  final quantity = _controller(count ? row['quantity'] : 1),
      reason = _controller(null),
      op = StoreRepository.uuid.v4();
  final location = row['location_id'] as String;
  try {
    return await storeForm(
      context,
      title: _t(context, count ? 'storeCount' : 'storeTransferStock'),
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StoreSectionHeading(
            title: '${row['name_ar']} · ${row['code']}',
            icon: count ? Icons.fact_check_outlined : Icons.swap_horiz_rounded,
          ),
          _gap(),
          Text(
            '${storeCell(L10n.of(context), 'location', row['location'])} · ${_t(context, 'storeStock')}: ${row['quantity']}',
          ),
          _gap(),
          if (!count)
            Text(
              '${_t(context, 'storeTo')}: ${_t(context, location == repo.mainLocation ? 'storeRetail' : 'storeMain')}',
            ),
          _gap(),
          storeFields([
            storeField(
              context,
              count ? 'storeActual' : 'storeQuantity',
              quantity,
              integer: true,
            ),
            storeField(
              context,
              count ? 'storeReason' : 'storeNotes',
              reason,
              required: count,
            ),
          ]),
        ],
      ),
      save: () => count
          ? repo.approveCount(
              operationId: op,
              locationId: location,
              skuId: row['sku_id'] as String,
              expectedRevision: row['revision'] as int,
              actualQuantity: int.parse(quantity.text),
              reason: reason.text,
              condition: row['condition'] as String,
            )
          : repo.transfer(
              operationId: op,
              from: location,
              to: location == repo.mainLocation
                  ? repo.retailLocation
                  : repo.mainLocation,
              quantities: {row['sku_id'] as String: int.parse(quantity.text)},
              condition: row['condition'] as String,
              notes: reason.text,
            ),
    );
  } finally {
    quantity.dispose();
    reason.dispose();
  }
}

Future<void> previewStorePdf(
  BuildContext context,
  Future<Uint8List> bytes,
  String title,
) async {
  final data = await bytes;
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    animationStyle: TopGymMotion.dialogStyle(context),
    builder: (c) => Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: SizedBox(
        width: 1000,
        height: MediaQuery.sizeOf(c).height - 80,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(child: Text(title)),
                  TextButton.icon(
                    onPressed: () => const LogicFitPrintService().savePdf(
                      bytes: data,
                      suggestedName: 'Logic-Fit-Store.pdf',
                    ),
                    icon: const Icon(Icons.save_alt),
                    label: Text(_t(c, 'storeSavePdf')),
                  ),
                  IconButton(
                    tooltip: _t(c, 'storeClose'),
                    onPressed: () => Navigator.pop(c),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PdfPreview(
                build: (_) => data,
                allowSharing: false,
                canChangeOrientation: false,
                canChangePageFormat: false,
                canDebug: false,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> printStoreReport(
  BuildContext context,
  StoreReport report,
  SystemSettings settings,
) async {
  final l = L10n(settings.locale), title = storeReportTitle(l, report.kind);
  await previewStorePdf(
    context,
    const LogicFitPrintService().buildTablePdf(
      settings: settings,
      title: title,
      scope:
          '${report.branchName} · ${report.start == null ? '—' : BusinessClock().cairoDate(report.start!).toIso8601String().substring(0, 10)} → ${report.end == null ? '—' : BusinessClock().cairoDate(report.end!.subtract(const Duration(seconds: 1))).toIso8601String().substring(0, 10)} · ${report.scopeText}',
      columns: report.columns.map((c) => storeLabel(l, c)).toList(),
      rows: report.rows
          .map((r) => report.columns.map((c) => storeCell(l, c, r[c])).toList())
          .toList(),
      summary: report.metrics.entries
          .map(
            (e) => '${storeLabel(l, e.key)}: ${storeCell(l, e.key, e.value)}',
          )
          .toList(),
    ),
    title,
  );
}

Future<void> attachStoreFile(
  BuildContext context,
  StoreRepository repo, {
  String? documentId,
  String? productId,
}) async {
  final file = await openFile(
    acceptedTypeGroups: [
      XTypeGroup(
        label: 'PNG / JPG / PDF',
        extensions: productId == null
            ? ['png', 'jpg', 'jpeg', 'pdf']
            : ['png', 'jpg', 'jpeg'],
      ),
    ],
  );
  if (file == null) return;
  await repo.attach(
    operationId: StoreRepository.uuid.v4(),
    path: file.path,
    documentId: documentId,
    productId: productId,
  );
}
