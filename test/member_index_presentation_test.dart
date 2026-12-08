import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/members_screen.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/app/widgets/member_index_table.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/features/branches/presentation/branches_settings_panel.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() => registerMemberPresentationTests();

void registerMemberPresentationTests({bool native = false}) {
  testWidgets(
    'grouped member index: real summaries, filters, paging, themes and responsive screenshots',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final font = FontLoader('Cairo')
        ..addFont(rootBundle.load('assets/fonts/Cairo-Variable.ttf'));
      await font.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await db.seedApprovedPlans();
      final owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
        username: 'ui.acceptance',
        displayName: 'اختبار الواجهة',
        password: 'isolated-ui-password',
      );
      final repository = GymRepository(db);
      final now = DateTime.now().toUtc();
      final day = BusinessClock().cairoDate(now);
      final names = [
        'أحمد علي',
        'حسن محمد',
        'خالد إبراهيم',
        'سارة أحمد',
        'عمر حسن',
        'محمد أحمد',
        'محمود علي',
      ];
      final ids = <String>[];
      for (var i = 0; i < names.length; i++) {
        final id = await repository.createMember(
          actor: owner.id,
          memberCode: 'UI-00${i + 1}',
          name: names[i],
          phone: '0101234500$i',
          createdAt: now.add(Duration(seconds: i)),
        );
        ids.add(id);
        if (i < 6) {
          await repository.createSubscription(
            memberId: id,
            planCode: i.isEven ? 'gym_only' : 'gym_cardio',
            membershipTypeCode: 'monthly',
            actor: owner.id,
            startDate: day,
            now: now,
            advancePaymentMinor: i.isEven ? 10000 : 0,
            paymentMethod: i.isEven ? PaymentMethod.cash : null,
            collectedAt: i.isEven ? now : null,
          );
        }
      }
      final outboxBefore = (await db.select(db.syncOutbox).get()).length;
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);
      Future<void> mount(
        Brightness brightness, {
        bool branches = false,
        bool authorized = true,
        double scale = 1,
      }) async {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: RepaintBoundary(
              key: const Key('ui-acceptance-capture'),
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                builder: (context, child) => Directionality(
                  textDirection: TextDirection.rtl,
                  child: child!,
                ),
                theme: buildTopGymTheme(
                  brightness,
                  primaryColor: const Color(0xFF5263D8),
                ),
                home: Directionality(
                  textDirection: TextDirection.rtl,
                  child: MediaQuery(
                    data: MediaQueryData(
                      size: tester.view.physicalSize,
                      textScaler: TextScaler.linear(scale),
                    ),
                    child: Scaffold(
                      body: branches
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: BranchesSettingsPanel(
                                actorId: owner.id,
                                isOwner: true,
                                activeBranchId: BranchBootstrap.mainId,
                              ),
                            )
                          : MembersScreen(
                              key: ValueKey('members-$authorized'),
                              actorId: owner.id,
                              canManageFinance: authorized,
                              permissions: authorized
                                  ? owner.permissionCodes
                                  : const <String>{},
                              onRefresh: () =>
                                  container.invalidate(memberSummariesProvider),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<void> enter(Finder field, String value) async {
        await tester.ensureVisible(field);
        await tester.tap(field);
        await tester.pump();
        await tester.enterText(field, value);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
      }

      Future<void> capture(String name) async {
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const Key('ui-acceptance-capture')),
          );
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          final folder = Directory(
            'dist/.staging/members-branches-1.0.26-evidence/${native ? 'windows' : 'widgets'}',
          )..createSync(recursive: true);
          await File(
            '${folder.path}/$name.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
        });
      }

      Future<void> openBranchEditor() async {
        final editTooltip = find.byTooltip('تعديل بيانات الفرع');
        if (editTooltip.evaluate().isNotEmpty) {
          await tester.tap(editTooltip.first);
        } else {
          await tester.tap(
            find.byKey(
              const ValueKey('branch-actions-${BranchBootstrap.mainId}'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('تعديل بيانات الفرع'));
        }
        await tester.pumpAndSettle();
      }

      for (final brightness in [Brightness.light, Brightness.dark]) {
        for (final width in [1366.0, 1024.0, 600.0]) {
          tester.view.physicalSize = Size(width, 768);
          await mount(brightness);
          expect(
            find.byKey(const Key('members-grouped-header')),
            findsOneWidget,
          );
          expect(find.text('حساب آخر اشتراك'), findsOneWidget);
          expect(tester.takeException(), isNull, reason: '$brightness $width');
          final rect = tester.getRect(
            find.byKey(const Key('members-table-surface')),
          );
          expect(rect.right, lessThanOrEqualTo(width));
          await capture('members-${brightness.name}-${width.toInt()}');
        }
      }
      tester.view.physicalSize = const Size(1366, 768);
      await mount(Brightness.light);
      final summaries = await repository.listMemberSummaries(
        businessDate: day,
        includeArchived: true,
      );
      expect(
        tester
            .widget<MemberIndexTable>(find.byType(MemberIndexTable))
            .rows
            .length,
        5,
      );
      expect(
        summaries.firstWhere((r) => r.member.id == ids.first).outstandingMinor,
        25000,
      );
      await enter(find.byKey(const Key('members-search')), '٠١٠١٢٣٤٥٠٠٠');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<MemberIndexTable>(find.byType(MemberIndexTable))
            .rows
            .single
            .member
            .id,
        ids.first,
      );
      expect(find.text('المدفوع: \u2066100.00\u2069 ج.م'), findsOneWidget);
      expect(find.text('المتبقي: \u2066250.00\u2069 ج.م'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('member-row-${ids.first}')));
      await tester.pumpAndSettle();
      expect(find.text('المدفوعات والحساب'), findsOneWidget);
      await tester.tap(find.byTooltip('إغلاق').last);
      await tester.pumpAndSettle();
      // Reacquire the native text input connection after the modal route.
      await tester.tap(find.byKey(const Key('members-search')));
      await enter(find.byKey(const Key('members-search')), 'UI-007');
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<MemberIndexTable>(find.byType(MemberIndexTable))
            .rows
            .single
            .member
            .id,
        ids.last,
      );
      await enter(find.byKey(const Key('members-search')), '');
      await tester.pumpAndSettle();
      await tester.tap(find.text('بلا اشتراك').first);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<MemberIndexTable>(find.byType(MemberIndexTable))
            .rows
            .single
            .member
            .id,
        ids.last,
      );
      await tester.tap(find.text('الكل').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('التالي'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<MemberIndexTable>(find.byType(MemberIndexTable))
            .rows
            .length,
        2,
      );
      await enter(find.byKey(const Key('members-search')), 'لا توجد مطابقة');
      await tester.pumpAndSettle();
      expect(find.text('لا توجد نتائج'), findsOneWidget);
      await mount(Brightness.light, authorized: false);
      expect(find.byKey(const Key('members-add-button')), findsNothing);
      expect(
        find.byKey(ValueKey('member-renew-${ids.first}')),
        findsNothing,
        reason: 'Unauthorized row actions are not exposed in the UI.',
      );
      expect((await db.select(db.syncOutbox).get()).length, outboxBefore);

      // Add/edit use one form, real branch persistence, and the same DS spacing.
      for (final width in [1366.0, 1024.0, 600.0]) {
        tester.view.physicalSize = Size(width, 768);
        await mount(Brightness.light, branches: true);
        await tester.tap(find.text('إضافة فرع'));
        await tester.pumpAndSettle();
        final name = tester.getRect(find.byKey(const Key('branch-name')));
        final address = tester.getRect(find.byKey(const Key('branch-address')));
        expect(address.top - name.bottom, greaterThanOrEqualTo(19));
        expect(tester.takeException(), isNull);
        await capture('branch-add-${width.toInt()}');
        await tester.tap(find.text('إلغاء'));
        await tester.pumpAndSettle();
        await openBranchEditor();
        expect(
          tester
              .widget<TextFormField>(find.byKey(const Key('branch-name')))
              .controller!
              .text,
          'TOP GYM — الفرع الرئيسي',
        );
        await capture('branch-edit-${width.toInt()}');
        await tester.tap(find.byTooltip('إغلاق'));
        await tester.pumpAndSettle();
      }
      await openBranchEditor();
      await enter(find.byKey(const Key('branch-name')), '');
      await tester.tap(find.byKey(const Key('branch-form-save')));
      await tester.pumpAndSettle();
      expect(find.text('اسم الفرع مطلوب'), findsOneWidget);
      await enter(
        find.byKey(const Key('branch-name')),
        'الفرع الرئيسي — اختبار',
      );
      await tester.tap(find.byKey(const Key('branch-form-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('branch-form-dialog')), findsNothing);
      expect(
        (await (db.select(
          db.branches,
        )..where((r) => r.id.equals(BranchBootstrap.mainId))).getSingle()).name,
        'الفرع الرئيسي — اختبار',
      );
      expect(tester.takeException(), isNull);
      await mount(Brightness.dark, branches: true, scale: 1.4);
      await openBranchEditor();
      await capture('branch-edit-dark-600');
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('إغلاق'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
