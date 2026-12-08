import 'dart:io';
import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/members_screen.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/widgets/member_form_components.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/domain/phone_validation_service.dart';
import 'package:top_gym_app/security/local_auth_service.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';

void main() {
  testWidgets(
    'registration shows normalized duplicate beside phone without partial save',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = await _Fixture.create();
      addTearDown(fixture.close);
      await fixture.createMemberWithSubscription();
      final membersBefore = await fixture.database
          .select(fixture.database.members)
          .get();
      final subscriptionsBefore = await fixture.database
          .select(fixture.database.subscriptions)
          .get();
      final outboxBefore = await fixture.database
          .select(fixture.database.syncOutbox)
          .get();
      await _pumpMembers(tester, fixture);
      await tester.tap(find.byKey(const Key('members-add-button')));
      await tester.pumpAndSettle();
      final name = find.byKey(const Key('member-registration-name'));
      final phone = find.byKey(const Key('member-registration-phone'));
      await tester.enterText(name, 'New member');
      await tester.enterText(phone, '٠١٠١٢٣٤٥٦٧٨');
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ العضو والاشتراك'));
      await tester.pumpAndSettle();
      expect(
        find.text(PhoneValidationService.duplicateMessage),
        findsOneWidget,
      );
      expect(
        (await fixture.database.select(fixture.database.members).get()).length,
        membersBefore.length,
      );
      expect(
        (await fixture.database.select(fixture.database.subscriptions).get())
            .length,
        subscriptionsBefore.length,
      );
      expect(
        (await fixture.database.select(fixture.database.syncOutbox).get())
            .length,
        outboxBefore.length,
      );
      expect(
        tester.widget<TextFormField>(phone).controller!.text,
        '٠١٠١٢٣٤٥٦٧٨',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('phone field rejects letters and reports duplicates on edit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = await _Fixture.create();
    addTearDown(fixture.close);
    final memberId = await fixture.createMemberWithSubscription();
    await fixture.repository.createMember(
      actor: fixture.owner.id,
      memberCode: 'TG-EDIT-000002',
      name: 'Second member',
      phone: '01133333333',
      createdAt: DateTime.now().toUtc(),
    );
    await _pumpMembers(tester, fixture);
    await _openMore(tester, memberId);
    await tester.tap(find.text('تعديل بيانات العضو'));
    await tester.pumpAndSettle();

    final phone = find.byKey(const Key('member-edit-phone'));
    await tester.enterText(phone, '0101234x');
    expect(tester.widget<TextFormField>(phone).controller!.text, '01012345678');
    await tester.enterText(phone, '010123');
    await tester.pumpAndSettle();
    expect(find.text(PhoneValidationService.lengthMessage), findsOneWidget);
    await tester.enterText(phone, '01312345678');
    await tester.pumpAndSettle();
    expect(find.text(PhoneValidationService.prefixMessage), findsOneWidget);

    await tester.enterText(phone, '+20 11 3333 3333');
    await tester.tap(find.byKey(const Key('member-edit-save')));
    await tester.pumpAndSettle();
    expect(find.text(PhoneValidationService.duplicateMessage), findsOneWidget);
    expect((await fixture.details(memberId)).member.phone, '01012345678');
    expect(find.byKey(const Key('member-edit-save')), findsOneWidget);
    await tester.enterText(phone, '01512345678');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('member-edit-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('member-edit-save')), findsNothing);
    expect((await fixture.details(memberId)).member.phone, '01512345678');
    expect(tester.takeException(), isNull);
  });

  testWidgets('member edit guide validates fields and completes real save', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = await _Fixture.create();
    addTearDown(fixture.close);
    final memberId = await fixture.createMember();
    final session = AssistantWorkflowRuntime.session
      ..start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (workflow) => workflow.id == 'member.profile.edit',
        ),
      );
    addTearDown(session.cancel);
    await _pumpMembers(
      tester,
      fixture,
      permissions: {
        AppPermissionCatalog.membersView,
        AppPermissionCatalog.membersEdit,
      },
    );
    expect(session.step?.targetId, 'members.list');
    expect(
      GuideTargetRegistry.instance
          .find('members.search', AppRouteId.members)
          ?.explanationEn,
      contains('Search by member name'),
    );
    await _openMore(tester, memberId);
    expect(
      GuideTargetRegistry.instance.find(
        'members.row.action.edit:$memberId',
        AppRouteId.members,
      ),
      isNotNull,
    );
    await tester.tap(find.text('تعديل بيانات العضو'));
    await tester.pumpAndSettle();
    expect(session.step?.targetId, 'member.edit.name');
    expect(
      GuideTargetRegistry.instance
          .find('member.edit.name', AppRouteId.members)
          ?.explanationEn,
      contains('required'),
    );

    final name = find.byKey(const Key('member-edit-name'));
    await tester.enterText(name, '');
    await tester.pump();
    expect(session.step?.targetId, 'member.edit.name');
    await tester.enterText(name, 'Edited through guided help');
    await tester.pump();
    expect(session.step?.targetId, 'member.edit.phone');

    final phone = find.byKey(const Key('member-edit-phone'));
    await tester.enterText(phone, '010');
    await tester.pump();
    expect(session.step?.targetId, 'member.edit.phone');
    await tester.enterText(phone, '01512345678');
    await tester.pump();
    expect(session.step?.targetId, 'member.edit.notes');
    expect(session.advanceEducationalStep(), isTrue);
    await tester.pump();
    expect(session.step?.targetId, 'member.edit.save');
    await tester.tap(find.byKey(const Key('member-edit-save')));
    await tester.pumpAndSettle();

    expect(session.completed, isTrue);
    final saved = await fixture.details(memberId);
    expect(saved.member.name, 'Edited through guided help');
    expect(saved.member.phone, '01512345678');
  });

  testWidgets('member detail tabs are explainable without switching tabs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = await _Fixture.create();
    addTearDown(fixture.close);
    final memberId = await fixture.createMemberWithSubscription();
    await _pumpMembers(tester, fixture);
    await tester.tap(find.byKey(Key('member-details-$memberId')));
    await tester.pumpAndSettle();

    final target = GuideTargetRegistry.instance.find(
      'members.details.tab.subscriptions',
      AppRouteId.members,
    );
    expect(target?.explanationEn, contains('Recorded memberships'));
    GuideTargetRegistry.instance.setExplainMode(true);
    await tester.pump();
    await tester.tap(
      find.byKey(
        const ValueKey('guide-target-members.details.tab.subscriptions'),
      ),
    );
    await tester.pump();
    expect(
      GuideTargetRegistry.instance.takePendingExplanation()?.id,
      'members.details.tab.subscriptions',
    );
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey('member-detail-tab-profile')),
          )
          .selected,
      isTrue,
      reason: 'Explain Element must not activate the selected tab.',
    );
    GuideTargetRegistry.instance.setExplainMode(false);
    await tester.tap(find.byTooltip('إغلاق').last);
    await tester.pumpAndSettle();
  });

  testWidgets(
    'subscription renewal guide completes after actual repository save',
    (tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = await _Fixture.create();
      addTearDown(fixture.close);
      final memberId = await fixture.createMemberWithSubscription();
      final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
        (entry) => entry.id == 'member.subscription.renew',
      );
      final session = AssistantWorkflowRuntime.session..start(workflow);
      addTearDown(session.cancel);
      await _pumpMembers(tester, fixture);

      await tester.tap(find.byKey(Key('member-renew-$memberId')));
      await tester.pumpAndSettle();
      expect(session.step?.targetId, 'member.renew.package');
      expect(
        GuideTargetRegistry.instance.find(
          'member.renew.package',
          AppRouteId.members,
        ),
        isNotNull,
      );

      await tester.tap(find.byKey(const ValueKey('member-renew-package')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('جيم').last);
      await tester.pumpAndSettle();
      expect(session.step?.targetId, 'member.renew.type');
      await tester.tap(find.byKey(const ValueKey('member-renew-type')));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('شهري').last);
      await tester.pumpAndSettle();
      expect(session.step?.targetId, 'member.renew.startDate');
      expect(session.advanceEducationalStep(), isTrue);
      await tester.pump();
      expect(session.step?.targetId, 'member.renew.save');

      final before = (await fixture.details(memberId)).subscriptions.length;
      await tester.tap(find.byKey(const ValueKey('member-renew-save')));
      await tester.pumpAndSettle();
      expect(session.completed, isTrue);
      expect(
        (await fixture.details(memberId)).subscriptions.length,
        before + 1,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('canceling renewal closes its guide without a stale target', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = await _Fixture.create();
    addTearDown(fixture.close);
    final memberId = await fixture.createMemberWithSubscription();
    final session = AssistantWorkflowRuntime.session
      ..start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (entry) => entry.id == 'member.subscription.renew',
        ),
      );
    addTearDown(session.cancel);
    await _pumpMembers(tester, fixture);

    await tester.tap(find.byKey(Key('member-renew-$memberId')));
    await tester.pumpAndSettle();
    expect(session.step?.targetId, 'member.renew.package');

    final dialog = find.byType(Dialog).last;
    await tester.tap(
      find.descendant(of: dialog, matching: find.byType(TextButton)).first,
    );
    await tester.pumpAndSettle();

    expect(session.workflow, isNull);
    expect(session.completed, isFalse);
    expect(find.byKey(const ValueKey('member-renew-package')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed renewal remains incomplete and can be retried', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = await _Fixture.create();
    addTearDown(fixture.close);
    final memberId = await fixture.createMemberWithSubscription();
    final session = AssistantWorkflowRuntime.session
      ..start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (entry) => entry.id == 'member.subscription.renew',
        ),
      );
    addTearDown(session.cancel);
    await _pumpMembers(
      tester,
      fixture,
      repository: _FailingRenewRepository(fixture.database),
    );

    await tester.tap(find.byKey(Key('member-renew-$memberId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('member-renew-package')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('جيم').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('member-renew-type')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('شهري').last);
    await tester.pumpAndSettle();
    expect(session.advanceEducationalStep(), isTrue);
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('member-renew-save')));
    await tester.pumpAndSettle();

    expect(session.workflow?.id, 'member.subscription.renew');
    expect(session.step?.targetId, 'member.renew.save');
    expect(session.completed, isFalse);
    expect(find.byKey(const ValueKey('member-renew-save')), findsOneWidget);
    expect((await fixture.details(memberId)).subscriptions, hasLength(1));

    await tester.tap(find.byKey(const ValueKey('member-renew-save')));
    await tester.pumpAndSettle();
    expect(session.completed, isTrue);
    expect((await fixture.details(memberId)).subscriptions, hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('freeze guide completes after confirmed repository save', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = await _Fixture.create();
    addTearDown(fixture.close);
    final memberId = await fixture.createMemberWithSubscription();
    final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
      (entry) => entry.id == 'member.subscription.freeze',
    );
    final session = AssistantWorkflowRuntime.session..start(workflow);
    addTearDown(session.cancel);
    await _pumpMembers(tester, fixture);

    await tester.tap(find.byKey(Key('member-freeze-$memberId')));
    await tester.pumpAndSettle();
    expect(session.step?.targetId, 'member.freeze.startDate');
    expect(
      GuideTargetRegistry.instance.find(
        'member.freeze.endDate',
        AppRouteId.members,
      ),
      isNotNull,
    );
    expect(session.advanceEducationalStep(), isTrue);
    expect(session.advanceEducationalStep(), isTrue);
    await tester.pump();
    expect(session.step?.targetId, 'member.freeze.review');

    await tester.tap(find.byKey(const ValueKey('member-freeze-review')));
    await tester.pumpAndSettle();
    expect(find.text('تأكيد تجميد العضوية؟'), findsOneWidget);
    await tester.tap(find.text('تأكيد').last);
    await tester.pumpAndSettle();
    expect(session.completed, isTrue);
    expect((await fixture.details(memberId)).freezes, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'unfreeze guide opens the exact member and completes after resume save',
    (tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = await _Fixture.create();
      addTearDown(fixture.close);
      final memberId = await fixture.createMemberWithSubscription();
      final details = await fixture.details(memberId);
      final today = BusinessClock().cairoDate(DateTime.now().toUtc());
      final freezeId = await fixture.repository.createFreeze(
        memberId: memberId,
        subscriptionId: details.subscriptions.single.id,
        startDate: today,
        endDate: today,
        today: today,
        actor: fixture.owner.id,
      );
      final session = AssistantWorkflowRuntime.session
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (entry) => entry.id == 'member.subscription.unfreeze',
          ),
        );
      addTearDown(session.cancel);
      await _pumpMembers(tester, fixture);

      await _openMore(tester, memberId);
      await tester.tap(find.text('مراجعة / استئناف التجميد'));
      await tester.pumpAndSettle();
      expect(session.step?.targetId, 'member.freeze.resume');
      expect(
        GuideTargetRegistry.instance.find(
          'member.freeze.resume',
          AppRouteId.members,
        ),
        isNotNull,
      );
      expect(session.completed, isFalse);

      await tester.tap(find.byKey(ValueKey('member-freeze-resume-$freezeId')));
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog).last;
      await tester.tap(
        find.descendant(of: dialog, matching: find.byType(FilledButton)),
      );
      await tester.pumpAndSettle();

      expect(session.completed, isTrue);
      expect(
        (await fixture.details(memberId)).freezes.single.status,
        'resumed',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'subscription cancel and restore guides verify repository results',
    (tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = await _Fixture.create();
      addTearDown(fixture.close);
      final memberId = await fixture.createMemberWithSubscription();
      final repository = _FailOnceCancellationRepository(fixture.database)
        ..failNextCancel = true
        ..failNextRestore = true;
      final session = AssistantWorkflowRuntime.session;
      addTearDown(session.cancel);
      await _pumpMembers(tester, fixture, repository: repository);

      Future<void> cancelSubscription() async {
        session.start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (entry) => entry.id == 'member.subscription.cancel',
          ),
        );
        await _openMore(tester, memberId);
        await tester.tap(find.text('إلغاء الاشتراك الحالي'));
        await tester.pumpAndSettle();
        expect(session.step?.targetId, 'member.subscription.cancel.reason');
        await tester.enterText(
          find.byKey(const ValueKey('member-subscription-cancel-reason')),
          'Requested by member',
        );
        await tester.pump();
        expect(session.step?.targetId, 'member.subscription.cancel.confirm');
        await tester.tap(
          find.byKey(const ValueKey('member-subscription-cancel-confirm')),
        );
        await tester.pumpAndSettle();
      }

      await cancelSubscription();
      expect(session.workflow, isNull);
      expect(
        GuideTargetRegistry.instance.find(
          'member.subscription.cancel.confirm',
          AppRouteId.members,
        ),
        isNull,
      );
      expect(
        (await fixture.details(memberId)).subscriptions.single.status,
        'active',
      );
      await cancelSubscription();
      expect(session.completed, isTrue);
      expect(
        (await fixture.details(memberId)).subscriptions.single.status,
        'cancelled',
      );

      Future<void> restoreSubscription() async {
        session.start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (entry) => entry.id == 'member.subscription.restore',
          ),
        );
        await _openMore(tester, memberId);
        await tester.tap(find.text('استعادة الاشتراك الملغي'));
        await tester.pumpAndSettle();
        expect(session.step?.targetId, 'member.subscription.restore.confirm');
        expect(
          GuideTargetRegistry.instance.find(
            'member.subscription.restore.confirm',
            AppRouteId.members,
          ),
          isNotNull,
        );
        await tester.tap(
          find.byKey(const ValueKey('member-confirm-guided-action')),
        );
        await tester.pumpAndSettle();
      }

      await restoreSubscription();
      expect(session.workflow, isNull);
      expect(
        GuideTargetRegistry.instance.find(
          'member.subscription.restore.confirm',
          AppRouteId.members,
        ),
        isNull,
      );
      expect(
        (await fixture.details(memberId)).subscriptions.single.status,
        'cancelled',
      );
      await restoreSubscription();
      expect(session.completed, isTrue);
      expect(
        (await fixture.details(memberId)).subscriptions.single.status,
        'active',
      );
      session.cancel();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('member refund guide verifies amount, reason and saved result', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = await _Fixture.create();
    addTearDown(fixture.close);
    final memberId = await fixture.createMemberWithSubscription();
    final session = AssistantWorkflowRuntime.session
      ..start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (entry) => entry.id == 'member.payment.refund',
        ),
      );
    addTearDown(session.cancel);
    await _pumpMembers(tester, fixture);

    await _openMore(tester, memberId);
    await tester.tap(find.text('مراجعة المدفوعات / رد مبلغ'));
    await tester.pumpAndSettle();
    expect(session.step?.targetId, 'member.finance.refund.list');
    await tester.tap(find.byTooltip('رد مبلغ'));
    await tester.pumpAndSettle();
    expect(session.step?.targetId, 'member.finance.refund.amount');

    final amountFinder = find.byKey(const Key('member-finance-amount'));
    await tester.enterText(amountFinder, '99.00');
    await tester.pump();
    expect(session.step?.targetId, 'member.finance.refund.reason');
    await tester.enterText(
      find.byKey(const Key('member-finance-reason')),
      'Refund requested by member',
    );
    await tester.pump();
    expect(session.step?.targetId, 'member.finance.refund.submit');
    await tester.tap(find.byKey(const Key('member-finance-submit')));
    await tester.pumpAndSettle();

    expect(session.completed, isTrue);
    expect((await fixture.details(memberId)).refunds, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('member payment guide verifies subscription and saved result', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = await _Fixture.create();
    addTearDown(fixture.close);
    final memberId = await fixture.createMemberWithSubscription();
    final detailsBefore = await fixture.details(memberId);
    final session = AssistantWorkflowRuntime.session
      ..start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (entry) => entry.id == 'member.payment.record',
        ),
      );
    addTearDown(session.cancel);
    await _pumpMembers(tester, fixture);

    await _openMore(tester, memberId);
    await tester.tap(find.text('تسجيل دفعة'));
    await tester.pumpAndSettle();
    expect(session.step?.targetId, 'member.payment.subscription.selector');
    await tester.tap(
      find.byKey(
        Key(
          'member-payment-subscription-${detailsBefore.subscriptions.single.id}',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(session.step?.targetId, 'member.finance.payment.amount');

    await tester.enterText(
      find.byKey(const Key('member-finance-amount')),
      '1.00',
    );
    await tester.pump();
    expect(session.step?.targetId, 'member.finance.payment.method');
    expect(session.advanceEducationalStep(), isTrue);
    expect(session.advanceEducationalStep(), isTrue);
    await tester.pump();
    expect(session.step?.targetId, 'member.finance.payment.submit');

    await tester.tap(find.byKey(const Key('member-finance-submit')));
    await tester.pumpAndSettle();
    expect(session.completed, isTrue);
    final updated = await fixture.details(memberId);
    expect(updated.payments.length, detailsBefore.payments.length + 1);
    expect(
      updated.payments.map((payment) => payment.amountMinor),
      contains(100),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('soft delete and restore retain history and refresh the index', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = await _Fixture.create();
    addTearDown(fixture.close);
    final memberId = await fixture.createMemberWithSubscription();
    final before = await fixture.details(memberId);
    final auditBefore = await fixture.database
        .select(fixture.database.auditLogs)
        .get();
    final outboxBefore = await fixture.database
        .select(fixture.database.syncOutbox)
        .get();
    await _pumpMembers(tester, fixture);
    await _openMore(tester, memberId);
    await tester.tap(find.text('حذف العضو (قابل للاستعادة)'));
    await tester.pumpAndSettle();
    expect(find.text('حذف العضو؟'), findsOneWidget);
    await tester.tap(find.text('إلغاء').last);
    await tester.pumpAndSettle();
    expect((await fixture.details(memberId)).member.archivedAt, isNull);

    await _openMore(tester, memberId);
    await tester.tap(find.text('حذف العضو (قابل للاستعادة)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();
    expect(find.text('Member Before Edit'), findsNothing);
    final archived = await fixture.details(memberId);
    expect(archived.member.archivedAt, isNotNull);
    expect(archived.subscriptions.single.id, before.subscriptions.single.id);
    expect(archived.payments.single.id, before.payments.single.id);
    final auditAfter = await fixture.database
        .select(fixture.database.auditLogs)
        .get();
    final outboxAfter = await fixture.database
        .select(fixture.database.syncOutbox)
        .get();
    expect(auditAfter.length, auditBefore.length + 1);
    expect(auditAfter.last.action, 'archive');
    expect(outboxAfter.length, outboxBefore.length + 1);
    expect(outboxAfter.last.operationType, 'member.archive');

    await tester.tap(find.text('المحذوفون'));
    await tester.pumpAndSettle();
    expect(find.text('Member Before Edit'), findsOneWidget);
    await _openMore(tester, memberId);
    await tester.tap(find.text('استعادة العضو'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();
    expect((await fixture.details(memberId)).member.archivedAt, isNull);
    await tester.tap(find.text('الكل').first);
    await tester.pumpAndSettle();
    expect(find.text('Member Before Edit'), findsOneWidget);
    expect(
      (await fixture.database.select(fixture.database.syncOutbox).get())
          .last
          .operationType,
      'member.restore',
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('member dialogs fit shorter desktop windows in both themes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = await _Fixture.create();
    addTearDown(fixture.close);
    final memberId = await fixture.createMemberWithSubscription();

    Future<void> checkSizes(String dialog) async {
      for (final size in [
        const Size(1366, 768),
        const Size(720, 500),
        const Size(520, 420),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$dialog at $size');
      }
      tester.view.physicalSize = const Size(1366, 768);
      await tester.pumpAndSettle();
    }

    for (final brightness in [Brightness.light, Brightness.dark]) {
      tester.view.physicalSize = const Size(1366, 768);
      await _pumpMembers(tester, fixture, brightness: brightness);
      await checkSizes('members screen');

      await tester.tap(find.text('إضافة عضو'));
      await tester.pumpAndSettle();
      await checkSizes('registration');
      await tester.tap(find.byTooltip('إغلاق').last);
      await tester.pumpAndSettle();

      for (final action in ['renew', 'freeze', 'details']) {
        final button = find.byKey(Key('member-$action-$memberId'));
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        await checkSizes(action);
        if (action == 'freeze') {
          await tester.tap(find.text('إلغاء').last);
        } else {
          await tester.tap(find.byTooltip('إغلاق').last);
        }
        await tester.pumpAndSettle();
      }
      await _openMore(tester, memberId);
      await tester.tap(find.text('عرض رمز QR'));
      await tester.pumpAndSettle();
      await checkSizes('QR');
      expect(find.text('حفظ PDF'), findsOneWidget);
      expect(find.text('طباعة'), findsOneWidget);
      await tester.tap(find.text('إغلاق').last);
      await tester.pumpAndSettle();

      await _openMore(tester, memberId);
      await tester.tap(find.text('تعديل بيانات العضو'));
      await tester.pumpAndSettle();
      await checkSizes('edit');
      await tester.tap(find.byKey(const Key('member-edit-cancel')));
      await tester.pumpAndSettle();

      await _openMore(tester, memberId);
      await tester.tap(find.text('طباعة الاشتراك'));
      await tester.pumpAndSettle();
      await checkSizes('subscription print preview');
      expect(find.text('حفظ PDF'), findsOneWidget);
      expect(find.text('طباعة'), findsOneWidget);
      await tester.tap(find.text('إغلاق').last);
      await tester.pumpAndSettle();

      await _openMore(tester, memberId);
      await tester.tap(find.text('تسجيل دفعة'));
      await tester.pumpAndSettle();
      await checkSizes('subscription picker');
      await tester.tap(find.text('جيم').last);
      await tester.pumpAndSettle();
      await checkSizes('payment');
      await tester.tap(find.text('إلغاء').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(Key('member-details-$memberId')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('المدفوعات والحساب'));
      await tester.tap(find.text('المدفوعات والحساب'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('طباعة الإيصال'));
      await tester.tap(find.byTooltip('طباعة الإيصال'));
      await tester.pumpAndSettle();
      await checkSizes('receipt print preview');
      expect(find.text('حفظ PDF'), findsOneWidget);
      expect(find.text('طباعة'), findsOneWidget);
      await tester.tap(find.text('إغلاق').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('رد مبلغ'));
      await tester.tap(find.byTooltip('رد مبلغ'));
      await tester.pumpAndSettle();
      await checkSizes('refund');
      await tester.tap(find.text('إلغاء').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('تسوية مالية').first);
      await tester.pumpAndSettle();
      await checkSizes('financial adjustment');
      await tester.tap(find.text('إلغاء').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('إغلاق').last);
      await tester.pumpAndSettle();
    }
  });

  testWidgets(
    'edit preloads future subscription snapshots and real payment/refund ledger after catalog price changes',
    (tester) async {
      tester.view.physicalSize = const Size(1500, 1050);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fixture = await _Fixture.create();
      addTearDown(fixture.close);
      final memberId = await fixture.createMember();
      final now = DateTime.now().toUtc();
      final today = BusinessClock().cairoDate(now);
      final subscriptionId = await fixture.repository.createSubscription(
        memberId: memberId,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        actor: fixture.owner.id,
        startDate: today.add(const Duration(days: 30)),
        now: now,
        discountType: DiscountType.amount,
        discountValue: 5000,
        authorizedDiscount: true,
        advancePaymentMinor: 10000,
        paymentMethod: PaymentMethod.cash,
        collectedAt: now,
      );
      final payment = (await fixture.details(memberId)).payments.single;
      await fixture.repository.refund(
        paymentId: payment.id,
        actor: fixture.owner.id,
        amountMinor: 2500,
        method: PaymentMethod.cash,
        reason: 'اختبار سجل الاسترداد',
        refundedAt: now.add(const Duration(hours: 1)),
        authorized: true,
      );
      final monthly = (await fixture.repository.listPackagePrices()).firstWhere(
        (entry) =>
            entry.plan.code == 'gym_only' && entry.type.code == 'monthly',
      );
      await fixture.repository.updatePrice(
        actor: fixture.owner.id,
        id: monthly.price.id,
        priceMinor: 45000,
      );

      await _pumpMembers(tester, fixture);
      await _openMore(tester, memberId);
      await tester.tap(find.text('تعديل بيانات العضو'));
      await tester.pumpAndSettle();

      expect(find.text('بيانات العضو'), findsOneWidget);
      expect(find.text('الاشتراك'), findsOneWidget);
      expect(find.text('التفاصيل المالية'), findsOneWidget);
      expect(
        tester
            .widget<MemberFormValueField>(
              find.byKey(const Key('member-edit-package-snapshot')),
            )
            .value,
        'جيم',
      );
      expect(
        tester
            .widget<MemberFormValueField>(
              find.byKey(const Key('member-edit-type-snapshot')),
            )
            .value,
        contains('شهري'),
      );
      expect(
        tester
            .widget<MemberFormValueField>(
              find.byKey(const Key('member-edit-start-snapshot')),
            )
            .value,
        _formatTestDate(today.add(const Duration(days: 30))),
      );
      expect(
        tester
            .widget<MemberFormValueField>(
              find.byKey(const Key('member-edit-status-snapshot')),
            )
            .value,
        'مستقبلي',
      );
      expect(
        tester
            .widget<MemberFormValueField>(
              find.byKey(const Key('member-edit-original-price')),
            )
            .value,
        '\u2066350.00\u2069 ج.م',
      );
      expect(
        tester
            .widget<MemberFormValueField>(
              find.byKey(const Key('member-edit-discount-value')),
            )
            .value,
        '\u206650.00\u2069 ج.م',
      );
      expect(
        tester
            .widget<MemberFormValueField>(
              find.byKey(const Key('member-edit-final-price')),
            )
            .value,
        '\u2066300.00\u2069 ج.م',
      );
      expect(
        tester
            .widget<MemberFormValueField>(
              find.byKey(const Key('member-edit-total-payments')),
            )
            .value,
        '\u2066100.00\u2069 ج.م',
      );
      expect(
        tester
            .widget<MemberFormValueField>(
              find.byKey(const Key('member-edit-total-refunds')),
            )
            .value,
        '\u206625.00\u2069 ج.م',
      );
      expect(
        tester
            .widget<MemberFormValueField>(
              find.byKey(const Key('member-edit-outstanding')),
            )
            .value,
        '\u2066225.00\u2069 ج.م',
      );
      expect(find.textContaining('دفعة — نقدي'), findsOneWidget);
      expect(find.textContaining('استرداد — نقدي'), findsOneWidget);
      expect(
        find.byKey(Key('member-edit-subscription-$subscriptionId')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('member-edit-cancel')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'edit without a subscription shows an honest empty snapshot and zero financial state',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = await _Fixture.create();
      addTearDown(fixture.close);
      final memberId = await fixture.createMember();
      await _pumpMembers(tester, fixture);
      await _openMore(tester, memberId);
      await tester.tap(find.text('تعديل بيانات العضو'));
      await tester.pumpAndSettle();
      expect(
        find.text('لا يوجد اشتراك حالي أو سجل اشتراكات لهذا العضو.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<MemberFormValueField>(
              find.byKey(const Key('member-edit-original-price')),
            )
            .value,
        '—',
      );
      expect(
        tester
            .widget<MemberFormValueField>(
              find.byKey(const Key('member-edit-total-payments')),
            )
            .value,
        '\u20660.00\u2069 ج.م',
      );
      await tester.tap(find.byKey(const Key('member-edit-cancel')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'edit preloads the selected record, saves atomically, refreshes, and leaves history unchanged',
    (tester) async {
      tester.view.physicalSize = const Size(1800, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fixture = await _Fixture.create();
      addTearDown(fixture.close);
      final memberId = await fixture.createMemberWithSubscription();
      final before = await fixture.details(memberId);
      final auditBefore = await fixture.database
          .select(fixture.database.auditLogs)
          .get();
      final outboxBefore = await fixture.database
          .select(fixture.database.syncOutbox)
          .get();
      final refreshCount = ValueNotifier(0);
      addTearDown(refreshCount.dispose);
      await _pumpMembers(tester, fixture, refreshCount: refreshCount);

      await _openMore(tester, memberId);
      await tester.tap(find.text('تعديل بيانات العضو'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('member-edit-code')), findsOneWidget);
      expect(find.byKey(const Key('member-edit-photo-open')), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('member-edit-code')))
            .initialValue,
        'TG-EDIT-000001',
      );
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('member-edit-name')))
            .controller
            ?.text,
        'Member Before Edit',
      );
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('member-edit-phone')))
            .controller
            ?.text,
        '01012345678',
      );
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('member-edit-notes')))
            .controller
            ?.text,
        'Original profile note',
      );

      await tester.enterText(
        find.byKey(const Key('member-edit-name')),
        'Member After Edit',
      );
      await tester.enterText(
        find.byKey(const Key('member-edit-phone')),
        '01198765432',
      );
      await tester.enterText(
        find.byKey(const Key('member-edit-notes')),
        'Updated profile note',
      );
      await tester.tap(find.byKey(const Key('member-edit-save')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('member-edit-save')), findsNothing);
      expect(refreshCount.value, 1);
      expect(find.text('Member After Edit'), findsOneWidget);
      final after = await fixture.details(memberId);
      expect(after.member.name, 'Member After Edit');
      expect(after.member.phone, '01198765432');
      expect(after.member.notes, 'Updated profile note');
      expect(after.member.memberCode, 'TG-EDIT-000001');
      expect(
        after.subscriptions.map((s) => s.id),
        before.subscriptions.map((s) => s.id),
      );
      expect(
        after.subscriptions.single.finalPriceMinor,
        before.subscriptions.single.finalPriceMinor,
      );
      expect(after.payments.map((p) => p.id), before.payments.map((p) => p.id));
      expect(
        after.payments.single.amountMinor,
        before.payments.single.amountMinor,
      );
      expect(after.freezes, isEmpty);
      expect(after.attendance, isEmpty);

      final auditAfter = await fixture.database
          .select(fixture.database.auditLogs)
          .get();
      final outboxAfter = await fixture.database
          .select(fixture.database.syncOutbox)
          .get();
      expect(auditAfter.length, auditBefore.length + 1);
      expect(outboxAfter.length, outboxBefore.length + 1);
      expect(auditAfter.last.entityId, memberId);
      expect(auditAfter.last.action, 'update');
      expect(outboxAfter.last.operationType, 'member.update');

      await _openMore(tester, memberId);
      await tester.tap(find.text('تعديل بيانات العضو'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('member-edit-name')))
            .controller
            ?.text,
        'Member After Edit',
      );
      await tester.tap(find.byKey(const Key('member-edit-cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('member-edit-name')), findsNothing);
    },
  );

  testWidgets(
    'edit validation, discard confirmation, X, and Escape stay safe',
    (tester) async {
      tester.view.physicalSize = const Size(1100, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = await _Fixture.create();
      addTearDown(fixture.close);
      final memberId = await fixture.createMember();
      final refreshCount = ValueNotifier(0);
      addTearDown(refreshCount.dispose);
      await _pumpMembers(tester, fixture, refreshCount: refreshCount);

      await _openMore(tester, memberId);
      await tester.tap(find.text('تعديل بيانات العضو'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('member-edit-name')), '');
      await tester.tap(find.byKey(const Key('member-edit-save')));
      await tester.pumpAndSettle();
      expect(find.text('الاسم الكامل مطلوب'), findsOneWidget);
      expect(find.byKey(const Key('member-edit-name')), findsOneWidget);
      expect(refreshCount.value, 0);
      expect(
        (await fixture.details(memberId)).member.name,
        'Member Before Edit',
      );

      await tester.enterText(
        find.byKey(const Key('member-edit-name')),
        'Unsaved Name',
      );
      await tester.tap(find.byKey(const Key('member-edit-cancel')));
      await tester.pumpAndSettle();
      expect(find.text('تجاهل التعديلات؟'), findsOneWidget);
      await tester.tap(find.text('متابعة التعديل'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('member-edit-name')), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('تجاهل التعديلات؟'), findsOneWidget);
      await tester.tap(find.text('تجاهل التغييرات'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('member-edit-name')), findsNothing);
      expect(
        (await fixture.details(memberId)).member.name,
        'Member Before Edit',
      );

      await _openMore(tester, memberId);
      await tester.tap(find.text('تعديل بيانات العضو'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('member-edit-phone')),
        '01200000000',
      );
      await tester.tap(find.byKey(const Key('member-edit-close')));
      await tester.pumpAndSettle();
      expect(find.text('تجاهل التعديلات؟'), findsOneWidget);
      await tester.tap(find.text('تجاهل التغييرات'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('member-edit-name')), findsNothing);
      expect((await fixture.details(memberId)).member.phone, '01012345678');
      expect(refreshCount.value, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'database failure rolls back, leaves values available, and allows retry',
    (tester) async {
      tester.view.physicalSize = const Size(1300, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = await _Fixture.create();
      addTearDown(fixture.close);
      final memberId = await fixture.createMember();
      await _pumpMembers(tester, fixture);
      await fixture.database.customStatement('''
      CREATE TRIGGER reject_member_edit_outbox
      BEFORE INSERT ON sync_outbox
      WHEN NEW.operation_type = 'member.update'
      BEGIN SELECT RAISE(ABORT, 'test outbox rejection'); END
    ''');

      await _openMore(tester, memberId);
      await tester.tap(find.text('تعديل بيانات العضو'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('member-edit-name')),
        'Retry After Failure',
      );
      await tester.tap(find.byKey(const Key('member-edit-save')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('member-edit-error')), findsOneWidget);
      expect(find.textContaining('تعذر حفظ بيانات العضو'), findsOneWidget);
      expect(find.byKey(const Key('member-edit-name')), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('member-edit-name')))
            .controller
            ?.text,
        'Retry After Failure',
      );
      expect(
        (await fixture.details(memberId)).member.name,
        'Member Before Edit',
      );
      expect(
        (await fixture.database.select(fixture.database.auditLogs).get()).where(
          (log) => log.entityId == memberId && log.action == 'update',
        ),
        isEmpty,
      );
      expect(
        (await fixture.database.select(fixture.database.syncOutbox).get())
            .where((operation) => operation.operationType == 'member.update'),
        isEmpty,
      );

      await fixture.database.customStatement(
        'DROP TRIGGER reject_member_edit_outbox',
      );
      await tester.tap(find.byKey(const Key('member-edit-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('member-edit-name')), findsNothing);
      expect(
        (await fixture.details(memberId)).member.name,
        'Retry After Failure',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'four quick row actions, selected member dialogs, permissions, and narrow layout',
    (tester) async {
      tester.view.physicalSize = const Size(720, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = await _Fixture.create();
      addTearDown(fixture.close);
      final memberId = await fixture.createMemberWithSubscription();
      await _pumpMembers(tester, fixture, brightness: Brightness.dark);
      final expectedActions = [
        Key('member-renew-$memberId'),
        Key('member-freeze-$memberId'),
        Key('member-details-$memberId'),
        Key('member-more-$memberId'),
      ];
      for (final key in expectedActions) {
        expect(find.byKey(key), findsOneWidget);
      }
      expect(find.byTooltip('تجديد الاشتراك'), findsOneWidget);
      expect(find.byTooltip('تجميد العضوية'), findsOneWidget);
      expect(find.byTooltip('عرض تفاصيل العضو'), findsOneWidget);
      expect(find.byTooltip('المزيد من الإجراءات'), findsOneWidget);

      await tester.ensureVisible(find.byKey(Key('member-renew-$memberId')));
      await tester.tap(find.byKey(Key('member-renew-$memberId')));
      await tester.pumpAndSettle();
      expect(find.text('تجديد الاشتراك'), findsOneWidget);
      expect(find.text('Member Before Edit • TG-EDIT-000001'), findsOneWidget);
      await tester.tap(find.byTooltip('إغلاق'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(Key('member-freeze-$memberId')));
      await tester.tap(find.byKey(Key('member-freeze-$memberId')));
      await tester.pumpAndSettle();
      expect(find.text('تجميد العضوية'), findsOneWidget);
      expect(find.text('المتبقي من فرص التجميد: 3 من 3'), findsOneWidget);
      expect(find.text('Member Before Edit'), findsWidgets);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(Key('member-details-$memberId')));
      await tester.tap(find.byKey(Key('member-details-$memberId')));
      await tester.pumpAndSettle();
      expect(find.text('الاشتراكات'), findsOneWidget);
      expect(find.text('المدفوعات والحساب'), findsOneWidget);
      expect(find.text('التجميد'), findsWidgets);
      expect(find.text('الحضور والانصراف'), findsOneWidget);
      expect(find.text('QR Code'), findsOneWidget);
      await tester.ensureVisible(find.text('QR Code'));
      await tester.tap(find.text('QR Code'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('member-management-qr')),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('المدفوعات والحساب'));
      await tester.tap(find.text('المدفوعات والحساب'));
      await tester.pumpAndSettle();
      expect(find.text('إجمالي المستحقات'), findsOneWidget);
      expect(find.byTooltip('عرض رمز QR'), findsOneWidget);
      await tester.tap(find.byTooltip('إغلاق').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(Key('member-more-$memberId')));
      await tester.pumpAndSettle();
      expect(find.text('عرض سجل العضو والمعاملات'), findsOneWidget);
      expect(find.text('عرض رمز QR'), findsOneWidget);
      expect(find.text('طباعة الاشتراك'), findsOneWidget);
      expect(find.text('تعديل بيانات العضو'), findsOneWidget);
      expect(find.text('تسجيل دفعة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'dark and light Edit Member modal themes render without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(720, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = await _Fixture.create();
      addTearDown(fixture.close);
      final memberId = await fixture.createMember();

      for (final brightness in [Brightness.dark, Brightness.light]) {
        await _pumpMembers(tester, fixture, brightness: brightness);
        await _openMore(tester, memberId);
        await tester.tap(find.text('تعديل بيانات العضو'));
        await tester.pumpAndSettle();
        expect(
          Theme.of(
            tester.element(find.byKey(const Key('member-edit-save'))),
          ).brightness,
          brightness,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('member-edit-cancel')));
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'save cannot be submitted twice while the SQLite update is pending',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = await _Fixture.create();
      addTearDown(fixture.close);
      final memberId = await fixture.createMember();
      final delayed = _DelayedRepository(fixture.database);
      await _pumpMembers(tester, fixture, repository: delayed);
      await _openMore(tester, memberId);
      await tester.tap(find.text('تعديل بيانات العضو'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('member-edit-name')),
        'Single Save',
      );

      await tester.tap(find.byKey(const Key('member-edit-save')));
      await tester.pump();
      final saveButton = tester.widget<FilledButton>(
        find.byKey(const Key('member-edit-save')),
      );
      expect(saveButton.onPressed, isNull);
      expect(find.text('جارٍ الحفظ'), findsOneWidget);
      expect(delayed.updateAttempts, 1);
      delayed.allowUpdate.complete();
      await tester.pumpAndSettle();
      expect(delayed.updateAttempts, 1);
      expect((await fixture.details(memberId)).member.name, 'Single Save');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('unauthorized row menu hides profile and financial mutations', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = await _Fixture.create();
    addTearDown(fixture.close);
    final staff = await fixture.createStaff();
    final memberId = await fixture.createMember();
    await _pumpMembers(
      tester,
      fixture,
      actorId: staff.id,
      canManageFinance: false,
      permissions: staff.permissionCodes,
    );
    await _openMore(tester, memberId);
    expect(find.text('عرض سجل العضو والمعاملات'), findsOneWidget);
    expect(find.text('عرض رمز QR'), findsOneWidget);
    expect(find.text('تعديل بيانات العضو'), findsNothing);
    expect(find.text('تسجيل دفعة'), findsNothing);
    expect(find.text('حذف العضو (قابل للاستعادة)'), findsNothing);
    expect(find.byKey(Key('member-renew-$memberId')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test(
    'file-backed edit survives database restart; authorization and rollback are enforced',
    () async {
      final directory = Directory.systemTemp.createTempSync(
        'top-gym-edit-file-',
      );
      final path =
          '${directory.path}${Platform.pathSeparator}member-edit.sqlite';
      var database = AppDatabase.forTesting(NativeDatabase(File(path)));
      await database.seedApprovedPlans();
      final auth = LocalAuthService(database, iterations: 1000);
      final owner = await auth.createFirstOwner(
        username: 'owner.edit.file',
        displayName: 'Edit Test Owner',
        password: 'edit-file-passphrase',
      );
      final staff = await auth.provisionStaff(
        actor: owner,
        username: 'staff.edit.file',
        displayName: 'Edit Test Staff',
        password: 'edit-staff-passphrase',
        role: StaffRole.staff,
      );
      final repository = GymRepository(database);
      final memberId = await repository.createMember(
        actor: owner.id,
        memberCode: 'TG-FILE-EDIT-0001',
        name: 'File Before Edit',
        phone: '01010000000',
        notes: 'Keep financial history',
        createdAt: DateTime.now().toUtc(),
      );
      final now = DateTime.now().toUtc();
      final today = BusinessClock().cairoDate(now);
      final subscriptionId = await repository.createSubscription(
        memberId: memberId,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        actor: owner.id,
        startDate: today,
        now: now,
        advancePaymentMinor: 10000,
        paymentMethod: PaymentMethod.cash,
        collectedAt: now,
      );
      final beforeSub = await (database.select(
        database.subscriptions,
      )..where((row) => row.id.equals(subscriptionId))).getSingle();
      final beforePayment = await (database.select(
        database.payments,
      )..where((row) => row.subscriptionId.equals(subscriptionId))).getSingle();
      final auditCount =
          (await database.select(database.auditLogs).get()).length;
      final outboxCount =
          (await database.select(database.syncOutbox).get()).length;

      await expectLater(
        repository.updateMember(
          memberId: memberId,
          actor: staff.id,
          name: 'Unauthorized Name',
          phone: '01111111111',
          notes: 'Denied',
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        (await repository.getMemberDetails(
          memberId: memberId,
          actor: owner.id,
        )).member.name,
        'File Before Edit',
      );

      await database.customStatement('''
      CREATE TRIGGER reject_member_edit_outbox
      BEFORE INSERT ON sync_outbox
      WHEN NEW.operation_type = 'member.update'
      BEGIN SELECT RAISE(ABORT, 'forced atomic rollback'); END
    ''');
      await expectLater(
        repository.updateMember(
          memberId: memberId,
          actor: owner.id,
          name: 'Must Roll Back',
          phone: '01222222222',
          notes: 'Must also roll back',
        ),
        throwsA(anything),
      );
      expect(
        (await repository.getMemberDetails(
          memberId: memberId,
          actor: owner.id,
        )).member.name,
        'File Before Edit',
      );
      expect(
        (await database.select(database.auditLogs).get()).length,
        auditCount,
      );
      expect(
        (await database.select(database.syncOutbox).get()).length,
        outboxCount,
      );
      await database.customStatement('DROP TRIGGER reject_member_edit_outbox');

      await repository.updateMember(
        memberId: memberId,
        actor: owner.id,
        name: 'File After Edit',
        phone: '01010000001',
        notes: 'Updated profile only',
      );
      final beforeClose = await repository.getMemberDetails(
        memberId: memberId,
        actor: owner.id,
      );
      expect(beforeClose.subscriptions.single.id, beforeSub.id);
      expect(beforeClose.payments.single.id, beforePayment.id);
      expect(
        (await database.select(database.auditLogs).get()).length,
        auditCount + 1,
      );
      expect(
        (await database.select(database.syncOutbox).get()).length,
        outboxCount + 1,
      );
      await database.close();

      database = AppDatabase.forTesting(NativeDatabase(File(path)));
      final reopenedAuth = LocalAuthService(database, iterations: 1000);
      final reopenedSession = await reopenedAuth.authenticate(
        username: 'owner.edit.file',
        password: 'edit-file-passphrase',
      );
      expect(reopenedSession.id, owner.id);
      final reopened = await GymRepository(
        database,
      ).getMemberDetails(memberId: memberId, actor: reopenedSession.id);
      expect(reopened.member.name, 'File After Edit');
      expect(reopened.member.phone, '01010000001');
      expect(reopened.member.notes, 'Updated profile only');
      expect(reopened.subscriptions.single.id, beforeSub.id);
      expect(reopened.payments.single.id, beforePayment.id);
      await database.close();
      directory.deleteSync(recursive: true);
    },
  );
}

class _Fixture {
  _Fixture(this.database, this.auth, this.owner, this.repository);

  final AppDatabase database;
  final LocalAuthService auth;
  final LocalStaffSession owner;
  final GymRepository repository;

  static Future<_Fixture> create() async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.seedApprovedPlans();
    final auth = LocalAuthService(database, iterations: 1000);
    final owner = await auth.createFirstOwner(
      username: 'owner.member.edit',
      displayName: 'Member Edit Owner',
      password: 'member-edit-passphrase',
    );
    return _Fixture(database, auth, owner, GymRepository(database));
  }

  Future<String> createMember() => repository.createMember(
    actor: owner.id,
    memberCode: 'TG-EDIT-000001',
    name: 'Member Before Edit',
    phone: '01012345678',
    notes: 'Original profile note',
    createdAt: DateTime.now().toUtc(),
  );

  Future<LocalStaffSession> createStaff() => auth.provisionStaff(
    actor: owner,
    username: 'staff.member.edit',
    displayName: 'Member Edit Staff',
    password: 'member-edit-staff-passphrase',
    role: StaffRole.staff,
  );

  Future<String> createMemberWithSubscription() async {
    final memberId = await createMember();
    final now = DateTime.now().toUtc();
    await repository.createSubscription(
      memberId: memberId,
      planCode: 'gym_only',
      membershipTypeCode: 'monthly',
      actor: owner.id,
      startDate: BusinessClock().cairoDate(now),
      now: now,
      advancePaymentMinor: 10000,
      paymentMethod: PaymentMethod.cash,
      collectedAt: now,
    );
    return memberId;
  }

  Future<MemberDetails> details(String memberId) =>
      repository.getMemberDetails(memberId: memberId, actor: owner.id);

  Future<void> close() => database.close();
}

Future<void> _pumpMembers(
  WidgetTester tester,
  _Fixture fixture, {
  ValueNotifier<int>? refreshCount,
  Brightness brightness = Brightness.light,
  String? actorId,
  bool canManageFinance = true,
  Set<String>? permissions,
  GymRepository? repository,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWith((ref) => fixture.database),
        localAuthServiceProvider.overrideWith((ref) => fixture.auth),
        if (repository != null)
          gymRepositoryProvider.overrideWith((ref) => repository),
      ],
      child: MaterialApp(
        theme: buildTopGymTheme(brightness),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: MembersScreen(
              actorId: actorId ?? fixture.owner.id,
              canManageFinance: canManageFinance,
              permissions: permissions ?? fixture.owner.permissionCodes,
              onRefresh: () {
                if (refreshCount != null) refreshCount.value++;
              },
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _DelayedRepository extends GymRepository {
  _DelayedRepository(super.db);

  final allowUpdate = Completer<void>();
  int updateAttempts = 0;

  @override
  Future<void> updateMember({
    required String memberId,
    required String actor,
    required String name,
    required String phone,
    String? notes,
    String? memberCode,
    DateTime? registrationDate,
    String? correctionReason,
    bool photoChanged = false,
    String? photoPath,
    int? photoSizeBytes,
  }) async {
    updateAttempts++;
    await allowUpdate.future;
    return super.updateMember(
      memberId: memberId,
      actor: actor,
      name: name,
      phone: phone,
      notes: notes,
      memberCode: memberCode,
      registrationDate: registrationDate,
      correctionReason: correctionReason,
      photoChanged: photoChanged,
      photoPath: photoPath,
      photoSizeBytes: photoSizeBytes,
    );
  }
}

class _FailingRenewRepository extends GymRepository {
  _FailingRenewRepository(super.db);

  bool failNext = true;

  @override
  Future<String> renew({
    required String memberId,
    required String planCode,
    required String membershipTypeCode,
    required String actor,
    required DateTime renewalDate,
    required DateTime now,
    DateTime? authorizedStartDate,
    bool authorizedDateChange = false,
    int advancePaymentMinor = 0,
    PaymentMethod? paymentMethod,
    DateTime? collectedAt,
    DiscountType? discountType,
    int discountValue = 0,
    bool authorizedDiscount = false,
  }) async {
    if (failNext) {
      failNext = false;
      throw StateError('forced renewal failure');
    }
    return super.renew(
      memberId: memberId,
      planCode: planCode,
      membershipTypeCode: membershipTypeCode,
      actor: actor,
      renewalDate: renewalDate,
      now: now,
      authorizedStartDate: authorizedStartDate,
      authorizedDateChange: authorizedDateChange,
      advancePaymentMinor: advancePaymentMinor,
      paymentMethod: paymentMethod,
      collectedAt: collectedAt,
      discountType: discountType,
      discountValue: discountValue,
      authorizedDiscount: authorizedDiscount,
    );
  }
}

class _FailOnceCancellationRepository extends GymRepository {
  _FailOnceCancellationRepository(super.db);

  bool failNextCancel = false;
  bool failNextRestore = false;

  @override
  Future<void> cancelSubscription({
    required String subscriptionId,
    required String actor,
    required DateTime effectiveAt,
    required String reason,
  }) async {
    if (failNextCancel) {
      failNextCancel = false;
      throw StateError('forced subscription cancellation failure');
    }
    return super.cancelSubscription(
      subscriptionId: subscriptionId,
      actor: actor,
      effectiveAt: effectiveAt,
      reason: reason,
    );
  }

  @override
  Future<void> restoreSubscription({
    required String subscriptionId,
    required String actor,
    required DateTime now,
    required bool authorized,
  }) async {
    if (failNextRestore) {
      failNextRestore = false;
      throw StateError('forced subscription restoration failure');
    }
    return super.restoreSubscription(
      subscriptionId: subscriptionId,
      actor: actor,
      now: now,
      authorized: authorized,
    );
  }
}

Future<void> _openMore(WidgetTester tester, String memberId) async {
  await tester.ensureVisible(find.byKey(Key('member-more-$memberId')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('member-more-$memberId')));
  await tester.pumpAndSettle();
}

String _formatTestDate(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
