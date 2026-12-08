import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/owner_access.dart';
import '../domain/business_clock.dart';
import '../domain/app_brand.dart';
import 'providers.dart';
import 'theme/top_gym_theme.dart';
import '../design_system/formatters/top_gym_display_format.dart';
import 'widgets/top_gym_table_header.dart';

final _ownerBusinessClock = BusinessClock();

enum _OwnerView { overview, members, attendance }

class OwnerPortal extends ConsumerStatefulWidget {
  const OwnerPortal({super.key, this.auth, this.repository});

  @visibleForTesting
  final OwnerPortalAuth? auth;
  @visibleForTesting
  final OwnerPortalReadRepository? repository;

  @override
  ConsumerState<OwnerPortal> createState() => _OwnerPortalState();
}

class _OwnerPortalState extends ConsumerState<OwnerPortal> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _search = TextEditingController();
  bool _busy = false;
  bool _obscurePassword = true;
  String? _error;
  String? _organizationId;
  Future<List<Map<String, dynamic>>>? _organizations;
  Future<_OwnerWorkspace>? _workspace;
  StreamSubscription<void>? _authSubscription;
  _OwnerView _view = _OwnerView.overview;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = widget.auth ?? ref.read(supabaseOwnerAuthProvider);
      _authSubscription = auth?.signedOut.listen((_) {
        if (!mounted || auth.isAuthenticated) return;
        setState(() {
          _organizations = null;
          _organizationId = null;
          _workspace = null;
          _view = _OwnerView.overview;
        });
      });
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _email.dispose();
    _password.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth ?? ref.watch(supabaseOwnerAuthProvider);
    final repository =
        widget.repository ?? ref.watch(supabaseOwnerReadRepositoryProvider);
    if (auth == null || repository == null) {
      return _PortalMessage(
        icon: Icons.cloud_off_outlined,
        title: L10n.tr(context, 'ownerPortalIsNotConfigured00c4d6'),
        message: L10n.tr(context, 'thisBuildRequiresASupabaseUrle10780'),
      );
    }
    if (!auth.isAuthenticated) return _login(context, auth, repository);
    _organizations ??= repository.organizations();
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _organizations,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _PortalMessage(
            icon: Icons.cloud_off_outlined,
            title: L10n.tr(context, 'couldNotLoadOwnerDatac2de17'),
            message: L10n.tr(
              context,
              'checkYourConnectionAndOwnerPermissions28fa5c',
              [L10n.of(context).error(snapshot.error)],
            ),
            action: FilledButton.tonalIcon(
              onPressed: () => setState(() {
                _organizations = repository.organizations();
                _workspace = null;
              }),
              icon: const Icon(Icons.refresh),
              label: Text(L10n.tr(context, 'retry2e47b5')),
            ),
          );
        }
        if (!snapshot.hasData) {
          return _PortalMessage(
            icon: Icons.sync,
            title: L10n.tr(context, 'checkingOwnerPermissionsea9b56'),
            message: L10n.tr(
              context,
              'loadingOrganizationsAuthorizedByTheServer9b6a49',
            ),
            busy: true,
          );
        }
        final organizations = snapshot.data!;
        if (organizations.isEmpty) {
          return _PortalMessage(
            icon: Icons.domain_disabled_outlined,
            title: L10n.tr(context, 'noOrganizationIsLinkedToThise74bb0'),
            message: L10n.tr(
              context,
              'aSupabaseAdministratorMustLinkThisc07287',
            ),
            action: OutlinedButton.icon(
              onPressed: () async {
                await auth.signOut();
                if (mounted) {
                  setState(() {
                    _organizations = null;
                    _organizationId = null;
                    _workspace = null;
                  });
                }
              },
              icon: const Icon(Icons.logout),
              label: Text(L10n.tr(context, 'signOut8710d6')),
            ),
          );
        }
        if (!organizations.any((row) => row['id'] == _organizationId)) {
          _organizationId = organizations.first['id'] as String;
          _workspace = repository.loadWorkspace(_organizationId!);
        }
        return _workspaceShell(context, auth, repository, organizations);
      },
    );
  }

  Widget _login(
    BuildContext context,
    OwnerPortalAuth auth,
    OwnerPortalReadRepository repository,
  ) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Form(
                onChanged: () {
                  if (_error != null) setState(() => _error = null);
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _BrandMark(),
                    const SizedBox(height: 20),
                    Text(
                      L10n.tr(context, 'ownerPortal195220', [AppBrand.name]),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      L10n.tr(context, 'readOnlyAccessDataAccessIs7e7c8a'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        height: 1.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.username],
                      decoration: InputDecoration(
                        labelText: L10n.tr(context, 'email0915ef'),
                        prefixIcon: Icon(Icons.alternate_email),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscurePassword,
                      autofillHints: const [AutofillHints.password],
                      onFieldSubmitted: (_) => _signIn(auth, repository),
                      decoration: InputDecoration(
                        labelText: L10n.tr(context, 'password7ba22c'),
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? L10n.tr(context, 'showPassword6e7844')
                              : L10n.tr(context, 'hidePassword7fbdeb'),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      _ErrorBanner(_error!),
                    ],
                    const SizedBox(height: 22),
                    FilledButton.icon(
                      onPressed: _busy ? null : () => _signIn(auth, repository),
                      icon: _busy
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.login),
                      label: Text(
                        _busy
                            ? L10n.tr(context, 'signingIna48a7f')
                            : L10n.tr(context, 'signIn8c6117'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      L10n.tr(
                        context,
                        'selfRegistrationIsUnavailableAnAdministrator51c011',
                      ),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> _signIn(
    OwnerPortalAuth auth,
    OwnerPortalReadRepository repository,
  ) async {
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = L10n.t('enterYourEmailAddressAndPasswordfacbf9'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await auth.signIn(email: _email.text, password: _password.text);
      if (!mounted) return;
      setState(() {
        _organizations = repository.organizations();
        _workspace = null;
        _organizationId = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = L10n.t('signInFailedCheckYourCredentialsc15b39'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _workspaceShell(
    BuildContext context,
    OwnerPortalAuth auth,
    OwnerPortalReadRepository repository,
    List<Map<String, dynamic>> organizations,
  ) {
    final selected = organizations.firstWhere(
      (row) => row['id'] == _organizationId,
    );
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 820;
    final view = _workspace == null
        ? _PortalMessage(
            icon: Icons.sync,
            title: L10n.tr(context, 'loadingOwnerDashboarde058d1'),
            message: L10n.tr(context, 'loadingTheLatestDataAvailableTo668024'),
            busy: true,
          )
        : FutureBuilder<_OwnerWorkspace>(
            future: _workspace,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _PortalMessage(
                  icon: Icons.cloud_off_outlined,
                  title: L10n.tr(context, 'couldNotLoadOwnerDashboard95dfad'),
                  message: L10n.tr(context, 'readAccessWasDeniedOrThe7f725f'),
                  action: FilledButton.tonalIcon(
                    onPressed: () => setState(() {
                      _workspace = repository.loadWorkspace(_organizationId!);
                    }),
                    icon: const Icon(Icons.refresh),
                    label: Text(L10n.tr(context, 'retry2e47b5')),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return _PortalMessage(
                  icon: Icons.sync,
                  title: L10n.tr(context, 'loadingOwnerDashboarde058d1'),
                  message: L10n.tr(
                    context,
                    'loadingTheLatestDataAvailableTo668024',
                  ),
                  busy: true,
                );
              }
              return _OwnerContent(
                workspace: snapshot.data!,
                view: _view,
                search: _search.text,
                searchController: _search,
                onSearchChanged: (value) =>
                    setState(() => _search.text = value),
              );
            },
          );

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 22,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _BrandMark(compact: true),
            const SizedBox(width: 12),
            Text(L10n.tr(context, 'ownerPortala9c1e5')),
          ],
        ),
        actions: [
          if (organizations.length > 1)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: DropdownButtonFormField<String>(
                  initialValue: _organizationId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: L10n.tr(context, 'organization7fe370'),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  items: organizations
                      .map(
                        (row) => DropdownMenuItem<String>(
                          value: row['id'] as String,
                          child: Text(row['name'] as String),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _organizationId = value;
                      _workspace = repository.loadWorkspace(value);
                      _search.clear();
                    });
                  },
                ),
              ),
            )
          else
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  selected['name'] as String,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ),
          IconButton(
            tooltip: L10n.tr(context, 'refreshData0c93c7'),
            onPressed: () => setState(() {
              _workspace = repository.loadWorkspace(_organizationId!);
            }),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: Theme.of(context).brightness == Brightness.dark
                ? L10n.tr(context, 'lightModeb29185')
                : L10n.tr(context, 'darkModeb5dbf3'),
            onPressed: () => ref
                .read(themeModeProvider.notifier)
                .toggle(effectiveBrightness: Theme.of(context).brightness),
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
          ),
          IconButton(
            tooltip: L10n.tr(context, 'signOut8710d6'),
            onPressed: () async {
              await auth.signOut();
              if (mounted) {
                setState(() {
                  _organizations = null;
                  _organizationId = null;
                  _workspace = null;
                  _view = _OwnerView.overview;
                });
              }
            },
            icon: const Icon(Icons.logout),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: compact
          ? view
          : Row(
              textDirection: TextDirection.ltr,
              children: [
                Expanded(child: view),
                NavigationRail(
                  selectedIndex: _view.index,
                  onDestinationSelected: (index) => setState(() {
                    _view = _OwnerView.values[index];
                    _search.clear();
                  }),
                  labelType: NavigationRailLabelType.all,
                  minWidth: 78,
                  groupAlignment: 0,
                  destinations: [
                    NavigationRailDestination(
                      icon: Icon(Icons.space_dashboard_outlined),
                      selectedIcon: Icon(Icons.space_dashboard),
                      label: Text(L10n.tr(context, 'homeb986d8')),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.groups_outlined),
                      selectedIcon: Icon(Icons.groups),
                      label: Text(L10n.tr(context, 'members8beec9')),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.fact_check_outlined),
                      selectedIcon: Icon(Icons.fact_check),
                      label: Text(L10n.tr(context, 'attendancecf0121')),
                    ),
                  ],
                ),
              ],
            ),
      bottomNavigationBar: compact
          ? NavigationBar(
              selectedIndex: _view.index,
              onDestinationSelected: (index) => setState(() {
                _view = _OwnerView.values[index];
                _search.clear();
              }),
              destinations: [
                NavigationDestination(
                  icon: Icon(Icons.space_dashboard_outlined),
                  label: L10n.tr(context, 'homeb986d8'),
                ),
                NavigationDestination(
                  icon: Icon(Icons.groups_outlined),
                  label: L10n.tr(context, 'members8beec9'),
                ),
                NavigationDestination(
                  icon: Icon(Icons.fact_check_outlined),
                  label: L10n.tr(context, 'attendancecf0121'),
                ),
              ],
            )
          : null,
    );
  }
}

class _OwnerWorkspace {
  const _OwnerWorkspace({
    required this.members,
    required this.subscriptions,
    required this.visits,
    required this.lastSync,
  });

  final List<Map<String, dynamic>> members;
  final List<Map<String, dynamic>> subscriptions;
  final List<Map<String, dynamic>> visits;
  final DateTime? lastSync;

  static Future<_OwnerWorkspace> load(
    OwnerPortalReadRepository repository,
    String organizationId,
  ) async {
    final results = await Future.wait<Object?>([
      repository.entities(
        organizationId: organizationId,
        entityType: 'member',
        limit: 500,
      ),
      repository.entities(
        organizationId: organizationId,
        entityType: 'subscription',
        limit: 500,
      ),
      repository.entities(
        organizationId: organizationId,
        entityType: 'attendance_visit',
        limit: 500,
      ),
      repository.lastSuccessfulSync(organizationId),
    ]);
    return _OwnerWorkspace(
      members: results[0]! as List<Map<String, dynamic>>,
      subscriptions: results[1]! as List<Map<String, dynamic>>,
      visits: results[2]! as List<Map<String, dynamic>>,
      lastSync: results[3] as DateTime?,
    );
  }
}

extension on OwnerPortalReadRepository {
  Future<_OwnerWorkspace> loadWorkspace(String organizationId) =>
      _OwnerWorkspace.load(this, organizationId);
}

class _OwnerContent extends StatelessWidget {
  const _OwnerContent({
    required this.workspace,
    required this.view,
    required this.search,
    required this.searchController,
    required this.onSearchChanged,
  });

  final _OwnerWorkspace workspace;
  final _OwnerView view;
  final String search;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;

  Map<String, dynamic> _state(Map<String, dynamic> row) => <String, dynamic>{
    ...Map<String, dynamic>.from(row['state'] as Map? ?? const {}),
    '_entity_id': row['entity_id'],
  };

  @override
  Widget build(BuildContext context) {
    final today = _ownerBusinessClock.cairoDate(DateTime.now().toUtc());
    final todayKey = _dateKey(today);
    final members = workspace.members.map(_state).toList();
    final memberIds = {
      for (final row in workspace.members)
        row['entity_id'] as String: _state(row),
    };
    final visits = workspace.visits.map(_state).toList();
    final todayVisits = visits
        .where((row) => row['business_date'] == todayKey)
        .toList();
    final inside = todayVisits
        .where((row) => row['check_out_at'] == null)
        .length;
    final subscriptions = workspace.subscriptions.map(_state).toList();
    final activeCount = subscriptions.where((row) {
      final end = DateTime.tryParse('${row['end_date_inclusive'] ?? ''}');
      return row['status'] != 'cancelled' &&
          row['status'] != 'queued' &&
          end != null &&
          !DateTime(end.year, end.month, end.day).isBefore(today);
    }).length;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(26, 24, 26, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              switch (view) {
                _OwnerView.overview => L10n.tr(context, 'overview90a91c'),
                _OwnerView.members => L10n.tr(context, 'members8beec9'),
                _OwnerView.attendance => L10n.tr(
                  context,
                  'attendanceHistory8cd9c6',
                ),
              },
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 5),
            Text(
              L10n.tr(context, 'readOnlyDataLastSuccessfulSync58501d', [
                _formatTime(workspace.lastSync),
              ]),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (view != _OwnerView.overview) ...[
              const SizedBox(height: 18),
              TextField(
                controller: searchController,
                onChanged: onSearchChanged,
                decoration: InputDecoration(
                  labelText: view == _OwnerView.members
                      ? L10n.tr(context, 'searchByNamePhoneOrMember979c52')
                      : L10n.tr(
                          context,
                          'searchAttendanceByMemberCodeOrfb9488',
                        ),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: search.isEmpty
                      ? null
                      : IconButton(
                          tooltip: L10n.tr(context, 'clearSearch2d8ed6'),
                          onPressed: () {
                            searchController.clear();
                            onSearchChanged('');
                          },
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Expanded(
              child: switch (view) {
                _OwnerView.overview => _overview(
                  context,
                  members.length,
                  activeCount,
                  todayVisits.length,
                  inside,
                  workspace.lastSync,
                ),
                _OwnerView.members => _members(context, members, subscriptions),
                _OwnerView.attendance => _attendance(
                  context,
                  todayVisits,
                  memberIds,
                  todayKey,
                ),
              },
            ),
            const SizedBox(height: 10),
            Text(
              L10n.tr(context, 'cloudDataFlowsFromTheManagemente2e185'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _overview(
    BuildContext context,
    int memberCount,
    int activeCount,
    int visitCount,
    int insideCount,
    DateTime? lastSync,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth > 950
          ? 4
          : constraints.maxWidth > 580
          ? 2
          : 1;
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GridView.count(
              crossAxisCount: columns,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              childAspectRatio: columns == 1 ? 3.4 : 1.55,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _MetricCard(
                  icon: Icons.groups_2_outlined,
                  label: L10n.tr(context, 'totalSyncedMembersca6cbf'),
                  value: TopGymDisplayFormat.number(memberCount),
                ),
                _MetricCard(
                  icon: Icons.card_membership_outlined,
                  label: L10n.tr(context, 'activeMembershipsae156e'),
                  value: TopGymDisplayFormat.number(activeCount),
                ),
                _MetricCard(
                  icon: Icons.fact_check_outlined,
                  label: L10n.tr(context, 'todaySVisits91d82b'),
                  value: TopGymDisplayFormat.number(visitCount),
                ),
                _MetricCard(
                  icon: Icons.directions_walk_outlined,
                  label: L10n.tr(context, 'currentlyInside2ca27b'),
                  value: TopGymDisplayFormat.number(insideCount),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    const Icon(Icons.verified_user_outlined),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        lastSync == null
                            ? L10n.tr(
                                context,
                                'noSuccessfulSyncHasReachedThis03e2aa',
                              )
                            : L10n.tr(context, 'lastServerConfirmation3180bf', [
                                _formatTime(lastSync),
                              ]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (memberCount >= 500 || visitCount >= 500) ...[
              const SizedBox(height: 12),
              _ErrorBanner(
                L10n.tr(context, 'theLatestRecordsOfEachTyped20a77'),
              ),
            ],
          ],
        ),
      );
    },
  );

  Widget _members(
    BuildContext context,
    List<Map<String, dynamic>> rows,
    List<Map<String, dynamic>> subscriptions,
  ) {
    final query = search.trim().toLowerCase();
    final filtered = rows.where((row) {
      final text =
          '${row['name'] ?? ''} ${row['member_code'] ?? ''} '
                  '${row['phone'] ?? ''}'
              .toLowerCase();
      return query.isEmpty || text.contains(query);
    }).toList();
    final sortedSubscriptions = [...subscriptions]
      ..sort(
        (a, b) => '${b['end_date_inclusive'] ?? ''}'.compareTo(
          '${a['end_date_inclusive'] ?? ''}',
        ),
      );
    if (filtered.isEmpty) {
      return _EmptyState(
        icon: Icons.person_search_outlined,
        title: L10n.tr(context, 'noResults02c3f5'),
        message: L10n.tr(context, 'noMatchingMemberIsAvailableWithin317266'),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 720) {
          return ListView.separated(
            itemCount: filtered.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final member = filtered[index];
              final code = '${member['member_code'] ?? ''}';
              final sub = sortedSubscriptions.firstWhereOrNull(
                (row) => row['member_id'] == _idFor(member, rows),
              );
              return _ProjectionMemberCard(
                member: member,
                subscription: sub,
                memberCode: code,
              );
            },
          );
        }
        return Card(
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: DataTable(
                columns: [
                  topGymTableColumn(L10n.tr(context, 'membershipCodee04b7d')),
                  topGymTableColumn(L10n.tr(context, 'memberNamecd9e58')),
                  topGymTableColumn(L10n.tr(context, 'phone760c65')),
                  topGymTableColumn(L10n.tr(context, 'packagebcbc89')),
                  topGymTableColumn(L10n.tr(context, 'expiryDate4ea6e4')),
                  topGymTableColumn(L10n.tr(context, 'statusd63704')),
                ],
                rows: filtered.map((member) {
                  final id = _idFor(member, rows);
                  final sub = sortedSubscriptions.firstWhereOrNull(
                    (row) => row['member_id'] == id,
                  );
                  final end = '${sub?['end_date_inclusive'] ?? '—'}';
                  return DataRow(
                    cells: [
                      DataCell(
                        Center(
                          child: Text(
                            '${member['member_code'] ?? '-'}',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      DataCell(
                        Center(
                          child: Text(
                            '${member['name'] ?? '-'}',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      DataCell(
                        Center(
                          child: Text(
                            '${member['phone'] ?? '-'}',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      DataCell(
                        Center(
                          child: Text(
                            '${sub?['plan_name'] ?? '-'}',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      DataCell(
                        Center(child: Text(end, textAlign: TextAlign.center)),
                      ),
                      DataCell(
                        Center(
                          child: _StatusPill(_subscriptionStatus(sub, end)),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _attendance(
    BuildContext context,
    List<Map<String, dynamic>> rows,
    Map<String, Map<String, dynamic>> members,
    String today,
  ) {
    final query = search.trim().toLowerCase();
    final filtered = rows.where((row) {
      final member = members['${row['member_id']}'];
      final text =
          '${member?['name'] ?? ''} ${member?['member_code'] ?? ''} '
                  '${row['business_date'] ?? ''}'
              .toLowerCase();
      return row['business_date'] == today &&
          (query.isEmpty || text.contains(query));
    }).toList();
    if (filtered.isEmpty) {
      return _EmptyState(
        icon: Icons.event_busy_outlined,
        title: L10n.tr(context, 'noMatchingVisitsToday415f8c'),
        message: L10n.tr(
          context,
          'visitsSynchronizedToTheAuthorizedCloud74f979',
        ),
      );
    }
    return ListView.separated(
      itemCount: filtered.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final row = filtered[index];
        final member = members['${row['member_id']}'] ?? const {};
        final checkedOut = row['check_out_at'] != null;
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Icon(
                checkedOut ? Icons.logout : Icons.directions_walk,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
            title: Text(
              '${member['name'] ?? L10n.tr(context, 'unknownMemberff475f')}',
            ),
            subtitle: Text(
              L10n.tr(context, 'inOuta0e58b', [
                member['member_code'] ?? '—',
                row['business_date'] ?? '—',
                _clock(row['check_in_at']),
                checkedOut
                    ? _clock(row['check_out_at'])
                    : L10n.tr(context, 'insideGyme6186f'),
                row['override_reason_code'] == null
                    ? ''
                    : L10n.tr(context, 'overrideReasona2ec7d', [
                        row['override_reason_code'],
                      ]),
              ]),
            ),
            isThreeLine: true,
            trailing: _StatusPill(
              checkedOut
                  ? L10n.tr(context, 'checkedOut2b621a')
                  : L10n.tr(context, 'insideGyme6186f'),
            ),
          ),
        );
      },
    );
  }

  String _idFor(Map<String, dynamic> member, List<Map<String, dynamic>> rows) {
    return '${member['_entity_id'] ?? ''}';
  }

  String _subscriptionStatus(Map<String, dynamic>? sub, String end) {
    if (sub == null) return L10n.t('noMembership45130e');
    if (sub['status'] == 'cancelled') return L10n.t('cancelled91b1e1');
    if (sub['status'] == 'queued') return L10n.t('upcoming7d08ec');
    final date = DateTime.tryParse(end);
    final today = _ownerBusinessClock.cairoDate(DateTime.now().toUtc());
    if (date != null &&
        DateTime(date.year, date.month, date.day).isBefore(today)) {
      return L10n.t('expireda6ed2a');
    }
    return L10n.t('active939bb4');
  }
}

String _dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

String _clock(Object? value) {
  final date = DateTime.tryParse('$value');
  if (date == null) return '—';
  return _ownerBusinessClock.cairoTime(date);
}

String _formatTime(DateTime? value) {
  if (value == null) return L10n.t('unavailablee0578d');
  final cairoDate = _ownerBusinessClock.cairoDate(value.toUtc());
  return '${_dateKey(cairoDate)} ${_ownerBusinessClock.cairoTime(value)}';
}

class _ProjectionMemberCard extends StatelessWidget {
  const _ProjectionMemberCard({
    required this.member,
    required this.subscription,
    required this.memberCode,
  });
  final Map<String, dynamic> member;
  final Map<String, dynamic>? subscription;
  final String memberCode;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.person_outline, color: TopGymColors.brand),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${member['name'] ?? '—'}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(memberCode),
            ],
          ),
          const Divider(height: 22),
          Text(L10n.tr(context, 'phone514032', [member['phone'] ?? '—'])),
          const SizedBox(height: 6),
          Text(
            L10n.tr(context, 'packageec0546', [
              subscription?['plan_name'] ?? '—',
            ]),
          ),
          Text(
            L10n.tr(context, 'expires9f506c', [
              subscription?['end_date_inclusive'] ?? '—',
            ]),
          ),
        ],
      ),
    ),
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: TopGymColors.brand.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: TopGymColors.brand),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    final active =
        label == L10n.tr(context, 'active939bb4') ||
        label == L10n.tr(context, 'insideGyme6186f');
    return Chip(
      avatar: Icon(
        active ? Icons.check_circle_outline : Icons.info_outline,
        size: 17,
      ),
      label: Text(label),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _PortalMessage extends StatelessWidget {
  const _PortalMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.busy = false,
  });
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  final bool busy;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (busy) ...[
                    const CircularProgressIndicator(),
                    const SizedBox(height: 18),
                  ] else ...[
                    Icon(icon, size: 42, color: TopGymColors.brand),
                    const SizedBox(height: 14),
                  ],
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(message, textAlign: TextAlign.center),
                  if (action != null) ...[const SizedBox(height: 20), action!],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 44, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 12),
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.outline),
          ),
        ],
      ),
    ),
  );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.errorContainer,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      L10n.of(context).error(message),
      style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
    ),
  );
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Container(
        width: compact ? 36 : 50,
        height: compact ? 36 : 50,
        decoration: BoxDecoration(
          color: TopGymColors.brand,
          borderRadius: BorderRadius.circular(compact ? 11 : 15),
        ),
        child: Icon(
          Icons.fitness_center_rounded,
          size: compact ? 21 : 29,
          color: TopGymColors.onBrand,
        ),
      ),
      if (!compact) ...[
        const SizedBox(width: 12),
        Text(
          AppBrand.name,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w900,
            letterSpacing: 1.4,
          ),
        ),
      ],
    ],
  );
}

extension _FirstWhereOrNull<T> on Iterable<T> {
  T? firstWhereOrNull(bool Function(T value) predicate) {
    for (final value in this) {
      if (predicate(value)) return value;
    }
    return null;
  }
}
