import 'app_route_registry.dart';

/// Small, reviewed local knowledge layer. Route entries are generated from the
/// authoritative route registry; descriptions and aliases stay supplemental
/// and never redefine a destination or its permission.
class ScreenKnowledge {
  const ScreenKnowledge({
    required this.purposeAr,
    required this.purposeEn,
    this.aliasesAr = const [],
    this.aliasesEn = const [],
    this.relatedWorkflow,
    this.sectionsAr = '',
    this.sectionsEn = '',
    this.fieldsAr = '',
    this.fieldsEn = '',
    this.actionsAr = '',
    this.actionsEn = '',
    this.permissionsAr = '',
    this.permissionsEn = '',
    this.filtersAr = '',
    this.filtersEn = '',
    this.rulesAr = '',
    this.rulesEn = '',
  });

  final String purposeAr;
  final String purposeEn;
  final List<String> aliasesAr;
  final List<String> aliasesEn;
  final String? relatedWorkflow;
  final String sectionsAr;
  final String sectionsEn;
  final String fieldsAr;
  final String fieldsEn;
  final String actionsAr;
  final String actionsEn;
  final String permissionsAr;
  final String permissionsEn;
  final String filtersAr;
  final String filtersEn;
  final String rulesAr;
  final String rulesEn;

  String explanation({required bool english}) {
    final content = english
        ? <String>[
            purposeEn,
            if (sectionsEn.isNotEmpty) 'Sections: $sectionsEn',
            if (fieldsEn.isNotEmpty) 'Information: $fieldsEn',
            if (actionsEn.isNotEmpty) 'Actions: $actionsEn',
            if (permissionsEn.isNotEmpty) 'Access: $permissionsEn',
            if (filtersEn.isNotEmpty) 'Search and filters: $filtersEn',
            if (rulesEn.isNotEmpty) 'Important rules: $rulesEn',
          ]
        : <String>[
            purposeAr,
            if (sectionsAr.isNotEmpty) 'الأقسام: $sectionsAr',
            if (fieldsAr.isNotEmpty) 'المعلومات: $fieldsAr',
            if (permissionsAr.isNotEmpty) 'الصلاحيات: $permissionsAr',
            if (actionsAr.isNotEmpty) 'الإجراءات: $actionsAr',
            if (filtersAr.isNotEmpty) 'البحث والفلاتر: $filtersAr',
            if (rulesAr.isNotEmpty) 'قواعد مهمة: $rulesAr',
          ];
    return content.join('\n');
  }
}

abstract final class SystemKnowledgeRegistry {
  static const version = '1.0.67';

