from pathlib import Path
import json

root = Path(__file__).resolve().parent.parent
p = root / 'lib/features/store/presentation/store_screen.dart'
s = p.read_text(encoding='utf-8')
s = s.replace("import '../../../app/providers.dart';", "import '../../../app/providers.dart';\nimport '../../../app/theme/top_gym_theme.dart';\nimport '../../../app/theme/top_gym_motion.dart';\nimport '../../../app/widgets/top_gym_date_range_picker.dart';")
start = s.index('  Widget _icon(')
end = s.index('  @override', start)
s = s[:start] + '''  Widget _icon(String label, IconData icon, VoidCallback? pressed) =>
      StoreActionButton(label: t(label), icon: icon, onPressed: pressed);

  Widget _primaryFilters() {
    if ([StoreSection.products, StoreSection.customers, StoreSection.suppliers].contains(widget.section)) {
      return CompactFilterTabs<String>(options: [for (final v in ['all', 'active', 'inactive']) FilterTabOption(value: v, label: t('store${v[0].toUpperCase()}${v.substring(1)}'))], selectedValue: status, onChanged: (v) => setState(() { status = v; _reload(); }));
    }
    if (widget.section == StoreSection.inventory) return const SizedBox.shrink();
    return CompactFilterTabs<int>(options: [for (var i = 0; i < 5; i++) FilterTabOption(value: i, label: t(['storeToday','storeWeek','storeMonth','storeYear','storeCustom'][i]))], selectedValue: period, onChanged: (v) async {
      if (v == 4) {
        final result = await showTopGymDateRangePicker(context: context, firstDate: DateTime(2000), lastDate: DateTime(2100), initialDateRange: custom);
        if (result == null || !mounted) return;
        custom = result;
      }
      setState(() { period = v; _reload(); });
    });
  }

  Widget _toolbar() => WorkspaceListToolbar(child: LayoutBuilder(builder: (context, box) {
    final refresh = _icon('storeRefresh', Icons.refresh_rounded, () => setState(_reload));
    final field = TextField(controller: search, onSubmitted: (_) { debounce?.cancel(); setState(_reload); }, decoration: InputDecoration(hintText: t('storeSearch'), prefixIcon: const Icon(Icons.search_rounded, size: 20), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14), suffixIcon: search.text.isEmpty ? null : IconButton(tooltip: t('storeRemove'), onPressed: () { debounce?.cancel(); search.clear(); setState(_reload); }, icon: const Icon(Icons.close, size: 18))), onChanged: (_) { debounce?.cancel(); debounce = Timer(const Duration(milliseconds: 250), () { if (mounted) setState(_reload); }); });
    if (widget.section == StoreSection.dashboard) return Row(children: [Expanded(child: _primaryFilters()), const SizedBox(width: 12), refresh]);
    if (box.maxWidth >= 1050) return Row(children: [SizedBox(width: 330, child: field), const SizedBox(width: 20), Expanded(child: _primaryFilters()), const SizedBox(width: 12), refresh]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Row(children: [Expanded(child: field), const SizedBox(width: 12), refresh]), if (widget.section != StoreSection.inventory) ...[const SizedBox(height: 8), _primaryFilters()]]);
  }));

''' + s[end:]
s = s.replace("subtitle: t('storeSubtitle'),", "subtitle: t('${widget.section.key}Description'),")
s = s.replace("FilledButton.icon(\n                  onPressed: _add,\n                  icon: Icon(\n                    widget.section == StoreSection.sales\n                        ? Icons.point_of_sale\n                        : Icons.add,\n                  ),\n                  label: Text(\n                    t(", "WorkspaceAddButton(\n                  onPressed: _add,\n                  icon: widget.section == StoreSection.sales ? Icons.point_of_sale : Icons.add,\n                  label: t(")
# Close the replaced heading action's removed Text wrapper.
s = s.replace("                          : 'storeAdd',\n                    ),\n                  ),\n                ),", "                          : 'storeAdd',\n                  ),\n                ),", 1)
start = s.index('          WorkspaceListToolbar(')
end = s.index('          if (widget.section == StoreSection.reports)', start)
s = s[:start] + '          _toolbar(),\n          const SizedBox(height: 12),\n' + s[end:]
# Label and lay out report selectors as a compact two-column filter surface.
s = s.replace('''                return StorePanel(
                  child: Column(
                    children: [''', '''                return WorkspaceListToolbar(
                  child: storeFields([''', 1)
