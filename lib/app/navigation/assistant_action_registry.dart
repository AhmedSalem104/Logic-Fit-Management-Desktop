import 'package:flutter/material.dart';

import '../../security/app_permission_catalog.dart';
import '../localization/top_gym_text.dart';

class AssistantQuickAction {
  const AssistantQuickAction({
    required this.id,
    required this.labelAr,
    required this.labelEn,
    required this.icon,
    this.aliasesAr = const [],
    this.aliasesEn = const [],
    required this.onRun,
  });
  final String id;
  final String labelAr;
  final String labelEn;
  final IconData icon;
  final List<String> aliasesAr;
  final List<String> aliasesEn;
  final Future<void> Function() onRun;
  String label(BuildContext context) =>
      topGymIsEnglish(context) ? labelEn : labelAr;
}

enum AssistantActionRisk { navigation, preparesForm, changesData }

class AssistantActionDefinition {
  const AssistantActionDefinition({
    required this.id,
    required this.labelAr,
    required this.labelEn,
    required this.icon,
    required this.requiredPermissions,
    required this.risk,
    this.aliasesAr = const [],
    this.aliasesEn = const [],
    this.workflowId,
  });
  final String id;
  final String labelAr;
  final String labelEn;
  final IconData icon;
  final Set<String> requiredPermissions;
  final AssistantActionRisk risk;
  final List<String> aliasesAr;
  final List<String> aliasesEn;
  final String? workflowId;
}

