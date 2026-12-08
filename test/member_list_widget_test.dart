import 'package:top_gym_app/app/widgets/member_index_table.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/members_screen.dart';
import 'package:top_gym_app/app/navigation/navigation_service.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';

void main() {
  testWidgets(
    'member list search, status filter, sorting, and pagination work',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await database.seedApprovedPlans();
      final owner = await LocalAuthService(database, iterations: 1000)
          .createFirstOwner(
            username: 'owner.list',
            displayName: 'List Owner',
            password: 'list-test-passphrase',
          );
      final repository = GymRepository(database);
      final base = DateTime(2026, 11, 1);
      for (var i = 1; i <= 12; i++) {
        await repository.createMember(
          actor: owner.id,
          memberCode: 'TG-${i.toString().padLeft(6, '0')}',
          name: 'Member ${i.toString().padLeft(2, '0')}',
          phone: '010000000${i.toString().padLeft(2, '0')}',
          createdAt: base.add(Duration(minutes: i)),
        );
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => database),
            localAuthServiceProvider.overrideWith(
              (ref) => LocalAuthService(database, iterations: 1000),
            ),
          ],
          child: MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: MembersScreen(
                  actorId: owner.id,
                  canManageFinance: true,
                  permissions: owner.permissionCodes,
                  onRefresh: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      var table = tester.widget<MemberIndexTable>(
        find.byType(MemberIndexTable),
      );
      expect(table.rows, hasLength(5));
      final firstRow = find.byKey(
        ValueKey('member-row-${table.rows.first.member.id}'),
      );
      final lastRow = find.byKey(
        ValueKey('member-row-${table.rows.last.member.id}'),
      );
      expect(
        tester.getRect(lastRow).bottom,
        lessThan(
          tester.getRect(find.byKey(const Key('members-table-surface'))).bottom,
        ),
      );
      expect(tester.getSize(firstRow).height, greaterThan(62));
      final pageLabels = tester
          .widgetList<Text>(find.textContaining(' / '))
          .map(
            (widget) =>
                widget.data?.replaceAll('\u2066', '').replaceAll('\u2069', ''),
          );
      expect(
        pageLabels,
        contains('1 / 3'),
        reason: 'Pagination stays readable while isolating RTL numerals.',
      );
      final headings = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(const Key('members-grouped-header')),
              matching: find.byType(Text),
            ),
          )
          .toList();
      expect(headings, hasLength(6));
      for (final heading in headings) {
        expect(heading.textAlign, TextAlign.center);
      }
      expect(headings.last.data, 'الإجراءات');
      expect(table.onOpen, isNotNull);
      expect(
        find.byKey(const ValueKey('members-page-size-tabs')),
        findsOneWidget,
      );
      expect(find.byType(DropdownButtonFormField<int>), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('member-status-filters')),
          matching: find.text(
            '\u0628\u0644\u0627 \u0627\u0634\u062a\u0631\u0627\u0643',
          ),
        ),
      );
      await tester.pumpAndSettle();
      table = tester.widget<MemberIndexTable>(find.byType(MemberIndexTable));
      expect(table.rows, hasLength(5));

      await tester.tap(find.byTooltip('التالي'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<MemberIndexTable>(find.byType(MemberIndexTable)).rows,
        hasLength(5),
      );
      _expectPaginationCounter(tester, '2 / 3');
      await tester.tap(find.byTooltip('التالي'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<MemberIndexTable>(find.byType(MemberIndexTable)).rows,
        hasLength(2),
      );
      _expectPaginationCounter(tester, '3 / 3');

      await tester.tap(find.byKey(const ValueKey('members-page-size-tabs')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('10').last);
      await tester.pumpAndSettle();
      table = tester.widget<MemberIndexTable>(find.byType(MemberIndexTable));
      expect(table.rows, hasLength(10));

      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pumpAndSettle();
      table = tester.widget<MemberIndexTable>(find.byType(MemberIndexTable));
      expect(table.rows, hasLength(2));

      await tester.enterText(find.byType(TextField).first, '01000000012');
      await tester.pumpAndSettle();
      table = tester.widget<MemberIndexTable>(find.byType(MemberIndexTable));
      expect(table.rows, hasLength(1));
      expect(find.text('Member 12'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '');
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('members-sort-tabs')),
          matching: find.text('الأحدث'),
        ),
      );
      await tester.pumpAndSettle();
      table = tester.widget<MemberIndexTable>(find.byType(MemberIndexTable));
      expect(table.rows, hasLength(10));
      expect(find.text('Member 12'), findsOneWidget);
    },
  );

  testWidgets(
    'member table rows open details and actions stay in final column',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await database.seedApprovedPlans();
      final owner = await LocalAuthService(database, iterations: 1000)
          .createFirstOwner(
            username: 'owner.row-details',
            displayName: 'Row Details Owner',
            password: 'row-details-test-passphrase',
          );
      await GymRepository(database).createMember(
        actor: owner.id,
        memberCode: 'TG-ROW-DETAILS',
        name: 'Member Row Details',
        phone: '01012345678',
        createdAt: DateTime(2026, 11, 1),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => database),
            localAuthServiceProvider.overrideWith(
              (ref) => LocalAuthService(database, iterations: 1000),
            ),
          ],
          child: MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: MembersScreen(
                  actorId: owner.id,
                  canManageFinance: true,
                  permissions: owner.permissionCodes,
                  onRefresh: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final table = tester.widget<MemberIndexTable>(
        find.byType(MemberIndexTable),
      );
      final row = table.rows.single;
      expect(find.byKey(Key('member-more-${row.member.id}')), findsOneWidget);
      expect(table.onOpen, isNotNull);
      await tester.tap(find.text('Member Row Details'));
      await tester.pumpAndSettle();
      expect(find.text('البيانات الأساسية'), findsOneWidget);
    },
  );

  testWidgets(
    'assistant member details selection rechecks permission and hides QR without its permission',
    (tester) async {
      tester.view.physicalSize = const Size(1500, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await database.seedApprovedPlans();
      final owner = await LocalAuthService(database, iterations: 1000)
          .createFirstOwner(
            username: 'owner.assistant-member-permission',
            displayName: 'Assistant Member Permission Owner',
            password: 'assistant-member-permission-passphrase',
          );
      final memberId = await GymRepository(database).createMember(
        actor: owner.id,
        memberCode: 'TG-ASSISTANT-PERMISSION',
        name: 'Member Permission Check',
        phone: '01023456789',
      );

      Future<void> pump(
        Set<String> permissions,
        int requestId, {
        bool canManageFinance = false,
      }) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWith((ref) => database),
              localAuthServiceProvider.overrideWith(
                (ref) => LocalAuthService(database, iterations: 1000),
              ),
            ],
            child: MaterialApp(
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: MembersScreen(
                    actorId: owner.id,
                    canManageFinance: canManageFinance,
                    permissions: permissions,
                    onRefresh: () {},
                    assistantRecordSelection: AssistantRecordSelection(
                      id: memberId,
                      entityType: 'member',
                      requestId: requestId,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pump({AppPermissionCatalog.membersView}, 1);
      expect(find.byType(Dialog), findsNothing);

      await pump(
        {AppPermissionCatalog.membersView, AppPermissionCatalog.membersDetails},
        2,
        canManageFinance: true,
      );
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.byKey(const ValueKey('member-detail-tab-qr')), findsNothing);
      expect(find.byKey(const ValueKey('member-management-qr')), findsNothing);
      expect(find.byIcon(Icons.qr_code_2), findsNothing);
      expect(find.byTooltip('عرض رمز QR'), findsNothing);
      expect(find.byIcon(Icons.edit), findsNothing);
      expect(find.byIcon(Icons.autorenew), findsNothing);
      expect(find.byIcon(Icons.payments), findsNothing);
      expect(find.byIcon(Icons.pause_circle), findsNothing);
      expect(find.byIcon(Icons.account_balance), findsNothing);
      expect(find.byIcon(Icons.print_outlined), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

void _expectPaginationCounter(WidgetTester tester, String expected) {
  final labels = tester
      .widgetList<Text>(find.textContaining(' / '))
      .map(
        (widget) =>
            widget.data?.replaceAll('\u2066', '').replaceAll('\u2069', ''),
      );
  expect(labels, contains(expected));
}