s = s.replace("}, (v) => change(() => reportProduct = v)),", "}, (v) => change(() => reportProduct = v), label: t('storeProducts')),")
s = s.replace("}, (v) => change(() => reportCategory = v)),", "}, (v) => change(() => reportCategory = v), label: t('storeCategories')),")
s = s.replace("}, (v) => change(() => reportLocation = v)),", "}, (v) => change(() => reportLocation = v), label: t('storeLocation')),")
s = s.replace("}, (v) => change(() => reportParty = v)),\n                    ],\n                  ),", "}, (v) => change(() => reportParty = v), label: t('storePartyFilter')),\n                  ]),")
# No context filter appears as an unlabelled, centered chip.
for variable, key in [('invoiceParty','storePartyFilter'),('productKind','storeKind'),('categoryFilter','storeCategories'),('stockLocation','storeLocation'),('stockLevel','storeStock'),('invoiceStatus','statusd63704')]:
    s = s.replace(f'}}, (v) => {variable} = v)', f"}}, (v) => {variable} = v, label: t('{key}'))")
start = s.index('  Widget _filters(')
end = s.index('  Widget _productCard', start)
s = s[:start] + '''  Widget _filters(String selected, Map<String, String> choices, ValueChanged<String> update, {String? label}) {
    if (choices.length < 2) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.only(bottom: 8), child: StoreFilterRow(label: label ?? choices.values.first, child: CompactFilterTabs<String>(options: choices.entries.map((e) => FilterTabOption(value: e.key, label: e.value)).toList(), selectedValue: selected, onChanged: (v) => setState(() => update(v)))));
  }

''' + s[end:]
# Product card retains all existing action callbacks.
start = s.index('  Widget _productCard')
body_start = s.index('    return StorePanel(', start)
actions_start = s.index('          Wrap(\n            spacing: 8,', body_start)
actions_end = s.index('\n        ],\n      ),\n    );', actions_start)
actions = s[actions_start:actions_end]
end = s.index('  Widget _partyCard', start)
s = s[:start] + '''  Widget _productCard(StoreRow row) {
    final c = Theme.of(context).colorScheme, l = L10n.of(context);
    final name = l.isEnglish && '${row['name_en'] ?? ''}'.trim().isNotEmpty ? row['name_en'] as String : row['name_ar'] as String;
    return StorePanel(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Container(width: 48, height: 48, decoration: BoxDecoration(color: c.primary.withValues(alpha: .08), borderRadius: BorderRadius.circular(TopGymRadius.medium)), child: row['image_id'] == null ? Icon(Icons.inventory_2_outlined, color: c.primary, size: 24) : FutureBuilder(future: repo!.attachment(row['image_id'] as String), builder: (context, snapshot) => snapshot.hasData ? ClipRRect(borderRadius: BorderRadius.circular(TopGymRadius.medium), child: Image.file(snapshot.data!, fit: BoxFit.cover)) : const Icon(Icons.image_outlined))),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)), Text([row['brand'], row['category_name']].where((v) => v != null && '$v'.trim().isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.onSurfaceVariant))])),
        const SizedBox(width: 8),
        StoreBadge(label: t(row['active'] == 1 ? 'storeActive' : 'storeInactive'), positive: row['active'] == 1),
      ]),
      const SizedBox(height: 16),
      if ('${row['description']}'.trim().isNotEmpty) ...[Text(row['description'] as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.onSurfaceVariant)), const SizedBox(height: 12)],
      StorePanel(tonal: true, padding: 12, child: Row(children: [Expanded(child: StoreValue(label: t('storePrice'), value: storeCell(l, 'price_minor', row['price_minor']), emphasize: true)), Expanded(child: StoreValue(label: t('storeSku'), value: '${row['code'] ?? row['sku_count']}'))])),
      const SizedBox(height: 12),
      Row(children: [Expanded(child: StoreValue(label: t('storeMain'), value: '${row['main_quantity']}')), Expanded(child: StoreValue(label: t('storeRetail'), value: '${row['retail_quantity']}'))]),
      if (row['barcode'] != null) ...[const SizedBox(height: 12), Row(children: [Icon(Icons.qr_code_2, size: 18, color: c.onSurfaceVariant), const SizedBox(width: 8), Expanded(child: Text('${row['barcode']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall))])],
      const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider(height: 1)),
''' + actions + '''
    ]));
  }

''' + s[end:]
# Party cards preserve all their callbacks as well.
start = s.index('  Widget _partyCard')
actions_start = s.index('        Wrap(\n          spacing: 8,', start)
actions_end = s.index('\n      ],\n    ),\n  );', actions_start)
actions = s[actions_start:actions_end]
end = s.index('  Widget _metrics', start)
s = s[:start] + '''  Widget _partyCard(StoreRow row) => StorePanel(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    StoreSectionHeading(title: row['name'] as String, icon: row['kind'] == 'supplier' ? Icons.local_shipping_outlined : Icons.person_outline, trailing: StoreBadge(label: t(row['active'] == 1 ? 'storeActive' : 'storeInactive'), positive: row['active'] == 1)),
    Row(children: [Icon(Icons.phone_outlined, size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant), const SizedBox(width: 8), Expanded(child: Text('${row['phone']}'.isEmpty ? '—' : '${row['phone']}'))]),
    if ('${row['address']}'.trim().isNotEmpty) ...[const SizedBox(height: 8), Text('${row['address']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall)],
    const SizedBox(height: 16),
    StorePanel(tonal: true, padding: 12, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      StoreValue(label: t('storeOutstanding'), value: storeCell(L10n.of(context), 'outstanding_minor', row['outstanding_minor']), emphasize: true),
      const SizedBox(height: 12),
      Row(children: [for (final key in ['total_minor','paid_minor']) Expanded(child: StoreValue(label: storeLabel(L10n.of(context), key), value: storeCell(L10n.of(context), key, row[key])))]),
    ])),
    const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1)),
''' + actions + '''
  ]));
''' + s[end:]
start = s.index('  Widget _metrics(')
end = s.index('  Widget _dashboard', start)
s = s[:start] + '''  Widget _metrics(Map<String, int> metrics) => StoreMetricGrid(children: [
    for (final e in metrics.entries) StorePanel(padding: 14, child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 76), child: StoreValue(label: storeLabel(L10n.of(context), e.key), value: storeCell(L10n.of(context), e.key, e.value), emphasize: true))),
  ]);
''' + s[end:]
s = s.replace("}) => ConstrainedBox(\n      constraints: const BoxConstraints(minWidth: 160, maxWidth: 230),\n      child: InkWell(", "}) => InkWell(")
# Close one wrapper around dashboard metric.
start = s.index('    Widget metric(')
end = s.index('    Widget bars(', start)
part = s[start:end]
part = part.replace('''      ),
    );
''', '''    );
''')
s = s[:start]+part+s[end:]
s = s.replace("Text(t('storeToday'), style: Theme.of(context).textTheme.titleLarge),\n        const SizedBox(height: 12),\n        Wrap(\n          spacing: 12,\n          runSpacing: 12,", "StoreSectionHeading(title: t('storeToday'), icon: Icons.today_outlined),\n        StoreMetricGrid(")
s = s.replace("Text(t('storePeriod'), style: Theme.of(context).textTheme.titleLarge),\n        const SizedBox(height: 12),", "StoreSectionHeading(title: t('storePeriod'), icon: Icons.analytics_outlined),")
s = s.replace("Text(title, style: Theme.of(context).textTheme.titleMedium),\n            const SizedBox(height: 16),", "StoreSectionHeading(title: title, icon: Icons.bar_chart_rounded),")
# Distinct labelled section headings throughout details and follow-up sections.
import re
s = re.sub(r"Text\(\s*t\('(storeReceivables|storeLowStock|storeCollections|storeReturns|storeAttachments)'\),\s*style: Theme.of\(context\).textTheme.titleMedium,?\s*\)", r"StoreSectionHeading(title: t('\1'))", s)
# Improve empty surface, table, and consistent details dialog header.
s = s.replace("StorePanel(\n                      child: Padding(\n                        padding: const EdgeInsets.all(24),\n                        child: Center(child: Text(t('storeEmpty'))),\n                      ),\n                    )", "const StorePanel(child: StoreEmptyState())")
s = s.replace("      builder: (dialogContext) => StatefulBuilder(", "      animationStyle: TopGymMotion.dialogStyle(context),\n      builder: (dialogContext) => StatefulBuilder(")
s = s.replace("                  Padding(\n                    padding: const EdgeInsets.all(16),\n                    child: Row(\n                      children: [", "                  Container(\n                    decoration: BoxDecoration(color: Theme.of(c).colorScheme.surfaceContainerLow, borderRadius: const BorderRadius.vertical(top: Radius.circular(TopGymRadius.modal))),\n                    padding: const EdgeInsets.all(16),\n                    child: Row(\n                      children: [\n                        Icon(Icons.article_outlined, color: Theme.of(c).colorScheme.primary),\n                        const SizedBox(width: 12),")
s = s.replace("      return StorePanel(child: Center(child: Text(l.message('storeEmpty'))));", "      return const StorePanel(child: StoreEmptyState());")
s = s.replace("constraints: BoxConstraints(minWidth: b.maxWidth),", "constraints: BoxConstraints.tightFor(width: b.maxWidth.clamp(widget.columns.length * 112.0 + (widget.actions == null ? 0 : 112), double.infinity)),")
s = s.replace("                  headingRowHeight: 44,", "                  headingRowHeight: 48,\n                  headingTextStyle: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800, color: c.onSurface),\n                  dividerThickness: .6,")
s = s.replace("                      DataColumn(\n                        label:", "                      DataColumn(\n                        columnWidth: FlexColumnWidth(['name_ar','party','notes'].contains(key) ? 1.5 : 1),\n                        label:")
s = s.replace("DataColumn(label: Text(l.message('storeDetails')))", "DataColumn(columnWidth: const FixedColumnWidth(112), label: Expanded(child: Text(l.message('storeActions'), textAlign: TextAlign.center)))")
s = s.replace("                                  child: Text(\n                                    storeCell(l, col, row[col]),\n                                    textAlign: TextAlign.center,\n                                    maxLines: 2,\n                                    overflow: TextOverflow.ellipsis,\n                                  ),", "                                  child: Tooltip(message: storeCell(l, col, row[col]), child: col == 'status' ? StoreBadge(label: storeCell(l, col, row[col]), positive: row[col] == 'paid', warning: ['partial','credit'].contains(row[col])) : Text(storeCell(l, col, row[col]), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: col.endsWith('_minor') ? FontWeight.w700 : FontWeight.w500))),")
s = s.replace("                                mainAxisSize: MainAxisSize.min,\n                                children: widget.actions!(row),", "                                mainAxisAlignment: MainAxisAlignment.center,\n                                spacing: 4,\n                                children: widget.actions!(row),")
s = s.replace("          Padding(\n            padding: const EdgeInsets.all(8),", "          const Divider(height: 1),\n          Padding(\n            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),")
s = s.replace("              children: [\n                Text(\n                  '${page * size + 1}", "              children: [\n                Expanded(child: Text('${l.message('storeRecords')}: $total', style: Theme.of(context).textTheme.bodySmall)),\n                Text(\n                  '${page * size + 1}")
# RTL-correct pagination icons.
s = s.replace("icon: const Icon(Icons.chevron_left),", "icon: Icon(l.isEnglish ? Icons.chevron_left : Icons.chevron_right),")
s = s.replace("icon: const Icon(Icons.chevron_right),", "icon: Icon(l.isEnglish ? Icons.chevron_right : Icons.chevron_left),")
p.write_text(s, encoding='utf-8')

