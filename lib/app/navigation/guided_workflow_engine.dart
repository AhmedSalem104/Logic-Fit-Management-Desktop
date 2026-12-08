import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../security/app_permission_catalog.dart';
import 'app_route_registry.dart';

class GuidedWorkflowStep {
  const GuidedWorkflowStep({
    required this.id,
    required this.route,
    required this.titleAr,
    required this.titleEn,
    required this.instructionAr,
    required this.instructionEn,
    this.targetId,
    this.requiredCompletionEvent,
  });
  final String id;
  final AppRouteId route;
  final String titleAr;
  final String titleEn;
  final String instructionAr;
  final String instructionEn;
  final String? targetId;
  final String? requiredCompletionEvent;
}

class GuidedWorkflowDefinition {
  const GuidedWorkflowDefinition({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.steps,
    required this.requiredPermission,
    this.additionalPermissions = const {},
    this.aliasesAr = const [],
    this.aliasesEn = const [],
  });
  final String id;
  final String titleAr;
  final String titleEn;
  final String requiredPermission;
  final Set<String> additionalPermissions;
  final List<String> aliasesAr;
  final List<String> aliasesEn;
  Set<String> get requiredPermissions => {
    requiredPermission,
    ...additionalPermissions,
  };
  final List<GuidedWorkflowStep> steps;
}

