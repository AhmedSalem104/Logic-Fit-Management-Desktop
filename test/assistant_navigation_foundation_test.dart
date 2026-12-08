import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/navigation/assistant_action_registry.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/app/navigation/navigation_service.dart';
import 'package:top_gym_app/app/navigation/system_knowledge_registry.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';

void main() {
  group('Local assistant and navigation foundation', () {
    test(
      'every registered application destination has a reviewed screen note',
      () {
        expect(SystemKnowledgeRegistry.uncoveredRoutes, isEmpty);
        expect(
          SystemKnowledgeRegistry.screens.keys.toSet(),
          AppRouteRegistry.routes.map((route) => route.id).toSet(),
        );
        expect(
          AppRouteRegistry.routes.map((route) => route.routeName).toSet(),
          hasLength(AppRouteRegistry.routes.length),
        );
      },
    );

    test('Store module knowledge explains controls and verified rules', () {
      const routes = [
        AppRouteId.storeDashboard,
        AppRouteId.storeProducts,
        AppRouteId.storeSales,
        AppRouteId.storePurchases,
        AppRouteId.storeSuppliers,
        AppRouteId.storeInventory,
        AppRouteId.storeCustomers,
        AppRouteId.storeReturns,
        AppRouteId.storeReports,
      ];
      for (final route in routes) {
        final knowledge = SystemKnowledgeRegistry.forRoute(route)!;
        expect(knowledge.explanation(english: false), contains('الإجراءات:'));
        expect(knowledge.explanation(english: true), contains('Actions:'));
        expect(knowledge.filtersEn, isNotEmpty);
        expect(knowledge.rulesEn, isNotEmpty);
      }
    });

    test('catalog screen knowledge covers fields and validation rules', () {
      for (final route in [
        AppRouteId.packages,
        AppRouteId.membershipTypes,
        AppRouteId.prices,
      ]) {
        final knowledge = SystemKnowledgeRegistry.forRoute(route)!;
        expect(knowledge.sectionsAr, isNotEmpty);
        expect(knowledge.sectionsEn, isNotEmpty);
        expect(knowledge.fieldsAr, isNotEmpty);
        expect(knowledge.fieldsEn, isNotEmpty);
        expect(knowledge.actionsAr, isNotEmpty);
        expect(knowledge.actionsEn, isNotEmpty);
        expect(knowledge.filtersAr, isNotEmpty);
        expect(knowledge.filtersEn, isNotEmpty);
        expect(knowledge.rulesAr, isNotEmpty);
        expect(knowledge.rulesEn, isNotEmpty);
        expect(knowledge.permissionsAr, isNotEmpty);
        expect(knowledge.permissionsEn, isNotEmpty);
        expect(
          knowledge.explanation(english: true),
          contains('Important rules:'),
        );
        expect(knowledge.explanation(english: true), contains('Access:'));
      }
      expect(
        SystemKnowledgeRegistry.forRoute(AppRouteId.membershipTypes)!.rulesEn,
        contains('1 to 120'),
      );
      expect(
        SystemKnowledgeRegistry.forRoute(AppRouteId.prices)!.rulesEn,
        contains('successor'),
      );
      expect(
        SystemKnowledgeRegistry.forRoute(AppRouteId.packages)!.permissionsEn,
        contains('packages.deleteArchive'),
      );
      expect(
        SystemKnowledgeRegistry.forRoute(AppRouteId.packages)!.sectionsEn,
        contains('detail dialog'),
      );
      expect(
        SystemKnowledgeRegistry.forRoute(
          AppRouteId.membershipTypes,
        )!.permissionsEn,
        contains('membershipTypes.status'),
      );
      expect(
        SystemKnowledgeRegistry.forRoute(AppRouteId.prices)!.permissionsEn,
        contains('prices.create'),
      );
      expect(
        SystemKnowledgeRegistry.forRoute(AppRouteId.prices)!.sectionsEn,
        contains('missing-price creation'),
      );
      expect(
        SystemKnowledgeRegistry.forRoute(
          AppRouteId.membershipTypes,
        )!.sectionsEn,
        contains('archive confirmation'),
      );
      final sessions = SystemKnowledgeRegistry.forRoute(AppRouteId.sessions)!;
      expect(sessions.relatedWorkflow, 'sessions.price.configure');
      expect(sessions.permissionsEn, contains('sessions.prices.manage'));
      expect(sessions.rulesEn, contains('default price must be active'));
    });

    test('member knowledge reflects current operations and rules', () {
      final members = SystemKnowledgeRegistry.forRoute(AppRouteId.members)!;
      expect(members.sectionsEn, contains('QR tab'));
      expect(members.sectionsEn, contains('members.qr permission'));
      expect(members.fieldsEn, contains('requires a reason'));
      expect(members.actionsEn, contains('record a payment'));
      expect(members.permissionsEn, contains('members.refund'));
      expect(
        members.permissionsEn,
        contains('QR visibility/printing requires members.qr'),
      );
      expect(
        members.permissionsEn,
        contains('membership printing requires members.print'),
      );
      expect(members.filtersEn, contains('unassigned'));
      expect(
        members.rulesEn,
        contains('creates the member profile and priced subscription'),
      );
      expect(members.rulesEn, contains('branch-scoped'));
    });

    test(
      'subscription guidance documents effective actions and real rules',
      () {
        final knowledge = SystemKnowledgeRegistry.forRoute(
          AppRouteId.activeSubscriptions,
        )!;
        expect(knowledge.relatedWorkflow, 'member.subscription.renew');
        expect(
          knowledge.permissionsEn,
          contains('route.activeSubscriptions.view'),
        );
        expect(
          knowledge.permissionsEn,
          contains('individually permission-gated'),
        );
        expect(knowledge.rulesEn, contains('lifetime limit of three'));
        expect(
          knowledge.rulesEn,
          contains('does not automatically extend expiry'),
        );
        expect(knowledge.filtersEn, contains('active filter'));
        expect(knowledge.aliasesAr, contains('اللي اشتراكهم ساري'));
        expect(
          knowledge.explanation(english: true),
          contains('Important rules:'),
        );
      },
    );

    test('program workflows span the actual editor stages and save result', () {
      for (final (workflowId, prefix, expectedStages) in [
        ('workout.plan.create', 'workout', 3),
        ('nutrition.plan.create', 'nutrition', 5),
      ]) {
        final workflow = GuidedWorkflowRegistry.workflows.firstWhere(
          (item) => item.id == workflowId,
        );
        expect(workflow.steps.first.targetId, 'program.$prefix.create');
        expect(workflow.steps.last.targetId, 'program.$prefix.save');
        expect(
          workflow.steps.last.requiredCompletionEvent,
          '$prefix.plan.create.saved',
        );
        expect(
          workflow.steps
              .where(
                (step) =>
                    step.targetId?.startsWith('program.$prefix.stage.') ??
                    false,
              )
              .length,
          expectedStages,
        );
        expect(
          workflow.requiredPermissions,
          contains(workflow.requiredPermission),
        );

        final session = GuidedWorkflowSession()..start(workflow);
        expect(
          session.step?.requiredCompletionEvent,
          '$prefix.plan.create.opened',
        );
        expect(session.completeEvent('$prefix.plan.create.opened'), isTrue);
        for (final step
            in workflow.steps.skip(1).take(workflow.steps.length - 2)) {
          expect(session.step?.id, step.id);
          expect(session.step?.targetId, step.targetId);
          final event = step.requiredCompletionEvent;
          if (event == null) {
            expect(session.advanceEducationalStep(), isTrue);
          } else {
            expect(session.canAdvance, isFalse);
            expect(session.completeEvent(event), isTrue);
          }
        }
        expect(session.step?.targetId, 'program.$prefix.save');
        expect(session.canAdvance, isFalse);
        expect(session.completeEvent('$prefix.plan.create.saved'), isTrue);
        expect(session.completed, isTrue);
        session.dispose();
      }
    });

    test('program edit guides require view and edit and finish on save', () {
      for (final (
            workflowId,
            actionId,
            prefix,
            permission,
            viewPermission,
            stages,
            arabicRequest,
          )
          in [
            (
              'workout.plan.edit',
              'workoutPlans.edit.open',
              'workout',
              AppPermissionCatalog.workoutPlansEdit,
              AppPermissionCatalog.workoutPlansView,
              3,
              'عايز أعدل خطة تدريب',
            ),
            (
              'nutrition.plan.edit',
              'nutritionPlans.edit.open',
              'nutrition',
              AppPermissionCatalog.nutritionPlansEdit,
              AppPermissionCatalog.nutritionPlansView,
              6,
              'عايز أعدل نظام غذائي',
            ),
          ]) {
        final permissions = {permission, viewPermission};
        final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
          (item) => item.id == workflowId,
        );
        expect(workflow.requiredPermissions, permissions);
        expect(
          GuidedWorkflowRegistry.matchRequest(arabicRequest, permissions)?.id,
          workflowId,
        );
        expect(
          workflow.steps.first.targetId,
          workflowId.endsWith('.pdf')
              ? 'program.$prefix.management.list'
              : 'program.$prefix.plans.search',
        );
        expect(
          workflow.steps.first.requiredCompletionEvent,
          '$workflowId.selected',
        );
        expect(workflow.steps.last.targetId, 'program.$prefix.save');
        expect(
          workflow.steps.last.requiredCompletionEvent,
          '$workflowId.saved',
        );

        Future<void> handler() async {}
        expect(
          AssistantActionRegistry.available(
            permissions: permissions,
            handlers: {actionId: handler},
          ).map((action) => action.id),
          contains(actionId),
        );
        for (final missing in [
          permissions.difference({permission}),
          permissions.difference({viewPermission}),
        ]) {
          expect(
            AssistantActionRegistry.available(
              permissions: missing,
              handlers: {actionId: handler},
            ).map((action) => action.id),
            isNot(contains(actionId)),
          );
          expect(
            GuidedWorkflowRegistry.matchRequest(arabicRequest, missing),
            isNull,
          );
        }

        final session = GuidedWorkflowSession()..start(workflow);
        expect(session.step?.targetId, 'program.$prefix.plans.search');
        expect(session.completeEvent('$workflowId.selected'), isTrue);
        for (var index = 0; index < stages; index++) {
          expect(session.step?.targetId, 'program.$prefix.stage.$index');
          expect(session.advanceEducationalStep(), isTrue);
        }
        expect(session.step?.targetId, 'program.$prefix.save');
        expect(session.completed, isFalse);
        expect(session.completeEvent('$workflowId.saved'), isTrue);
        expect(session.completed, isTrue);
        session.dispose();
      }
    });

    test('program status archive and PDF guides enforce exact permissions', () {
      for (final (
            prefix,
            actionId,
            workflowId,
            viewPermission,
            operationPermission,
            request,
            terminalEvent,
          )
          in [
            (
              'workout',
              'workoutPlans.status.open',
              'workout.plan.status',
              AppPermissionCatalog.workoutPlansView,
              AppPermissionCatalog.workoutPlansEdit,
              'تفعيل برنامج التدريب',
              'workout.plan.status.saved',
            ),
            (
              'nutrition',
              'nutritionPlans.status.open',
              'nutrition.plan.status',
              AppPermissionCatalog.nutritionPlansView,
              AppPermissionCatalog.nutritionPlansEdit,
              'تفعيل البرنامج الغذائي',
              'nutrition.plan.status.saved',
            ),
            (
              'workout',
              'workoutPlans.archive.open',
              'workout.plan.archive',
              AppPermissionCatalog.workoutPlansView,
              AppPermissionCatalog.workoutPlansArchive,
              'أرشفة خطة تدريب',
              'workout.plan.archive.archived',
            ),
            (
              'nutrition',
              'nutritionPlans.archive.open',
              'nutrition.plan.archive',
              AppPermissionCatalog.nutritionPlansView,
              AppPermissionCatalog.nutritionPlansArchive,
              'أرشفة خطة غذائية',
              'nutrition.plan.archive.archived',
            ),
            (
              'workout',
              'workoutPlans.pdf.open',
              'workout.plan.pdf',
              AppPermissionCatalog.workoutPlansView,
              AppPermissionCatalog.workoutPlansPrint,
              'تصدير PDF تدريب',
              'workout.plan.pdf.exported',
            ),
            (
              'nutrition',
              'nutritionPlans.pdf.open',
              'nutrition.plan.pdf',
              AppPermissionCatalog.nutritionPlansView,
              AppPermissionCatalog.nutritionPlansPrint,
              'تصدير PDF غذائي',
              'nutrition.plan.pdf.exported',
            ),
          ]) {
        final route = prefix == 'workout'
            ? AppRouteId.workoutPlans
            : AppRouteId.nutritionPlans;
        final permissions = {viewPermission, operationPermission};
        final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
          (item) => item.id == workflowId,
        );
        final definition = AssistantActionRegistry.definitions.singleWhere(
          (item) => item.id == actionId,
        );
        expect(workflow.requiredPermissions, permissions);
        expect(definition.requiredPermissions, permissions);
        expect(
          GuidedWorkflowRegistry.matchRequest(request, permissions)?.id,
          workflowId,
        );
        expect(
          GuidedWorkflowRegistry.matchRequest(request, {viewPermission}),
          isNull,
        );
        expect(
          GuidedWorkflowRegistry.matchRequest(request, {operationPermission}),
          isNull,
        );

        Future<void> handler() async {}
        expect(
          AssistantActionRegistry.available(
            permissions: permissions,
            handlers: {actionId: handler},
          ).map((entry) => entry.id),
          contains(actionId),
        );
        expect(
          AssistantActionRegistry.available(
            permissions: {viewPermission},
            handlers: {actionId: handler},
          ).map((entry) => entry.id),
          isNot(contains(actionId)),
        );
        expect(workflow.steps.first.route, route);
        expect(
          workflow.steps.first.targetId,
          workflowId.endsWith('.pdf')
              ? 'program.$prefix.management.list'
              : 'program.$prefix.plans.search',
        );
        expect(
          workflow.steps.any(
            (step) => step.targetId == 'program.$prefix.management.list',
          ),
          isTrue,
        );

        final session = GuidedWorkflowSession()..start(workflow);
        if (workflowId.endsWith('.status') || workflowId.endsWith('.archive')) {
          expect(session.advanceEducationalStep(), isTrue);
          expect(session.step?.targetId, 'program.$prefix.management.list');
          expect(session.completed, isFalse);
          expect(session.completeEvent(terminalEvent), isTrue);
        } else {
          expect(session.step?.requiredCompletionEvent, '$workflowId.opened');
          expect(session.completeEvent('$workflowId.opened'), isTrue);
          expect(session.step?.targetId, 'program.$prefix.pdf.preview');
          expect(session.advanceEducationalStep(), isTrue);
          expect(session.step?.targetId, 'program.$prefix.pdf.actions');
          expect(session.completed, isFalse);
          expect(session.completeEvent(terminalEvent), isTrue);
        }
        expect(session.completed, isTrue);
        session.dispose();
      }
    });

    test(
      'subscription quick actions require specific effective permissions',
      () {
        final actions = AssistantActionRegistry.available(
          permissions: {
            AppPermissionCatalog.membersView,
            AppPermissionCatalog.membersFreeze,
          },
          handlers: {
            for (final id in [
              'subscription.freeze.open',
              'subscription.unfreeze.open',
              'subscription.cancel.open',
              'subscription.restore.open',
            ])
              id: () async {},
          },
        );
        expect(
          actions.map((action) => action.id),
          containsAll([
            'subscription.freeze.open',
            'subscription.unfreeze.open',
          ]),
        );
        expect(
          actions.map((action) => action.id),
          isNot(contains('subscription.cancel.open')),
        );
        expect(
          actions.map((action) => action.id),
          isNot(contains('subscription.restore.open')),
        );
      },
    );

    test('program knowledge covers editor stages and protected exports', () {
      final workout = SystemKnowledgeRegistry.forRoute(
        AppRouteId.workoutPlans,
      )!;
      expect(workout.relatedWorkflow, 'workout.plan.create');
      expect(workout.sectionsEn, contains('weekly schedule'));
      expect(workout.fieldsEn, contains('repetitions'));
      expect(workout.permissionsEn, contains('workoutPlans.print'));
      expect(workout.actionsEn, contains('archive it after confirmation'));
      expect(workout.actionsEn, contains('change its status'));
      final nutrition = SystemKnowledgeRegistry.forRoute(
        AppRouteId.nutritionPlans,
      )!;
      expect(nutrition.relatedWorkflow, 'nutrition.plan.create');
      expect(nutrition.sectionsEn, contains('energy calculation'));
      expect(nutrition.fieldsEn, contains('BMR method'));
      expect(nutrition.rulesEn, contains('above the target'));
      expect(nutrition.actionsEn, contains('archive after confirmation'));
      expect(nutrition.actionsEn, contains('save, or print a PDF'));
      final users = SystemKnowledgeRegistry.forRoute(AppRouteId.usersAccess)!;
      expect(users.sectionsEn, contains('Accounts, roles, and audit tabs'));
      expect(users.fieldsEn, contains('role label alone'));
      expect(users.relatedWorkflow, 'employee.account.create');
    });

    test('employee guidance and quick action require owner-only access', () {
      final ownerPermissions = {AppPermissionCatalog.usersView};
      final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
        (item) => item.id == 'employee.account.create',
      );
      expect(workflow.requiredPermissions, ownerPermissions);
      expect(
        GuidedWorkflowRegistry.matchRequest(
          'عايز أضيف موظف',
          ownerPermissions,
        )?.id,
        'employee.account.create',
      );
      expect(
        GuidedWorkflowRegistry.matchRequest('add an employee', const {})?.id,
        isNull,
      );
      Future<void> handler() async {}
      expect(
        AssistantActionRegistry.available(
          permissions: ownerPermissions,
          handlers: {'employee.create.open': handler},
        ).map((action) => action.id),
        contains('employee.create.open'),
      );
      expect(
        AssistantActionRegistry.available(
          permissions: const {},
          handlers: {'employee.create.open': handler},
        ).map((action) => action.id),
        isNot(contains('employee.create.open')),
      );
    });

    test(
      'permission review guidance requires view and permission management',
      () {
        final allRequired = {
          AppPermissionCatalog.usersView,
          'users.permissions.manage',
        };
        final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
          (item) => item.id == 'employee.permissions.update',
        );
        expect(workflow.requiredPermissions, allRequired);
        expect(
          GuidedWorkflowRegistry.matchRequest(
            'عايز أعدل صلاحيات موظف',
            allRequired,
          )?.id,
          workflow.id,
        );
        Future<void> handler() async {}
        expect(
          AssistantActionRegistry.available(
            permissions: allRequired,
            handlers: {'employee.permissions.manage.open': handler},
          ).map((action) => action.id),
          contains('employee.permissions.manage.open'),
        );
        for (final incomplete in [
          {AppPermissionCatalog.usersView},
          {'users.permissions.manage'},
        ]) {
          expect(
            AssistantActionRegistry.available(
              permissions: incomplete,
              handlers: {'employee.permissions.manage.open': handler},
            ).map((action) => action.id),
            isNot(contains('employee.permissions.manage.open')),
          );
        }
      },
    );

    test('program requests match Egyptian Arabic and English aliases', () {
      final nutritionPermissions = {
        AppPermissionCatalog.nutritionPlansView,
        AppPermissionCatalog.nutritionPlansCreate,
      };
      final workoutPermissions = {
        AppPermissionCatalog.workoutPlansView,
        AppPermissionCatalog.workoutPlansCreate,
      };
      expect(
        GuidedWorkflowRegistry.matchRequest(
          'عايز أعمل نظام غذائي',
          nutritionPermissions,
        )?.id,
        'nutrition.plan.create',
      );
      expect(
        GuidedWorkflowRegistry.matchRequest(
          'Create a workout plan',
          workoutPermissions,
        )?.id,
        'workout.plan.create',
      );
      expect(
        GuidedWorkflowRegistry.matchRequest(
          'عايز أعمل نظام غذائي',
          workoutPermissions,
        ),
        isNull,
      );
    });

    test(
      'expense knowledge documents fields, filters, outcomes, and access',
      () {
        final expenses = SystemKnowledgeRegistry.forRoute(AppRouteId.expenses)!;
        expect(expenses.fieldsEn, contains('180 characters'));
        expect(expenses.fieldsEn, contains('240 characters'));
        expect(expenses.actionsEn, contains('edit an active expense'));
        expect(expenses.actionsEn, contains('void it with a reason'));
        expect(expenses.permissionsEn, contains('expenses.void'));
        expect(expenses.filtersEn, contains('five-record pages'));
        expect(expenses.rulesEn, contains('branch-scoped'));
        expect(expenses.rulesEn, contains('retains the record'));
      },
    );

    test(
      'local intent classifier recognizes Arabic, Egyptian Arabic and English',
      () {
        const navigation = NavigationService();
        expect(
          navigation.classify(
            '\u0639\u0627\u064a\u0632 \u0623\u0636\u064a\u0641 \u0639\u0636\u0648',
          ),
          AssistantIntentKind.createMember,
        );
        expect(
          navigation.classify(
            '\u0645\u062d\u062a\u0627\u062c \u0627\u0636\u064a\u0641 \u0645\u0635\u0631\u0648\u0641',
          ),
          AssistantIntentKind.createExpense,
        );
        expect(
          navigation.classify('Explain this screen'),
          AssistantIntentKind.explainScreen,
        );
        expect(
          navigation.classify('SQLite UNIQUE constraint'),
          AssistantIntentKind.diagnoseError,
        );
        expect(
          navigation.classify('\u0633\u062c\u0644 \u062d\u0636\u0648\u0631'),
          AssistantIntentKind.recordAttendance,
        );
        expect(
          navigation.classify('Record member check-in'),
          AssistantIntentKind.recordAttendance,
        );
        expect(
          navigation.classify(
            '\u062a\u0633\u062c\u064a\u0644 \u0627\u0646\u0635\u0631\u0627\u0641',
          ),
          AssistantIntentKind.recordCheckout,
        );
        expect(
          navigation.classify('Record member check-out'),
          AssistantIntentKind.recordCheckout,
        );
        expect(
          navigation.classify('\u0623\u0636\u064a\u0641 \u062d\u0635\u0629'),
          AssistantIntentKind.createSession,
        );
        expect(
          navigation.classify('Add session'),
          AssistantIntentKind.createSession,
        );
      },
    );

    test(
      'write-capable quick actions require all effective permission codes',
      () {
        final handlers = <String, Future<void> Function()>{
          'member.create.form': () async {},
          'expense.create.form': () async {},
        };
        expect(
          AssistantActionRegistry.available(
            permissions: {AppPermissionCatalog.membersCreate},
            handlers: handlers,
          ),
          isEmpty,
        );
        final incompleteActions = AssistantActionRegistry.available(
          permissions: {
            AppPermissionCatalog.membersCreate,
            'dashboard.addMember',
            AppPermissionCatalog.expensesCreate,
          },
          handlers: handlers,
        );
        expect(incompleteActions, isEmpty);
        final actions = AssistantActionRegistry.available(
          permissions: {
            AppPermissionCatalog.membersCreate,
            AppPermissionCatalog.subscriptionCreate,
            'dashboard.addMember',
            AppPermissionCatalog.expensesView,
            AppPermissionCatalog.expensesCreate,
          },
          handlers: handlers,
        );
        expect(actions.map((action) => action.id).toSet(), {
          'member.create.form',
          'expense.create.form',
        });
      },
    );

    test('Store Quick Create exposes only existing permissioned forms', () {
      const ids = {
        'store.product.create.form',
        'store.customer.create.form',
        'store.supplier.create.form',
        'store.sale.create.form',
        'store.purchase.create.form',
        'store.returns.open',
      };
      final definitions = AssistantActionRegistry.definitions
          .where((definition) => ids.contains(definition.id))
          .toList();
      expect(definitions, hasLength(ids.length));
      expect(definitions.map((definition) => definition.id).toSet(), ids);
      expect(
        definitions.every(
          (definition) =>
              definition.risk != AssistantActionRisk.changesData &&
              definition.requiredPermissions.isNotEmpty,
        ),
        isTrue,
      );

      final handlers = {
        for (final definition in definitions) definition.id: () async {},
      };
      final allPermissions = definitions
          .expand((definition) => definition.requiredPermissions)
          .toSet();
      expect(
        AssistantActionRegistry.available(
          permissions: allPermissions,
          handlers: handlers,
        ).map((action) => action.id).toSet(),
        ids,
      );
      expect(
        AssistantActionRegistry.available(
          permissions: const {},
          handlers: handlers,
        ),
        isEmpty,
      );
    });

    test(
      'session-price guidance entry requires both read and manage access',
      () {
        const actionId = 'sessions.price.configure.open';
        final definition = AssistantActionRegistry.definitions.singleWhere(
          (entry) => entry.id == actionId,
        );
        expect(definition.risk, AssistantActionRisk.navigation);
        expect(definition.requiredPermissions, {
          AppPermissionCatalog.sessionsView,
          AppPermissionCatalog.sessionsPriceManage,
        });
        final handlers = {actionId: () async {}};
        final fullPermissions = definition.requiredPermissions;
        expect(
          AssistantActionRegistry.available(
            permissions: fullPermissions,
            handlers: handlers,
          ).map((action) => action.id),
          contains(actionId),
        );
        expect(
          AssistantActionRegistry.available(
            permissions: fullPermissions.difference({
              AppPermissionCatalog.sessionsPriceManage,
            }),
            handlers: handlers,
          ).map((action) => action.id),
          isNot(contains(actionId)),
        );
        expect(
          AssistantActionRegistry.available(
            permissions: fullPermissions,
            handlers: const {},
          ).map((action) => action.id),
          isNot(contains(actionId)),
        );
      },
    );

    test('Catalog Quick Create is gated by route and create permissions', () {
      const ids = {
        'catalog.package.create.form',
        'catalog.membershipType.create.form',
        'catalog.price.create.form',
      };
      final definitions = AssistantActionRegistry.definitions
          .where((definition) => ids.contains(definition.id))
          .toList();
      expect(definitions, hasLength(3));
      final handlers = {
        for (final definition in definitions) definition.id: () async {},
      };
      final allPermissions = definitions
          .expand((definition) => definition.requiredPermissions)
          .toSet();
      expect(
        AssistantActionRegistry.available(
          permissions: allPermissions,
          handlers: handlers,
        ).map((action) => action.id).toSet(),
        ids,
      );
      expect(
        AssistantActionRegistry.available(
          permissions: allPermissions.difference({
            AppPermissionCatalog.pricesCreate,
          }),
          handlers: handlers,
        ).map((action) => action.id),
        isNot(contains('catalog.price.create.form')),
      );
    });

    test('Catalog assistant actions resolve to their authorized workflows', () {
      final definitions = AssistantActionRegistry.definitions
          .where(
            (definition) =>
                definition.id.startsWith('catalog.') &&
                definition.workflowId != null,
          )
          .toList();
      expect(definitions, hasLength(12));

      for (final definition in definitions) {
        final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
          (entry) => entry.id == definition.workflowId,
          orElse: () => throw TestFailure(
            'Missing workflow ${definition.workflowId} for ${definition.id}',
          ),
        );
        final route = switch (definition.id.split('.')[1]) {
          'package' => AppRouteId.packages,
          'membershipType' => AppRouteId.membershipTypes,
          'price' => AppRouteId.prices,
          _ => throw TestFailure('Unexpected catalog action ${definition.id}'),
        };
        expect(
          workflow.steps.every((step) => step.route == route),
          isTrue,
          reason: '${definition.id} must guide on its actual destination',
        );
        expect(
          definition.requiredPermissions,
          containsAll(workflow.requiredPermissions),
          reason:
              '${definition.id} must enforce every permission required by its guide',
        );
      }
    });

    test(
      'Catalog edit/status/archive actions require combined permissions',
      () {
        const ids = {
          'catalog.package.edit.open',
          'catalog.package.status.open',
          'catalog.package.archive.open',
          'catalog.membershipType.edit.open',
          'catalog.membershipType.status.open',
          'catalog.membershipType.archive.open',
          'catalog.price.edit.open',
          'catalog.price.status.open',
          'catalog.price.archive.open',
        };
        final definitions = AssistantActionRegistry.definitions
            .where((definition) => ids.contains(definition.id))
            .toList();
        expect(definitions, hasLength(ids.length));
        expect(definitions.map((definition) => definition.id).toSet(), ids);
        expect(
          definitions.every(
            (definition) => definition.risk == AssistantActionRisk.navigation,
          ),
          isTrue,
        );
        final handlers = {
          for (final definition in definitions) definition.id: () async {},
        };
        final permissions = definitions
            .expand((definition) => definition.requiredPermissions)
            .toSet();
        expect(
          AssistantActionRegistry.available(
            permissions: permissions,
            handlers: handlers,
          ).map((action) => action.id).toSet(),
          ids,
        );
        for (final definition in definitions) {
          final routePermission = switch (definition.id.split('.')[1]) {
            'package' => AppPermissionCatalog.packagesView,
            'membershipType' => AppPermissionCatalog.membershipTypesView,
            'price' => AppPermissionCatalog.pricesView,
            _ => throw StateError('Unexpected catalog action ID.'),
          };
          expect(definition.requiredPermissions, contains(routePermission));
          for (final permission in definition.requiredPermissions) {
            expect(
              AssistantActionRegistry.available(
                permissions: permissions.difference({permission}),
                handlers: handlers,
              ).map((action) => action.id),
              isNot(contains(definition.id)),
            );
          }
        }
      },
    );

    test(
      'Catalog guides use verified routes and only successful action events',
      () {
        const permissions = {
          AppPermissionCatalog.packagesView,
          AppPermissionCatalog.packagesCreate,
          AppPermissionCatalog.packagesEdit,
          AppPermissionCatalog.packagesStatus,
          AppPermissionCatalog.packagesDeleteArchive,
        };
        final packageCreate = GuidedWorkflowRegistry.workflows.singleWhere(
          (workflow) => workflow.id == 'catalog.package.create',
        );
        expect(
          GuidedWorkflowRegistry.availableFor(
            permissions,
          ).map((workflow) => workflow.id),
          contains(packageCreate.id),
        );
        expect(
          GuidedWorkflowRegistry.matchRequest(
            'Please create package',
            permissions,
          )?.id,
          'catalog.package.create',
        );
        expect(
          GuidedWorkflowRegistry.matchRequest(
            'Please create package',
            const {},
          )?.id,
          isNull,
        );
        expect(packageCreate.steps.map((step) => step.route).toSet(), {
          AppRouteId.packages,
        });
        final session = GuidedWorkflowSession()..start(packageCreate);
        expect(
          session.completeEvent('catalog.package.create.form.open'),
          isTrue,
        );
        expect(session.step?.targetId, 'catalog.package.name');
        expect(
          session.completeEvent('catalog.package.create.field.name.valid'),
          isTrue,
        );
        expect(session.step?.targetId, 'catalog.package.code');
        expect(
          session.completeEvent('catalog.package.create.field.code.valid'),
          isTrue,
        );
        expect(session.completed, isFalse);
        expect(session.advanceEducationalStep(), isTrue);
        expect(session.completed, isFalse);
        expect(session.completeEvent('catalog.package.create.saved'), isTrue);
        expect(session.completed, isTrue);
        session.dispose();

        final archive = GuidedWorkflowRegistry.workflows.singleWhere(
          (workflow) => workflow.id == 'catalog.package.archive',
        );
        expect(
          GuidedWorkflowRegistry.availableFor(
            permissions,
          ).map((workflow) => workflow.id),
          contains(archive.id),
        );
        expect(
          GuidedWorkflowRegistry.availableFor(
            permissions.difference({
              AppPermissionCatalog.packagesDeleteArchive,
            }),
          ).map((workflow) => workflow.id),
          isNot(contains(archive.id)),
        );
        final archiveSession = GuidedWorkflowSession()..start(archive);
        expect(
          archiveSession.completeEvent('catalog.package.archive.saved'),
          isTrue,
        );
        expect(archiveSession.completed, isTrue);
        archiveSession.dispose();
      },
    );

    test('member guide requires a real save event to complete', () {
      final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
        (entry) => entry.id == 'member.registration',
      );
      expect(
        workflow.requiredPermissions,
        containsAll({
          AppPermissionCatalog.membersCreate,
          AppPermissionCatalog.subscriptionCreate,
        }),
      );
      expect(
        GuidedWorkflowRegistry.availableFor({
          AppPermissionCatalog.membersCreate,
        }).map((entry) => entry.id),
        isNot(contains(workflow.id)),
      );
      final session = GuidedWorkflowSession()..start(workflow);
      expect(session.completeEvent('member.registration.open'), isTrue);
      expect(session.completed, isFalse);
      expect(
        session.completeEvent('member.registration.field.name.valid'),
        isTrue,
      );
      expect(
        session.completeEvent('member.registration.field.phone.valid'),
        isTrue,
      );
      expect(session.step?.targetId, 'member.registration.package');
      expect(
        session.completeEvent('member.registration.field.package.valid'),
        isTrue,
      );
      expect(session.step?.targetId, 'member.registration.type');
      expect(
        session.completeEvent('member.registration.field.type.valid'),
        isTrue,
      );
      expect(session.advanceEducationalStep(), isTrue);
      expect(session.completed, isFalse);
      expect(session.completeEvent('member.registration.saved'), isTrue);
      expect(session.completed, isTrue);
      session.dispose();
    });

    test(
      'restored guide is paused and cannot reuse pre-restart completion events',
      () {
        final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
          (entry) => entry.id == 'member.registration',
        );
        final session = GuidedWorkflowSession();
        expect(session.restorePaused(workflow, 2), isTrue);
        expect(session.workflow?.id, workflow.id);
        expect(session.stepIndex, 2);
        expect(session.paused, isTrue);
        expect(session.active, isFalse);
        expect(session.canAdvance, isFalse);
        session.resume();
        expect(session.active, isTrue);
        expect(session.canAdvance, isFalse);
        expect(session.restorePaused(workflow, workflow.steps.length), isFalse);
        session.dispose();
      },
    );

    test('renew and freeze guides require successful business outcomes', () {
      final renew = GuidedWorkflowSession()
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (entry) => entry.id == 'member.subscription.renew',
          ),
        );
      expect(renew.completeEvent('member.subscription.renew.open'), isTrue);
      expect(
        renew.completeEvent('member.subscription.renew.field.package.valid'),
        isTrue,
      );
      expect(
        renew.completeEvent('member.subscription.renew.field.type.valid'),
        isTrue,
      );
      expect(renew.advanceEducationalStep(), isTrue);
      expect(renew.completed, isFalse);
      expect(renew.completeEvent('member.subscription.renew.saved'), isTrue);
      expect(renew.completed, isTrue);
      renew.dispose();

      final freeze = GuidedWorkflowSession()
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (entry) => entry.id == 'member.subscription.freeze',
          ),
        );
      expect(freeze.completeEvent('member.subscription.freeze.open'), isTrue);
      expect(freeze.advanceEducationalStep(), isTrue);
      expect(freeze.advanceEducationalStep(), isTrue);
      expect(freeze.completed, isFalse);
      expect(freeze.completeEvent('member.subscription.freeze.saved'), isTrue);
      expect(freeze.completed, isTrue);
      freeze.dispose();
    });

    test('cancel and restore guides wait for valid input and real saves', () {
      final cancel = GuidedWorkflowSession()
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (entry) => entry.id == 'member.subscription.cancel',
          ),
        );
      expect(cancel.completeEvent('member.subscription.cancel.open'), isTrue);
      expect(cancel.step?.targetId, 'member.subscription.cancel.reason');
      expect(cancel.advanceEducationalStep(), isFalse);
      expect(
        cancel.completeEvent('member.subscription.cancel.reason.valid'),
        isTrue,
      );
      expect(cancel.step?.targetId, 'member.subscription.cancel.confirm');
      expect(cancel.completed, isFalse);
      expect(cancel.completeEvent('member.subscription.cancel.saved'), isTrue);
      expect(cancel.completed, isTrue);
      cancel.dispose();

      final restore = GuidedWorkflowSession()
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (entry) => entry.id == 'member.subscription.restore',
          ),
        );
      expect(restore.completeEvent('member.subscription.restore.open'), isTrue);
      expect(restore.completed, isFalse);
      expect(
        restore.completeEvent('member.subscription.restore.saved'),
        isTrue,
      );
      expect(restore.completed, isTrue);
      restore.dispose();
    });

    test('refund guide requires valid amount, reason and saved result', () {
      final session = GuidedWorkflowSession()
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (entry) => entry.id == 'member.payment.refund',
          ),
        );
      expect(
        session.completeEvent('member.payment.refund.member.open'),
        isTrue,
      );
      expect(session.completeEvent('member.payment.refund.open'), isTrue);
      expect(session.step?.targetId, 'member.finance.refund.amount');
      expect(session.advanceEducationalStep(), isFalse);
      expect(
        session.completeEvent('member.payment.refund.field.amount.valid'),
        isTrue,
      );
      expect(session.step?.targetId, 'member.finance.refund.reason');
      expect(
        session.completeEvent('member.payment.refund.field.reason.valid'),
        isTrue,
      );
      expect(session.step?.targetId, 'member.finance.refund.submit');
      expect(session.completed, isFalse);
      expect(session.completeEvent('member.payment.refund.saved'), isTrue);
      expect(session.completed, isTrue);
      session.dispose();
    });

    test('payment guide requires subscription, amount and repository save', () {
      final session = GuidedWorkflowSession()
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (entry) => entry.id == 'member.payment.record',
          ),
        );
      expect(session.completeEvent('member.payment.record.open'), isTrue);
      expect(session.step?.targetId, 'member.payment.subscription.selector');
      expect(
        session.completeEvent('member.payment.record.subscription.selected'),
        isTrue,
      );
      expect(session.step?.targetId, 'member.finance.payment.amount');
      expect(session.advanceEducationalStep(), isFalse);
      expect(
        session.completeEvent('member.payment.record.field.amount.valid'),
        isTrue,
      );
      expect(session.step?.targetId, 'member.finance.payment.method');
      expect(session.advanceEducationalStep(), isTrue);
      expect(session.step?.targetId, 'member.finance.payment.date');
      expect(session.advanceEducationalStep(), isTrue);
      expect(session.step?.targetId, 'member.finance.payment.submit');
      expect(session.completed, isFalse);
      expect(session.completeEvent('member.payment.record.saved'), isTrue);
      expect(session.completed, isTrue);
      session.dispose();
    });

    test('registered guidance targets are unique and stable', () {
      final targetIds = GuidedWorkflowRegistry.registeredTargetIds;
      expect(targetIds.length, 139);
      expect(GuidedWorkflowRegistry.workflows.length, 49);
      expect(AssistantActionRegistry.definitions.length, 46);
      expect(targetIds, contains('program.workout.plans.search'));
      expect(targetIds, contains('program.nutrition.plans.search'));
      expect(targetIds, contains('program.workout.pdf.preview'));
      expect(targetIds, contains('program.nutrition.pdf.actions'));
      expect(targetIds, contains('program.workout.exercise.add'));
      expect(targetIds, contains('program.workout.exercise.prescription'));
      expect(targetIds, contains('program.workout.exercise.order'));
      expect(targetIds, contains('program.nutrition.meal.add'));
      expect(targetIds, contains('program.nutrition.food.add'));
      expect(targetIds, contains('program.nutrition.food.quantity'));
      expect(targetIds, contains('program.nutrition.food.order'));
      expect(targetIds, contains('program.nutrition.meal.order'));
      expect(targetIds, contains('expenses.list'));
      expect(targetIds, contains('expense.form.method'));
      expect(targetIds, contains('expense.form.date'));
      expect(targetIds, contains('expense.void.reason'));
      expect(targetIds, contains('expense.void.confirm'));
      expect(targetIds, contains('members.add'));
      expect(targetIds, contains('member.registration.name'));
      expect(targetIds, contains('member.registration.phone'));
      expect(targetIds, contains('employee.account.create'));
      expect(targetIds, contains('employee.account.name'));
      expect(targetIds, contains('employee.account.username'));
      expect(targetIds, contains('employee.account.role'));
      expect(targetIds, contains('employee.account.branches'));
      expect(targetIds, contains('employee.account.password'));
      expect(targetIds, contains('employee.account.save'));
      expect(targetIds, contains('employee.permissions.tab'));
      expect(targetIds, contains('employee.permissions.employee'));
      expect(targetIds, contains('employee.permissions.matrix'));
      expect(targetIds, contains('employee.permissions.save'));
      expect(targetIds, contains('member.registration.package'));
      expect(targetIds, contains('member.registration.type'));
      expect(targetIds, contains('member.registration.startDate'));
      expect(targetIds, contains('member.registration.save'));
      expect(targetIds, contains('member.renew.package'));
      expect(targetIds, contains('member.renew.type'));
      expect(targetIds, contains('member.renew.startDate'));
      expect(targetIds, contains('member.renew.save'));
      expect(targetIds, contains('member.freeze.startDate'));
      expect(targetIds, contains('member.freeze.endDate'));
      expect(targetIds, contains('member.freeze.review'));
      expect(targetIds, contains('member.freeze.resume'));
      expect(targetIds, contains('member.subscription.cancel.reason'));
      expect(targetIds, contains('member.subscription.cancel.confirm'));
      expect(targetIds, contains('member.subscription.restore.confirm'));
      expect(targetIds, contains('member.finance.refund.list'));
      expect(targetIds, contains('member.finance.refund.amount'));
      expect(targetIds, contains('member.finance.refund.reason'));
      expect(targetIds, contains('member.finance.refund.submit'));
      expect(targetIds, contains('member.payment.subscription.selector'));
      expect(targetIds, contains('member.finance.payment.amount'));
      expect(targetIds, contains('member.finance.payment.method'));
      expect(targetIds, contains('member.finance.payment.date'));
      expect(targetIds, contains('member.finance.payment.submit'));
      expect(targetIds, contains('expenses.add'));
      expect(targetIds, contains('expense.form.description'));
      expect(targetIds, contains('expense.form.amount'));
      expect(targetIds, contains('expense.form.save'));
      expect(targetIds, contains('attendance.lookup.panel'));
      expect(targetIds, contains('attendance.recognized.action'));
      expect(targetIds, contains('sessions.add'));
      expect(targetIds, contains('session.form.price'));
      expect(targetIds, contains('session.form.save'));
      expect(targetIds, contains('store.products.add'));
      expect(targetIds, contains('store.product.name'));
      expect(targetIds, contains('store.product.save'));
      expect(targetIds, contains('store.customers.add'));
      expect(targetIds, contains('store.customer.save'));
      expect(targetIds, contains('store.suppliers.add'));
      expect(targetIds, contains('store.supplier.save'));
      expect(targetIds, contains('store.sales.add'));
      expect(targetIds, contains('store.invoice.search'));
      expect(targetIds, contains('store.invoice.quantity'));
      expect(targetIds, contains('store.invoice.cash'));
      expect(targetIds, contains('store.invoice.confirm'));
      expect(targetIds, contains('store.invoice.save'));
      expect(targetIds, contains('store.purchases.add'));
      expect(targetIds, contains('store.purchase.supplier'));
      expect(targetIds, contains('catalog.package.add'));
      expect(targetIds, contains('catalog.package.list'));
      expect(targetIds, contains('catalog.package.name'));
      expect(targetIds, contains('catalog.package.save'));
      expect(targetIds, contains('catalog.membershipType.duration'));
      expect(targetIds, contains('catalog.price.amount'));
      expect(targetIds, contains('sessions.price.list'));
      expect(targetIds, contains('sessions.price.save'));
    });

    test(
      'Store workflows require all permissions and successful save events',
      () {
        const ids = {
          'store.product.registration',
          'store.customer.registration',
          'store.supplier.registration',
          'store.sale.registration',
          'store.purchase.registration',
        };
        final workflows = GuidedWorkflowRegistry.workflows
            .where((workflow) => ids.contains(workflow.id))
            .toList();
        expect(workflows, hasLength(ids.length));
        for (final workflow in workflows) {
          expect(
            GuidedWorkflowRegistry.availableFor(
              workflow.requiredPermissions,
            ).map((item) => item.id),
            contains(workflow.id),
          );
          for (final permission in workflow.requiredPermissions) {
            expect(
              GuidedWorkflowRegistry.availableFor(
                workflow.requiredPermissions.difference({permission}),
              ).map((item) => item.id),
              isNot(contains(workflow.id)),
            );
          }
          final session = GuidedWorkflowSession()..start(workflow);
          final openEvent = workflow.steps.first.requiredCompletionEvent!;
          expect(session.completeEvent(openEvent), isTrue);
          while (session.stepIndex < workflow.steps.length - 1) {
            expect(session.advanceEducationalStep(), isTrue);
          }
          expect(session.completed, isFalse);
          expect(
            session.completeEvent(workflow.steps.last.requiredCompletionEvent!),
            isTrue,
          );
          expect(session.completed, isTrue);
          session.dispose();
        }
      },
    );

    test(
      'Store record search is permission filtered and route bound',
      () async {
        const destinations = <String, AppRouteId>{
          'storeProduct': AppRouteId.storeProducts,
          'storeCustomer': AppRouteId.storeCustomers,
          'storeSupplier': AppRouteId.storeSuppliers,
          'storeSale': AppRouteId.storeSales,
          'storePurchase': AppRouteId.storePurchases,
          'storeReturn': AppRouteId.storeReturns,
        };
        final permissions = <String>{
          AppPermissionCatalog.storePurchases,
          AppPermissionCatalog.storeSales,
          AppPermissionCatalog.storeReturns,
          AppPermissionCatalog.storeReports,
          for (final route in destinations.values)
            AppRouteRegistry.of(route).permissionCode,
        };
        Set<String>? requestedTypes;
        final service = AssistantRecordSearchService(
          permissions: permissions,
          searchMembers: (_) async =>
              throw StateError('Unexpected member query'),
          searchCatalog: (_, _) async =>
              throw StateError('Unexpected catalog query'),
          searchStore: (_, types) async {
            requestedTypes = types;
            return [
              for (final entry in destinations.entries)
                AssistantRecordResult(
                  id: 'record-${entry.key}',
                  entityType: entry.key,
                  title: entry.key,
                  subtitle: 'branch scoped',
                  destination: entry.value,
                  categoryAr: 'سجل',
                  categoryEn: 'Record',
                ),
              const AssistantRecordResult(
                id: 'spoof',
                entityType: 'storeSale',
                title: 'wrong route',
                subtitle: '',
                destination: AppRouteId.storePurchases,
                categoryAr: 'سجل',
                categoryEn: 'Record',
              ),
            ];
          },
        );

        final results = await service.search('gloves');
        expect(requestedTypes, destinations.keys.toSet());
        expect(
          results.map((result) => result.entityType).toSet(),
          destinations.keys.toSet(),
        );
        expect(results.map((result) => result.id), isNot(contains('spoof')));

        final productOnly = AssistantRecordSearchService(
          permissions: {
            AppRouteRegistry.of(AppRouteId.storeProducts).permissionCode,
          },
          searchMembers: (_) async =>
              throw StateError('Unexpected member query'),
          searchCatalog: (_, _) async =>
              throw StateError('Unexpected catalog query'),
          searchStore: (_, types) async => [
            for (final type in types)
              AssistantRecordResult(
                id: type,
                entityType: type,
                title: type,
                subtitle: '',
                destination: destinations[type]!,
                categoryAr: 'سجل',
                categoryEn: 'Record',
              ),
            AssistantRecordResult(
              id: 'unauthorized-customer',
              entityType: 'storeCustomer',
              title: 'private',
              subtitle: '',
              destination: AppRouteId.storeCustomers,
              categoryAr: 'عميل',
              categoryEn: 'Customer',
            ),
          ],
        );
        final restricted = await productOnly.search('gloves');
        expect(restricted.map((item) => item.entityType), ['storeProduct']);
      },
    );

    test('expense registration requires valid fields and repository save', () {
      final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
        (entry) => entry.id == 'expense.registration',
      );
      final session = GuidedWorkflowSession()..start(workflow);
      expect(session.completeEvent('expense.registration.open'), isTrue);
      expect(
        session.advanceEducationalStep(),
        isFalse,
        reason: 'The description cannot be bypassed before validation.',
      );
      expect(
        session.completeEvent('expense.registration.description.valid'),
        isTrue,
      );
      expect(session.step?.targetId, 'expense.form.amount');
      expect(
        session.completeEvent('expense.registration.amount.valid'),
        isTrue,
      );
      expect(session.step?.targetId, 'expense.form.method');
      expect(session.advanceEducationalStep(), isTrue);
      expect(session.step?.targetId, 'expense.form.date');
      expect(session.advanceEducationalStep(), isTrue);
      expect(session.step?.targetId, 'expense.form.save');
      expect(session.completed, isFalse);
      expect(session.completeEvent('expense.registration.saved'), isTrue);
      expect(session.completed, isTrue);
      session.dispose();
    });

    test('expense edit and void guides require valid outcomes', () {
      final edit = GuidedWorkflowSession()
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (entry) => entry.id == 'expense.update',
          ),
        );
      expect(edit.completeEvent('expense.update.open'), isTrue);
      expect(edit.completeEvent('expense.update.description.valid'), isTrue);
      expect(edit.completeEvent('expense.update.amount.valid'), isTrue);
      expect(edit.step?.targetId, 'expense.form.save');
      expect(edit.completed, isFalse);
      expect(edit.completeEvent('expense.update.saved'), isTrue);
      expect(edit.completed, isTrue);
      edit.dispose();

      final voidExpense = GuidedWorkflowSession()
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (entry) => entry.id == 'expense.void',
          ),
        );
      expect(voidExpense.completeEvent('expense.void.open'), isTrue);
      expect(voidExpense.completeEvent('expense.void.reason.valid'), isTrue);
      expect(voidExpense.step?.targetId, 'expense.void.confirm');
      expect(voidExpense.completed, isFalse);
      expect(voidExpense.completeEvent('expense.void.saved'), isTrue);
      expect(voidExpense.completed, isTrue);
      voidExpense.dispose();
    });

    test('expense workflows require route and operation permissions', () {
      final noView = GuidedWorkflowRegistry.availableFor({
        AppPermissionCatalog.expensesCreate,
        AppPermissionCatalog.expensesEdit,
        AppPermissionCatalog.expensesDelete,
      });
      expect(
        noView.map((workflow) => workflow.id),
        isNot(contains('expense.registration')),
      );
      final withView = GuidedWorkflowRegistry.availableFor({
        AppPermissionCatalog.expensesView,
        AppPermissionCatalog.expensesCreate,
        AppPermissionCatalog.expensesEdit,
        AppPermissionCatalog.expensesDelete,
      });
      expect(
        withView.map((workflow) => workflow.id),
        containsAll(['expense.registration', 'expense.update', 'expense.void']),
      );
      final editAction = AssistantActionRegistry.definitions.singleWhere(
        (action) => action.id == 'expense.edit.open',
      );
      final voidAction = AssistantActionRegistry.definitions.singleWhere(
        (action) => action.id == 'expense.void.open',
      );
      expect(
        editAction.requiredPermissions,
        containsAll({
          AppPermissionCatalog.expensesView,
          AppPermissionCatalog.expensesEdit,
        }),
      );
      expect(
        voidAction.requiredPermissions,
        containsAll({
          AppPermissionCatalog.expensesView,
          AppPermissionCatalog.expensesDelete,
        }),
      );
    });

    test(
      'attendance guide requires a matched member and successful check-in',
      () {
        final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
          (entry) => entry.id == 'attendance.checkin',
        );
        final session = GuidedWorkflowSession()..start(workflow);
        expect(session.completeEvent('attendance.member_found'), isTrue);
        expect(session.step?.id, 'select-checkin-member');
        expect(session.completed, isFalse);
        expect(session.completeEvent('attendance.member_selected'), isTrue);
        expect(session.step?.id, 'confirm-checkin');
        expect(session.completed, isFalse);
        expect(session.completeEvent('attendance.checkin.saved'), isTrue);
        expect(session.completed, isTrue);
        session.dispose();
      },
    );

    test('checkout guide completes only after repository closes the visit', () {
      final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
        (entry) => entry.id == 'attendance.checkout',
      );
      final session = GuidedWorkflowSession()..start(workflow);
      expect(session.completeEvent('attendance.member_found'), isTrue);
      expect(session.completeEvent('attendance.member_selected'), isTrue);
      expect(session.step?.id, 'confirm-checkout');
      expect(session.completed, isFalse);
      expect(session.completeEvent('attendance.checkout.saved'), isTrue);
      expect(session.completed, isTrue);
      session.dispose();
    });

    test(
      'attendance workflows require their effective operation permission',
      () {
        final available = GuidedWorkflowRegistry.availableFor({
          AppPermissionCatalog.attendanceCheckIn,
        });
        expect(available.map((workflow) => workflow.id), [
          'attendance.checkin',
        ]);
      },
    );

    test('session guide requires both registered create permissions', () {
      expect(
        GuidedWorkflowRegistry.availableFor({
          AppPermissionCatalog.sessionsCreate,
        }).map((workflow) => workflow.id),
        isNot(contains('session.registration')),
      );
      expect(
        GuidedWorkflowRegistry.availableFor({
          AppPermissionCatalog.sessionsCreate,
          'dashboard.addSession',
        }).map((workflow) => workflow.id),
        contains('session.registration'),
      );
      final session = GuidedWorkflowSession()
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (workflow) => workflow.id == 'session.registration',
          ),
        );
      expect(session.completeEvent('session.registration.open'), isTrue);
      expect(session.step?.id, 'session-details');
      expect(session.advanceEducationalStep(), isTrue);
      expect(session.step?.targetId, 'session.form.amount');
      expect(session.advanceEducationalStep(), isFalse);
      expect(
        session.completeEvent('session.registration.amount.valid'),
        isTrue,
      );
      expect(session.step?.targetId, 'session.form.visitor');
      expect(session.advanceEducationalStep(), isTrue);
      expect(session.step?.targetId, 'session.form.visit');
      expect(session.advanceEducationalStep(), isTrue);
      expect(session.step?.id, 'save-session');
      expect(session.completed, isFalse);
      expect(session.completeEvent('session.registration.saved'), isTrue);
      expect(session.completed, isTrue);
      session.dispose();
    });
  });
}
