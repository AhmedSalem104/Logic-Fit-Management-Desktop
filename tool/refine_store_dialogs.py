from pathlib import Path
root=Path(__file__).resolve().parent.parent
p=root/'lib/features/store/presentation/store_dialogs.dart'
s=p.read_text(encoding='utf-8')
s=s.replace("        children: [\n          storeFields([", "        crossAxisAlignment: CrossAxisAlignment.stretch,\n        children: [\n          StoreSectionHeading(title: _t(context, 'storeProfileSection'), icon: Icons.inventory_2_outlined),\n          storeFields([",1)
s=s.replace("          if (row == null && kind == 'simple') ...[\n            _gap(),", "          if (row == null && kind == 'simple') ...[\n            _gap(),\n            StoreSectionHeading(title: _t(context, 'storeCatalogSection'), icon: Icons.qr_code_2),",1)
start=s.index('Future<String?> createStoreInvoice(')
end=s.index('Future<String?> settleStoreInvoice(',start)
part=s[start:end]
part=part.replace("          children: [\n            storeSelect(", "          children: [\n            StoreSectionHeading(title: _t(context, 'storeInvoiceSection'), icon: Icons.receipt_long_outlined),\n            storeSelect(",1)
part=part.replace("            _gap(),\n            TextField(", "            _gap(),\n            StoreSectionHeading(title: _t(context, 'storeItemsSection'), icon: Icons.shopping_bag_outlined),\n            TextField(",1)
part=part.replace("            storeFields([\n              if (!purchase)", "            StoreSectionHeading(title: _t(context, 'storePaymentSection'), icon: Icons.account_balance_wallet_outlined),\n            storeFields([\n              if (!purchase)",1)
beg=part.index('            StorePanel(\n              child: Wrap(')
fin=part.index('            CheckboxListTile(',beg)
part=part[:beg]+'''            StorePanel(tonal: true, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              StoreSectionHeading(title: _t(context, 'storeSummarySection'), icon: Icons.receipt_outlined),
              StoreMetricGrid(minimumWidth: 210, children: [
                StoreValue(label: _t(context, 'storeGross'), value: storeMoney(gross, strings)),
                StoreValue(label: _t(context, 'storeLineDiscount'), value: storeMoney(lineDiscount, strings)),
                StoreValue(label: _t(context, 'storeInvoiceDiscount'), value: storeMoney(invoiceDiscount, strings)),
                StoreValue(label: _t(context, 'storePaid'), value: storeMoney((storeMinor(cash.text) ?? 0) + (storeMinor(transfer.text) ?? 0) + (storeMinor(wallet.text) ?? 0), strings), emphasize: true),
                StoreValue(label: _t(context, 'storeTotal'), value: storeMoney(total, strings), emphasize: true),
                StoreValue(label: _t(context, 'storeOutstanding'), value: storeMoney(total - (storeMinor(cash.text) ?? 0) - (storeMinor(transfer.text) ?? 0) - (storeMinor(wallet.text) ?? 0) - (storeMinor(credit.text) ?? 0), strings), emphasize: true),
              ]),
            ])),
            _gap(),
''' +part[fin:]
s=s[:start]+part+s[end:]
s=s.replace("          Text(\n            '${_t(context, 'storeOutstanding')}: ${storeMoney(balance, L10n.of(context))}',\n          ),", "          StorePanel(tonal: true, child: StoreValue(label: _t(context, 'storeOutstanding'), value: storeMoney(balance, L10n.of(context)), emphasize: true)),")
start=s.index('Future<String?> returnStoreInvoice(')
end=s.index('Future<String?> storeStockAction(',start)
part=s[start:end]
part=part.replace("            Text(_t(context, 'storeReturnHint')),", "            StorePanel(tonal: true, child: Text(_t(context, 'storeReturnHint'))),")
beg=part.index('            for (final row in available) ...[')
fin=part.index('            _gap(),\n            storeFields([',beg)
part=part[:beg]+'''            StoreSectionHeading(title: _t(context, 'storeItemsSection'), icon: Icons.assignment_return_outlined),
            for (final row in available) ...[
              StorePanel(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('${row['name_snapshot']} · ${row['sku_snapshot']}', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text('${_t(context, 'storeReturned')}: ${row['returned']}/${row['quantity']}', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 16),
                storeField(context, 'storeQuantity', quantities[row['id']]!, integer: true, onChanged: (_) => s.changed()),
              ])),
              _gap(),
            ],
            StorePanel(tonal: true, child: storeFields([
              StoreValue(label: _t(context, 'storeReturnValue'), value: total, emphasize: true),
              StoreValue(label: _t(context, 'storeOutstanding'), value: storeMoney(details['outstanding'] as int, L10n.of(context)), emphasize: true),
            ])),
            _gap(),
            StoreSectionHeading(title: _t(context, 'storePaymentSection'), icon: Icons.account_balance_wallet_outlined),
''' +part[fin:]
s=s[:start]+part+s[end:]
# Avoid unlabeled cramped amount forms in settlement and stock operations.
s=s.replace("        children: [\n          Text('${row['name_ar']} · ${row['code']}'),", "        crossAxisAlignment: CrossAxisAlignment.stretch,\n        children: [\n          StoreSectionHeading(title: '${row['name_ar']} · ${row['code']}', icon: count ? Icons.fact_check_outlined : Icons.swap_horiz_rounded),")
p.write_text(s,encoding='utf-8')

