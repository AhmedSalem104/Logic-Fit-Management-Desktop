import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app/providers.dart';
import '../data/local/app_database.dart';
import '../data/repositories/gym_repository.dart';
import 'localization/top_gym_text.dart';
import 'theme/top_gym_motion.dart';
import 'widgets/compact_filter_tabs.dart';
import 'widgets/workspace_list_toolbar.dart';
import 'widgets/workspace_page_heading.dart';
import 'widgets/top_gym_notification.dart';
import 'theme/top_gym_theme.dart';
import '../security/app_permission_catalog.dart';
import 'navigation/navigation_service.dart';
import 'navigation/guided_workflow_engine.dart';
import 'navigation/app_route_registry.dart';
import '../design_system/formatters/top_gym_display_format.dart';

final packagesProvider = FutureProvider<List<MembershipPlan>>((ref) {
  return ref
      .watch(gymRepositoryProvider)
      .listPackages(includeInactive: true, includeArchived: true);
});

final membershipTypesProvider = FutureProvider<List<MembershipType>>((ref) {
  return ref
      .watch(gymRepositoryProvider)
      .listMembershipTypes(includeInactive: true, includeArchived: true);
});

final packagePricesProvider = FutureProvider<List<PackagePriceEntry>>((ref) {
  return ref
      .watch(gymRepositoryProvider)
      .listPackagePrices(includeInactive: true, includeArchived: true);
});

enum CatalogSection { packages, prices }

class PackagesManagementScreen extends ConsumerStatefulWidget {
  const PackagesManagementScreen({
    super.key,
    required this.actorId,
    required this.canManage,
    this.permissions,
    this.section = CatalogSection.packages,
    this.defaultPageSize = 5,
    this.assistantRecordSelection,
    this.quickCreateActionId,
    this.quickCreateRequestId = 0,
  });
  final String actorId;
  final bool canManage;
  final Set<String>? permissions;
  final CatalogSection section;
  final int defaultPageSize;
  final AssistantRecordSelection? assistantRecordSelection;
  final String? quickCreateActionId;
  final int quickCreateRequestId;

  @override
  ConsumerState<PackagesManagementScreen> createState() =>
      _PackagesManagementScreenState();
}