/// Only explicit, existing UI entry points are eligible. Form opening is
/// classified separately from committing a business-data change.
abstract final class AssistantActionRegistry {
  static const definitions = <AssistantActionDefinition>[
    AssistantActionDefinition(
      id: 'member.create.form',
      labelAr: 'إضافة عضو',
      labelEn: 'Add member',
      icon: Icons.person_add_alt_1_rounded,
      requiredPermissions: {
        'dashboard.addMember',
        AppPermissionCatalog.membersCreate,
        AppPermissionCatalog.subscriptionCreate,
      },
      aliasesAr: ['تسجيل عضو', 'مشترك جديد', 'إضافة مشترك'],
      aliasesEn: ['register member', 'new subscriber', 'member profile'],
      risk: AssistantActionRisk.preparesForm,
    ),
    AssistantActionDefinition(
      id: 'expense.create.form',
      labelAr: 'إضافة مصروف',
      labelEn: 'Add expense',
      icon: Icons.receipt_long_outlined,
      requiredPermissions: {
        AppPermissionCatalog.expensesView,
        AppPermissionCatalog.expensesCreate,
      },
      aliasesAr: ['تسجيل مصروف', 'مصروف جديد'],
      aliasesEn: ['record expense', 'new expense'],
      risk: AssistantActionRisk.preparesForm,
    ),
    AssistantActionDefinition(
      id: 'expense.edit.open',
      labelAr: 'فتح المصروفات للتعديل',
      labelEn: 'Open expenses to edit a record',
      icon: Icons.edit_note_rounded,
      requiredPermissions: {
        AppPermissionCatalog.expensesView,
        AppPermissionCatalog.expensesEdit,
      },
      aliasesAr: ['تعديل مصروف', 'تعديل بيانات المصروف'],
      aliasesEn: ['edit an expense', 'update expense'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'expense.void.open',
      labelAr: 'فتح المصروفات لمراجعة الإلغاء',
      labelEn: 'Open expenses to review a void',
      icon: Icons.remove_circle_outline_rounded,
      requiredPermissions: {
        AppPermissionCatalog.expensesView,
        AppPermissionCatalog.expensesDelete,
      },
      aliasesAr: ['إلغاء مصروف', 'أرشفة مصروف'],
      aliasesEn: ['void an expense', 'cancel an expense entry'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'session.create.form',
      labelAr: 'إضافة حصة',
      labelEn: 'Add session',
      icon: Icons.event_available_outlined,
      requiredPermissions: {
        'dashboard.addSession',
        AppPermissionCatalog.sessionsCreate,
      },
      aliasesAr: ['تسجيل حصة', 'جلسة جديدة'],
      aliasesEn: ['record session', 'new session'],
      risk: AssistantActionRisk.preparesForm,
    ),
    AssistantActionDefinition(
      id: 'sessions.price.configure.open',
      labelAr: 'إعداد سعر الحصة',
      labelEn: 'Configure a session price',
      icon: Icons.sell_outlined,
      requiredPermissions: {
        AppPermissionCatalog.sessionsView,
        AppPermissionCatalog.sessionsPriceManage,
      },
      aliasesAr: ['تعديل سعر الحصة', 'ضبط سعر الحصة', 'سعر الجلسة'],
      aliasesEn: ['edit session price', 'set class price'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'attendance.checkin.open',
      labelAr: 'تسجيل حضور',
      labelEn: 'Record attendance',
      icon: Icons.qr_code_scanner_rounded,
      requiredPermissions: {
        'dashboard.quickCheckIn',
        AppPermissionCatalog.attendanceCheckIn,
      },
      aliasesAr: ['حضور', 'دخول عضو', 'تسجيل دخول'],
      aliasesEn: ['check in', 'member check-in'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'subscription.renew.open',
      labelAr: 'عرض تجديدات الاشتراك',
      labelEn: 'Open subscription renewals',
      icon: Icons.autorenew_rounded,
      requiredPermissions: {
        AppPermissionCatalog.subscriptionsView,
        AppPermissionCatalog.membersRenew,
      },
      aliasesAr: ['تجديد اشتراك', 'تجديد العضوية', 'اشتراك قرب ينتهي'],
      aliasesEn: ['renew subscription', 'membership renewal'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'subscription.freeze.open',
      labelAr: 'إرشادي لتجميد اشتراك',
      labelEn: 'Guide me through freezing a membership',
      icon: Icons.pause_circle_outline_rounded,
      requiredPermissions: {
        AppPermissionCatalog.membersView,
        AppPermissionCatalog.membersFreeze,
      },
      aliasesAr: ['تجميد اشتراك', 'تجميد عضوية', 'إيقاف اشتراك مؤقتًا'],
      aliasesEn: ['freeze membership', 'pause subscription'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'subscription.unfreeze.open',
      labelAr: 'إرشادي لفك تجميد اشتراك',
      labelEn: 'Guide me through resuming a membership',
      icon: Icons.play_circle_outline_rounded,
      requiredPermissions: {
        AppPermissionCatalog.membersView,
        AppPermissionCatalog.membersFreeze,
      },
      aliasesAr: ['فك تجميد اشتراك', 'استئناف اشتراك مجمد'],
      aliasesEn: ['resume frozen membership', 'unfreeze subscription'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'subscription.cancel.open',
      labelAr: 'مراجعة إلغاء اشتراك',
      labelEn: 'Review subscription cancellation',
      icon: Icons.cancel_outlined,
      requiredPermissions: {
        AppPermissionCatalog.membersView,
        AppPermissionCatalog.membersSubscriptionCancel,
      },
      aliasesAr: ['إلغاء اشتراك', 'إلغاء عضوية'],
      aliasesEn: ['cancel subscription', 'cancel membership'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'subscription.restore.open',
      labelAr: 'مراجعة استعادة اشتراك ملغى',
      labelEn: 'Review restoring a cancelled subscription',
      icon: Icons.restore_rounded,
      requiredPermissions: {
        AppPermissionCatalog.membersView,
        AppPermissionCatalog.membersSubscriptionRestore,
      },
      aliasesAr: ['استعادة اشتراك ملغى', 'إرجاع اشتراك ملغي'],
      aliasesEn: ['restore cancelled subscription', 'reinstate membership'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'workoutPlans.create.open',
      labelAr: 'إنشاء نظام تدريب',
      labelEn: 'Create training plan',
      icon: Icons.fitness_center_rounded,
      requiredPermissions: {
        AppPermissionCatalog.workoutPlansView,
        AppPermissionCatalog.workoutPlansCreate,
      },
      aliasesAr: ['جدول تدريب', 'برنامج تمرين'],
      aliasesEn: ['workout builder', 'training program'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'nutritionPlans.create.open',
      labelAr: 'إنشاء نظام غذائي',
      labelEn: 'Create nutrition plan',
      icon: Icons.restaurant_menu_rounded,
      requiredPermissions: {
        AppPermissionCatalog.nutritionPlansView,
        AppPermissionCatalog.nutritionPlansCreate,
      },
      aliasesAr: ['برنامج تغذية', 'وجبات', 'خطة أكل'],
      aliasesEn: ['meal plan', 'diet plan', 'food plan'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'workoutPlans.edit.open',
      labelAr: 'إرشادي لتعديل برنامج تدريب',
      labelEn: 'Guide me through editing a workout plan',
      icon: Icons.edit_note_rounded,
      requiredPermissions: {
        AppPermissionCatalog.workoutPlansView,
        AppPermissionCatalog.workoutPlansEdit,
      },
      aliasesAr: ['تعديل خطة تدريب', 'تعديل برنامج تدريب', 'تعديل جدول تمرين'],
      aliasesEn: ['edit a workout plan', 'edit training plan'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'nutritionPlans.edit.open',
      labelAr: 'إرشادي لتعديل برنامج غذائي',
      labelEn: 'Guide me through editing a nutrition plan',
      icon: Icons.edit_note_rounded,
      requiredPermissions: {
        AppPermissionCatalog.nutritionPlansView,
        AppPermissionCatalog.nutritionPlansEdit,
      },
      aliasesAr: ['تعديل خطة غذائية', 'تعديل برنامج غذائي', 'تعديل نظام غذائي'],
      aliasesEn: ['edit a nutrition plan', 'edit meal plan', 'edit diet plan'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'workoutPlans.status.open',
      labelAr: 'إرشادي لتغيير حالة برنامج تدريب',
      labelEn: 'Guide me through changing a workout plan status',
      icon: Icons.toggle_on_outlined,
      requiredPermissions: {
        AppPermissionCatalog.workoutPlansView,
        AppPermissionCatalog.workoutPlansEdit,
      },
      aliasesAr: [
        'تغيير حالة خطة تدريب',
        'تفعيل برنامج تدريب',
        'إيقاف برنامج تدريب',
      ],
      aliasesEn: ['change workout status', 'activate workout plan'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'nutritionPlans.status.open',
      labelAr: 'إرشادي لتغيير حالة برنامج غذائي',
      labelEn: 'Guide me through changing a nutrition plan status',
      icon: Icons.toggle_on_outlined,
      requiredPermissions: {
        AppPermissionCatalog.nutritionPlansView,
        AppPermissionCatalog.nutritionPlansEdit,
      },
      aliasesAr: [
        'تغيير حالة خطة غذائية',
        'تفعيل برنامج غذائي',
        'إيقاف برنامج غذائي',
      ],
      aliasesEn: ['change nutrition status', 'activate nutrition plan'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'workoutPlans.archive.open',
      labelAr: 'إرشادي لأرشفة برنامج تدريب',
      labelEn: 'Guide me through archiving a workout plan',
      icon: Icons.archive_outlined,
      requiredPermissions: {
        AppPermissionCatalog.workoutPlansView,
        AppPermissionCatalog.workoutPlansArchive,
      },
      aliasesAr: ['أرشفة خطة تدريب', 'أرشف برنامج التدريب'],
      aliasesEn: ['archive workout plan'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'nutritionPlans.archive.open',
      labelAr: 'إرشادي لأرشفة برنامج غذائي',
      labelEn: 'Guide me through archiving a nutrition plan',
      icon: Icons.archive_outlined,
      requiredPermissions: {
        AppPermissionCatalog.nutritionPlansView,
        AppPermissionCatalog.nutritionPlansArchive,
      },
      aliasesAr: ['أرشفة خطة غذائية', 'أرشف البرنامج الغذائي'],
      aliasesEn: ['archive nutrition plan'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'workoutPlans.pdf.open',
      labelAr: 'معاينة أو تصدير برنامج تدريب',
      labelEn: 'Preview or export a workout plan',
      icon: Icons.picture_as_pdf_outlined,
      requiredPermissions: {
        AppPermissionCatalog.workoutPlansView,
        AppPermissionCatalog.workoutPlansPrint,
      },
      aliasesAr: ['طباعة خطة تدريب', 'تصدير PDF تدريب'],
      aliasesEn: ['print workout plan', 'export workout PDF'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'nutritionPlans.pdf.open',
      labelAr: 'معاينة أو تصدير برنامج غذائي',
      labelEn: 'Preview or export a nutrition plan',
      icon: Icons.picture_as_pdf_outlined,
      requiredPermissions: {
        AppPermissionCatalog.nutritionPlansView,
        AppPermissionCatalog.nutritionPlansPrint,
      },
      aliasesAr: ['طباعة خطة غذائية', 'تصدير PDF غذائي'],
      aliasesEn: ['print nutrition plan', 'export nutrition PDF'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'employee.create.open',
      labelAr: 'إرشادي لإنشاء حساب موظف',
      labelEn: 'Guide me through adding an employee',
      icon: Icons.person_add_alt_1_rounded,
      requiredPermissions: {AppPermissionCatalog.usersView},
      aliasesAr: ['إضافة موظف', 'إنشاء حساب موظف', 'مستخدم جديد'],
      aliasesEn: ['add an employee', 'create staff account'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'employee.permissions.manage.open',
      labelAr: 'إرشادي لمراجعة صلاحيات موظف',
      labelEn: 'Guide me through employee permissions',
      icon: Icons.admin_panel_settings_outlined,
      requiredPermissions: {
        AppPermissionCatalog.usersView,
        'users.permissions.manage',
      },
      aliasesAr: ['تعديل صلاحيات موظف', 'إدارة صلاحيات المستخدمين'],
      aliasesEn: ['manage staff access', 'change employee permissions'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'employee.edit.open',
      labelAr: 'إرشادي لتعديل حساب موظف',
      labelEn: 'Guide me through editing an employee account',
      icon: Icons.edit_outlined,
      requiredPermissions: {
        AppPermissionCatalog.usersView,
        'users.accounts.manage',
      },
      aliasesAr: ['تعديل بيانات موظف', 'تغيير حساب موظف'],
      aliasesEn: ['edit staff account', 'update employee account'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'employee.status.open',
      labelAr: 'إرشادي لتفعيل أو تعطيل حساب موظف',
      labelEn: 'Guide me through enabling or disabling an employee',
      icon: Icons.toggle_on_outlined,
      requiredPermissions: {
        AppPermissionCatalog.usersView,
        'users.accounts.manage',
      },
      aliasesAr: ['تفعيل موظف', 'تعطيل موظف'],
      aliasesEn: ['enable staff account', 'disable staff account'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'employee.password.reset.open',
      labelAr: 'إرشادي لإعادة تعيين كلمة مرور موظف',
      labelEn: 'Guide me through resetting an employee password',
      icon: Icons.lock_reset_rounded,
      requiredPermissions: {
        AppPermissionCatalog.usersView,
        'users.accounts.manage',
      },
      aliasesAr: ['إعادة تعيين كلمة مرور موظف', 'كلمة مرور مستخدم'],
      aliasesEn: ['reset employee password', 'reset staff credentials'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'employee.audit.review.open',
      labelAr: 'إرشادي لمراجعة سجل التدقيق',
      labelEn: 'Guide me through account audit history',
      icon: Icons.history_rounded,
      requiredPermissions: {AppPermissionCatalog.usersView, 'users.audit.view'},
      aliasesAr: ['سجل تدقيق الحسابات', 'مراجعة سجل المستخدم'],
      aliasesEn: ['account audit history', 'review user audit'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'catalog.package.create.form',
      workflowId: 'catalog.package.create',
      labelAr: 'إضافة باقة اشتراك',
      labelEn: 'Add subscription package',
      icon: Icons.inventory_2_outlined,
      requiredPermissions: {
        AppPermissionCatalog.packagesView,
        AppPermissionCatalog.packagesCreate,
      },
      aliasesAr: ['باقة جديدة', 'إنشاء باقة'],
      aliasesEn: ['new package', 'create package'],
      risk: AssistantActionRisk.preparesForm,
    ),
    AssistantActionDefinition(
      id: 'catalog.membershipType.create.form',
      workflowId: 'catalog.membershipType.create',
      labelAr: 'إضافة نوع عضوية',
      labelEn: 'Add membership type',
      icon: Icons.schedule_outlined,
      requiredPermissions: {
        AppPermissionCatalog.membershipTypesView,
        AppPermissionCatalog.typesCreate,
      },
      aliasesAr: ['نوع عضوية جديد', 'إضافة مدة عضوية'],
      aliasesEn: ['new membership type', 'create membership duration'],
      risk: AssistantActionRisk.preparesForm,
    ),
    AssistantActionDefinition(
      id: 'catalog.price.create.form',
      workflowId: 'catalog.price.create',
      labelAr: 'إضافة سعر اشتراك',
      labelEn: 'Add subscription price',
      icon: Icons.sell_outlined,
      requiredPermissions: {
        AppPermissionCatalog.pricesView,
        AppPermissionCatalog.pricesCreate,
      },
      aliasesAr: ['سعر اشتراك جديد', 'إضافة سعر باقة'],
      aliasesEn: ['new subscription price', 'create package price'],
      risk: AssistantActionRisk.preparesForm,
    ),
    AssistantActionDefinition(
      id: 'catalog.package.edit.open',
      workflowId: 'catalog.package.edit',
      labelAr:
          '\u0641\u062a\u062d \u0627\u0644\u0628\u0627\u0642\u0627\u062a \u0644\u062a\u0639\u062f\u064a\u0644 \u0628\u0627\u0642\u0629',
      labelEn: 'Open packages to edit a package',
      icon: Icons.edit_note_rounded,
      requiredPermissions: {
        AppPermissionCatalog.packagesView,
        AppPermissionCatalog.packagesEdit,
      },
      aliasesAr: [
        '\u062a\u0639\u062f\u064a\u0644 \u0628\u0627\u0642\u0629',
        '\u062a\u063a\u064a\u064a\u0631 \u0628\u064a\u0627\u0646\u0627\u062a \u0628\u0627\u0642\u0629',
      ],
      aliasesEn: ['edit package', 'update package'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'catalog.package.status.open',
      workflowId: 'catalog.package.status',
      labelAr:
          '\u0641\u062a\u062d \u0627\u0644\u0628\u0627\u0642\u0627\u062a \u0644\u062a\u063a\u064a\u064a\u0631 \u0627\u0644\u062d\u0627\u0644\u0629',
      labelEn: 'Open packages to change status',
      icon: Icons.toggle_on_outlined,
      requiredPermissions: {
        AppPermissionCatalog.packagesView,
        AppPermissionCatalog.packagesStatus,
      },
      aliasesAr: [
        '\u062a\u0641\u0639\u064a\u0644 \u0628\u0627\u0642\u0629',
        '\u0625\u064a\u0642\u0627\u0641 \u0628\u0627\u0642\u0629',
      ],
      aliasesEn: ['activate package', 'deactivate package'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'catalog.package.archive.open',
      workflowId: 'catalog.package.archive',
      labelAr:
          '\u0641\u062a\u062d \u0627\u0644\u0628\u0627\u0642\u0627\u062a \u0644\u0645\u0631\u0627\u062c\u0639\u0629 \u0627\u0644\u0623\u0631\u0634\u0641\u0629',
      labelEn: 'Open packages to review archiving',
      icon: Icons.archive_outlined,
      requiredPermissions: {
        AppPermissionCatalog.packagesView,
        AppPermissionCatalog.packagesDeleteArchive,
      },
      aliasesAr: [
        '\u0623\u0631\u0634\u0641\u0629 \u0628\u0627\u0642\u0629',
        '\u0623\u0631\u0634\u0641 \u0628\u0627\u0642\u0629',
      ],
      aliasesEn: ['archive package', 'remove package from catalog'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'catalog.membershipType.edit.open',
      workflowId: 'catalog.membershipType.edit',
      labelAr:
          '\u0641\u062a\u062d \u0623\u0646\u0648\u0627\u0639 \u0627\u0644\u0639\u0636\u0648\u064a\u0629 \u0644\u0644\u062a\u0639\u062f\u064a\u0644',
      labelEn: 'Open membership types to edit a type',
      icon: Icons.edit_note_rounded,
      requiredPermissions: {
        AppPermissionCatalog.membershipTypesView,
        AppPermissionCatalog.typesEdit,
      },
      aliasesAr: [
        '\u062a\u0639\u062f\u064a\u0644 \u0646\u0648\u0639 \u0639\u0636\u0648\u064a\u0629',
      ],
      aliasesEn: ['edit membership type', 'edit duration'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'catalog.membershipType.status.open',
      workflowId: 'catalog.membershipType.status',
      labelAr:
          '\u0641\u062a\u062d \u0623\u0646\u0648\u0627\u0639 \u0627\u0644\u0639\u0636\u0648\u064a\u0629 \u0644\u062a\u063a\u064a\u064a\u0631 \u0627\u0644\u062d\u0627\u0644\u0629',
      labelEn: 'Open membership types to change status',
      icon: Icons.toggle_on_outlined,
      requiredPermissions: {
        AppPermissionCatalog.membershipTypesView,
        AppPermissionCatalog.typesStatus,
      },
      aliasesAr: [
        '\u062a\u0641\u0639\u064a\u0644 \u0646\u0648\u0639 \u0639\u0636\u0648\u064a\u0629',
        '\u0625\u064a\u0642\u0627\u0641 \u0646\u0648\u0639 \u0639\u0636\u0648\u064a\u0629',
      ],
      aliasesEn: ['activate membership type', 'deactivate membership type'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'catalog.membershipType.archive.open',
      workflowId: 'catalog.membershipType.archive',
      labelAr:
          '\u0641\u062a\u062d \u0623\u0646\u0648\u0627\u0639 \u0627\u0644\u0639\u0636\u0648\u064a\u0629 \u0644\u0645\u0631\u0627\u062c\u0639\u0629 \u0627\u0644\u0623\u0631\u0634\u0641\u0629',
      labelEn: 'Open membership types to review archiving',
      icon: Icons.archive_outlined,
      requiredPermissions: {
        AppPermissionCatalog.membershipTypesView,
        AppPermissionCatalog.typesDeleteArchive,
      },
      aliasesAr: [
        '\u0623\u0631\u0634\u0641\u0629 \u0646\u0648\u0639 \u0639\u0636\u0648\u064a\u0629',
      ],
      aliasesEn: ['archive membership type'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'catalog.price.edit.open',
      workflowId: 'catalog.price.edit',
      labelAr:
          '\u0641\u062a\u062d \u0627\u0644\u0623\u0633\u0639\u0627\u0631 \u0644\u0644\u062a\u0639\u062f\u064a\u0644',
      labelEn: 'Open prices to edit a price',
      icon: Icons.edit_note_rounded,
      requiredPermissions: {
        AppPermissionCatalog.pricesView,
        AppPermissionCatalog.pricesEdit,
      },
      aliasesAr: [
        '\u062a\u0639\u062f\u064a\u0644 \u0633\u0639\u0631 \u0627\u0634\u062a\u0631\u0627\u0643',
        '\u062a\u063a\u064a\u064a\u0631 \u0633\u0639\u0631',
      ],
      aliasesEn: ['edit subscription price', 'update package price'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'catalog.price.status.open',
      workflowId: 'catalog.price.status',
      labelAr:
          '\u0641\u062a\u062d \u0627\u0644\u0623\u0633\u0639\u0627\u0631 \u0644\u062a\u063a\u064a\u064a\u0631 \u0627\u0644\u062d\u0627\u0644\u0629',
      labelEn: 'Open prices to change status',
      icon: Icons.toggle_on_outlined,
      requiredPermissions: {
        AppPermissionCatalog.pricesView,
        AppPermissionCatalog.pricesStatus,
      },
      aliasesAr: [
        '\u062a\u0641\u0639\u064a\u0644 \u0633\u0639\u0631',
        '\u0625\u064a\u0642\u0627\u0641 \u0633\u0639\u0631',
      ],
      aliasesEn: ['activate price', 'deactivate price'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'catalog.price.archive.open',
      workflowId: 'catalog.price.archive',
      labelAr:
          '\u0641\u062a\u062d \u0627\u0644\u0623\u0633\u0639\u0627\u0631 \u0644\u0645\u0631\u0627\u062c\u0639\u0629 \u0627\u0644\u0623\u0631\u0634\u0641\u0629',
      labelEn: 'Open prices to review archiving',
      icon: Icons.archive_outlined,
      requiredPermissions: {
        AppPermissionCatalog.pricesView,
        AppPermissionCatalog.pricesDeleteArchive,
      },
      aliasesAr: ['\u0623\u0631\u0634\u0641\u0629 \u0633\u0639\u0631'],
      aliasesEn: ['archive price'],
      risk: AssistantActionRisk.navigation,
    ),
    AssistantActionDefinition(
      id: 'store.product.create.form',
      labelAr: 'إضافة منتج للمتجر',
      labelEn: 'Add store product',
      icon: Icons.inventory_2_outlined,
      requiredPermissions: {
        'route.storeProducts.view',
        AppPermissionCatalog.storeProductsManage,
      },
      aliasesAr: ['منتج جديد', 'إضافة صنف'],
      aliasesEn: ['new product', 'store item'],
      risk: AssistantActionRisk.preparesForm,
    ),
    AssistantActionDefinition(
      id: 'store.customer.create.form',
      labelAr: 'إضافة عميل للمتجر',
      labelEn: 'Add store customer',
      icon: Icons.person_add_alt_1_outlined,
      requiredPermissions: {
        'route.storeCustomers.view',
        AppPermissionCatalog.storeCustomers,
      },
      aliasesAr: ['عميل متجر جديد'],
      aliasesEn: ['new store customer'],
      risk: AssistantActionRisk.preparesForm,
    ),
    AssistantActionDefinition(
      id: 'store.supplier.create.form',
      labelAr: 'إضافة مورد',
      labelEn: 'Add supplier',
      icon: Icons.local_shipping_outlined,
      requiredPermissions: {
        'route.storeSuppliers.view',
        AppPermissionCatalog.storePurchases,
      },
      aliasesAr: ['مورد جديد'],
      aliasesEn: ['new supplier'],
      risk: AssistantActionRisk.preparesForm,
    ),
    AssistantActionDefinition(
      id: 'store.sale.create.form',
      labelAr: 'بدء عملية بيع',
      labelEn: 'Start store sale',
      icon: Icons.point_of_sale,
      requiredPermissions: {
        'route.storeSales.view',
        AppPermissionCatalog.storeSales,
      },
      aliasesAr: ['بيع منتج', 'فاتورة بيع'],
      aliasesEn: ['new sale', 'sale invoice'],
      risk: AssistantActionRisk.preparesForm,
    ),
    AssistantActionDefinition(
      id: 'store.purchase.create.form',
      labelAr: 'إنشاء فاتورة شراء',
      labelEn: 'Create purchase invoice',
      icon: Icons.shopping_cart_outlined,
      requiredPermissions: {
        'route.storePurchases.view',
        AppPermissionCatalog.storePurchases,
        AppPermissionCatalog.storeReports,
      },
      aliasesAr: ['شراء مخزون', 'فاتورة مورد'],
      aliasesEn: ['new purchase', 'supplier invoice'],
      risk: AssistantActionRisk.preparesForm,
    ),
    AssistantActionDefinition(
      id: 'store.returns.open',
      labelAr: 'فتح مرتجعات المتجر',
      labelEn: 'Open store returns',
      icon: Icons.assignment_return_outlined,
      requiredPermissions: {
        'route.storeReturns.view',
        AppPermissionCatalog.storeReturns,
        AppPermissionCatalog.storeReports,
      },
      aliasesAr: ['مرتجع متجر'],
      aliasesEn: ['store refund', 'store return'],
      risk: AssistantActionRisk.navigation,
    ),
  ];

  static List<AssistantQuickAction> available({
    required Set<String> permissions,
    required Map<String, Future<void> Function()> handlers,
  }) => [
    for (final definition in definitions)
      if (definition.risk != AssistantActionRisk.changesData &&
          definition.requiredPermissions.every(permissions.contains) &&
          handlers[definition.id] != null)
        AssistantQuickAction(
          id: definition.id,
          labelAr: definition.labelAr,
          labelEn: definition.labelEn,
          icon: definition.icon,
          aliasesAr: definition.aliasesAr,
          aliasesEn: definition.aliasesEn,
          onRun: handlers[definition.id]!,
        ),
  ];
}