p=root/'lib/features/store/presentation/store_screen.dart';s=p.read_text(encoding='utf-8')
# Label and frame the contextual filters without changing their callbacks.
start=s.index('              return Column(\n                crossAxisAlignment: CrossAxisAlignment.stretch,\n                children: [\n                  if ([')
end=s.index('                  const SizedBox(height: 8),\n                  result,',start)
filters=s[start:end]
filters=filters.replace('''                children: [
                  if ([''', '''                children: [
                  if ([StoreSection.sales, StoreSection.purchases, StoreSection.products, StoreSection.inventory].contains(widget.section)) WorkspaceListToolbar(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if ([''',1)
s=s[:start]+filters+'                  ])),\n'+s[end:]
# Wrap report navigation into accessible compact rows rather than hide the later reports.
start=s.index('            CompactFilterTabs<StoreReportKind>(')
end=s.index('            const SizedBox(height: 12),',start)
s=s[:start]+'''            StorePanel(padding: 12, child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final k in StoreReportKind.values) ChoiceChip(label: Text(storeReportTitle(L10n.of(context), k)), selected: reportKind == k, showCheckmark: false, avatar: Icon(k == reportKind ? Icons.analytics_rounded : Icons.insert_chart_outlined_rounded, size: 18), onSelected: (_) => setState(() { reportKind = k; reportMethod = 'all'; reportParty = reportProduct = reportCategory = reportLocation = 'all'; _reload(); })),
            ])),
''' +s[end:]
# Snapshot metadata is now a bounded, labelled information block.
start=s.index('  Future<void> _document(')
beg=s.index("        Text(\n          '${storeCell",start)
end=s.index('        const SizedBox(height: 12),\n        _metrics({',beg)
s=s[:beg]+'''        StorePanel(tonal: true, child: StoreMetricGrid(minimumWidth: 220, children: [
          StoreValue(label: t('storeNumber'), value: '${storeCell(L10n.of(context), 'kind', doc['kind'])} #${doc['number']}'),
          StoreValue(label: t('storeDate'), value: storeCell(L10n.of(context), 'at', doc['at'])),
          StoreValue(label: t('storePartyFilter'), value: '${data['party_name'] ?? t('storeWalkIn')}'),
          StoreValue(label: t('storeActor'), value: '${data['actor_name']}'),
          if (data['current_due'] != null) StoreValue(label: t('storeDue'), value: '${data['current_due']}'),
        ])),
''' +s[end:]
# Add a labelled item section before document lines, leaving the print/export data untouched.
needle="        StoreTable(\n          rows: lines"
s=s.replace(needle,"        StoreSectionHeading(title: t('storeItemsSection'), icon: Icons.shopping_bag_outlined),\n"+needle,1)
# Report header, branch/date scope, and print action in one panel.
start=s.index('  Widget _report(StoreReport report)')
beg=s.index('      Wrap(',start)
end=s.index('      const SizedBox(height: 12),\n      _metrics(report.metrics)',beg)
old=s[beg:end]
# Reuse the complete existing print callback.
action_start=old.index('          OutlinedButton.icon(')
action_end=old.index('\n        ],',action_start)
action=old[action_start:action_end].strip().rstrip(',')
s=s[:beg]+'''      StorePanel(tonal: true, padding: 12, child: LayoutBuilder(builder: (context, box) {
        final title = StoreSectionHeading(title: storeReportTitle(L10n.of(context), report.kind), subtitle: report.scopeText(L10n.of(context)), icon: Icons.analytics_outlined);
        final print = '''+action+''';
        return box.maxWidth < 600 ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [title, Align(alignment: AlignmentDirectional.centerEnd, child: print)]) : Row(children: [Expanded(child: title), const SizedBox(width: 16), print]);
      })),
''' +s[end:]
p.write_text(s,encoding='utf-8')