class GuidedWorkflowRegistry {
  const GuidedWorkflowRegistry._();
  static const _programWorkflows = <GuidedWorkflowDefinition>[
    GuidedWorkflowDefinition(
      id: 'workout.plan.create',
      titleAr: 'إنشاء برنامج تدريب',
      titleEn: 'Create a workout plan',
      requiredPermission: AppPermissionCatalog.workoutPlansCreate,
      additionalPermissions: {AppPermissionCatalog.workoutPlansView},
      aliasesAr: [
        'عايز اعمل نظام تدريب',
        'إنشاء نظام تدريب',
        'برنامج تمرين جديد',
        'جدول تدريب جديد',
      ],
      aliasesEn: [
        'create a workout plan',
        'new training plan',
        'build a workout',
      ],
      steps: [
        GuidedWorkflowStep(
          id: 'open-workout-editor',
          route: AppRouteId.workoutPlans,
          titleAr: 'ابدأ إنشاء البرنامج',
          titleEn: 'Start the workout plan',
          instructionAr:
              'افتح محرر برنامج التدريب. لن تُحفظ بيانات قبل مراجعتك واختيار الحفظ داخل المحرر.',
          instructionEn:
              'Open the workout editor. Nothing is saved until you review and choose a save action in the editor.',
          targetId: 'program.workout.create',
          requiredCompletionEvent: 'workout.plan.create.opened',
        ),
        GuidedWorkflowStep(
          id: 'workout-beneficiary',
          route: AppRouteId.workoutPlans,
          titleAr: 'اختر المستفيد',
          titleEn: 'Choose the beneficiary',
          instructionAr:
              'اختر عضوًا من النتائج المتاحة أو أدخل بيانات مستفيد خارجي إذا كان ذلك مدعومًا. اختيار العضو يتطلب صلاحية قراءة الأعضاء.',
          instructionEn:
              'Select an available member or enter an external beneficiary when supported. Selecting a member requires member-read permission.',
          targetId: 'program.workout.stage.0',
        ),
        GuidedWorkflowStep(
          id: 'workout-details',
          route: AppRouteId.workoutPlans,
          titleAr: 'أدخل تفاصيل التدريب',
          titleEn: 'Enter workout details',
          instructionAr:
              'أدخل عنوانًا ثم راجع الهدف والمستوى وتاريخ البداية والمدة وأيام التدريب الأسبوعية. يتحقق المحرر من العنوان والمستفيد قبل الانتقال.',
          instructionEn:
              'Enter a title and review the goal, experience level, start date, duration, and weekly training days. The editor validates the title and beneficiary before moving on.',
          targetId: 'program.workout.stage.1',
        ),
        GuidedWorkflowStep(
          id: 'workout-schedule',
          route: AppRouteId.workoutPlans,
          titleAr: 'ابنِ الجدول الأسبوعي',
          titleEn: 'Build the weekly schedule',
          instructionAr:
              'أضف أيام التدريب أو الراحة واختر التمارين. راجع المجموعات والتكرارات والأوزان والراحة والمدة والإيقاع والتعليمات قبل المتابعة.',
          instructionEn:
              'Add training or rest days and select exercises. Review sets, repetitions, weights, rest, duration, tempo, and instructions before continuing.',
          targetId: 'program.workout.stage.2',
        ),
        GuidedWorkflowStep(
          id: 'workout-exercise-add',
          route: AppRouteId.workoutPlans,
          titleAr: 'أضف تمرينًا للجدول',
          titleEn: 'Add an exercise',
          instructionAr:
              'اختر يوم التدريب ثم أضف تمرينًا من المكتبة. سيظهر التمرين في اليوم بعد إضافته.',
          instructionEn:
              'Choose a training day, then add an exercise from the library. The selected exercise appears in that day after it is added.',
          targetId: 'program.workout.exercise.add',
          requiredCompletionEvent: 'workout.plan.create.exercise.added',
        ),
        GuidedWorkflowStep(
          id: 'workout-exercise-prescription',
          route: AppRouteId.workoutPlans,
          titleAr: 'اضبط تفاصيل التمرين',
          titleEn: 'Set exercise parameters',
          instructionAr:
              'افتح بطاقة التمرين وراجع المجموعات والتكرارات والوزن والراحة والمدة والإيقاع. أدخل قيمة صالحة قبل المتابعة.',
          instructionEn:
              'Expand the exercise card and review sets, reps, weight, rest, duration, and tempo. Change a valid prescription value before continuing.',
          targetId: 'program.workout.exercise.prescription',
          requiredCompletionEvent:
              'workout.plan.create.exercise.prescriptionChanged',
        ),
        GuidedWorkflowStep(
          id: 'workout-exercise-order',
          route: AppRouteId.workoutPlans,
          titleAr: 'راجع ترتيب التمارين',
          titleEn: 'Review exercise order',
          instructionAr:
              'استخدم مقبض السحب لترتيب تمارين اليوم. إعادة الترتيب اختيارية إذا كان اليوم يحتوي تمرينًا واحدًا فقط.',
          instructionEn:
              'Use the drag handle to arrange the exercises for this day. Reordering is optional when the day contains only one exercise.',
          targetId: 'program.workout.exercise.order',
        ),
        GuidedWorkflowStep(
          id: 'workout-review-save',
          route: AppRouteId.workoutPlans,
          titleAr: 'راجع واحفظ البرنامج',
          titleEn: 'Review and save the plan',
          instructionAr:
              'راجع المعاينة ثم احفظ كمسودة أو نشط. يكتمل الإرشاد فقط بعد نجاح المستودع في حفظ الخطة؛ فشل الحفظ يبقي المحرر مفتوحًا.',
          instructionEn:
              'Review the preview and save as draft or active. Guidance completes only after the repository saves successfully; a failed save keeps the editor open.',
          targetId: 'program.workout.save',
          requiredCompletionEvent: 'workout.plan.create.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'nutrition.plan.create',
      titleAr: 'إنشاء برنامج غذائي',
      titleEn: 'Create a nutrition plan',
      requiredPermission: AppPermissionCatalog.nutritionPlansCreate,
      additionalPermissions: {AppPermissionCatalog.nutritionPlansView},
      aliasesAr: [
        'عايز اعمل نظام غذائي',
        'إنشاء نظام غذائي',
        'برنامج تغذية جديد',
        'خطة وجبات جديدة',
      ],
      aliasesEn: [
        'create a nutrition plan',
        'new meal plan',
        'build a diet plan',
      ],
      steps: [
        GuidedWorkflowStep(
          id: 'open-nutrition-editor',
          route: AppRouteId.nutritionPlans,
          titleAr: 'ابدأ إنشاء البرنامج الغذائي',
          titleEn: 'Start the nutrition plan',
          instructionAr:
              'افتح محرر البرنامج الغذائي. سيظل الحفظ والتفعيل بقرارك ومن خلال التحقق الموجود.',
          instructionEn:
              'Open the nutrition editor. Saving and activation remain under your control and use the existing validation.',
          targetId: 'program.nutrition.create',
          requiredCompletionEvent: 'nutrition.plan.create.opened',
        ),
        GuidedWorkflowStep(
          id: 'nutrition-beneficiary',
          route: AppRouteId.nutritionPlans,
          titleAr: 'اختر المستفيد',
          titleEn: 'Choose the beneficiary',
          instructionAr:
              'اختر عضوًا متاحًا أو أدخل مستفيدًا خارجيًا حسب الخيارات الحالية. معلومات العضو مقيدة بصلاحية قراءة الأعضاء.',
          instructionEn:
              'Select an available member or enter an external beneficiary using the current options. Member information is permission-gated.',
          targetId: 'program.nutrition.stage.0',
        ),
        GuidedWorkflowStep(
          id: 'nutrition-details',
          route: AppRouteId.nutritionPlans,
          titleAr: 'أدخل بيانات الخطة',
          titleEn: 'Enter plan details',
          instructionAr:
              'أدخل عنوان الخطة وهدفها وتواريخها، وراجع القياسات المتاحة. لا تعتمد على قياس غير مسجل أو قيمة غير مؤكدة.',
          instructionEn:
              'Enter a plan title, goal, and dates, then review available measurements. Do not assume an unrecorded or unverified measurement.',
          targetId: 'program.nutrition.stage.1',
        ),
        GuidedWorkflowStep(
          id: 'nutrition-energy',
          route: AppRouteId.nutritionPlans,
          titleAr: 'راجع حساب الطاقة',
          titleEn: 'Review energy calculation',
          instructionAr:
              'اختر طريقة الحساب ومستوى النشاط وراجع BMR/TDEE والتعديل المستهدف وفق البيانات المتاحة. المساعد يشرح حسابات التطبيق ولا يقدم توصية طبية.',
          instructionEn:
              'Select the calculation method and activity level, then review BMR/TDEE and the target adjustment using available data. This guide explains app calculations, not medical advice.',
          targetId: 'program.nutrition.stage.2',
        ),
        GuidedWorkflowStep(
          id: 'nutrition-macros',
          route: AppRouteId.nutritionPlans,
          titleAr: 'راجع توزيع الماكروز',
          titleEn: 'Review macro distribution',
          instructionAr:
              'اختر طريقة الإدخال بالنسب أو الجرامات. راجع مجموع النسب أو تطابق سعرات العناصر مع التحذير الذي يعرضه المحرر.',
          instructionEn:
              'Choose percentage or gram input. Review the percentage total or macro-energy consistency warnings shown by the editor.',
          targetId: 'program.nutrition.stage.3',
        ),
        GuidedWorkflowStep(
          id: 'nutrition-meals',
          route: AppRouteId.nutritionPlans,
          titleAr: 'أنشئ الوجبات',
          titleEn: 'Build the meals',
          instructionAr:
              'أضف الوجبات والأغذية من المكتبة، واضبط الكميات والوحدات والترتيب. يظل تجاوز سعرات الوجبات للهدف خاضعًا لمنع المحرر.',
          instructionEn:
              'Add meals and foods from the library, then set quantities, units, and order. The editor continues to block meal calories above the target.',
          targetId: 'program.nutrition.meal.add',
        ),
        GuidedWorkflowStep(
          id: 'nutrition-meal-add',
          route: AppRouteId.nutritionPlans,
          titleAr: 'أضف وجبة',
          titleEn: 'Add a meal',
          instructionAr:
              'أضف وجبة باستخدام الأداة المخصصة. ستظهر في قائمة الوجبات بعد إضافتها.',
          instructionEn:
              'Add a meal with the Add Meal control. The new meal appears in the meal list after the editor accepts it.',
          targetId: 'program.nutrition.meal.add',
          requiredCompletionEvent: 'nutrition.plan.create.meal.added',
        ),
        GuidedWorkflowStep(
          id: 'nutrition-food-add',
          route: AppRouteId.nutritionPlans,
          titleAr: 'أضف طعامًا من المكتبة',
          titleEn: 'Add a food from the library',
          instructionAr:
              'اختر طعامًا من المكتبة لإضافته إلى الوجبة المحددة. تظل صلاحية العرض والتحقق الحاليين مطبقين.',
          instructionEn:
              'Select a food from the library to add it to the selected meal. Existing permission and calorie validation remain in force.',
          targetId: 'program.nutrition.food.add',
          requiredCompletionEvent: 'nutrition.plan.create.food.added',
        ),
        GuidedWorkflowStep(
          id: 'nutrition-food-portion',
          route: AppRouteId.nutritionPlans,
          titleAr: 'راجع الكمية والوحدة',
          titleEn: 'Set the food quantity and unit',
          instructionAr:
              'أدخل كمية صالحة وراجع وحدة الحصة أو الجرامات إذا كانت متاحة. تتحدث المجاميع الغذائية بعد التغيير.',
          instructionEn:
              'Enter a valid portion quantity and review serving or grams when supported. Nutrition totals update after the change.',
          targetId: 'program.nutrition.food.quantity',
          requiredCompletionEvent: 'nutrition.plan.create.food.quantityChanged',
        ),
        GuidedWorkflowStep(
          id: 'nutrition-food-order',
          route: AppRouteId.nutritionPlans,
          titleAr: 'راجع ترتيب الطعام والوجبات',
          titleEn: 'Review food and meal order',
          instructionAr:
              'استخدم مقابض السحب لترتيب الأطعمة داخل الوجبة والوجبات داخل الخطة عند الحاجة.',
          instructionEn:
              'Use the drag handles to order foods within a meal and meals within the plan when the order needs changing.',
          targetId: 'program.nutrition.food.order',
        ),
        GuidedWorkflowStep(
          id: 'nutrition-meal-order',
          route: AppRouteId.nutritionPlans,
          titleAr: 'راجع ترتيب الوجبات',
          titleEn: 'Review meal order',
          instructionAr:
              'استخدم مقابض السحب في قائمة الوجبات لتحديد ترتيبها داخل الخطة.',
          instructionEn:
              'Use the meal list drag handles to choose the order of meals in the plan.',
          targetId: 'program.nutrition.meal.order',
        ),
        GuidedWorkflowStep(
          id: 'nutrition-preview',
          route: AppRouteId.nutritionPlans,
          titleAr: 'راجع المعاينة',
          titleEn: 'Review the preview',
          instructionAr:
              'راجع ملخص الخطة ومعاينة PDF والملاحظات قبل الحفظ. يمكنك الرجوع للخطوات السابقة لتصحيحها.',
          instructionEn:
              'Review the plan summary, PDF preview, and warnings before saving. You can return to earlier stages to correct details.',
          targetId: 'program.nutrition.stage.5',
        ),
        GuidedWorkflowStep(
          id: 'nutrition-save',
          route: AppRouteId.nutritionPlans,
          titleAr: 'احفظ المسودة أو فعّل الخطة',
          titleEn: 'Save a draft or activate the plan',
          instructionAr:
              'اختر حفظ كمسودة أو حفظ نشط بعد المراجعة. لا يكتمل الإرشاد إلا بعد تأكيد نجاح الحفظ الفعلي.',
          instructionEn:
              'Choose draft save or active save after review. Guidance completes only after the actual save succeeds.',
          targetId: 'program.nutrition.save',
          requiredCompletionEvent: 'nutrition.plan.create.saved',
        ),
      ],
    ),
  ];

  static final _programEditWorkflows = <GuidedWorkflowDefinition>[
    _programEditWorkflow(
      prefix: 'workout',
      route: AppRouteId.workoutPlans,
      titleAr: 'تعديل برنامج تدريب موجود',
      titleEn: 'Edit an existing workout plan',
      permission: AppPermissionCatalog.workoutPlansEdit,
      stageTitlesAr: const ['المستفيد', 'تفاصيل البرنامج', 'جدول التدريب'],
      stageTitlesEn: const ['Beneficiary', 'Plan details', 'Workout schedule'],
      aliasesAr: const [
        'تعديل خطة تدريب',
        'تعديل برنامج تدريب',
        'تعديل جدول تمرين',
        'عايز أعدل خطة تدريب',
        'عايز اعدل خطة تدريب',
      ],
      aliasesEn: const ['edit a workout plan', 'edit training plan'],
    ),
    _programEditWorkflow(
      prefix: 'nutrition',
      route: AppRouteId.nutritionPlans,
      titleAr: 'تعديل برنامج غذائي موجود',
      titleEn: 'Edit an existing nutrition plan',
      permission: AppPermissionCatalog.nutritionPlansEdit,
      stageTitlesAr: const [
        'المستفيد',
        'تفاصيل الخطة',
        'حساب الطاقة',
        'توزيع المغذيات',
        'الوجبات والأطعمة',
        'المراجعة والمعاينة',
      ],
      stageTitlesEn: const [
        'Beneficiary',
        'Plan details',
        'Energy calculation',
        'Macro distribution',
        'Meals and foods',
        'Review and preview',
      ],
      aliasesAr: const [
        'تعديل خطة غذائية',
        'تعديل برنامج غذائي',
        'تعديل نظام غذائي',
        'عايز أعدل نظام غذائي',
        'عايز اعدل نظام غذائي',
      ],
      aliasesEn: const [
        'edit a nutrition plan',
        'edit meal plan',
        'edit diet plan',
      ],
    ),
  ];

  // Program lists share the same management, status, archive, and PDF surface.
  // Keep the behavior reusable while retaining module-specific permissions,
  // route IDs, copy, and trusted completion events.
  static final _programManagementWorkflows = <GuidedWorkflowDefinition>[
    for (final definition in [
      (
        prefix: 'workout',
        route: AppRouteId.workoutPlans,
        view: AppPermissionCatalog.workoutPlansView,
        edit: AppPermissionCatalog.workoutPlansEdit,
        archive: AppPermissionCatalog.workoutPlansArchive,
        print: AppPermissionCatalog.workoutPlansPrint,
        nameAr: 'برنامج التدريب',
        nameEn: 'workout plan',
      ),
      (
        prefix: 'nutrition',
        route: AppRouteId.nutritionPlans,
        view: AppPermissionCatalog.nutritionPlansView,
        edit: AppPermissionCatalog.nutritionPlansEdit,
        archive: AppPermissionCatalog.nutritionPlansArchive,
        print: AppPermissionCatalog.nutritionPlansPrint,
        nameAr: 'البرنامج الغذائي',
        nameEn: 'nutrition plan',
      ),
    ])
      ..._programManagementWorkflowsFor(
        prefix: definition.prefix,
        route: definition.route,
        viewPermission: definition.view,
        editPermission: definition.edit,
        archivePermission: definition.archive,
        printPermission: definition.print,
        nameAr: definition.nameAr,
        nameEn: definition.nameEn,
      ),
  ];

  static List<GuidedWorkflowDefinition> _programManagementWorkflowsFor({
    required String prefix,
    required AppRouteId route,
    required String viewPermission,
    required String editPermission,
    required String archivePermission,
    required String printPermission,
    required String nameAr,
    required String nameEn,
  }) {
    final statusId = '$prefix.plan.status';
    final archiveId = '$prefix.plan.archive';
    final pdfId = '$prefix.plan.pdf';
    final searchTarget = 'program.$prefix.plans.search';
    final listTarget = 'program.$prefix.management.list';
    return [
      GuidedWorkflowDefinition(
        id: statusId,
        titleAr: 'تغيير حالة $nameAr',
        titleEn: 'Change $nameEn status',
        requiredPermission: editPermission,
        additionalPermissions: {viewPermission},
        aliasesAr: [
          'تغيير حالة $nameAr',
          'تفعيل $nameAr',
          'إيقاف $nameAr',
          'تغيير حالة الخطة',
        ],
        aliasesEn: [
          'change $nameEn status',
          'activate $nameEn',
          'stop $nameEn',
        ],
        steps: [
          GuidedWorkflowStep(
            id: '$prefix-status-find',
            route: route,
            titleAr: 'اعثر على الخطة',
            titleEn: 'Find the plan',
            instructionAr:
                'ابحث باسم الخطة أو استخدم مرشحات الحالة لتحديد السجل الصحيح قبل أي تغيير.',
            instructionEn:
                'Search by plan name or use the status filters to identify the correct record before changing it.',
            targetId: searchTarget,
          ),
          GuidedWorkflowStep(
            id: '$prefix-status-update',
            route: route,
            titleAr: 'اختر الحالة الجديدة',
            titleEn: 'Choose the new status',
            instructionAr:
                'من قائمة الحالة في صف الخطة اختر المسودة أو نشط أو مكتمل أو متوقف. لا يكتمل الإرشاد إلا بعد نجاح الحفظ وتسجيل نتيجة العملية.',
            instructionEn:
                'Use the plan row status menu to choose Draft, Active, Completed, or Stopped. Guidance completes only after the save and audit operation succeeds.',
            targetId: listTarget,
            requiredCompletionEvent: '$statusId.saved',
          ),
        ],
      ),
      GuidedWorkflowDefinition(
        id: archiveId,
        titleAr: 'أرشفة $nameAr',
        titleEn: 'Archive $nameEn',
        requiredPermission: archivePermission,
        additionalPermissions: {viewPermission},
        aliasesAr: [
          'أرشفة $nameAr',
          prefix == 'workout' ? 'أرشفة خطة تدريب' : 'أرشفة خطة غذائية',
          'أرشف الخطة',
          'نقل الخطة للأرشيف',
        ],
        aliasesEn: ['archive $nameEn', 'archive plan'],
        steps: [
          GuidedWorkflowStep(
            id: '$prefix-archive-find',
            route: route,
            titleAr: 'اعثر على الخطة المطلوب أرشفتها',
            titleEn: 'Find the plan to archive',
            instructionAr:
                'ابحث عن الخطة المقصودة وتأكد من اسمها ومستفيدها. الأرشفة تتطلب صلاحية الأرشفة وتأكيدك.',
            instructionEn:
                'Find the intended plan and check its name and beneficiary. Archiving requires archive permission and your confirmation.',
            targetId: searchTarget,
          ),
          GuidedWorkflowStep(
            id: '$prefix-archive-confirm',
            route: route,
            titleAr: 'راجع وأكد الأرشفة',
            titleEn: 'Review and confirm archiving',
            instructionAr:
                'اختر الأرشفة من صف السجل ثم راجع نافذة التأكيد. الإلغاء يوقف الإرشاد، والفشل يبقيه متاحًا لإعادة المحاولة.',
            instructionEn:
                'Choose Archive on the record row and review the confirmation. Cancel exits the guide; a failed operation leaves it available for retry.',
            targetId: listTarget,
            requiredCompletionEvent: '$archiveId.archived',
          ),
        ],
      ),
      GuidedWorkflowDefinition(
        id: pdfId,
        titleAr: 'معاينة وتصدير $nameAr',
        titleEn: 'Preview and export $nameEn',
        requiredPermission: printPermission,
        additionalPermissions: {viewPermission},
        aliasesAr: [
          'معاينة وطباعة $nameAr',
          prefix == 'workout' ? 'تصدير PDF تدريب' : 'تصدير PDF غذائي',
          'تصدير PDF للخطة',
          'طباعة الخطة',
        ],
        aliasesEn: [
          'preview and export $nameEn',
          'print plan',
          'export plan PDF',
        ],
        steps: [
          GuidedWorkflowStep(
            id: '$prefix-pdf-select',
            route: route,
            titleAr: 'اختر الخطة',
            titleEn: 'Select the plan',
            instructionAr:
                'ابحث عن الخطة المطلوبة، ثم افتح زر PDF في صفها. تُراجع صلاحية الطباعة قبل فتح المعاينة.',
            instructionEn:
                'Find the intended plan and open its PDF action. Print permission is checked before the preview opens.',
            targetId: listTarget,
            requiredCompletionEvent: '$pdfId.opened',
          ),
          GuidedWorkflowStep(
            id: '$prefix-pdf-preview',
            route: route,
            titleAr: 'راجع معاينة المستند',
            titleEn: 'Review the document preview',
            instructionAr:
                'راجع بيانات الخطة والإصدار والصفحات والخيارات المتاحة. يمكنك الرجوع قبل التصدير.',
            instructionEn:
                'Review the plan details, version, pages, and available options. You can go back before exporting.',
            targetId: 'program.$prefix.pdf.preview',
          ),
          GuidedWorkflowStep(
            id: '$prefix-pdf-export',
            route: route,
            titleAr: 'احفظ PDF أو اطبعه',
            titleEn: 'Save or print the PDF',
            instructionAr:
                'اختر حفظ PDF أو الطباعة. يكتمل الإرشاد بعد نجاح خدمة الحفظ أو الطباعة فقط؛ فشل التصدير يبقي المعاينة مفتوحة.',
            instructionEn:
                'Choose Save PDF or Print. Guidance completes only after the save or print service succeeds; export failures keep the preview open.',
            targetId: 'program.$prefix.pdf.actions',
            requiredCompletionEvent: '$pdfId.exported',
          ),
        ],
      ),
    ];
  }

  static GuidedWorkflowDefinition _programEditWorkflow({
    required String prefix,
    required AppRouteId route,
    required String titleAr,
    required String titleEn,
    required String permission,
    required List<String> stageTitlesAr,
    required List<String> stageTitlesEn,
    required List<String> aliasesAr,
    required List<String> aliasesEn,
  }) {
    final id = '$prefix.plan.edit';
    return GuidedWorkflowDefinition(
      id: id,
      titleAr: titleAr,
      titleEn: titleEn,
      requiredPermission: permission,
      additionalPermissions: {
        prefix == 'workout'
            ? AppPermissionCatalog.workoutPlansView
            : AppPermissionCatalog.nutritionPlansView,
      },
      aliasesAr: aliasesAr,
      aliasesEn: aliasesEn,
      steps: [
        GuidedWorkflowStep(
          id: 'select-$prefix-plan-to-edit',
          route: route,
          titleAr: 'اختر الخطة المطلوب تعديلها',
          titleEn: 'Select the plan to edit',
          instructionAr:
              'ابحث عن الخطة المطلوبة ثم اختر إجراء التعديل في صفها. يتحقق النظام من صلاحية التعديل عند فتح السجل.',
          instructionEn:
              'Find the plan and choose Edit in its row. Access is checked again before the record opens.',
          targetId: 'program.$prefix.plans.search',
          requiredCompletionEvent: '$id.selected',
        ),
        for (var index = 0; index < stageTitlesEn.length; index++)
          GuidedWorkflowStep(
            id: '$prefix-edit-stage-$index',
            route: route,
            titleAr: 'راجع ${stageTitlesAr[index]}',
            titleEn: 'Review ${stageTitlesEn[index].toLowerCase()}',
            instructionAr:
                'راجع بيانات هذه المرحلة وعدّل المطلوب. تبقى قواعد التحقق الحالية مطبقة، ولا تُحفظ التغييرات قبل اختيار الحفظ.',
            instructionEn:
                'Review and update this stage as needed. Existing validation remains active; changes are not saved until you choose a save action.',
            targetId: 'program.$prefix.stage.$index',
          ),
        GuidedWorkflowStep(
          id: '$prefix-edit-save',
          route: route,
          titleAr: 'راجع واحفظ التعديلات',
          titleEn: 'Review and save the changes',
          instructionAr:
              'راجع التعديلات واختر الحفظ. لا يكتمل الإرشاد إلا بعد نجاح حفظ الخطة فعليًا؛ عند الفشل يبقى المحرر متاحًا للتصحيح وإعادة المحاولة.',
          instructionEn:
              'Review the changes and save. Guidance completes only after the plan is actually saved; a failure leaves the editor available for correction and retry.',
          targetId: 'program.$prefix.save',
          requiredCompletionEvent: '$id.saved',
        ),
      ],
    );
  }

  static final workflows = <GuidedWorkflowDefinition>[
    ..._programWorkflows,
    ..._programEditWorkflows,
    ..._programManagementWorkflows,
    GuidedWorkflowDefinition(
      id: 'employee.account.create',
      titleAr: 'إنشاء حساب موظف',
      titleEn: 'Create an employee account',
      requiredPermission: AppPermissionCatalog.usersView,
      aliasesAr: [
        'إضافة موظف',
        'عايز أضيف موظف',
        'إنشاء حساب لموظف',
        'مستخدم جديد',
      ],
      aliasesEn: [
        'add an employee',
        'create staff account',
        'new employee account',
      ],
      steps: [
        GuidedWorkflowStep(
          id: 'open-account-form',
          route: AppRouteId.usersAccess,
          titleAr: 'افتح نموذج الحساب',
          titleEn: 'Open the account form',
          instructionAr:
              'اختر إنشاء موظف لفتح النموذج الحالي. إدارة الحسابات متاحة للمالك فقط.',
          instructionEn:
              'Choose Create employee to open the existing form. Account administration is owner-only.',
          targetId: 'employee.account.create',
          requiredCompletionEvent: 'employee.account.create.open',
        ),
        GuidedWorkflowStep(
          id: 'account-identity',
          route: AppRouteId.usersAccess,
          titleAr: 'أدخل بيانات الحساب',
          titleEn: 'Enter account identity',
          instructionAr:
              'أدخل الاسم واسم الدخول. اسم الدخول يجب أن يتكون من 3 إلى 40 حرفًا أو رقمًا أو . أو _ أو -، ورقم الهاتف اختياري ويخضع للتحقق الموجود.',
          instructionEn:
              'Enter the display name and username. Usernames accept 3–40 letters, digits, dots, underscores, or hyphens; phone is optional and uses the existing validator.',
          targetId: 'employee.account.name',
        ),
        GuidedWorkflowStep(
          id: 'account-username',
          route: AppRouteId.usersAccess,
          titleAr: 'حدد اسم الدخول',
          titleEn: 'Set the login name',
          instructionAr:
              'استخدم اسم دخول فريدًا مطابقًا لقواعد النموذج. سيظهر تنبيه إذا كان الاسم مستخدمًا بالفعل.',
          instructionEn:
              'Choose a unique username that matches the form rules. The existing validation reports a username already in use.',
          targetId: 'employee.account.username',
        ),
        GuidedWorkflowStep(
          id: 'account-phone',
          route: AppRouteId.usersAccess,
          titleAr: 'أدخل الهاتف عند الحاجة',
          titleEn: 'Add a phone if needed',
          instructionAr:
              'رقم الهاتف اختياري؛ إذا أدخلته يجب أن يجتاز التحقق الحالي.',
          instructionEn:
              'Phone is optional. If provided, it must pass the current validation.',
          targetId: 'employee.account.phone',
        ),
        GuidedWorkflowStep(
          id: 'account-access',
          route: AppRouteId.usersAccess,
          titleAr: 'راجع الدور والفروع',
          titleEn: 'Review role and branches',
          instructionAr:
              'اختر الدور والفروع المسموح بها وحدد فرعًا افتراضيًا من بينها. يعرض النموذج صلاحيات الدور الفعلية قبل الحفظ.',
          instructionEn:
              'Choose a role and allowed branches, then select a default branch from that set. The form previews the role capabilities before saving.',
          targetId: 'employee.account.role',
        ),
        GuidedWorkflowStep(
          id: 'account-branches',
          route: AppRouteId.usersAccess,
          titleAr: 'حدد نطاق الفروع',
          titleEn: 'Set branch access',
          instructionAr:
              'فعّل الفروع المسموح بها، ثم تأكد أن الفرع الافتراضي واحد منها. يجب تعيين فرع واحد على الأقل.',
          instructionEn:
              'Select the allowed branches and make sure the default branch is one of them. At least one branch is required.',
          targetId: 'employee.account.branches',
        ),
        GuidedWorkflowStep(
          id: 'account-credential',
          route: AppRouteId.usersAccess,
          titleAr: 'راجع كلمة المرور المؤقتة',
          titleEn: 'Review the temporary password',
          instructionAr:
              'كلمة المرور المؤقتة اختيارية؛ عند تركها فارغة ينشئ النظام كلمة مؤقتة ويطلب تغييرها عند أول تسجيل دخول. تظهر مرة واحدة فقط.',
          instructionEn:
              'A temporary password is optional. If left blank, the application generates one and requires a change at first sign-in. It is shown only once.',
          targetId: 'employee.account.password',
        ),
        GuidedWorkflowStep(
          id: 'save-account',
          route: AppRouteId.usersAccess,
          titleAr: 'احفظ الحساب',
          titleEn: 'Save the account',
          instructionAr:
              'راجع البيانات ثم احفظ. لا يكتمل الإرشاد إلا بعد نجاح خدمة إنشاء الحساب وظهور نتيجة النجاح.',
          instructionEn:
              'Review the details and save. Guidance completes only after the account creation service succeeds and returns its result.',
          targetId: 'employee.account.save',
          requiredCompletionEvent: 'employee.account.create.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'employee.permissions.update',
      titleAr: 'مراجعة صلاحيات موظف',
      titleEn: 'Review an employee permissions',
      requiredPermission: AppPermissionCatalog.usersView,
      additionalPermissions: {'users.permissions.manage'},
      aliasesAr: [
        'إدارة صلاحيات موظف',
        'تعديل صلاحيات مستخدم',
        'مراجعة صلاحيات الموظفين',
        'عايز أعدل صلاحيات موظف',
      ],
      aliasesEn: [
        'manage employee permissions',
        'edit staff permissions',
        'review user permissions',
      ],
      steps: [
        GuidedWorkflowStep(
          id: 'open-permissions-tab',
          route: AppRouteId.usersAccess,
          titleAr: 'افتح تبويب الصلاحيات',
          titleEn: 'Open the permissions tab',
          instructionAr:
              'اختر تبويب الصلاحيات. إدارة حسابات الموظفين وتفويض الصلاحيات للمالك فقط.',
          instructionEn:
              'Open the Permissions tab. Employee account and permission administration are owner-only.',
          targetId: 'employee.permissions.tab',
          requiredCompletionEvent: 'employee.permissions.update.open',
        ),
        GuidedWorkflowStep(
          id: 'select-permission-account',
          route: AppRouteId.usersAccess,
          titleAr: 'اختر حساب الموظف',
          titleEn: 'Select the employee account',
          instructionAr:
              'اختر حسابًا نشطًا غير المالك لمراجعة صلاحياته الفعلية.',
          instructionEn:
              'Choose an active non-owner account to review its effective permissions.',
          targetId: 'employee.permissions.employee',
        ),
        GuidedWorkflowStep(
          id: 'review-permission-matrix',
          route: AppRouteId.usersAccess,
          titleAr: 'راجع مصفوفة الصلاحيات',
          titleEn: 'Review the permission matrix',
          instructionAr:
              'فعّل الشاشات والإجراءات المطلوبة فقط. صلاحيات المالك محمية ولا يمكن تفويضها، ويجب أن يحتفظ الموظف بإمكانية الوصول إلى شاشة واحدة على الأقل.',
          instructionEn:
              'Enable only the required screens and actions. Owner-only permissions cannot be delegated, and the account must retain access to at least one screen.',
          targetId: 'employee.permissions.matrix',
        ),
        GuidedWorkflowStep(
          id: 'save-permissions',
          route: AppRouteId.usersAccess,
          titleAr: 'احفظ التغييرات',
          titleEn: 'Save the changes',
          instructionAr:
              'راجع الصلاحيات ثم احفظ. لا يكتمل الإرشاد إلا بعد نجاح حفظ المستودع وتسجيل نتيجة العملية.',
          instructionEn:
              'Review the selected permissions and save. Guidance completes only after the repository save succeeds.',
          targetId: 'employee.permissions.save',
          requiredCompletionEvent: 'employee.permissions.update.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'employee.account.edit',
      titleAr: 'تعديل حساب موظف',
      titleEn: 'Edit an employee account',
      requiredPermission: AppPermissionCatalog.usersView,
      additionalPermissions: {'users.accounts.manage'},
      aliasesAr: ['تعديل موظف', 'تعديل حساب مستخدم', 'تغيير بيانات موظف'],
      aliasesEn: ['edit employee', 'edit staff account', 'update employee'],
      steps: [
        GuidedWorkflowStep(
          id: 'find-account-to-edit',
          route: AppRouteId.usersAccess,
          titleAr: 'ابحث عن الحساب',
          titleEn: 'Find the account',
          instructionAr:
              'ابحث بالاسم أو اسم الدخول أو الهاتف. يعرض أول سجل مطابق هدف التعديل، ثم أعد التحقق من الحساب قبل الحفظ.',
          instructionEn:
              'Search by name, username, or phone. The first matching record exposes the edit target; verify the account before saving.',
          targetId: 'employee.account.search',
        ),
        GuidedWorkflowStep(
          id: 'open-account-editor',
          route: AppRouteId.usersAccess,
          titleAr: 'افتح تعديل الحساب',
          titleEn: 'Open account editing',
          instructionAr:
              'اختر تعديل الحساب المطابق. لا يمكن تعديل حساب المالك من هذا المسار.',
          instructionEn:
              'Choose Edit on the matching account. Owner accounts cannot be edited through this flow.',
          targetId: 'employee.account.edit',
          requiredCompletionEvent: 'employee.account.edit.open',
        ),
        GuidedWorkflowStep(
          id: 'review-account-access',
          route: AppRouteId.usersAccess,
          titleAr: 'راجع بيانات الحساب والفروع',
          titleEn: 'Review account and branch access',
          instructionAr:
              'راجع الاسم والهاتف والدور والفروع والفرع الافتراضي. يظل اسم الدخول ثابتًا وتبقى قيود المالك مطبقة.',
          instructionEn:
              'Review the name, phone, role, branches, and preferred branch. The username remains fixed and owner protections remain active.',
          targetId: 'employee.account.role',
        ),
        GuidedWorkflowStep(
          id: 'save-account-changes',
          route: AppRouteId.usersAccess,
          titleAr: 'احفظ التعديل',
          titleEn: 'Save the account changes',
          instructionAr:
              'احفظ التغييرات. يكتمل الإرشاد بعد نجاح تحديث الحساب وتسجيله في سجل التدقيق.',
          instructionEn:
              'Save the changes. Guidance completes after the account update succeeds and is recorded in audit history.',
          targetId: 'employee.account.save',
          requiredCompletionEvent: 'employee.account.edit.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'employee.account.status',
      titleAr: 'تغيير حالة حساب موظف',
      titleEn: 'Change an employee account status',
      requiredPermission: AppPermissionCatalog.usersView,
      additionalPermissions: {'users.accounts.manage'},
      aliasesAr: ['تعطيل حساب موظف', 'تفعيل حساب موظف', 'إيقاف مستخدم'],
      aliasesEn: [
        'disable employee',
        'enable employee account',
        'change staff status',
      ],
      steps: [
        GuidedWorkflowStep(
          id: 'find-account-status',
          route: AppRouteId.usersAccess,
          titleAr: 'ابحث عن الحساب المطلوب',
          titleEn: 'Find the account',
          instructionAr:
              'ابحث عن الموظف بالاسم أو اسم الدخول. لا يمكن تغيير حالة حساب المالك.',
          instructionEn:
              'Find the employee by name or username. Owner account status cannot be changed here.',
          targetId: 'employee.account.search',
        ),
        GuidedWorkflowStep(
          id: 'open-account-actions-status',
          route: AppRouteId.usersAccess,
          titleAr: 'افتح إجراءات الحساب',
          titleEn: 'Open account actions',
          instructionAr:
              'افتح قائمة إجراءات أول نتيجة مطابقة لمراجعة التفعيل أو التعطيل المتاح.',
          instructionEn:
              'Open the actions menu on the first matching result to review the available enable or disable operation.',
          targetId: 'employee.account.row.actions',
          requiredCompletionEvent: 'employee.account.actions.open',
        ),
        GuidedWorkflowStep(
          id: 'choose-account-status',
          route: AppRouteId.usersAccess,
          titleAr: 'اختر تغيير الحالة',
          titleEn: 'Choose the status change',
          instructionAr:
              'اختر التفعيل أو التعطيل الظاهر للحساب. سيعرض النظام تأكيدًا قبل التغيير.',
          instructionEn:
              'Choose the enable or disable action shown for this account. The application asks for confirmation before changing it.',
          targetId: 'employee.account.status.action',
          requiredCompletionEvent: 'employee.account.status.confirm.open',
        ),
        GuidedWorkflowStep(
          id: 'confirm-account-status',
          route: AppRouteId.usersAccess,
          titleAr: 'أكد تغيير الحالة',
          titleEn: 'Confirm the status change',
          instructionAr:
              'راجع الحساب ثم أكد التغيير. لا يكتمل الإرشاد إلا بعد نجاح تحديث المستودع.',
          instructionEn:
              'Review the account and confirm. Guidance completes only after the repository update succeeds.',
          targetId: 'employee.account.status.confirm',
          requiredCompletionEvent: 'employee.account.status.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'employee.account.password.reset',
      titleAr: 'إعادة تعيين كلمة مرور موظف',
      titleEn: 'Reset an employee password',
      requiredPermission: AppPermissionCatalog.usersView,
      additionalPermissions: {'users.accounts.manage'},
      aliasesAr: ['إعادة كلمة مرور موظف', 'نسيت كلمة مرور الموظف'],
      aliasesEn: ['reset employee password', 'reset staff password'],
      steps: [
        GuidedWorkflowStep(
          id: 'find-account-password',
          route: AppRouteId.usersAccess,
          titleAr: 'ابحث عن الحساب',
          titleEn: 'Find the account',
          instructionAr:
              'ابحث عن الحساب النشط. لا يتاح هذا الإجراء لحساب المالك أو الحساب المعطل.',
          instructionEn:
              'Find the active account. This action is unavailable for owner or disabled accounts.',
          targetId: 'employee.account.search',
        ),
        GuidedWorkflowStep(
          id: 'open-account-actions-password',
          route: AppRouteId.usersAccess,
          titleAr: 'افتح إجراءات الحساب',
          titleEn: 'Open account actions',
          instructionAr: 'افتح قائمة إجراءات الحساب النشط المطابق.',
          instructionEn:
              'Open the actions menu for the matching active account.',
          targetId: 'employee.account.row.actions',
          requiredCompletionEvent: 'employee.account.actions.open',
        ),
        GuidedWorkflowStep(
          id: 'reset-account-password',
          route: AppRouteId.usersAccess,
          titleAr: 'اختر إعادة تعيين كلمة المرور',
          titleEn: 'Choose password reset',
          instructionAr:
              'اختر الإجراء الظاهر. ينشئ النظام كلمة مؤقتة ويعرضها مرة واحدة بعد نجاح الخدمة.',
          instructionEn:
              'Choose the available action. The service creates a temporary password and displays it once after success.',
          targetId: 'employee.password.reset.action',
          requiredCompletionEvent: 'employee.password.reset.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'employee.audit.review',
      titleAr: 'مراجعة سجل تدقيق الحسابات',
      titleEn: 'Review account audit history',
      requiredPermission: AppPermissionCatalog.usersView,
      additionalPermissions: {'users.audit.view'},
      aliasesAr: ['سجل تدقيق المستخدمين', 'مراجعة تغييرات الحسابات'],
      aliasesEn: ['review user audit history', 'account audit log'],
      steps: [
        GuidedWorkflowStep(
          id: 'open-account-audit',
          route: AppRouteId.usersAccess,
          titleAr: 'افتح سجل التدقيق',
          titleEn: 'Open the audit tab',
          instructionAr:
              'افتح تبويب التدقيق لعرض العمليات المتاحة لحسابات المستخدمين.',
          instructionEn:
              'Open the Audit tab to review the account operations available to this user.',
          targetId: 'employee.audit.tab',
          requiredCompletionEvent: 'employee.audit.open',
        ),
        GuidedWorkflowStep(
          id: 'review-account-audit-entries',
          route: AppRouteId.usersAccess,
          titleAr: 'راجع سجل العمليات',
          titleEn: 'Review the audit entries',
          instructionAr:
              'راجع نوع العملية والفاعل والتوقيت والنتيجة. لا يعرض هذا المسار بيانات سرية لكلمات المرور.',
          instructionEn:
              'Review the operation, actor, time, and outcome. This view does not reveal secret password data.',
          targetId: 'employee.audit.entries',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'member.registration',
      titleAr: 'تسجيل عضو واشتراك',
      titleEn: 'Register a member and subscription',
      requiredPermission: AppPermissionCatalog.membersCreate,
      additionalPermissions: {AppPermissionCatalog.subscriptionCreate},
      steps: [
        GuidedWorkflowStep(
          id: 'open-form',
          route: AppRouteId.members,
          titleAr: 'افتح نموذج التسجيل',
          titleEn: 'Open the registration form',
          instructionAr:
              'اختر إضافة عضو لفتح النموذج الحالي. هذا المسار ينشئ ملف العضو واشتراكًا مسعّرًا ضمن العملية نفسها؛ يتطلب صلاحية إنشاء كليهما.',
          instructionEn:
              'Choose Add member to open the current form. This operation creates a member profile and priced subscription together and requires both create permissions.',
          targetId: 'members.add',
          requiredCompletionEvent: 'member.registration.open',
        ),
        GuidedWorkflowStep(
          id: 'member-name',
          route: AppRouteId.members,
          titleAr: 'الاسم الكامل',
          titleEn: 'Full name',
          instructionAr:
              'أدخل اسم العضو. النموذج الحالي يتحقق من وجود الاسم قبل الحفظ.',
          instructionEn:
              'Enter the member name. The current form validates that a name is present before saving.',
          targetId: 'member.registration.name',
          requiredCompletionEvent: 'member.registration.field.name.valid',
        ),
        GuidedWorkflowStep(
          id: 'member-phone',
          route: AppRouteId.members,
          titleAr: 'رقم الهاتف',
          titleEn: 'Phone number',
          instructionAr:
              'أدخل رقمًا بصيغة يقبلها التحقق الموجود. اتبع رسالة الحقل إذا كانت هناك قيمة غير صالحة.',
          instructionEn:
              'Enter a number accepted by the existing validation. Follow the field message if the value is invalid.',
          targetId: 'member.registration.phone',
          requiredCompletionEvent: 'member.registration.field.phone.valid',
        ),
        GuidedWorkflowStep(
          id: 'initial-package',
          route: AppRouteId.members,
          titleAr: 'اختر الباقة',
          titleEn: 'Choose the package',
          instructionAr:
              'اختر باقة نشطة. هذه الخطوة تنشئ الاشتراك الأولي ضمن تسجيل العضو نفسه، ولا توجد توصية تلقائية بالباقة.',
          instructionEn:
              'Choose an active package. This form creates the initial subscription with the member; it does not recommend a package automatically.',
          targetId: 'member.registration.package',
          requiredCompletionEvent: 'member.registration.field.package.valid',
        ),
        GuidedWorkflowStep(
          id: 'initial-membership-type',
          route: AppRouteId.members,
          titleAr: 'اختر نوع العضوية',
          titleEn: 'Choose the membership type',
          instructionAr:
              'اختر نوعًا متاحًا للباقة المحددة. السعر النشط المرتبط بهما مطلوب لإتمام الحفظ.',
          instructionEn:
              'Choose an available type for the selected package. Their active price is required to save.',
          targetId: 'member.registration.type',
          requiredCompletionEvent: 'member.registration.field.type.valid',
        ),
        GuidedWorkflowStep(
          id: 'subscription-start-date',
          route: AppRouteId.members,
          titleAr: 'راجع تاريخ البداية',
          titleEn: 'Review the start date',
          instructionAr:
              'تاريخ البداية الافتراضي هو تاريخ اليوم بحسب ساعة العمل؛ غيّره فقط إذا كان ذلك مقصودًا.',
          instructionEn:
              'The start date defaults to today using the business clock. Change it only when intended.',
          targetId: 'member.registration.startDate',
        ),
        GuidedWorkflowStep(
          id: 'save-member',
          route: AppRouteId.members,
          titleAr: 'راجع ثم احفظ',
          titleEn: 'Review and save',
          instructionAr:
              'راجع البيانات، ثم احفظ من النموذج. سيكتمل الإرشاد فقط بعد تأكيد نتيجة الحفظ الفعلية.',
          instructionEn:
              'Review the entered information and save from the form. This guide completes only after the actual save result is confirmed.',
          targetId: 'member.registration.save',
          requiredCompletionEvent: 'member.registration.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'member.profile.edit',
      titleAr: 'تعديل ملف عضو',
      titleEn: 'Edit a member profile',
      requiredPermission: AppPermissionCatalog.membersEdit,
      aliasesAr: ['تعديل بيانات عضو', 'تعديل ملف العضو', 'تغيير بيانات مشترك'],
      aliasesEn: ['edit member profile', 'update member details'],
      steps: [
        GuidedWorkflowStep(
          id: 'choose-member',
          route: AppRouteId.members,
          titleAr: 'اختر العضو',
          titleEn: 'Choose the member',
          instructionAr:
              'ابحث عن العضو ثم افتح قائمة إجراءاته واختر تعديل بيانات العضو. يتطلب ذلك صلاحية التعديل الفعلية.',
          instructionEn:
              'Find the member, open that row’s actions and choose Edit member details. Effective edit permission is required.',
          targetId: 'members.list',
          requiredCompletionEvent: 'member.profile.edit.open',
        ),
        GuidedWorkflowStep(
          id: 'edit-name',
          route: AppRouteId.members,
          titleAr: 'راجع الاسم',
          titleEn: 'Review the name',
          instructionAr:
              'عدّل الاسم إذا لزم. الاسم مطلوب، ولا يُحفظ الملف إذا تركته فارغًا.',
          instructionEn:
              'Update the name if needed. It is required and the profile cannot be saved empty.',
          targetId: 'member.edit.name',
          requiredCompletionEvent: 'member.profile.edit.field.name.valid',
        ),
        GuidedWorkflowStep(
          id: 'edit-phone',
          route: AppRouteId.members,
          titleAr: 'تحقق من الهاتف',
          titleEn: 'Check the phone number',
          instructionAr:
              'أدخل رقمًا صالحًا وغير مكرر وفق التحقق الحالي. يمكن إبقاء الرقم كما هو.',
          instructionEn:
              'Enter a valid, non-duplicate number under current validation. The existing number can remain unchanged.',
          targetId: 'member.edit.phone',
          requiredCompletionEvent: 'member.profile.edit.field.phone.valid',
        ),
        GuidedWorkflowStep(
          id: 'edit-notes',
          route: AppRouteId.members,
          titleAr: 'راجع الملاحظات الاختيارية',
          titleEn: 'Review optional notes',
          instructionAr:
              'الملاحظات اختيارية. يمكنك الانتقال مباشرة إذا لم ترغب بتغييرها.',
          instructionEn:
              'Notes are optional. Continue directly if you do not need to change them.',
          targetId: 'member.edit.notes',
        ),
        GuidedWorkflowStep(
          id: 'save-member-profile',
          route: AppRouteId.members,
          titleAr: 'احفظ التغييرات',
          titleEn: 'Save the changes',
          instructionAr:
              'راجع البيانات ثم احفظ. يكتمل الإرشاد فقط بعد نجاح الحفظ الفعلي؛ فشل الحفظ يترك النموذج متاحًا للتصحيح.',
          instructionEn:
              'Review and save. Guidance completes only after the actual save succeeds; a failed save leaves the form available for correction.',
          targetId: 'member.edit.save',
          requiredCompletionEvent: 'member.profile.edit.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'member.subscription.renew',
      titleAr: 'تجديد اشتراك عضو',
      titleEn: 'Renew a member subscription',
      requiredPermission: AppPermissionCatalog.membersRenew,
      aliasesAr: ['تجديد اشتراك', 'تجديد عضوية', 'تجديد باقة عضو'],
      aliasesEn: ['renew a subscription', 'renew membership'],
      steps: [
        GuidedWorkflowStep(
          id: 'choose-member-to-renew',
          route: AppRouteId.members,
          titleAr: 'اختر العضو',
          titleEn: 'Choose the member',
          instructionAr:
              'ابحث عن العضو وافتح تجديد الاشتراك من صفه. يتطلب الإجراء صلاحية التجديد، ويتحقق المستودع منها عند الحفظ.',
          instructionEn:
              'Find the member and open Renew from that row. Renewal permission is checked again by the repository on save.',
          targetId: 'members.list',
          requiredCompletionEvent: 'member.subscription.renew.open',
        ),
        GuidedWorkflowStep(
          id: 'renew-package',
          route: AppRouteId.members,
          titleAr: 'اختر الباقة',
          titleEn: 'Choose the package',
          instructionAr:
              'اختر باقة نشطة. يعرض النموذج الأنواع التي لها سعر نشط فقط.',
          instructionEn:
              'Choose an active package. The form only offers membership types with an active price.',
          targetId: 'member.renew.package',
          requiredCompletionEvent:
              'member.subscription.renew.field.package.valid',
        ),
        GuidedWorkflowStep(
          id: 'renew-membership-type',
          route: AppRouteId.members,
          titleAr: 'اختر نوع العضوية',
          titleEn: 'Choose the membership type',
          instructionAr:
              'اختر نوعًا متاحًا للباقة. تحدد المدة وقاعدة الانتهاء والسعر الحالي.',
          instructionEn:
              'Choose a type available for this package. It determines the duration, expiry rule and current price.',
          targetId: 'member.renew.type',
          requiredCompletionEvent: 'member.subscription.renew.field.type.valid',
        ),
        GuidedWorkflowStep(
          id: 'renew-start-date',
          route: AppRouteId.members,
          titleAr: 'راجع تاريخ التجديد',
          titleEn: 'Review the renewal date',
          instructionAr:
              'يقترح النظام تاريخ البداية وفق الاشتراك الحالي. تغييره يتطلب صلاحية تغيير التاريخ.',
          instructionEn:
              'The system suggests a start date from the existing membership. Changing it requires the date-change permission.',
          targetId: 'member.renew.startDate',
        ),
        GuidedWorkflowStep(
          id: 'save-renewal',
          route: AppRouteId.members,
          titleAr: 'راجع واحفظ التجديد',
          titleEn: 'Review and save the renewal',
          instructionAr:
              'راجع السعر والخصم والدفعة. لا يكتمل الإرشاد عند إغلاق النموذج؛ فقط بعد نجاح عملية التجديد الفعلية.',
          instructionEn:
              'Review the price, discount and payment. Closing the form does not complete this guide; only a successful renewal does.',
          targetId: 'member.renew.save',
          requiredCompletionEvent: 'member.subscription.renew.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'member.subscription.freeze',
      titleAr: 'تجميد اشتراك عضو',
      titleEn: 'Freeze a member subscription',
      requiredPermission: AppPermissionCatalog.membersFreeze,
      aliasesAr: ['تجميد اشتراك', 'تجميد عضوية', 'إيقاف العضوية مؤقتًا'],
      aliasesEn: ['freeze a membership', 'pause a subscription'],
      steps: [
        GuidedWorkflowStep(
          id: 'choose-member-to-freeze',
          route: AppRouteId.members,
          titleAr: 'اختر العضو',
          titleEn: 'Choose the member',
          instructionAr:
              'اختر عضوًا لديه اشتراك نشط وفرصة تجميد متاحة. توجد حدود أهلية حالية قبل فتح النموذج.',
          instructionEn:
              'Choose a member with an active membership and an available freeze. Current eligibility limits apply before the form opens.',
          targetId: 'members.list',
          requiredCompletionEvent: 'member.subscription.freeze.open',
        ),
        GuidedWorkflowStep(
          id: 'freeze-start-date',
          route: AppRouteId.members,
          titleAr: 'حدد بداية التجميد',
          titleEn: 'Set the freeze start',
          instructionAr:
              'راجع تاريخ البداية؛ لا يمكن أن يسبق بداية الاشتراك أو يتجاوز تاريخ العمل الحالي.',
          instructionEn:
              'Review the start date. It cannot precede the subscription start or be later than the current business date.',
          targetId: 'member.freeze.startDate',
        ),
        GuidedWorkflowStep(
          id: 'freeze-end-date',
          route: AppRouteId.members,
          titleAr: 'حدد نهاية التجميد',
          titleEn: 'Set the freeze end',
          instructionAr:
              'حدد نهاية لا تسبق البداية ولا تتجاوز انتهاء الاشتراك. راجع عدد فرص التجميد المتاحة.',
          instructionEn:
              'Choose an end date on or after the start and no later than membership expiry. Check the remaining freeze allowance.',
          targetId: 'member.freeze.endDate',
        ),
        GuidedWorkflowStep(
          id: 'confirm-freeze',
          route: AppRouteId.members,
          titleAr: 'راجع وسجل التجميد',
          titleEn: 'Review and record the freeze',
          instructionAr:
              'راجع الفترة في خطوة التأكيد. يكتمل الإرشاد بعد أن يحفظ المستودع التجميد بنجاح.',
          instructionEn:
              'Review the dates in the confirmation step. The guide completes only after the repository successfully records the freeze.',
          targetId: 'member.freeze.review',
          requiredCompletionEvent: 'member.subscription.freeze.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'member.subscription.unfreeze',
      titleAr: 'استئناف اشتراك مجمّد',
      titleEn: 'Resume a frozen membership',
      requiredPermission: AppPermissionCatalog.membersFreeze,
      aliasesAr: ['استئناف اشتراك مجمد', 'إنهاء التجميد', 'فك تجميد العضوية'],
      aliasesEn: ['resume a frozen membership', 'end a membership freeze'],
      steps: [
        GuidedWorkflowStep(
          id: 'open-freeze-history',
          route: AppRouteId.members,
          titleAr: 'افتح سجل التجميد',
          titleEn: 'Open the freeze history',
          instructionAr:
              'اختر العضو وافتح سجل تفاصيله ثم تبويب التجميد. يتطلب الاستئناف صلاحية إدارة التجميد.',
          instructionEn:
              'Open the member details and its Freezes tab. Resuming requires the existing freeze-management permission.',
          targetId: 'members.list',
          requiredCompletionEvent: 'member.subscription.unfreeze.open',
        ),
        GuidedWorkflowStep(
          id: 'resume-freeze',
          route: AppRouteId.members,
          titleAr: 'راجع استئناف التجميد',
          titleEn: 'Review the resume action',
          instructionAr:
              'استأنف التجميد النشط بعد مراجعة التأكيد. تنتهي الفترة النشطة اليوم حسب ساعة العمل، ولا تُنشأ دفعة تلقائيًا.',
          instructionEn:
              'Resume the active freeze after reviewing confirmation. The active period ends today using the business clock; no payment is created.',
          targetId: 'member.freeze.resume',
          requiredCompletionEvent: 'member.subscription.unfreeze.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'member.subscription.cancel',
      titleAr: 'إلغاء اشتراك عضو',
      titleEn: 'Cancel a member subscription',
      requiredPermission: AppPermissionCatalog.membersSubscriptionCancel,
      aliasesAr: ['إلغاء اشتراك', 'إلغاء عضوية', 'وقف اشتراك عضو'],
      aliasesEn: ['cancel a subscription', 'cancel membership'],
      steps: [
        GuidedWorkflowStep(
          id: 'choose-member-to-cancel',
          route: AppRouteId.members,
          titleAr: 'اختر الاشتراك',
          titleEn: 'Choose the membership',
          instructionAr:
              'اختر عضوًا لديه اشتراك حاليًا ثم استخدم إجراء الإلغاء. سجل الدفعات التاريخي لا يُحذف.',
          instructionEn:
              'Choose a member with a current subscription and use its cancel action. Payment history is retained.',
          targetId: 'members.list',
          requiredCompletionEvent: 'member.subscription.cancel.open',
        ),
        GuidedWorkflowStep(
          id: 'cancel-reason',
          route: AppRouteId.members,
          titleAr: 'اكتب سبب الإلغاء',
          titleEn: 'Enter the cancellation reason',
          instructionAr:
              'أدخل سببًا غير فارغ؛ يسجل النظام السبب مع الإلغاء ويحافظ على سجل الدفعات.',
          instructionEn:
              'Enter a non-empty reason. The system records it with the cancellation and preserves payment history.',
          targetId: 'member.subscription.cancel.reason',
          requiredCompletionEvent: 'member.subscription.cancel.reason.valid',
        ),
        GuidedWorkflowStep(
          id: 'save-cancellation',
          route: AppRouteId.members,
          titleAr: 'راجع وسجل الإلغاء',
          titleEn: 'Review and record cancellation',
          instructionAr:
              'تابع بعد مراجعة السبب. لا يكتمل الإرشاد إلا إذا نجح المستودع في تسجيل الإلغاء.',
          instructionEn:
              'Continue after reviewing the reason. This guide completes only after the repository records cancellation successfully.',
          targetId: 'member.subscription.cancel.confirm',
          requiredCompletionEvent: 'member.subscription.cancel.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'member.subscription.restore',
      titleAr: 'استعادة اشتراك ملغى',
      titleEn: 'Restore a cancelled subscription',
      requiredPermission: AppPermissionCatalog.membersSubscriptionRestore,
      aliasesAr: ['استعادة اشتراك', 'إرجاع عضوية ملغاة'],
      aliasesEn: ['restore a cancelled subscription', 'reinstate membership'],
      steps: [
        GuidedWorkflowStep(
          id: 'choose-cancelled-subscription',
          route: AppRouteId.members,
          titleAr: 'اختر الاشتراك الملغى',
          titleEn: 'Choose the cancelled membership',
          instructionAr:
              'ابحث عن العضو الذي لديه اشتراك ملغى وافتح استعادة الاشتراك. لا تعاد إنشاء دفعات.',
          instructionEn:
              'Find a member with a cancelled subscription and choose Restore. Existing payments are not recreated.',
          targetId: 'members.list',
          requiredCompletionEvent: 'member.subscription.restore.open',
        ),
        GuidedWorkflowStep(
          id: 'confirm-subscription-restore',
          route: AppRouteId.members,
          titleAr: 'راجع تأكيد الاستعادة',
          titleEn: 'Review the restore confirmation',
          instructionAr:
              'راجع تأكيد العملية. يكتمل الإرشاد فقط بعد نجاح الاستعادة فعليًا.',
          instructionEn:
              'Review the confirmation. The guide completes only after restoration succeeds.',
          targetId: 'member.subscription.restore.confirm',
          requiredCompletionEvent: 'member.subscription.restore.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'member.payment.refund',
      titleAr: 'مراجعة واسترداد دفعة عضو',
      titleEn: 'Review and refund a member payment',
      requiredPermission: AppPermissionCatalog.membersRefund,
      aliasesAr: ['استرداد دفعة عضو', 'رد مبلغ اشتراك', 'مراجعة استرداد'],
      aliasesEn: ['refund a member payment', 'review payment refund'],
      steps: [
        GuidedWorkflowStep(
          id: 'choose-member-payment',
          route: AppRouteId.members,
          titleAr: 'اختر العضو',
          titleEn: 'Choose the member',
          instructionAr:
              'اختر عضوًا لديه دفعة غير مستردة وافتح مراجعة الدفعات. يلزم إذن الاسترداد الفعلي.',
          instructionEn:
              'Choose a member with an eligible payment and open payment review. Effective refund permission is required.',
          targetId: 'members.list',
          requiredCompletionEvent: 'member.payment.refund.member.open',
        ),
        GuidedWorkflowStep(
          id: 'select-payment-to-refund',
          route: AppRouteId.members,
          titleAr: 'اختر الدفعة المؤهلة',
          titleEn: 'Choose the eligible payment',
          instructionAr:
              'راجع سجل الدفعات واختر إجراء الاسترداد للدفعة المطلوبة؛ لا يمكن تجاوز الرصيد المتاح للاسترداد.',
          instructionEn:
              'Review the payment history and choose Refund for the intended payment. The available refundable balance is enforced.',
          targetId: 'member.finance.refund.list',
          requiredCompletionEvent: 'member.payment.refund.open',
        ),
        GuidedWorkflowStep(
          id: 'refund-amount',
          route: AppRouteId.members,
          titleAr: 'حدد مبلغ الاسترداد',
          titleEn: 'Set the refund amount',
          instructionAr:
              'أدخل مبلغًا موجبًا لا يتجاوز المتبقي من الدفعة. يبدأ الحقل بالحد الأعلى المتاح ويمكن تعديله.',
          instructionEn:
              'Enter a positive amount no greater than the remaining refundable payment. The field starts at the available maximum and can be adjusted.',
          targetId: 'member.finance.refund.amount',
          requiredCompletionEvent: 'member.payment.refund.field.amount.valid',
        ),
        GuidedWorkflowStep(
          id: 'refund-reason',
          route: AppRouteId.members,
          titleAr: 'وثق سبب الاسترداد',
          titleEn: 'Document the refund reason',
          instructionAr: 'اكتب سببًا غير فارغ للمراجعة المالية قبل الإرسال.',
          instructionEn:
              'Enter a non-empty reason for the financial record before submission.',
          targetId: 'member.finance.refund.reason',
          requiredCompletionEvent: 'member.payment.refund.field.reason.valid',
        ),
        GuidedWorkflowStep(
          id: 'save-refund',
          route: AppRouteId.members,
          titleAr: 'راجع وسجل الاسترداد',
          titleEn: 'Review and record the refund',
          instructionAr:
              'راجع المبلغ وطريقة الدفع والتاريخ والسبب. لا يكتمل الإرشاد إلا بعد نجاح المستودع في تسجيل الاسترداد.',
          instructionEn:
              'Review amount, method, date and reason. The guide completes only after the repository successfully records the refund.',
          targetId: 'member.finance.refund.submit',
          requiredCompletionEvent: 'member.payment.refund.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'member.payment.record',
      titleAr: 'تسجيل دفعة عضو',
      titleEn: 'Record a member payment',
      requiredPermission: AppPermissionCatalog.membersPayment,
      aliasesAr: ['تسجيل دفعة', 'تحصيل من عضو', 'تسجيل تحصيل اشتراك'],
      aliasesEn: ['record a member payment', 'collect subscription payment'],
      steps: [
        GuidedWorkflowStep(
          id: 'choose-member-for-payment',
          route: AppRouteId.members,
          titleAr: 'اختر العضو',
          titleEn: 'Choose the member',
          instructionAr:
              'اختر العضو وافتح تسجيل دفعة. تُعاد الصلاحية الفعلية عند تنفيذ العملية.',
          instructionEn:
              'Choose the member and open payment entry. Effective permission is checked again at execution.',
          targetId: 'members.list',
          requiredCompletionEvent: 'member.payment.record.open',
        ),
        GuidedWorkflowStep(
          id: 'choose-subscription-for-payment',
          route: AppRouteId.members,
          titleAr: 'اختر الاشتراك',
          titleEn: 'Choose the subscription',
          instructionAr:
              'اختر الاشتراك الذي ستسجل عليه الدفعة؛ لا يختار النظام اشتراكًا نيابةً عنك.',
          instructionEn:
              'Select the subscription that will receive the payment; the system does not choose one on your behalf.',
          targetId: 'member.payment.subscription.selector',
          requiredCompletionEvent:
              'member.payment.record.subscription.selected',
        ),
        GuidedWorkflowStep(
          id: 'payment-amount',
          route: AppRouteId.members,
          titleAr: 'أدخل مبلغ الدفعة',
          titleEn: 'Enter the payment amount',
          instructionAr:
              'أدخل مبلغًا موجبًا وفق ما تم تحصيله فعلًا. تتحقق الشاشة من القيمة قبل الإرسال.',
          instructionEn:
              'Enter the positive amount actually collected. The form validates it before submission.',
          targetId: 'member.finance.payment.amount',
          requiredCompletionEvent: 'member.payment.record.field.amount.valid',
        ),
        GuidedWorkflowStep(
          id: 'payment-method',
          route: AppRouteId.members,
          titleAr: 'راجع طريقة التحصيل',
          titleEn: 'Review the payment method',
          instructionAr:
              'اختر نقدًا أو تحويلًا بحسب التحصيل الفعلي؛ القيمة المبدئية نقدًا.',
          instructionEn:
              'Choose cash or transfer to match the actual collection; the current default is cash.',
          targetId: 'member.finance.payment.method',
        ),
        GuidedWorkflowStep(
          id: 'payment-date',
          route: AppRouteId.members,
          titleAr: 'راجع تاريخ التحصيل',
          titleEn: 'Review the collection date',
          instructionAr:
              'راجع التاريخ المحفوظ مع الدفعة وعدله إذا كانت العملية بتاريخ آخر.',
          instructionEn:
              'Review the date stored with the payment and change it if the actual collection happened on another date.',
          targetId: 'member.finance.payment.date',
        ),
        GuidedWorkflowStep(
          id: 'save-payment',
          route: AppRouteId.members,
          titleAr: 'راجع وسجل الدفعة',
          titleEn: 'Review and record payment',
          instructionAr:
              'راجع المبلغ والطريقة والتاريخ. يكتمل الإرشاد بعد نجاح تسجيل الدفعة فقط.',
          instructionEn:
              'Review amount, method and date. The guide completes only after payment recording succeeds.',
          targetId: 'member.finance.payment.submit',
          requiredCompletionEvent: 'member.payment.record.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'expense.registration',
      titleAr: 'تسجيل مصروف',
      titleEn: 'Record an expense',
      requiredPermission: AppPermissionCatalog.expensesCreate,
      additionalPermissions: {AppPermissionCatalog.expensesView},
      steps: [
        GuidedWorkflowStep(
          id: 'open-expense-form',
          route: AppRouteId.expenses,
          titleAr: 'افتح نموذج المصروف',
          titleEn: 'Open the expense form',
          instructionAr:
              'افتح نموذج إضافة المصروف الموجود. لا تُسجّل البيانات قبل مراجعتها.',
          instructionEn:
              'Open the existing Add Expense form. Review the data before saving.',
          targetId: 'expenses.add',
          requiredCompletionEvent: 'expense.registration.open',
        ),
        GuidedWorkflowStep(
          id: 'expense-description',
          route: AppRouteId.expenses,
          titleAr: 'وصف المصروف',
          titleEn: 'Expense description',
          instructionAr:
              'أدخل وصفًا واضحًا للمصروف وفق الحقل والتحقق الحاليين.',
          instructionEn:
              'Enter a clear description using the existing field and validation.',
          targetId: 'expense.form.description',
          requiredCompletionEvent: 'expense.registration.description.valid',
        ),
        GuidedWorkflowStep(
          id: 'expense-amount',
          route: AppRouteId.expenses,
          titleAr: 'قيمة المصروف',
          titleEn: 'Expense amount',
          instructionAr:
              'أدخل القيمة في حقل المبلغ، واتبع التحقق الحالي للعملة والقيمة.',
          instructionEn:
              'Enter the amount and follow the existing currency and amount validation.',
          targetId: 'expense.form.amount',
          requiredCompletionEvent: 'expense.registration.amount.valid',
        ),
        GuidedWorkflowStep(
          id: 'expense-method',
          route: AppRouteId.expenses,
          titleAr: 'وسيلة الدفع',
          titleEn: 'Payment method',
          instructionAr: 'اختر النقدي أو التحويل المتاح في النموذج.',
          instructionEn:
              'Choose one of the payment methods offered by the existing expense form.',
          targetId: 'expense.form.method',
        ),
        GuidedWorkflowStep(
          id: 'expense-date',
          route: AppRouteId.expenses,
          titleAr: 'تاريخ المصروف',
          titleEn: 'Expense date',
          instructionAr:
              'راجع تاريخ المصروف أو اختر تاريخًا صحيحًا من التقويم.',
          instructionEn:
              'Review the expense date or select a valid date using the current date picker.',
          targetId: 'expense.form.date',
        ),
        GuidedWorkflowStep(
          id: 'save-expense',
          route: AppRouteId.expenses,
          titleAr: 'راجع واحفظ',
          titleEn: 'Review and save',
          instructionAr:
              'احفظ من النموذج. لا يكتمل الإرشاد إلا بعد تأكيد نجاح الحفظ الفعلي.',
          instructionEn:
              'Save from the form. The guide completes only after the actual successful save is confirmed.',
          targetId: 'expense.form.save',
          requiredCompletionEvent: 'expense.registration.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'expense.update',
      titleAr: 'تعديل بيانات مصروف',
      titleEn: 'Edit an expense',
      requiredPermission: AppPermissionCatalog.expensesEdit,
      additionalPermissions: {AppPermissionCatalog.expensesView},
      aliasesAr: ['تعديل مصروف', 'تغيير بيانات المصروف'],
      aliasesEn: ['edit expense', 'update expense'],
      steps: [
        GuidedWorkflowStep(
          id: 'select-expense-to-edit',
          route: AppRouteId.expenses,
          titleAr: 'اختر المصروف',
          titleEn: 'Choose the expense',
          instructionAr:
              'اختر المصروف النشط ثم افتح إجراء التعديل. المصاريف الملغاة لا يمكن تعديلها.',
          instructionEn:
              'Choose an active expense and open its edit action. Voided expenses cannot be edited.',
          targetId: 'expenses.list',
          requiredCompletionEvent: 'expense.update.open',
        ),
        GuidedWorkflowStep(
          id: 'edit-expense-description',
          route: AppRouteId.expenses,
          titleAr: 'راجع الوصف',
          titleEn: 'Review the description',
          instructionAr:
              'الوصف مطلوب ويجب ألا يتجاوز 180 حرفًا وفق تحقق النموذج.',
          instructionEn:
              'The description is required and must remain within the form limit of 180 characters.',
          targetId: 'expense.form.description',
          requiredCompletionEvent: 'expense.update.description.valid',
        ),
        GuidedWorkflowStep(
          id: 'edit-expense-amount',
          route: AppRouteId.expenses,
          titleAr: 'راجع المبلغ',
          titleEn: 'Review the amount',
          instructionAr: 'أدخل مبلغًا صالحًا بوحدة العملة الحالية.',
          instructionEn:
              'Enter a valid amount using the current currency input and validation.',
          targetId: 'expense.form.amount',
          requiredCompletionEvent: 'expense.update.amount.valid',
        ),
        GuidedWorkflowStep(
          id: 'save-expense-edit',
          route: AppRouteId.expenses,
          titleAr: 'احفظ التعديل',
          titleEn: 'Save the expense changes',
          instructionAr:
              'يكتمل الإرشاد بعد أن يقبل المستودع التعديل على النسخة الحالية.',
          instructionEn:
              'Guidance completes only after the existing repository successfully updates the current expense version.',
          targetId: 'expense.form.save',
          requiredCompletionEvent: 'expense.update.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'expense.void',
      titleAr: 'إلغاء تسجيل مصروف',
      titleEn: 'Void an expense entry',
      requiredPermission: AppPermissionCatalog.expensesDelete,
      additionalPermissions: {AppPermissionCatalog.expensesView},
      aliasesAr: ['إلغاء مصروف', 'أرشفة مصروف'],
      aliasesEn: ['void expense', 'cancel expense entry'],
      steps: [
        GuidedWorkflowStep(
          id: 'select-expense-to-void',
          route: AppRouteId.expenses,
          titleAr: 'اختر المصروف',
          titleEn: 'Choose the expense',
          instructionAr:
              'اختر مصروفًا نشطًا وراجع مبلغه وطريقته. يحتفظ النظام بالسجل ويستبعده من الإجماليات بعد الإلغاء.',
          instructionEn:
              'Choose an active expense and review its amount and method. Voiding retains the audit record and excludes it from totals.',
          targetId: 'expenses.list',
          requiredCompletionEvent: 'expense.void.open',
        ),
        GuidedWorkflowStep(
          id: 'enter-expense-void-reason',
          route: AppRouteId.expenses,
          titleAr: 'اكتب سبب الإلغاء',
          titleEn: 'Enter a void reason',
          instructionAr:
              'اكتب سببًا غير فارغ لا يتجاوز 240 حرفًا. لا يحذف النظام السجل فعليًا.',
          instructionEn:
              'Enter a non-empty reason within the current 240-character limit. The operation retains the record instead of physically deleting it.',
          targetId: 'expense.void.reason',
          requiredCompletionEvent: 'expense.void.reason.valid',
        ),
        GuidedWorkflowStep(
          id: 'confirm-expense-void',
          route: AppRouteId.expenses,
          titleAr: 'راجع تأكيد الإلغاء',
          titleEn: 'Confirm the void operation',
          instructionAr:
              'تحقق من سبب الإلغاء. لا يكتمل الإرشاد إلا بعد نجاح تحديث المستودع.',
          instructionEn:
              'Review the reason. Guidance completes only after the repository records the void successfully.',
          targetId: 'expense.void.confirm',
          requiredCompletionEvent: 'expense.void.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'attendance.checkin',
      titleAr: '\u062a\u0633\u062c\u064a\u0644 \u062d\u0636\u0648\u0631',
      titleEn: 'Record member check-in',
      requiredPermission: AppPermissionCatalog.attendanceCheckIn,
      steps: [
        GuidedWorkflowStep(
          id: 'find-member-for-checkin',
          route: AppRouteId.attendance,
          titleAr:
              '\u0627\u0628\u062d\u062b \u0639\u0646 \u0627\u0644\u0639\u0636\u0648',
          titleEn: 'Find the member',
          instructionAr:
              '\u0627\u0628\u062d\u062b \u0628\u0627\u0644\u0627\u0633\u0645 \u0623\u0648 \u0627\u0644\u0647\u0627\u062a\u0641 \u0623\u0648 \u0643\u0648\u062f \u0627\u0644\u0639\u0636\u0648\u064a\u0629. \u0633\u064a\u062a\u062d\u0642\u0642 \u0627\u0644\u0646\u0638\u0627\u0645 \u0645\u0646 \u0627\u0644\u062d\u0627\u0644\u0629 \u0648\u0627\u0644\u0635\u0644\u0627\u062d\u064a\u0629 \u0642\u0628\u0644 \u062a\u0633\u062c\u064a\u0644 \u0627\u0644\u062d\u0636\u0648\u0631.',
          instructionEn:
              'Search by name, phone, or membership ID. The application checks membership eligibility and permission before check-in.',
          targetId: 'attendance.lookup.panel',
          requiredCompletionEvent: 'attendance.member_found',
        ),
        GuidedWorkflowStep(
          id: 'select-checkin-member',
          route: AppRouteId.attendance,
          titleAr:
              '\u0631\u0627\u062c\u0639 \u0645\u0644\u0641 \u0627\u0644\u0639\u0636\u0648',
          titleEn: 'Review the matched member',
          instructionAr:
              '\u0627\u062e\u062a\u0631 \u0627\u0644\u0646\u062a\u064a\u062c\u0629 \u0627\u0644\u0635\u062d\u064a\u062d\u0629 \u0648\u0631\u0627\u062c\u0639 \u062d\u0627\u0644\u0629 \u0627\u0644\u0639\u0636\u0648\u064a\u0629. \u0642\u062f \u062a\u062d\u062a\u0627\u062c \u0627\u0644\u0639\u0636\u0648\u064a\u0629 \u0627\u0644\u0645\u0646\u062a\u0647\u064a\u0629 \u0623\u0648 \u0627\u0644\u0645\u062c\u0645\u062f\u0629 \u0625\u0644\u0649 \u062a\u062e\u0637\u064d \u0645\u0635\u0631\u062d \u0628\u0647.',
          instructionEn:
              'Choose the correct match and review the displayed membership status. Expired or frozen memberships require the existing authorized override path.',
          targetId: 'attendance.lookup.panel',
          requiredCompletionEvent: 'attendance.member_selected',
        ),
        GuidedWorkflowStep(
          id: 'confirm-checkin',
          route: AppRouteId.attendance,
          titleAr:
              '\u0633\u062c\u0651\u0644 \u0627\u0644\u062d\u0636\u0648\u0631',
          titleEn: 'Confirm check-in',
          instructionAr:
              '\u0627\u0636\u063a\u0637 \u062a\u0633\u062c\u064a\u0644 \u0627\u0644\u062d\u0636\u0648\u0631 \u0644\u062a\u0646\u0641\u064a\u0630 \u0627\u0644\u0639\u0645\u0644\u064a\u0629 \u0628\u0627\u0644\u062a\u062d\u0642\u0642\u0627\u062a \u0627\u0644\u0645\u0639\u062a\u0645\u062f\u0629. \u0644\u0627 \u064a\u0643\u062a\u0645\u0644 \u0627\u0644\u0625\u0631\u0634\u0627\u062f \u0625\u0644\u0627 \u0628\u0639\u062f \u062a\u0623\u0643\u064a\u062f \u0646\u062c\u0627\u062d \u0627\u0644\u062d\u0641\u0638.',
          instructionEn:
              'Use the existing check-in action. The guide completes only after the repository confirms a successful visit record.',
          targetId: 'attendance.recognized.action',
          requiredCompletionEvent: 'attendance.checkin.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'attendance.checkout',
      titleAr:
          '\u062a\u0633\u062c\u064a\u0644 \u0627\u0646\u0635\u0631\u0627\u0641',
      titleEn: 'Record member check-out',
      requiredPermission: AppPermissionCatalog.attendanceCheckOut,
      steps: [
        GuidedWorkflowStep(
          id: 'find-member-for-checkout',
          route: AppRouteId.attendance,
          titleAr:
              '\u0627\u0628\u062d\u062b \u0639\u0646 \u0627\u0644\u0632\u064a\u0627\u0631\u0629',
          titleEn: 'Find the visit',
          instructionAr:
              '\u0627\u0628\u062d\u062b \u0639\u0646 \u0627\u0644\u0639\u0636\u0648 \u0627\u0644\u0645\u0648\u062c\u0648\u062f \u062f\u0627\u062e\u0644 \u0627\u0644\u0646\u0627\u062f\u064a \u0628\u0627\u0644\u0627\u0633\u0645 \u0623\u0648 \u0643\u0648\u062f \u0627\u0644\u0639\u0636\u0648\u064a\u0629.',
          instructionEn:
              'Search for the member who is currently inside using their name, phone, or membership ID.',
          targetId: 'attendance.lookup.panel',
          requiredCompletionEvent: 'attendance.member_found',
        ),
        GuidedWorkflowStep(
          id: 'select-checkout-member',
          route: AppRouteId.attendance,
          titleAr:
              '\u0627\u062e\u062a\u0631 \u0627\u0644\u0632\u064a\u0627\u0631\u0629',
          titleEn: 'Select the member',
          instructionAr:
              '\u062a\u062d\u0642\u0642 \u0645\u0646 \u0623\u0646 \u0647\u0630\u0627 \u0647\u0648 \u0627\u0644\u0639\u0636\u0648 \u0627\u0644\u0645\u0637\u0644\u0648\u0628 \u062a\u0633\u062c\u064a\u0644 \u0627\u0646\u0635\u0631\u0627\u0641\u0647.',
          instructionEn:
              'Select the matching member and confirm the current visit details.',
          targetId: 'attendance.lookup.panel',
          requiredCompletionEvent: 'attendance.member_selected',
        ),
        GuidedWorkflowStep(
          id: 'confirm-checkout',
          route: AppRouteId.attendance,
          titleAr:
              '\u0623\u0643\u0651\u062f \u0627\u0644\u0627\u0646\u0635\u0631\u0627\u0641',
          titleEn: 'Confirm check-out',
          instructionAr:
              '\u0627\u0633\u062a\u062e\u062f\u0645 \u0632\u0631 \u062a\u0633\u062c\u064a\u0644 \u0627\u0644\u0627\u0646\u0635\u0631\u0627\u0641. \u064a\u0646\u062a\u0647\u064a \u0627\u0644\u0625\u0631\u0634\u0627\u062f \u0628\u0639\u062f \u0646\u062c\u0627\u062d \u0627\u0644\u0625\u063a\u0644\u0627\u0642 \u0627\u0644\u064a\u062f\u0648\u064a \u0644\u0644\u0632\u064a\u0627\u0631\u0629.',
          instructionEn:
              'Use the existing manual check-out control. The guide completes only when the visit is successfully closed by the repository.',
          targetId: 'attendance.recognized.action',
          requiredCompletionEvent: 'attendance.checkout.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'session.registration',
      titleAr: '\u062a\u0633\u062c\u064a\u0644 \u062d\u0635\u0629',
      titleEn: 'Record a session',
      requiredPermission: AppPermissionCatalog.sessionsCreate,
      additionalPermissions: {'dashboard.addSession'},
      steps: [
        GuidedWorkflowStep(
          id: 'open-session-form',
          route: AppRouteId.sessions,
          titleAr:
              '\u0627\u0641\u062a\u062d \u0646\u0645\u0648\u0630\u062c \u0627\u0644\u062d\u0635\u0629',
          titleEn: 'Open the session form',
          instructionAr:
              '\u0627\u0641\u062a\u062d \u0646\u0645\u0648\u0630\u062c \u0625\u0636\u0627\u0641\u0629 \u0627\u0644\u062d\u0635\u0629. \u064a\u062a\u0637\u0644\u0628 \u0627\u0644\u062a\u0633\u062c\u064a\u0644 \u0635\u0644\u0627\u062d\u064a\u0629 \u0625\u0636\u0627\u0641\u0629 \u0627\u0644\u062d\u0635\u0635.',
          instructionEn:
              'Open the existing Add Session form. The application requires the appropriate create permissions.',
          targetId: 'sessions.add',
          requiredCompletionEvent: 'session.registration.open',
        ),
        GuidedWorkflowStep(
          id: 'session-details',
          route: AppRouteId.sessions,
          titleAr:
              '\u0627\u062e\u062a\u0631 \u0627\u0644\u0633\u0639\u0631 \u0648\u0631\u0627\u062c\u0639 \u0627\u0644\u062a\u0641\u0627\u0635\u064a\u0644',
          titleEn: 'Choose a price and review details',
          instructionAr:
              '\u0627\u062e\u062a\u0631 \u0627\u0644\u0633\u0639\u0631 \u0627\u0644\u0645\u0641\u0639\u0651\u0644\u060c \u0631\u0627\u062c\u0639 \u0627\u0644\u0645\u0628\u0644\u063a \u0627\u0644\u0645\u062d\u0635\u0651\u0644 \u0648\u0628\u064a\u0627\u0646\u0627\u062a \u0627\u0644\u0632\u0627\u0626\u0631. \u0627\u062a\u0628\u0639 \u0627\u0644\u062a\u062d\u0642\u0642 \u0627\u0644\u0645\u0648\u062c\u0648\u062f \u062d\u0633\u0628 \u0646\u0642\u0635 \u0627\u0644\u062a\u062d\u0635\u064a\u0644.',
          instructionEn:
              'Choose an active price and review the collected amount and visitor details. Existing validation requires a reason for any collection shortfall.',
          targetId: 'session.form.price',
        ),
        GuidedWorkflowStep(
          id: 'session-collected-amount',
          route: AppRouteId.sessions,
          titleAr: 'راجع المبلغ المحصل',
          titleEn: 'Review the collected amount',
          instructionAr:
              'أدخل مبلغًا من صفر حتى سعر الحصة. إذا كان أقل من السعر، يتطلب النموذج تحديد سبب النقص؛ لا ينشئ هذا المسار دينًا تلقائيًا.',
          instructionEn:
              'Enter an amount from zero up to the selected session price. A shortfall requires the existing reason, and this workflow does not create debt automatically.',
          targetId: 'session.form.amount',
          requiredCompletionEvent: 'session.registration.amount.valid',
        ),
        GuidedWorkflowStep(
          id: 'session-visitor-details',
          route: AppRouteId.sessions,
          titleAr: 'راجع بيانات الزائر الاختيارية',
          titleEn: 'Review optional visitor details',
          instructionAr:
              'يمكن إدخال الاسم أو الهاتف والملاحظات. الهاتف اختياري؛ وإذا أُدخل فيتحقق النموذج من صيغته وتظهر معه خانة واتساب.',
          instructionEn:
              'Name, phone, and notes are optional. A provided phone number is validated, and the WhatsApp option appears with it.',
          targetId: 'session.form.visitor',
        ),
        GuidedWorkflowStep(
          id: 'session-visit-choice',
          route: AppRouteId.sessions,
          titleAr: 'حدد تسجيل الزيارة',
          titleEn: 'Review the visit option',
          instructionAr:
              'راجع ما إذا كانت الحصة تتضمن زيارة فعلية للنادي. هذا اختيار صريح ولا يُستنتج تلقائيًا.',
          instructionEn:
              'Review whether this session should record an actual gym visit. The choice is explicit and is not inferred automatically.',
          targetId: 'session.form.visit',
        ),
        GuidedWorkflowStep(
          id: 'save-session',
          route: AppRouteId.sessions,
          titleAr:
              '\u0631\u0627\u062c\u0639 \u0648\u0623\u0643\u0651\u062f \u0627\u0644\u062d\u0641\u0638',
          titleEn: 'Review and confirm the session',
          instructionAr:
              '\u0627\u062d\u0641\u0638 \u0627\u0644\u062d\u0635\u0629 \u0628\u0627\u0644\u0632\u0631 \u0627\u0644\u0645\u0648\u062c\u0648\u062f. \u0644\u0627 \u064a\u0643\u062a\u0645\u0644 \u0627\u0644\u0625\u0631\u0634\u0627\u062f \u0625\u0644\u0627 \u0628\u0639\u062f \u062a\u0623\u0643\u064a\u062f \u0627\u0644\u0645\u0633\u062a\u0648\u062f\u0639 \u0644\u0646\u062c\u0627\u062d \u0627\u0644\u062a\u0633\u062c\u064a\u0644.',
          instructionEn:
              'Save using the existing form. This guide completes only after the session repository confirms registration.',
          targetId: 'session.form.save',
          requiredCompletionEvent: 'session.registration.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'store.product.registration',
      titleAr: 'إضافة منتج للمتجر',
      titleEn: 'Register a store product',
      requiredPermission: 'route.storeProducts.view',
      additionalPermissions: {AppPermissionCatalog.storeProductsManage},
      steps: [
        GuidedWorkflowStep(
          id: 'open-product-form',
          route: AppRouteId.storeProducts,
          titleAr: 'افتح نموذج المنتج',
          titleEn: 'Open the product form',
          instructionAr:
              'افتح نموذج المنتج الحالي. لا تحفظ قبل مراجعة بيانات المنتج ووحدة البيع.',
          instructionEn:
              'Open the existing product form. Review the product and sale-unit details before saving.',
          targetId: 'store.products.add',
          requiredCompletionEvent: 'store.product.form.open',
        ),
        GuidedWorkflowStep(
          id: 'enter-product-name',
          route: AppRouteId.storeProducts,
          titleAr: 'أدخل اسم المنتج',
          titleEn: 'Enter the product name',
          instructionAr:
              'أدخل الاسم المطلوب؛ النموذج يتحقق من وجوده قبل الحفظ.',
          instructionEn:
              'Enter the required product name; the form validates it before saving.',
          targetId: 'store.product.name',
        ),
        GuidedWorkflowStep(
          id: 'save-product',
          route: AppRouteId.storeProducts,
          titleAr: 'احفظ المنتج',
          titleEn: 'Save the product',
          instructionAr:
              'للمنتج البسيط أدخل بيانات SKU والسعر الظاهرة قبل الحفظ؛ في المنتج متعدد الوحدات يمكن إضافة الوحدات بعد إنشاء المنتج. يكتمل الإرشاد بعد تأكيد نجاح المستودع.',
          instructionEn:
              'For a simple product, enter the visible SKU and price before saving. For a variant product, add its SKUs after creating the product. Guidance completes only after repository success.',
          targetId: 'store.product.save',
          requiredCompletionEvent: 'store.product.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'store.customer.registration',
      titleAr: 'إضافة عميل متجر',
      titleEn: 'Register a store customer',
      requiredPermission: 'route.storeCustomers.view',
      additionalPermissions: {AppPermissionCatalog.storeCustomers},
      steps: [
        GuidedWorkflowStep(
          id: 'open-customer-form',
          route: AppRouteId.storeCustomers,
          titleAr: 'افتح نموذج العميل',
          titleEn: 'Open the customer form',
          instructionAr:
              'افتح نموذج عميل المتجر. هذا السجل منفصل عن ملف عضو النادي.',
          instructionEn:
              'Open the store-customer form. This record is separate from a gym member profile.',
          targetId: 'store.customers.add',
          requiredCompletionEvent: 'store.customer.form.open',
        ),
        GuidedWorkflowStep(
          id: 'enter-customer-name',
          route: AppRouteId.storeCustomers,
          titleAr: 'أدخل اسم العميل',
          titleEn: 'Enter the customer name',
          instructionAr:
              'الاسم مطلوب. الهاتف والبريد والعنوان اختيارية في النموذج الحالي.',
          instructionEn:
              'Name is required. Phone, email, and address are optional in the current form.',
          targetId: 'store.customer.name',
        ),
        GuidedWorkflowStep(
          id: 'save-customer',
          route: AppRouteId.storeCustomers,
          titleAr: 'احفظ العميل',
          titleEn: 'Save the customer',
          instructionAr:
              'احفظ من النموذج؛ يكتمل الإرشاد بعد رجوع نتيجة الحفظ الفعلية.',
          instructionEn:
              'Save from the form; the guide completes only after the actual save result returns.',
          targetId: 'store.customer.save',
          requiredCompletionEvent: 'store.customer.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'store.supplier.registration',
      titleAr: 'إضافة مورد',
      titleEn: 'Register a supplier',
      requiredPermission: 'route.storeSuppliers.view',
      additionalPermissions: {AppPermissionCatalog.storePurchases},
      steps: [
        GuidedWorkflowStep(
          id: 'open-supplier-form',
          route: AppRouteId.storeSuppliers,
          titleAr: 'افتح نموذج المورد',
          titleEn: 'Open the supplier form',
          instructionAr:
              'افتح نموذج المورد الحالي. عمليات الشراء تظل خاضعة لصلاحية الشراء.',
          instructionEn:
              'Open the existing supplier form. Purchase operations remain permission controlled.',
          targetId: 'store.suppliers.add',
          requiredCompletionEvent: 'store.supplier.form.open',
        ),
        GuidedWorkflowStep(
          id: 'enter-supplier-name',
          route: AppRouteId.storeSuppliers,
          titleAr: 'أدخل اسم المورد',
          titleEn: 'Enter the supplier name',
          instructionAr: 'الاسم مطلوب؛ أدخل بيانات التواصل المتاحة فقط.',
          instructionEn:
              'Name is required; enter only the contact details that are available.',
          targetId: 'store.supplier.name',
        ),
        GuidedWorkflowStep(
          id: 'save-supplier',
          route: AppRouteId.storeSuppliers,
          titleAr: 'احفظ المورد',
          titleEn: 'Save the supplier',
          instructionAr: 'يكتمل الإرشاد بعد نجاح الحفظ من مستودع المتجر.',
          instructionEn:
              'Guidance completes after the store repository confirms the save.',
          targetId: 'store.supplier.save',
          requiredCompletionEvent: 'store.supplier.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'store.sale.registration',
      titleAr: 'تسجيل عملية بيع',
      titleEn: 'Record a store sale',
      requiredPermission: 'route.storeSales.view',
      additionalPermissions: {AppPermissionCatalog.storeSales},
      steps: [
        GuidedWorkflowStep(
          id: 'open-sale-form',
          route: AppRouteId.storeSales,
          titleAr: 'افتح نموذج البيع',
          titleEn: 'Open the sale form',
          instructionAr:
              'افتح نموذج البيع الحالي. لن تُسجل العملية حتى تحفظها من النموذج.',
          instructionEn:
              'Open the existing sale form. No sale is recorded until you save it.',
          targetId: 'store.sales.add',
          requiredCompletionEvent: 'store.sale.form.open',
        ),
        GuidedWorkflowStep(
          id: 'select-sale-items',
          route: AppRouteId.storeSales,
          titleAr: 'ابحث عن وحدة البيع وأضفها',
          titleEn: 'Find and add a sale unit',
          instructionAr:
              'ابحث بالاسم أو الكود أو امسح الباركود. يعرض النظام الكمية المتاحة للموقع.',
          instructionEn:
              'Search by name or code, or scan a barcode. The form shows availability for its stock location.',
          targetId: 'store.invoice.search',
        ),
        GuidedWorkflowStep(
          id: 'review-sale-quantity',
          route: AppRouteId.storeSales,
          titleAr: 'راجع الكمية والسعر',
          titleEn: 'Review quantity and price',
          instructionAr:
              'أدخل الكمية المطلوبة وراجع السعر؛ لن يسمح الحفظ بتجاوز المخزون المتاح.',
          instructionEn:
              'Enter the required quantity and review its price; the save validates available stock.',
          targetId: 'store.invoice.quantity',
        ),
        GuidedWorkflowStep(
          id: 'confirm-sale-payment',
          route: AppRouteId.storeSales,
          titleAr: 'أدخل التحصيل وأكد استلامه',
          titleEn: 'Enter and confirm payment',
          instructionAr:
              'أدخل وسيلة التحصيل والمبلغ، ثم أكد استلام المال إذا تطلب النموذج ذلك.',
          instructionEn:
              'Enter the payment method and amount, then confirm receipt when the form requires it.',
          targetId: 'store.invoice.cash',
        ),
        GuidedWorkflowStep(
          id: 'confirm-sale-receipt',
          route: AppRouteId.storeSales,
          titleAr: 'أكد المراجعة المالية',
          titleEn: 'Confirm the financial review',
          instructionAr: 'راجع الإجمالي والمدفوع والمتبقي قبل تأكيد العملية.',
          instructionEn:
              'Review the total, paid amount, and outstanding balance before confirmation.',
          targetId: 'store.invoice.confirm',
        ),
        GuidedWorkflowStep(
          id: 'save-sale',
          route: AppRouteId.storeSales,
          titleAr: 'احفظ عملية البيع',
          titleEn: 'Save the sale',
          instructionAr:
              'يكتمل الإرشاد بعد نجاح معاملة البيع المحلية. قد تبقى المزامنة معلقة حسب حالة الاتصال.',
          instructionEn:
              'The guide completes after the local sale transaction succeeds. Synchronization may still be pending.',
          targetId: 'store.invoice.save',
          requiredCompletionEvent: 'store.sale.saved',
        ),
      ],
    ),
    GuidedWorkflowDefinition(
      id: 'store.purchase.registration',
      titleAr: 'تسجيل فاتورة شراء',
      titleEn: 'Record a store purchase',
      requiredPermission: 'route.storePurchases.view',
      additionalPermissions: {
        AppPermissionCatalog.storePurchases,
        AppPermissionCatalog.storeReports,
      },
      steps: [
        GuidedWorkflowStep(
          id: 'open-purchase-form',
          route: AppRouteId.storePurchases,
          titleAr: 'افتح نموذج الشراء',
          titleEn: 'Open the purchase form',
          instructionAr: 'افتح نموذج الشراء الحالي. يتطلب الشراء اختيار مورد.',
          instructionEn:
              'Open the existing purchase form. A supplier is required for a purchase.',
          targetId: 'store.purchases.add',
          requiredCompletionEvent: 'store.purchase.form.open',
        ),
        GuidedWorkflowStep(
          id: 'select-purchase-supplier',
          route: AppRouteId.storePurchases,
          titleAr: 'اختر المورد',
          titleEn: 'Select the supplier',
          instructionAr:
              'اختر المورد المرتبط بالفاتورة؛ اختيار المورد مطلوب في الشراء.',
          instructionEn:
              'Select the supplier for this invoice; supplier selection is required for purchases.',
          targetId: 'store.purchase.supplier',
        ),
        GuidedWorkflowStep(
          id: 'select-purchase-items',
          route: AppRouteId.storePurchases,
          titleAr: 'ابحث عن المنتجات المستلمة',
          titleEn: 'Find the received products',
          instructionAr: 'ابحث عن SKU لكل صنف وأضف الكمية المستلمة.',
          instructionEn:
              'Find the SKU for each product and enter the quantity received.',
          targetId: 'store.invoice.search',
        ),
        GuidedWorkflowStep(
          id: 'review-purchase-quantity',
          route: AppRouteId.storePurchases,
          titleAr: 'راجع الكمية والتكلفة',
          titleEn: 'Review quantity and cost',
          instructionAr: 'تحقق من الكمية وتكلفة الوحدة قبل تحديث المخزون.',
          instructionEn:
              'Check the quantity and unit cost before the purchase updates stock.',
          targetId: 'store.invoice.quantity',
        ),
        GuidedWorkflowStep(
          id: 'confirm-purchase-payment',
          route: AppRouteId.storePurchases,
          titleAr: 'أدخل الدفعة وراجع الإجمالي',
          titleEn: 'Enter payment and review the total',
          instructionAr:
              'أدخل المبالغ المدفوعة وتكاليف الشحن عند وجودها، ثم راجع الإجمالي.',
          instructionEn:
              'Enter payments and shipping where applicable, then review the total.',
          targetId: 'store.invoice.cash',
        ),
        GuidedWorkflowStep(
          id: 'confirm-purchase-receipt',
          route: AppRouteId.storePurchases,
          titleAr: 'أكد مراجعة المبالغ',
          titleEn: 'Confirm the payment review',
          instructionAr:
              'أكد مراجعة المبالغ قبل الحفظ. تُرفض المدفوعات التي تتجاوز الإجمالي.',
          instructionEn:
              'Confirm the payment review before saving. Payments above the total are rejected.',
          targetId: 'store.invoice.confirm',
        ),
        GuidedWorkflowStep(
          id: 'save-purchase',
          route: AppRouteId.storePurchases,
          titleAr: 'احفظ فاتورة الشراء',
          titleEn: 'Save the purchase',
          instructionAr:
              'يكتمل الإرشاد بعد نجاح المعاملة المحلية التي تسجل الفاتورة والمخزون.',
          instructionEn:
              'Guidance completes only after the local transaction records the invoice and stock update.',
          targetId: 'store.invoice.save',
          requiredCompletionEvent: 'store.purchase.saved',
        ),
      ],
    ),
    ..._catalogWorkflows,
  ];

  static final List<GuidedWorkflowDefinition> _catalogWorkflows = [
    _catalogCreate(
      id: 'catalog.package.create',
      titleAr: 'إنشاء باقة اشتراك',
      titleEn: 'Create a subscription package',
      route: AppRouteId.packages,
      permission: AppPermissionCatalog.packagesCreate,
      listTarget: 'catalog.package.add',
      fields: [
        _catalogField(
          'name',
          'catalog.package.name',
          'اسم الباقة',
          'Package name',
        ),
        _catalogField(
          'code',
          'catalog.package.code',
          'الكود الفريد',
          'Unique code',
        ),
        _catalogField(
          'description',
          'catalog.package.description',
          'الوصف الاختياري',
          'Optional description',
          required: false,
        ),
      ],
      aliasesAr: ['إنشاء باقة', 'إضافة باقة', 'باقة اشتراك جديدة'],
      aliasesEn: ['create package', 'add package', 'new subscription package'],
    ),
    _catalogEdit(
      id: 'catalog.package.edit',
      titleAr: 'تعديل باقة اشتراك',
      titleEn: 'Edit a subscription package',
      route: AppRouteId.packages,
      permission: AppPermissionCatalog.packagesEdit,
      listTarget: 'catalog.package.list',
      fields: [
        _catalogField(
          'name',
          'catalog.package.name',
          'اسم الباقة',
          'Package name',
        ),
        _catalogField(
          'code',
          'catalog.package.code',
          'الكود الفريد',
          'Unique code',
        ),
      ],
      aliasesAr: ['تعديل باقة', 'تغيير بيانات الباقة'],
      aliasesEn: ['edit package', 'change package details'],
    ),
    _catalogAction(
      id: 'catalog.package.status',
      titleAr: 'تفعيل أو إيقاف باقة',
      titleEn: 'Activate or deactivate a package',
      route: AppRouteId.packages,
      permission: AppPermissionCatalog.packagesStatus,
      target: 'catalog.package.list',
      event: 'catalog.package.status.saved',
      instructionAr: 'اختر الباقة واستخدم إجراء تغيير الحالة المتاح لها.',
      instructionEn: 'Choose the package and use its existing status control.',
      aliasesAr: ['تفعيل باقة', 'إيقاف باقة'],
      aliasesEn: ['activate package', 'deactivate package'],
    ),
    _catalogAction(
      id: 'catalog.package.archive',
      titleAr: 'أرشفة باقة',
      titleEn: 'Archive a package',
      route: AppRouteId.packages,
      permission: AppPermissionCatalog.packagesDeleteArchive,
      target: 'catalog.package.list',
      event: 'catalog.package.archive.saved',
      instructionAr:
          'اختر الباقة وراجع التأكيد. الأرشفة لا تعدل الاشتراكات التاريخية.',
      instructionEn:
          'Choose the package and review the confirmation. Archiving preserves historical subscriptions.',
      aliasesAr: ['أرشفة باقة', 'حذف باقة'],
      aliasesEn: ['archive package', 'delete package'],
    ),
    _catalogCreate(
      id: 'catalog.membershipType.create',
      titleAr: 'إنشاء نوع عضوية',
      titleEn: 'Create a membership type',
      route: AppRouteId.membershipTypes,
      permission: AppPermissionCatalog.typesCreate,
      listTarget: 'catalog.membershipType.add',
      fields: [
        _catalogField(
          'name',
          'catalog.membershipType.name',
          'اسم نوع العضوية',
          'Membership type name',
        ),
        _catalogField(
          'code',
          'catalog.membershipType.code',
          'الكود الفريد',
          'Unique code',
        ),
        _catalogField(
          'duration',
          'catalog.membershipType.duration',
          'مدة العضوية',
          'Membership duration',
        ),
        _catalogField(
          'unit',
          'catalog.membershipType.unit',
          'وحدة المدة',
          'Duration unit',
          required: false,
        ),
      ],
      aliasesAr: ['إنشاء نوع عضوية', 'إضافة مدة اشتراك'],
      aliasesEn: ['create membership type', 'add membership duration'],
    ),
    _catalogEdit(
      id: 'catalog.membershipType.edit',
      titleAr: 'تعديل نوع عضوية',
      titleEn: 'Edit a membership type',
      route: AppRouteId.membershipTypes,
      permission: AppPermissionCatalog.typesEdit,
      listTarget: 'catalog.membershipType.list',
      fields: [
        _catalogField(
          'name',
          'catalog.membershipType.name',
          'اسم نوع العضوية',
          'Membership type name',
        ),
        _catalogField(
          'code',
          'catalog.membershipType.code',
          'الكود الفريد',
          'Unique code',
        ),
        _catalogField(
          'duration',
          'catalog.membershipType.duration',
          'مدة العضوية',
          'Membership duration',
        ),
      ],
      aliasesAr: ['تعديل نوع عضوية', 'تغيير مدة العضوية'],
      aliasesEn: ['edit membership type', 'change membership duration'],
    ),
    _catalogAction(
      id: 'catalog.membershipType.status',
      titleAr: 'تفعيل أو إيقاف نوع عضوية',
      titleEn: 'Activate or deactivate a membership type',
      route: AppRouteId.membershipTypes,
      permission: AppPermissionCatalog.typesStatus,
      target: 'catalog.membershipType.list',
      event: 'catalog.membershipType.status.saved',
      instructionAr: 'اختر نوع العضوية واستخدم إجراء تغيير الحالة.',
      instructionEn:
          'Choose the membership type and use its existing status control.',
      aliasesAr: ['تفعيل نوع عضوية', 'إيقاف نوع عضوية'],
      aliasesEn: ['activate membership type', 'deactivate membership type'],
    ),
    _catalogAction(
      id: 'catalog.membershipType.archive',
      titleAr: 'أرشفة نوع عضوية',
      titleEn: 'Archive a membership type',
      route: AppRouteId.membershipTypes,
      permission: AppPermissionCatalog.typesDeleteArchive,
      target: 'catalog.membershipType.list',
      event: 'catalog.membershipType.archive.saved',
      instructionAr:
          'اختر نوع العضوية وراجع التأكيد؛ قد تحتفظ السجلات السابقة بمرجعها إليه.',
      instructionEn:
          'Choose the membership type and review the confirmation; prior records may keep their reference.',
      aliasesAr: ['أرشفة نوع عضوية', 'حذف نوع عضوية'],
      aliasesEn: ['archive membership type', 'delete membership type'],
    ),
    _catalogCreate(
      id: 'catalog.price.create',
      titleAr: 'إضافة سعر اشتراك',
      titleEn: 'Add a subscription price',
      route: AppRouteId.prices,
      permission: AppPermissionCatalog.pricesCreate,
      listTarget: 'catalog.price.add',
      fields: [
        _catalogField(
          'package',
          'catalog.price.package',
          'اختر باقة نشطة',
          'Choose an active package',
          required: false,
        ),
        _catalogField(
          'type',
          'catalog.price.type',
          'اختر نوع عضوية نشطًا',
          'Choose an active membership type',
          required: false,
        ),
        _catalogField(
          'amount',
          'catalog.price.amount',
          'أدخل السعر بالجنيه',
          'Enter the price in EGP',
        ),
      ],
      aliasesAr: ['إضافة سعر اشتراك', 'سعر باقة جديدة'],
      aliasesEn: ['add subscription price', 'create package price'],
    ),
    _catalogEdit(
      id: 'catalog.price.edit',
      titleAr: 'تعديل سعر اشتراك',
      titleEn: 'Edit a subscription price',
      route: AppRouteId.prices,
      permission: AppPermissionCatalog.pricesEdit,
      listTarget: 'catalog.price.list',
      fields: [
        _catalogField(
          'amount',
          'catalog.price.amount',
          'أدخل السعر الجديد',
          'Enter the new price',
        ),
      ],
      aliasesAr: ['تعديل سعر اشتراك', 'تغيير سعر باقة'],
      aliasesEn: ['edit subscription price', 'change package price'],
    ),
    _catalogAction(
      id: 'catalog.price.status',
      titleAr: 'تفعيل أو إيقاف سعر',
      titleEn: 'Activate or deactivate a price',
      route: AppRouteId.prices,
      permission: AppPermissionCatalog.pricesStatus,
      target: 'catalog.price.list',
      event: 'catalog.price.status.saved',
      instructionAr: 'اختر السعر واستخدم إجراء تغيير الحالة.',
      instructionEn: 'Choose the price and use its existing status control.',
      aliasesAr: ['تفعيل سعر', 'إيقاف سعر'],
      aliasesEn: ['activate price', 'deactivate price'],
    ),
    _catalogAction(
      id: 'catalog.price.archive',
      titleAr: 'أرشفة سعر اشتراك',
      titleEn: 'Archive a subscription price',
      route: AppRouteId.prices,
      permission: AppPermissionCatalog.pricesDeleteArchive,
      target: 'catalog.price.list',
      event: 'catalog.price.archive.saved',
      instructionAr: 'اختر السعر وراجع التأكيد؛ تبقى المراجع التاريخية محفوظة.',
      instructionEn:
          'Choose the price and review confirmation; historical references remain preserved.',
      aliasesAr: ['أرشفة سعر', 'حذف سعر اشتراك'],
      aliasesEn: ['archive subscription price', 'delete package price'],
    ),
    _catalogEdit(
      id: 'sessions.price.configure',
      titleAr: 'إعداد سعر الحصة',
      titleEn: 'Configure a session price',
      route: AppRouteId.sessions,
      permission: AppPermissionCatalog.sessionsPriceManage,
      listTarget: 'sessions.price.list',
      fields: [
        _catalogField(
          'amount',
          'sessions.price.amount',
          'راجع مبلغ الحصة',
          'Review the session amount',
        ),
        _catalogField(
          'active',
          'sessions.price.active',
          'حالة السعر',
          'Price status',
          required: false,
        ),
        _catalogField(
          'default',
          'sessions.price.default',
          'السعر الافتراضي',
          'Default price',
          required: false,
        ),
      ],
      aliasesAr: ['إعداد سعر حصة', 'تعديل سعر الحصة'],
      aliasesEn: ['configure session price', 'edit session price'],
    ),
  ];

  static GuidedWorkflowStep _catalogField(
    String key,
    String target,
    String titleAr,
    String titleEn, {
    bool required = true,
  }) => GuidedWorkflowStep(
    id: 'field-$key',
    route: _catalogRoute(target),
    titleAr: titleAr,
    titleEn: titleEn,
    instructionAr: 'أكمل الحقل وفق التحقق الظاهر في النموذج.',
    instructionEn: 'Complete the field using the validation shown in the form.',
    targetId: target,
    requiredCompletionEvent: required ? '__FIELD_EVENT__:$key' : null,
  );

  static AppRouteId _catalogRoute(String target) => switch (target) {
    'catalog.package.name' ||
    'catalog.package.code' ||
    'catalog.package.description' => AppRouteId.packages,
    'catalog.membershipType.name' ||
    'catalog.membershipType.code' ||
    'catalog.membershipType.duration' ||
    'catalog.membershipType.unit' => AppRouteId.membershipTypes,
    'catalog.price.package' ||
    'catalog.price.type' ||
    'catalog.price.amount' => AppRouteId.prices,
    _ => AppRouteId.sessions,
  };

  static GuidedWorkflowDefinition _catalogCreate({
    required String id,
    required String titleAr,
    required String titleEn,
    required AppRouteId route,
    required String permission,
    required String listTarget,
    required List<GuidedWorkflowStep> fields,
    required List<String> aliasesAr,
    required List<String> aliasesEn,
  }) => GuidedWorkflowDefinition(
    id: id,
    titleAr: titleAr,
    titleEn: titleEn,
    requiredPermission: permission,
    aliasesAr: aliasesAr,
    aliasesEn: aliasesEn,
    steps: [
      GuidedWorkflowStep(
        id: 'open-form',
        route: route,
        titleAr: 'افتح النموذج',
        titleEn: 'Open the form',
        instructionAr:
            'افتح نموذج الإضافة الموجود. لن تُحفظ البيانات تلقائيًا.',
        instructionEn:
            'Open the existing add form. Data is not saved automatically.',
        targetId: listTarget,
        requiredCompletionEvent: '$id.form.open',
      ),
      for (final field in fields)
        GuidedWorkflowStep(
          id: field.id,
          route: route,
          titleAr: field.titleAr,
          titleEn: field.titleEn,
          instructionAr: field.instructionAr,
          instructionEn: field.instructionEn,
          targetId: field.targetId,
          requiredCompletionEvent: field.requiredCompletionEvent == null
              ? null
              : '$id.field.${field.id.substring(6)}.valid',
        ),
      GuidedWorkflowStep(
        id: 'save',
        route: route,
        titleAr: 'راجع ثم احفظ',
        titleEn: 'Review and save',
        instructionAr: 'لا يكتمل الإرشاد إلا بعد نجاح الحفظ الفعلي.',
        instructionEn:
            'Guidance completes only after the actual save succeeds.',
        targetId: _catalogSaveTarget(route),
        requiredCompletionEvent: '$id.saved',
      ),
    ],
  );

  static GuidedWorkflowDefinition _catalogEdit({
    required String id,
    required String titleAr,
    required String titleEn,
    required AppRouteId route,
    required String permission,
    required String listTarget,
    required List<GuidedWorkflowStep> fields,
    required List<String> aliasesAr,
    required List<String> aliasesEn,
  }) => GuidedWorkflowDefinition(
    id: id,
    titleAr: titleAr,
    titleEn: titleEn,
    requiredPermission: permission,
    aliasesAr: aliasesAr,
    aliasesEn: aliasesEn,
    steps: [
      GuidedWorkflowStep(
        id: 'open-edit',
        route: route,
        titleAr: 'اختر السجل وافتح التعديل',
        titleEn: 'Choose a record and open edit',
        instructionAr: 'اختر السجل المطلوب ثم استخدم إجراء التعديل الحالي.',
        instructionEn:
            'Choose the intended record, then use its existing edit action.',
        targetId: listTarget,
        requiredCompletionEvent: '$id.form.open',
      ),
      for (final field in fields)
        GuidedWorkflowStep(
          id: field.id,
          route: route,
          titleAr: field.titleAr,
          titleEn: field.titleEn,
          instructionAr: field.instructionAr,
          instructionEn: field.instructionEn,
          targetId: field.targetId,
          requiredCompletionEvent: field.requiredCompletionEvent == null
              ? null
              : '$id.field.${field.id.substring(6)}.valid',
        ),
      GuidedWorkflowStep(
        id: 'save-edit',
        route: route,
        titleAr: 'راجع ثم احفظ التعديل',
        titleEn: 'Review and save the edit',
        instructionAr:
            'يحافظ النظام على البيانات التاريخية وفق قواعده الحالية.',
        instructionEn:
            'The application preserves historical data under its existing rules.',
        targetId: _catalogSaveTarget(route),
        requiredCompletionEvent: '$id.saved',
      ),
    ],
  );

  static GuidedWorkflowDefinition _catalogAction({
    required String id,
    required String titleAr,
    required String titleEn,
    required AppRouteId route,
    required String permission,
    required String target,
    required String event,
    required String instructionAr,
    required String instructionEn,
    required List<String> aliasesAr,
    required List<String> aliasesEn,
  }) => GuidedWorkflowDefinition(
    id: id,
    titleAr: titleAr,
    titleEn: titleEn,
    requiredPermission: permission,
    aliasesAr: aliasesAr,
    aliasesEn: aliasesEn,
    steps: [
      GuidedWorkflowStep(
        id: 'perform-action',
        route: route,
        titleAr: titleAr,
        titleEn: titleEn,
        instructionAr:
            '$instructionAr لا يكتمل الإرشاد إلا بعد تأكيد نجاح العملية.',
        instructionEn:
            '$instructionEn Guidance completes only after the operation succeeds.',
        targetId: target,
        requiredCompletionEvent: event,
      ),
    ],
  );

  static String _catalogSaveTarget(AppRouteId route) => switch (route) {
    AppRouteId.packages => 'catalog.package.save',
    AppRouteId.membershipTypes => 'catalog.membershipType.save',
    AppRouteId.prices => 'catalog.price.save',
    _ => 'sessions.price.save',
  };

  static String fieldEvent(String workflowId, String field) =>
      '$workflowId.field.$field.valid';

  static GuidedWorkflowDefinition? matchRequest(
    String input,
    Set<String> permissions,
  ) {
    final query = _normalize(input);
    if (query.isEmpty) return null;
    for (final workflow in workflows) {
      if (!permissions.containsAll(workflow.requiredPermissions)) continue;
      for (final alias in [...workflow.aliasesAr, ...workflow.aliasesEn]) {
        final term = _normalize(alias);
        if (term.isNotEmpty && query.contains(term)) return workflow;
      }
    }
    return null;
  }

  static String _normalize(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static List<GuidedWorkflowDefinition> availableFor(Set<String> permissions) =>
      workflows
          .where(
            (workflow) => permissions.containsAll(workflow.requiredPermissions),
          )
          .toList(growable: false);

  static Set<String> get registeredTargetIds => workflows
      .expand((workflow) => workflow.steps)
      .map((step) => step.targetId)
      .whereType<String>()
      .toSet();
}

abstract final class AssistantWorkflowRuntime {
  static final session = GuidedWorkflowSession();
}

class GuidedWorkflowSession extends ChangeNotifier {
  GuidedWorkflowDefinition? _workflow;
  int _stepIndex = 0;
  bool _paused = false;
  bool _completed = false;
  final Set<String> _completionEvents = {};

  GuidedWorkflowDefinition? get workflow => _workflow;
  int get stepIndex => _stepIndex;
  bool get paused => _paused;
  bool get completed => _completed;
  bool get active => _workflow != null && !_paused && !_completed;
  GuidedWorkflowStep? get step =>
      _workflow == null || _completed ? null : _workflow!.steps[_stepIndex];

  void start(GuidedWorkflowDefinition workflow) {
    _workflow = workflow;
    _stepIndex = 0;
    _paused = false;
    _completed = false;
    _completionEvents.clear();
    notifyListeners();
  }

  /// Restores a previously active guide as paused. Callers must resolve the
  /// current registry definition and recheck its permissions before invoking.
  bool restorePaused(GuidedWorkflowDefinition workflow, int stepIndex) {
    if (workflow.steps.isEmpty ||
        stepIndex < 0 ||
        stepIndex >= workflow.steps.length) {
      return false;
    }
    _workflow = workflow;
    _stepIndex = stepIndex;
    _paused = true;
    _completed = false;
    _completionEvents.clear();
    notifyListeners();
    return true;
  }

  void pause() {
    if (!active) return;
    _paused = true;
    notifyListeners();
  }

  void resume() {
    if (_workflow == null || _completed) return;
    _paused = false;
    notifyListeners();
  }

  /// Returns a still-running guide to its entry step after the user abandons
  /// the underlying UI flow. This prevents a coachmark from targeting a form
  /// that has already been dismissed while preserving the workflow itself.
  void restart() {
    if (_workflow == null) return;
    _stepIndex = 0;
    _paused = false;
    _completed = false;
    _completionEvents.clear();
    notifyListeners();
  }

  void cancel() {
    _workflow = null;
    _stepIndex = 0;
    _paused = false;
    _completed = false;
    _completionEvents.clear();
    notifyListeners();
  }

  void previous() {
    if (_workflow == null || _stepIndex == 0 || _completed) return;
    _stepIndex--;
    notifyListeners();
  }

  bool completeEvent(String eventId) {
    if (_workflow == null || _completed) return false;
    final isRegistered = _workflow!.steps.any(
      (candidate) => candidate.requiredCompletionEvent == eventId,
    );
    if (!isRegistered) {
      return false;
    }
    _completionEvents.add(eventId);
    if (step?.requiredCompletionEvent == eventId) _advanceToNextStep();
    notifyListeners();
    return true;
  }

  bool advanceEducationalStep() {
    final current = step;
    if (current == null || current.requiredCompletionEvent != null) {
      return false;
    }
    _completionEvents.add('education:${current.id}');
    _advanceToNextStep();
    notifyListeners();
    return true;
  }

  void _advanceToNextStep() {
    if (_workflow == null) return;
    while (_stepIndex < _workflow!.steps.length) {
      if (_stepIndex + 1 >= _workflow!.steps.length) {
        _completed = true;
        return;
      }
      _stepIndex++;
      final required = _workflow!.steps[_stepIndex].requiredCompletionEvent;
      if (required == null || !_completionEvents.contains(required)) return;
    }
  }

  bool get canAdvance {
    final current = step;
    if (current == null) return false;
    final event = current.requiredCompletionEvent;
    return event == null || _completionEvents.contains(event);
  }
}

class GuideTargetRegistration {
  const GuideTargetRegistration({
    required this.id,
    required this.route,
    required this.key,
    this.explanationAr,
    this.explanationEn,
    this.revealTargetInScrollView = true,
  });
  final String id;
  final AppRouteId route;
  final GlobalKey key;
  final String? explanationAr;
  final String? explanationEn;
  final bool revealTargetInScrollView;
}

class GuideTargetRegistry extends ChangeNotifier {
  GuideTargetRegistry._();
  static final instance = GuideTargetRegistry._();
  final Map<String, GuideTargetRegistration> _targets = {};
  bool _explainMode = false;
  bool _suppressPointerAction = false;
  int _selectionRevision = 0;
  GuideTargetRegistration? _pendingExplanation;
  bool get explainMode => _explainMode;
  bool get suppressPointerAction => _suppressPointerAction;
  final ValueNotifier<bool> explainModeNotifier = ValueNotifier(false);

  void setExplainMode(bool value) {
    if (_explainMode == value) return;
    _explainMode = value;
    explainModeNotifier.value = value;
    notifyListeners();
  }

  void selectForExplanation(String id) {
    final target = _targets[id];
    if (!_explainMode || target == null) return;
    // Keep interactive callbacks from applying the same pointer event that
    // selected an explanation target. Some compound Material controls receive
    // their callback in the same gesture dispatch as the outer target.
    _suppressPointerAction = true;
    final revision = ++_selectionRevision;
    _explainMode = false;
    explainModeNotifier.value = false;
    _pendingExplanation = target;
    notifyListeners();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (revision == _selectionRevision) {
        _suppressPointerAction = false;
      }
    });
  }

  GuideTargetRegistration? takePendingExplanation() {
    final target = _pendingExplanation;
    _pendingExplanation = null;
    return target;
  }

  GuideTargetRegistration? find(String id, AppRouteId route) {
    final target = _targets[id];
    return target?.route == route ? target : null;
  }

  void register(GuideTargetRegistration registration) {
    _targets[registration.id] = registration;
    notifyListeners();
  }

  void unregister(String id, GlobalKey key) {
    if (_targets[id]?.key != key) return;
    _targets.remove(id);
    notifyListeners();
  }
}

class GuideTarget extends StatefulWidget {
  const GuideTarget({
    required this.id,
    required this.route,
    required this.child,
    this.onGuideAction,
    this.passThroughInExplainMode = false,
    this.explanationAr,
    this.explanationEn,
    this.revealTargetInScrollView = true,
    super.key,
  });
  final String id;
  final AppRouteId route;
  final Widget child;
  final VoidCallback? onGuideAction;
  final bool passThroughInExplainMode;
  final String? explanationAr;
  final String? explanationEn;
  final bool revealTargetInScrollView;

  @override
  State<GuideTarget> createState() => _GuideTargetState();
}

class _GuideTargetState extends State<GuideTarget> {
  final GlobalKey _targetKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _register();
  }

  void _register() => GuideTargetRegistry.instance.register(
    GuideTargetRegistration(
      id: widget.id,
      route: widget.route,
      key: _targetKey,
      explanationAr: widget.explanationAr,
      explanationEn: widget.explanationEn,
      revealTargetInScrollView: widget.revealTargetInScrollView,
    ),
  );

  @override
  void didUpdateWidget(covariant GuideTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id ||
        oldWidget.route != widget.route ||
        oldWidget.revealTargetInScrollView != widget.revealTargetInScrollView ||
        oldWidget.explanationAr != widget.explanationAr ||
        oldWidget.explanationEn != widget.explanationEn) {
      GuideTargetRegistry.instance.unregister(oldWidget.id, _targetKey);
      _register();
    }
  }

  @override
  void dispose() {
    GuideTargetRegistry.instance.unregister(widget.id, _targetKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: GuideTargetRegistry.instance.explainModeNotifier,
    builder: (context, explainMode, _) => _buildTarget(context, explainMode),
  );

  Widget _buildTarget(BuildContext context, bool explainMode) {
    final shouldSelect = explainMode && !widget.passThroughInExplainMode;
    final child = shouldSelect
        ? DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(
                color: Theme.of(context).colorScheme.primary,
                width: 2,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: AbsorbPointer(child: widget.child),
          )
        : widget.child;
    return Semantics(
      key: ValueKey('guide-target-${widget.id}'),
      identifier: widget.id,
      child: GestureDetector(
        key: _targetKey,
        behavior: HitTestBehavior.translucent,
        onTap: shouldSelect
            ? () => GuideTargetRegistry.instance.selectForExplanation(widget.id)
            : widget.onGuideAction,
        child: child,
      ),
    );
  }
}

/// Spotlight and coachmark tied to registered widget targets, not screen
/// coordinates. The target stays interactive; the rest of the surface is held.
class GuidedCoachmarkOverlay extends StatefulWidget {
  const GuidedCoachmarkOverlay({
    required this.session,
    required this.currentRoute,
    required this.onNavigate,
    this.reducedMotion = false,
    super.key,
  });
  final GuidedWorkflowSession session;
  final AppRouteId currentRoute;
  final ValueChanged<AppRouteId> onNavigate;
  final bool reducedMotion;

  @override
  State<GuidedCoachmarkOverlay> createState() => _GuidedCoachmarkOverlayState();
}

class _GuidedCoachmarkOverlayState extends State<GuidedCoachmarkOverlay> {
  final _registry = GuideTargetRegistry.instance;
  final Set<ScrollPosition> _targetScrollPositions = {};
  AppRouteId? _requestedRoute;
  String? _requestedTargetStepId;
  String? _observedTargetStepId;
  bool _rebuildScheduled = false;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_sessionChanged);
    _registry.addListener(_registryChanged);
  }

  void _sessionChanged() {
    if (!mounted || _rebuildScheduled) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _schedulePostFrameRebuild();
      return;
    }
    setState(() {});
  }

  void _registryChanged() => _schedulePostFrameRebuild();

  void _targetScrollChanged() => _schedulePostFrameRebuild();

  void _observeTargetScroll(BuildContext targetContext, String stepId) {
    if (_observedTargetStepId != stepId) {
      _requestedTargetStepId = null;
      _observedTargetStepId = stepId;
    }
    final positions = <ScrollPosition>{};
    targetContext.visitAncestorElements((element) {
      if (element is StatefulElement && element.state is ScrollableState) {
        positions.add((element.state as ScrollableState).position);
      }
      return true;
    });
    for (final position in _targetScrollPositions.difference(positions)) {
      position.removeListener(_targetScrollChanged);
    }
    for (final position in positions.difference(_targetScrollPositions)) {
      position.addListener(_targetScrollChanged);
    }
    _targetScrollPositions
      ..clear()
      ..addAll(positions);
  }

  void _revealTarget(String stepId, BuildContext targetContext) {
    if (_requestedTargetStepId == stepId) return;
    _requestedTargetStepId = stepId;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || widget.session.step?.id != stepId) return;
      try {
        await Scrollable.ensureVisible(
          targetContext,
          alignment: .42,
          duration: widget.reducedMotion
              ? Duration.zero
              : const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
        );
      } on Object {
        // Some guide targets live in fixed panes with no scrollable ancestor.
      }
      if (mounted && widget.session.step?.id == stepId) setState(() {});
    });
  }

  void _schedulePostFrameRebuild() {
    if (!mounted || _rebuildScheduled) return;
    _rebuildScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _rebuildScheduled = false;
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant GuidedCoachmarkOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.removeListener(_sessionChanged);
      widget.session.addListener(_sessionChanged);
    }
  }

  @override
  void dispose() {
    widget.session.removeListener(_sessionChanged);
    _registry.removeListener(_registryChanged);
    for (final position in _targetScrollPositions) {
      position.removeListener(_targetScrollChanged);
    }
    _targetScrollPositions.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final step = session.step;
    if (!session.active || step == null) return const SizedBox.shrink();
    if (step.route != widget.currentRoute) {
      if (_requestedRoute != step.route) {
        _requestedRoute = step.route;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => widget.onNavigate(step.route),
        );
      }
      return const SizedBox.shrink();
    }
    _requestedRoute = null;
    final registration = step.targetId == null
        ? null
        : _registry.find(step.targetId!, step.route);
    final targetContext = registration?.key.currentContext;
    final targetObject = targetContext?.findRenderObject();
    if (targetObject is! RenderBox || !targetObject.hasSize) {
      _requestedTargetStepId = null;
      _observedTargetStepId = null;
      for (final position in _targetScrollPositions) {
        position.removeListener(_targetScrollChanged);
      }
      _targetScrollPositions.clear();
      return _waitingCard(context, step);
    }
    _observeTargetScroll(targetContext!, step.id);
    final overlayRenderObject = context.findRenderObject();
    if (overlayRenderObject is! RenderBox || !overlayRenderObject.hasSize) {
      return const SizedBox.shrink();
    }
    final targetTopLeft = overlayRenderObject.globalToLocal(
      targetObject.localToGlobal(Offset.zero),
    );
    final targetRect = targetTopLeft & targetObject.size;
    final overlaySize = overlayRenderObject.size;
    final viewport = Offset.zero & overlaySize;
    final visible = targetRect.intersect(viewport);
    final targetArea = targetRect.width * targetRect.height;
    final visibleFraction = targetArea <= 0
        ? 1.0
        : (visible.width * visible.height / targetArea).clamp(0.0, 1.0);
    if (visibleFraction < .7 && registration!.revealTargetInScrollView) {
      _revealTarget(step.id, targetContext);
    }
    return Positioned.fill(
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _SpotlightPainter(
                  target: targetRect,
                  color: Colors.black.withValues(alpha: .48),
                  accent: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
          ..._barriers(context, targetRect, overlaySize),
          Positioned.fill(
            child: CustomSingleChildLayout(
              delegate: _CoachmarkPositionDelegate(targetRect),
              child: SingleChildScrollView(
                child: _coachmarkCard(context, step, overlaySize.width),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _waitingCard(BuildContext context, GuidedWorkflowStep step) =>
      PositionedDirectional(
        end: 18,
        bottom: 18,
        child: Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(12),
          color: Theme.of(context).colorScheme.surface,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      Localizations.localeOf(context).languageCode == 'en'
                          ? 'Finding the registered guide target…'
                          : 'جارٍ تحديد موضع عنصر الإرشاد المسجّل…',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  List<Widget> _barriers(BuildContext context, Rect rect, Size size) {
    Widget barrier(Rect region) => Positioned.fromRect(
      rect: region,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: const SizedBox.expand(),
      ),
    );
    return [
      barrier(Rect.fromLTRB(0, 0, size.width, rect.top.clamp(0, size.height))),
      barrier(
        Rect.fromLTRB(
          0,
          rect.bottom.clamp(0, size.height),
          size.width,
          size.height,
        ),
      ),
      barrier(
        Rect.fromLTRB(
          0,
          rect.top.clamp(0, size.height),
          rect.left.clamp(0, size.width),
          rect.bottom.clamp(0, size.height),
        ),
      ),
      barrier(
        Rect.fromLTRB(
          rect.right.clamp(0, size.width),
          rect.top.clamp(0, size.height),
          size.width,
          rect.bottom.clamp(0, size.height),
        ),
      ),
    ];
  }

  Widget _coachmarkCard(
    BuildContext context,
    GuidedWorkflowStep step,
    double availableWidth,
  ) {
    final english = Localizations.localeOf(context).languageCode == 'en';
    return SizedBox(
      // A route/dialog transition may briefly report a zero-width overlay. Keep
      // the coachmark constraints valid during that frame and on narrow views.
      width: (availableWidth < 384 ? availableWidth - 24 : 360)
          .clamp(0.0, 360.0)
          .toDouble(),
      child: Material(
        key: const ValueKey('guided-coachmark-card'),
        elevation: 8,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      english ? step.titleEn : step.titleAr,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    '${widget.session.stepIndex + 1}/${widget.session.workflow!.steps.length}',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(english ? step.instructionEn : step.instructionAr),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 6,
                children: [
                  if (widget.session.stepIndex > 0)
                    TextButton(
                      onPressed: widget.session.previous,
                      child: Text(english ? 'Previous' : 'السابق'),
                    ),
                  TextButton(
                    onPressed: widget.session.pause,
                    child: Text(english ? 'Pause' : 'إيقاف مؤقت'),
                  ),
                  TextButton(
                    onPressed: widget.session.cancel,
                    child: Text(english ? 'Exit guide' : 'إنهاء الإرشاد'),
                  ),
                  if (step.requiredCompletionEvent == null)
                    FilledButton(
                      key: const ValueKey('guided-coachmark-next'),
                      onPressed: widget.session.advanceEducationalStep,
                      child: Text(english ? 'Next' : 'التالي'),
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

/// Places the coachmark in the larger free region beside its target.
/// Measuring the actual card during layout prevents it from covering the
/// control it is meant to explain, including on short dialogs and windows.
class _CoachmarkPositionDelegate extends SingleChildLayoutDelegate {
  const _CoachmarkPositionDelegate(this.target);

  final Rect target;

  static const _edge = 12.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = constraints.biggest;
    final region = _freeRegions(size).firstOrNull;
    if (region != null) {
      return BoxConstraints(
        maxWidth: math.min(360.0, region.width),
        maxHeight: region.height,
      );
    }
    return BoxConstraints(
      maxWidth: (size.width - _edge * 2).clamp(0.0, 360.0),
      maxHeight: (size.height - _edge * 2).clamp(0.0, size.height),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final region = _freeRegions(size).firstWhere(
      (candidate) =>
          candidate.width >= childSize.width &&
          candidate.height >= childSize.height,
      orElse: () =>
          _freeRegions(size).firstOrNull ??
          Rect.fromLTWH(
            _edge,
            _edge,
            math.max(0, size.width - _edge * 2),
            math.max(0, size.height - _edge * 2),
          ),
    );
    return Offset(
      region.left
          .clamp(_edge, math.max(_edge, size.width - childSize.width))
          .toDouble(),
      region.top
          .clamp(_edge, math.max(_edge, size.height - childSize.height))
          .toDouble(),
    );
  }

  List<Rect> _freeRegions(Size size) {
    final bounds = Offset.zero & size;
    final clipped = target.intersect(bounds);
    if (clipped.isEmpty) {
      return [
        Rect.fromLTRB(
          _edge,
          _edge,
          math.max(_edge, size.width - _edge),
          math.max(_edge, size.height - _edge),
        ),
      ];
    }
    final regions = [
      Rect.fromLTRB(
        _edge,
        _edge,
        math.max(_edge, clipped.left - _edge),
        math.max(_edge, size.height - _edge),
      ),
      Rect.fromLTRB(
        math.min(size.width - _edge, clipped.right + _edge),
        _edge,
        math.max(_edge, size.width - _edge),
        math.max(_edge, size.height - _edge),
      ),
      Rect.fromLTRB(
        _edge,
        _edge,
        math.max(_edge, size.width - _edge),
        math.max(_edge, clipped.top - _edge),
      ),
      Rect.fromLTRB(
        _edge,
        math.min(size.height - _edge, clipped.bottom + _edge),
        math.max(_edge, size.width - _edge),
        math.max(_edge, size.height - _edge),
      ),
    ];
    regions.removeWhere((region) => region.width <= 0 || region.height <= 0);
    regions.sort((a, b) => (b.width * b.height).compareTo(a.width * a.height));
    return regions;
  }

  @override
  bool shouldRelayout(covariant _CoachmarkPositionDelegate oldDelegate) =>
      oldDelegate.target != target;
}

class _SpotlightPainter extends CustomPainter {
  const _SpotlightPainter({
    required this.target,
    required this.color,
    required this.accent,
  });
  final Rect target;
  final Color color;
  final Color accent;
  @override
  void paint(Canvas canvas, Size size) {
    final hole = RRect.fromRectAndRadius(
      target.inflate(6),
      const Radius.circular(10),
    );
    final overlay = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(hole);
    canvas.drawPath(
      overlay,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..blendMode = BlendMode.srcOver,
    );
    canvas.drawRRect(
      hole,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) =>
      target != oldDelegate.target ||
      color != oldDelegate.color ||
      accent != oldDelegate.accent;
}

class VerifiedGuideCompletion {
  const VerifiedGuideCompletion._();
  static bool signalSaveSuccess(GuidedWorkflowSession session) =>
      session.completeEvent('operation.saved');
}

abstract interface class AssistantProviderAdapter {
  bool get isAvailable;
  Future<String> generateReply(
    String prompt, {
    required Map<String, Object?> context,
  });
  void cancel();
}

class LocalOnlyAssistantProvider implements AssistantProviderAdapter {
  const LocalOnlyAssistantProvider();
  @override
  bool get isAvailable => false;
  @override
  Future<String> generateReply(
    String prompt, {
    required Map<String, Object?> context,
  }) => Future.error(StateError('No cloud AI provider is configured.'));
  @override
  void cancel() {}
}