class _PackagesManagementScreenState
    extends ConsumerState<PackagesManagementScreen> {
  String _packageQuery = '';
  String _priceQuery = '';
  String _packageStatus = 'all';
  String _priceStatus = 'all';
  String _priceDuration = 'all';
  int? _handledAssistantRecordRequest;
  int _handledQuickCreateRequest = 0;

  bool _can(String permission) =>
      widget.permissions?.contains(permission) ?? false;

  void _refresh() {
    ref.invalidate(packagesProvider);
    ref.invalidate(membershipTypesProvider);
    ref.invalidate(packagePricesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final packages = ref.watch(packagesProvider);
    final types = ref.watch(membershipTypesProvider);
    final prices = ref.watch(packagePricesProvider);
    final isPackages = widget.section == CatalogSection.packages;
    _openQuickCreateIfRequested(isPackages);
    _openAssistantCatalogRecord(packages, types, prices);
    return _CatalogFrame(
      titleKey: ValueKey(
        isPackages ? 'page-title-packages' : 'page-title-prices',
      ),
      title: isPackages
          ? L10n.tr(context, 'packagesbb94fc')
          : L10n.tr(context, 'pricesd3d452'),
      subtitle: isPackages
          ? L10n.tr(context, 'manageGymPackagesAndTheirStatusf2a366')
          : L10n.tr(context, 'managePricesForEachPackageAnd604723'),
      actions: [
        if (_can(
          isPackages
              ? AppPermissionCatalog.packagesCreate
              : AppPermissionCatalog.pricesCreate,
        ))
          GuideTarget(
            id: isPackages ? 'catalog.package.add' : 'catalog.price.add',
            route: isPackages ? AppRouteId.packages : AppRouteId.prices,
            explanationAr: isPackages
                ? 'يفتح نموذج إنشاء باقة جديدة. يتطلب صلاحية إنشاء الباقات.'
                : 'يفتح نموذج ربط سعر بباقة ونوع عضوية نشطين. يتطلب صلاحية إنشاء الأسعار.',
            explanationEn: isPackages
                ? 'Opens the existing new-package form. Package-create permission is required.'
                : 'Opens the existing form for pricing an active package/type pair. Price-create permission is required.',
            child: WorkspaceAddButton(
              key: ValueKey(
                isPackages ? 'packages-add-button' : 'prices-add-button',
              ),
              label: isPackages
                  ? L10n.tr(context, 'addPackage349747')
                  : L10n.tr(context, 'addPrice9cc229'),
              icon: isPackages
                  ? Icons.inventory_2_outlined
                  : Icons.sell_outlined,
              onPressed: () {
                if (isPackages) {
                  _editPackage(context, null, widget.actorId, ref, _refresh);
                } else {
                  _editPrice(context, null, widget.actorId, ref, _refresh);
                }
              },
            ),
          ),
      ],
      child: isPackages
          ? _packagesTab(packages)
          : _pricesTab(packages, types, prices),
    );
  }

  void _openQuickCreateIfRequested(bool isPackages) {
    final actionId = widget.quickCreateActionId;
    if (widget.quickCreateRequestId == 0 ||
        widget.quickCreateRequestId == _handledQuickCreateRequest ||
        actionId == null) {
      return;
    }
    final expected = isPackages
        ? 'catalog.package.create.form'
        : 'catalog.price.create.form';
    if (actionId != expected) return;
    _handledQuickCreateRequest = widget.quickCreateRequestId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (isPackages && _can(AppPermissionCatalog.packagesCreate)) {
        _editPackage(context, null, widget.actorId, ref, _refresh);
      } else if (!isPackages && _can(AppPermissionCatalog.pricesCreate)) {
        _editPrice(context, null, widget.actorId, ref, _refresh);
      }
    });
  }

  void _openAssistantCatalogRecord(
    AsyncValue<List<MembershipPlan>> packages,
    AsyncValue<List<MembershipType>> types,
    AsyncValue<List<PackagePriceEntry>> prices,
  ) {
    final selection = widget.assistantRecordSelection;
    if (selection == null ||
        selection.requestId == _handledAssistantRecordRequest) {
      return;
    }
    if (selection.entityType == 'plan' &&
        widget.section == CatalogSection.packages) {
      final rows = packages.asData?.value;
      if (rows == null) return;
      _handledAssistantRecordRequest = selection.requestId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final matches = rows.where((row) => row.id == selection.id);
        if (matches.isEmpty) {
          _notifyAssistantRecordUnavailable();
        } else {
          _showPackageDetails(context, matches.first);
        }
      });
      return;
    }
    if (selection.entityType == 'price' &&
        widget.section == CatalogSection.prices) {
      final rows = prices.asData?.value;
      if (rows == null || packages.asData == null || types.asData == null) {
        return;
      }
      _handledAssistantRecordRequest = selection.requestId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final matches = rows.where((row) => row.price.id == selection.id);
        if (matches.isEmpty) {
          _notifyAssistantRecordUnavailable();
        } else {
          final entry = matches.first;
          _showPriceDetails(context, entry.plan, entry.type, entry);
        }
      });
    }
  }

  void _notifyAssistantRecordUnavailable() {
    TopGymNotification.show(
      context,
      Localizations.localeOf(context).languageCode == 'en'
          ? 'This catalog record is unavailable.'
          : 'هذا السجل غير متاح.',
      type: TopGymNotificationType.info,
    );
  }

  Widget _packagesTab(AsyncValue<List<MembershipPlan>> packages) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _scrollableCatalogToolbar(
        WorkspaceListToolbar(
          key: const ValueKey('packages-list-toolbar'),
          child: _CatalogFilterBar(
            screenRoute: AppRouteId.packages,
            searchTargetId: 'catalog.package.search',
            statusTargetId: 'catalog.package.filter.status',
            refreshTargetId: 'catalog.package.refresh',
            searchKey: const ValueKey('packages-search'),
            searchLabel: L10n.t('searchPackages8ddc9c'),
            onSearchChanged: (value) => setState(() => _packageQuery = value),
            statusKey: const ValueKey('packages-filter-tabs'),
            statusValue: _packageStatus,
            statusOptions: [
              FilterTabOption(value: 'all', label: L10n.t('all11fdef')),
              FilterTabOption(value: 'active', label: L10n.t('activec7a84f')),
              FilterTabOption(
                value: 'inactive',
                label: L10n.t('inactiveb94d33'),
              ),
              FilterTabOption(
                value: 'archived',
                label: L10n.t('archived86d9d8'),
              ),
            ],
            onStatusChanged: (value) {
              if (GuideTargetRegistry.instance.suppressPointerAction) return;
              setState(() => _packageStatus = value);
            },
            refreshTooltip: L10n.t('refreshPackagesf617dc'),
            onRefresh: _refresh,
          ),
        ),
      ),
      const SizedBox(height: 12),
      Expanded(
        child: packages.when(
          loading: () => const _CatalogLoading(),
          error: (error, _) =>
              _CatalogError(message: '$error', onRetry: _refresh),
          data: (rows) {
            final filtered = rows.where((package) {
              final statusMatches = switch (_packageStatus) {
                'active' => package.isActive && package.archivedAt == null,
                'inactive' => !package.isActive && package.archivedAt == null,
                'archived' => package.archivedAt != null,
                _ => true,
              };
              return statusMatches &&
                  _matches(
                    _packageQuery,
                    '${package.nameAr} ${package.code} ${package.description ?? ''}',
                  );
            }).toList()..sort((a, b) => a.nameAr.compareTo(b.nameAr));
            if (filtered.isEmpty) {
              return _CatalogEmpty(message: L10n.t('noMatchingPackagesa2c8f9'));
            }
            return GuideTarget(
              id: 'catalog.package.list',
              route: AppRouteId.packages,
              passThroughInExplainMode: true,
              explanationAr:
                  'قائمة الباقات وإجراءات عرضها وتعديلها وتغيير حالتها أو أرشفتها بحسب الصلاحية.',
              explanationEn:
                  'Package records and their permission-gated view, edit, status and archive actions.',
              child: _ResponsiveCatalogGrid(
                key: const ValueKey('packages-card-grid'),
                itemCount: filtered.length,
                itemExtent: 258,
                itemBuilder: (context, index) {
                  final package = filtered[index];
                  final archived = package.archivedAt != null;
                  return _PremiumPackageCard(
                    key: ValueKey('catalog-card-package-${package.id}'),
                    package: package,
                    onView: () => _showPackageDetails(context, package),
                    onEdit: () => _editPackage(
                      context,
                      package,
                      widget.actorId,
                      ref,
                      _refresh,
                      assistantSavedEvent: 'catalog.package.edit.saved',
                    ),
                    onToggle: () => _guard(
                      context,
                      ref,
                      () => ref
                          .read(gymRepositoryProvider)
                          .setPackageActive(
                            actor: widget.actorId,
                            id: package.id,
                            active: !package.isActive,
                          ),
                      _refresh,
                      assistantCompletionEvent: 'catalog.package.status.saved',
                    ),
                    onArchive: () => _confirmDelete(
                      context,
                      route: AppRouteId.packages,
                      targetId: 'catalog.package.archive.confirmation',
                      confirmRequired: ref
                          .read(systemSettingsProvider)
                          .confirmSensitiveOperations,
                      title: L10n.t('deleteOrArchiveThisPackaged2b388'),
                      message: L10n.t('packagesLinkedToASavedMembership741adf'),
                      onConfirm: () => _guard(
                        context,
                        ref,
                        () => ref
                            .read(gymRepositoryProvider)
                            .deleteOrArchivePackage(
                              actor: widget.actorId,
                              id: package.id,
                            ),
                        _refresh,
                        assistantCompletionEvent:
                            'catalog.package.archive.saved',
                      ),
                    ),
                    canEdit:
                        _can(AppPermissionCatalog.packagesEdit) && !archived,
                    canToggle:
                        _can(AppPermissionCatalog.packagesStatus) && !archived,
                    canDeleteArchive:
                        _can(AppPermissionCatalog.packagesDeleteArchive) &&
                        !archived,
                  );
                },
              ),
            );
          },
        ),
      ),
    ],
  );

  Widget _pricesTab(
    AsyncValue<List<MembershipPlan>> packages,
    AsyncValue<List<MembershipType>> types,
    AsyncValue<List<PackagePriceEntry>> prices,
  ) {
    final supportedTypes = [...?types.value]
      ..sort((a, b) => a.durationValue.compareTo(b.durationValue));
    final durationOptions = <FilterTabOption<String>>[
      FilterTabOption(value: 'all', label: L10n.t('allDurationse3fb59')),
      for (final type in supportedTypes)
        FilterTabOption(value: type.code, label: type.nameAr),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _scrollableCatalogToolbar(
          WorkspaceListToolbar(
            key: const ValueKey('prices-list-toolbar'),
            child: _CatalogFilterBar(
              screenRoute: AppRouteId.prices,
              searchTargetId: 'catalog.price.search',
              statusTargetId: 'catalog.price.filter.status',
              durationTargetId: 'catalog.price.filter.duration',
              refreshTargetId: 'catalog.price.refresh',
              searchKey: const ValueKey('prices-search'),
              searchLabel: L10n.t('searchPricesb7aaca'),
              onSearchChanged: (value) => setState(() => _priceQuery = value),
              statusKey: const ValueKey('prices-filter-tabs'),
              statusValue: _priceStatus,
              statusOptions: [
                FilterTabOption(value: 'all', label: L10n.t('all11fdef')),
                FilterTabOption(value: 'active', label: L10n.t('activec7a84f')),
                FilterTabOption(
                  value: 'inactive',
                  label: L10n.t('inactiveb94d33'),
                ),
                FilterTabOption(
                  value: 'missing',
                  label: L10n.t('missingPrices2c75c4'),
                ),
                FilterTabOption(
                  value: 'archived',
                  label: L10n.t('archived86d9d8'),
                ),
              ],
              onStatusChanged: (value) {
                if (GuideTargetRegistry.instance.suppressPointerAction) return;
                setState(() => _priceStatus = value);
              },
              durationKey: const ValueKey('prices-duration-tabs'),
              durationValue: _priceDuration,
              durationOptions: durationOptions,
              onDurationChanged: (value) {
                if (GuideTargetRegistry.instance.suppressPointerAction) return;
                setState(() => _priceDuration = value);
              },
              refreshTooltip: L10n.t('refreshPricesb4ca2b'),
              onRefresh: _refresh,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(child: _buildPriceMatrix(packages, types, prices)),
      ],
    );
  }

  Widget _buildPriceMatrix(
    AsyncValue<List<MembershipPlan>> packages,
    AsyncValue<List<MembershipType>> types,
    AsyncValue<List<PackagePriceEntry>> prices,
  ) {
    if (packages.isLoading || types.isLoading || prices.isLoading) {
      return const _CatalogLoading();
    }
    if (packages.hasError || types.hasError || prices.hasError) {
      return _CatalogError(
        message: '${packages.error ?? types.error ?? prices.error}',
        onRetry: _refresh,
      );
    }
    final allPackages = packages.value ?? const <MembershipPlan>[];
    final allTypes = types.value ?? const <MembershipType>[];
    final priceEntries = [...?prices.value];
    priceEntries.sort((a, b) => b.price.updatedAt.compareTo(a.price.updatedAt));
    final entriesByPair = <String, List<PackagePriceEntry>>{};
    for (final entry in priceEntries) {
      entriesByPair
          .putIfAbsent('${entry.plan.id}|${entry.type.id}', () => [])
          .add(entry);
    }
    final rows =
        <
          ({MembershipPlan plan, MembershipType type, PackagePriceEntry? entry})
        >[];
    for (final package in allPackages) {
      for (final type in allTypes) {
        final pairEntries =
            entriesByPair['${package.id}|${type.id}'] ??
            const <PackagePriceEntry>[];
        final currentEntries = pairEntries
            .where((entry) => entry.price.archivedAt == null)
            .toList();
        final archivedEntries = pairEntries
            .where((entry) => entry.price.archivedAt != null)
            .toList();
        if (_priceStatus == 'archived') {
          for (final entry in archivedEntries) {
            rows.add((plan: package, type: type, entry: entry));
          }
        } else {
          final entry = currentEntries.isNotEmpty
              ? currentEntries.first
              : _priceStatus == 'missing'
              ? (archivedEntries.isEmpty ? null : archivedEntries.first)
              : archivedEntries.isEmpty
              ? null
              : archivedEntries.first;
          rows.add((plan: package, type: type, entry: entry));
        }
      }
    }
    rows.removeWhere((row) {
      final archived = row.entry?.price.archivedAt != null;
      final statusMatches = switch (_priceStatus) {
        'active' => row.entry != null && row.entry!.price.isActive && !archived,
        'inactive' =>
          row.entry != null && !row.entry!.price.isActive && !archived,
        'missing' => row.entry == null,
        'archived' => archived,
        _ => true,
      };
      final searchable =
          '${row.plan.nameAr} ${row.plan.code} ${row.type.nameAr} ${row.type.code} ${row.entry?.price.priceMinor ?? ''} ${row.entry == null ? '' : _money(row.entry!.price.priceMinor)}';
      final durationMatches =
          _priceDuration == 'all' || row.type.code == _priceDuration;
      return !statusMatches ||
          !durationMatches ||
          !_matches(_priceQuery, searchable);
    });
    rows.sort((a, b) {
      final byPlan = a.plan.nameAr.compareTo(b.plan.nameAr);
      if (byPlan != 0) return byPlan;
      final byDuration = a.type.durationValue.compareTo(b.type.durationValue);
      if (byDuration != 0) return byDuration;
      return (b.entry?.price.updatedAt ?? DateTime(0)).compareTo(
        a.entry?.price.updatedAt ?? DateTime(0),
      );
    });
    if (rows.isEmpty) {
      return _CatalogEmpty(
        message: L10n.t('noMatchingRecordsCheckActivePackages5990c4'),
      );
    }
    return GuideTarget(
      id: 'catalog.price.list',
      route: AppRouteId.prices,
      passThroughInExplainMode: true,
      explanationAr:
          'مصفوفة أسعار الباقات وأنواع العضوية؛ تتيح عرض السعر وتعديله وتغيير حالته أو أرشفته بحسب الصلاحية.',
      explanationEn:
          'Package and membership-type price matrix with permission-gated view, edit, status and archive actions.',
      child: _ResponsiveCatalogGrid(
        key: const ValueKey('prices-card-grid'),
        itemCount: rows.length,
        itemExtent: 286,
        itemBuilder: (context, index) {
          final row = rows[index];
          final entry = row.entry;
          final archived = entry?.price.archivedAt != null;
          final canAdd =
              row.plan.isActive &&
              row.plan.archivedAt == null &&
              row.type.isActive &&
              row.type.archivedAt == null;
          return _PremiumPriceCard(
            key: ValueKey(
              'catalog-card-price-${entry?.price.id ?? '${row.plan.id}-${row.type.id}'}',
            ),
            targetRecordId:
                entry?.price.id ?? 'missing:${row.plan.id}:${row.type.id}',
            planName: row.plan.nameAr,
            planCode: row.plan.code,
            membershipType: row.type.nameAr,
            duration: _duration(row.type),
            priceMinor: entry?.price.priceMinor,
            isActive: entry?.price.isActive ?? false,
            archived: archived,
            onView: entry == null
                ? null
                : () => _showPriceDetails(context, row.plan, row.type, entry),
            onEdit: entry == null || !_can(AppPermissionCatalog.pricesEdit)
                ? null
                : () => _editPrice(
                    context,
                    entry,
                    widget.actorId,
                    ref,
                    _refresh,
                    assistantSavedEvent: 'catalog.price.edit.saved',
                  ),
            onToggle: entry == null || !_can(AppPermissionCatalog.pricesStatus)
                ? null
                : () => _guard(
                    context,
                    ref,
                    () => ref
                        .read(gymRepositoryProvider)
                        .setPriceActive(
                          actor: widget.actorId,
                          id: entry.price.id,
                          active: !entry.price.isActive,
                        ),
                    _refresh,
                    assistantCompletionEvent: 'catalog.price.status.saved',
                  ),
            onDelete:
                entry == null || !_can(AppPermissionCatalog.pricesDeleteArchive)
                ? null
                : () => _confirmDelete(
                    context,
                    route: AppRouteId.prices,
                    targetId: 'catalog.price.archive.confirmation',
                    confirmRequired: ref
                        .read(systemSettingsProvider)
                        .confirmSensitiveOperations,
                    title: L10n.t('deleteOrArchiveThisPricecb930a'),
                    message: L10n.t('pricesLinkedToSavedMembershipsAre139e6d'),
                    onConfirm: () => _guard(
                      context,
                      ref,
                      () => ref
                          .read(gymRepositoryProvider)
                          .deleteOrArchivePrice(
                            actor: widget.actorId,
                            id: entry.price.id,
                          ),
                      _refresh,
                      assistantCompletionEvent: 'catalog.price.archive.saved',
                    ),
                  ),
            onAdd:
                entry == null &&
                    canAdd &&
                    _can(AppPermissionCatalog.pricesCreate)
                ? () => _editPrice(
                    context,
                    null,
                    widget.actorId,
                    ref,
                    _refresh,
                    initialPlanId: row.plan.id,
                    initialTypeId: row.type.id,
                  )
                : null,
            canEdit: _can(AppPermissionCatalog.pricesEdit),
            canToggle: _can(AppPermissionCatalog.pricesStatus),
            canDeleteArchive: _can(AppPermissionCatalog.pricesDeleteArchive),
            canAdd: _can(AppPermissionCatalog.pricesCreate),
          );
        },
      ),
    );
  }

  Future<void> _showPackageDetails(
    BuildContext context,
    MembershipPlan package,
  ) => showTopGymDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(package.nameAr),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _catalogValueTarget(
              id: 'catalog.package.details.code',
              route: AppRouteId.packages,
              explanationAr: 'هذا هو الكود الداخلي الذي يميز الباقة في النظام.',
              explanationEn: 'The internal code that identifies this package.',
              child: _DetailLine(
                label: L10n.tr(context, 'code9fcc5a'),
                value: package.code,
              ),
            ),
            _catalogValueTarget(
              id: 'catalog.package.details.description',
              route: AppRouteId.packages,
              explanationAr: 'وصف الباقة المحفوظ، إن وُجد.',
              explanationEn: 'The saved package description, when provided.',
              child: _DetailLine(
                label: L10n.tr(context, 'descriptiona9965b'),
                value: package.description ?? '—',
              ),
            ),
            _catalogValueTarget(
              id: 'catalog.package.details.status',
              route: AppRouteId.packages,
              explanationAr:
                  'حالة الباقة الحالية؛ الأرشفة تحتفظ بالمراجع التاريخية.',
              explanationEn:
                  'Current package state; archiving preserves historical references.',
              child: _DetailLine(
                label: L10n.tr(context, 'statusd63704'),
                value: package.archivedAt != null
                    ? L10n.tr(context, 'archived09783f')
                    : package.isActive
                    ? L10n.tr(context, 'active6cf44b')
                    : L10n.tr(context, 'inactive5db7cc'),
              ),
            ),
            _catalogValueTarget(
              id: 'catalog.package.details.created',
              route: AppRouteId.packages,
              explanationAr: 'تاريخ إنشاء سجل الباقة.',
              explanationEn: 'When this package record was created.',
              child: _DetailLine(
                label: L10n.tr(context, 'createdOn070d26'),
                value: _date(package.createdAt),
              ),
            ),
            _catalogValueTarget(
              id: 'catalog.package.details.updated',
              route: AppRouteId.packages,
              explanationAr: 'تاريخ آخر تعديل محفوظ على الباقة.',
              explanationEn: 'When this package was last updated.',
              child: _DetailLine(
                label: L10n.tr(context, 'lastUpdated2723fb'),
                value: _date(package.updatedAt),
              ),
            ),
          ],
        ),
      ),
      actions: [
        _catalogDetailTarget(
          id: 'catalog.package.details.close',
          route: AppRouteId.packages,
          explanationAr: 'إغلاق نافذة تفاصيل الباقة دون تغيير بياناتها.',
          explanationEn: 'Close package details without changing the record.',
          child: TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(L10n.tr(context, 'close5bf826')),
          ),
        ),
      ],
    ),
  );

  Future<void> _showPriceDetails(
    BuildContext context,
    MembershipPlan plan,
    MembershipType type,
    PackagePriceEntry? entry,
  ) => showTopGymDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text('${plan.nameAr} — ${type.nameAr}'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _catalogValueTarget(
              id: 'catalog.price.details.package',
              route: AppRouteId.prices,
              explanationAr: 'الباقة المرتبطة بصف السعر المعروض.',
              explanationEn: 'The package associated with this price entry.',
              child: _DetailLine(
                label: L10n.tr(context, 'packagebcbc89'),
                value: plan.nameAr,
              ),
            ),
            _catalogValueTarget(
              id: 'catalog.price.details.type',
              route: AppRouteId.prices,
              explanationAr: 'نوع العضوية المرتبط بصف السعر المعروض.',
              explanationEn:
                  'The membership type associated with this price entry.',
              child: _DetailLine(
                label: L10n.tr(context, 'membershipTypeba6625'),
                value: type.nameAr,
              ),
            ),
            _catalogValueTarget(
              id: 'catalog.price.details.duration',
              route: AppRouteId.prices,
              explanationAr:
                  'مدة نوع العضوية ووحدتها كما هي معرفة في الكتالوج.',
              explanationEn:
                  'The membership duration and unit defined in the catalog.',
              child: _DetailLine(
                label: L10n.tr(context, 'durationfbd816'),
                value: _duration(type),
              ),
            ),
            _catalogValueTarget(
              id: 'catalog.price.details.amount',
              route: AppRouteId.prices,
              explanationAr:
                  'السعر الحالي المحفوظ لهذا الزوج من الباقة ونوع العضوية.',
              explanationEn:
                  'The current saved price for this package and membership-type pair.',
              child: _DetailLine(
                label: L10n.tr(context, 'currentPrice6bed37'),
                value: entry == null
                    ? L10n.tr(context, 'notSpecifiedb2c702')
                    : _money(entry.price.priceMinor),
              ),
            ),
            _catalogDetailTarget(
              id: 'catalog.price.details.status',
              route: AppRouteId.prices,
              explanationAr: 'حالة السعر الحالي؛ وقد لا يوجد سجل سعر بعد.',
              explanationEn:
                  'Current price status; a price may not yet be recorded.',
              child: _DetailLine(
                label: L10n.tr(context, 'statusd63704'),
                value: entry == null
                    ? L10n.tr(context, 'noPriceRecordedbb14b2')
                    : entry.price.archivedAt != null
                    ? L10n.tr(context, 'archived9742be')
                    : entry.price.isActive
                    ? L10n.tr(context, 'active41b054')
                    : L10n.tr(context, 'inactive499473'),
              ),
            ),
            if (entry != null)
              _catalogDetailTarget(
                id: 'catalog.price.details.updated',
                route: AppRouteId.prices,
                explanationAr: 'تاريخ آخر تعديل محفوظ للسعر.',
                explanationEn: 'When this price was last updated.',
                child: _DetailLine(
                  label: L10n.tr(context, 'lastUpdated2723fb'),
                  value: _date(entry.price.updatedAt),
                ),
              ),
          ],
        ),
      ),
      actions: [
        _catalogValueTarget(
          id: 'catalog.price.details.close',
          route: AppRouteId.prices,
          explanationAr: 'إغلاق نافذة تفاصيل السعر دون تعديل السجل.',
          explanationEn: 'Close price details without editing the record.',
          child: TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(L10n.tr(context, 'close5bf826')),
          ),
        ),
      ],
    ),
  );
}