entries = {
 'storeDashboardDescription': ['نظرة واضحة على المبيعات والتحصيل والمخزون في الفرع الحالي', 'Sales, collections and inventory for the current branch'],
 'storeProductsDescription': ['المنتجات والأكواد والأسعار والأرصدة في مكان واحد', 'Manage products, SKUs, prices and stock balances'],
 'storeSalesDescription': ['فواتير البيع والتحصيل والأرصدة المستحقة', 'Sales invoices, collections and outstanding balances'],
 'storePurchasesDescription': ['فواتير الشراء والتوريد ومدفوعات الموردين', 'Purchase invoices, stock receipts and supplier payments'],
 'storeSuppliersDescription': ['بيانات الموردين وحساباتهم وسجل التعاملات', 'Supplier profiles, accounts and transaction history'],
 'storeInventoryDescription': ['أرصدة المخزن ومنفذ البيع والتحويلات والجرد', 'Warehouse and retail balances, transfers and stock counts'],
 'storeCustomersDescription': ['بيانات العملاء وحساباتهم والمديونيات الموثقة', 'Customer profiles, accounts and documented receivables'],
 'storeReturnsDescription': ['مرتجعات البيع والشراء وتسوياتها المالية', 'Sales and purchase returns with their financial settlements'],
 'storeReportsDescription': ['تقارير تفصيلية بفلاتر واضحة ومعاينة وطباعة PDF', 'Detailed reports with filters, preview and PDF printing'],
 'storePartyFilter': ['الطرف', 'Party'],
 'storeActions': ['الإجراءات', 'Actions'],
 'storeProfileSection': ['البيانات الأساسية', 'Basic information'],
 'storeCatalogSection': ['الكود والتسعير', 'SKU and pricing'],
 'storeInvoiceSection': ['بيانات الفاتورة', 'Invoice information'],
 'storeItemsSection': ['بنود الفاتورة', 'Invoice items'],
 'storePaymentSection': ['التحصيل والتسوية', 'Payment and settlement'],
 'storeSummarySection': ['ملخص الفاتورة', 'Invoice summary'],
 'storeReportFilters': ['تخصيص التقرير', 'Report filters'],
}
f=root/'tool/store_messages.json'
data=json.loads(f.read_text(encoding='utf-8')); data.update(entries)
f.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