  static const Map<AppRouteId, ScreenKnowledge> screens = {
    AppRouteId.storeDashboard: ScreenKnowledge(
      purposeAr: 'نظرة عامة على عمليات المتجر ومؤشراته.',
      purposeEn: 'Overview of store operations and metrics.',
      aliasesAr: ['المتجر', 'نقطة البيع'],
      aliasesEn: ['store', 'pos'],
      sectionsAr: 'ملخص المبيعات والتحصيل والمخزون والذمم والمرتجعات.',
      sectionsEn:
          'Sales, collections, inventory, receivables, and returns summaries.',
      fieldsAr:
          'مؤشرات الفترة الحالية واليوم، وقوائم المخزون المنخفض والذمم عند توفر الصلاحية.',
      fieldsEn:
          'Current-period and today metrics, plus low-stock and receivables lists when authorized.',
      actionsAr:
          'فتح البيع أو إضافة منتج أو مورد أو شراء وفق الإجراء والصلاحية المتاحين.',
      actionsEn:
          'Open a sale or add a product, supplier, or purchase when the action and permission are available.',
      filtersAr:
          'تغيير الفترة يحدّث المؤشرات المرتبطة بها ولا يغيّر الفرع النشط.',
      filtersEn:
          'Changing the period refreshes period-based metrics and does not change the active branch.',
      rulesAr: 'المؤشرات تعتمد على دفتر المتجر المحلي وسجلات الفرع النشط.',
      rulesEn: 'Metrics use the local store ledger and active branch records.',
    ),
    AppRouteId.storeProducts: ScreenKnowledge(
      purposeAr: 'إدارة المنتجات المسجلة في المتجر.',
      purposeEn: 'Manage products registered in the store.',
      aliasesAr: ['الأصناف', 'المنتجات'],
      aliasesEn: ['items', 'products'],
      relatedWorkflow: 'store.product.registration',
      sectionsAr: 'بطاقات المنتجات والتصنيفات والموديلات أو وحدات SKU.',
      sectionsEn: 'Product cards, categories, and product variants or SKUs.',
      fieldsAr:
          'الاسم والعلامة والوصف والتصنيف والحالة والسعر والكود والباركود والكميات حسب الموقع.',
      fieldsEn:
          'Name, brand, description, category, active state, price, code, barcode, and quantities by location.',
      actionsAr:
          'إضافة أو تعديل منتج، إدارة وحدات SKU، عرض الحركات، إرفاق ملف، وتفعيل أو أرشفة حسب الصلاحية.',
      actionsEn:
          'Add or edit a product, manage SKUs, review movements, attach a file, and activate or archive when permitted.',
      filtersAr:
          'البحث بالاسم أو العلامة أو الكود أو الباركود، مع فلاتر التصنيف والنوع والحالة.',
      filtersEn:
          'Search by name, brand, code, or barcode, with category, kind, and status filters.',
      rulesAr:
          'السعر والمخزون مرتبطان بوحدات SKU وتُطبق قواعد المتجر الحالية على الأكواد والتعديلات.',
      rulesEn:
          'Prices and stock belong to SKUs; existing store rules govern codes and edits.',
    ),
    AppRouteId.storeSales: ScreenKnowledge(
      purposeAr: 'متابعة وتسجيل عمليات بيع المتجر المتاحة للمستخدم.',
      purposeEn: 'Review and record store sales available to the user.',
      aliasesAr: ['المبيعات', 'بيع منتج'],
      aliasesEn: ['sales', 'sell'],
      relatedWorkflow: 'store.sale.registration',
      sectionsAr: 'فواتير البيع وحالة السداد ووسائل التحصيل وإجراءات الفاتورة.',
      sectionsEn:
          'Sales invoices, payment status, collection methods, and invoice actions.',
      fieldsAr:
          'رقم الفاتورة والعميل عند وجوده والتاريخ والإجمالي والمدفوع والمتبقي والحالة وطريقة الدفع.',
      fieldsEn:
          'Invoice number, optional customer, date, total, paid amount, balance, status, and payment method.',
      actionsAr:
          'إنشاء عملية بيع وفتح تفاصيل الفاتورة وتسجيل تحصيل عند توافر الصلاحية.',
      actionsEn:
          'Create a sale, open invoice details, and record a collection when authorized.',
      filtersAr:
          'البحث برقم الفاتورة أو اسم العميل أو الملاحظات، مع الفترة والحالة والعميل.',
      filtersEn:
          'Search by invoice number, customer name, or notes, with period, status, and customer filters.',
      rulesAr:
          'تُراجع الكمية والسعر وتأكيد المبلغ عند انطباقه؛ لا يظهر نجاح قبل اكتمال الحفظ.',
      rulesEn:
          'Quantity, current price, and required money confirmation are validated; success is shown only after save completes.',
    ),
    AppRouteId.storePurchases: ScreenKnowledge(
      purposeAr: 'إدارة مشتريات المتجر وفق الصلاحيات الحالية.',
      purposeEn: 'Manage store purchases under current permissions.',
      aliasesAr: ['المشتريات'],
      aliasesEn: ['purchases'],
      relatedWorkflow: 'store.purchase.registration',
      sectionsAr: 'فواتير الشراء والمورد والمدفوعات والمستحقات.',
      sectionsEn: 'Purchase invoices, supplier, payments, and payables.',
      fieldsAr:
          'رقم المستند والمورد والتاريخ والمنتجات والكميات والأسعار والشحن والمدفوع والاستحقاق.',
      fieldsEn:
          'Document number, supplier, date, products, quantities, prices, shipping, paid amount, and due date.',
      actionsAr:
          'إنشاء فاتورة شراء وفتح تفاصيلها؛ الإجراءات المالية والمخزنية تخضع للصلاحيات.',
      actionsEn:
          'Create a purchase invoice and open its details; financial and stock operations remain permission-guarded.',
      filtersAr:
          'البحث برقم المستند أو المورد أو الملاحظات، مع الفترة والحالة والمورد.',
      filtersEn:
          'Search by document number, supplier, or notes, with period, status, and supplier filters.',
      rulesAr:
          'يتم تحديث المخزون والدفعات عبر معاملة المتجر؛ تُرفض الدفعات الزائدة والمنتجات غير الصالحة.',
      rulesEn:
          'Stock and payments are updated in the store transaction; overpayments and invalid products are rejected.',
    ),
    AppRouteId.storeSuppliers: ScreenKnowledge(
      purposeAr: 'عرض وإدارة بيانات موردي المتجر.',
      purposeEn: 'View and manage store supplier records.',
      aliasesAr: ['الموردين'],
      aliasesEn: ['suppliers'],
      relatedWorkflow: 'store.supplier.registration',
      sectionsAr: 'بطاقات الموردين وملخص التعاملات والرصيد المستحق.',
      sectionsEn:
          'Supplier cards, transaction summaries, and outstanding balance.',
      fieldsAr: 'الاسم والهاتف والبريد والعنوان والحالة والرصيد والمعاملات.',
      fieldsEn:
          'Name, phone, email, address, active state, balance, and transactions.',
      actionsAr:
          'إضافة أو تعديل مورد وفتح كشف الحساب وأرشفته أو إعادة تفعيله حسب الصلاحية.',
      actionsEn:
          'Add or edit a supplier, open its statement, and archive or reactivate when permitted.',
      filtersAr: 'البحث وفلتر حالة المورد.',
      filtersEn: 'Search and supplier-status filter.',
      rulesAr: 'بيانات المورد وسجله مقيدان بالفرع النشط والصلاحيات الفعلية.',
      rulesEn:
          'Supplier data and history are scoped to the active branch and effective permissions.',
    ),
    AppRouteId.storeInventory: ScreenKnowledge(
      purposeAr: 'متابعة مخزون منتجات المتجر.',
      purposeEn: 'Review store product inventory.',
      aliasesAr: ['المخزون', 'الجرد'],
      aliasesEn: ['inventory', 'stock'],
      sectionsAr: 'أرصدة وحدات SKU حسب الموقع وحركات النقل والجرد.',
      sectionsEn: 'SKU balances by location, stock transfers, and counts.',
      fieldsAr: 'المنتج والكود والموقع والحالة والكمية ونقطة إعادة الطلب.',
      fieldsEn:
          'Product, code, location, condition, quantity, and reorder point.',
      actionsAr: 'نقل المخزون يتطلب صلاحية المخزون؛ الجرد متاح للمالك فقط.',
      actionsEn:
          'Stock transfer requires inventory permission; stock counts are owner-only.',
      filtersAr: 'البحث بالمنتج أو الكود وفلترة الموقع ومستوى المخزون.',
      filtersEn:
          'Search by product or code and filter by location or stock level.',
      rulesAr:
          'يُرفض النقل الذي يتجاوز المتاح، ويتحقق الجرد من عدم تغير الرصيد منذ قراءة المراجعة.',
      rulesEn:
          'Transfers cannot exceed available stock; counts validate that the balance revision has not changed.',
    ),
    AppRouteId.storeCustomers: ScreenKnowledge(
      purposeAr: 'عرض حسابات عملاء المتجر المرتبطة بالمبيعات.',
      purposeEn: 'Review store customer accounts linked to sales.',
      aliasesAr: ['عملاء المتجر'],
      aliasesEn: ['store customers'],
      relatedWorkflow: 'store.customer.registration',
      sectionsAr: 'حسابات عملاء المتجر والأرصدة والمعاملات المرتبطة.',
      sectionsEn:
          'Store customer accounts, balances, and related transactions.',
      fieldsAr:
          'الاسم والهاتف والبريد والعنوان والرصيد والائتمان وسجل الفواتير.',
      fieldsEn:
          'Name, phone, email, address, balance, credit, and invoice history.',
      actionsAr:
          'إضافة أو تعديل عميل وفتح كشف الحساب وأرشفته أو إعادة تفعيله وفق الصلاحية.',
      actionsEn:
          'Add or edit a customer, open the statement, and archive or reactivate according to permission.',
      filtersAr: 'البحث وفلتر الحالة.',
      filtersEn: 'Search and status filter.',
      rulesAr:
          'سجل عميل المتجر مستقل عن ملف عضو النادي؛ الربط بعضو اختياري ولا يُفترض وجوده.',
      rulesEn:
          'A store customer is separate from a gym member; a member link is optional and is never assumed.',
    ),
    AppRouteId.storeReturns: ScreenKnowledge(
      purposeAr: 'متابعة مرتجعات المتجر حسب الإجراءات المتاحة.',
      purposeEn: 'Review store returns using available workflows.',
      aliasesAr: ['المرتجعات'],
      aliasesEn: ['returns'],
      sectionsAr: 'مرتجعات البيع والشراء وتسوياتها والمستند الأصلي.',
      sectionsEn:
          'Sales and purchase returns, their settlements, and source documents.',
      fieldsAr:
          'رقم المرتجع والطرف والتاريخ والإجمالي والتسوية النقدية والدين والائتمان.',
      fieldsEn:
          'Return number, party, date, total, cash settlement, debt settlement, and credit.',
      actionsAr:
          'فتح تفاصيل المرتجع أو بدء مرتجع من المستند الأصلي وفق الصلاحية.',
      actionsEn:
          'Open return details or begin a return from its source invoice when authorized.',
      filtersAr: 'البحث وفترة التاريخ المعروضة في الشاشة.',
      filtersEn: 'Search and the date range shown on the screen.',
      rulesAr:
          'لا تتجاوز الكمية المرتجعة الكمية الأصلية المتبقية بعد المرتجعات السابقة؛ التسوية تتبع قواعد المتجر.',
      rulesEn:
          'Returned quantity cannot exceed the source quantity remaining after previous returns; settlement follows store rules.',
    ),
    AppRouteId.storeReports: ScreenKnowledge(
      purposeAr: 'تقارير أداء ومبيعات المتجر.',
      purposeEn: 'Store sales and performance reports.',
      aliasesAr: ['تقارير المتجر'],
      aliasesEn: ['store analytics'],
      sectionsAr:
          'تقارير المبيعات والتحصيل والمخزون والمشتريات والذمم والمرتجعات والجرد والمنتجات.',
      sectionsEn:
          'Sales, collections, inventory, purchases, receivables, returns, counts, and product reports.',
      fieldsAr:
          'المقاييس والصفوف تتغير حسب التقرير والفترة والفرع والفلاتر المحددة.',
      fieldsEn:
          'Metrics and rows depend on the selected report, period, branch, and filters.',
      actionsAr:
          'اختيار التقرير والفلاتر وعرض النتائج وطباعتها أو تصديرها عند السماح.',
      actionsEn:
          'Select a report and filters, then view or print/export results when permitted.',
      filtersAr:
          'الفترة والطرف والمنتج والتصنيف والموقع وطريقة الدفع وفق نوع التقرير.',
      filtersEn:
          'Period, party, product, category, location, and payment method depending on report type.',
      rulesAr:
          'التقرير يقرأ دفتر المتجر ولا يعدّل السجلات المالية أو المخزنية.',
      rulesEn:
          'Reports read the store ledger and do not modify financial or inventory records.',
    ),
    AppRouteId.dashboard: ScreenKnowledge(
      purposeAr:
          'ملخص مؤشرات النادي والعمليات اليومية والإجراءات السريعة المسموح بها.',
      purposeEn:
          'Summary of club metrics, daily operations, and permitted quick actions.',
      aliasesAr: ['الرئيسية', 'لوحة المراقبة', 'العمليات اليومية'],
      aliasesEn: ['home', 'overview', 'operations'],
    ),
    AppRouteId.members: ScreenKnowledge(
      purposeAr:
          'البحث في ملفات الأعضاء وإدارة بياناتهم والعمليات المرتبطة المسموح بها.',
      purposeEn:
          'Search member records and manage member information and permitted related actions.',
      aliasesAr: ['المشتركين', 'إضافة عضو', 'تسجيل مشترك', 'ملف العضو'],
      aliasesEn: [
        'subscribers',
        'add member',
        'register member',
        'member profile',
      ],
      relatedWorkflow: 'member.registration',
      sectionsAr:
          'قائمة الأعضاء والبحث والتصفية؛ ومن تفاصيل العضو تبويبات الملف والاشتراكات والحساب المالي والتجميد والحضور. يظهر تبويب QR ومدخل الرمز فقط عند توفر members.qr.',
      sectionsEn:
          'Member list, search and filters; details has profile, subscriptions, account, freezes and attendance tabs. QR tab and launcher appear only with members.qr permission.',
      fieldsAr:
          'التسجيل المجمّع يتطلب الاسم والهاتف والباقة ونوع العضوية وتاريخ البدء؛ ويعرض الكود وتاريخ التسجيل ويتيح ملاحظات وقسمًا وصورة اختيارية. الخصم والدفعة الأولية وطريقتها وتاريخ التحصيل تعتمد على الصلاحية. التعديل يشمل الاسم والهاتف والملاحظات والصورة، وتصحيح الكود أو تاريخ التسجيل يتطلب سببًا.',
      fieldsEn:
          'Bundled registration requires a name, phone, package, membership type and start date; the generated code and registration date are displayed, with optional notes, section and photo. Discount, initial payment, method and collection date depend on permission. Editing supports name, phone, notes and photo; changing the code or registration date requires a reason.',
      actionsAr:
          'تسجيل عضو مع اشتراك أولي مسعّر، عرض التفاصيل والسجل وQR والطباعة، تعديل الملف، تصنيف القسم، تجديد الاشتراك، تسجيل دفعة أو مراجعة استرداد، إلغاء أو استعادة اشتراك، تجميد أو استئنافه، وأرشفة العضو أو استعادته بحسب الحالة والصلاحية.',
      actionsEn:
          'Register a member with an initial priced subscription; view details, history, QR and print; edit the profile; assign a section; renew; record a payment or review a refund; cancel or restore a subscription; freeze or resume; and archive or restore a member according to state and permission.',
      permissionsAr:
          'عرض route.members.view؛ وإجراءات مستقلة للأعضاء مثل members.create وmembers.edit وmembers.details وmembers.renew وmembers.payment وmembers.discount وmembers.refund وmembers.freeze وmembers.archive وmembers.restore. عرض/طباعة QR يتطلب members.qr، وطباعة الاشتراك تتطلب members.print؛ وتُطلب صلاحيات الاشتراك والحضور والتصنيف عند الحاجة. يعيد المستودع التحقق قبل التعديل.',
      permissionsEn:
          'View requires route.members.view. Bundled registration additionally requires members.create and subscriptions.create together; initial payments and discounts require members.payment and members.discount. Other operations use separate codes such as members.edit, members.details, members.renew, members.refund, members.freeze, members.archive and members.restore. QR visibility/printing requires members.qr; membership printing requires members.print; attendance and classification permissions apply where relevant. Repositories recheck authorization before writes.',
      filtersAr:
          'البحث بالاسم أو الهاتف أو كود العضوية؛ والحالة تشمل الكل والساري والمنتهي وقريب الانتهاء والمجمّد وبدون عضوية نشطة والمؤرشف. الترتيب بالاسم أو الأحدث أو الانتهاء أو الرصيد، مع قسم وحجم صفحة عند توفرهما.',
      filtersEn:
          'Search by name, phone or member code. Status filters include all, active, expired, expiring, frozen, without active membership and archived. Sort by name, newest, expiry or balance; the optional section filter can show unassigned members, and page size is configurable.',
      rulesAr:
          'نموذج التسجيل الحالي ينشئ ملف العضو والاشتراك المسعّر ضمن معاملة واحدة؛ يجب اختيار باقة ونوع عضوية نشطين وسعر نشط. الهاتف يخضع للتحقق الحالي والتكرار؛ القسم يتبع الفرع؛ الخصم والدفعة الأولية يتطلبان الصلاحيات المالية المناسبة. تعديل الكود أو تاريخ التسجيل تدقيق حساس ويتطلب سببًا، والاشتراكات المسجلة لا يعاد تسعيرها بتعديل الملف.',
      rulesEn:
          'The current registration form creates the member profile and priced subscription in one transaction; an active package, membership type and price are required. Phone validation and duplicate checks apply; sections are branch-scoped; discounts and initial payments require their respective financial permissions. Correcting the member code or registration date requires a reason, and editing the profile does not reprice recorded subscriptions.',
    ),
    AppRouteId.attendance: ScreenKnowledge(
      purposeAr: 'تسجيل ومراجعة الحضور والانصراف وفق الصلاحيات والتحقق الحالي.',
      purposeEn:
          'Record and review check-ins and check-outs under current permissions and validation.',
      aliasesAr: ['الحضور', 'تسجيل حضور', 'دخول وخروج'],
      aliasesEn: ['check in', 'check out', 'visits'],
    ),
    AppRouteId.packages: ScreenKnowledge(
      purposeAr: 'إدارة باقات الاشتراك المعتمدة في النظام.',
      purposeEn: 'Manage subscription packages configured in the system.',
      relatedWorkflow: 'catalog.package.create',
      aliasesAr: ['الباقات', 'باقة'],
      aliasesEn: ['plans', 'packages'],
      sectionsAr:
          'قائمة الباقات، وحالة التفعيل، وإجراءات الإضافة والتعديل والأرشفة حسب الصلاحية.',
      sectionsEn:
          'Package list, search/status filters, package detail dialog, and permission-gated add, edit, status, and archive actions.',
      fieldsAr: 'الاسم العربي، الكود الفريد، والوصف الاختياري.',
      fieldsEn: 'Arabic display name, unique code, and optional description.',
      actionsAr:
          'إضافة باقة، تعديل بياناتها، وتغيير حالتها أو أرشفتها عندما تسمح الصلاحية.',
      actionsEn:
          'Add a package, edit its details, and change its state or archive it when permitted.',
      permissionsAr:
          'عرض route.packages.view؛ وإنشاء packages.create؛ وتعديل packages.edit؛ وتغيير الحالة packages.status؛ والأرشفة packages.deleteArchive. تُفحص الصلاحية الفعلية قبل كل عملية.',
      permissionsEn:
          'View: route.packages.view; create: packages.create; edit: packages.edit; status: packages.status; archive: packages.deleteArchive. Effective permission is checked before each operation.',
      filtersAr: 'البحث بالاسم أو الكود، وتصفية الحالة عند توفرها.',
      filtersEn:
          'Search by package name or code and filter by status where available.',
      rulesAr:
          'الاسم والكود مطلوبان. يبدأ الكود بحرف إنجليزي صغير، ويتبعه من حرف إلى 39 حرفًا أو رقمًا أو شرطة سفلية. لا تُعدّل الأرشفة سجل الاشتراكات السابقة.',
      rulesEn:
          'Name and code are required. Codes start with a lowercase English letter and continue with 1–39 lowercase letters, digits, or underscores. Archiving does not rewrite historical subscriptions.',
    ),
    AppRouteId.prices: ScreenKnowledge(
      purposeAr: 'عرض وإدارة الأسعار المرتبطة بالباقات وأنواع العضوية.',
      purposeEn:
          'Review and manage prices associated with packages and membership types.',
      relatedWorkflow: 'catalog.price.create',
      aliasesAr: ['الأسعار', 'سعر الاشتراك'],
      aliasesEn: ['pricing', 'membership prices'],
      sectionsAr:
          'قائمة أسعار كل باقة ونوع عضوية، مع الحالات والأسعار الناقصة وإجراءات السعر.',
      sectionsEn:
          'Package/type price matrix, missing-price creation, price detail dialog, status controls, and permission-gated archive confirmation.',
      fieldsAr: 'الباقة، نوع العضوية، السعر بالجنيه، وحالة السعر.',
      fieldsEn: 'Package, membership type, EGP price, and price state.',
      actionsAr:
          'إضافة سعر، تعديل السعر، تفعيل أو إيقاف، وأرشفة السعر حسب الصلاحية.',
      actionsEn:
          'Add or edit a price, activate or deactivate it, and archive it when permitted.',
      permissionsAr:
          'عرض route.prices.view؛ وإنشاء prices.create؛ وتعديل prices.edit؛ وتغيير الحالة prices.status؛ والأرشفة prices.deleteArchive. تُفحص الصلاحية الفعلية قبل كل عملية.',
      permissionsEn:
          'View: route.prices.view; create: prices.create; edit: prices.edit; status: prices.status; archive: prices.deleteArchive. Effective permission is checked before each operation.',
      filtersAr:
          'البحث باسم الباقة أو نوع العضوية، وحالة السعر ومدته حسب عناصر الشاشة.',
      filtersEn:
          'Search by package or membership type and use the status/duration filters shown on the screen.',
      rulesAr:
          'السعر قيمة غير سالبة، ولا يُنشأ إلا لباقة ونوع عضوية نشطين. عند تعديل سعر مرتبط باشتراكات سابقة، يحفظ النظام سعرًا بديلًا ويؤرشف القديم للمحافظة على التاريخ.',
      rulesEn:
          'Price must be non-negative and is created only for an active package and membership type. Editing a price referenced by subscriptions archives the old row and creates a successor so historical records retain their original price.',
    ),
    AppRouteId.membershipTypes: ScreenKnowledge(
      purposeAr: 'إدارة أنواع ومدد العضوية المستخدمة في الاشتراكات.',
      purposeEn: 'Manage membership types and durations used by subscriptions.',
      relatedWorkflow: 'catalog.membershipType.create',
      aliasesAr: ['أنواع العضوية', 'مدد الاشتراك'],
      aliasesEn: ['membership types', 'durations'],
      sectionsAr: 'قائمة أنواع العضوية، مددها، وحالات التفعيل والأرشفة.',
      sectionsEn:
          'Membership-type list, duration definitions, detail dialog, activation controls, and permission-gated archive confirmation.',
      fieldsAr:
          'الاسم العربي، الكود الفريد، قيمة المدة، ووحدتها: أيام أو أشهر تقويمية.',
      fieldsEn:
          'Arabic display name, unique code, duration value, and unit: days or calendar months.',
      actionsAr:
          'إضافة نوع، تعديل بياناته ومدته، وتغيير حالته أو أرشفته حسب الصلاحية.',
      actionsEn:
          'Add a type, edit its details and duration, and change its state or archive it when permitted.',
      permissionsAr:
          'عرض route.membershipTypes.view؛ وإنشاء membershipTypes.create؛ وتعديل membershipTypes.edit؛ وتغيير الحالة membershipTypes.status؛ والأرشفة membershipTypes.deleteArchive. تُفحص الصلاحية الفعلية قبل كل عملية.',
      permissionsEn:
          'View: route.membershipTypes.view; create: membershipTypes.create; edit: membershipTypes.edit; status: membershipTypes.status; archive: membershipTypes.deleteArchive. Effective permission is checked before each operation.',
      filtersAr: 'البحث بالاسم أو الكود، وتصفية الحالة أو المدة حسب الشاشة.',
      filtersEn:
          'Search by name or code and filter by status or duration where shown.',
      rulesAr:
          'الاسم والكود مطلوبان. قيمة المدة عدد صحيح من 1 إلى 120. الأكواد تبدأ بحرف إنجليزي صغير وتتبعها أحرف صغيرة أو أرقام أو شرطة سفلية. يلزم سعر نشط للباقة والنوع قبل اختيار الاشتراك.',
      rulesEn:
          'Name and code are required. Duration is an integer from 1 to 120. Codes start with a lowercase English letter and continue with lowercase letters, digits, or underscores. A valid active package/type price is required to select a subscription.',
    ),
    AppRouteId.activeSubscriptions: ScreenKnowledge(
      purposeAr:
          'يعرض قائمة الأعضاء بعد تطبيق فلتر العضويات السارية، ويتيح الوصول إلى إجراءات الاشتراك المتاحة للمستخدم.',
      purposeEn:
          'Opens the members screen with the active-membership filter applied and exposes subscription actions allowed to the current user.',
      aliasesAr: [
        'الاشتراكات السارية',
        'تجديد اشتراك',
        'اشتراك شغال',
        'العضويات الفعالة',
        'اللي اشتراكهم ساري',
      ],
      aliasesEn: [
        'active memberships',
        'active subscriptions',
        'renew subscription',
        'current subscriptions',
      ],
      relatedWorkflow: 'member.subscription.renew',
      sectionsAr:
          'قائمة الأعضاء المفلترة للاشتراك الساري، وحالة العضوية وتاريخ الانتهاء، وإجراءات الصف مثل التجديد والتجميد حسب الصلاحية والأهلية. تفاصيل الاشتراك وسجل التجميد والدفعات موجودة في تفاصيل العضو.',
      sectionsEn:
          'The member list filtered to active memberships, membership status and expiry, and row actions such as renewal or freezing when permitted and eligible. Subscription details, freeze history, and payments are available from member details.',
      fieldsAr:
          'بيانات العضو الظاهرة في القائمة، والباقة ونوع العضوية وتواريخ البداية والانتهاء والحالة عند عرضها. لا يغيّر هذا المسار بيانات العضو لمجرد فتحه.',
      fieldsEn:
          'Member information shown in the list, plus package, membership type, start/end dates, and status where available. Opening this route does not change member data.',
      actionsAr:
          'فتح ملف العضو، وتجديد الاشتراك من صف العضو، وفتح تفاصيل الاشتراك أو سجل التجميد، مع إعادة فحص الصلاحية عند تنفيذ العملية.',
      actionsEn:
          'Open a member profile, start renewal from the member row, and review subscription or freeze history. Permissions are checked again when an operation is performed.',
      permissionsAr:
          'عرض المسار يتطلب route.activeSubscriptions.view. تعرض إجراءات التجديد والتجميد والإلغاء والاستعادة فقط عند توفر صلاحية كل إجراء، ويعيد المستودع فحصها عند الحفظ.',
      permissionsEn:
          'Opening this route requires route.activeSubscriptions.view. Renewal, freeze, cancellation, and restoration actions are individually permission-gated, and the repository rechecks access on save.',
      filtersAr:
          'يُطبّق المسار فلتر الساري على قائمة الأعضاء؛ استخدم البحث وفلاتر الحالة المتاحة في شاشة الأعضاء لتحديد السجل.',
      filtersEn:
          'The route applies the active filter to the member list; use the member screen search and available status filters to locate a record.',
      rulesAr:
          'تُحسب الحالة وفق الاشتراك وتاريخ العمل في النظام، وقد تتأثر بفترة تجميد فعالة. التجديد يستخدم الباقة والنوع ذوي السعر النشط؛ تاريخ البداية المقترح يعتمد على الاشتراكات السابقة، وتغييره يدويًا يتطلب subscriptions.changeDates. التجميد له حد حالي قدره ثلاث فرص مدى الحياة، وفترة التجميد لا تمدد الانتهاء تلقائيًا.',
      rulesEn:
          'Status is derived from the subscription and business date and may be affected by an effective freeze. Renewal requires an active package/type price; its suggested start is based on prior subscriptions, and changing it manually requires subscriptions.changeDates. Freeze eligibility includes a current lifetime limit of three, and a freeze does not automatically extend expiry.',
    ),
    AppRouteId.sessions: ScreenKnowledge(
      purposeAr: 'متابعة الحصص وأسعارها وعملياتها المتاحة.',
      purposeEn: 'Review sessions, their prices, and available operations.',
      relatedWorkflow: 'sessions.price.configure',
      aliasesAr: ['الحصص', 'حصة'],
      aliasesEn: ['sessions', 'class'],
      sectionsAr: 'قائمة الحصص، والفلاتر المتاحة، وإعداد سعر الحصة.',
      sectionsEn:
          'Session list, available filters, and session-price configuration.',
      fieldsAr: 'مبلغ الحصة، وحالة السعر، وتحديد ما إذا كان السعر افتراضيًا.',
      fieldsEn:
          'Session amount, active status, and whether the price is the default.',
      actionsAr: 'إضافة حصة وضبط سعرها من شاشة الإعدادات المتاحة.',
      actionsEn:
          'Create a session and configure its price using the existing screen.',
      permissionsAr:
          'عرض route.sessions.view وإدارة السعر sessions.prices.manage. يظل الحفظ خاضعًا للتحقق والصلاحية الحالية.',
      permissionsEn:
          'View: route.sessions.view; configure price: sessions.prices.manage. Saving uses the existing validation and authorization.',
      rulesAr:
          'يجب أن يكون السعر غير سالب وضمن الحد الحالي؛ والسعر الافتراضي يجب أن يكون نشطًا.',
      rulesEn:
          'The amount must be non-negative and within the current bound; a default price must be active.',
    ),
    AppRouteId.expenses: ScreenKnowledge(
      purposeAr: 'تسجيل ومراجعة مصروفات الفرع مع حفظ سجل تدقيق لكل تغيير.',
      purposeEn: 'Record and review expenses according to current permissions.',
      aliasesAr: [
        'المصروفات',
        'إضافة مصروف',
        'مصروف جديد',
        'تعديل مصروف',
        'إلغاء مصروف',
        'سجل المصروفات',
      ],
      aliasesEn: [
        'expenses',
        'add expense',
        'edit expense',
        'void expense',
        'expense ledger',
      ],
      relatedWorkflow: 'expense.registration',
      sectionsAr:
          'إجماليات الصفحة وجدول المصروفات ونموذج الإضافة أو التعديل وحوار التفاصيل وتأكيد الإلغاء.',
      sectionsEn:
          'Page totals, the expense table, create/edit form, record details, and void confirmation.',
      fieldsAr:
          'الوصف مطلوب بحد أقصى 180 حرفًا؛ المبلغ أكبر من صفر؛ طريقة الدفع نقدي أو تحويل؛ التاريخ لا يكون في المستقبل؛ الملاحظات اختيارية وبحد 1000 حرف؛ الإلغاء يتطلب سببًا حتى 240 حرفًا.',
      fieldsEn:
          'Description is required (maximum 180 characters); amount must be above zero; payment method is cash or transfer; date cannot be in the future; optional notes are limited to 1,000 characters; void requires a reason up to 240 characters.',
      actionsAr:
          'بحث وتصفية حسب الطريقة والحالة، تحديث القائمة وتقليب الصفحات وعرض التفاصيل وتعديل المصروف النشط أو إلغاؤه مع سبب.',
      actionsEn:
          'Search, filter by method and status, refresh, paginate, view details, edit an active expense, or void it with a reason.',
      permissionsAr:
          'عرض route.expenses.view، إضافة expenses.create، تعديل expenses.edit، وإلغاء expenses.void. يجري المستودع التحقق مرة أخرى عند القراءة والكتابة.',
      permissionsEn:
          'View: route.expenses.view; create: expenses.create; edit: expenses.edit; void: expenses.void. The repository rechecks authorization for reads and writes.',
      filtersAr:
          'بحث بالوصف، طريقة الدفع (الكل أو نقدي أو تحويل)، والحالة (نشط أو الكل أو ملغى) مع صفحات من خمسة سجلات.',
      filtersEn:
          'Description search, payment method (all, cash, transfer), status (active, all, voided), and five-record pages.',
      rulesAr:
          'البيانات معزولة حسب الفرع. يجب ألا يتجاوز المبلغ 9,000,000,000,000,000 قرش. الإلغاء تحديث غير هدّام يحفظ السجل وسببه ويستبعده من الإجماليات؛ المصروف الملغى لا يعدل أو يلغى ثانية. الحفظ يستخدم خدمة المستودع وسجل المزامنة الحالي.',
      rulesEn:
          'Data is branch-scoped. Amount may not exceed 9,000,000,000,000,000 minor units. Voiding is a non-destructive update that retains the record and reason and excludes it from totals; a voided entry cannot be edited or voided again. Saves use the existing repository and synchronization ledger.',
    ),
    AppRouteId.reports: ScreenKnowledge(
      purposeAr: 'استعراض التقارير والفلاتر والتصدير المتاح للمستخدم.',
      purposeEn: 'Browse reports, filters, and exports available to the user.',
      aliasesAr: ['التقارير', 'تقرير مالي', 'تقرير الحضور'],
      aliasesEn: ['analytics', 'financial report', 'attendance report'],
    ),
    AppRouteId.branches: ScreenKnowledge(
      purposeAr: 'إدارة الفروع وعرضها وفق الصلاحيات المعتمدة.',
      purposeEn: 'Manage and view branches according to granted permissions.',
      aliasesAr: ['الفروع'],
      aliasesEn: ['branches'],
    ),
    AppRouteId.settings: ScreenKnowledge(
      purposeAr:
          'تخصيص المظهر واللغة والعرض والتفضيلات المحلية ومراجعة حالة المزامنة.',
      purposeEn:
          'Configure appearance, language, display, local preferences, and review sync status.',
      aliasesAr: ['الإعدادات', 'اللغة', 'المظهر', 'المزامنة'],
      aliasesEn: ['preferences', 'language', 'appearance', 'sync'],
    ),
    AppRouteId.usersAccess: ScreenKnowledge(
      purposeAr: 'إدارة حسابات الموظفين والأدوار والصلاحيات المتاحة للمالك.',
      purposeEn:
          'Manage staff accounts, roles, and permissions available to the owner.',
      aliasesAr: ['الموظفين', 'المستخدمين', 'الصلاحيات'],
      aliasesEn: [
        'employees',
        'users',
        'roles',
        'permissions',
        'employee access matrix',
      ],
      relatedWorkflow: 'employee.account.create',
      sectionsAr:
          'تبويبات الحسابات والأدوار وسجل التدقيق، مع البحث وفلاتر الحالة والفرع والدور في الحسابات، ومصفوفة الصلاحيات للأدوار.',
      sectionsEn:
          'Accounts, roles, and audit tabs. Accounts support search and status, branch, and role filters; the roles view exposes the permission matrix.',
      fieldsAr:
          'بيانات الحساب والاسم والهاتف والدور والفرع وحالة التفعيل بحسب النموذج الحالي. تُعرض الأدوار والصلاحيات الفعلية من سجل الصلاحيات، لا من اسم الدور وحده.',
      fieldsEn:
          'Account name, phone, role, branch, and activation state as exposed by the current form. Effective access comes from the permission registry, not the role label alone.',
      actionsAr:
          'إنشاء الحساب وتعديله وتغيير حالته وإدارة الأدوار والصلاحيات ومراجعة سجل التدقيق وفق ما تسمح به الشاشة والصلاحيات الفعلية. يتوفر إرشاد إنشاء حساب موظف وإرشاد مستقل لمراجعة صلاحياته؛ لا يحفظ الإرشاد التغيير قبل نجاح المستودع.',
      actionsEn:
          'Create or edit accounts, change account state, manage roles and permissions, and review audit history as exposed by the screen and effective access. Separate guided flows cover account creation and permission review; guidance does not record a change until the repository save succeeds.',
      permissionsAr:
          'هذه الشاشة مقيدة بالمالك في التنفيذ الحالي، كما يعاد فحص الصلاحية داخل مستودع إدارة المستخدمين قبل العمليات الحساسة. لا يمنح المساعد صلاحية إضافية.',
      permissionsEn:
          'The current screen is owner-restricted, and the user-management repository rechecks access for sensitive operations. The assistant cannot grant itself access.',
      filtersAr:
          'يمكن البحث والتصفية بالحالة والدور والفرع في تبويب الحسابات؛ التصفية لا توسّع نطاق الفروع المسموح للمستخدم.',
      filtersEn:
          'Accounts can be searched and filtered by status, role, and branch; filtering never expands the user’s authorized branch scope.',
      rulesAr:
          'تتطلب إدارة الحسابات مالكًا مصرحًا به. تغيير الصلاحيات يؤثر في الوصول الفعلي ويجب مراجعته قبل التأكيد؛ تغيّر صلاحية المستخدم أثناء المحادثة يستلزم إعادة التحقق.',
      rulesEn:
          'Account administration requires an authorized owner. Permission changes affect effective access and must be reviewed before confirmation; access is revalidated if permissions change during a conversation.',
    ),
    AppRouteId.exercises: ScreenKnowledge(
      purposeAr: 'إدارة مكتبة التمارين وبياناتها ووسائطها المتاحة.',
      purposeEn: 'Manage exercise library records and available media.',
      aliasesAr: ['التمارين', 'مكتبة التمارين'],
      aliasesEn: ['exercise library', 'workouts'],
      sectionsAr: 'قائمة التمارين والبحث والتصفية والتفاصيل والوسائط المتاحة.',
      sectionsEn:
          'Exercise list, search and filters, exercise details, and available media.',
      fieldsAr:
          'بيانات التمرين المعروضة مثل الاسم والتصنيف والعضلات والتعليمات والوسائط بحسب السجل.',
      fieldsEn:
          'Exercise details exposed by the record, such as name, category, muscles, instructions, and available media.',
      actionsAr:
          'البحث وفتح سجل التمرين وإدارته وفق صلاحيات مكتبة التدريب الحالية.',
      actionsEn:
          'Search, open, and manage exercise records according to current training-library permissions.',
      permissionsAr:
          'تُطبق صلاحيات مكتبة التمارين الفعلية على العرض والتعديل؛ لا تكشف نتائج البحث سجلات غير مصرح بها.',
      permissionsEn:
          'Effective exercise-library permissions govern viewing and editing; search does not expose unauthorized records.',
      filtersAr: 'استخدم البحث والتصنيفات المتاحة في الشاشة لتحديد التمرين.',
      filtersEn:
          'Use the search and category filters shown on the screen to locate an exercise.',
      rulesAr:
          'تُستخدم التمارين المسجلة في محرر برامج التدريب؛ تغيير سجل المكتبة لا يعني تعديل برنامج محفوظ سابقًا.',
      rulesEn:
          'Registered exercises are selectable in the workout editor; changing a library record does not rewrite an already saved plan.',
    ),
    AppRouteId.muscles: ScreenKnowledge(
      purposeAr: 'إدارة بيانات العضلات المستخدمة في مكتبة التدريب.',
      purposeEn: 'Manage muscle records used by the training library.',
      aliasesAr: ['العضلات'],
      aliasesEn: ['muscle library'],
      sectionsAr:
          'قائمة العضلات والبحث وحالة التفعيل والتفاصيل التي تعرضها الشاشة.',
      sectionsEn:
          'Muscle records, search, activation state, and details exposed by this screen.',
      fieldsAr: 'اسم العضلة وبياناتها وحالتها بحسب نموذج المكتبة الحالي.',
      fieldsEn:
          'Muscle name, record fields, and active state as exposed by the current library form.',
      actionsAr: 'البحث وإدارة سجل العضلة وفق الصلاحيات الحالية.',
      actionsEn:
          'Search and manage a muscle record within current permissions.',
      permissionsAr: 'تخضع القراءة والتغييرات لصلاحيات مكتبة التدريب الفعلية.',
      permissionsEn:
          'Read and change operations use the effective training-library permissions.',
      rulesAr:
          'تُستخدم العضلات كتصنيفات في مكتبة التمارين ولا يغيّر تحديثها خطط التدريب المحفوظة تلقائيًا.',
      rulesEn:
          'Muscle records categorize the exercise library; updating them does not automatically alter saved workout plans.',
    ),
    AppRouteId.foods: ScreenKnowledge(
      purposeAr: 'إدارة مكتبة المواد الغذائية وقيمها المسجلة.',
      purposeEn:
          'Manage food-library records and their stored nutrition values.',
      aliasesAr: ['الأغذية', 'الأطعمة', 'مكتبة الطعام'],
      aliasesEn: ['foods', 'food library'],
      sectionsAr: 'قائمة الأغذية وبحث المكتبة والتفاصيل الغذائية المتاحة.',
      sectionsEn:
          'Food records, library search, and available nutrition details.',
      fieldsAr:
          'اسم الغذاء وقيم الطاقة والعناصر الغذائية والوحدات المسجلة في المكتبة.',
      fieldsEn:
          'Food name, energy and nutrient values, and units stored in the library.',
      actionsAr:
          'البحث وفتح سجل الغذاء وإدارته وفق الصلاحيات؛ ويمكن اختيار الغذاء من محرر الوجبات.',
      actionsEn:
          'Search, open, and manage a food record within permissions; foods can also be selected in the meal editor.',
      permissionsAr:
          'تُطبق صلاحيات مكتبة الأغذية على القراءة والتعديلات، كما يُعاد فحص صلاحية إدارة السجل.',
      permissionsEn:
          'Food-library permissions govern reads and changes; record management rechecks effective access.',
      rulesAr:
          'تُستخدم القيم والوحدات المسجلة عند إضافة الغذاء إلى وجبة. تعديل المكتبة لا يغيّر نسخة خطة محفوظة تلقائيًا.',
      rulesEn:
          'Stored values and units are used when a food is added to a meal. Editing the library does not automatically rewrite saved plans.',
    ),
    AppRouteId.workoutPlans: ScreenKnowledge(
      purposeAr: 'إنشاء وإدارة برامج التدريب وفق المحرر وقواعده الحالية.',
      purposeEn:
          'Create and manage workout plans using the current editor and rules.',
      aliasesAr: ['نظام تدريب', 'برنامج تدريب', 'جدول تمرين'],
      aliasesEn: ['training plan', 'workout plan', 'workout builder'],
      relatedWorkflow: 'workout.plan.create',
      sectionsAr:
          'قائمة الخطط والبحث والحالة والتفاصيل ومحرر من أربع مراحل: اختيار المستفيد، تفاصيل الخطة، الجدول الأسبوعي، والمعاينة.',
      sectionsEn:
          'Plan list, search, status and details, plus a four-stage editor: beneficiary, plan details, weekly schedule, and preview.',
      fieldsAr:
          'المستفيد، العنوان، الهدف والمستوى، تاريخ البداية، المدة بالأيام، عدد أيام التدريب أسبوعيًا، وملاحظات الخطة. يتضمن الجدول أيام التدريب والراحة والتمارين ومجموعاتها وتكراراتها وأوزانها وفترات الراحة ومدتها وإيقاعها وتعليماتها.',
      fieldsEn:
          'Beneficiary, title, goal and experience level, start date, duration in days, training days per week, and notes. The schedule contains training/rest days and exercises with sets, repetitions, weights, rest, duration, tempo, and instructions.',
      actionsAr:
          'إنشاء الخطة أو تعديلها كمسودة أو نشطة، بناء الجدول وإضافة التمارين من المكتبة، تغيير الحالة إلى مسودة أو نشط أو مكتمل أو متوقف، وأرشفة الخطة بعد التأكيد. تتاح معاينة PDF وحفظه أو طباعته حسب الصلاحية.',
      actionsEn:
          'Create or edit a plan as draft or active, build its schedule from the exercise library, change its status to draft, active, completed, or stopped, and archive it after confirmation. Preview, save, or print a PDF when authorized.',
      permissionsAr:
          'يتطلب العرض route.workoutPlans.view؛ الإنشاء workoutPlans.create، التعديل workoutPlans.edit، والأرشفة والحذف والطباعة صلاحيات منفصلة. يحفظ المستودع الفعال النطاق الفرعي ويعيد التحقق.',
      permissionsEn:
          'Viewing requires route.workoutPlans.view; create/edit/archive/delete/print use workoutPlans.create, workoutPlans.edit, workoutPlans.archive, workoutPlans.delete, and workoutPlans.print. Repository operations recheck branch scope and access.',
      filtersAr:
          'تدعم القائمة البحث وفلتر الحالة. البحث والنتائج مقيدان بالفرع والمستخدم المصرح.',
      filtersEn:
          'The list supports search and status filtering. Queries and results remain within the authorized branch/user scope.',
      rulesAr:
          'يتطلب الحفظ مستفيدًا وعنوانًا ومدة وأيامًا متوافقة مع التحقق الحالي؛ لا يُفعّل البرنامج إلا من خلال حفظ نشط بعد استكمال شروط المحرر. الإرشاد لا يعتبر الحفظ ناجحًا إلا بعد عودة المستودع بنجاح.',
      rulesEn:
          'Saving requires a beneficiary, title, duration, and schedule accepted by current validation. Activation uses the existing active-save path after editor checks. Guidance reports success only after the repository save returns successfully.',
    ),
    AppRouteId.nutritionPlans: ScreenKnowledge(
      purposeAr: 'إنشاء وإدارة البرامج الغذائية وحساباتها وفق المحرر الحالي.',
      purposeEn:
          'Create and manage nutrition plans and calculations using the current editor.',
      aliasesAr: ['نظام غذائي', 'برنامج تغذية', 'السعرات والماكروز'],
      aliasesEn: ['nutrition plan', 'meal plan', 'calories', 'macros'],
      relatedWorkflow: 'nutrition.plan.create',
      sectionsAr:
          'قائمة الخطط والبحث والحالة والتفاصيل ومحرر من ست مراحل: اختيار المستفيد، تفاصيل الخطة، حساب الطاقة، الماكروز، الوجبات، والمعاينة.',
      sectionsEn:
          'Plan list, search, status and details, plus a six-stage editor: beneficiary, plan details, energy calculation, macros, meals, and preview.',
      fieldsAr:
          'المستفيد والعنوان والهدف وتواريخ الخطة والقياسات المتاحة مثل العمر والوزن والطول ونسبة الدهون والكتلة الخالية من الدهون؛ مع الجنس وطريقة حساب BMR ومستوى النشاط ومعامل النشاط والتعديل الحراري وأهداف البروتين والكربوهيدرات والدهون. الوجبات تحتوي أغذية وكميات ووحدات.',
      fieldsEn:
          'Beneficiary, title, goal and plan dates; available measurements such as age, weight, height, body-fat percentage and lean mass; sex, BMR method, activity level/factor, calorie adjustment, protein/carbohydrate/fat targets, and meals with food quantities and units.',
      actionsAr:
          'إنشاء أو تعديل مسودة، اختيار المعادلة ومراجعة قيم الطاقة والماكروز، بناء الوجبات وترتيبها، تغيير الحالة إلى مسودة أو نشط أو مكتمل أو متوقف، وأرشفة الخطة بعد التأكيد. تتاح معاينة PDF وحفظه أو طباعته حسب الصلاحية.',
      actionsEn:
          'Create or edit a draft, select an equation and review energy/macros, build and order meals, change status to draft, active, completed, or stopped, and archive after confirmation. Preview, save, or print a PDF when permitted.',
      permissionsAr:
          'يتطلب العرض route.nutritionPlans.view؛ الإنشاء nutritionPlans.create والتعديل nutritionPlans.edit، والطباعة nutritionPlans.print. اختيار بيانات العضو يتطلب صلاحية قراءة الأعضاء؛ وتظل عمليات المستودع مقيدة بالفرع والصلاحيات.',
      permissionsEn:
          'Viewing requires route.nutritionPlans.view; create/edit/archive/delete/PDF use nutritionPlans.create, nutritionPlans.edit, nutritionPlans.archive, nutritionPlans.delete, and nutritionPlans.print. Member selection requires member-read access; repository operations remain branch- and permission-scoped.',
      filtersAr:
          'تدعم القائمة البحث وفلتر الحالة. نتائج المستفيد والخطة محكومة بفرع العمل والصلاحيات.',
      filtersEn:
          'The plan list supports search and status filtering. Beneficiary and plan results are restricted to the active branch and effective permissions.',
      rulesAr:
          'طريقة الحساب مطلوبة قبل حفظ الخطة. يمنع المحرر تجاوز مجموع سعرات الوجبات للهدف، وينبه إلى مجموع نسب الماكروز أو توافق سعراتها مع المدخلات. الحفظ النشط لا يتجاوز التحقق الحالي، وإتمام الإرشاد مرتبط بنجاح حفظ المستودع.',
      rulesEn:
          'A calculation method is required before saving. The editor blocks meal calories above the target and checks macro percentages or calorie consistency depending on input mode. Activation uses existing validation, and guidance completion is tied to successful repository save.',
    ),
  };

  static ScreenKnowledge? forRoute(AppRouteId id) => screens[id];

  static List<AppRouteDefinition> get uncoveredRoutes => AppRouteRegistry.routes
      .where((route) => !screens.containsKey(route.id))
      .toList(growable: false);
}