class PricingManagementScreen extends StatelessWidget {
  const PricingManagementScreen({
    super.key,
    required this.actorId,
    required this.canManage,
    this.permissions,
    this.defaultPageSize = 5,
    this.assistantRecordSelection,
    this.quickCreateActionId,
    this.quickCreateRequestId = 0,
  });

  final String actorId;
  final bool canManage;
  final Set<String>? permissions;
  final int defaultPageSize;
  final AssistantRecordSelection? assistantRecordSelection;
  final String? quickCreateActionId;
  final int quickCreateRequestId;

  @override
  Widget build(BuildContext context) => PackagesManagementScreen(
    key: const ValueKey('pricing-catalog-content'),
    actorId: actorId,
    canManage: canManage,
    permissions: permissions,
    section: CatalogSection.prices,
    defaultPageSize: defaultPageSize,
    assistantRecordSelection: assistantRecordSelection,
    quickCreateActionId: quickCreateActionId,
    quickCreateRequestId: quickCreateRequestId,
  );
}

class MembershipTypesManagementScreen extends ConsumerStatefulWidget {
  const MembershipTypesManagementScreen({
    super.key,
    required this.actorId,
    required this.canManage,
    this.permissions,
    this.defaultPageSize = 5,
    this.assistantRecordSelection,
    this.quickCreateActionId,
    this.quickCreateRequestId = 0,
  });
  final String actorId;
  final bool canManage;
  final Set<String>? permissions;
  final int defaultPageSize;
  final AssistantRecordSelection? assistantRecordSelection;
  final String? quickCreateActionId;
  final int quickCreateRequestId;

  @override
  ConsumerState<MembershipTypesManagementScreen> createState() =>
      _MembershipTypesManagementScreenState();
}

class _MembershipTypesManagementScreenState
    extends ConsumerState<MembershipTypesManagementScreen> {
  String _query = '';
  String _status = 'all';
  int? _handledAssistantRecordRequest;
  int _handledQuickCreateRequest = 0;

  bool _can(String permission) =>
      widget.permissions?.contains(permission) ?? false;

  void _refresh() {
    ref.invalidate(membershipTypesProvider);
    ref.invalidate(packagePricesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final types = ref.watch(membershipTypesProvider);
    _openQuickCreateIfRequested();
    _openAssistantTypeIfReady(types);
    return _CatalogFrame(
      title: L10n.tr(context, 'membershipTypes07f04a'),
      titleKey: const ValueKey('page-title-membership-types'),
      subtitle: L10n.tr(context, 'membershipDurationsAndExpiryDateRulesf2c64f'),
      actions: [
        if (_can(AppPermissionCatalog.typesCreate))
          GuideTarget(
            id: 'catalog.membershipType.add',
            route: AppRouteId.membershipTypes,
            explanationAr:
                'يفتح نموذج إنشاء نوع ومدة عضوية. يتطلب صلاحية الإنشاء.',
            explanationEn:
                'Opens the membership type and duration form. Create permission is required.',
            child: WorkspaceAddButton(
              key: const ValueKey('membership-types-add-button'),
              label: L10n.tr(context, 'addMembershipType93292c'),
              icon: Icons.add_rounded,
              onPressed: () =>
                  _editType(context, null, widget.actorId, ref, _refresh),
            ),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _scrollableCatalogToolbar(
            WorkspaceListToolbar(
              key: const ValueKey('membership-types-list-toolbar'),
              child: _CatalogFilterBar(
                screenRoute: AppRouteId.membershipTypes,
                searchTargetId: 'catalog.membershipType.search',
                statusTargetId: 'catalog.membershipType.filter.status',
                refreshTargetId: 'catalog.membershipType.refresh',
                searchKey: const ValueKey('membership-types-search'),
                searchLabel: L10n.tr(context, 'searchMembershipTypesbd306d'),
                onSearchChanged: (value) {
                  if (GuideTargetRegistry.instance.suppressPointerAction) {
                    return;
                  }
                  setState(() => _query = value);
                },
                statusKey: const ValueKey('membership-types-status-tabs'),
                statusValue: _status,
                statusOptions: [
                  FilterTabOption(
                    value: 'all',
                    label: L10n.tr(context, 'all11fdef'),
                  ),
                  FilterTabOption(
                    value: 'active',
                    label: L10n.tr(context, 'activec7a84f'),
                  ),
                  FilterTabOption(
                    value: 'inactive',
                    label: L10n.tr(context, 'inactiveb94d33'),
                  ),
                  FilterTabOption(
                    value: 'archived',
                    label: L10n.tr(context, 'archived86d9d8'),
                  ),
                ],
                onStatusChanged: (value) {
                  if (GuideTargetRegistry.instance.suppressPointerAction) {
                    return;
                  }
                  setState(() => _status = value);
                },
                refreshTooltip: L10n.tr(
                  context,
                  'refreshMembershipTypesdd7ba9',
                ),
                onRefresh: _refresh,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: types.when(
              loading: () => const _CatalogLoading(),
              error: (error, _) =>
                  _CatalogError(message: '$error', onRetry: _refresh),
              data: (rows) {
                final filtered =
                    rows.where((type) {
                      final statusMatches = switch (_status) {
                        'active' => type.isActive && type.archivedAt == null,
                        'inactive' => !type.isActive && type.archivedAt == null,
                        'archived' => type.archivedAt != null,
                        _ => true,
                      };
                      return statusMatches &&
                          _matches(
                            _query,
                            '${type.nameAr} ${type.code} ${_duration(type)}',
                          );
                    }).toList()..sort((a, b) {
                      final byDuration = a.durationValue.compareTo(
                        b.durationValue,
                      );
                      return byDuration == 0
                          ? a.nameAr.compareTo(b.nameAr)
                          : byDuration;
                    });
                if (filtered.isEmpty) {
                  return _CatalogEmpty(
                    message: L10n.tr(
                      context,
                      'noMatchingMembershipTypes3c090a',
                    ),
                  );
                }
                return GuideTarget(
                  id: 'catalog.membershipType.list',
                  route: AppRouteId.membershipTypes,
                  passThroughInExplainMode: true,
                  explanationAr:
                      'قائمة أنواع ومدد العضوية وإجراءات التعديل والحالة والأرشفة المسموح بها.',
                  explanationEn:
                      'Membership type and duration records with authorized edit, status and archive actions.',
                  child: _ResponsiveCatalogGrid(
                    key: const ValueKey('membership-types-card-grid'),
                    itemCount: filtered.length,
                    itemExtent: 286,
                    itemBuilder: (context, index) {
                      final type = filtered[index];
                      final archived = type.archivedAt != null;
                      return _PremiumMembershipTypeCard(
                        key: ValueKey('catalog-card-type-${type.id}'),
                        type: type,
                        onView: () => _showTypeDetails(context, type),
                        onEdit: () => _editType(
                          context,
                          type,
                          widget.actorId,
                          ref,
                          _refresh,
                          assistantSavedEvent:
                              'catalog.membershipType.edit.saved',
                        ),
                        onToggle: () => _guard(
                          context,
                          ref,
                          () => ref
                              .read(gymRepositoryProvider)
                              .setMembershipTypeActive(
                                actor: widget.actorId,
                                id: type.id,
                                active: !type.isActive,
                              ),
                          _refresh,
                          assistantCompletionEvent:
                              'catalog.membershipType.status.saved',
                        ),
                        onArchive: () => _confirmDelete(
                          context,
                          route: AppRouteId.membershipTypes,
                          targetId:
                              'catalog.membershipType.archive.confirmation',
                          confirmRequired: ref
                              .read(systemSettingsProvider)
                              .confirmSensitiveOperations,
                          title: L10n.tr(
                            context,
                            'deleteOrArchiveThisMembershipType05e328',
                          ),
                          message: L10n.tr(
                            context,
                            'typesReferencedByPreviousMembershipsAre9ab18c',
                          ),
                          onConfirm: () => _guard(
                            context,
                            ref,
                            () => ref
                                .read(gymRepositoryProvider)
                                .deleteOrArchiveMembershipType(
                                  actor: widget.actorId,
                                  id: type.id,
                                ),
                            _refresh,
                            assistantCompletionEvent:
                                'catalog.membershipType.archive.saved',
                          ),
                        ),
                        canEdit:
                            _can(AppPermissionCatalog.typesEdit) && !archived,
                        canToggle:
                            _can(AppPermissionCatalog.typesStatus) && !archived,
                        canDeleteArchive:
                            _can(AppPermissionCatalog.typesDeleteArchive) &&
                            !archived,
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _openQuickCreateIfRequested() {
    if (widget.quickCreateActionId != 'catalog.membershipType.create.form' ||
        widget.quickCreateRequestId == 0 ||
        widget.quickCreateRequestId == _handledQuickCreateRequest) {
      return;
    }
    _handledQuickCreateRequest = widget.quickCreateRequestId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _can(AppPermissionCatalog.typesCreate)) {
        _editType(context, null, widget.actorId, ref, _refresh);
      }
    });
  }

  void _openAssistantTypeIfReady(AsyncValue<List<MembershipType>> types) {
    final selection = widget.assistantRecordSelection;
    if (selection == null ||
        selection.entityType != 'type' ||
        selection.requestId == _handledAssistantRecordRequest) {
      return;
    }
    final rows = types.asData?.value;
    if (rows == null) return;
    _handledAssistantRecordRequest = selection.requestId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final matches = rows.where((row) => row.id == selection.id);
      if (matches.isEmpty) {
        TopGymNotification.show(
          context,
          Localizations.localeOf(context).languageCode == 'en'
              ? 'This catalog record is unavailable.'
              : 'هذا السجل غير متاح.',
          type: TopGymNotificationType.info,
        );
      } else {
        _showTypeDetails(context, matches.first);
      }
    });
  }

  Future<void> _showTypeDetails(
    BuildContext context,
    MembershipType type,
  ) => showTopGymDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(type.nameAr),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _catalogValueTarget(
              id: 'catalog.membershipType.details.code',
              route: AppRouteId.membershipTypes,
              explanationAr: 'الكود الداخلي الفريد لنوع العضوية.',
              explanationEn:
                  'The unique internal code for this membership type.',
              child: _DetailLine(
                label: L10n.tr(context, 'code9fcc5a'),
                value: type.code,
              ),
            ),
            _catalogValueTarget(
              id: 'catalog.membershipType.details.duration',
              route: AppRouteId.membershipTypes,
              explanationAr: 'قيمة المدة ووحدتها كما حُفظتا لهذا النوع.',
              explanationEn: 'The duration value and unit saved for this type.',
              child: _DetailLine(
                label: L10n.tr(context, 'durationfbd816'),
                value: _duration(type),
              ),
            ),
            _catalogValueTarget(
              id: 'catalog.membershipType.details.calculation',
              route: AppRouteId.membershipTypes,
              explanationAr:
                  'يوضح ما إذا كانت الشهور تقويمية أم أن الوحدة أيام.',
              explanationEn:
                  'Shows whether the duration uses calendar months or days.',
              child: _DetailLine(
                label: L10n.tr(context, 'calculationMethode86eeb'),
                value: type.durationUnit == 'months'
                    ? L10n.tr(context, 'calendarMonthsdcbc28')
                    : L10n.tr(context, 'calendarDaysdd2a1d'),
              ),
            ),
            _catalogValueTarget(
              id: 'catalog.membershipType.details.expiry',
              route: AppRouteId.membershipTypes,
              explanationAr:
                  'قاعدة احتساب تاريخ الانتهاء تشمل اليوم الأخير وفق النظام.',
              explanationEn:
                  'The configured expiration rule includes the final day.',
              child: _DetailLine(
                label: L10n.tr(context, 'expiryDate4ea6e4'),
                value: L10n.tr(context, 'includesTheFinalDay0d1763'),
              ),
            ),
            _catalogDetailTarget(
              id: 'catalog.membershipType.details.status',
              route: AppRouteId.membershipTypes,
              explanationAr: 'الحالة الحالية لنوع العضوية.',
              explanationEn: 'The current membership-type status.',
              child: _DetailLine(
                label: L10n.tr(context, 'statusd63704'),
                value: type.archivedAt != null
                    ? L10n.tr(context, 'archived09783f')
                    : type.isActive
                    ? L10n.tr(context, 'active6cf44b')
                    : L10n.tr(context, 'inactive5db7cc'),
              ),
            ),
          ],
        ),
      ),
      actions: [
        _catalogValueTarget(
          id: 'catalog.membershipType.details.close',
          route: AppRouteId.membershipTypes,
          explanationAr: 'إغلاق نافذة التفاصيل دون تعديل نوع العضوية.',
          explanationEn: 'Close details without editing the membership type.',
          child: TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(L10n.tr(context, 'close5bf826')),
          ),
        ),
      ],
    ),
  );
}

class _PremiumMembershipTypeCard extends StatelessWidget {
  const _PremiumMembershipTypeCard({
    super.key,
    required this.type,
    required this.onView,
    required this.onEdit,
    required this.onToggle,
    required this.onArchive,
    required this.canEdit,
    required this.canToggle,
    required this.canDeleteArchive,
  });

  final MembershipType type;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onArchive;
  final bool canEdit, canToggle, canDeleteArchive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final method = type.durationUnit == 'months'
        ? L10n.tr(context, 'calendarMonthsWithAnInclusiveEnd36d170')
        : L10n.tr(context, 'calendarDaysWithAnInclusiveEnd8b2469');
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      shadowColor: colors.shadow.withValues(alpha: .08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.large),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .8)),
      ),
      child: InkWell(
        onTap: onView,
        hoverColor: colors.primary.withValues(alpha: .035),
        borderRadius: BorderRadius.circular(TopGymRadius.large),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const _CatalogIconBadge(icon: Icons.event_repeat_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _catalogValueTarget(
                          id: 'catalog.membershipType.record.name:${type.id}',
                          route: AppRouteId.membershipTypes,
                          explanationAr: 'الاسم الظاهر لنوع العضوية المحدد.',
                          explanationEn:
                              'The display name of this membership type.',
                          child: Text(
                            type.nameAr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(height: 3),
                        _catalogValueTarget(
                          id: 'catalog.membershipType.record.code:${type.id}',
                          route: AppRouteId.membershipTypes,
                          explanationAr: 'الكود الفريد المسجل لنوع العضوية.',
                          explanationEn:
                              'The unique code stored for this membership type.',
                          child: Text(
                            type.code,
                            textDirection: TextDirection.ltr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _catalogValueTarget(
                    id: 'catalog.membershipType.record.status:${type.id}',
                    route: AppRouteId.membershipTypes,
                    explanationAr:
                        'حالة نوع العضوية؛ تفعيل النوع مطلوب لاستخدامه في اختيار اشتراك جديد.',
                    explanationEn:
                        'Membership-type state; the type must be active to be selected for a new subscription.',
                    child: _StatusPill(
                      active: type.isActive,
                      archived: type.archivedAt != null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(TopGymRadius.medium),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: .68),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        L10n.tr(context, 'definedDuration86870a'),
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                      const SizedBox(height: 3),
                      _catalogValueTarget(
                        id: 'catalog.membershipType.record.duration:${type.id}',
                        route: AppRouteId.membershipTypes,
                        explanationAr:
                            'مدة نوع العضوية ووحدتها كما ستستخدمها قواعد حساب الاشتراك.',
                        explanationEn:
                            'The duration and unit used by subscription date calculation.',
                        child: Text(
                          _duration(type),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Divider(height: 1, color: colors.outlineVariant),
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          Icon(
                            Icons.rule_rounded,
                            size: 17,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 7),
                          Text(
                            L10n.tr(context, 'calculationMethode86eeb'),
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _catalogValueTarget(
                              id: 'catalog.membershipType.record.dateRule:${type.id}',
                              route: AppRouteId.membershipTypes,
                              explanationAr:
                                  'قاعدة احتساب نهاية المدة حسب الأيام أو الأشهر التقويمية، كما تحددها إعدادات النوع.',
                              explanationEn:
                                  'The configured inclusive end-date rule based on days or calendar months.',
                              child: Text(
                                method,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: colors.outlineVariant),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _CatalogIconAction(
                    key: ValueKey('type-view-${type.id}'),
                    guideTargetId: 'catalog.membershipType.view:${type.id}',
                    guideRoute: AppRouteId.membershipTypes,
                    label: L10n.tr(context, 'viewMembershipTypeDetailsd77099'),
                    icon: Icons.visibility_outlined,
                    onPressed: onView,
                  ),
                  if (canEdit) ...[
                    const SizedBox(width: 8),
                    _CatalogIconAction(
                      key: ValueKey('type-edit-${type.id}'),
                      guideTargetId: 'catalog.membershipType.edit:${type.id}',
                      guideRoute: AppRouteId.membershipTypes,
                      label: L10n.tr(context, 'editMembershipTypebce0eb'),
                      icon: Icons.edit_outlined,
                      onPressed: onEdit,
                    ),
                  ],
                  if (canToggle) ...[
                    if (canEdit) const SizedBox(width: 8),
                    _CatalogIconAction(
                      key: ValueKey('type-toggle-${type.id}'),
                      guideTargetId: 'catalog.membershipType.status:${type.id}',
                      guideRoute: AppRouteId.membershipTypes,
                      label: type.isActive
                          ? L10n.tr(context, 'deactivateMembershipType0f84f1')
                          : L10n.tr(context, 'activateMembershipTypef81d55'),
                      icon: type.isActive
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      onPressed: onToggle,
                    ),
                  ],
                  if (canDeleteArchive) ...[
                    if (canEdit || canToggle) const SizedBox(width: 8),
                    _CatalogIconAction(
                      key: ValueKey('type-archive-${type.id}'),
                      guideTargetId:
                          'catalog.membershipType.archive:${type.id}',
                      guideRoute: AppRouteId.membershipTypes,
                      label: L10n.tr(
                        context,
                        'deleteOrArchiveMembershipType46b367',
                      ),
                      icon: Icons.archive_outlined,
                      danger: true,
                      onPressed: onArchive,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogFrame extends StatelessWidget {
  const _CatalogFrame({
    required this.title,
    required this.subtitle,
    required this.actions,
    required this.child,
    this.titleKey,
  });
  final String title;
  final String subtitle;
  final List<Widget> actions;
  final Widget child;
  final Key? titleKey;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 900;
        final horizontalPadding = compact ? 14.0 : 28.0;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            compact ? 14 : 26,
            horizontalPadding,
            compact ? 12 : 22,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WorkspacePageHeading(
                title: title,
                subtitle: subtitle,
                titleKey: titleKey,
                actions: actions,
              ),
              SizedBox(height: compact ? 16 : 22),
              Expanded(child: child),
            ],
          ),
        );
      },
    ),
  );
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
}

class _MissingPricePill extends StatelessWidget {
  const _MissingPricePill();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        border: Border.all(color: color.withValues(alpha: .45)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        L10n.tr(context, 'missingPriceb3650d'),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _CatalogFilterBar extends StatelessWidget {
  const _CatalogFilterBar({
    this.screenRoute,
    this.searchTargetId,
    this.statusTargetId,
    this.durationTargetId,
    this.refreshTargetId,
    required this.searchKey,
    required this.searchLabel,
    required this.onSearchChanged,
    required this.statusKey,
    required this.statusValue,
    required this.statusOptions,
    required this.onStatusChanged,
    required this.refreshTooltip,
    required this.onRefresh,
    this.durationKey,
    this.durationValue,
    this.durationOptions,
    this.onDurationChanged,
  });

  final AppRouteId? screenRoute;
  final String? searchTargetId;
  final String? statusTargetId;
  final String? durationTargetId;
  final String? refreshTargetId;
  final Key searchKey;
  final String searchLabel;
  final ValueChanged<String> onSearchChanged;
  final Key statusKey;
  final String statusValue;
  final List<FilterTabOption<String>> statusOptions;
  final ValueChanged<String> onStatusChanged;
  final Key? durationKey;
  final String? durationValue;
  final List<FilterTabOption<String>>? durationOptions;
  final ValueChanged<String>? onDurationChanged;
  final String refreshTooltip;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final searchWidth = width < 620
          ? width
          : width < 900
          ? 232.0
          : 276.0;
      Widget target(String? id, Widget child) {
        final route = screenRoute;
        if (id == null || route == null) return child;
        final help = _catalogFilterHelp(id);
        return GuideTarget(
          id: id,
          route: route,
          explanationAr: help.ar,
          explanationEn: help.en,
          child: child,
        );
      }

      return Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          target(
            searchTargetId,
            SizedBox(
              key: const ValueKey('catalog-search-slot'),
              width: searchWidth,
              height: 44,
              child: TextField(
                key: searchKey,
                onChanged: onSearchChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: topGymKnownText(context, searchLabel),
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
            ),
          ),
          target(
            statusTargetId,
            _CatalogFilterTabs<String>(
              key: statusKey,
              selectedValue: statusValue,
              onChanged: onStatusChanged,
              options: statusOptions,
            ),
          ),
          if (durationKey != null &&
              durationValue != null &&
              durationOptions != null &&
              onDurationChanged != null)
            target(
              durationTargetId,
              _CatalogFilterTabs<String>(
                key: durationKey,
                selectedValue: durationValue!,
                onChanged: onDurationChanged!,
                options: durationOptions!,
              ),
            ),
          target(
            refreshTargetId,
            SizedBox(
              width: 44,
              height: 44,
              child: IconButton(
                key: ValueKey('$refreshTooltip-button'),
                tooltip: refreshTooltip,
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh_rounded, size: 20),
                style: IconButton.styleFrom(
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.secondaryContainer.withValues(alpha: .48),
                  foregroundColor: Theme.of(context).colorScheme.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                    side: BorderSide(
                      color: Theme.of(
                        context,
                      ).colorScheme.outlineVariant.withValues(alpha: .8),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  ({String ar, String en}) _catalogFilterHelp(String id) => switch (id) {
    'catalog.package.search' => (
      ar: 'ابحث عن الباقة بالاسم أو الكود أو الوصف.',
      en: 'Search packages by name, code, or description.',
    ),
    'catalog.package.filter.status' => (
      ar: 'اعرض كل الباقات أو النشطة أو غير النشطة أو المؤرشفة.',
      en: 'Filter packages by all, active, inactive, or archived status.',
    ),
    'catalog.package.refresh' => (
      ar: 'أعد تحميل بيانات الباقات من خدمة التطبيق الحالية.',
      en: 'Reload package data from the existing application service.',
    ),
    'catalog.membershipType.search' => (
      ar: 'ابحث عن نوع العضوية بالاسم أو الكود أو المدة.',
      en: 'Search membership types by name, code, or duration.',
    ),
    'catalog.membershipType.filter.status' => (
      ar: 'اعرض أنواع العضوية حسب حالتها: الكل أو نشط أو غير نشط أو مؤرشف.',
      en: 'Filter membership types by all, active, inactive, or archived status.',
    ),
    'catalog.membershipType.refresh' => (
      ar: 'أعد تحميل أنواع ومدد العضوية من خدمة التطبيق الحالية.',
      en: 'Reload membership types and durations from the existing service.',
    ),
    'catalog.price.search' => (
      ar: 'ابحث في أسعار الباقات حسب اسم الباقة أو نوع العضوية.',
      en: 'Search package prices by package or membership-type name.',
    ),
    'catalog.price.filter.status' => (
      ar: 'رشّح مصفوفة الأسعار حسب الحالة، بما فيها الأسعار الناقصة.',
      en: 'Filter the price matrix by status, including missing prices.',
    ),
    'catalog.price.filter.duration' => (
      ar: 'اعرض أسعار أنواع العضوية ذات المدة المختارة.',
      en: 'Filter prices by the selected membership duration.',
    ),
    'catalog.price.refresh' => (
      ar: 'أعد تحميل بيانات الباقات وأنواع العضوية والأسعار.',
      en: 'Reload package, membership-type, and price data.',
    ),
    _ => (
      ar: 'تحكم في بيانات دليل الأسعار الحالي.',
      en: 'Control the current catalog view.',
    ),
  };
}

class _CatalogFilterTabs<T> extends StatelessWidget {
  const _CatalogFilterTabs({
    super.key,
    required this.options,
    required this.selectedValue,
    required this.onChanged,
  });

  final List<FilterTabOption<T>> options;
  final T selectedValue;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Wrap(
      key: ValueKey('${options.length}-catalog-filter-options'),
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final option in options)
          ChoiceChip(
            label: Text(topGymKnownText(context, option.label)),
            selected: option.value == selectedValue,
            onSelected: (_) => onChanged(option.value),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            labelStyle: TextStyle(
              fontWeight: FontWeight.w700,
              color: option.value == selectedValue
                  ? colors.onPrimary
                  : colors.onSurfaceVariant,
            ),
            selectedColor: colors.primary,
            backgroundColor: colors.surface,
            side: BorderSide(
              color: option.value == selectedValue
                  ? colors.primary
                  : colors.outlineVariant,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TopGymRadius.medium),
            ),
          ),
      ],
    );
  }
}

class _ResponsiveCatalogGrid extends StatelessWidget {
  const _ResponsiveCatalogGrid({
    super.key,
    required this.itemCount,
    required this.itemExtent,
    required this.itemBuilder,
  });

  final int itemCount;
  final double itemExtent;
  final Widget Function(BuildContext context, int index) itemBuilder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 1220
          ? 3
          : constraints.maxWidth >= 680
          ? 2
          : 1;
      return GridView.builder(
        key: const ValueKey('catalog-card-grid'),
        padding: const EdgeInsetsDirectional.fromSTEB(2, 2, 2, 12),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          mainAxisExtent: itemExtent,
        ),
        itemCount: itemCount,
        itemBuilder: itemBuilder,
      );
    },
  );
}

class _PremiumPackageCard extends StatelessWidget {
  const _PremiumPackageCard({
    super.key,
    required this.package,
    required this.canEdit,
    required this.canToggle,
    required this.canDeleteArchive,
    required this.onView,
    required this.onEdit,
    required this.onToggle,
    required this.onArchive,
  });

  final MembershipPlan package;
  final bool canEdit, canToggle, canDeleteArchive;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onArchive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final description = package.description?.trim().isNotEmpty == true
        ? package.description!.trim()
        : L10n.tr(context, 'noDescriptionHasBeenAddedTo9c9bb1');
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      shadowColor: colors.shadow.withValues(alpha: .08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.large),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .8)),
      ),
      child: InkWell(
        onTap: onView,
        hoverColor: colors.primary.withValues(alpha: .035),
        borderRadius: BorderRadius.circular(TopGymRadius.large),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _CatalogIconBadge(icon: Icons.inventory_2_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _catalogValueTarget(
                          id: 'catalog.package.record.name:${package.id}',
                          route: AppRouteId.packages,
                          explanationAr: 'اسم الباقة الظاهر في بطاقة السجل.',
                          explanationEn:
                              'The display name of this exact package record.',
                          child: Text(
                            package.nameAr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(height: 3),
                        _catalogValueTarget(
                          id: 'catalog.package.record.code:${package.id}',
                          route: AppRouteId.packages,
                          explanationAr: 'الكود الفريد المسجل لهذه الباقة.',
                          explanationEn:
                              'The unique code stored for this package.',
                          child: Text(
                            package.code,
                            textDirection: TextDirection.ltr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _catalogValueTarget(
                    id: 'catalog.package.record.status:${package.id}',
                    route: AppRouteId.packages,
                    explanationAr:
                        'حالة تفعيل أو أرشفة الباقة الحالية؛ الأرشفة تحفظ المراجع التاريخية.',
                    explanationEn:
                        'Current active or archived state; archiving preserves historical references.',
                    child: _StatusPill(
                      active: package.isActive,
                      archived: package.archivedAt != null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              Text(
                L10n.tr(context, 'descriptiona9965b'),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(TopGymRadius.medium),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: .68),
                    ),
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: _catalogValueTarget(
                      id: 'catalog.package.record.description:${package.id}',
                      route: AppRouteId.packages,
                      explanationAr:
                          'الوصف المحفوظ للباقة، أو رسالة توضح عدم إدخال وصف.',
                      explanationEn:
                          'The saved package description, or the empty-description state.',
                      child: Text(
                        description,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: package.description?.trim().isNotEmpty == true
                              ? colors.onSurface
                              : colors.onSurfaceVariant,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: colors.outlineVariant),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _CatalogIconAction(
                    key: ValueKey('package-view-${package.id}'),
                    guideTargetId: 'catalog.package.view:${package.id}',
                    guideRoute: AppRouteId.packages,
                    label: L10n.tr(context, 'viewPackageDetails903b9b'),
                    icon: Icons.visibility_outlined,
                    onPressed: onView,
                  ),
                  if (canEdit) ...[
                    const SizedBox(width: 8),
                    _CatalogIconAction(
                      key: ValueKey('package-edit-${package.id}'),
                      guideTargetId: 'catalog.package.edit:${package.id}',
                      guideRoute: AppRouteId.packages,
                      label: L10n.tr(context, 'editPackage600bab'),
                      icon: Icons.edit_outlined,
                      onPressed: onEdit,
                    ),
                  ],
                  if (canToggle) ...[
                    if (canEdit) const SizedBox(width: 8),
                    _CatalogIconAction(
                      key: ValueKey('package-toggle-${package.id}'),
                      guideTargetId: 'catalog.package.status:${package.id}',
                      guideRoute: AppRouteId.packages,
                      label: package.isActive
                          ? L10n.tr(context, 'deactivatePackagef5477d')
                          : L10n.tr(context, 'activatePackage4e9d11'),
                      icon: package.isActive
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      onPressed: onToggle,
                    ),
                  ],
                  if (canDeleteArchive) ...[
                    if (canEdit || canToggle) const SizedBox(width: 8),
                    _CatalogIconAction(
                      key: ValueKey('package-archive-${package.id}'),
                      guideTargetId: 'catalog.package.archive:${package.id}',
                      guideRoute: AppRouteId.packages,
                      label: L10n.tr(context, 'deleteOrArchivePackage5349cb'),
                      icon: Icons.archive_outlined,
                      danger: true,
                      onPressed: onArchive,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PremiumPriceCard extends StatelessWidget {
  const _PremiumPriceCard({
    super.key,
    required this.targetRecordId,
    required this.planName,
    required this.planCode,
    required this.membershipType,
    required this.duration,
    required this.priceMinor,
    required this.isActive,
    required this.archived,
    required this.onView,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
    required this.onAdd,
    required this.canEdit,
    required this.canToggle,
    required this.canDeleteArchive,
    required this.canAdd,
  });

  final String targetRecordId;
  final String planName;
  final String planCode;
  final String membershipType;
  final String duration;
  final int? priceMinor;
  final bool isActive;
  final bool archived;
  final VoidCallback? onView;
  final VoidCallback? onEdit;
  final VoidCallback? onToggle;
  final VoidCallback? onDelete;
  final VoidCallback? onAdd;
  final bool canEdit, canToggle, canDeleteArchive;
  final bool canAdd;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      shadowColor: colors.shadow.withValues(alpha: .08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.large),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .8)),
      ),
      child: InkWell(
        onTap: onView,
        hoverColor: colors.primary.withValues(alpha: .035),
        borderRadius: BorderRadius.circular(TopGymRadius.large),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _CatalogIconBadge(icon: Icons.sell_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _catalogValueTarget(
                          id: 'catalog.price.record.package:$targetRecordId',
                          route: AppRouteId.prices,
                          explanationAr: 'اسم الباقة المرتبطة بصف السعر هذا.',
                          explanationEn:
                              'The package associated with this price row.',
                          child: Text(
                            planName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(height: 3),
                        _catalogValueTarget(
                          id: 'catalog.price.record.packageCode:$targetRecordId',
                          route: AppRouteId.prices,
                          explanationAr: 'الكود الداخلي للباقة المرتبطة.',
                          explanationEn:
                              'The internal code of the associated package.',
                          child: Text(
                            planCode,
                            textDirection: TextDirection.ltr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (priceMinor == null)
                    _catalogValueTarget(
                      id: 'catalog.price.record.missing:$targetRecordId',
                      route: AppRouteId.prices,
                      explanationAr:
                          'لا يوجد سعر محفوظ لهذا الزوج من الباقة ونوع العضوية؛ يمكن إنشاء سعر إذا كانا نشطين.',
                      explanationEn:
                          'No price is recorded for this package/type pair; a price can be created when both are active.',
                      child: const _MissingPricePill(),
                    )
                  else
                    _catalogValueTarget(
                      id: 'catalog.price.record.status:$targetRecordId',
                      route: AppRouteId.prices,
                      explanationAr:
                          'حالة السعر الحالي للزوج المحدد من الباقة ونوع العضوية.',
                      explanationEn:
                          'The active or archived state of this exact price record.',
                      child: _StatusPill(active: isActive, archived: archived),
                    ),
                ],
              ),
              const SizedBox(height: 13),
              _catalogValueTarget(
                id: 'catalog.price.record.membershipType:$targetRecordId',
                route: AppRouteId.prices,
                explanationAr: 'نوع العضوية المرتبط بصف السعر هذا.',
                explanationEn:
                    'The membership type associated with this price row.',
                child: _PriceDetailRow(
                  label: L10n.tr(context, 'membershipTypeba6625'),
                  value: membershipType,
                  icon: Icons.card_membership_outlined,
                ),
              ),
              const SizedBox(height: 8),
              _catalogValueTarget(
                id: 'catalog.price.record.duration:$targetRecordId',
                route: AppRouteId.prices,
                explanationAr: 'المدة المحفوظة لنوع العضوية المرتبط بالسعر.',
                explanationEn:
                    'The configured duration of the linked membership type.',
                child: _PriceDetailRow(
                  label: L10n.tr(context, 'definedDuration86870a'),
                  value: duration,
                  icon: Icons.schedule_rounded,
                ),
              ),
              const SizedBox(height: 12),
              _catalogValueTarget(
                id: 'catalog.price.record.amount:$targetRecordId',
                route: AppRouteId.prices,
                explanationAr:
                    'القيمة المالية الحالية المحفوظة لهذا السعر بالجنيه المصري، أو توضيح عدم وجود سعر.',
                explanationEn:
                    'The stored current EGP amount for this price, or the missing-price state.',
                child: Container(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 10),
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer.withValues(
                      alpha: dark ? .34 : .64,
                    ),
                    border: Border.all(
                      color: colors.secondary.withValues(alpha: .20),
                    ),
                    borderRadius: BorderRadius.circular(TopGymRadius.medium),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.payments_outlined, color: colors.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              L10n.tr(context, 'currentPrice6bed37'),
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(color: colors.onSurfaceVariant),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              priceMinor == null
                                  ? L10n.tr(context, 'notSpecifiedb2c702')
                                  : _money(priceMinor!),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    color: priceMinor == null
                                        ? colors.error
                                        : colors.primary,
                                    fontWeight: FontWeight.w900,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        TopGymDisplayFormat.currencyLabel(
                          locale: L10n.of(context).isEnglish ? 'en' : 'ar',
                        ),
                        textDirection: TextDirection.ltr,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Divider(height: 1, color: colors.outlineVariant),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (onView != null)
                    _CatalogIconAction(
                      key: ValueKey('price-view-$planCode-$membershipType'),
                      guideTargetId:
                          'catalog.price.view:$planCode:$membershipType',
                      guideRoute: AppRouteId.prices,
                      label: L10n.tr(context, 'viewPriceDetailscfae11'),
                      icon: Icons.visibility_outlined,
                      onPressed: onView,
                    ),
                  if (canEdit && priceMinor != null && !archived) ...[
                    if (onView != null) const SizedBox(width: 8),
                    _CatalogIconAction(
                      key: ValueKey('price-edit-$planCode-$membershipType'),
                      guideTargetId:
                          'catalog.price.edit:$planCode:$membershipType',
                      guideRoute: AppRouteId.prices,
                      label: L10n.tr(context, 'editPrice0d6a30'),
                      icon: Icons.edit_outlined,
                      onPressed: onEdit,
                    ),
                  ],
                  if (canToggle && priceMinor != null && !archived) ...[
                    if (onView != null || canEdit) const SizedBox(width: 8),
                    _CatalogIconAction(
                      key: ValueKey('price-toggle-$planCode-$membershipType'),
                      guideTargetId:
                          'catalog.price.status:$planCode:$membershipType',
                      guideRoute: AppRouteId.prices,
                      label: isActive
                          ? L10n.tr(context, 'deactivatePrice620446')
                          : L10n.tr(context, 'activatePrice2b091f'),
                      icon: isActive
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      onPressed: onToggle,
                    ),
                  ],
                  if (canDeleteArchive && priceMinor != null && !archived) ...[
                    if (onView != null || canEdit || canToggle)
                      const SizedBox(width: 8),
                    _CatalogIconAction(
                      key: ValueKey('price-delete-$planCode-$membershipType'),
                      guideTargetId:
                          'catalog.price.archive:$planCode:$membershipType',
                      guideRoute: AppRouteId.prices,
                      label: L10n.tr(context, 'deleteOrArchivePricecf0ace'),
                      icon: Icons.delete_outline_rounded,
                      danger: true,
                      onPressed: onDelete,
                    ),
                  ],
                  if (canAdd && priceMinor == null && onAdd != null)
                    _CatalogIconAction(
                      key: ValueKey('missing-price-$planCode-$membershipType'),
                      guideTargetId:
                          'catalog.price.add:$planCode:$membershipType',
                      guideRoute: AppRouteId.prices,
                      label: L10n.tr(context, 'addAPriceForThisPackagec0d525'),
                      icon: Icons.add_circle_outline_rounded,
                      onPressed: onAdd,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PriceDetailRow extends StatelessWidget {
  const _PriceDetailRow({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 17, color: colors.onSurfaceVariant),
        const SizedBox(width: 8),
        Text(
          '$label:',
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _CatalogIconBadge extends StatelessWidget {
  const _CatalogIconBadge({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: colors.secondaryContainer.withValues(alpha: .66),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.secondary.withValues(alpha: .18)),
      ),
      child: Icon(icon, color: colors.primary, size: 22),
    );
  }
}

class _CatalogIconAction extends StatelessWidget {
  const _CatalogIconAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.danger = false,
    this.guideTargetId,
    this.guideRoute,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool danger;
  final String? guideTargetId;
  final AppRouteId? guideRoute;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final button = SizedBox(
      width: 44,
      height: 44,
      child: IconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: Icon(icon, size: 21),
        style: IconButton.styleFrom(
          backgroundColor: danger
              ? colors.errorContainer.withValues(alpha: .58)
              : colors.secondaryContainer.withValues(alpha: .58),
          foregroundColor: danger ? colors.error : colors.onSecondaryContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
            side: BorderSide(
              color: danger
                  ? colors.error.withValues(alpha: .18)
                  : colors.outlineVariant.withValues(alpha: .82),
            ),
          ),
        ),
      ),
    );
    final targetId = guideTargetId;
    final route = guideRoute;
    if (targetId == null || route == null) return button;
    final explanation = _catalogActionExplanation(targetId);
    return GuideTarget(
      id: targetId,
      route: route,
      explanationAr: explanation.ar,
      explanationEn: explanation.en,
      child: button,
    );
  }
}

({String ar, String en}) _catalogActionExplanation(String targetId) {
  final kind = targetId.split(':').first;
  return switch (kind) {
    'catalog.package.view' => (
      ar: 'يعرض تفاصيل الباقة المحددة، بما فيها الاسم والكود والوصف والحالة.',
      en: 'Opens the selected package details: name, code, description, and status.',
    ),
    'catalog.package.edit' => (
      ar: 'يفتح تعديل الباقة المحددة. احفظ التغييرات للتحقق منها عبر الخدمة الحالية.',
      en: 'Edits this package. Saving runs the current service validation and update.',
    ),
    'catalog.package.status' => (
      ar: 'يبدّل حالة الباقة بين نشطة وغير نشطة بعد التحقق من الصلاحية.',
      en: 'Toggles this package between active and inactive after permission checks.',
    ),
    'catalog.package.archive' => (
      ar: 'يطلب تأكيد أرشفة الباقة؛ وتحافظ الخدمة على مراجع الاشتراكات السابقة.',
      en: 'Requests package archive confirmation; the service preserves historical subscription references.',
    ),
    'catalog.membershipType.view' => (
      ar: 'يعرض تفاصيل نوع العضوية ومدتها ووحدتها وحالته.',
      en: 'Opens this membership type’s duration, unit, and status details.',
    ),
    'catalog.membershipType.edit' => (
      ar: 'يفتح تعديل نوع العضوية المحدد، مع التحقق من الاسم والكود والمدة.',
      en: 'Edits this membership type and validates its name, code, and duration.',
    ),
    'catalog.membershipType.status' => (
      ar: 'يبدّل حالة نوع العضوية بعد التحقق من صلاحية تغيير الحالة.',
      en: 'Toggles the membership type status after checking the effective permission.',
    ),
    'catalog.membershipType.archive' => (
      ar: 'يطلب تأكيد الأرشفة؛ وتُحفظ مراجع الاشتراكات السابقة وفق قواعد الخدمة.',
      en: 'Requests archive confirmation; historical subscription references follow the existing service rules.',
    ),
    'catalog.price.view' => (
      ar: 'يعرض تفاصيل سعر الباقة ونوع العضوية المحددين.',
      en: 'Opens the price details for this exact package and membership-type pair.',
    ),
    'catalog.price.edit' => (
      ar: 'يفتح تعديل السعر المحدد؛ ويحافظ النظام على السعر التاريخي عند وجود اشتراكات مرتبطة.',
      en: 'Edits this price; the service preserves the historical amount when subscriptions reference it.',
    ),
    'catalog.price.status' => (
      ar: 'يبدّل حالة السعر المحدد وفق صلاحية تغيير الحالة وقواعد تعارض الأسعار.',
      en: 'Toggles this price subject to status permission and existing active-price conflict rules.',
    ),
    'catalog.price.archive' => (
      ar: 'يطلب تأكيد أرشفة السعر، مع الحفاظ على مرجعه إذا استُخدم في اشتراك سابق.',
      en: 'Requests price archive confirmation and preserves its reference when used by a historical subscription.',
    ),
    'catalog.price.add' => (
      ar: 'يفتح إضافة سعر للزوج المحدد من باقة ونوع عضوية نشطين.',
      en: 'Opens price creation for this specific active package/type pair.',
    ),
    _ => (
      ar: 'إجراء في دليل الباقات والأسعار. ستظهر تفاصيله حسب العنصر المحدد.',
      en: 'Catalog action. Its details depend on the selected record.',
    ),
  };
}

Widget _scrollableCatalogToolbar(Widget child) => Builder(
  builder: (context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * .3,
    ),
    child: SingleChildScrollView(child: child),
  ),
);

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.active, this.archived = false});
  final bool active;
  final bool archived;
  @override
  Widget build(BuildContext context) {
    final color = archived
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : active
        ? TopGymSemanticColors.success
        : Theme.of(context).colorScheme.onSurfaceVariant;
    final label = archived
        ? L10n.tr(context, 'archiveeb5c62')
        : active
        ? L10n.tr(context, 'activea41566')
        : L10n.tr(context, 'inactivebafc44');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _CatalogLoading extends StatelessWidget {
  const _CatalogLoading();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(36),
    child: Center(child: CircularProgressIndicator()),
  );
}

class _CatalogEmpty extends StatelessWidget {
  const _CatalogEmpty({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Center(child: Text(message)),
    ),
  );
}

class _CatalogError extends StatelessWidget {
  const _CatalogError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(L10n.tr(context, 'couldNotLoadData9528b6', [message])),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(L10n.tr(context, 'retry2e47b5')),
          ),
        ],
      ),
    ),
  );
}

Future<void> _editPackage(
  BuildContext context,
  MembershipPlan? old,
  String actor,
  WidgetRef ref,
  VoidCallback refresh, {
  String? assistantSavedEvent,
}) async {
  const createWorkflow = 'catalog.package.create';
  const editWorkflow = 'catalog.package.edit';
  final workflowId = old == null ? createWorkflow : editWorkflow;
  final resultFuture =
      showTopGymDialog<({String code, String name, String description})>(
        context: context,
        builder: (_) => _TextCatalogDialog(
          title: old == null
              ? L10n.tr(context, 'addPackage349747')
              : L10n.tr(context, 'editPackage600bab'),
          code: old?.code ?? '',
          name: old?.nameAr ?? '',
          description: old?.description ?? '',
          showDescription: true,
          route: AppRouteId.packages,
          nameTargetId: 'catalog.package.name',
          codeTargetId: 'catalog.package.code',
          descriptionTargetId: 'catalog.package.description',
        ),
      );
  AssistantWorkflowRuntime.session.completeEvent('$workflowId.form.open');
  final result = await resultFuture;
  if (result == null) {
    _cancelCatalogGuide(workflowId);
    return;
  }
  if (!context.mounted) return;
  await _guard(
    context,
    ref,
    () async {
      final repo = ref.read(gymRepositoryProvider);
      if (old == null) {
        await repo.createPackage(
          actor: actor,
          code: result.code,
          nameAr: result.name,
          description: result.description,
        );
      } else {
        await repo.updatePackage(
          actor: actor,
          id: old.id,
          code: result.code,
          nameAr: result.name,
          description: result.description,
        );
      }
    },
    refresh,
    assistantCompletionEvent: assistantSavedEvent ?? '$workflowId.saved',
    assistantFailure: () => _cancelCatalogGuide(workflowId),
  );
}

Future<void> _editType(
  BuildContext context,
  MembershipType? old,
  String actor,
  WidgetRef ref,
  VoidCallback refresh, {
  String? assistantSavedEvent,
}) async {
  const createWorkflow = 'catalog.membershipType.create';
  const editWorkflow = 'catalog.membershipType.edit';
  final workflowId = old == null ? createWorkflow : editWorkflow;
  final resultFuture =
      showTopGymDialog<({String code, String name, String unit, int value})>(
        context: context,
        builder: (_) => _MembershipTypeDialog(
          type: old,
          nameTargetId: 'catalog.membershipType.name',
          codeTargetId: 'catalog.membershipType.code',
          durationTargetId: 'catalog.membershipType.duration',
          unitTargetId: 'catalog.membershipType.unit',
        ),
      );
  AssistantWorkflowRuntime.session.completeEvent('$workflowId.form.open');
  final result = await resultFuture;
  if (result == null) {
    _cancelCatalogGuide(workflowId);
    return;
  }
  if (!context.mounted) return;
  await _guard(
    context,
    ref,
    () async {
      final repo = ref.read(gymRepositoryProvider);
      if (old == null) {
        await repo.createMembershipType(
          actor: actor,
          code: result.code,
          nameAr: result.name,
          durationUnit: result.unit,
          durationValue: result.value,
        );
      } else {
        await repo.updateMembershipType(
          actor: actor,
          id: old.id,
          code: result.code,
          nameAr: result.name,
          durationUnit: result.unit,
          durationValue: result.value,
        );
      }
    },
    refresh,
    assistantCompletionEvent: assistantSavedEvent ?? '$workflowId.saved',
    assistantFailure: () => _cancelCatalogGuide(workflowId),
  );
}

Future<void> _editPrice(
  BuildContext context,
  PackagePriceEntry? old,
  String actor,
  WidgetRef ref,
  VoidCallback refresh, {
  String? assistantSavedEvent,
  String? initialPlanId,
  String? initialTypeId,
}) async {
  final repo = ref.read(gymRepositoryProvider);
  final packages = await repo.listPackages(
    includeInactive: old != null,
    includeArchived: old != null,
  );
  final types = await repo.listMembershipTypes(
    includeInactive: old != null,
    includeArchived: old != null,
  );
  if (!context.mounted) return;
  final resultFuture =
      showTopGymDialog<({String planId, String typeId, int priceMinor})>(
        context: context,
        builder: (_) => _PlanPriceDialog(
          packages: packages,
          types: types,
          old: old,
          initialPlanId: initialPlanId,
          initialTypeId: initialTypeId,
          packageTargetId: 'catalog.price.package',
          typeTargetId: 'catalog.price.type',
          amountTargetId: 'catalog.price.amount',
        ),
      );
  final workflowId = old == null
      ? 'catalog.price.create'
      : 'catalog.price.edit';
  AssistantWorkflowRuntime.session.completeEvent('$workflowId.form.open');
  final result = await resultFuture;
  if (result == null) {
    _cancelCatalogGuide(workflowId);
    return;
  }
  if (!context.mounted) return;
  await _guard(
    context,
    ref,
    () async {
      final repo = ref.read(gymRepositoryProvider);
      if (old == null) {
        await repo.createPrice(
          actor: actor,
          planId: result.planId,
          membershipTypeId: result.typeId,
          priceMinor: result.priceMinor,
        );
      } else {
        await repo.updatePrice(
          actor: actor,
          id: old.price.id,
          priceMinor: result.priceMinor,
        );
      }
    },
    refresh,
    assistantCompletionEvent: assistantSavedEvent ?? '$workflowId.saved',
    assistantFailure: () => _cancelCatalogGuide(workflowId),
  );
}

void _cancelCatalogGuide(String workflowId) {
  if (AssistantWorkflowRuntime.session.workflow?.id == workflowId) {
    AssistantWorkflowRuntime.session.cancel();
  }
}

Future<void> _guard(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function() action,
  VoidCallback refresh, {
  String? assistantCompletionEvent,
  VoidCallback? assistantFailure,
}) async {
  try {
    await action();
    if (assistantCompletionEvent != null) {
      AssistantWorkflowRuntime.session.completeEvent(assistantCompletionEvent);
    }
    refresh();
    if (context.mounted) {
      TopGymNotification.show(
        context,
        L10n.tr(context, 'changesSavedLocally528574'),
        type: TopGymNotificationType.success,
      );
    }
  } catch (error) {
    assistantFailure?.call();
    if (context.mounted) {
      TopGymNotification.show(
        context,
        L10n.tr(context, 'couldNotSaveChange09a3f3', [
          L10n.of(context).error(error),
        ]),
        type: TopGymNotificationType.error,
      );
    }
  }
}

Future<void> _confirmDelete(
  BuildContext context, {
  required AppRouteId route,
  required String targetId,
  required bool confirmRequired,
  required String title,
  required String message,
  required Future<void> Function() onConfirm,
}) async {
  if (!confirmRequired) {
    if (context.mounted) await onConfirm();
    return;
  }
  final agreed = await showTopGymDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: Text(L10n.of(dialogContext).feedback(title)),
      content: Text(L10n.of(dialogContext).feedback(message)),
      actions: [
        _catalogDetailTarget(
          id: '$targetId.cancel',
          route: route,
          explanationAr: 'إلغاء التأكيد وإغلاق النافذة دون تنفيذ الأرشفة.',
          explanationEn:
              'Cancel this confirmation and close without archiving.',
          child: TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(L10n.tr(context, 'cancele776b0')),
          ),
        ),
        _catalogDetailTarget(
          id: '$targetId.confirm',
          route: route,
          explanationAr:
              'تأكيد المتابعة؛ تُنفذ الأرشفة عبر الخدمة الحالية وتبقى خاضعة للصلاحيات.',
          explanationEn:
              'Confirm the operation; the existing service performs the archive under current permissions.',
          child: FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(L10n.tr(context, 'followUpb1f6bc')),
          ),
        ),
      ],
    ),
  );
  if (agreed == true && context.mounted) await onConfirm();
}

class _TextCatalogDialog extends StatefulWidget {
  const _TextCatalogDialog({
    required this.title,
    required this.code,
    required this.name,
    required this.description,
    required this.showDescription,
    required this.route,
    required this.nameTargetId,
    required this.codeTargetId,
    this.descriptionTargetId,
  });
  final String title, code, name, description;
  final bool showDescription;
  final AppRouteId route;
  final String nameTargetId;
  final String codeTargetId;
  final String? descriptionTargetId;
  @override
  State<_TextCatalogDialog> createState() => _TextCatalogDialogState();
}

class _TextCatalogDialogState extends State<_TextCatalogDialog> {
  final _key = GlobalKey<FormState>();
  late final _code = TextEditingController(text: widget.code);
  late final _name = TextEditingController(text: widget.name);
  late final _description = TextEditingController(text: widget.description);
  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _CatalogDialogFrame(
    title: widget.title,
    route: widget.route,
    saveTargetId: 'catalog.package.save',
    onSave: () {
      if (!_key.currentState!.validate()) return;
      Navigator.pop(context, (
        code: _code.text.trim(),
        name: _name.text.trim(),
        description: _description.text.trim(),
      ));
    },
    child: Form(
      key: _key,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _catalogGuideTarget(
            id: widget.nameTargetId,
            route: widget.route,
            explanationEn:
                'Required Arabic display name. The existing form validates that it is not empty.',
            child: TextFormField(
              controller: _name,
              autofocus: true,
              onChanged: (value) =>
                  _catalogFieldChanged('name', value.trim().isNotEmpty),
              decoration: InputDecoration(
                labelText: L10n.tr(context, 'arabicNameeabe3c'),
              ),
              validator: _required,
            ),
          ),
          const SizedBox(height: 14),
          _catalogGuideTarget(
            id: widget.codeTargetId,
            route: widget.route,
            explanationEn:
                'Required unique code: starts with a lowercase English letter, followed by 1–39 lowercase letters, digits or underscores.',
            child: TextFormField(
              controller: _code,
              textDirection: TextDirection.ltr,
              onChanged: (value) => _catalogFieldChanged(
                'code',
                RegExp(r'^[a-z][a-z0-9_]{1,39}$').hasMatch(value.trim()),
              ),
              decoration: InputDecoration(
                labelText: L10n.tr(context, 'uniqueCodead0ff5'),
                helperText: L10n.tr(
                  context,
                  'lowercaseEnglishLettersNumbersAndUnderscoresc60e12',
                ),
              ),
              validator: (v) =>
                  _required(v) ??
                  (!RegExp(r'^[a-z][a-z0-9_]{1,39}$').hasMatch(v!.trim())
                      ? L10n.tr(context, 'useACodeSuchAsGym0efcc6')
                      : null),
            ),
          ),
          if (widget.showDescription) ...[
            const SizedBox(height: 14),
            _catalogGuideTarget(
              id: widget.descriptionTargetId!,
              route: widget.route,
              explanationEn:
                  'Optional package description displayed in the package details.',
              child: TextFormField(
                controller: _description,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: L10n.tr(context, 'descriptionOptional21a1bc'),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _MembershipTypeDialog extends StatefulWidget {
  const _MembershipTypeDialog({
    required this.type,
    required this.nameTargetId,
    required this.codeTargetId,
    required this.durationTargetId,
    required this.unitTargetId,
  });
  final MembershipType? type;
  final String nameTargetId, codeTargetId, durationTargetId, unitTargetId;
  @override
  State<_MembershipTypeDialog> createState() => _MembershipTypeDialogState();
}

class _MembershipTypeDialogState extends State<_MembershipTypeDialog> {
  final _key = GlobalKey<FormState>();
  late final _code = TextEditingController(text: widget.type?.code ?? '');
  late final _name = TextEditingController(text: widget.type?.nameAr ?? '');
  late final _value = TextEditingController(
    text: '${widget.type?.durationValue ?? 1}',
  );
  late String _unit = widget.type?.durationUnit ?? 'months';
  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _CatalogDialogFrame(
    title: widget.type == null
        ? L10n.tr(context, 'addMembershipType93292c')
        : L10n.tr(context, 'editMembershipTypebce0eb'),
    route: AppRouteId.membershipTypes,
    saveTargetId: 'catalog.membershipType.save',
    onSave: () {
      if (!_key.currentState!.validate()) return;
      Navigator.pop(context, (
        code: _code.text.trim(),
        name: _name.text.trim(),
        unit: _unit,
        value: int.parse(_value.text),
      ));
    },
    child: Form(
      key: _key,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _catalogGuideTarget(
            id: widget.nameTargetId,
            route: AppRouteId.membershipTypes,
            explanationEn:
                'Required Arabic display name for this membership duration.',
            child: TextFormField(
              controller: _name,
              onChanged: (value) =>
                  _catalogFieldChanged('name', value.trim().isNotEmpty),
              decoration: InputDecoration(
                labelText: L10n.tr(context, 'arabicNameeabe3c'),
              ),
              validator: _required,
            ),
          ),
          const SizedBox(height: 12),
          _catalogGuideTarget(
            id: widget.codeTargetId,
            route: AppRouteId.membershipTypes,
            explanationEn:
                'Required unique code using the existing lowercase-code format.',
            child: TextFormField(
              controller: _code,
              textDirection: TextDirection.ltr,
              onChanged: (value) => _catalogFieldChanged(
                'code',
                RegExp(r'^[a-z][a-z0-9_]{1,39}$').hasMatch(value.trim()),
              ),
              decoration: InputDecoration(
                labelText: L10n.tr(context, 'uniqueCodead0ff5'),
              ),
              validator: (v) =>
                  _required(v) ??
                  (!RegExp(r'^[a-z][a-z0-9_]{1,39}$').hasMatch(v!.trim())
                      ? L10n.tr(context, 'invalidCodef5b5cc')
                      : null),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _catalogGuideTarget(
                  id: widget.durationTargetId,
                  route: AppRouteId.membershipTypes,
                  explanationEn:
                      'Duration must be a whole number from 1 through 120.',
                  child: TextFormField(
                    controller: _value,
                    keyboardType: TextInputType.number,
                    onChanged: (value) {
                      final number = int.tryParse(value);
                      _catalogFieldChanged(
                        'duration',
                        number != null && number >= 1 && number <= 120,
                      );
                    },
                    decoration: InputDecoration(
                      labelText: L10n.tr(context, 'value7a5d97'),
                    ),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return n == null || n <= 0 || n > 120
                          ? L10n.tr(context, 'enterAValueFromTo80a752')
                          : null;
                    },
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _catalogGuideTarget(
                  id: widget.unitTargetId,
                  route: AppRouteId.membershipTypes,
                  explanationEn:
                      'Choose calendar months or days as the duration unit.',
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _unit,
                    decoration: InputDecoration(
                      labelText: L10n.tr(context, 'unit53d4c7'),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'months',
                        child: Text(L10n.tr(context, 'calendarMonthsdcbc28')),
                      ),
                      DropdownMenuItem(
                        value: 'days',
                        child: Text(L10n.tr(context, 'days194c9f')),
                      ),
                    ],
                    onChanged: (v) => setState(() => _unit = v ?? 'months'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _PlanPriceDialog extends StatefulWidget {
  const _PlanPriceDialog({
    required this.packages,
    required this.types,
    required this.old,
    this.initialPlanId,
    this.initialTypeId,
    required this.packageTargetId,
    required this.typeTargetId,
    required this.amountTargetId,
  });
  final List<MembershipPlan> packages;
  final List<MembershipType> types;
  final PackagePriceEntry? old;
  final String? initialPlanId;
  final String? initialTypeId;
  final String packageTargetId, typeTargetId, amountTargetId;
  @override
  State<_PlanPriceDialog> createState() => _PlanPriceDialogState();
}

class _PlanPriceDialogState extends State<_PlanPriceDialog> {
  final _key = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: widget.old == null ? '' : _amountText(widget.old!.price.priceMinor),
  );
  late String? _planId =
      widget.old?.plan.id ??
      widget.initialPlanId ??
      (widget.packages.isEmpty ? null : widget.packages.first.id);
  late String? _typeId =
      widget.old?.type.id ??
      widget.initialTypeId ??
      (widget.types.isEmpty ? null : widget.types.first.id);
  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _CatalogDialogFrame(
    title: widget.old == null
        ? L10n.tr(context, 'addPrice9cc229')
        : L10n.tr(context, 'editPrice0d6a30'),
    route: AppRouteId.prices,
    saveTargetId: 'catalog.price.save',
    onSave: () {
      if (!_key.currentState!.validate()) return;
      Navigator.pop(context, (
        planId: _planId!,
        typeId: _typeId!,
        priceMinor: _parseMoney(_amount.text)!,
      ));
    },
    child: Form(
      key: _key,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _catalogGuideTarget(
            id: widget.packageTargetId,
            route: AppRouteId.prices,
            explanationEn:
                'Choose an active package. Existing prices keep their package link while editing.',
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _planId,
              decoration: InputDecoration(
                labelText: L10n.tr(context, 'package1052fa'),
              ),
              items: [
                for (final p in widget.packages.where(
                  (p) => p.isActive || p.id == widget.old?.plan.id,
                ))
                  DropdownMenuItem(value: p.id, child: Text(p.nameAr)),
              ],
              onChanged: widget.old == null
                  ? (v) {
                      setState(() => _planId = v);
                      _catalogFieldChanged('package', v != null);
                    }
                  : null,
              validator: (v) => v == null
                  ? L10n.tr(context, 'selectAnActivePackage0e994d')
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          _catalogGuideTarget(
            id: widget.typeTargetId,
            route: AppRouteId.prices,
            explanationEn:
                'Choose an active membership type. The pair identifies which subscription duration this price applies to.',
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _typeId,
              decoration: InputDecoration(
                labelText: L10n.tr(context, 'membershipType8a3489'),
              ),
              items: [
                for (final t in widget.types.where(
                  (t) => t.isActive || t.id == widget.old?.type.id,
                ))
                  DropdownMenuItem(
                    value: t.id,
                    child: Text('${t.nameAr} - ${_duration(t)}'),
                  ),
              ],
              onChanged: widget.old == null
                  ? (v) {
                      setState(() => _typeId = v);
                      _catalogFieldChanged('type', v != null);
                    }
                  : null,
              validator: (v) => v == null
                  ? L10n.tr(context, 'selectAnActiveDuration9104f7')
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          _catalogGuideTarget(
            id: widget.amountTargetId,
            route: AppRouteId.prices,
            explanationEn:
                'Enter a non-negative amount. The existing repository applies its range and currency rules.',
            child: TextFormField(
              key: const ValueKey('catalog-price-amount-field'),
              controller: _amount,
              inputFormatters: const [CurrencyInputFormatter()],
              autofocus: widget.old != null,
              textDirection: TextDirection.ltr,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (value) {
                final amount = _parseMoney(value);
                _catalogFieldChanged(
                  'amount',
                  amount != null && amount >= 0 && amount <= 100000000,
                );
              },
              decoration: InputDecoration(
                labelText: L10n.tr(context, 'priceInEgp61bba0'),
                prefixText:
                    '${TopGymDisplayFormat.currencyLabel(locale: L10n.of(context).isEnglish ? 'en' : 'ar')} ',
              ),
              validator: (v) =>
                  _parseMoney(v ?? '') == null ||
                      _parseMoney(v ?? '')! > 100000000
                  ? L10n.tr(context, 'enterAValidNonNegativePrice757c57')
                  : null,
            ),
          ),
          if (widget.old != null)
            Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(L10n.tr(context, 'ifThisPriceIsUsedBya1c1bb')),
            ),
        ],
      ),
    ),
  );
}

class _CatalogDialogFrame extends StatelessWidget {
  const _CatalogDialogFrame({
    required this.title,
    required this.child,
    required this.onSave,
    this.route,
    this.saveTargetId,
  });
  final String title;
  final Widget child;
  final VoidCallback onSave;
  final AppRouteId? route;
  final String? saveTargetId;
  @override
  Widget build(BuildContext context) => Dialog(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(TopGymRadius.modal),
    ),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 540),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _catalogDetailTarget(
                      id: '${_catalogFormPrefix(route)}.close',
                      route: route ?? AppRouteId.packages,
                      explanationAr: 'إغلاق النموذج دون حفظ التغييرات الحالية.',
                      explanationEn:
                          'Close the form without saving the current changes.',
                      child: IconButton(
                        tooltip: L10n.tr(context, 'close5bf826'),
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Flexible(child: SingleChildScrollView(child: child)),
                const SizedBox(height: 24),
                Row(
                  children: [
                    _catalogDetailTarget(
                      id: '${_catalogFormPrefix(route)}.cancel',
                      route: route ?? AppRouteId.packages,
                      explanationAr: 'إلغاء النموذج وإغلاقه دون حفظ.',
                      explanationEn:
                          'Cancel and close the form without saving.',
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(L10n.tr(context, 'cancele776b0')),
                      ),
                    ),
                    const Spacer(),
                    if (route == null || saveTargetId == null)
                      FilledButton.icon(
                        onPressed: onSave,
                        icon: const Icon(Icons.save_outlined),
                        label: Text(L10n.tr(context, 'save56ee6e')),
                      )
                    else
                      GuideTarget(
                        id: saveTargetId!,
                        route: route!,
                        explanationAr:
                            'يتحقق النموذج من الحقول المطلوبة قبل حفظ التغييرات عبر الخدمة الحالية.',
                        explanationEn:
                            'The form validates required fields before saving through the existing service.',
                        child: FilledButton.icon(
                          key: const ValueKey('catalog-dialog-save'),
                          onPressed: onSave,
                          icon: const Icon(Icons.save_outlined),
                          label: Text(L10n.tr(context, 'save56ee6e')),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (route != null)
            GuidedCoachmarkOverlay(
              session: AssistantWorkflowRuntime.session,
              currentRoute: route!,
              onNavigate: (_) {},
            ),
        ],
      ),
    ),
  );
}

String _catalogFormPrefix(AppRouteId? route) => switch (route) {
  AppRouteId.membershipTypes => 'catalog.membershipType.form',
  AppRouteId.prices => 'catalog.price.form',
  _ => 'catalog.package.form',
};

Widget _catalogGuideTarget({
  required String id,
  required AppRouteId route,
  required String explanationEn,
  required Widget child,
}) => GuideTarget(
  id: id,
  route: route,
  explanationAr: _catalogFieldExplanationAr(id),
  explanationEn: explanationEn,
  child: child,
);

Widget _catalogDetailTarget({
  required String id,
  required AppRouteId route,
  required String explanationAr,
  required String explanationEn,
  required Widget child,
}) => GuideTarget(
  id: id,
  route: route,
  explanationAr: explanationAr,
  explanationEn: explanationEn,
  child: child,
);

Widget _catalogValueTarget({
  required String id,
  required AppRouteId route,
  required String explanationAr,
  required String explanationEn,
  required Widget child,
}) => GuideTarget(
  id: id,
  route: route,
  explanationAr: explanationAr,
  explanationEn: explanationEn,
  child: child,
);

String _catalogFieldExplanationAr(String id) => switch (id) {
  'catalog.package.name' =>
    'اكتب الاسم العربي الذي سيظهر للمستخدمين عند اختيار الباقة.',
  'catalog.package.code' =>
    'أدخل كودًا فريدًا يبدأ بحرف إنجليزي صغير، ثم حروفًا صغيرة أو أرقامًا أو شرطة سفلية.',
  'catalog.package.description' => 'الوصف اختياري ويظهر ضمن تفاصيل الباقة.',
  'catalog.membershipType.name' => 'أدخل الاسم العربي لنوع العضوية أو مدتها.',
  'catalog.membershipType.code' =>
    'أدخل كودًا فريدًا بالنمط المعروض؛ يبدأ بحرف إنجليزي صغير ويتبعه حروف أو أرقام أو شرطة سفلية.',
  'catalog.membershipType.duration' => 'أدخل عددًا صحيحًا من 1 إلى 120 للمدة.',
  'catalog.membershipType.unit' =>
    'اختر ما إذا كانت المدة محسوبة بالأيام أم بالأشهر التقويمية.',
  'catalog.price.package' => 'اختر باقة نشطة لربط السعر بها.',
  'catalog.price.type' =>
    'اختر نوع عضوية نشطًا؛ ويحدد الزوج الباقة ونوع العضوية السعر المقصود.',
  'catalog.price.amount' =>
    'أدخل سعرًا غير سالب بالجنيه المصري. يتحقق النظام من النطاق قبل الحفظ.',
  _ => 'راجع وصف الحقل والتحقق الظاهر في النموذج قبل المتابعة.',
};

void _catalogFieldChanged(String field, bool valid) {
  if (!valid) return;
  final workflow = AssistantWorkflowRuntime.session.workflow;
  if (workflow == null) return;
  AssistantWorkflowRuntime.session.completeEvent(
    GuidedWorkflowRegistry.fieldEvent(workflow.id, field),
  );
}

String? _required(String? value) => value == null || value.trim().isEmpty
    ? L10n.t('thisFieldIsRequired4ec41f')
    : null;
bool _matches(String query, String text) =>
    query.trim().isEmpty ||
    text.toLowerCase().contains(query.trim().toLowerCase());
String _duration(MembershipType type) => type.durationUnit == 'months'
    ? '${type.durationValue} ${type.durationValue == 1 ? L10n.t('calendarMonth8cf648') : L10n.t('calendarMonthsdcbc28')}'
    : L10n.t('days931d38', [type.durationValue]);
String _money(int minor) => TopGymDisplayFormat.moneyMinor(minor);
String _date(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
String _amountText(int minor) => TopGymDisplayFormat.editableMoneyMinor(minor);
int? _parseMoney(String value) => TopGymDisplayFormat.parseMoneyMinor(value);
