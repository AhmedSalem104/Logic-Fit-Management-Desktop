import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @overrideReasona2ec7d.
  ///
  /// In ar, this message translates to:
  /// **'\nسبب الاستثناء: {arg0}'**
  String overrideReasona2ec7d(String arg0);

  /// No description provided for @total8ad761.
  ///
  /// In ar, this message translates to:
  /// **'   |   الإجمالي: {arg0}'**
  String total8ad761(String arg0);

  /// No description provided for @total6462fc.
  ///
  /// In ar, this message translates to:
  /// **' · الإجمالي: {arg0}'**
  String total6462fc(String arg0);

  /// No description provided for @voided6042df.
  ///
  /// In ar, this message translates to:
  /// **' • ملغاة'**
  String get voided6042df;

  /// No description provided for @atLeastCharactersc995ab.
  ///
  /// In ar, this message translates to:
  /// **'12 حرفًا على الأقل'**
  String get atLeastCharactersc995ab;

  /// No description provided for @days3788bb.
  ///
  /// In ar, this message translates to:
  /// **'14 يومًا'**
  String get days3788bb;

  /// No description provided for @months5232eb.
  ///
  /// In ar, this message translates to:
  /// **'3 أشهر'**
  String get months5232eb;

  /// No description provided for @daysc2b335.
  ///
  /// In ar, this message translates to:
  /// **'30 يومًا'**
  String get daysc2b335;

  /// No description provided for @monthsced5db.
  ///
  /// In ar, this message translates to:
  /// **'6 أشهر'**
  String get monthsced5db;

  /// No description provided for @daysaee15f.
  ///
  /// In ar, this message translates to:
  /// **'60 يومًا'**
  String get daysaee15f;

  /// No description provided for @days17eb7e.
  ///
  /// In ar, this message translates to:
  /// **'7 أيام'**
  String get days17eb7e;

  /// No description provided for @inOuta0e58b.
  ///
  /// In ar, this message translates to:
  /// **'{arg0}  •  {arg1}\nدخول {arg2}   •   خروج {arg3}{arg4}'**
  String inOuta0e58b(
    String arg0,
    String arg1,
    String arg2,
    String arg3,
    String arg4,
  );

  /// No description provided for @egp7dd6df.
  ///
  /// In ar, this message translates to:
  /// **'{arg0} ج.م'**
  String egp7dd6df(String arg0);

  /// No description provided for @egp9a31e7.
  ///
  /// In ar, this message translates to:
  /// **'{arg0} ج.م.'**
  String egp9a31e7(String arg0);

  /// No description provided for @minfaf1ec.
  ///
  /// In ar, this message translates to:
  /// **'{arg0} دقيقة'**
  String minfaf1ec(String arg0);

  /// No description provided for @hMin64eca9.
  ///
  /// In ar, this message translates to:
  /// **'{arg0} س {arg1} د'**
  String hMin64eca9(String arg0, String arg1);

  /// No description provided for @hoursa189bf.
  ///
  /// In ar, this message translates to:
  /// **'{arg0} ساعة'**
  String hoursa189bf(String arg0);

  /// No description provided for @rows43b7e0.
  ///
  /// In ar, this message translates to:
  /// **'{arg0} صف'**
  String rows43b7e0(String arg0);

  /// No description provided for @results4b1f2a.
  ///
  /// In ar, this message translates to:
  /// **'{arg0} نتيجة{arg1}'**
  String results4b1f2a(String arg0, String arg1);

  /// No description provided for @days931d38.
  ///
  /// In ar, this message translates to:
  /// **'{arg0} يومًا'**
  String days931d38(String arg0);

  /// No description provided for @originalPriceDiscountTotal3fd964.
  ///
  /// In ar, this message translates to:
  /// **'{arg0} • {arg1} — {arg2} • {arg3}\nالسعر الأصلي {arg4} • الخصم {arg5} • النهائي {arg6}'**
  String originalPriceDiscountTotal3fd964(
    String arg0,
    String arg1,
    String arg2,
    String arg3,
    String arg4,
    String arg5,
    String arg6,
  );

  /// No description provided for @refunded97642d.
  ///
  /// In ar, this message translates to:
  /// **'{arg0} • {arg1} • مسترد {arg2}{arg3}'**
  String refunded97642d(String arg0, String arg1, String arg2, String arg3);

  /// No description provided for @by681255.
  ///
  /// In ar, this message translates to:
  /// **'{arg0} • بواسطة {arg1}{arg2}'**
  String by681255(String arg0, String arg1, String arg2);

  /// No description provided for @egpdabbf8.
  ///
  /// In ar, this message translates to:
  /// **'{arg0}.{arg1} ج.م'**
  String egpdabbf8(String arg0, String arg1);

  /// No description provided for @lastDays349de9.
  ///
  /// In ar, this message translates to:
  /// **'آخر 7 أيام'**
  String get lastDays349de9;

  /// No description provided for @lastServerReceiptf95583.
  ///
  /// In ar, this message translates to:
  /// **'آخر إقرار استلام من الخادم'**
  String get lastServerReceiptf95583;

  /// No description provided for @latestMembership9e618f.
  ///
  /// In ar, this message translates to:
  /// **'آخر اشتراك'**
  String get latestMembership9e618f;

  /// No description provided for @lastServerConfirmation3180bf.
  ///
  /// In ar, this message translates to:
  /// **'آخر تأكيد من الخادم: {arg0}'**
  String lastServerConfirmation3180bf(String arg0);

  /// No description provided for @lastUpdated2723fb.
  ///
  /// In ar, this message translates to:
  /// **'آخر تحديث'**
  String get lastUpdated2723fb;

  /// No description provided for @lastModified2d56dc.
  ///
  /// In ar, this message translates to:
  /// **'آخر تعديل'**
  String get lastModified2d56dc;

  /// No description provided for @lastSync859be3.
  ///
  /// In ar, this message translates to:
  /// **'آخر مزامنة {arg0} {arg1}'**
  String lastSync859be3(String arg0, String arg1);

  /// No description provided for @lastSavedSync1e6fe4.
  ///
  /// In ar, this message translates to:
  /// **'آخر مزامنة محفوظة'**
  String get lastSavedSync1e6fe4;

  /// No description provided for @recentRenewalsf673dd.
  ///
  /// In ar, this message translates to:
  /// **'أحدث التجديدات'**
  String get recentRenewalsf673dd;

  /// No description provided for @recentCollections025f5a.
  ///
  /// In ar, this message translates to:
  /// **'أحدث المقبوضات'**
  String get recentCollections025f5a;

  /// No description provided for @enterAClubNameAndChecke8ed15.
  ///
  /// In ar, this message translates to:
  /// **'أدخل اسم النادي وتأكد من صحة القيم المحددة.'**
  String get enterAClubNameAndChecke8ed15;

  /// No description provided for @enterAValidUsernameee51ab.
  ///
  /// In ar, this message translates to:
  /// **'أدخل اسم مستخدم صحيحًا'**
  String get enterAValidUsernameee51ab;

  /// No description provided for @enterYourEmailAddressAndPasswordfacbf9.
  ///
  /// In ar, this message translates to:
  /// **'أدخل البريد الإلكتروني وكلمة المرور.'**
  String get enterYourEmailAddressAndPasswordfacbf9;

  /// No description provided for @enterTheAmountPaymentMethodAnd635d0c.
  ///
  /// In ar, this message translates to:
  /// **'أدخل المبلغ وطريقة الدفع وتاريخ التحصيل الفعلي.'**
  String get enterTheAmountPaymentMethodAnd635d0c;

  /// No description provided for @enterAValidNonNegativePrice757c57.
  ///
  /// In ar, this message translates to:
  /// **'أدخل سعرًا صحيحًا غير سالب'**
  String get enterAValidNonNegativePrice757c57;

  /// No description provided for @enterAValidNonNegativeDiscount54c4c8.
  ///
  /// In ar, this message translates to:
  /// **'أدخل قيمة خصم صحيحة غير سالبة'**
  String get enterAValidNonNegativeDiscount54c4c8;

  /// No description provided for @enterAValueFromTo80a752.
  ///
  /// In ar, this message translates to:
  /// **'أدخل قيمة من 1 إلى 120'**
  String get enterAValueFromTo80a752;

  /// No description provided for @enterAValidAmount2d9235.
  ///
  /// In ar, this message translates to:
  /// **'أدخل مبلغًا صحيحًا'**
  String get enterAValidAmount2d9235;

  /// No description provided for @enterAnAmountGreaterThanZero72e216.
  ///
  /// In ar, this message translates to:
  /// **'أدخل مبلغًا صحيحًا أكبر من صفر'**
  String get enterAnAmountGreaterThanZero72e216;

  /// No description provided for @enterANonNegativeAmountWithb7d087.
  ///
  /// In ar, this message translates to:
  /// **'أدخل مبلغًا غير سالب بمنزلتين عشريتين'**
  String get enterANonNegativeAmountWithb7d087;

  /// No description provided for @archiveb42d1d.
  ///
  /// In ar, this message translates to:
  /// **'أرشفة'**
  String get archiveb42d1d;

  /// No description provided for @archiveBranch11ff18.
  ///
  /// In ar, this message translates to:
  /// **'أرشفة الفرع'**
  String get archiveBranch11ff18;

  /// No description provided for @archiveThisBranchdaf628.
  ///
  /// In ar, this message translates to:
  /// **'أرشفة الفرع؟'**
  String get archiveThisBranchdaf628;

  /// No description provided for @archiveeb5c62.
  ///
  /// In ar, this message translates to:
  /// **'أرشيف'**
  String get archiveeb5c62;

  /// No description provided for @outstandingBalances7054e2.
  ///
  /// In ar, this message translates to:
  /// **'أرصدة مستحقة'**
  String get outstandingBalances7054e2;

  /// No description provided for @calendarMonthsdcbc28.
  ///
  /// In ar, this message translates to:
  /// **'أشهر تقويمية'**
  String get calendarMonthsdcbc28;

  /// No description provided for @calendarMonthsWithAnInclusiveEnd36d170.
  ///
  /// In ar, this message translates to:
  /// **'أشهر تقويمية، مع نهاية شاملة'**
  String get calendarMonthsWithAnInclusiveEnd36d170;

  /// No description provided for @addTheFirstMemberToStart3f27f8.
  ///
  /// In ar, this message translates to:
  /// **'أضف أول عضو لبدء إدارة الاشتراكات.'**
  String get addTheFirstMemberToStart3f27f8;

  /// No description provided for @askForConfirmationBeforeSensitiveActions33a86d.
  ///
  /// In ar, this message translates to:
  /// **'أظهر تأكيدًا قبل العمليات الحساسة.'**
  String get askForConfirmationBeforeSensitiveActions33a86d;

  /// No description provided for @uniqueMembers05a7cf.
  ///
  /// In ar, this message translates to:
  /// **'أعضاء فريدون'**
  String get uniqueMembers05a7cf;

  /// No description provided for @systemNavigationColors41145b.
  ///
  /// In ar, this message translates to:
  /// **'ألوان النظام والتنقل'**
  String get systemNavigationColors41145b;

  /// No description provided for @createTheFirstLocalOwnerAccount9aaf84.
  ///
  /// In ar, this message translates to:
  /// **'أنشئ أول حساب مالك محلي. لا يحتاج الإعداد إلى اتصال بالإنترنت.'**
  String get createTheFirstLocalOwnerAccount9aaf84;

  /// No description provided for @membershipTypes07f04a.
  ///
  /// In ar, this message translates to:
  /// **'أنواع العضويات'**
  String get membershipTypes07f04a;

  /// No description provided for @days194c9f.
  ///
  /// In ar, this message translates to:
  /// **'أيام'**
  String get days194c9f;

  /// No description provided for @calendarDaysdd2a1d.
  ///
  /// In ar, this message translates to:
  /// **'أيام تقويمية'**
  String get calendarDaysdd2a1d;

  /// No description provided for @calendarDaysWithAnInclusiveEnd8b2469.
  ///
  /// In ar, this message translates to:
  /// **'أيام تقويمية، مع نهاية شاملة'**
  String get calendarDaysWithAnInclusiveEnd8b2469;

  /// No description provided for @sVisitWasAutomaticallyClosedAfterbc438e.
  ///
  /// In ar, this message translates to:
  /// **'أُغلقت زيارة {arg0} تلقائيًا عند بلوغ ٦٠ دقيقة.'**
  String sVisitWasAutomaticallyClosedAfterbc438e(String arg0);

  /// No description provided for @action1cba3a.
  ///
  /// In ar, this message translates to:
  /// **'إجراء'**
  String get action1cba3a;

  /// No description provided for @totalMembersb24e3a.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي الأعضاء'**
  String get totalMembersb24e3a;

  /// No description provided for @totalSyncedMembersca6cbf.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي الأعضاء المتزامنين'**
  String get totalSyncedMembersca6cbf;

  /// No description provided for @totalValidRefunds5e6f16.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي الاستردادات الصحيحة'**
  String get totalValidRefunds5e6f16;

  /// No description provided for @totalValidPayments0297af.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي الدفعات الصحيحة'**
  String get totalValidPayments0297af;

  /// No description provided for @totalAmountDuebb198e.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي المستحقات'**
  String get totalAmountDuebb198e;

  /// No description provided for @totalMemberVisitsToday62e498.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي زيارات الأعضاء اليوم'**
  String get totalMemberVisitsToday62e498;

  /// No description provided for @hidePassword7fbdeb.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء كلمة المرور'**
  String get hidePassword7fbdeb;

  /// No description provided for @managePricesForEachPackageAnd604723.
  ///
  /// In ar, this message translates to:
  /// **'إدارة أسعار كل باقة حسب مدة العضوية'**
  String get managePricesForEachPackageAnd604723;

  /// No description provided for @membershipTypesd10739.
  ///
  /// In ar, this message translates to:
  /// **'إدارة أنواع العضويات'**
  String get membershipTypesd10739;

  /// No description provided for @members456389.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الأعضاء'**
  String get members456389;

  /// No description provided for @packagesPricing3efddd.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الباقات والأسعار'**
  String get packagesPricing3efddd;

  /// No description provided for @manageBranchesSectionsc5c9c5.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الفروع والأقسام'**
  String get manageBranchesSectionsc5c9c5;

  /// No description provided for @manageBranchesStaffAccessAndMember0ab21a.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الفروع وصلاحيات الموظفين وتصنيفات الأعضاء. التغييرات محفوظة محليًا.'**
  String get manageBranchesStaffAccessAndMember0ab21a;

  /// No description provided for @manageGymPackagesAndTheirStatusf2a366.
  ///
  /// In ar, this message translates to:
  /// **'إدارة باقات النادي وحالتها'**
  String get manageGymPackagesAndTheirStatusf2a366;

  /// No description provided for @manageMemberCheckInsAndCheckouts5fe659.
  ///
  /// In ar, this message translates to:
  /// **'إدارة حضور وانصراف الأعضاء بسرعة ودقة'**
  String get manageMemberCheckInsAndCheckouts5fe659;

  /// No description provided for @packagesLinkedToASavedMembership741adf.
  ///
  /// In ar, this message translates to:
  /// **'إذا ارتبطت الباقة باشتراك محفوظ فستؤرشف تلقائيًا لحماية السجل التاريخي.'**
  String get packagesLinkedToASavedMembership741adf;

  /// No description provided for @ifThisPriceIsUsedBya1c1bb.
  ///
  /// In ar, this message translates to:
  /// **'إذا كان السعر مستخدمًا في اشتراك محفوظ فسيُؤرشف السعر القديم ويُنشأ إصدار جديد.'**
  String get ifThisPriceIsUsedBya1c1bb;

  /// No description provided for @inAppNotificationsec0eb1.
  ///
  /// In ar, this message translates to:
  /// **'إشعارات التطبيق'**
  String get inAppNotificationsec0eb1;

  /// No description provided for @add5e3a3f.
  ///
  /// In ar, this message translates to:
  /// **'إضافة'**
  String get add5e3a3f;

  /// No description provided for @addPackage349747.
  ///
  /// In ar, this message translates to:
  /// **'إضافة باقة'**
  String get addPackage349747;

  /// No description provided for @addCharge2c32c0.
  ///
  /// In ar, this message translates to:
  /// **'إضافة رسوم'**
  String get addCharge2c32c0;

  /// No description provided for @addPrice9cc229.
  ///
  /// In ar, this message translates to:
  /// **'إضافة سعر'**
  String get addPrice9cc229;

  /// No description provided for @addAPriceForThisPackagec0d525.
  ///
  /// In ar, this message translates to:
  /// **'إضافة سعر لهذه الباقة والمدة'**
  String get addAPriceForThisPackagec0d525;

  /// No description provided for @addMember37be3b.
  ///
  /// In ar, this message translates to:
  /// **'إضافة عضو'**
  String get addMember37be3b;

  /// No description provided for @addBranchef80f4.
  ///
  /// In ar, this message translates to:
  /// **'إضافة فرع'**
  String get addBranchef80f4;

  /// No description provided for @addMembershipType93292c.
  ///
  /// In ar, this message translates to:
  /// **'إضافة نوع عضوية'**
  String get addMembershipType93292c;

  /// No description provided for @showPassword6e7844.
  ///
  /// In ar, this message translates to:
  /// **'إظهار كلمة المرور'**
  String get showPassword6e7844;

  /// No description provided for @retry2e47b5.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get retry2e47b5;

  /// No description provided for @setUpOwnerAccounta3e8a1.
  ///
  /// In ar, this message translates to:
  /// **'إعداد حساب المالك'**
  String get setUpOwnerAccounta3e8a1;

  /// No description provided for @settings516bd3.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات {arg0}'**
  String settings516bd3(String arg0);

  /// No description provided for @displayPreferences0d7594.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات العرض'**
  String get displayPreferences0d7594;

  /// No description provided for @waiver1ebdf6.
  ///
  /// In ar, this message translates to:
  /// **'إعفاء'**
  String get waiver1ebdf6;

  /// No description provided for @waiverSettlement3df7b5.
  ///
  /// In ar, this message translates to:
  /// **'إعفاء / تسوية'**
  String get waiverSettlement3df7b5;

  /// No description provided for @separateWaiversOrChargesWithA98dd39.
  ///
  /// In ar, this message translates to:
  /// **'إعفاء أو رسوم منفصلة، مع سبب محفوظ في السجل.'**
  String get separateWaiversOrChargesWithA98dd39;

  /// No description provided for @waiveOutstandingBalance0e46d9.
  ///
  /// In ar, this message translates to:
  /// **'إعفاء من مديونية'**
  String get waiveOutstandingBalance0e46d9;

  /// No description provided for @close5bf826.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get close5bf826;

  /// No description provided for @dismissNotification6f0f58.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق الإشعار'**
  String get dismissNotification6f0f58;

  /// No description provided for @closePreview03f658.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق المعاينة'**
  String get closePreview03f658;

  /// No description provided for @automaticCheckouts8a9191.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق تلقائي'**
  String get automaticCheckouts8a9191;

  /// No description provided for @cancele776b0.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get cancele776b0;

  /// No description provided for @cancelMembershipcad2ca.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الاشتراك'**
  String get cancelMembershipcad2ca;

  /// No description provided for @cancelCurrentMembershipc7efa7.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الاشتراك الحالي'**
  String get cancelCurrentMembershipc7efa7;

  /// No description provided for @cancelFreezeAndRestoreAllowance88994d.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء التجميد وإعادة الفرصة'**
  String get cancelFreezeAndRestoreAllowance88994d;

  /// No description provided for @unpinSidebar2ea509.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء تثبيت الشريط'**
  String get unpinSidebar2ea509;

  /// No description provided for @accessibilityMotione3bcee.
  ///
  /// In ar, this message translates to:
  /// **'إمكانية الوصول والحركة'**
  String get accessibilityMotione3bcee;

  /// No description provided for @createOwnerAccountaa0f77.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء حساب المالك'**
  String get createOwnerAccountaa0f77;

  /// No description provided for @paymentReceipt81f5c7.
  ///
  /// In ar, this message translates to:
  /// **'إيصال الدفع'**
  String get paymentReceipt81f5c7;

  /// No description provided for @collectionReceiptb14e11.
  ///
  /// In ar, this message translates to:
  /// **'إيصال تحصيل'**
  String get collectionReceiptb14e11;

  /// No description provided for @deactivatePackagef5477d.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف الباقة'**
  String get deactivatePackagef5477d;

  /// No description provided for @reduceNonEssentialLogicFitInterface2ab804.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف الحركات غير الضرورية في واجهة Logic Fit.'**
  String get reduceNonEssentialLogicFitInterface2ab804;

  /// No description provided for @deactivatePrice620446.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف السعر'**
  String get deactivatePrice620446;

  /// No description provided for @deactivateBranch3a15ad.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف الفرع'**
  String get deactivateBranch3a15ad;

  /// No description provided for @deactivateMembershipType0f84f1.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف نوع العضوية'**
  String get deactivateMembershipType0f84f1;

  /// No description provided for @searchByNamePhoneMemberCodeaf05c7.
  ///
  /// In ar, this message translates to:
  /// **'ابحث بالاسم أو الهاتف أو رقم العضوية أو QR'**
  String get searchByNamePhoneMemberCodeaf05c7;

  /// No description provided for @searchForAMemberAndSelectbc6945.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن عضو ثم اختر نتيجته لعرض الاشتراك وإجراء الحضور أو الانصراف.'**
  String get searchForAMemberAndSelectbc6945;

  /// No description provided for @leaveAtZeroToSkipRecording68e8fb.
  ///
  /// In ar, this message translates to:
  /// **'اتركها صفرًا لعدم تسجيل دفعة'**
  String get leaveAtZeroToSkipRecording68e8fb;

  /// No description provided for @selectMembership350dc7.
  ///
  /// In ar, this message translates to:
  /// **'اختر الاشتراك'**
  String get selectMembership350dc7;

  /// No description provided for @selectAPackageDurationAndStart583883.
  ///
  /// In ar, this message translates to:
  /// **'اختر الباقة والمدة وتاريخ بداية الاستحقاق'**
  String get selectAPackageDurationAndStart583883;

  /// No description provided for @selectAPackageAndDurationEarly188691.
  ///
  /// In ar, this message translates to:
  /// **'اختر الباقة والمدة؛ يبدأ التجديد المبكر بعد آخر يوم محجوز.'**
  String get selectAPackageAndDurationEarly188691;

  /// No description provided for @chooseFormatsThatFitYourDaily528c7c.
  ///
  /// In ar, this message translates to:
  /// **'اختر التنسيق الذي يناسب طريقة عملك.'**
  String get chooseFormatsThatFitYourDaily528c7c;

  /// No description provided for @chooseABranch38cd78.
  ///
  /// In ar, this message translates to:
  /// **'اختر الفرع للدخول'**
  String get chooseABranch38cd78;

  /// No description provided for @chooseLanguageDateAndTimeFormats829e83.
  ///
  /// In ar, this message translates to:
  /// **'اختر اللغة وتنسيق التاريخ والوقت وكثافة الجدول.'**
  String get chooseLanguageDateAndTimeFormats829e83;

  /// No description provided for @selectAnActivePackage0e994d.
  ///
  /// In ar, this message translates to:
  /// **'اختر باقة نشطة'**
  String get selectAnActivePackage0e994d;

  /// No description provided for @selectAnActivePackageAndMembershipdd9568.
  ///
  /// In ar, this message translates to:
  /// **'اختر باقة ونوع عضوية نشطين.'**
  String get selectAnActivePackageAndMembershipdd9568;

  /// No description provided for @chooseAValidJpgPngOr88880c.
  ///
  /// In ar, this message translates to:
  /// **'اختر صورة جيد الصيغة من تنسيق جيد تدعمه الشاشة.'**
  String get chooseAValidJpgPngOr88880c;

  /// No description provided for @selectPaymentMethodc073b7.
  ///
  /// In ar, this message translates to:
  /// **'اختر طريقة الدفع'**
  String get selectPaymentMethodc073b7;

  /// No description provided for @chooseAPaletteAndTheDefault7cdaf9.
  ///
  /// In ar, this message translates to:
  /// **'اختر مجموعة ألوان جاهزة والمظهر الافتراضي.'**
  String get chooseAPaletteAndTheDefault7cdaf9;

  /// No description provided for @selectAnActiveDuration9104f7.
  ///
  /// In ar, this message translates to:
  /// **'اختر مدة نشطة'**
  String get selectAnActiveDuration9104f7;

  /// No description provided for @selectMembershipType4f1abd.
  ///
  /// In ar, this message translates to:
  /// **'اختر نوع العضوية'**
  String get selectMembershipType4f1abd;

  /// No description provided for @choosee08ca2.
  ///
  /// In ar, this message translates to:
  /// **'اختيار'**
  String get choosee08ca2;

  /// No description provided for @chooseColor9d7bba.
  ///
  /// In ar, this message translates to:
  /// **'اختيار اللون'**
  String get chooseColor9d7bba;

  /// No description provided for @selectStartDate1b77a4.
  ///
  /// In ar, this message translates to:
  /// **'اختيار تاريخ البداية'**
  String get selectStartDate1b77a4;

  /// No description provided for @selectEndDatec236a5.
  ///
  /// In ar, this message translates to:
  /// **'اختيار تاريخ النهاية'**
  String get selectEndDatec236a5;

  /// No description provided for @uploadImage8ebd6c.
  ///
  /// In ar, this message translates to:
  /// **'ارفع صورة'**
  String get uploadImage8ebd6c;

  /// No description provided for @resumeMembershipf7d1fb.
  ///
  /// In ar, this message translates to:
  /// **'استئناف العضوية'**
  String get resumeMembershipf7d1fb;

  /// No description provided for @resumeThisMembershipdf34ce.
  ///
  /// In ar, this message translates to:
  /// **'استئناف العضوية؟'**
  String get resumeThisMembershipdf34ce;

  /// No description provided for @override153b92.
  ///
  /// In ar, this message translates to:
  /// **'استثناء'**
  String get override153b92;

  /// No description provided for @overridesba959b.
  ///
  /// In ar, this message translates to:
  /// **'استثناءات'**
  String get overridesba959b;

  /// No description provided for @attendanceOverrides2ef572.
  ///
  /// In ar, this message translates to:
  /// **'استثناءات الحضور'**
  String get attendanceOverrides2ef572;

  /// No description provided for @useAvailableCamerad5fcf0.
  ///
  /// In ar, this message translates to:
  /// **'استخدام الكاميرا المتاحة'**
  String get useAvailableCamerad5fcf0;

  /// No description provided for @startWithALetterFollowedBye685ad.
  ///
  /// In ar, this message translates to:
  /// **'استخدم حرفًا أولًا ثم حروفًا أو أرقامًا'**
  String get startWithALetterFollowedBye685ad;

  /// No description provided for @useACodeSuchAsGym0efcc6.
  ///
  /// In ar, this message translates to:
  /// **'استخدم كودًا مثل gym_only'**
  String get useACodeSuchAsGym0efcc6;

  /// No description provided for @useHourTimefcf102.
  ///
  /// In ar, this message translates to:
  /// **'استخدم نظام 24 ساعة'**
  String get useHourTimefcf102;

  /// No description provided for @refundLinkedToAReversedPaymentbf7c65.
  ///
  /// In ar, this message translates to:
  /// **'استرداد مرتبط بدفعة معكوسة'**
  String get refundLinkedToAReversedPaymentbf7c65;

  /// No description provided for @refund6f729e.
  ///
  /// In ar, this message translates to:
  /// **'استرداد — {arg0}'**
  String refund6f729e(String arg0);

  /// No description provided for @restoreMembershipb30138.
  ///
  /// In ar, this message translates to:
  /// **'استعادة الاشتراك'**
  String get restoreMembershipb30138;

  /// No description provided for @restoreCancelledMembershipd51b6a.
  ///
  /// In ar, this message translates to:
  /// **'استعادة الاشتراك الملغي'**
  String get restoreCancelledMembershipd51b6a;

  /// No description provided for @restoreThisMembership53b17e.
  ///
  /// In ar, this message translates to:
  /// **'استعادة الاشتراك؟'**
  String get restoreThisMembership53b17e;

  /// No description provided for @restoreDefaultsbdf450.
  ///
  /// In ar, this message translates to:
  /// **'استعادة الافتراضيات'**
  String get restoreDefaultsbdf450;

  /// No description provided for @useDefaultImagef0d4fa.
  ///
  /// In ar, this message translates to:
  /// **'استعادة الصورة الافتراضية'**
  String get useDefaultImagef0d4fa;

  /// No description provided for @restoreMember49af83.
  ///
  /// In ar, this message translates to:
  /// **'استعادة العضو'**
  String get restoreMember49af83;

  /// No description provided for @restoreThisMember5ed6fc.
  ///
  /// In ar, this message translates to:
  /// **'استعادة العضو؟'**
  String get restoreThisMember5ed6fc;

  /// No description provided for @restoreBranch522230.
  ///
  /// In ar, this message translates to:
  /// **'استعادة الفرع'**
  String get restoreBranch522230;

  /// No description provided for @restoreTheMemberBeforeRenewing36d1b1.
  ///
  /// In ar, this message translates to:
  /// **'استعد العضو قبل تجديد العضوية'**
  String get restoreTheMemberBeforeRenewing36d1b1;

  /// No description provided for @restoreTheMemberBeforeFreezing62fe35.
  ///
  /// In ar, this message translates to:
  /// **'استعد العضو قبل تجميد العضوية'**
  String get restoreTheMemberBeforeFreezing62fe35;

  /// No description provided for @restoreTheMemberBeforeEditingTheir1bf9fe.
  ///
  /// In ar, this message translates to:
  /// **'استعد العضو قبل تعديل عضويته'**
  String get restoreTheMemberBeforeEditingTheir1bf9fe;

  /// No description provided for @restoreTheMemberAndMembershipBeforecdecdb.
  ///
  /// In ar, this message translates to:
  /// **'استعد العضو والاشتراك قبل التصحيح.'**
  String get restoreTheMemberAndMembershipBeforecdecdb;

  /// No description provided for @allThreeLifetimeFreezesHaveBeen1cc14e.
  ///
  /// In ar, this message translates to:
  /// **'استُنفدت فرص التجميد الثلاث'**
  String get allThreeLifetimeFreezesHaveBeen1cc14e;

  /// No description provided for @memberNamecd9e58.
  ///
  /// In ar, this message translates to:
  /// **'اسم العضو'**
  String get memberNamecd9e58;

  /// No description provided for @memberNameIsRequirede59194.
  ///
  /// In ar, this message translates to:
  /// **'اسم العضو مطلوب'**
  String get memberNameIsRequirede59194;

  /// No description provided for @branchNameb73ce0.
  ///
  /// In ar, this message translates to:
  /// **'اسم الفرع'**
  String get branchNameb73ce0;

  /// No description provided for @branchNameIsRequired9332ac.
  ///
  /// In ar, this message translates to:
  /// **'اسم الفرع مطلوب'**
  String get branchNameIsRequired9332ac;

  /// No description provided for @username794f68.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم'**
  String get username794f68;

  /// No description provided for @incorrectUsernameOrPasswordb7b814.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم أو كلمة المرور غير صحيحة.'**
  String get incorrectUsernameOrPasswordb7b814;

  /// No description provided for @clubNamef628b2.
  ///
  /// In ar, this message translates to:
  /// **'اسم النادي'**
  String get clubNamef628b2;

  /// No description provided for @cancelledMembership3443f8.
  ///
  /// In ar, this message translates to:
  /// **'اشتراك ملغي'**
  String get cancelledMembership3443f8;

  /// No description provided for @newSubscriptions470a2c.
  ///
  /// In ar, this message translates to:
  /// **'اشتراكات جديدة'**
  String get newSubscriptions470a2c;

  /// No description provided for @setTheDefaultPageSizeAnd9659d9.
  ///
  /// In ar, this message translates to:
  /// **'اضبط عدد الصفوف وكثافة عرض البيانات.'**
  String get setTheDefaultPageSizeAnd9659d9;

  /// No description provided for @clickTheCardToOpenThe4acff8.
  ///
  /// In ar, this message translates to:
  /// **'اضغط على البطاقة لفتح الكاميرا'**
  String get clickTheCardToOpenThe4acff8;

  /// No description provided for @clickToCorrectTheDate26ea32.
  ///
  /// In ar, this message translates to:
  /// **'اضغط لتصحيح التاريخ'**
  String get clickToCorrectTheDate26ea32;

  /// No description provided for @authorizeAttendanceOverridea1f07a.
  ///
  /// In ar, this message translates to:
  /// **'اعتماد استثناء الحضور'**
  String get authorizeAttendanceOverridea1f07a;

  /// No description provided for @confirmAndRecord4a76f6.
  ///
  /// In ar, this message translates to:
  /// **'اعتماد وتسجيل'**
  String get confirmAndRecord4a76f6;

  /// No description provided for @enterAMemberNamePhoneNumber4bb297.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اسم العضو أو هاتفه أو كوده أولاً.'**
  String get enterAMemberNamePhoneNumber4bb297;

  /// No description provided for @enterAReasonc40f5d.
  ///
  /// In ar, this message translates to:
  /// **'اكتب سبب العملية'**
  String get enterAReasonc40f5d;

  /// No description provided for @newest362995.
  ///
  /// In ar, this message translates to:
  /// **'الأحدث'**
  String get newest362995;

  /// No description provided for @outstandingBalances69bc28.
  ///
  /// In ar, this message translates to:
  /// **'الأرصدة المستحقة'**
  String get outstandingBalances69bc28;

  /// No description provided for @lastDays551b43.
  ///
  /// In ar, this message translates to:
  /// **'الأسبوع'**
  String get lastDays551b43;

  /// No description provided for @pricesd3d452.
  ///
  /// In ar, this message translates to:
  /// **'الأسعار'**
  String get pricesd3d452;

  /// No description provided for @missingPrices2c75c4.
  ///
  /// In ar, this message translates to:
  /// **'الأسعار الناقصة'**
  String get missingPrices2c75c4;

  /// No description provided for @pricesComeFromTheCurrentCatalog20dfbb.
  ///
  /// In ar, this message translates to:
  /// **'الأسعار من جدول الباقات الحالي، وتُحفظ نسخة ثابتة في الاشتراك'**
  String get pricesComeFromTheCurrentCatalog20dfbb;

  /// No description provided for @members8beec9.
  ///
  /// In ar, this message translates to:
  /// **'الأعضاء'**
  String get members8beec9;

  /// No description provided for @membersRegisteredAtTheGym6339ea.
  ///
  /// In ar, this message translates to:
  /// **'الأعضاء المسجلون بالنادي'**
  String get membersRegisteredAtTheGym6339ea;

  /// No description provided for @membersCurrentlyInside2e82e0.
  ///
  /// In ar, this message translates to:
  /// **'الأعضاء الموجودون داخل النادي الآن'**
  String get membersCurrentlyInside2e82e0;

  /// No description provided for @thisActionIsUnavailableForThed9d93a.
  ///
  /// In ar, this message translates to:
  /// **'الإجراء غير متاح لحالة العضو أو الصلاحية الحالية'**
  String get thisActionIsUnavailableForThed9d93a;

  /// No description provided for @actions732b0b.
  ///
  /// In ar, this message translates to:
  /// **'الإجراءات'**
  String get actions732b0b;

  /// No description provided for @totalAmountDue1eae39.
  ///
  /// In ar, this message translates to:
  /// **'الإجمالي المستحق'**
  String get totalAmountDue1eae39;

  /// No description provided for @total713714.
  ///
  /// In ar, this message translates to:
  /// **'الإجمالي: 3'**
  String get total713714;

  /// No description provided for @currentOccupancy7b8cea.
  ///
  /// In ar, this message translates to:
  /// **'الإشغال الحالي'**
  String get currentOccupancy7b8cea;

  /// No description provided for @versionDeviceLocalSettingsb638c1.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار 1.0.14 - إعدادات هذا الجهاز'**
  String get versionDeviceLocalSettingsb638c1;

  /// No description provided for @lightnessb4b4d3.
  ///
  /// In ar, this message translates to:
  /// **'الإضاءة'**
  String get lightnessb4b4d3;

  /// No description provided for @settings90b6c8.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get settings90b6c8;

  /// No description provided for @cloudAccessIsNotConfiguredData57b0d8.
  ///
  /// In ar, this message translates to:
  /// **'الاتصال السحابي غير مهيأ؛ البيانات محفوظة محليًا.'**
  String get cloudAccessIsNotConfiguredData57b0d8;

  /// No description provided for @override458386.
  ///
  /// In ar, this message translates to:
  /// **'الاستثناء'**
  String get override458386;

  /// No description provided for @override379b79.
  ///
  /// In ar, this message translates to:
  /// **'الاستثناء: {arg0}'**
  String override379b79(String arg0);

  /// No description provided for @overrides0b81f9.
  ///
  /// In ar, this message translates to:
  /// **'الاستثناءات'**
  String get overrides0b81f9;

  /// No description provided for @refund83e3bd.
  ///
  /// In ar, this message translates to:
  /// **'الاسترداد'**
  String get refund83e3bd;

  /// No description provided for @name0a9249.
  ///
  /// In ar, this message translates to:
  /// **'الاسم'**
  String get name0a9249;

  /// No description provided for @namePhoneOrMemberCode89031f.
  ///
  /// In ar, this message translates to:
  /// **'الاسم أو الهاتف أو كود العضو'**
  String get namePhoneOrMemberCode89031f;

  /// No description provided for @displayName3caee8.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الظاهر'**
  String get displayName3caee8;

  /// No description provided for @fullName27694d.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الكامل *'**
  String get fullName27694d;

  /// No description provided for @fullNameIsRequiredc58ec1.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الكامل مطلوب'**
  String get fullNameIsRequiredc58ec1;

  /// No description provided for @arabicNameeabe3c.
  ///
  /// In ar, this message translates to:
  /// **'الاسم بالعربية *'**
  String get arabicNameeabe3c;

  /// No description provided for @nameIsRequired0925fc.
  ///
  /// In ar, this message translates to:
  /// **'الاسم مطلوب'**
  String get nameIsRequired0925fc;

  /// No description provided for @nameContactNumberAndRegistrationDetails261436.
  ///
  /// In ar, this message translates to:
  /// **'الاسم ورقم التواصل وبيانات التسجيل'**
  String get nameContactNumberAndRegistrationDetails261436;

  /// No description provided for @nameContactNumberAndRegistrationInformation40521e.
  ///
  /// In ar, this message translates to:
  /// **'الاسم ورقم التواصل ومعلومات التسجيل'**
  String get nameContactNumberAndRegistrationInformation40521e;

  /// No description provided for @membership289feb.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراك'**
  String get membership289feb;

  /// No description provided for @membership227e28.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراك *'**
  String get membership227e28;

  /// No description provided for @operationalMembership2400bb.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراك التشغيلي'**
  String get operationalMembership2400bb;

  /// No description provided for @currentMembershipf9a69e.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراك الحالي'**
  String get currentMembershipf9a69e;

  /// No description provided for @memberships004eb9.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراكات'**
  String get memberships004eb9;

  /// No description provided for @newSubscriptionsAndRenewals84ec05.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراكات الجديدة والتجديدات'**
  String get newSubscriptionsAndRenewals84ec05;

  /// No description provided for @currentFutureAndHistoricalMemberships307606.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراكات الحالية والتجديدات والسجل السابق'**
  String get currentFutureAndHistoricalMemberships307606;

  /// No description provided for @activeMembershipsae156e.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراكات السارية'**
  String get activeMembershipsae156e;

  /// No description provided for @activeMemberships66c56f.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراكات النشطة'**
  String get activeMemberships66c56f;

  /// No description provided for @subscriptionsRenewals12fb40.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراكات والتجديدات'**
  String get subscriptionsRenewals12fb40;

  /// No description provided for @expiry653f67.
  ///
  /// In ar, this message translates to:
  /// **'الانتهاء'**
  String get expiry653f67;

  /// No description provided for @inclusiveEndDateCalculatedFromDurationd5bbbb.
  ///
  /// In ar, this message translates to:
  /// **'الانتهاء الشامل — محسوب من المدة'**
  String get inclusiveEndDateCalculatedFromDurationd5bbbb;

  /// No description provided for @expiringWithin26e992.
  ///
  /// In ar, this message translates to:
  /// **'الانتهاء خلال'**
  String get expiringWithin26e992;

  /// No description provided for @expires9f506c.
  ///
  /// In ar, this message translates to:
  /// **'الانتهاء: {arg0}'**
  String expires9f506c(String arg0);

  /// No description provided for @packagesbb94fc.
  ///
  /// In ar, this message translates to:
  /// **'الباقات'**
  String get packagesbb94fc;

  /// No description provided for @packagebcbc89.
  ///
  /// In ar, this message translates to:
  /// **'الباقة'**
  String get packagebcbc89;

  /// No description provided for @package1052fa.
  ///
  /// In ar, this message translates to:
  /// **'الباقة *'**
  String get package1052fa;

  /// No description provided for @packageDurationaebbaa.
  ///
  /// In ar, this message translates to:
  /// **'الباقة / المدة'**
  String get packageDurationaebbaa;

  /// No description provided for @currentRecordedPackageeb6792.
  ///
  /// In ar, this message translates to:
  /// **'الباقة الحالية / المسجلة'**
  String get currentRecordedPackageeb6792;

  /// No description provided for @packageDuration3a47b7.
  ///
  /// In ar, this message translates to:
  /// **'الباقة والمدة'**
  String get packageDuration3a47b7;

  /// No description provided for @packageec0546.
  ///
  /// In ar, this message translates to:
  /// **'الباقة: {arg0}'**
  String packageec0546(String arg0);

  /// No description provided for @findAMembera2ceab.
  ///
  /// In ar, this message translates to:
  /// **'البحث عن عضو'**
  String get findAMembera2ceab;

  /// No description provided for @searchce7961.
  ///
  /// In ar, this message translates to:
  /// **'البحث: {arg0}'**
  String searchce7961(String arg0);

  /// No description provided for @start76f96e.
  ///
  /// In ar, this message translates to:
  /// **'البداية'**
  String get start76f96e;

  /// No description provided for @startsb1159f.
  ///
  /// In ar, this message translates to:
  /// **'البداية: {arg0}'**
  String startsb1159f(String arg0);

  /// No description provided for @email0915ef.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني'**
  String get email0915ef;

  /// No description provided for @cloudEnvironmentb28ad6.
  ///
  /// In ar, this message translates to:
  /// **'البيئة السحابية'**
  String get cloudEnvironmentb28ad6;

  /// No description provided for @profilec47369.
  ///
  /// In ar, this message translates to:
  /// **'البيانات الأساسية'**
  String get profilec47369;

  /// No description provided for @confirmations517da1.
  ///
  /// In ar, this message translates to:
  /// **'التأكيدات'**
  String get confirmations517da1;

  /// No description provided for @dated94d70.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ'**
  String get dated94d70;

  /// No description provided for @dateTimea7bc8a.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ والوقت'**
  String get dateTimea7bc8a;

  /// No description provided for @next2fa619.
  ///
  /// In ar, this message translates to:
  /// **'التالي'**
  String get next2fa619;

  /// No description provided for @textContrastAutomaticallyUsesBlackOr3bccd0.
  ///
  /// In ar, this message translates to:
  /// **'التباين النصي يختار تلقائيًا بين الأسود والأبيض.'**
  String get textContrastAutomaticallyUsesBlackOr3bccd0;

  /// No description provided for @freezec54209.
  ///
  /// In ar, this message translates to:
  /// **'التجميد'**
  String get freezec54209;

  /// No description provided for @collections03c2fc.
  ///
  /// In ar, this message translates to:
  /// **'التحصيل'**
  String get collections03c2fc;

  /// No description provided for @cashCollections89a358.
  ///
  /// In ar, this message translates to:
  /// **'التحصيل النقدي'**
  String get cashCollections89a358;

  /// No description provided for @dailyCollections2ecad8.
  ///
  /// In ar, this message translates to:
  /// **'التحصيل اليومي'**
  String get dailyCollections2ecad8;

  /// No description provided for @todayFinanceAttendance7cedaa.
  ///
  /// In ar, this message translates to:
  /// **'التحصيل والحضور اليوم'**
  String get todayFinanceAttendance7cedaa;

  /// No description provided for @bankTransfers5dff5b.
  ///
  /// In ar, this message translates to:
  /// **'التحويلات البنكية'**
  String get bankTransfers5dff5b;

  /// No description provided for @registration26dded.
  ///
  /// In ar, this message translates to:
  /// **'التسجيل'**
  String get registration26dded;

  /// No description provided for @adjustments639b8c.
  ///
  /// In ar, this message translates to:
  /// **'التسويات'**
  String get adjustments639b8c;

  /// No description provided for @netAdjustmentsf611b8.
  ///
  /// In ar, this message translates to:
  /// **'التسويات الصافية'**
  String get netAdjustmentsf611b8;

  /// No description provided for @saturationecb252.
  ///
  /// In ar, this message translates to:
  /// **'التشبع'**
  String get saturationecb252;

  /// No description provided for @sectionsAreOptionalAndDoNot6be97d.
  ///
  /// In ar, this message translates to:
  /// **'التصنيف اختياري ولا يؤثر على الاشتراك أو الحضور.'**
  String get sectionsAreOptionalAndDoNot6be97d;

  /// No description provided for @financialDetails95599d.
  ///
  /// In ar, this message translates to:
  /// **'التفاصيل المالية'**
  String get financialDetails95599d;

  /// No description provided for @generalPreferencese36b37.
  ///
  /// In ar, this message translates to:
  /// **'التفضيلات العامة'**
  String get generalPreferencese36b37;

  /// No description provided for @localPreferencesDoNotAlterMembership52e80e.
  ///
  /// In ar, this message translates to:
  /// **'التفضيلات المحلية لا تغير قواعد الاشتراك أو الحسابات.'**
  String get localPreferencesDoNotAlterMembership52e80e;

  /// No description provided for @reportsAnalytics610438.
  ///
  /// In ar, this message translates to:
  /// **'التقارير والتحليلات'**
  String get reportsAnalytics610438;

  /// No description provided for @reportsFinanceb47f7d.
  ///
  /// In ar, this message translates to:
  /// **'التقارير والماليات'**
  String get reportsFinanceb47f7d;

  /// No description provided for @thisReportExceedsRecordsSelectA512ce2.
  ///
  /// In ar, this message translates to:
  /// **'التقرير يتجاوز 20000 سجل. حدد فترة أصغر للطباعة.'**
  String get thisReportExceedsRecordsSelectA512ce2;

  /// No description provided for @navigateScreens5b2305.
  ///
  /// In ar, this message translates to:
  /// **'التنقل بين الشاشات'**
  String get navigateScreens5b2305;

  /// No description provided for @tablesListsbf61f6.
  ///
  /// In ar, this message translates to:
  /// **'الجداول والقوائم'**
  String get tablesListsbf61f6;

  /// No description provided for @statusd63704.
  ///
  /// In ar, this message translates to:
  /// **'الحالة'**
  String get statusd63704;

  /// No description provided for @operationalStatus3a403b.
  ///
  /// In ar, this message translates to:
  /// **'الحالة التشغيلية'**
  String get operationalStatus3a403b;

  /// No description provided for @currentStatusAndLatestMembershipBalancea2dbc6.
  ///
  /// In ar, this message translates to:
  /// **'الحالة الحالية وحساب آخر اشتراك'**
  String get currentStatusAndLatestMembershipBalancea2dbc6;

  /// No description provided for @statusDaysRemaining856dfc.
  ///
  /// In ar, this message translates to:
  /// **'الحالة والأيام المتبقية'**
  String get statusDaysRemaining856dfc;

  /// No description provided for @currentMembers817e01.
  ///
  /// In ar, this message translates to:
  /// **'الحاليون'**
  String get currentMembers817e01;

  /// No description provided for @maximumAvailableEgp68861e.
  ///
  /// In ar, this message translates to:
  /// **'الحد الأقصى المتاح: {arg0} ج.م.'**
  String maximumAvailableEgp68861e(String arg0);

  /// No description provided for @thisAccountIsInactiveOrDoes0002c8.
  ///
  /// In ar, this message translates to:
  /// **'الحساب غير مفعل أو غير موجود.'**
  String get thisAccountIsInactiveOrDoes0002c8;

  /// No description provided for @attendancecf0121.
  ///
  /// In ar, this message translates to:
  /// **'الحضور'**
  String get attendancecf0121;

  /// No description provided for @dailyAttendance5e7022.
  ///
  /// In ar, this message translates to:
  /// **'الحضور اليومي'**
  String get dailyAttendance5e7022;

  /// No description provided for @attendanceCheckout9e99a9.
  ///
  /// In ar, this message translates to:
  /// **'الحضور والانصراف'**
  String get attendanceCheckout9e99a9;

  /// No description provided for @checkout642d83.
  ///
  /// In ar, this message translates to:
  /// **'الخروج'**
  String get checkout642d83;

  /// No description provided for @discount57092d.
  ///
  /// In ar, this message translates to:
  /// **'الخصم'**
  String get discount57092d;

  /// No description provided for @discount59356c.
  ///
  /// In ar, this message translates to:
  /// **'الخصم %'**
  String get discount59356c;

  /// No description provided for @discountd74dc3.
  ///
  /// In ar, this message translates to:
  /// **'الخصم (%)'**
  String get discountd74dc3;

  /// No description provided for @discountEgp766ee7.
  ///
  /// In ar, this message translates to:
  /// **'الخصم (جنيه)'**
  String get discountEgp766ee7;

  /// No description provided for @discountExceedsThePriceb9e575.
  ///
  /// In ar, this message translates to:
  /// **'الخصم أكبر من السعر'**
  String get discountExceedsThePriceb9e575;

  /// No description provided for @discountExceedsTheBasePriceb5a347.
  ///
  /// In ar, this message translates to:
  /// **'الخصم أكبر من السعر الأساسي'**
  String get discountExceedsTheBasePriceb5a347;

  /// No description provided for @discountEgp069bb9.
  ///
  /// In ar, this message translates to:
  /// **'الخصم ج.م.'**
  String get discountEgp069bb9;

  /// No description provided for @invalidDiscountOrDiscountExceedsTheef202e.
  ///
  /// In ar, this message translates to:
  /// **'الخصم غير صحيح أو يتجاوز السعر'**
  String get invalidDiscountOrDiscountExceedsTheef202e;

  /// No description provided for @discountExceedsTheBasePriceb0dd0c.
  ///
  /// In ar, this message translates to:
  /// **'الخصم يتجاوز السعر الأساسي.'**
  String get discountExceedsTheBasePriceb0dd0c;

  /// No description provided for @checkIn3337f2.
  ///
  /// In ar, this message translates to:
  /// **'الدخول'**
  String get checkIn3337f2;

  /// No description provided for @enterBranche20ea0.
  ///
  /// In ar, this message translates to:
  /// **'الدخول إلى الفرع'**
  String get enterBranche20ea0;

  /// No description provided for @paymentsRefundsAndAdjustmentsNewestFirstd0f99a.
  ///
  /// In ar, this message translates to:
  /// **'الدفعات والاستردادات والتسويات — الأحدث أولًا'**
  String get paymentsRefundsAndAdjustmentsNewestFirstd0f99a;

  /// No description provided for @paymentExceedsTheFinalPrice8f83e8.
  ///
  /// In ar, this message translates to:
  /// **'الدفعة أكبر من السعر النهائي'**
  String get paymentExceedsTheFinalPrice8f83e8;

  /// No description provided for @initialPaymentEgpc9e4f1.
  ///
  /// In ar, this message translates to:
  /// **'الدفعة الأولى (جنيه)'**
  String get initialPaymentEgpc9e4f1;

  /// No description provided for @paymentExceedsTheFinalAmounta644ed.
  ///
  /// In ar, this message translates to:
  /// **'الدفعة تتجاوز المبلغ النهائي'**
  String get paymentExceedsTheFinalAmounta644ed;

  /// No description provided for @paymentCannotBeNegative4c7c24.
  ///
  /// In ar, this message translates to:
  /// **'الدفعة لا تكون سالبة'**
  String get paymentCannotBeNegative4c7c24;

  /// No description provided for @homeb986d8.
  ///
  /// In ar, this message translates to:
  /// **'الرئيسية'**
  String get homeb986d8;

  /// No description provided for @remainingBalancec3ce01.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد المتبقي'**
  String get remainingBalancec3ce01;

  /// No description provided for @outstandingBalanceb63d2e.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد المستحق'**
  String get outstandingBalanceb63d2e;

  /// No description provided for @thisCodeIdentifiesTheMemberOnly3a8613.
  ///
  /// In ar, this message translates to:
  /// **'الرمز يحدد العضو فقط؛ افحص حالة الاشتراك قبل تسجيل الحضور.'**
  String get thisCodeIdentifiesTheMemberOnly3a8613;

  /// No description provided for @visitsafdacb.
  ///
  /// In ar, this message translates to:
  /// **'الزيارات'**
  String get visitsafdacb;

  /// No description provided for @currentlyOpenVisits61b76b.
  ///
  /// In ar, this message translates to:
  /// **'الزيارات المفتوحة حاليًا'**
  String get currentlyOpenVisits61b76b;

  /// No description provided for @visitsAndUniqueMembersInThec75f91.
  ///
  /// In ar, this message translates to:
  /// **'الزيارات والأعضاء الفريدون خلال الفترة'**
  String get visitsAndUniqueMembersInThec75f91;

  /// No description provided for @visits808e6d.
  ///
  /// In ar, this message translates to:
  /// **'الزيارات: {arg0}'**
  String visits808e6d(String arg0);

  /// No description provided for @visite3e096.
  ///
  /// In ar, this message translates to:
  /// **'الزيارة'**
  String get visite3e096;

  /// No description provided for @previousf533eb.
  ///
  /// In ar, this message translates to:
  /// **'السابق'**
  String get previousf533eb;

  /// No description provided for @reasona2e93d.
  ///
  /// In ar, this message translates to:
  /// **'السبب'**
  String get reasona2e93d;

  /// No description provided for @reasonRequired74c124.
  ///
  /// In ar, this message translates to:
  /// **'السبب (مطلوب)'**
  String get reasonRequired74c124;

  /// No description provided for @reasonAndDocumentationa78693.
  ///
  /// In ar, this message translates to:
  /// **'السبب والتوثيق *'**
  String get reasonAndDocumentationa78693;

  /// No description provided for @priceb6aa0c.
  ///
  /// In ar, this message translates to:
  /// **'السعر'**
  String get priceb6aa0c;

  /// No description provided for @basePrice3b1bd6.
  ///
  /// In ar, this message translates to:
  /// **'السعر الأساسي'**
  String get basePrice3b1bd6;

  /// No description provided for @savedBasePriced564cd.
  ///
  /// In ar, this message translates to:
  /// **'السعر الأساسي المحفوظ'**
  String get savedBasePriced564cd;

  /// No description provided for @originalPrice351ce2.
  ///
  /// In ar, this message translates to:
  /// **'السعر الأصلي'**
  String get originalPrice351ce2;

  /// No description provided for @savedOriginalPriceEgpdbbe54.
  ///
  /// In ar, this message translates to:
  /// **'السعر الأصلي المحفوظ — ج.م.'**
  String get savedOriginalPriceEgpdbbe54;

  /// No description provided for @theNewPriceIsBelowThe891ae5.
  ///
  /// In ar, this message translates to:
  /// **'السعر الجديد أقل من صافي المسدد؛ سجّل ردًا موثقًا أولًا.'**
  String get theNewPriceIsBelowThe891ae5;

  /// No description provided for @currentPrice6bed37.
  ///
  /// In ar, this message translates to:
  /// **'السعر الحالي'**
  String get currentPrice6bed37;

  /// No description provided for @savedPriceDiscountTotalc42122.
  ///
  /// In ar, this message translates to:
  /// **'السعر المحفوظ {arg0}، الخصم {arg1}، النهائي {arg2}'**
  String savedPriceDiscountTotalc42122(String arg0, String arg1, String arg2);

  /// No description provided for @pricesLinkedToSavedMembershipsAre139e6d.
  ///
  /// In ar, this message translates to:
  /// **'السعر المرتبط بعضوية محفوظة سيؤرشف تلقائيًا ولن تتغير قيمة الاشتراك السابقة.'**
  String get pricesLinkedToSavedMembershipsAre139e6d;

  /// No description provided for @finalPrice2a0b3e.
  ///
  /// In ar, this message translates to:
  /// **'السعر النهائي'**
  String get finalPrice2a0b3e;

  /// No description provided for @calculatedFinalPrice3c0900.
  ///
  /// In ar, this message translates to:
  /// **'السعر النهائي المحسوب'**
  String get calculatedFinalPrice3c0900;

  /// No description provided for @savedFinalPricefc696b.
  ///
  /// In ar, this message translates to:
  /// **'السعر النهائي المحفوظ'**
  String get savedFinalPricefc696b;

  /// No description provided for @priceInEgp61bba0.
  ///
  /// In ar, this message translates to:
  /// **'السعر بالجنيه المصري *'**
  String get priceInEgp61bba0;

  /// No description provided for @priceAfterDiscount5640e8.
  ///
  /// In ar, this message translates to:
  /// **'السعر بعد الخصم'**
  String get priceAfterDiscount5640e8;

  /// No description provided for @priceDiscountInitialPaymentAndRemaining059567.
  ///
  /// In ar, this message translates to:
  /// **'السعر والخصم والدفعة الأولى والرصيد المتبقي'**
  String get priceDiscountInitialPaymentAndRemaining059567;

  /// No description provided for @pricingPayment94d9d7.
  ///
  /// In ar, this message translates to:
  /// **'السعر والدفع'**
  String get pricingPayment94d9d7;

  /// No description provided for @nextPagedaebc8.
  ///
  /// In ar, this message translates to:
  /// **'الصفحة التالية'**
  String get nextPagedaebc8;

  /// No description provided for @previousPagef42b4e.
  ///
  /// In ar, this message translates to:
  /// **'الصفحة السابقة'**
  String get previousPagef42b4e;

  /// No description provided for @defaultRowsPerPage3a6147.
  ///
  /// In ar, this message translates to:
  /// **'الصفوف الافتراضية'**
  String get defaultRowsPerPage3a6147;

  /// No description provided for @method30bc75.
  ///
  /// In ar, this message translates to:
  /// **'الطريقة'**
  String get method30bc75;

  /// No description provided for @arabic997063.
  ///
  /// In ar, this message translates to:
  /// **'العربية'**
  String get arabic997063;

  /// No description provided for @arabicEnglish8be038.
  ///
  /// In ar, this message translates to:
  /// **'العربية / English'**
  String get arabicEnglish8be038;

  /// No description provided for @member02e6a3.
  ///
  /// In ar, this message translates to:
  /// **'العضو'**
  String get member02e6a3;

  /// No description provided for @memberCode2f73db.
  ///
  /// In ar, this message translates to:
  /// **'العضو / الكود'**
  String get memberCode2f73db;

  /// No description provided for @activeMemberships348fd9.
  ///
  /// In ar, this message translates to:
  /// **'العضويات السارية'**
  String get activeMemberships348fd9;

  /// No description provided for @membershipIsAManagerMustAuthorize588e4e.
  ///
  /// In ar, this message translates to:
  /// **'العضوية {arg0}؛ يلزم اعتماد مدير لتجاوز الحالة.'**
  String membershipIsAManagerMustAuthorize588e4e(String arg0);

  /// No description provided for @membershipIsAlreadyFrozen537658.
  ///
  /// In ar, this message translates to:
  /// **'العضوية مجمدة بالفعل'**
  String get membershipIsAlreadyFrozen537658;

  /// No description provided for @operationf8046d.
  ///
  /// In ar, this message translates to:
  /// **'العملية'**
  String get operationf8046d;

  /// No description provided for @addressbaffa4.
  ///
  /// In ar, this message translates to:
  /// **'العنوان'**
  String get addressbaffa4;

  /// No description provided for @addressOptionalddb9db.
  ///
  /// In ar, this message translates to:
  /// **'العنوان (اختياري)'**
  String get addressOptionalddb9db;

  /// No description provided for @backToSignIn9f1666.
  ///
  /// In ar, this message translates to:
  /// **'العودة للدخول'**
  String get backToSignIn9f1666;

  /// No description provided for @period42cd7d.
  ///
  /// In ar, this message translates to:
  /// **'الفترة'**
  String get period42cd7d;

  /// No description provided for @theNewPeriodExcludesRecordedVisits1eccf0.
  ///
  /// In ar, this message translates to:
  /// **'الفترة الجديدة لا تشمل زيارات مسجلة؛ لا يمكن تغييرها.'**
  String get theNewPeriodExcludesRecordedVisits1eccf0;

  /// No description provided for @theNewPeriodExcludesFreezeHistorybbabed.
  ///
  /// In ar, this message translates to:
  /// **'الفترة الجديدة لا تشمل سجل التجميد؛ لا يمكن تغييرها.'**
  String get theNewPeriodExcludesFreezeHistorybbabed;

  /// No description provided for @thisPeriodOverlapsAnExistingMembershipfa2eda.
  ///
  /// In ar, this message translates to:
  /// **'الفترة تتداخل مع اشتراك أو تجديد محفوظ.'**
  String get thisPeriodOverlapsAnExistingMembershipfa2eda;

  /// No description provided for @activeBranch196287.
  ///
  /// In ar, this message translates to:
  /// **'الفرع النشط'**
  String get activeBranch196287;

  /// No description provided for @thisBranchDoesNotExistOr9916c7.
  ///
  /// In ar, this message translates to:
  /// **'الفرع غير موجود أو مؤرشف.'**
  String get thisBranchDoesNotExistOr9916c7;

  /// No description provided for @branchesAvailableToYourAccountAnd31a37a.
  ///
  /// In ar, this message translates to:
  /// **'الفروع المتاحة لحسابك وتصنيفات الفرع النشط.'**
  String get branchesAvailableToYourAccountAnd31a37a;

  /// No description provided for @branchesSectionsbbfe90.
  ///
  /// In ar, this message translates to:
  /// **'الفروع والأقسام'**
  String get branchesSectionsbbfe90;

  /// No description provided for @filter835e19.
  ///
  /// In ar, this message translates to:
  /// **'الفلتر: {arg0}'**
  String filter835e19(String arg0);

  /// No description provided for @sectionOptional93a9e8.
  ///
  /// In ar, this message translates to:
  /// **'القسم (اختياري)'**
  String get sectionOptional93a9e8;

  /// No description provided for @value7a5d97.
  ///
  /// In ar, this message translates to:
  /// **'القيمة *'**
  String get value7a5d97;

  /// No description provided for @cameraIsActivePointItAtdc9d1b.
  ///
  /// In ar, this message translates to:
  /// **'الكاميرا نشطة؛ وجّهها إلى رمز العضو.'**
  String get cameraIsActivePointItAtdc9d1b;

  /// No description provided for @all11fdef.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get all11fdef;

  /// No description provided for @code9fcc5a.
  ///
  /// In ar, this message translates to:
  /// **'الكود'**
  String get code9fcc5a;

  /// No description provided for @codeDuration5a2d62.
  ///
  /// In ar, this message translates to:
  /// **'الكود / المدة'**
  String get codeDuration5a2d62;

  /// No description provided for @uniqueCodead0ff5.
  ///
  /// In ar, this message translates to:
  /// **'الكود الفريد *'**
  String get uniqueCodead0ff5;

  /// No description provided for @invalidCodef5b5cc.
  ///
  /// In ar, this message translates to:
  /// **'الكود غير صالح'**
  String get invalidCodef5b5cc;

  /// No description provided for @useEnglishLettersNumbersOrHyphens441a58.
  ///
  /// In ar, this message translates to:
  /// **'الكود: من 1 إلى 40 حرفًا إنجليزيًا أو رقمًا أو شرطة.'**
  String get useEnglishLettersNumbersOrHyphens441a58;

  /// No description provided for @applicationLanguaged76522.
  ///
  /// In ar, this message translates to:
  /// **'اللغة'**
  String get applicationLanguaged76522;

  /// No description provided for @languageDisplayd3a0e6.
  ///
  /// In ar, this message translates to:
  /// **'اللغة والعرض'**
  String get languageDisplayd3a0e6;

  /// No description provided for @primaryColorf5a58e.
  ///
  /// In ar, this message translates to:
  /// **'اللون الأساسي'**
  String get primaryColorf5a58e;

  /// No description provided for @secondaryColorfca9ef.
  ///
  /// In ar, this message translates to:
  /// **'اللون الثانوي'**
  String get secondaryColorfca9ef;

  /// No description provided for @archived5867aa.
  ///
  /// In ar, this message translates to:
  /// **'المؤرشف'**
  String get archived5867aa;

  /// No description provided for @archived86d9d8.
  ///
  /// In ar, this message translates to:
  /// **'المؤرشفة'**
  String get archived86d9d8;

  /// No description provided for @organization7fe370.
  ///
  /// In ar, this message translates to:
  /// **'المؤسسة'**
  String get organization7fe370;

  /// No description provided for @collectionsShowActualPaymentsReceivedExcluding45d76d.
  ///
  /// In ar, this message translates to:
  /// **'المبالغ المحصلة تعرض المدفوعات الفعلية بعد استبعاد المدفوعات الملغاة.'**
  String get collectionsShowActualPaymentsReceivedExcluding45d76d;

  /// No description provided for @refunds3a5afa.
  ///
  /// In ar, this message translates to:
  /// **'المبالغ المستردة'**
  String get refunds3a5afa;

  /// No description provided for @actualReceiptsAndRecordedVisitsToday030734.
  ///
  /// In ar, this message translates to:
  /// **'المبالغ المستلمة والحركة المسجلة اليوم'**
  String get actualReceiptsAndRecordedVisitsToday030734;

  /// No description provided for @amount070521.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ'**
  String get amount070521;

  /// No description provided for @amountCollected24b270.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ المحصل'**
  String get amountCollected24b270;

  /// No description provided for @amountPaidEgp7bf7bc.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ المدفوع (جنيه)'**
  String get amountPaidEgp7bf7bc;

  /// No description provided for @amountInEgpdde17b.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ بالجنيه *'**
  String get amountInEgpdde17b;

  /// No description provided for @amountExceedsTheAvailableLimitf776ff.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ يتجاوز الحد المتاح'**
  String get amountExceedsTheAvailableLimitf776ff;

  /// No description provided for @salesByPackagee06168.
  ///
  /// In ar, this message translates to:
  /// **'المبيعات حسب الباقة'**
  String get salesByPackagee06168;

  /// No description provided for @salesByMembershipType8f27f4.
  ///
  /// In ar, this message translates to:
  /// **'المبيعات حسب نوع الاشتراك'**
  String get salesByMembershipType8f27f4;

  /// No description provided for @operationalFollowUp9488ef.
  ///
  /// In ar, this message translates to:
  /// **'المتابعة التشغيلية'**
  String get operationalFollowUp9488ef;

  /// No description provided for @balance557f73.
  ///
  /// In ar, this message translates to:
  /// **'المتبقي'**
  String get balance557f73;

  /// No description provided for @balanceDueOnRecordedMemberships6a687a.
  ///
  /// In ar, this message translates to:
  /// **'المتبقي على الاشتراكات المسجلة'**
  String get balanceDueOnRecordedMemberships6a687a;

  /// No description provided for @freezesRemainingOfc33b54.
  ///
  /// In ar, this message translates to:
  /// **'المتبقي من فرص التجميد: {arg0} من 3'**
  String freezesRemainingOfc33b54(String arg0);

  /// No description provided for @balanceLatestMembership45ba42.
  ///
  /// In ar, this message translates to:
  /// **'المتبقي — آخر اشتراك'**
  String get balanceLatestMembership45ba42;

  /// No description provided for @balancef0914b.
  ///
  /// In ar, this message translates to:
  /// **'المتبقي: {arg0}'**
  String balancef0914b(String arg0);

  /// No description provided for @frozenb8f852.
  ///
  /// In ar, this message translates to:
  /// **'المجمدون'**
  String get frozenb8f852;

  /// No description provided for @archivedMembersace474.
  ///
  /// In ar, this message translates to:
  /// **'المحذوفون'**
  String get archivedMembersace474;

  /// No description provided for @durationfbd816.
  ///
  /// In ar, this message translates to:
  /// **'المدة'**
  String get durationfbd816;

  /// No description provided for @definedDuration86870a.
  ///
  /// In ar, this message translates to:
  /// **'المدة المعتمدة'**
  String get definedDuration86870a;

  /// No description provided for @durationCalculatedUsingMembershipTypeRules68dce0.
  ///
  /// In ar, this message translates to:
  /// **'المدة: {arg0} • محسوبة وفق تعريف نوع العضوية'**
  String durationCalculatedUsingMembershipTypeRules68dce0(String arg0);

  /// No description provided for @durations364c98.
  ///
  /// In ar, this message translates to:
  /// **'المدد'**
  String get durations364c98;

  /// No description provided for @paid5706b1.
  ///
  /// In ar, this message translates to:
  /// **'المدفوع: {arg0}'**
  String paid5706b1(String arg0);

  /// No description provided for @paymentsReceivedExcludingVoidedAmounts140673.
  ///
  /// In ar, this message translates to:
  /// **'المدفوعات الفعلية بعد استبعاد المبالغ الملغاة'**
  String get paymentsReceivedExcludingVoidedAmounts140673;

  /// No description provided for @paymentsAccount8328d1.
  ///
  /// In ar, this message translates to:
  /// **'المدفوعات والحساب'**
  String get paymentsAccount8328d1;

  /// No description provided for @refundsa391f3.
  ///
  /// In ar, this message translates to:
  /// **'المردودات'**
  String get refundsa391f3;

  /// No description provided for @cloudDataFlowsFromTheManagemente2e185.
  ///
  /// In ar, this message translates to:
  /// **'المزامنة سحابية أحادية الاتجاه من جهاز الإدارة. لا يمكن تعديل السجلات من بوابة المالك.'**
  String get cloudDataFlowsFromTheManagemente2e185;

  /// No description provided for @moreActions937dc2.
  ///
  /// In ar, this message translates to:
  /// **'المزيد من الإجراءات'**
  String get moreActions937dc2;

  /// No description provided for @morePages521ba5.
  ///
  /// In ar, this message translates to:
  /// **'المزيد من الصفحات'**
  String get morePages521ba5;

  /// No description provided for @amountDuecfbd76.
  ///
  /// In ar, this message translates to:
  /// **'المستحق'**
  String get amountDuecfbd76;

  /// No description provided for @used0793f2.
  ///
  /// In ar, this message translates to:
  /// **'المستخدم: {arg0}'**
  String used0793f2(String arg0);

  /// No description provided for @usedacfd39.
  ///
  /// In ar, this message translates to:
  /// **'المستخدم: {arg0} / 3'**
  String usedacfd39(String arg0);

  /// No description provided for @refundsd2279a.
  ///
  /// In ar, this message translates to:
  /// **'المستردات'**
  String get refundsd2279a;

  /// No description provided for @members65a78e.
  ///
  /// In ar, this message translates to:
  /// **'المشتركون'**
  String get members65a78e;

  /// No description provided for @darkModeb5dbf3.
  ///
  /// In ar, this message translates to:
  /// **'المظهر الداكن'**
  String get darkModeb5dbf3;

  /// No description provided for @lightModeb29185.
  ///
  /// In ar, this message translates to:
  /// **'المظهر الفاتح'**
  String get lightModeb29185;

  /// No description provided for @appearanceBrandingf64005.
  ///
  /// In ar, this message translates to:
  /// **'المظهر والهوية'**
  String get appearanceBrandingf64005;

  /// No description provided for @reversed8dae5e.
  ///
  /// In ar, this message translates to:
  /// **'المعكوسة'**
  String get reversed8dae5e;

  /// No description provided for @receipts5a1cd4.
  ///
  /// In ar, this message translates to:
  /// **'المقبوضات'**
  String get receipts5a1cd4;

  /// No description provided for @collectionsAfterRefunds137542.
  ///
  /// In ar, this message translates to:
  /// **'المقبوضات بعد المبالغ المستردة'**
  String get collectionsAfterRefunds137542;

  /// No description provided for @cancelled41273c.
  ///
  /// In ar, this message translates to:
  /// **'الملغاة'**
  String get cancelled41273c;

  /// No description provided for @profile2f1419.
  ///
  /// In ar, this message translates to:
  /// **'الملف الشخصي'**
  String get profile2f1419;

  /// No description provided for @savedProfileMembershipsAndFinancialSummary322678.
  ///
  /// In ar, this message translates to:
  /// **'الملف الشخصي والاشتراكات والملخص المالي المحفوظ'**
  String get savedProfileMembershipsAndFinancialSummary322678;

  /// No description provided for @expired11207a.
  ///
  /// In ar, this message translates to:
  /// **'المنتهية'**
  String get expired11207a;

  /// No description provided for @staffMember130fe1.
  ///
  /// In ar, this message translates to:
  /// **'الموظف'**
  String get staffMember130fe1;

  /// No description provided for @inactiveb94d33.
  ///
  /// In ar, this message translates to:
  /// **'الموقوفة'**
  String get inactiveb94d33;

  /// No description provided for @percentageCannotExceed242ee4.
  ///
  /// In ar, this message translates to:
  /// **'النسبة لا تتجاوز 100%'**
  String get percentageCannotExceed242ee4;

  /// No description provided for @activec7a84f.
  ///
  /// In ar, this message translates to:
  /// **'النشطة'**
  String get activec7a84f;

  /// No description provided for @activeb05e63.
  ///
  /// In ar, this message translates to:
  /// **'النشطون'**
  String get activeb05e63;

  /// No description provided for @system1a543a.
  ///
  /// In ar, this message translates to:
  /// **'النظام'**
  String get system1a543a;

  /// No description provided for @cashAndTransfer1f4bd8.
  ///
  /// In ar, this message translates to:
  /// **'النقدي والتحويل'**
  String get cashAndTransfer1f4bd8;

  /// No description provided for @end4d4677.
  ///
  /// In ar, this message translates to:
  /// **'النهاية'**
  String get end4d4677;

  /// No description provided for @type033626.
  ///
  /// In ar, this message translates to:
  /// **'النوع'**
  String get type033626;

  /// No description provided for @typesReferencedByPreviousMembershipsAre9ab18c.
  ///
  /// In ar, this message translates to:
  /// **'النوع المرتبط باشتراك سابق سيؤرشف للحفاظ على مدة الاشتراك التاريخية.'**
  String get typesReferencedByPreviousMembershipsAre9ab18c;

  /// No description provided for @phone760c65.
  ///
  /// In ar, this message translates to:
  /// **'الهاتف'**
  String get phone760c65;

  /// No description provided for @phone514032.
  ///
  /// In ar, this message translates to:
  /// **'الهاتف: {arg0}'**
  String phone514032(String arg0);

  /// No description provided for @unit53d4c7.
  ///
  /// In ar, this message translates to:
  /// **'الوحدة *'**
  String get unit53d4c7;

  /// No description provided for @descriptiona9965b.
  ///
  /// In ar, this message translates to:
  /// **'الوصف'**
  String get descriptiona9965b;

  /// No description provided for @descriptionOptional21a1bc.
  ///
  /// In ar, this message translates to:
  /// **'الوصف (اختياري)'**
  String get descriptionOptional21a1bc;

  /// No description provided for @todayb76444.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get todayb76444;

  /// No description provided for @todayOnlyebb4c1.
  ///
  /// In ar, this message translates to:
  /// **'اليوم فقط'**
  String get todayOnlyebb4c1;

  /// No description provided for @waitingForInputScanTheCode2acb1f.
  ///
  /// In ar, this message translates to:
  /// **'انتظار الإدخال: وجّه قارئ USB إلى الرمز ثم Enter. لا يمكن التحقق من اتصال قارئ يعمل كلوحة مفاتيح.'**
  String get waitingForInputScanTheCode2acb1f;

  /// No description provided for @visitAutomaticallyClosedAfterMinutes95d4d1.
  ///
  /// In ar, this message translates to:
  /// **'انتهت الزيارة تلقائيًا عند بلوغ ٦٠ دقيقة.'**
  String get visitAutomaticallyClosedAfterMinutes95d4d1;

  /// No description provided for @yourStaffSessionHasExpiredSignb5be3a.
  ///
  /// In ar, this message translates to:
  /// **'انتهت جلسة الموظف؛ سجّل الدخول مرة أخرى.'**
  String get yourStaffSessionHasExpiredSignb5be3a;

  /// No description provided for @yourSessionHasExpiredSignIn8d12a1.
  ///
  /// In ar, this message translates to:
  /// **'انتهت صلاحية تسجيل الدخول. سجّل الدخول ثم أعد المحاولة.'**
  String get yourSessionHasExpiredSignIn8d12a1;

  /// No description provided for @checkout106dfb.
  ///
  /// In ar, this message translates to:
  /// **'انصراف'**
  String get checkout106dfb;

  /// No description provided for @checkoutStaffcfd3ef.
  ///
  /// In ar, this message translates to:
  /// **'انصراف {arg0} • {arg1} • الموظف {arg2}'**
  String checkoutStaffcfd3ef(String arg0, String arg1, String arg2);

  /// No description provided for @automaticCheckouta213b8.
  ///
  /// In ar, this message translates to:
  /// **'انصراف تلقائي'**
  String get automaticCheckouta213b8;

  /// No description provided for @manualCheckouts890c98.
  ///
  /// In ar, this message translates to:
  /// **'انصراف يدوي'**
  String get manualCheckouts890c98;

  /// No description provided for @checkedOut2b621a.
  ///
  /// In ar, this message translates to:
  /// **'انصرف'**
  String get checkedOut2b621a;

  /// No description provided for @checkedOut638b15.
  ///
  /// In ar, this message translates to:
  /// **'انصرفوا'**
  String get checkedOut638b15;

  /// No description provided for @packagef9c2d3.
  ///
  /// In ar, this message translates to:
  /// **'باقة'**
  String get packagef9c2d3;

  /// No description provided for @awaitingCheckout61fcb3.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار الانصراف'**
  String get awaitingCheckout61fcb3;

  /// No description provided for @scannerNotActivated914ae2.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار تفعيل الماسح'**
  String get scannerNotActivated914ae2;

  /// No description provided for @searchByNamePhoneOrMember979c52.
  ///
  /// In ar, this message translates to:
  /// **'بحث بالاسم أو الهاتف أو كود العضوية'**
  String get searchByNamePhoneOrMember979c52;

  /// No description provided for @searchAttendanceByMemberCodeOrfb9488.
  ///
  /// In ar, this message translates to:
  /// **'بحث بالحضور حسب كود العضوية أو التاريخ'**
  String get searchAttendanceByMemberCodeOrfb9488;

  /// No description provided for @searchNamePhoneOrMemberCode2b32c5.
  ///
  /// In ar, this message translates to:
  /// **'بحث عن عضو أو رقم الهاتف أو الكود'**
  String get searchNamePhoneOrMemberCode2b32c5;

  /// No description provided for @searchf71a2f.
  ///
  /// In ar, this message translates to:
  /// **'بحث في {arg0}'**
  String searchf71a2f(String arg0);

  /// No description provided for @searchMembershipTypesbd306d.
  ///
  /// In ar, this message translates to:
  /// **'بحث في أنواع العضويات'**
  String get searchMembershipTypesbd306d;

  /// No description provided for @searchPricesb7aaca.
  ///
  /// In ar, this message translates to:
  /// **'بحث في الأسعار'**
  String get searchPricesb7aaca;

  /// No description provided for @searchPackages8ddc9c.
  ///
  /// In ar, this message translates to:
  /// **'بحث في الباقات'**
  String get searchPackages8ddc9c;

  /// No description provided for @searchAttendanceHistorybeb5f0.
  ///
  /// In ar, this message translates to:
  /// **'بحث في سجل الزيارات'**
  String get searchAttendanceHistorybeb5f0;

  /// No description provided for @startupb7c33d.
  ///
  /// In ar, this message translates to:
  /// **'بدء التشغيل'**
  String get startupb7c33d;

  /// No description provided for @freezeStart24af0f.
  ///
  /// In ar, this message translates to:
  /// **'بداية التجميد'**
  String get freezeStart24af0f;

  /// No description provided for @membershipStart0bd829.
  ///
  /// In ar, this message translates to:
  /// **'بداية العضوية'**
  String get membershipStart0bd829;

  /// No description provided for @periodStart4eff93.
  ///
  /// In ar, this message translates to:
  /// **'بداية الفترة'**
  String get periodStart4eff93;

  /// No description provided for @noMembership45130e.
  ///
  /// In ar, this message translates to:
  /// **'بدون اشتراك'**
  String get noMembership45130e;

  /// No description provided for @noPackage668df4.
  ///
  /// In ar, this message translates to:
  /// **'بدون باقة'**
  String get noPackage668df4;

  /// No description provided for @noSection2aa369.
  ///
  /// In ar, this message translates to:
  /// **'بدون تصنيف'**
  String get noSection2aa369;

  /// No description provided for @noDiscount575b30.
  ///
  /// In ar, this message translates to:
  /// **'بدون خصم'**
  String get noDiscount575b30;

  /// No description provided for @noMembershipbc5f86.
  ///
  /// In ar, this message translates to:
  /// **'بدون عضوية'**
  String get noMembershipbc5f86;

  /// No description provided for @brandOrangee42a49.
  ///
  /// In ar, this message translates to:
  /// **'برتقالي الهوية'**
  String get brandOrangee42a49;

  /// No description provided for @memberQrCard201865.
  ///
  /// In ar, this message translates to:
  /// **'بطاقة رمز العضو'**
  String get memberQrCard201865;

  /// No description provided for @noActiveMembership820349.
  ///
  /// In ar, this message translates to:
  /// **'بلا اشتراك'**
  String get noActiveMembership820349;

  /// No description provided for @noActiveMembership6766c6.
  ///
  /// In ar, this message translates to:
  /// **'بلا اشتراك ساري'**
  String get noActiveMembership6766c6;

  /// No description provided for @ownerPortala9c1e5.
  ///
  /// In ar, this message translates to:
  /// **'بوابة المالك'**
  String get ownerPortala9c1e5;

  /// No description provided for @ownerPortalIsNotConfigured00c4d6.
  ///
  /// In ar, this message translates to:
  /// **'بوابة المالك غير مهيأة'**
  String get ownerPortalIsNotConfigured00c4d6;

  /// No description provided for @ownerPortal195220.
  ///
  /// In ar, this message translates to:
  /// **'بوابة مالك {arg0}'**
  String ownerPortal195220(String arg0);

  /// No description provided for @receiptDetails1f1588.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الإيصال'**
  String get receiptDetails1f1588;

  /// No description provided for @membershipDetails7be2bb.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الاشتراك'**
  String get membershipDetails7be2bb;

  /// No description provided for @contactRegistrationDetails402107.
  ///
  /// In ar, this message translates to:
  /// **'بيانات التواصل والتسجيل'**
  String get contactRegistrationDetails402107;

  /// No description provided for @memberDetails8df84a.
  ///
  /// In ar, this message translates to:
  /// **'بيانات العضو'**
  String get memberDetails8df84a;

  /// No description provided for @memberMembershipAndInitialPaymentIn715f96.
  ///
  /// In ar, this message translates to:
  /// **'بيانات العضو والاشتراك والدفعة الأولى في عملية واحدة'**
  String get memberMembershipAndInitialPaymentIn715f96;

  /// No description provided for @branchAndContactDetails68316b.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الفرع ومعلومات التواصل'**
  String get branchAndContactDetails68316b;

  /// No description provided for @clubInformationf7e4f3.
  ///
  /// In ar, this message translates to:
  /// **'بيانات النادي'**
  String get clubInformationf7e4f3;

  /// No description provided for @clubIdentity5c576a.
  ///
  /// In ar, this message translates to:
  /// **'بيانات تعريف النادي'**
  String get clubIdentity5c576a;

  /// No description provided for @readOnlyDataLastSuccessfulSync58501d.
  ///
  /// In ar, this message translates to:
  /// **'بيانات للعرض فقط • آخر مزامنة ناجحة: {arg0}'**
  String readOnlyDataLastSuccessfulSync58501d(String arg0);

  /// No description provided for @confirm911aaf.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get confirm911aaf;

  /// No description provided for @confirmRefund818346.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الرد'**
  String get confirmRefund818346;

  /// No description provided for @confirmBeforeDeletionOrCancellationa232dc.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد العمليات الحساسة'**
  String get confirmBeforeDeletionOrCancellationa232dc;

  /// No description provided for @confirmMembershipFreeze00a4e6.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد تجميد العضوية؟'**
  String get confirmMembershipFreeze00a4e6;

  /// No description provided for @membershipCreationDate155755.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ إنشاء الاشتراك'**
  String get membershipCreationDate155755;

  /// No description provided for @createdOn070d26.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الإنشاء'**
  String get createdOn070d26;

  /// No description provided for @refundDate456b40.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الاسترداد'**
  String get refundDate456b40;

  /// No description provided for @expiryDate4ea6e4.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الانتهاء'**
  String get expiryDate4ea6e4;

  /// No description provided for @inclusiveEndDate0d2bc7.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الانتهاء الشامل'**
  String get inclusiveEndDate0d2bc7;

  /// No description provided for @startDate0173a7.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ البداية'**
  String get startDate0173a7;

  /// No description provided for @suggestedStartDatec42851.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ البداية المقترح'**
  String get suggestedStartDatec42851;

  /// No description provided for @earlyRenewalDatesAreSuggestedAutomaticallydc55cf.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ التجديد المبكر يُقترح تلقائيًا مع حفظ أيام العضو'**
  String get earlyRenewalDatesAreSuggestedAutomaticallydc55cf;

  /// No description provided for @collectionDatefbb60d.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ التحصيل'**
  String get collectionDatefbb60d;

  /// No description provided for @collectionDateb9239c.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ التحصيل *'**
  String get collectionDateb9239c;

  /// No description provided for @collectedOn127a5a.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ التحصيل {arg0}'**
  String collectedOn127a5a(String arg0);

  /// No description provided for @actualCollectionDateb31ffd.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ التحصيل الفعلي'**
  String get actualCollectionDateb31ffd;

  /// No description provided for @registrationDate53187a.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ التسجيل'**
  String get registrationDate53187a;

  /// No description provided for @registrationDateMustBeBetweenThe4d0dcf.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ التسجيل يجب أن يكون بين عام 2000 واليوم.'**
  String get registrationDateMustBeBetweenThe4d0dcf;

  /// No description provided for @adjustmentDate18e4bb.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ التسوية'**
  String get adjustmentDate18e4bb;

  /// No description provided for @lastModifiedSharedCatalogAcrossBranchesaea7d4.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ التعديل · كتالوج مشترك بين الفروع'**
  String get lastModifiedSharedCatalogAcrossBranchesaea7d4;

  /// No description provided for @refundDatebae64c.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الرد'**
  String get refundDatebae64c;

  /// No description provided for @visitDate1f21d3.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الزيارة'**
  String get visitDate1f21d3;

  /// No description provided for @visitDateInCairoTime9af53a.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الزيارة بتوقيت القاهرة'**
  String get visitDateInCairoTime9af53a;

  /// No description provided for @transactionDateea54bc.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ العملية'**
  String get transactionDateea54bc;

  /// No description provided for @membershipStartDateCurrentBalance7c2e01.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ بداية الاشتراك · الرصيد الحالي'**
  String get membershipStartDateCurrentBalance7c2e01;

  /// No description provided for @theseDatesOverlapAnExistingMembership90ec64.
  ///
  /// In ar, this message translates to:
  /// **'تتداخل مدة الاشتراك مع اشتراك محفوظ. عدّل تاريخ البداية.'**
  String get theseDatesOverlapAnExistingMembership90ec64;

  /// No description provided for @discountsAndPaymentsRequireFinancialPermission1c91f8.
  ///
  /// In ar, this message translates to:
  /// **'تتطلب الخصومات والمدفوعات صلاحية مالية. اطلب من مدير مخوّل إتمام التسجيل المالي.'**
  String get discountsAndPaymentsRequireFinancialPermission1c91f8;

  /// No description provided for @expiredOrFrozenMembershipsRequireManagerf6b9ac.
  ///
  /// In ar, this message translates to:
  /// **'تتطلب العضوية المنتهية أو المجمدة اعتماد مدير.'**
  String get expiredOrFrozenMembershipsRequireManagerf6b9ac;

  /// No description provided for @pinSidebarOpenef748e.
  ///
  /// In ar, this message translates to:
  /// **'تثبيت الشريط مفتوحًا'**
  String get pinSidebarOpenef748e;

  /// No description provided for @discardChangesf2a1be.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل التعديلات؟'**
  String get discardChangesf2a1be;

  /// No description provided for @discardChanges39364a.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل التغييرات'**
  String get discardChanges39364a;

  /// No description provided for @renewalc0dfca.
  ///
  /// In ar, this message translates to:
  /// **'تجديد'**
  String get renewalc0dfca;

  /// No description provided for @renewMembershipe83340.
  ///
  /// In ar, this message translates to:
  /// **'تجديد الاشتراك'**
  String get renewMembershipe83340;

  /// No description provided for @renewals62636a.
  ///
  /// In ar, this message translates to:
  /// **'تجديدات'**
  String get renewals62636a;

  /// No description provided for @freeze46b8ec.
  ///
  /// In ar, this message translates to:
  /// **'تجميد'**
  String get freeze46b8ec;

  /// No description provided for @memberFreezescdfa05.
  ///
  /// In ar, this message translates to:
  /// **'تجميد العضو'**
  String get memberFreezescdfa05;

  /// No description provided for @freezeMembershipc95008.
  ///
  /// In ar, this message translates to:
  /// **'تجميد العضوية'**
  String get freezeMembershipc95008;

  /// No description provided for @needsReviewa02b82.
  ///
  /// In ar, this message translates to:
  /// **'تحتاج مراجعة'**
  String get needsReviewa02b82;

  /// No description provided for @refresh4309a7.
  ///
  /// In ar, this message translates to:
  /// **'تحديث'**
  String get refresh4309a7;

  /// No description provided for @refreshMembershipTypesdd7ba9.
  ///
  /// In ar, this message translates to:
  /// **'تحديث أنواع العضويات'**
  String get refreshMembershipTypesdd7ba9;

  /// No description provided for @refreshPricesb4ca2b.
  ///
  /// In ar, this message translates to:
  /// **'تحديث الأسعار'**
  String get refreshPricesb4ca2b;

  /// No description provided for @refreshPackagesf617dc.
  ///
  /// In ar, this message translates to:
  /// **'تحديث الباقات'**
  String get refreshPackagesf617dc;

  /// No description provided for @refreshData0c93c7.
  ///
  /// In ar, this message translates to:
  /// **'تحديث البيانات'**
  String get refreshData0c93c7;

  /// No description provided for @refreshAnalyticsc10fad.
  ///
  /// In ar, this message translates to:
  /// **'تحديث التحليلات'**
  String get refreshAnalyticsc10fad;

  /// No description provided for @refreshReport71ce0c.
  ///
  /// In ar, this message translates to:
  /// **'تحديث التقرير'**
  String get refreshReport71ce0c;

  /// No description provided for @refreshBranches5ff0d8.
  ///
  /// In ar, this message translates to:
  /// **'تحديث الفروع'**
  String get refreshBranches5ff0d8;

  /// No description provided for @refreshDashboardData86ea3f.
  ///
  /// In ar, this message translates to:
  /// **'تحديث بيانات لوحة التحكم'**
  String get refreshDashboardData86ea3f;

  /// No description provided for @refreshAttendancef69797.
  ///
  /// In ar, this message translates to:
  /// **'تحديث سجل الحضور'**
  String get refreshAttendancef69797;

  /// No description provided for @transferCollectionsc87229.
  ///
  /// In ar, this message translates to:
  /// **'تحصيل تحويل'**
  String get transferCollectionsc87229;

  /// No description provided for @cashCollections0dd01f.
  ///
  /// In ar, this message translates to:
  /// **'تحصيل نقدي'**
  String get cashCollections0dd01f;

  /// No description provided for @checkYourConnectionAndOwnerPermissions28fa5c.
  ///
  /// In ar, this message translates to:
  /// **'تحقق من الاتصال أو صلاحية حساب المالك، ثم أعد المحاولة. تفاصيل الخدمة: {arg0}'**
  String checkYourConnectionAndOwnerPermissions28fa5c(String arg0);

  /// No description provided for @checkTheNameAndPhoneNumberb1999a.
  ///
  /// In ar, this message translates to:
  /// **'تحقق من الاسم ورقم الهاتف؛ كلاهما مطلوب.'**
  String get checkTheNameAndPhoneNumberb1999a;

  /// No description provided for @periodAnalyticsffe0f6.
  ///
  /// In ar, this message translates to:
  /// **'تحليلات الفترة'**
  String get periodAnalyticsffe0f6;

  /// No description provided for @transfer0326e4.
  ///
  /// In ar, this message translates to:
  /// **'تحويل'**
  String get transfer0326e4;

  /// No description provided for @customizeBrandSidebarAndTopBarcf4a23.
  ///
  /// In ar, this message translates to:
  /// **'تخصيص اللون الأساسي والثانوي وألوان الشريط الجانبي والعلوي.'**
  String get customizeBrandSidebarAndTopBarcf4a23;

  /// No description provided for @register52e5ae.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل'**
  String get register52e5ae;

  /// No description provided for @signOut8710d6.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get signOut8710d6;

  /// No description provided for @signIn8c6117.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول'**
  String get signIn8c6117;

  /// No description provided for @checkOut9402ad.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل انصراف'**
  String get checkOut9402ad;

  /// No description provided for @recordManualCheckout30e86d.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل انصراف يدوي'**
  String get recordManualCheckout30e86d;

  /// No description provided for @checkIn766900.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل حضور'**
  String get checkIn766900;

  /// No description provided for @staffSignIn94a222.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل دخول الموظفين'**
  String get staffSignIn94a222;

  /// No description provided for @recordPayment6c3708.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل دفعة'**
  String get recordPayment6c3708;

  /// No description provided for @registerNewMember6299fb.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل عضو جديد'**
  String get registerNewMember6299fb;

  /// No description provided for @financialAdjustmentf2e774.
  ///
  /// In ar, this message translates to:
  /// **'تسوية مالية'**
  String get financialAdjustmentf2e774;

  /// No description provided for @documentedFinancialAdjustment41a187.
  ///
  /// In ar, this message translates to:
  /// **'تسوية مالية موثقة'**
  String get documentedFinancialAdjustment41a187;

  /// No description provided for @localOperationSqlite7cbf72.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل محلي • SQLite'**
  String get localOperationSqlite7cbf72;

  /// No description provided for @correctMembershipDetails84208e.
  ///
  /// In ar, this message translates to:
  /// **'تصحيح بيانات الاشتراك'**
  String get correctMembershipDetails84208e;

  /// No description provided for @auditedCorrectionToThisMembershipPayments08f8c3.
  ///
  /// In ar, this message translates to:
  /// **'تصحيح موثّق لنفس الاشتراك؛ الدفعات والسجل محفوظان.'**
  String get auditedCorrectionToThisMembershipPayments08f8c3;

  /// No description provided for @filterBySectioneebc53.
  ///
  /// In ar, this message translates to:
  /// **'تصفية حسب القسم'**
  String get filterBySectioneebc53;

  /// No description provided for @section732bf8.
  ///
  /// In ar, this message translates to:
  /// **'تصنيف القسم'**
  String get section732bf8;

  /// No description provided for @localClubDetailsAppearInThed49b58.
  ///
  /// In ar, this message translates to:
  /// **'تظهر تفاصيل النادي في الشريط العلوي والمستندات المدعومة.'**
  String get localClubDetailsAppearInThed49b58;

  /// No description provided for @theseDetailsAppearInSupportedApp20b70f.
  ///
  /// In ar, this message translates to:
  /// **'تظهر هذه المعلومات في أجزاء التطبيق والمستندات المدعومة.'**
  String get theseDetailsAppearInSupportedApp20b70f;

  /// No description provided for @visitsSynchronizedToTheAuthorizedCloud74f979.
  ///
  /// In ar, this message translates to:
  /// **'تظهر هنا الزيارات التي وصلت إلى النموذج السحابي المصرح به.'**
  String get visitsSynchronizedToTheAuthorizedCloud74f979;

  /// No description provided for @editb4f76c.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get editb4f76c;

  /// No description provided for @onlyTheOwnerCanChangeSystemf327e3.
  ///
  /// In ar, this message translates to:
  /// **'تعديل إعدادات النظام وبيانات النادي متاح للمالك فقط.'**
  String get onlyTheOwnerCanChangeSystemf327e3;

  /// No description provided for @editPackage600bab.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الباقة'**
  String get editPackage600bab;

  /// No description provided for @correctPackageDurationDatesPriceAnd2e7232.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الباقة والمدة والتاريخ والسعر والخصم'**
  String get correctPackageDurationDatesPriceAnd2e7232;

  /// No description provided for @editPrice0d6a30.
  ///
  /// In ar, this message translates to:
  /// **'تعديل السعر'**
  String get editPrice0d6a30;

  /// No description provided for @editBranch9b51a9.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الفرع'**
  String get editBranch9b51a9;

  /// No description provided for @editMemberDetails08651b.
  ///
  /// In ar, this message translates to:
  /// **'تعديل بيانات العضو'**
  String get editMemberDetails08651b;

  /// No description provided for @editBranchDetails9e700d.
  ///
  /// In ar, this message translates to:
  /// **'تعديل بيانات الفرع'**
  String get editBranchDetails9e700d;

  /// No description provided for @changingARenewalDateRequiresManagerec0950.
  ///
  /// In ar, this message translates to:
  /// **'تعديل تاريخ التجديد يتطلب صلاحية مدير.'**
  String get changingARenewalDateRequiresManagerec0950;

  /// No description provided for @onlyTheOwnerCanChangeBranch4dbc25.
  ///
  /// In ar, this message translates to:
  /// **'تعديل صلاحيات الفروع متاح للمالك فقط.'**
  String get onlyTheOwnerCanChangeBranch4dbc25;

  /// No description provided for @editMembershipTypebce0eb.
  ///
  /// In ar, this message translates to:
  /// **'تعديل نوع العضوية'**
  String get editMembershipTypebce0eb;

  /// No description provided for @failed99c695.
  ///
  /// In ar, this message translates to:
  /// **'تعذر'**
  String get failed99c695;

  /// No description provided for @couldNotCompleteTheOperationPlease724212.
  ///
  /// In ar, this message translates to:
  /// **'تعذر إتمام العملية. أعد المحاولة.'**
  String get couldNotCompleteTheOperationPlease724212;

  /// No description provided for @couldNotPrepareReport6e6d43.
  ///
  /// In ar, this message translates to:
  /// **'تعذر إعداد التقرير: {arg0}'**
  String couldNotPrepareReport6e6d43(String arg0);

  /// No description provided for @couldNotCancelMembershipae3fa0.
  ///
  /// In ar, this message translates to:
  /// **'تعذر إلغاء الاشتراك: {arg0}'**
  String couldNotCancelMembershipae3fa0(String arg0);

  /// No description provided for @couldNotCancelFreezeded7c0.
  ///
  /// In ar, this message translates to:
  /// **'تعذر إلغاء التجميد: {arg0}'**
  String couldNotCancelFreezeded7c0(String arg0);

  /// No description provided for @couldNotResumeMembership368665.
  ///
  /// In ar, this message translates to:
  /// **'تعذر استئناف العضوية: {arg0}'**
  String couldNotResumeMembership368665(String arg0);

  /// No description provided for @couldNotRestoreMembershipbf5d05.
  ///
  /// In ar, this message translates to:
  /// **'تعذر استعادة الاشتراك: {arg0}'**
  String couldNotRestoreMembershipbf5d05(String arg0);

  /// No description provided for @localSearchFailedPleaseTryAgainf58350.
  ///
  /// In ar, this message translates to:
  /// **'تعذر البحث محليًا؛ حاول مرة أخرى.'**
  String get localSearchFailedPleaseTryAgainf58350;

  /// No description provided for @codeNotRecognized19c209.
  ///
  /// In ar, this message translates to:
  /// **'تعذر التعرّف على الرمز'**
  String get codeNotRecognized19c209;

  /// No description provided for @couldNotRenewMembership672942.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تجديد الاشتراك: {arg0}'**
  String couldNotRenewMembership672942(String arg0);

  /// No description provided for @couldNotFreezeMembership944673.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تجميد العضوية: {arg0}'**
  String couldNotFreezeMembership944673(String arg0);

  /// No description provided for @couldNotLoadPricesc2457c.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل الأسعار: {arg0}'**
  String couldNotLoadPricesc2457c(String arg0);

  /// No description provided for @couldNotLoadMembers74a7cf.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل الأعضاء'**
  String get couldNotLoadMembers74a7cf;

  /// No description provided for @couldNotLoadPackagesAndPrices20fc85.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل الباقات والأسعار: {arg0}'**
  String couldNotLoadPackagesAndPrices20fc85(String arg0);

  /// No description provided for @couldNotLoadPackagesAndDurationscb9b28.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل الباقات والمدد. أغلق النافذة وحاول مجددًا.'**
  String get couldNotLoadPackagesAndDurationscb9b28;

  /// No description provided for @couldNotLoadData9528b6.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل البيانات: {arg0}'**
  String couldNotLoadData9528b6(String arg0);

  /// No description provided for @couldNotLoadAnalytics99bc1e.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل التحليلات'**
  String get couldNotLoadAnalytics99bc1e;

  /// No description provided for @couldNotLoadReport5ab0b5.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل التقرير\n{arg0}'**
  String couldNotLoadReport5ab0b5(String arg0);

  /// No description provided for @couldNotLoadVisits49662a.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل الزيارات: {arg0}'**
  String couldNotLoadVisits49662a(String arg0);

  /// No description provided for @couldNotLoadTheSelectedImagef171ba.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل الصورة المختارة.'**
  String get couldNotLoadTheSelectedImagef171ba;

  /// No description provided for @couldNotLoadBranchesd548e5.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل الفروع: {arg0}'**
  String couldNotLoadBranchesd548e5(String arg0);

  /// No description provided for @couldNotLoadMemberDataece66c.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل بيانات الأعضاء: {arg0}'**
  String couldNotLoadMemberDataece66c(String arg0);

  /// No description provided for @couldNotLoadThisMemberRefreshb444e4.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل بيانات العضو؛ حدّث الشاشة وحاول مجددًا.'**
  String get couldNotLoadThisMemberRefreshb444e4;

  /// No description provided for @couldNotLoadOwnerDatac2de17.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل بيانات المالك'**
  String get couldNotLoadOwnerDatac2de17;

  /// No description provided for @couldNotLoadMemberHistory1a705b.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل سجل العضو'**
  String get couldNotLoadMemberHistory1a705b;

  /// No description provided for @couldNotLoadSummarya32e3a.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل ملخص البيانات: {arg0}'**
  String couldNotLoadSummarya32e3a(String arg0);

  /// No description provided for @couldNotRecordRefunda3b68a.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تسجيل الاسترداد: {arg0}'**
  String couldNotRecordRefunda3b68a(String arg0);

  /// No description provided for @couldNotRecordCheckoute2a87f.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تسجيل الانصراف: {arg0}'**
  String couldNotRecordCheckoute2a87f(String arg0);

  /// No description provided for @couldNotCheckInAVisit874564.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تسجيل الحضور؛ قد توجد زيارة مسجلة لهذا اليوم.'**
  String get couldNotCheckInAVisit874564;

  /// No description provided for @signInFailedCheckYourCredentialsc15b39.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تسجيل الدخول. تحقق من البيانات أو حالة حساب المالك.'**
  String get signInFailedCheckYourCredentialsc15b39;

  /// No description provided for @couldNotRecordPaymentf08efd.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تسجيل الدفعة: {arg0}'**
  String couldNotRecordPaymentf08efd(String arg0);

  /// No description provided for @couldNotStartCamera9b6640.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تشغيل الكاميرا: {arg0}'**
  String couldNotStartCamera9b6640(String arg0);

  /// No description provided for @couldNotSwitchBranchda8f26.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تغيير الفرع: {arg0}'**
  String couldNotSwitchBranchda8f26(String arg0);

  /// No description provided for @couldNotChangeLanguage5d15db.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تغيير اللغة: {arg0}'**
  String couldNotChangeLanguage5d15db(String arg0);

  /// No description provided for @couldNotCompleteActione75d12.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تنفيذ الإجراء: {arg0}'**
  String couldNotCompleteActione75d12(String arg0);

  /// No description provided for @couldNotInitializeTheLocalDatabase7ae448.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تهيئة قاعدة البيانات المحلية'**
  String get couldNotInitializeTheLocalDatabase7ae448;

  /// No description provided for @couldNotSavePdf06d9fd.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ PDF: {arg0}'**
  String couldNotSavePdf06d9fd(String arg0);

  /// No description provided for @couldNotSaveSettingsLocallyYour0f481e.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ الإعدادات محليًا. بقيت التغييرات ظاهرة ويمكنك المحاولة مرة أخرى.'**
  String get couldNotSaveSettingsLocallyYour0f481e;

  /// No description provided for @couldNotSaveAdjustmentb2ee53.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ التسوية المالية: {arg0}'**
  String couldNotSaveAdjustmentb2ee53(String arg0);

  /// No description provided for @couldNotSaveChange09a3f3.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ التغيير: {arg0}'**
  String couldNotSaveChange09a3f3(String arg0);

  /// No description provided for @aDatabaseErrorPreventedSavingTheb44b15.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ بيانات العضو بسبب خطأ في قاعدة البيانات. أُلغيت العملية بالكامل، ويمكنك المحاولة مرة أخرى أو إلغاء التعديل.'**
  String get aDatabaseErrorPreventedSavingTheb44b15;

  /// No description provided for @couldNotSaveMemberQrPdfba9649.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ رمز العضو بصيغة PDF: {arg0}'**
  String couldNotSaveMemberQrPdfba9649(String arg0);

  /// No description provided for @couldNotSavePdfFileda787c.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ ملف PDF: {arg0}'**
  String couldNotSavePdfFileda787c(String arg0);

  /// No description provided for @couldNotOpenMemberProfilee811c6.
  ///
  /// In ar, this message translates to:
  /// **'تعذر فتح ملف العضو: {arg0}'**
  String couldNotOpenMemberProfilee811c6(String arg0);

  /// No description provided for @couldNotReadStaffAccountsFromb4fab8.
  ///
  /// In ar, this message translates to:
  /// **'تعذر قراءة حسابات الموظفين من قاعدة البيانات المحلية. أعد المحاولة.'**
  String get couldNotReadStaffAccountsFromb4fab8;

  /// No description provided for @couldNotLoadOwnerDashboard95dfad.
  ///
  /// In ar, this message translates to:
  /// **'تعذر قراءة لوحة المالك'**
  String get couldNotLoadOwnerDashboard95dfad;

  /// No description provided for @printingFailed00a6d9.
  ///
  /// In ar, this message translates to:
  /// **'تعذرت الطباعة: {arg0}'**
  String printingFailed00a6d9(String arg0);

  /// No description provided for @couldNotPrintMemberQr9781eb.
  ///
  /// In ar, this message translates to:
  /// **'تعذرت طباعة رمز العضو: {arg0}'**
  String couldNotPrintMemberQr9781eb(String arg0);

  /// No description provided for @membershipDurationsAndExpiryDateRulesf2c64f.
  ///
  /// In ar, this message translates to:
  /// **'تعريف المدد وقواعد احتساب تاريخ الانتهاء'**
  String get membershipDurationsAndExpiryDateRulesf2c64f;

  /// No description provided for @assignMemberSectionf6ee7b.
  ///
  /// In ar, this message translates to:
  /// **'تعيين قسم العضو'**
  String get assignMemberSectionf6ee7b;

  /// No description provided for @theMembershipHasChangedCloseAnd718e23.
  ///
  /// In ar, this message translates to:
  /// **'تغير الاشتراك؛ أغلق النافذة وأعد فتحها.'**
  String get theMembershipHasChangedCloseAnd718e23;

  /// No description provided for @toggleTheme52667a.
  ///
  /// In ar, this message translates to:
  /// **'تغيير المظهر'**
  String get toggleTheme52667a;

  /// No description provided for @visitDetails2eab70.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الزيارة'**
  String get visitDetails2eab70;

  /// No description provided for @membershipDetailsb5c2a0.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل العضوية'**
  String get membershipDetailsb5c2a0;

  /// No description provided for @syncDetails6a014e.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل المزامنة: {arg0}'**
  String syncDetails6a014e(String arg0);

  /// No description provided for @activatePackage4e9d11.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل الباقة'**
  String get activatePackage4e9d11;

  /// No description provided for @activatePrice2b091f.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل السعر'**
  String get activatePrice2b091f;

  /// No description provided for @activateBranchf14acb.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل الفرع'**
  String get activateBranchf14acb;

  /// No description provided for @activateMembershipTypef81d55.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل نوع العضوية'**
  String get activateMembershipTypef81d55;

  /// No description provided for @reduceTransitionsAndRespectTheWindowsb3b85b.
  ///
  /// In ar, this message translates to:
  /// **'تقليل الحركات الانتقالية مع احترام تفضيل Windows لإيقاف الحركة.'**
  String get reduceTransitionsAndRespectTheWindowsb3b85b;

  /// No description provided for @reduceMotionf0efe7.
  ///
  /// In ar, this message translates to:
  /// **'تقليل الحركة'**
  String get reduceMotionf0efe7;

  /// No description provided for @automaticbbf6d1.
  ///
  /// In ar, this message translates to:
  /// **'تلقائي'**
  String get automaticbbf6d1;

  /// No description provided for @todaySVisitWasAutomaticallyClosed370df4.
  ///
  /// In ar, this message translates to:
  /// **'تم إغلاق زيارة اليوم تلقائيًا؛ لا يمكن إنشاء زيارة ثانية.'**
  String get todaySVisitWasAutomaticallyClosed370df4;

  /// No description provided for @signInAttemptsAreTemporarilyLockede6216e.
  ///
  /// In ar, this message translates to:
  /// **'تم إيقاف المحاولات مؤقتًا. حاول بعد انتهاء مهلة القفل.'**
  String get signInAttemptsAreTemporarilyLockede6216e;

  /// No description provided for @memberDetailsUpdated7e3cee.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث بيانات العضو.'**
  String get memberDetailsUpdated7e3cee;

  /// No description provided for @memberRegistered936ee9.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل العضو {arg0}.'**
  String memberRegistered936ee9(String arg0);

  /// No description provided for @checkedOut169b94.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل انصراف {arg0}.'**
  String checkedOut169b94(String arg0);

  /// No description provided for @membershipFreezeRecorded0d4c0a.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل تجميد العضوية.'**
  String get membershipFreezeRecorded0d4c0a;

  /// No description provided for @checkedInSuccessfullyaa6bef.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل حضور {arg0} بنجاح.'**
  String checkedInSuccessfullyaa6bef(String arg0);

  /// No description provided for @todaySVisitIsAlreadyClosed031391.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل زيارة اليوم وانصرافها؛ لا يمكن إنشاء زيارة ثانية.'**
  String get todaySVisitIsAlreadyClosed031391;

  /// No description provided for @thisMemberAlreadyVisitedTodayA86c53b.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل زيارة هذا العضو اليوم؛ لا يمكن إنشاء زيارة ثانية.'**
  String get thisMemberAlreadyVisitedTodayA86c53b;

  /// No description provided for @pdfSavedTo0babfc.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ PDF في: {arg0}'**
  String pdfSavedTo0babfc(String arg0);

  /// No description provided for @branchSettingsSavedLocally5d6de9.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ إعداد الفرع محليًا.'**
  String get branchSettingsSavedLocally5d6de9;

  /// No description provided for @settingsSavedOnThisDevice9a1438.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الإعدادات محليًا.'**
  String get settingsSavedOnThisDevice9a1438;

  /// No description provided for @changeSaved7615f2.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ التغيير.'**
  String get changeSaved7615f2;

  /// No description provided for @changesSavedLocally528574.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ التغييرات محليًا.'**
  String get changesSavedLocally528574;

  /// No description provided for @membershipCorrectionSaved0b6c48.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ تصحيح الاشتراك.'**
  String get membershipCorrectionSaved0b6c48;

  /// No description provided for @pdfSaved351fa8.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ ملف PDF: {arg0}'**
  String pdfSaved351fa8(String arg0);

  /// No description provided for @readAccessWasDeniedOrThe7f725f.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض القراءة أو تعذر الاتصال. لا يمكن تعديل السجلات من هذه البوابة.'**
  String get readAccessWasDeniedOrThe7f725f;

  /// No description provided for @visited9de1e6.
  ///
  /// In ar, this message translates to:
  /// **'تمت الزيارة'**
  String get visited9de1e6;

  /// No description provided for @visitedToday36505b.
  ///
  /// In ar, this message translates to:
  /// **'تمت الزيارة اليوم'**
  String get visitedToday36505b;

  /// No description provided for @noticea44859.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه'**
  String get noticea44859;

  /// No description provided for @expiringSoon4b5b4a.
  ///
  /// In ar, this message translates to:
  /// **'تنتهي قريبًا'**
  String get expiringSoon4b5b4a;

  /// No description provided for @dateFormat61b1ec.
  ///
  /// In ar, this message translates to:
  /// **'تنسيق التاريخ'**
  String get dateFormat61b1ec;

  /// No description provided for @receiptsByPaymentMethodab4045.
  ///
  /// In ar, this message translates to:
  /// **'توزيع المقبوضات حسب طريقة الدفع'**
  String get receiptsByPaymentMethodab4045;

  /// No description provided for @statusIsDeterminedByTheActual1a2033.
  ///
  /// In ar, this message translates to:
  /// **'تُحدد الحالة من تاريخ البداية الفعلي.'**
  String get statusIsDeterminedByTheActual1a2033;

  /// No description provided for @membershipsUseTheirStoredStatusAnda0d968.
  ///
  /// In ar, this message translates to:
  /// **'تُحسب العضويات وفق حالة الاشتراك وتواريخها الشاملة، ويعرض التحصيل ما تم استلامه فعليًا فقط.'**
  String get membershipsUseTheirStoredStatusAnda0d968;

  /// No description provided for @generatingCodec97e11.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ إنشاء الكود…'**
  String get generatingCodec97e11;

  /// No description provided for @lookingForAnAvailableCamera5b816a.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ البحث عن كاميرا متاحة…'**
  String get lookingForAnAvailableCamera5b816a;

  /// No description provided for @verifyingTheLocalAccount10bb7a.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحقق من الحساب محليًا…'**
  String get verifyingTheLocalAccount10bb7a;

  /// No description provided for @checkingOwnerPermissionsea9b56.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحقق من صلاحيات المالك'**
  String get checkingOwnerPermissionsea9b56;

  /// No description provided for @loading3f2dc4.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحميل'**
  String get loading3f2dc4;

  /// No description provided for @saving78179f.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ الحفظ'**
  String get saving78179f;

  /// No description provided for @saving97f917.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ الحفظ…'**
  String get saving97f917;

  /// No description provided for @synchronizing5a17a6.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ المزامنة'**
  String get synchronizing5a17a6;

  /// No description provided for @loadingTodaySVisitsPleaseWait2cb96d.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تحميل زيارات اليوم؛ انتظر لحظات ثم أعد المحاولة.'**
  String get loadingTodaySVisitsPleaseWait2cb96d;

  /// No description provided for @loadingOwnerDashboarde058d1.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تحميل لوحة المالك'**
  String get loadingOwnerDashboarde058d1;

  /// No description provided for @signingIna48a7f.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تسجيل الدخول'**
  String get signingIna48a7f;

  /// No description provided for @openingBranchb31b13.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ فتح الفرع…'**
  String get openingBranchb31b13;

  /// No description provided for @new89465c.
  ///
  /// In ar, this message translates to:
  /// **'جديد'**
  String get new89465c;

  /// No description provided for @newRenewals913b93.
  ///
  /// In ar, this message translates to:
  /// **'جديدة {arg0}  ·  تجديدات {arg1}'**
  String newRenewals913b93(String arg0, String arg1);

  /// No description provided for @tryAdjustingTheSearchOrSelected3093c8.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تعديل البحث أو الفترة المحددة.'**
  String get tryAdjustingTheSearchOrSelected3093c8;

  /// No description provided for @otherMembershipStatusese6397a.
  ///
  /// In ar, this message translates to:
  /// **'حالات العضوية الأخرى'**
  String get otherMembershipStatusese6397a;

  /// No description provided for @membershipStatus82c319.
  ///
  /// In ar, this message translates to:
  /// **'حالة الاشتراك'**
  String get membershipStatus82c319;

  /// No description provided for @membershipStatusAfterRegistrationc03630.
  ///
  /// In ar, this message translates to:
  /// **'حالة الاشتراك بعد التسجيل'**
  String get membershipStatusAfterRegistrationc03630;

  /// No description provided for @membershipStatus9b0434.
  ///
  /// In ar, this message translates to:
  /// **'حالة الاشتراك: {arg0}'**
  String membershipStatus9b0434(String arg0);

  /// No description provided for @membershipHealth29f810.
  ///
  /// In ar, this message translates to:
  /// **'حالة العضويات'**
  String get membershipHealth29f810;

  /// No description provided for @synchronizationStatus13ede8.
  ///
  /// In ar, this message translates to:
  /// **'حالة المزامنة'**
  String get synchronizationStatus13ede8;

  /// No description provided for @current534c74.
  ///
  /// In ar, this message translates to:
  /// **'حالي'**
  String get current534c74;

  /// No description provided for @chooseAnImageSmallerThanMbcd9de3.
  ///
  /// In ar, this message translates to:
  /// **'حجم الصورة يجب أن يكون بين  1 كيبابايت و 6 ميجابايت.'**
  String get chooseAnImageSmallerThanMbcd9de3;

  /// No description provided for @chooseTheFirstScreenAfterSigningd78787.
  ///
  /// In ar, this message translates to:
  /// **'حدد الشاشة التي تظهر بعد تسجيل الدخول.'**
  String get chooseTheFirstScreenAfterSigningd78787;

  /// No description provided for @deleteOrArchivePackage5349cb.
  ///
  /// In ar, this message translates to:
  /// **'حذف أو أرشفة الباقة'**
  String get deleteOrArchivePackage5349cb;

  /// No description provided for @deleteOrArchiveThisPackaged2b388.
  ///
  /// In ar, this message translates to:
  /// **'حذف أو أرشفة الباقة؟'**
  String get deleteOrArchiveThisPackaged2b388;

  /// No description provided for @deleteOrArchivePricecf0ace.
  ///
  /// In ar, this message translates to:
  /// **'حذف أو أرشفة السعر'**
  String get deleteOrArchivePricecf0ace;

  /// No description provided for @deleteOrArchiveThisPricecb930a.
  ///
  /// In ar, this message translates to:
  /// **'حذف أو أرشفة السعر؟'**
  String get deleteOrArchiveThisPricecb930a;

  /// No description provided for @deleteOrArchiveMembershipType46b367.
  ///
  /// In ar, this message translates to:
  /// **'حذف أو أرشفة نوع العضوية'**
  String get deleteOrArchiveMembershipType46b367;

  /// No description provided for @deleteOrArchiveThisMembershipType05e328.
  ///
  /// In ar, this message translates to:
  /// **'حذف أو أرشفة نوع العضوية؟'**
  String get deleteOrArchiveThisMembershipType05e328;

  /// No description provided for @deleteMemberRecoverable25de57.
  ///
  /// In ar, this message translates to:
  /// **'حذف العضو (قابل للاستعادة)'**
  String get deleteMemberRecoverable25de57;

  /// No description provided for @deleteThisMemberb58f7f.
  ///
  /// In ar, this message translates to:
  /// **'حذف العضو؟'**
  String get deleteThisMemberb58f7f;

  /// No description provided for @startWithAnEnglishLetterThen378e21.
  ///
  /// In ar, this message translates to:
  /// **'حرف إنجليزي أولًا، ثم حروف أو أرقام (2–20 رمزًا).'**
  String get startWithAnEnglishLetterThen378e21;

  /// No description provided for @lowercaseEnglishLettersNumbersAndUnderscoresc60e12.
  ///
  /// In ar, this message translates to:
  /// **'حروف إنجليزية صغيرة وأرقام وشرطة سفلية'**
  String get lowercaseEnglishLettersNumbersAndUnderscoresc60e12;

  /// No description provided for @latestMembershipAccount6e53b8.
  ///
  /// In ar, this message translates to:
  /// **'حساب آخر اشتراك'**
  String get latestMembershipAccount6e53b8;

  /// No description provided for @cloudAccountIsSignedInLiveeba75b.
  ///
  /// In ar, this message translates to:
  /// **'حساب السحابة مسجل؛ حالة الاتصال اللحظية غير مؤكدة.'**
  String get cloudAccountIsSignedInLiveeba75b;

  /// No description provided for @thisStaffAccountIsInactiveOr50f19d.
  ///
  /// In ar, this message translates to:
  /// **'حساب الموظف غير مفعل أو غير موجود.'**
  String get thisStaffAccountIsInactiveOr50f19d;

  /// No description provided for @followSystem88528b.
  ///
  /// In ar, this message translates to:
  /// **'حسب النظام'**
  String get followSystem88528b;

  /// No description provided for @save56ee6e.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get save56ee6e;

  /// No description provided for @savePdfd65acb.
  ///
  /// In ar, this message translates to:
  /// **'حفظ PDF'**
  String get savePdfd65acb;

  /// No description provided for @saveSettingsa5b447.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الإعدادات'**
  String get saveSettingsa5b447;

  /// No description provided for @saveRenewal1d3bb2.
  ///
  /// In ar, this message translates to:
  /// **'حفظ التجديد'**
  String get saveRenewal1d3bb2;

  /// No description provided for @saveAdjustment51dc11.
  ///
  /// In ar, this message translates to:
  /// **'حفظ التسوية'**
  String get saveAdjustment51dc11;

  /// No description provided for @saveCorrection0a6889.
  ///
  /// In ar, this message translates to:
  /// **'حفظ التصحيح'**
  String get saveCorrection0a6889;

  /// No description provided for @saveChanges41097c.
  ///
  /// In ar, this message translates to:
  /// **'حفظ التعديلات'**
  String get saveChanges41097c;

  /// No description provided for @saveMemberMembershipccc0bd.
  ///
  /// In ar, this message translates to:
  /// **'حفظ العضو والاشتراك'**
  String get saveMemberMembershipccc0bd;

  /// No description provided for @inputActiveUsbConnectionUnverified68ca5e.
  ///
  /// In ar, this message translates to:
  /// **'حقل الإدخال مفعّل • اتصال USB غير متحقق'**
  String get inputActiveUsbConnectionUnverified68ca5e;

  /// No description provided for @aboutThisApp152594.
  ///
  /// In ar, this message translates to:
  /// **'حول التطبيق'**
  String get aboutThisApp152594;

  /// No description provided for @configureThisDeviceAndTheLocal951ffc.
  ///
  /// In ar, this message translates to:
  /// **'خصّص هذا الجهاز ومظهر مساحة العمل المحلية.'**
  String get configureThisDeviceAndTheLocal951ffc;

  /// No description provided for @error6a2ef8.
  ///
  /// In ar, this message translates to:
  /// **'خطأ'**
  String get error6a2ef8;

  /// No description provided for @syncErrore46b4b.
  ///
  /// In ar, this message translates to:
  /// **'خطأ في المزامنة'**
  String get syncErrore46b4b;

  /// No description provided for @loginBackgroundce6368.
  ///
  /// In ar, this message translates to:
  /// **'خلفية شاشة الدخول'**
  String get loginBackgroundce6368;

  /// No description provided for @insideGymdeff6d.
  ///
  /// In ar, this message translates to:
  /// **'داخل الجيم'**
  String get insideGymdeff6d;

  /// No description provided for @insideGyme6186f.
  ///
  /// In ar, this message translates to:
  /// **'داخل النادي'**
  String get insideGyme6186f;

  /// No description provided for @currentlyInside2ca27b.
  ///
  /// In ar, this message translates to:
  /// **'داخل النادي الآن'**
  String get currentlyInside2ca27b;

  /// No description provided for @dark7766dc.
  ///
  /// In ar, this message translates to:
  /// **'داكن'**
  String get dark7766dc;

  /// No description provided for @checkInc9cbc8.
  ///
  /// In ar, this message translates to:
  /// **'دخول'**
  String get checkInc9cbc8;

  /// No description provided for @inOutd9f69c.
  ///
  /// In ar, this message translates to:
  /// **'دخول {arg0}  •  خروج {arg1}'**
  String inOutd9f69c(String arg0, String arg1);

  /// No description provided for @readOnlyAccessDataAccessIs7e7c8a.
  ///
  /// In ar, this message translates to:
  /// **'دخول للعرض فقط. جميع البيانات يقيّدها حساب المالك وسياسات RLS في Supabase.'**
  String get readOnlyAccessDataAccessIs7e7c8a;

  /// No description provided for @huecc6596.
  ///
  /// In ar, this message translates to:
  /// **'درجة اللون'**
  String get huecc6596;

  /// No description provided for @paymentfb13a0.
  ///
  /// In ar, this message translates to:
  /// **'دفعة'**
  String get paymentfb13a0;

  /// No description provided for @reversedPaymentbae434.
  ///
  /// In ar, this message translates to:
  /// **'دفعة معكوسة'**
  String get reversedPaymentbae434;

  /// No description provided for @reversedPayment49db1b.
  ///
  /// In ar, this message translates to:
  /// **'دفعة معكوسة — {arg0}'**
  String reversedPayment49db1b(String arg0);

  /// No description provided for @payment11fcb8.
  ///
  /// In ar, this message translates to:
  /// **'دفعة — {arg0}'**
  String payment11fcb8(String arg0);

  /// No description provided for @minb03018.
  ///
  /// In ar, this message translates to:
  /// **'دقيقة'**
  String get minb03018;

  /// No description provided for @invalidStaffRole69b274.
  ///
  /// In ar, this message translates to:
  /// **'دور الموظف غير صالح.'**
  String get invalidStaffRole69b274;

  /// No description provided for @reviewColorsAndContrastBeforeSavingce28e9.
  ///
  /// In ar, this message translates to:
  /// **'راجع شكل الألوان والتباين قبل الحفظ.'**
  String get reviewColorsAndContrastBeforeSavingce28e9;

  /// No description provided for @reviewTheSettingsBeforeSavingdc714e.
  ///
  /// In ar, this message translates to:
  /// **'راجع قيم الإعدادات قبل الحفظ.'**
  String get reviewTheSettingsBeforeSavingdc714e;

  /// No description provided for @menfa2c36.
  ///
  /// In ar, this message translates to:
  /// **'رجالي'**
  String get menfa2c36;

  /// No description provided for @refund3a4ff1.
  ///
  /// In ar, this message translates to:
  /// **'رد {arg0}'**
  String refund3a4ff1(String arg0);

  /// No description provided for @partialOrFullRefundFromThecddf3e.
  ///
  /// In ar, this message translates to:
  /// **'رد جزئي أو كامل من الدفعة المحددة.'**
  String get partialOrFullRefundFromThecddf3e;

  /// No description provided for @refundPaymentae3d48.
  ///
  /// In ar, this message translates to:
  /// **'رد مبلغ'**
  String get refundPaymentae3d48;

  /// No description provided for @charge9ceb0d.
  ///
  /// In ar, this message translates to:
  /// **'رسوم'**
  String get charge9ceb0d;

  /// No description provided for @additionalChargeAdjustmentf4187c.
  ///
  /// In ar, this message translates to:
  /// **'رسوم إضافية / تسوية'**
  String get additionalChargeAdjustmentf4187c;

  /// No description provided for @recordedAdjustmentChargesd806af.
  ///
  /// In ar, this message translates to:
  /// **'رسوم التسويات المسجلة'**
  String get recordedAdjustmentChargesd806af;

  /// No description provided for @memberCode8522fb.
  ///
  /// In ar, this message translates to:
  /// **'رقم العضوية'**
  String get memberCode8522fb;

  /// No description provided for @transactionId6ee25c.
  ///
  /// In ar, this message translates to:
  /// **'رقم العملية'**
  String get transactionId6ee25c;

  /// No description provided for @mobileNumberMustStartWithOr8e4c9d.
  ///
  /// In ar, this message translates to:
  /// **'رقم المحمول يجب أن يبدأ بـ 010 أو 011 أو 012 أو 015'**
  String get mobileNumberMustStartWithOr8e4c9d;

  /// No description provided for @mobileNumberMustContainDigits44b7be.
  ///
  /// In ar, this message translates to:
  /// **'رقم المحمول يجب أن يتكون من 11 رقمًا'**
  String get mobileNumberMustContainDigits44b7be;

  /// No description provided for @phoneNumber211cce.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف'**
  String get phoneNumber211cce;

  /// No description provided for @phoneNumber0a630f.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف *'**
  String get phoneNumber0a630f;

  /// No description provided for @thisPhoneNumberIsAlreadyAssigned1469ea.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف مسجل بالفعل لعضو آخر'**
  String get thisPhoneNumberIsAlreadyAssigned1469ea;

  /// No description provided for @thisPhoneNumberBelongsToAnother535f16.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف مسجل بالفعل لعضو آخر. استخدم رقمًا مختلفًا.'**
  String get thisPhoneNumberBelongsToAnother535f16;

  /// No description provided for @phoneNumberIsRequirede9030f.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف مطلوب'**
  String get phoneNumberIsRequirede9030f;

  /// No description provided for @phoneNumberMustContainDigitsOnlyfdac82.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف يجب أن يحتوي على أرقام فقط'**
  String get phoneNumberMustContainDigitsOnlyfdac82;

  /// No description provided for @previouslySavedNumberAValidNumbera6f366.
  ///
  /// In ar, this message translates to:
  /// **'رقم محفوظ قديمًا؛ يلزم رقم صحيح عند تغييره'**
  String get previouslySavedNumberAValidNumbera6f366;

  /// No description provided for @digitEgyptianMobileNumber60b6aa.
  ///
  /// In ar, this message translates to:
  /// **'رقم محمول مصري من 11 رقمًا'**
  String get digitEgyptianMobileNumber60b6aa;

  /// No description provided for @qrCode6a4cd5.
  ///
  /// In ar, this message translates to:
  /// **'رمز QR'**
  String get qrCode6a4cd5;

  /// No description provided for @unknownQrCodeOrNoMatching0bbdfe.
  ///
  /// In ar, this message translates to:
  /// **'رمز QR غير معروف أو غير مرتبط بعضو. تأكد أن الرمز يحتوي TOPGYM:<معرّف العضو>.'**
  String get unknownQrCodeOrNoMatching0bbdfe;

  /// No description provided for @memberQr462e6c.
  ///
  /// In ar, this message translates to:
  /// **'رمز العضو'**
  String get memberQr462e6c;

  /// No description provided for @membershipCode9549f2.
  ///
  /// In ar, this message translates to:
  /// **'رمز العضوية'**
  String get membershipCode9549f2;

  /// No description provided for @memberCodeQrc4a758.
  ///
  /// In ar, this message translates to:
  /// **'رمز العضوية / QR'**
  String get memberCodeQrc4a758;

  /// No description provided for @useCorrectionToChangeMembershipDetailsd44362.
  ///
  /// In ar, this message translates to:
  /// **'زر التصحيح يتيح تعديل بيانات الاشتراك بسبب موثّق؛ تاريخ الانتهاء والإجماليات تُحسب تلقائيًا. تغيير الكتالوج لا يعيد تسعير هذا الاشتراك.'**
  String get useCorrectionToChangeMembershipDetailsd44362;

  /// No description provided for @todaySVisits91d82b.
  ///
  /// In ar, this message translates to:
  /// **'زيارات اليوم'**
  String get todaySVisits91d82b;

  /// No description provided for @uniqueVisitsdef6f9.
  ///
  /// In ar, this message translates to:
  /// **'زيارات فريدة'**
  String get uniqueVisitsdef6f9;

  /// No description provided for @active939bb4.
  ///
  /// In ar, this message translates to:
  /// **'ساري'**
  String get active939bb4;

  /// No description provided for @membershipCancellationReason3cae4e.
  ///
  /// In ar, this message translates to:
  /// **'سبب إلغاء الاشتراك'**
  String get membershipCancellationReason3cae4e;

  /// No description provided for @reasonForCancellingTheFreezeAndf79e49.
  ///
  /// In ar, this message translates to:
  /// **'سبب إلغاء التجميد وإعادة الفرصة'**
  String get reasonForCancellingTheFreezeAndf79e49;

  /// No description provided for @cancellationReason271557.
  ///
  /// In ar, this message translates to:
  /// **'سبب الإلغاء *'**
  String get cancellationReason271557;

  /// No description provided for @overrideReasonad3296.
  ///
  /// In ar, this message translates to:
  /// **'سبب الاستثناء'**
  String get overrideReasonad3296;

  /// No description provided for @overrideReasonRequired44eca5.
  ///
  /// In ar, this message translates to:
  /// **'سبب الاستثناء (مطلوب)'**
  String get overrideReasonRequired44eca5;

  /// No description provided for @correctionReason630b4c.
  ///
  /// In ar, this message translates to:
  /// **'سبب التصحيح *'**
  String get correctionReason630b4c;

  /// No description provided for @correctionReasonIsRequiredd23f87.
  ///
  /// In ar, this message translates to:
  /// **'سبب التصحيح مطلوب'**
  String get correctionReasonIsRequiredd23f87;

  /// No description provided for @aMembershipCorrectionReasonIsRequired7931b8.
  ///
  /// In ar, this message translates to:
  /// **'سبب تصحيح الاشتراك مطلوب.'**
  String get aMembershipCorrectionReasonIsRequired7931b8;

  /// No description provided for @reasonForCorrectingCodeRegistrationDatef51b58.
  ///
  /// In ar, this message translates to:
  /// **'سبب تصحيح الكود / تاريخ التسجيل *'**
  String get reasonForCorrectingCodeRegistrationDatef51b58;

  /// No description provided for @aReasonForCorrectingTheCode10e062.
  ///
  /// In ar, this message translates to:
  /// **'سبب تصحيح الكود أو تاريخ التسجيل مطلوب.'**
  String get aReasonForCorrectingTheCode10e062;

  /// No description provided for @theMembershipWillBeRestoredWithoutb2d55d.
  ///
  /// In ar, this message translates to:
  /// **'ستُستعاد العضوية دون إنشاء دفعات جديدة أو تعديل السجل المالي.'**
  String get theMembershipWillBeRestoredWithoutb2d55d;

  /// No description provided for @unsavedMemberProfileChangesWillBeb3ab60.
  ///
  /// In ar, this message translates to:
  /// **'ستُفقد التغييرات غير المحفوظة في بيانات العضو.'**
  String get unsavedMemberProfileChangesWillBeb3ab60;

  /// No description provided for @attendanceHistory8cd9c6.
  ///
  /// In ar, this message translates to:
  /// **'سجل الحضور'**
  String get attendanceHistory8cd9c6;

  /// No description provided for @aServerReceiptConfirmsThatAn55d53f.
  ///
  /// In ar, this message translates to:
  /// **'سجل الخادم يثبت استلام العملية فقط ولا يثبت تطابق الجداول المركزية. تظل قاعدة البيانات محليًا ولا يبدأ الاتصال بالسحابة من هنا.'**
  String get aServerReceiptConfirmsThatAn55d53f;

  /// No description provided for @transactionHistory003826.
  ///
  /// In ar, this message translates to:
  /// **'سجل العمليات'**
  String get transactionHistory003826;

  /// No description provided for @actualRecordsCurrentBranchPrintAll0fd9ee.
  ///
  /// In ar, this message translates to:
  /// **'سجلات فعلية · نطاق الفرع الحالي · طباعة جميع النتائج المطابقة'**
  String get actualRecordsCurrentBranchPrintAll0fd9ee;

  /// No description provided for @signInToContinueToLogic26e5d4.
  ///
  /// In ar, this message translates to:
  /// **'سجّل الدخول للمتابعة إلى Logic Fit.'**
  String get signInToContinueToLogic26e5d4;

  /// No description provided for @price0d11b6.
  ///
  /// In ar, this message translates to:
  /// **'سعر'**
  String get price0d11b6;

  /// No description provided for @missingPriceb3650d.
  ///
  /// In ar, this message translates to:
  /// **'سعر ناقص'**
  String get missingPriceb3650d;

  /// No description provided for @yearMonthDay3278ea.
  ///
  /// In ar, this message translates to:
  /// **'سنة / شهر / يوم'**
  String get yearMonthDay3278ea;

  /// No description provided for @annual019ca7.
  ///
  /// In ar, this message translates to:
  /// **'سنوي'**
  String get annual019ca7;

  /// No description provided for @paymentHistoryWillRemainUnchangeddd2cca.
  ///
  /// In ar, this message translates to:
  /// **'سيبقى سجل المدفوعات محفوظًا دون تغيير.'**
  String get paymentHistoryWillRemainUnchangeddd2cca;

  /// No description provided for @theMemberWillBeHiddenFrom219d5a.
  ///
  /// In ar, this message translates to:
  /// **'سيختفي العضو من القائمة، مع الاحتفاظ باشتراكاته ومدفوعاته وحضوره وإمكانية استعادته من المحذوفين.'**
  String get theMemberWillBeHiddenFrom219d5a;

  /// No description provided for @women73bf44.
  ///
  /// In ar, this message translates to:
  /// **'سيدات'**
  String get women73bf44;

  /// No description provided for @attendanceWillAppearHereAfterThe3d6714.
  ///
  /// In ar, this message translates to:
  /// **'سيظهر سجل الحضور هنا بعد تسجيل أول زيارة.'**
  String get attendanceWillAppearHereAfterThe3d6714;

  /// No description provided for @theMemberWillReturnToThe40ed7c.
  ///
  /// In ar, this message translates to:
  /// **'سيعود العضو إلى قائمة الأعضاء النشطين، مع الحفاظ على سجله السابق.'**
  String get theMemberWillReturnToThe40ed7c;

  /// No description provided for @theActiveFreezeWillEndTodaybe7b27.
  ///
  /// In ar, this message translates to:
  /// **'سينتهي التجميد النشط من اليوم، وستبقى فرصة التجميد محتسبة.'**
  String get theActiveFreezeWillEndTodaybe7b27;

  /// No description provided for @theFreezeWillRunFromTo7d5fc6.
  ///
  /// In ar, this message translates to:
  /// **'سيُسجل التجميد من {arg0} إلى {arg1}. لن يتغير تاريخ انتهاء الاشتراك، وستبقى {arg2} فرصة قبل هذا التجميد.'**
  String theFreezeWillRunFromTo7d5fc6(String arg0, String arg1, String arg2);

  /// No description provided for @operationalAccessToWillStopHistorical5a96e9.
  ///
  /// In ar, this message translates to:
  /// **'سيُوقف الوصول التشغيلي إلى «{arg0}»، مع الاحتفاظ بسجلاته التاريخية.'**
  String operationalAccessToWillStopHistorical5a96e9(String arg0);

  /// No description provided for @startupScreenca5c36.
  ///
  /// In ar, this message translates to:
  /// **'شاشة البداية'**
  String get startupScreenca5c36;

  /// No description provided for @includesTheFinalDay0d1763.
  ///
  /// In ar, this message translates to:
  /// **'شامل لليوم الأخير'**
  String get includesTheFinalDay0d1763;

  /// No description provided for @calendarMonth8cf648.
  ///
  /// In ar, this message translates to:
  /// **'شهر تقويمي'**
  String get calendarMonth8cf648;

  /// No description provided for @monthly564ef2.
  ///
  /// In ar, this message translates to:
  /// **'شهري'**
  String get monthly564ef2;

  /// No description provided for @netCollectionsb2baaa.
  ///
  /// In ar, this message translates to:
  /// **'صافي التحصيل'**
  String get netCollectionsb2baaa;

  /// No description provided for @netPaidLatestMembership7068c6.
  ///
  /// In ar, this message translates to:
  /// **'صافي المدفوع — آخر اشتراك'**
  String get netPaidLatestMembership7068c6;

  /// No description provided for @netReceiptsByDayee276e.
  ///
  /// In ar, this message translates to:
  /// **'صافي المقبوضات حسب اليوم'**
  String get netReceiptsByDayee276e;

  /// No description provided for @netToday38f844.
  ///
  /// In ar, this message translates to:
  /// **'صافي اليوم'**
  String get netToday38f844;

  /// No description provided for @todaySNetCollections5ff3c4.
  ///
  /// In ar, this message translates to:
  /// **'صافي تحصيل اليوم'**
  String get todaySNetCollections5ff3c4;

  /// No description provided for @validAsOfTodayf802eb.
  ///
  /// In ar, this message translates to:
  /// **'صالحة وفق تاريخ اليوم'**
  String get validAsOfTodayf802eb;

  /// No description provided for @valid911d3d.
  ///
  /// In ar, this message translates to:
  /// **'صحيح'**
  String get valid911d3d;

  /// No description provided for @zeroDoesNotCreateAPayment2062c7.
  ///
  /// In ar, this message translates to:
  /// **'صفر لا يسجل دفعة'**
  String get zeroDoesNotCreateAPayment2062c7;

  /// No description provided for @rowsPerPagecb1ce0.
  ///
  /// In ar, this message translates to:
  /// **'صفوف في الصفحة'**
  String get rowsPerPagecb1ce0;

  /// No description provided for @staffAccessToThisBranch53cc6c.
  ///
  /// In ar, this message translates to:
  /// **'صلاحيات الموظفين لهذا الفرع'**
  String get staffAccessToThisBranch53cc6c;

  /// No description provided for @deviceLocalImageUpToMb3dd7b3.
  ///
  /// In ar, this message translates to:
  /// **'صورة محفوظة على هذا الجهاز فقط، بحد أقصى 6 ميجابايت.'**
  String get deviceLocalImageUpToMb3dd7b3;

  /// No description provided for @withinTheCurrentAlertWindow5fd2a2.
  ///
  /// In ar, this message translates to:
  /// **'ضمن فترة التنبيه الحالية'**
  String get withinTheCurrentAlertWindow5fd2a2;

  /// No description provided for @printa37bb6.
  ///
  /// In ar, this message translates to:
  /// **'طباعة'**
  String get printa37bb6;

  /// No description provided for @printPdf9eff1c.
  ///
  /// In ar, this message translates to:
  /// **'طباعة / PDF'**
  String get printPdf9eff1c;

  /// No description provided for @printQrb3611c.
  ///
  /// In ar, this message translates to:
  /// **'طباعة QR'**
  String get printQrb3611c;

  /// No description provided for @printReceipt15f05c.
  ///
  /// In ar, this message translates to:
  /// **'طباعة الإيصال'**
  String get printReceipt15f05c;

  /// No description provided for @printMembershipb89a96.
  ///
  /// In ar, this message translates to:
  /// **'طباعة الاشتراك'**
  String get printMembershipb89a96;

  /// No description provided for @calculationMethode86eeb.
  ///
  /// In ar, this message translates to:
  /// **'طريقة الاحتساب'**
  String get calculationMethode86eeb;

  /// No description provided for @paymentMethodc37662.
  ///
  /// In ar, this message translates to:
  /// **'طريقة الدفع'**
  String get paymentMethodc37662;

  /// No description provided for @paymentMethod8f5474.
  ///
  /// In ar, this message translates to:
  /// **'طريقة الدفع *'**
  String get paymentMethod8f5474;

  /// No description provided for @warmIvoryfe77de.
  ///
  /// In ar, this message translates to:
  /// **'عاجي دافئ'**
  String get warmIvoryfe77de;

  /// No description provided for @recordedVisitsabcb07.
  ///
  /// In ar, this message translates to:
  /// **'عدد الزيارات المسجلة'**
  String get recordedVisitsabcb07;

  /// No description provided for @rowsPerPage702170.
  ///
  /// In ar, this message translates to:
  /// **'عدد الصفوف'**
  String get rowsPerPage702170;

  /// No description provided for @results9d4e16.
  ///
  /// In ar, this message translates to:
  /// **'عدد النتائج: {arg0}{arg1}'**
  String results9d4e16(String arg0, String arg1);

  /// No description provided for @adjustTheSearchOrFiltersceddcb.
  ///
  /// In ar, this message translates to:
  /// **'عدّل البحث أو عامل التصفية.'**
  String get adjustTheSearchOrFiltersceddcb;

  /// No description provided for @showingOfMembersbec703.
  ///
  /// In ar, this message translates to:
  /// **'عرض {arg0}–{arg1} من {arg2} عضو'**
  String showingOfMembersbec703(String arg0, String arg1, String arg2);

  /// No description provided for @viewPackageDetails903b9b.
  ///
  /// In ar, this message translates to:
  /// **'عرض تفاصيل الباقة'**
  String get viewPackageDetails903b9b;

  /// No description provided for @viewPriceDetailscfae11.
  ///
  /// In ar, this message translates to:
  /// **'عرض تفاصيل السعر'**
  String get viewPriceDetailscfae11;

  /// No description provided for @viewMemberDetails693118.
  ///
  /// In ar, this message translates to:
  /// **'عرض تفاصيل العضو'**
  String get viewMemberDetails693118;

  /// No description provided for @viewMembershipTypeDetailsd77099.
  ///
  /// In ar, this message translates to:
  /// **'عرض تفاصيل نوع العضوية'**
  String get viewMembershipTypeDetailsd77099;

  /// No description provided for @viewQrCode2fc999.
  ///
  /// In ar, this message translates to:
  /// **'عرض رمز QR'**
  String get viewQrCode2fc999;

  /// No description provided for @viewMemberTransactionHistory2e1273.
  ///
  /// In ar, this message translates to:
  /// **'عرض سجل العضو والمعاملات'**
  String get viewMemberTransactionHistory2e1273;

  /// No description provided for @membere010be.
  ///
  /// In ar, this message translates to:
  /// **'عضو {arg0}'**
  String membere010be(String arg0);

  /// No description provided for @unknownMemberff475f.
  ///
  /// In ar, this message translates to:
  /// **'عضو غير معروف'**
  String get unknownMemberff475f;

  /// No description provided for @activeMembershipsdbe2a8.
  ///
  /// In ar, this message translates to:
  /// **'عضويات سارية'**
  String get activeMembershipsdbe2a8;

  /// No description provided for @membershipsExpiringSoon4f58da.
  ///
  /// In ar, this message translates to:
  /// **'عضويات قاربت على الانتهاء'**
  String get membershipsExpiringSoon4f58da;

  /// No description provided for @operationsRequiringReviewf88af6.
  ///
  /// In ar, this message translates to:
  /// **'عمليات تحتاج مراجعة: {arg0}'**
  String operationsRequiringReviewf88af6(String arg0);

  /// No description provided for @pendingOperations9d38e1.
  ///
  /// In ar, this message translates to:
  /// **'عمليات معلقة'**
  String get pendingOperations9d38e1;

  /// No description provided for @pendingOperationse3982b.
  ///
  /// In ar, this message translates to:
  /// **'عمليات معلقة ({arg0})'**
  String pendingOperationse3982b(String arg0);

  /// No description provided for @pendingOperations8000a8.
  ///
  /// In ar, this message translates to:
  /// **'عمليات معلقة: {arg0}'**
  String pendingOperations8000a8(String arg0);

  /// No description provided for @primary1e7603.
  ///
  /// In ar, this message translates to:
  /// **'عنصر أساسي'**
  String get primary1e7603;

  /// No description provided for @secondary68604c.
  ///
  /// In ar, this message translates to:
  /// **'عنصر ثانوي'**
  String get secondary68604c;

  /// No description provided for @reversedOn272cc0.
  ///
  /// In ar, this message translates to:
  /// **'عُكست في {arg0}'**
  String reversedOn272cc0(String arg0);

  /// No description provided for @invalided30af.
  ///
  /// In ar, this message translates to:
  /// **'غير صالح'**
  String get invalided30af;

  /// No description provided for @unavailablee0578d.
  ///
  /// In ar, this message translates to:
  /// **'غير متاح'**
  String get unavailablee0578d;

  /// No description provided for @notSpecifiedb2c702.
  ///
  /// In ar, this message translates to:
  /// **'غير محدد'**
  String get notSpecifiedb2c702;

  /// No description provided for @notRecorded217215.
  ///
  /// In ar, this message translates to:
  /// **'غير مسجل'**
  String get notRecorded217215;

  /// No description provided for @youAreNotAuthorizedToRead303978.
  ///
  /// In ar, this message translates to:
  /// **'غير مصرح بقراءة تقارير موظف آخر.'**
  String get youAreNotAuthorizedToRead303978;

  /// No description provided for @unclassified3c6aa5.
  ///
  /// In ar, this message translates to:
  /// **'غير مصنف'**
  String get unclassified3c6aa5;

  /// No description provided for @notConfigured09498f.
  ///
  /// In ar, this message translates to:
  /// **'غير مهيأ'**
  String get notConfigured09498f;

  /// No description provided for @light1dccac.
  ///
  /// In ar, this message translates to:
  /// **'فاتح'**
  String get light1dccac;

  /// No description provided for @invalidDateRangeOrPaginationbc1b2b.
  ///
  /// In ar, this message translates to:
  /// **'فترة أو ترقيم صفحات غير صالح.'**
  String get invalidDateRangeOrPaginationbc1b2b;

  /// No description provided for @customPeriod7f6599.
  ///
  /// In ar, this message translates to:
  /// **'فترة مخصصة'**
  String get customPeriod7f6599;

  /// No description provided for @softCharcoal3e85c8.
  ///
  /// In ar, this message translates to:
  /// **'فحمي ناعم'**
  String get softCharcoal3e85c8;

  /// No description provided for @lifetimeFreezeAllowance63c72c.
  ///
  /// In ar, this message translates to:
  /// **'فرص التجميد اللاحية'**
  String get lifetimeFreezeAllowance63c72c;

  /// No description provided for @lifetimeAllowance63bc4c.
  ///
  /// In ar, this message translates to:
  /// **'فرص مدى الحياة'**
  String get lifetimeAllowance63bc4c;

  /// No description provided for @uniqueCorrectingItDoesNotChange9b014a.
  ///
  /// In ar, this message translates to:
  /// **'فريد؛ تصحيحه لا يغيّر UUID أو رمز QR'**
  String get uniqueCorrectingItDoesNotChange9b014a;

  /// No description provided for @invalidReportFilterf3eaad.
  ///
  /// In ar, this message translates to:
  /// **'فلتر التقرير غير صالح.'**
  String get invalidReportFilterf3eaad;

  /// No description provided for @upcoming7d08ec.
  ///
  /// In ar, this message translates to:
  /// **'قادم'**
  String get upcoming7d08ec;

  /// No description provided for @usbReaderManualInput3af373.
  ///
  /// In ar, this message translates to:
  /// **'قارئ USB / إدخال يدوي'**
  String get usbReaderManualInput3af373;

  /// No description provided for @expiringSoon64a41a.
  ///
  /// In ar, this message translates to:
  /// **'قارب الانتهاء'**
  String get expiringSoon64a41a;

  /// No description provided for @expiringSoon0795b5.
  ///
  /// In ar, this message translates to:
  /// **'قاربو الانتهاء'**
  String get expiringSoon0795b5;

  /// No description provided for @expiringSoon26a4c9.
  ///
  /// In ar, this message translates to:
  /// **'قاربوا الانتهاء'**
  String get expiringSoon26a4c9;

  /// No description provided for @loadingTheLatestDataAvailableTo668024.
  ///
  /// In ar, this message translates to:
  /// **'قراءة أحدث البيانات المتاحة للحساب المصرّح به.'**
  String get loadingTheLatestDataAvailableTo668024;

  /// No description provided for @readCodeaa0793.
  ///
  /// In ar, this message translates to:
  /// **'قراءة الرمز'**
  String get readCodeaa0793;

  /// No description provided for @fromSavedPaymentsRefundsAndAdjustments413178.
  ///
  /// In ar, this message translates to:
  /// **'قراءة من سجل الدفعات والاستردادات والتسويات المحفوظة'**
  String get fromSavedPaymentsRefundsAndAdjustments413178;

  /// No description provided for @brandAppearancePresetsfa8694.
  ///
  /// In ar, this message translates to:
  /// **'قوالب الهوية والمظهر'**
  String get brandAppearancePresetsfa8694;

  /// No description provided for @subscriptionValueByDurationc621d6.
  ///
  /// In ar, this message translates to:
  /// **'قيمة الاشتراكات حسب المدة'**
  String get subscriptionValueByDurationc621d6;

  /// No description provided for @subscriptionValueByPackage6442a7.
  ///
  /// In ar, this message translates to:
  /// **'قيمة الاشتراكات لكل باقة'**
  String get subscriptionValueByPackage6442a7;

  /// No description provided for @salesValuedae06b.
  ///
  /// In ar, this message translates to:
  /// **'قيمة البيع'**
  String get salesValuedae06b;

  /// No description provided for @discountValuef8b823.
  ///
  /// In ar, this message translates to:
  /// **'قيمة الخصم (%)'**
  String get discountValuef8b823;

  /// No description provided for @discountValueEgp2f7898.
  ///
  /// In ar, this message translates to:
  /// **'قيمة الخصم (جنيه)'**
  String get discountValueEgp2f7898;

  /// No description provided for @savedDiscountValue0630a5.
  ///
  /// In ar, this message translates to:
  /// **'قيمة الخصم المحفوظة'**
  String get savedDiscountValue0630a5;

  /// No description provided for @invalidValuecd079d.
  ///
  /// In ar, this message translates to:
  /// **'قيمة غير صالحة'**
  String get invalidValuecd079d;

  /// No description provided for @membershipCatalog10ccd4.
  ///
  /// In ar, this message translates to:
  /// **'كتالوج الاشتراكات'**
  String get membershipCatalog10ccd4;

  /// No description provided for @displayDensity54b4ce.
  ///
  /// In ar, this message translates to:
  /// **'كثافة العرض'**
  String get displayDensity54b4ce;

  /// No description provided for @deepNavy1a0fc0.
  ///
  /// In ar, this message translates to:
  /// **'كحلي داكن'**
  String get deepNavy1a0fc0;

  /// No description provided for @allSectionsdec9dc.
  ///
  /// In ar, this message translates to:
  /// **'كل الأقسام'**
  String get allSectionsdec9dc;

  /// No description provided for @allPackagesc52f37.
  ///
  /// In ar, this message translates to:
  /// **'كل الباقات'**
  String get allPackagesc52f37;

  /// No description provided for @allDatesa214cd.
  ///
  /// In ar, this message translates to:
  /// **'كل التواريخ'**
  String get allDatesa214cd;

  /// No description provided for @allStatuses8029f6.
  ///
  /// In ar, this message translates to:
  /// **'كل الحالات'**
  String get allStatuses8029f6;

  /// No description provided for @allHistory242aae.
  ///
  /// In ar, this message translates to:
  /// **'كل السجل'**
  String get allHistory242aae;

  /// No description provided for @allDurationse3fb59.
  ///
  /// In ar, this message translates to:
  /// **'كل المدد'**
  String get allDurationse3fb59;

  /// No description provided for @password7ba22c.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور'**
  String get password7ba22c;

  /// No description provided for @passwordIsRequired0f7b7b.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور مطلوبة'**
  String get passwordIsRequired0f7b7b;

  /// No description provided for @memberCode94741d.
  ///
  /// In ar, this message translates to:
  /// **'كود العضو'**
  String get memberCode94741d;

  /// No description provided for @membershipCodee04b7d.
  ///
  /// In ar, this message translates to:
  /// **'كود العضوية'**
  String get membershipCodee04b7d;

  /// No description provided for @thisMembershipCodeIsAlreadyIn8c7529.
  ///
  /// In ar, this message translates to:
  /// **'كود العضوية مستخدم بالفعل.'**
  String get thisMembershipCodeIsAlreadyIn8c7529;

  /// No description provided for @thisMembershipCodeIsAlreadyIn7ac213.
  ///
  /// In ar, this message translates to:
  /// **'كود العضوية مستخدم بالفعل. حدّث الصفحة وأعد المحاولة.'**
  String get thisMembershipCodeIsAlreadyIn7ac213;

  /// No description provided for @membershipCodeIsRequiredada2bf.
  ///
  /// In ar, this message translates to:
  /// **'كود العضوية مطلوب'**
  String get membershipCodeIsRequiredada2bf;

  /// No description provided for @branchCodeae8127.
  ///
  /// In ar, this message translates to:
  /// **'كود الفرع'**
  String get branchCodeae8127;

  /// No description provided for @branchCode86a30b.
  ///
  /// In ar, this message translates to:
  /// **'كود الفرع: {arg0}'**
  String branchCode86a30b(String arg0);

  /// No description provided for @branchCodeCannotBeChanged6c2d7e.
  ///
  /// In ar, this message translates to:
  /// **'كود الفرع: {arg0} · غير قابل للتعديل'**
  String branchCodeCannotBeChanged6c2d7e(String arg0);

  /// No description provided for @permanentCodeSetAtRegistration10927c.
  ///
  /// In ar, this message translates to:
  /// **'كود ثابت لا يتغير بعد التسجيل'**
  String get permanentCodeSetAtRegistration10927c;

  /// No description provided for @youDoNotHavePermissionTod4be27.
  ///
  /// In ar, this message translates to:
  /// **'لا تملك الصلاحية اللازمة لتسجيل هذه الدفعة أو الخصم.'**
  String get youDoNotHavePermissionTod4be27;

  /// No description provided for @youDoNotHavePermissionTo8d5ec0.
  ///
  /// In ar, this message translates to:
  /// **'لا تملك صلاحية تجديد العضوية'**
  String get youDoNotHavePermissionTo8d5ec0;

  /// No description provided for @youDoNotHavePermissionTo4b5487.
  ///
  /// In ar, this message translates to:
  /// **'لا تملك صلاحية تجميد العضوية'**
  String get youDoNotHavePermissionTo4b5487;

  /// No description provided for @noOutstandingBalancesbd2d7e.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أرصدة مستحقة.'**
  String get noOutstandingBalancesbd2d7e;

  /// No description provided for @noApprovedOverrideReasonsAreAvailableff7a83.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أسباب استثناء معتمدة في الإعدادات المحلية.'**
  String get noApprovedOverrideReasonsAreAvailableff7a83;

  /// No description provided for @noMatchingMembershipTypes3c090a.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أنواع عضوية مطابقة.'**
  String get noMatchingMembershipTypes3c090a;

  /// No description provided for @noMatchingPackagesa2c8f9.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد باقات مطابقة.'**
  String get noMatchingPackagesa2c8f9;

  /// No description provided for @noDataForThisPeriod2644da.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد بيانات في الفترة'**
  String get noDataForThisPeriod2644da;

  /// No description provided for @noRecentRenewals1ebfdc.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تجديدات حديثة.'**
  String get noRecentRenewals1ebfdc;

  /// No description provided for @noRenewalsInThisPeriod8721ee.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تجديدات خلال الفترة.'**
  String get noRenewalsInThisPeriod8721ee;

  /// No description provided for @noFinancialTransactionsForThisMemberbe6e7e.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد حركات مالية لهذا العضو.'**
  String get noFinancialTransactionsForThisMemberbe6e7e;

  /// No description provided for @noFinancialTransactionsRecordedd5b8dc.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد حركات مالية مسجلة.'**
  String get noFinancialTransactionsRecordedd5b8dc;

  /// No description provided for @noVisitsTodayefdcaf.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد زيارات اليوم'**
  String get noVisitsTodayefdcaf;

  /// No description provided for @noMatchingVisitsa4e40d.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد زيارات مطابقة'**
  String get noMatchingVisitsa4e40d;

  /// No description provided for @noMatchingVisitsToday415f8c.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد زيارات مطابقة اليوم'**
  String get noMatchingVisitsToday415f8c;

  /// No description provided for @noRecordsMatchTheseFilters205cf4.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد سجلات مطابقة للفلاتر.'**
  String get noRecordsMatchTheseFilters205cf4;

  /// No description provided for @noMatchingRecordsCheckActivePackages5990c4.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد سجلات مطابقة. تحقّق من الباقات والمدد النشطة.'**
  String get noMatchingRecordsCheckActivePackages5990c4;

  /// No description provided for @noMembershipsExpireWithinDays7d3258.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد عضويات تنتهي خلال {arg0} يومًا.'**
  String noMembershipsExpireWithinDays7d3258(String arg0);

  /// No description provided for @noActiveMembershipToFreezef9b9dc.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد عضوية نشطة للتجميد'**
  String get noActiveMembershipToFreezef9b9dc;

  /// No description provided for @noBranchesAreAvailableToThis1bbdbf.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد فروع متاحة لهذا الحساب.'**
  String get noBranchesAreAvailableToThis1bbdbf;

  /// No description provided for @noActiveBranchesAreAvailableTo4b8600.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد فروع نشطة متاحة لهذا الحساب. راجع مالك النظام.'**
  String get noActiveBranchesAreAvailableTo4b8600;

  /// No description provided for @noOrganizationIsLinkedToThise74bb0.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد مؤسسة مرتبطة بهذا الحساب'**
  String get noOrganizationIsLinkedToThise74bb0;

  /// No description provided for @noRecentCollectionsc978e5.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد مقبوضات حديثة.'**
  String get noRecentCollectionsc978e5;

  /// No description provided for @noCollectionsInThisPeriodbd900f.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد مقبوضات خلال الفترة.'**
  String get noCollectionsInThisPeriodbd900f;

  /// No description provided for @noNotes6401ab.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد ملاحظات'**
  String get noNotes6401ab;

  /// No description provided for @noResults02c3f5.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد نتائج'**
  String get noResults02c3f5;

  /// No description provided for @noMatchingMemberIsAvailableWithin317266.
  ///
  /// In ar, this message translates to:
  /// **'لا يظهر عضو مطابق في البيانات المسموح لهذا الحساب بقراءتها.'**
  String get noMatchingMemberIsAvailableWithin317266;

  /// No description provided for @inactiveBranchesCannotBeModified046c6b.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن إجراء تغييرات على فرع موقوف.'**
  String get inactiveBranchesCannotBeModified046c6b;

  /// No description provided for @archivedMembersCannotCheckInd1d8a9.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن تسجيل حضور لعضو مؤرشف.'**
  String get archivedMembersCannotCheckInd1d8a9;

  /// No description provided for @archivedMembersCannotBeEditedRestore4d1e43.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن تعديل عضو مؤرشف. استعد العضو أولًا.'**
  String get archivedMembersCannotBeEditedRestore4d1e43;

  /// No description provided for @youDoNotHaveAccessToe3a492.
  ///
  /// In ar, this message translates to:
  /// **'لا يملك المستخدم صلاحية الوصول إلى هذا الفرع.'**
  String get youDoNotHaveAccessToe3a492;

  /// No description provided for @none87e8e1.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد'**
  String get none87e8e1;

  /// No description provided for @noMembersYet0302a9.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد أعضاء'**
  String get noMembersYet0302a9;

  /// No description provided for @selfRegistrationIsUnavailableAnAdministrator51c011.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد إنشاء حساب ذاتي. يضيف مسؤول النظام المالك وصلاحيات المؤسسة خارج هذا التطبيق.'**
  String get selfRegistrationIsUnavailableAnAdministrator51c011;

  /// No description provided for @thisMemberHasNoCurrentOr61883d.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اشتراك حالي أو سجل اشتراكات لهذا العضو.'**
  String get thisMemberHasNoCurrentOr61883d;

  /// No description provided for @noActiveMembership3dfb15.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اشتراك سارٍ'**
  String get noActiveMembership3dfb15;

  /// No description provided for @noMembershipIsAvailableForA12f63c.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اشتراك لتسجيل دفعة عليه.'**
  String get noMembershipIsAvailableForA12f63c;

  /// No description provided for @noSavedMembershipForThisMemberb89c22.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اشتراك محفوظ لهذا العضو.'**
  String get noSavedMembershipForThisMemberb89c22;

  /// No description provided for @noRecordedMembershipForThisMember035b48.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اشتراك مسجل لهذا العضو.'**
  String get noRecordedMembershipForThisMember035b48;

  /// No description provided for @thereIsNoActiveMembershipTo562bb6.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اشتراك نشط يمكن تجميده.'**
  String get thereIsNoActiveMembershipTo562bb6;

  /// No description provided for @noFreezeHistorya740cf.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد سجل تجميد'**
  String get noFreezeHistorya740cf;

  /// No description provided for @noPriceRecordedbb14b2.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد سعر مسجل'**
  String get noPriceRecordedbb14b2;

  /// No description provided for @noActivePriceExistsForThe1afa86.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد سعر نشط للباقة والمدة المختارتين.'**
  String get noActivePriceExistsForThe1afa86;

  /// No description provided for @noActivePriceExistsForThis9b9db8.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد سعر نشط للباقة ونوع العضوية المحددين. حدّث الأسعار ثم أعد المحاولة.'**
  String get noActivePriceExistsForThis9b9db8;

  /// No description provided for @noActivePriceForThisSelection717df9.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد سعر نشط لهذا الاختيار'**
  String get noActivePriceForThisSelection717df9;

  /// No description provided for @noActivePriceForThisSelection6e996e.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد سعر نشط لهذا الاختيار. راجع إدارة الباقات والأسعار.'**
  String get noActivePriceForThisSelection6e996e;

  /// No description provided for @noMembershipTypeHasAnActive4f30a3.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد نوع عضوية بسعر نشط لهذه الباقة'**
  String get noMembershipTypeHasAnActive4f30a3;

  /// No description provided for @noDescriptionHasBeenAddedTo9c9bb1.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد وصف مضاف لهذه الباقة.'**
  String get noDescriptionHasBeenAddedTo9c9bb1;

  /// No description provided for @applicationLanguage9a6e57.
  ///
  /// In ar, this message translates to:
  /// **'لغة التطبيق'**
  String get applicationLanguage9a6e57;

  /// No description provided for @savedMembershipSnapshotsWithoutRepricingFromc22fa6.
  ///
  /// In ar, this message translates to:
  /// **'لقطات الاشتراكات المحفوظة دون إعادة تسعيرها من الكتالوج الحالي'**
  String get savedMembershipSnapshotsWithoutRepricingFromc22fa6;

  /// No description provided for @monitoringOnlyThisScreenDoesNot2b955a.
  ///
  /// In ar, this message translates to:
  /// **'للمتابعة والتشخيص فقط؛ تظل البيانات محلية ولا يتم تغيير بيئة السحابة من هذا القسم.'**
  String get monitoringOnlyThisScreenDoesNot2b955a;

  /// No description provided for @notSynchronizedca2f9c.
  ///
  /// In ar, this message translates to:
  /// **'لم تتم المزامنة'**
  String get notSynchronizedca2f9c;

  /// No description provided for @noSuccessfulSyncHasBeenRecordedd3a517.
  ///
  /// In ar, this message translates to:
  /// **'لم تسجل مزامنة ناجحة بعد.'**
  String get noSuccessfulSyncHasBeenRecordedd3a517;

  /// No description provided for @noSuccessfulSyncHasReachedThis03e2aa.
  ///
  /// In ar, this message translates to:
  /// **'لم تصل مزامنة ناجحة بعد لهذا الحساب.'**
  String get noSuccessfulSyncHasReachedThis03e2aa;

  /// No description provided for @noPrinterSelected63e09a.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم اختيار طابعة.'**
  String get noPrinterSelected63e09a;

  /// No description provided for @noMemberMatchesThisNamePhone3dcc21.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم العثور على عضو مطابق بالاسم أو الهاتف أو الكود.'**
  String get noMemberMatchesThisNamePhone3dcc21;

  /// No description provided for @noAvailableCameraFound38e74d.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم العثور على كاميرا متاحة.'**
  String get noAvailableCameraFound38e74d;

  /// No description provided for @noCameraFoundUseAUsba1c081.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم العثور على كاميرا. استخدم قارئ USB أو البحث اليدوي.'**
  String get noCameraFoundUseAUsba1c081;

  /// No description provided for @notCheckedOutYete4dcc5.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم تسجيل الخروج بعد'**
  String get notCheckedOutYete4dcc5;

  /// No description provided for @notSignedInToTheCloud30bb6e.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم تسجيل الدخول للسحابة.'**
  String get notSignedInToTheCloud30bb6e;

  /// No description provided for @noVisitToday82a5e3.
  ///
  /// In ar, this message translates to:
  /// **'لم يسجل اليوم'**
  String get noVisitToday82a5e3;

  /// No description provided for @theMemberRecordNoLongerExistsb912c7.
  ///
  /// In ar, this message translates to:
  /// **'لم يعد سجل العضو موجودًا. حدّث القائمة ثم حاول مرة أخرى.'**
  String get theMemberRecordNoLongerExistsb912c7;

  /// No description provided for @registrationWasNotSavedCheckThec2cd93.
  ///
  /// In ar, this message translates to:
  /// **'لم يُحفظ التسجيل. راجع البيانات أو الصلاحيات ثم أعد المحاولة.\n{arg0}'**
  String registrationWasNotSavedCheckThec2cd93(String arg0);

  /// No description provided for @noPaymentsWillBeRecreated3cd5f5.
  ///
  /// In ar, this message translates to:
  /// **'لن تتم إعادة إنشاء أي دفعات.'**
  String get noPaymentsWillBeRecreated3cd5f5;

  /// No description provided for @dashboard2d36ae.
  ///
  /// In ar, this message translates to:
  /// **'لوحة التحكم'**
  String get dashboard2d36ae;

  /// No description provided for @operationsDashboardaa1e3f.
  ///
  /// In ar, this message translates to:
  /// **'لوحة المراقبة والعمليات'**
  String get operationsDashboardaa1e3f;

  /// No description provided for @sidebarColor0cec4b.
  ///
  /// In ar, this message translates to:
  /// **'لون الشريط الجانبي'**
  String get sidebarColor0cec4b;

  /// No description provided for @topBarColor86a0ad.
  ///
  /// In ar, this message translates to:
  /// **'لون الشريط العلوي'**
  String get topBarColor86a0ad;

  /// No description provided for @youDoNotHavePermissionTob9df3d.
  ///
  /// In ar, this message translates to:
  /// **'ليس لديك صلاحية الاطلاع على هذا التقرير.'**
  String get youDoNotHavePermissionTob9df3d;

  /// No description provided for @youDoNotHavePermissionTo119831.
  ///
  /// In ar, this message translates to:
  /// **'ليس لديك صلاحية تعديل بيانات الأعضاء. راجع صلاحيات حساب الموظف.'**
  String get youDoNotHavePermissionTo119831;

  /// No description provided for @archived9742be.
  ///
  /// In ar, this message translates to:
  /// **'مؤرشف'**
  String get archived9742be;

  /// No description provided for @archived09783f.
  ///
  /// In ar, this message translates to:
  /// **'مؤرشفة'**
  String get archived09783f;

  /// No description provided for @currentMembershipStatusAcrossAllMembers5334f5.
  ///
  /// In ar, this message translates to:
  /// **'مؤشرات الحالة الحالية لجميع الأعضاء'**
  String get currentMembershipStatusAcrossAllMembers5334f5;

  /// No description provided for @activityMetrics8efb4f.
  ///
  /// In ar, this message translates to:
  /// **'مؤشرات النشاط'**
  String get activityMetrics8efb4f;

  /// No description provided for @stillInsideGym5f12fa.
  ///
  /// In ar, this message translates to:
  /// **'ما زال داخل الجيم'**
  String get stillInsideGym5f12fa;

  /// No description provided for @refundsf747ec.
  ///
  /// In ar, this message translates to:
  /// **'مبالغ مستردة'**
  String get refundsf747ec;

  /// No description provided for @fixedAmount98046a.
  ///
  /// In ar, this message translates to:
  /// **'مبلغ ثابت'**
  String get fixedAmount98046a;

  /// No description provided for @fixedAmountInEgp231a37.
  ///
  /// In ar, this message translates to:
  /// **'مبلغ ثابت بالجنيه'**
  String get fixedAmountInEgp231a37;

  /// No description provided for @newSubscriptionSales2c503c.
  ///
  /// In ar, this message translates to:
  /// **'مبيعات اشتراكات جديدة'**
  String get newSubscriptionSales2c503c;

  /// No description provided for @renewalSales0ddd48.
  ///
  /// In ar, this message translates to:
  /// **'مبيعات التجديدات'**
  String get renewalSales0ddd48;

  /// No description provided for @followUpb1f6bc.
  ///
  /// In ar, this message translates to:
  /// **'متابعة'**
  String get followUpb1f6bc;

  /// No description provided for @continueEditingde68b9.
  ///
  /// In ar, this message translates to:
  /// **'متابعة التعديل'**
  String get continueEditingde68b9;

  /// No description provided for @daysRemaining7cbaed.
  ///
  /// In ar, this message translates to:
  /// **'متبقي {arg0} يوم'**
  String daysRemaining7cbaed(String arg0);

  /// No description provided for @inactivebafc44.
  ///
  /// In ar, this message translates to:
  /// **'متوقف'**
  String get inactivebafc44;

  /// No description provided for @frozenf71313.
  ///
  /// In ar, this message translates to:
  /// **'مجمد'**
  String get frozenf71313;

  /// No description provided for @frozen415d68.
  ///
  /// In ar, this message translates to:
  /// **'مجمدة'**
  String get frozen415d68;

  /// No description provided for @frozen682415.
  ///
  /// In ar, this message translates to:
  /// **'مجمّدة'**
  String get frozen682415;

  /// No description provided for @deleted376db6.
  ///
  /// In ar, this message translates to:
  /// **'محذوف'**
  String get deleted376db6;

  /// No description provided for @recorded15f0f9.
  ///
  /// In ar, this message translates to:
  /// **'محفوظ'**
  String get recorded15f0f9;

  /// No description provided for @localdd7793.
  ///
  /// In ar, this message translates to:
  /// **'محلي'**
  String get localdd7793;

  /// No description provided for @localSyncNotConfigured612a72.
  ///
  /// In ar, this message translates to:
  /// **'محلي — المزامنة غير مهيأة'**
  String get localSyncNotConfigured612a72;

  /// No description provided for @subscriptionsAndRenewalsChartfdb7a9.
  ///
  /// In ar, this message translates to:
  /// **'مخطط الاشتراكات والتجديدات'**
  String get subscriptionsAndRenewalsChartfdb7a9;

  /// No description provided for @dailyAttendanceChart05073f.
  ///
  /// In ar, this message translates to:
  /// **'مخطط الحضور اليومي'**
  String get dailyAttendanceChart05073f;

  /// No description provided for @dailyNetCollectionsChart075393.
  ///
  /// In ar, this message translates to:
  /// **'مخطط صافي التحصيل اليومي'**
  String get dailyNetCollectionsChart075393;

  /// No description provided for @duration5f08c1.
  ///
  /// In ar, this message translates to:
  /// **'مدة'**
  String get duration5f08c1;

  /// No description provided for @paidad29ae.
  ///
  /// In ar, this message translates to:
  /// **'مدفوع'**
  String get paidad29ae;

  /// No description provided for @validPaymentsed5545.
  ///
  /// In ar, this message translates to:
  /// **'مدفوعات صالحة'**
  String get validPaymentsed5545;

  /// No description provided for @charge03cb19.
  ///
  /// In ar, this message translates to:
  /// **'مديونية'**
  String get charge03cb19;

  /// No description provided for @reviewResumeFreezef2457c.
  ///
  /// In ar, this message translates to:
  /// **'مراجعة / استئناف التجميد'**
  String get reviewResumeFreezef2457c;

  /// No description provided for @reviewFreezee73861.
  ///
  /// In ar, this message translates to:
  /// **'مراجعة التجميد'**
  String get reviewFreezee73861;

  /// No description provided for @reviewPaymentsRefundf12530.
  ///
  /// In ar, this message translates to:
  /// **'مراجعة المدفوعات / رد مبلغ'**
  String get reviewPaymentsRefundf12530;

  /// No description provided for @welcomeYourAccountPermissionsApplyToffb678.
  ///
  /// In ar, this message translates to:
  /// **'مرحبًا {arg0} — ستُطبّق صلاحيات حسابك على الفرع المحدد.'**
  String welcomeYourAccountPermissionsApplyToffb678(String arg0);

  /// No description provided for @comfortable924e7a.
  ///
  /// In ar, this message translates to:
  /// **'مريح'**
  String get comfortable924e7a;

  /// No description provided for @workspace81c6aa.
  ///
  /// In ar, this message translates to:
  /// **'مساحة العمل'**
  String get workspace81c6aa;

  /// No description provided for @future43c389.
  ///
  /// In ar, this message translates to:
  /// **'مستقبلي'**
  String get future43c389;

  /// No description provided for @membershipDocumente6d7eb.
  ///
  /// In ar, this message translates to:
  /// **'مستند العضوية'**
  String get membershipDocumente6d7eb;

  /// No description provided for @documentIssuedBy581636.
  ///
  /// In ar, this message translates to:
  /// **'مستند صادر من {arg0}'**
  String documentIssuedBy581636(String arg0);

  /// No description provided for @recorded68d77d.
  ///
  /// In ar, this message translates to:
  /// **'مسجل'**
  String get recorded68d77d;

  /// No description provided for @scanQrBarcode2d9d96.
  ///
  /// In ar, this message translates to:
  /// **'مسح QR / باركود'**
  String get scanQrBarcode2d9d96;

  /// No description provided for @scanAQrCodeOrSearchd2a65f.
  ///
  /// In ar, this message translates to:
  /// **'مسح QR أو البحث عن عضو'**
  String get scanAQrCodeOrSearchd2a65f;

  /// No description provided for @scanQrWithCamerae4ea88.
  ///
  /// In ar, this message translates to:
  /// **'مسح QR بالكاميرا'**
  String get scanQrWithCamerae4ea88;

  /// No description provided for @clearSearch2d8ed6.
  ///
  /// In ar, this message translates to:
  /// **'مسح البحث'**
  String get clearSearch2d8ed6;

  /// No description provided for @scanMemberCardf9b727.
  ///
  /// In ar, this message translates to:
  /// **'مسح بطاقة العضو'**
  String get scanMemberCardf9b727;

  /// No description provided for @compact388058.
  ///
  /// In ar, this message translates to:
  /// **'مضغوط'**
  String get compact388058;

  /// No description provided for @matchTopBarToSidebar93c0d0.
  ///
  /// In ar, this message translates to:
  /// **'مطابقة لون الشريط العلوي للشريط الجانبي'**
  String get matchTopBarToSidebar93c0d0;

  /// No description provided for @previewc1c472.
  ///
  /// In ar, this message translates to:
  /// **'معاينة {arg0}'**
  String previewc1c472(String arg0);

  /// No description provided for @preview9ed80b.
  ///
  /// In ar, this message translates to:
  /// **'معاينة · {arg0}'**
  String preview9ed80b(String arg0);

  /// No description provided for @buttonPreview07d9be.
  ///
  /// In ar, this message translates to:
  /// **'معاينة الأزرار'**
  String get buttonPreview07d9be;

  /// No description provided for @loginBackgroundPreview6bd0a6.
  ///
  /// In ar, this message translates to:
  /// **'معاينة خلفية تسجيل الدخول'**
  String get loginBackgroundPreview6bd0a6;

  /// No description provided for @membershipPrintPreview5d8939.
  ///
  /// In ar, this message translates to:
  /// **'معاينة طباعة الاشتراك'**
  String get membershipPrintPreview5d8939;

  /// No description provided for @livePreviewb0cb8e.
  ///
  /// In ar, this message translates to:
  /// **'معاينة مباشرة'**
  String get livePreviewb0cb8e;

  /// No description provided for @recordId386538.
  ///
  /// In ar, this message translates to:
  /// **'معرّف السجل'**
  String get recordId386538;

  /// No description provided for @reversedde4486.
  ///
  /// In ar, this message translates to:
  /// **'معكوس'**
  String get reversedde4486;

  /// No description provided for @clubInformationa779c6.
  ///
  /// In ar, this message translates to:
  /// **'معلومات النادي'**
  String get clubInformationa779c6;

  /// No description provided for @versionAndDeviceLocalConfigurationInformation912619.
  ///
  /// In ar, this message translates to:
  /// **'معلومات النسخة وإعدادات هذا الجهاز.'**
  String get versionAndDeviceLocalConfigurationInformation912619;

  /// No description provided for @informationabeb5f.
  ///
  /// In ar, this message translates to:
  /// **'معلومة'**
  String get informationabeb5f;

  /// No description provided for @openUntil143178.
  ///
  /// In ar, this message translates to:
  /// **'مفتوح حتى {arg0}'**
  String openUntil143178(String arg0);

  /// No description provided for @activea41566.
  ///
  /// In ar, this message translates to:
  /// **'مفعّل'**
  String get activea41566;

  /// No description provided for @notes480656.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات'**
  String get notes480656;

  /// No description provided for @notesOptional46e5ed.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات (اختياري)'**
  String get notesOptional46e5ed;

  /// No description provided for @membershipSummary255066.
  ///
  /// In ar, this message translates to:
  /// **'ملخص العضوية'**
  String get membershipSummary255066;

  /// No description provided for @dailyClubOperationsAndFinancialOverview6040b7.
  ///
  /// In ar, this message translates to:
  /// **'ملخص النادي اليومي ومتابعة المؤشرات التشغيلية والمالية'**
  String get dailyClubOperationsAndFinancialOverview6040b7;

  /// No description provided for @cancelled91b1e1.
  ///
  /// In ar, this message translates to:
  /// **'ملغي'**
  String get cancelled91b1e1;

  /// No description provided for @memberProfilesMembershipsAndFinancialHistorye154b2.
  ///
  /// In ar, this message translates to:
  /// **'ملفات الأعضاء والاشتراكات والسجل المالي'**
  String get memberProfilesMembershipsAndFinancialHistorye154b2;

  /// No description provided for @expireda6ed2a.
  ///
  /// In ar, this message translates to:
  /// **'منتهي'**
  String get expireda6ed2a;

  /// No description provided for @expired17a45a.
  ///
  /// In ar, this message translates to:
  /// **'منتهية'**
  String get expired17a45a;

  /// No description provided for @upToTwoDecimalPlacesea1e31.
  ///
  /// In ar, this message translates to:
  /// **'منزلتان عشريتان كحد أقصى'**
  String get upToTwoDecimalPlacesea1e31;

  /// No description provided for @configuredLiveConnectionUnconfirmed54fc8a.
  ///
  /// In ar, this message translates to:
  /// **'مهيأ— الاتصال اللحظي غير مؤكد'**
  String get configuredLiveConnectionUnconfirmed54fc8a;

  /// No description provided for @approvedDuringAMembershipFreezef3cc54.
  ///
  /// In ar, this message translates to:
  /// **'موافقة أثناء تجميد العضوية'**
  String get approvedDuringAMembershipFreezef3cc54;

  /// No description provided for @otherAdministrativeApproval0da4d1.
  ///
  /// In ar, this message translates to:
  /// **'موافقة إدارية أخرى'**
  String get otherAdministrativeApproval0da4d1;

  /// No description provided for @expiredMembershipApproval3a55d8.
  ///
  /// In ar, this message translates to:
  /// **'موافقة على عضوية منتهية'**
  String get expiredMembershipApproval3a55d8;

  /// No description provided for @staffMember510d61.
  ///
  /// In ar, this message translates to:
  /// **'موظف'**
  String get staffMember510d61;

  /// No description provided for @formerStaffMember197ae2.
  ///
  /// In ar, this message translates to:
  /// **'موظف سابق'**
  String get formerStaffMember197ae2;

  /// No description provided for @inactive499473.
  ///
  /// In ar, this message translates to:
  /// **'موقوف'**
  String get inactive499473;

  /// No description provided for @inactive5db7cc.
  ///
  /// In ar, this message translates to:
  /// **'موقوفة'**
  String get inactive5db7cc;

  /// No description provided for @mixed16bce1.
  ///
  /// In ar, this message translates to:
  /// **'ميكس'**
  String get mixed16bce1;

  /// No description provided for @success2eb748.
  ///
  /// In ar, this message translates to:
  /// **'نجاح'**
  String get success2eb748;

  /// No description provided for @percentage90227f.
  ///
  /// In ar, this message translates to:
  /// **'نسبة مئوية'**
  String get percentage90227f;

  /// No description provided for @active41b054.
  ///
  /// In ar, this message translates to:
  /// **'نشط'**
  String get active41b054;

  /// No description provided for @activeExpiringSoonab4a28.
  ///
  /// In ar, this message translates to:
  /// **'نشط — قارب على الانتهاء'**
  String get activeExpiringSoonab4a28;

  /// No description provided for @active6cf44b.
  ///
  /// In ar, this message translates to:
  /// **'نشطة'**
  String get active6cf44b;

  /// No description provided for @halfMonthd10b20.
  ///
  /// In ar, this message translates to:
  /// **'نصف شهر'**
  String get halfMonthd10b20;

  /// No description provided for @overview90a91c.
  ///
  /// In ar, this message translates to:
  /// **'نظرة عامة'**
  String get overview90a91c;

  /// No description provided for @cashbaaa80.
  ///
  /// In ar, this message translates to:
  /// **'نقدي'**
  String get cashbaaa80;

  /// No description provided for @freezeEnddda772.
  ///
  /// In ar, this message translates to:
  /// **'نهاية التجميد'**
  String get freezeEnddda772;

  /// No description provided for @membershipEnd72c160.
  ///
  /// In ar, this message translates to:
  /// **'نهاية العضوية'**
  String get membershipEnd72c160;

  /// No description provided for @periodEndd6d0b0.
  ///
  /// In ar, this message translates to:
  /// **'نهاية الفترة'**
  String get periodEndd6d0b0;

  /// No description provided for @adjustmentType82b170.
  ///
  /// In ar, this message translates to:
  /// **'نوع التسوية *'**
  String get adjustmentType82b170;

  /// No description provided for @checkoutTypede06f0.
  ///
  /// In ar, this message translates to:
  /// **'نوع الخروج'**
  String get checkoutTypede06f0;

  /// No description provided for @discountType4941cb.
  ///
  /// In ar, this message translates to:
  /// **'نوع الخصم'**
  String get discountType4941cb;

  /// No description provided for @recordTypef69b2d.
  ///
  /// In ar, this message translates to:
  /// **'نوع السجل'**
  String get recordTypef69b2d;

  /// No description provided for @membershipTypeba6625.
  ///
  /// In ar, this message translates to:
  /// **'نوع العضوية'**
  String get membershipTypeba6625;

  /// No description provided for @membershipType8a3489.
  ///
  /// In ar, this message translates to:
  /// **'نوع العضوية *'**
  String get membershipType8a3489;

  /// No description provided for @membershipTypeDurationb00f8f.
  ///
  /// In ar, this message translates to:
  /// **'نوع العضوية والمدة'**
  String get membershipTypeDurationb00f8f;

  /// No description provided for @contactPhone3175e2.
  ///
  /// In ar, this message translates to:
  /// **'هاتف التواصل'**
  String get contactPhone3175e2;

  /// No description provided for @contactPhoneOptionalad1ea5.
  ///
  /// In ar, this message translates to:
  /// **'هاتف التواصل (اختياري)'**
  String get contactPhoneOptionalad1ea5;

  /// No description provided for @thisFieldIsRequired4ec41f.
  ///
  /// In ar, this message translates to:
  /// **'هذا الحقل مطلوب'**
  String get thisFieldIsRequired4ec41f;

  /// No description provided for @thisMonthb75238.
  ///
  /// In ar, this message translates to:
  /// **'هذا الشهر'**
  String get thisMonthb75238;

  /// No description provided for @thisYear795ee8.
  ///
  /// In ar, this message translates to:
  /// **'هذه السنة'**
  String get thisYear795ee8;

  /// No description provided for @theseValuesAreReadOnlyUse112797.
  ///
  /// In ar, this message translates to:
  /// **'هذه القيم للقراءة فقط. استخدم إجراءات الدفع أو الاسترداد أو التسوية لتسجيل عملية مالية مدققة؛ لن يؤدي تعديل بيانات العضو إلى تغييرها.'**
  String get theseValuesAreReadOnlyUse112797;

  /// No description provided for @defaultAppearance94d85f.
  ///
  /// In ar, this message translates to:
  /// **'وضع المظهر الافتراضي'**
  String get defaultAppearance94d85f;

  /// No description provided for @checkoutTimedc1d15.
  ///
  /// In ar, this message translates to:
  /// **'وقت الخروج'**
  String get checkoutTimedc1d15;

  /// No description provided for @checkInTimed0b04b.
  ///
  /// In ar, this message translates to:
  /// **'وقت الدخول'**
  String get checkInTimed0b04b;

  /// No description provided for @thisBuildRequiresASupabaseUrle10780.
  ///
  /// In ar, this message translates to:
  /// **'يتطلب هذا الإصدار إعداد عنوان Supabase ومفتاح النشر وقت البناء. لا تُدخل بيانات الدخول في إصدار غير مهيأ.'**
  String get thisBuildRequiresASupabaseUrle10780;

  /// No description provided for @theInterfaceDirectionChangesImmediatelyWith20a2ac.
  ///
  /// In ar, this message translates to:
  /// **'يتغير اتجاه الواجهة مباشرةً عند تبديل اللغة.'**
  String get theInterfaceDirectionChangesImmediatelyWith20a2ac;

  /// No description provided for @theInterfaceAndReadingDirectionUpdate47ebb6.
  ///
  /// In ar, this message translates to:
  /// **'يتم تحديث الواجهة واتجاه القراءة فورًا.'**
  String get theInterfaceAndReadingDirectionUpdate47ebb6;

  /// No description provided for @loadingOrganizationsAuthorizedByTheServer9b6a49.
  ///
  /// In ar, this message translates to:
  /// **'يتم تحميل المؤسسات التي يسمح بها الخادم لهذا الحساب.'**
  String get loadingOrganizationsAuthorizedByTheServer9b6a49;

  /// No description provided for @theLatestRecordsOfEachTyped20a77.
  ///
  /// In ar, this message translates to:
  /// **'يتم عرض أحدث 500 سجل لكل نوع. افتح العرض المحلي للإدارة عند الحاجة إلى سجل أقدم.'**
  String get theLatestRecordsOfEachTyped20a77;

  /// No description provided for @passwordMustBeAtLeastCharactersa72123.
  ///
  /// In ar, this message translates to:
  /// **'يجب ألا تقل كلمة المرور عن 12 حرفًا'**
  String get passwordMustBeAtLeastCharactersa72123;

  /// No description provided for @aSupabaseAdministratorMustLinkThisc07287.
  ///
  /// In ar, this message translates to:
  /// **'يجب أن يربط مسؤول Supabase هذا المستخدم بدور مالك مفعّل. لا يمكن إنشاء صلاحية من داخل بوابة القراءة.'**
  String get aSupabaseAdministratorMustLinkThisc07287;

  /// No description provided for @manualff83aa.
  ///
  /// In ar, this message translates to:
  /// **'يدوي'**
  String get manualff83aa;

  /// No description provided for @thisCodeIdentifiesTheMemberOnlyc4ddd9.
  ///
  /// In ar, this message translates to:
  /// **'يعرّف الرمز العضو فقط، ويجب التحقق من حالة العضوية قبل تسجيل الحضور.'**
  String get thisCodeIdentifiesTheMemberOnlyc4ddd9;

  /// No description provided for @signInToViewReportsaac0fb.
  ///
  /// In ar, this message translates to:
  /// **'يلزم تسجيل الدخول لقراءة التقارير.'**
  String get signInToViewReportsaac0fb;

  /// No description provided for @aFreezeMayStartTodayOr508d6f.
  ///
  /// In ar, this message translates to:
  /// **'يمكن أن يبدأ التجميد اليوم أو قبله داخل مدة الاشتراك. التجميد لا يمدد تاريخ الانتهاء.'**
  String get aFreezeMayStartTodayOr508d6f;

  /// No description provided for @brandAndClubDetailsAreOwnere177f7.
  ///
  /// In ar, this message translates to:
  /// **'يمكن للمالك تعديل الهوية ومعلومات النادي. يستطيع الموظفون تغيير المظهر فقط.'**
  String get brandAndClubDetailsAreOwnere177f7;

  /// No description provided for @staffMayRegisterAMemberWithoutf06796.
  ///
  /// In ar, this message translates to:
  /// **'يمكن للموظف تسجيل العضو دون دفعة. تسجيل المبالغ والخصومات يتطلب صلاحية مالية.'**
  String get staffMayRegisterAMemberWithoutf06796;

  /// No description provided for @expiresbae8d2.
  ///
  /// In ar, this message translates to:
  /// **'ينتهي {arg0}'**
  String expiresbae8d2(String arg0);

  /// No description provided for @daysefc446.
  ///
  /// In ar, this message translates to:
  /// **'يوم'**
  String get daysefc446;

  /// No description provided for @dayMonthYear239f89.
  ///
  /// In ar, this message translates to:
  /// **'يوم / شهر / سنة'**
  String get dayMonthYear239f89;

  /// No description provided for @useThisCodeToFindThe6f136f.
  ///
  /// In ar, this message translates to:
  /// **'يُستخدم الرمز للعثور على ملف العضو. يلزم التحقق من حالة العضوية قبل تسجيل الحضور.'**
  String get useThisCodeToFindThe6f136f;

  /// No description provided for @manageTheMembershipUsingTheAuthorizedb44d3f.
  ///
  /// In ar, this message translates to:
  /// **'يُعدّل الاشتراك من إجراءات التجديد أو الإلغاء المعتمدة.'**
  String get manageTheMembershipUsingTheAuthorizedb44d3f;

  /// No description provided for @sessionsTitle.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الحصص'**
  String get sessionsTitle;

  /// No description provided for @sessionsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أسعار مستقلة وحصص فعلية مرتبطة بالتحصيلات والفرع الحالي'**
  String get sessionsSubtitle;

  /// No description provided for @sessionPrices.
  ///
  /// In ar, this message translates to:
  /// **'أسعار الحصص'**
  String get sessionPrices;

  /// No description provided for @sessionHistory.
  ///
  /// In ar, this message translates to:
  /// **'سجل الحصص'**
  String get sessionHistory;

  /// No description provided for @sessionReport.
  ///
  /// In ar, this message translates to:
  /// **'تقرير الحصص الفردية'**
  String get sessionReport;

  /// No description provided for @sessionAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة حصة'**
  String get sessionAdd;

  /// No description provided for @sessionQuick.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل حصة فردية'**
  String get sessionQuick;

  /// No description provided for @sessionOptional.
  ///
  /// In ar, this message translates to:
  /// **'يمكن التسجيل بدون اسم أو هاتف. لا يتم إنشاء عضو أو اشتراك.'**
  String get sessionOptional;

  /// No description provided for @sessionName.
  ///
  /// In ar, this message translates to:
  /// **'اسم المتدرب (اختياري)'**
  String get sessionName;

  /// No description provided for @sessionPhone.
  ///
  /// In ar, this message translates to:
  /// **'الهاتف (اختياري)'**
  String get sessionPhone;

  /// No description provided for @sessionWhatsapp.
  ///
  /// In ar, this message translates to:
  /// **'متاح على واتساب'**
  String get sessionWhatsapp;

  /// No description provided for @sessionPackage.
  ///
  /// In ar, this message translates to:
  /// **'نوع الحصة / الباقة'**
  String get sessionPackage;

  /// No description provided for @sessionPrice.
  ///
  /// In ar, this message translates to:
  /// **'سعر الحصة المعتمد'**
  String get sessionPrice;

  /// No description provided for @sessionCollected.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ المحصّل'**
  String get sessionCollected;

  /// No description provided for @sessionConfirm.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الحصة — تم تحصيل المبلغ'**
  String get sessionConfirm;

  /// No description provided for @sessionConfirmZero.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل بدون تحصيل'**
  String get sessionConfirmZero;

  /// No description provided for @sessionShortfall.
  ///
  /// In ar, this message translates to:
  /// **'حالة المبلغ غير المحصّل'**
  String get sessionShortfall;

  /// No description provided for @sessionComplimentary.
  ///
  /// In ar, this message translates to:
  /// **'إعفاء موثّق / حصة مجانية'**
  String get sessionComplimentary;

  /// No description provided for @sessionUncollected.
  ///
  /// In ar, this message translates to:
  /// **'غير محصّل — بدون مديونية'**
  String get sessionUncollected;

  /// No description provided for @sessionNoDebt.
  ///
  /// In ar, this message translates to:
  /// **'الفرق غير المحصّل ليس مديونية. لا يتم تحميل رصيد على زائر مجهول.'**
  String get sessionNoDebt;

  /// No description provided for @sessionActualVisit.
  ///
  /// In ar, this message translates to:
  /// **'الحصة تمثل زيارة فعلية الآن'**
  String get sessionActualVisit;

  /// No description provided for @sessionDefault.
  ///
  /// In ar, this message translates to:
  /// **'الباقة الافتراضية للتسجيل السريع'**
  String get sessionDefault;

  /// No description provided for @sessionNoPrice.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد باقة افتراضية بسعر معتمد. اضبط الأسعار من إدارة الحصص أولًا.'**
  String get sessionNoPrice;

  /// No description provided for @sessionNeedsApproval.
  ///
  /// In ar, this message translates to:
  /// **'لم يُعتمد سعر'**
  String get sessionNeedsApproval;

  /// No description provided for @sessionPriceHistory.
  ///
  /// In ar, this message translates to:
  /// **'سجل تغييرات الأسعار'**
  String get sessionPriceHistory;

  /// No description provided for @sessionPriceSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ سعر الحصة'**
  String get sessionPriceSaved;

  /// No description provided for @sessionSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل الحصة والتحصيل بنجاح'**
  String get sessionSaved;

  /// No description provided for @sessionPermissionDenied.
  ///
  /// In ar, this message translates to:
  /// **'ليس لديك صلاحية تعديل أسعار الحصص أو إلغائها.'**
  String get sessionPermissionDenied;

  /// No description provided for @sessionInvalidPrice.
  ///
  /// In ar, this message translates to:
  /// **'أدخل سعرًا صحيحًا غير سالب. يجب تفعيل الباقة الافتراضية.'**
  String get sessionInvalidPrice;

  /// No description provided for @sessionUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'الباقة أو سعر الحصة غير متاح للتسجيل.'**
  String get sessionUnavailable;

  /// No description provided for @sessionInvalidOperation.
  ///
  /// In ar, this message translates to:
  /// **'معرّف العملية غير صالح. أغلق النافذة وحاول مجددًا.'**
  String get sessionInvalidOperation;

  /// No description provided for @sessionReplayConflict.
  ///
  /// In ar, this message translates to:
  /// **'تم استخدام معرّف العملية ببيانات مختلفة.'**
  String get sessionReplayConflict;

  /// No description provided for @sessionInvalidInput.
  ///
  /// In ar, this message translates to:
  /// **'الاسم أو الملاحظات أطول من الحد المسموح.'**
  String get sessionInvalidInput;

  /// No description provided for @sessionPriceChanged.
  ///
  /// In ar, this message translates to:
  /// **'تغيّر السعر المعتمد. أعد فتح النافذة لتأكيد السعر الجديد.'**
  String get sessionPriceChanged;

  /// No description provided for @sessionInvalidCollection.
  ///
  /// In ar, this message translates to:
  /// **'أدخل مبلغًا صحيحًا بين صفر وسعر الحصة واختر طريقة الدفع وأكّد الاستلام.'**
  String get sessionInvalidCollection;

  /// No description provided for @sessionShortfallRequired.
  ///
  /// In ar, this message translates to:
  /// **'اختر حالة المبلغ غير المحصّل.'**
  String get sessionShortfallRequired;

  /// No description provided for @sessionReasonRequired.
  ///
  /// In ar, this message translates to:
  /// **'سبب الإلغاء مطلوب.'**
  String get sessionReasonRequired;

  /// No description provided for @sessionNotFound.
  ///
  /// In ar, this message translates to:
  /// **'الحصة غير موجودة في الفرع الحالي.'**
  String get sessionNotFound;

  /// No description provided for @sessionPaid.
  ///
  /// In ar, this message translates to:
  /// **'مدفوعة'**
  String get sessionPaid;

  /// No description provided for @sessionPartial.
  ///
  /// In ar, this message translates to:
  /// **'تحصيل جزئي'**
  String get sessionPartial;

  /// No description provided for @sessionUnpaid.
  ///
  /// In ar, this message translates to:
  /// **'بدون تحصيل'**
  String get sessionUnpaid;

  /// No description provided for @sessionCancelled.
  ///
  /// In ar, this message translates to:
  /// **'ملغاة'**
  String get sessionCancelled;

  /// No description provided for @sessionId.
  ///
  /// In ar, this message translates to:
  /// **'رقم الحصة'**
  String get sessionId;

  /// No description provided for @sessionVisitor.
  ///
  /// In ar, this message translates to:
  /// **'المتدرب'**
  String get sessionVisitor;

  /// No description provided for @sessionAnonymous.
  ///
  /// In ar, this message translates to:
  /// **'زائر بدون بيانات'**
  String get sessionAnonymous;

  /// No description provided for @sessionSales.
  ///
  /// In ar, this message translates to:
  /// **'قيمة الحصص'**
  String get sessionSales;

  /// No description provided for @sessionCount.
  ///
  /// In ar, this message translates to:
  /// **'عدد الحصص'**
  String get sessionCount;

  /// No description provided for @sessionAverage.
  ///
  /// In ar, this message translates to:
  /// **'متوسط قيمة الحصة'**
  String get sessionAverage;

  /// No description provided for @sessionDue.
  ///
  /// In ar, this message translates to:
  /// **'المستحق الموثّق'**
  String get sessionDue;

  /// No description provided for @sessionNet.
  ///
  /// In ar, this message translates to:
  /// **'صافي تحصيل الحصص'**
  String get sessionNet;

  /// No description provided for @sessionVisits.
  ///
  /// In ar, this message translates to:
  /// **'زيارات الحصص (منفصلة عن زيارات الأعضاء)'**
  String get sessionVisits;

  /// No description provided for @sessionRefunded.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ المردود'**
  String get sessionRefunded;

  /// No description provided for @sessionCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء ورد المبلغ المحصّل'**
  String get sessionCancel;

  /// No description provided for @sessionCancelConfirm.
  ///
  /// In ar, this message translates to:
  /// **'سيتم إلغاء الحصة ورد التحصيل المتبقي. أكّد رد المبلغ فعليًا وأدخل السبب.'**
  String get sessionCancelConfirm;

  /// No description provided for @sessionCancelDone.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء الحصة وتسجيل المردود'**
  String get sessionCancelDone;

  /// No description provided for @sessionPriceNote.
  ///
  /// In ar, this message translates to:
  /// **'السعر منفصل عن أسعار الاشتراكات. تغيير السعر لا يغيّر الحصص السابقة.'**
  String get sessionPriceNote;

  /// No description provided for @sessionDefaultNote.
  ///
  /// In ar, this message translates to:
  /// **'اختر باقة مفعّلة واحدة كأساس للتسجيل السريع.'**
  String get sessionDefaultNote;

  /// No description provided for @sessionSource.
  ///
  /// In ar, this message translates to:
  /// **'حصة فردية'**
  String get sessionSource;

  /// No description provided for @subscriptionSource.
  ///
  /// In ar, this message translates to:
  /// **'اشتراك'**
  String get subscriptionSource;

  /// No description provided for @collectionSource.
  ///
  /// In ar, this message translates to:
  /// **'مصدر التحصيل'**
  String get collectionSource;

  /// No description provided for @sessionAllPackages.
  ///
  /// In ar, this message translates to:
  /// **'كل الباقات'**
  String get sessionAllPackages;

  /// No description provided for @sessionAllStaff.
  ///
  /// In ar, this message translates to:
  /// **'كل الموظفين'**
  String get sessionAllStaff;

  /// No description provided for @sessionBranchScope.
  ///
  /// In ar, this message translates to:
  /// **'البيانات للفرع المختار بالأعلى. استخدم مبدّل الفرع لعرض فرع آخر مصرح به.'**
  String get sessionBranchScope;

  /// No description provided for @sessionNewest.
  ///
  /// In ar, this message translates to:
  /// **'الأحدث أولًا'**
  String get sessionNewest;

  /// No description provided for @sessionOldest.
  ///
  /// In ar, this message translates to:
  /// **'الأقدم أولًا'**
  String get sessionOldest;

  /// No description provided for @sessionDaily.
  ///
  /// In ar, this message translates to:
  /// **'الحصص حسب اليوم'**
  String get sessionDaily;

  /// No description provided for @sessionByPackage.
  ///
  /// In ar, this message translates to:
  /// **'الحصص حسب الباقة'**
  String get sessionByPackage;

  /// No description provided for @sessionPaused.
  ///
  /// In ar, this message translates to:
  /// **'موقوفة'**
  String get sessionPaused;

  /// No description provided for @sessionDefaultShort.
  ///
  /// In ar, this message translates to:
  /// **'الافتراضية'**
  String get sessionDefaultShort;

  /// No description provided for @sessionEditPrice.
  ///
  /// In ar, this message translates to:
  /// **'تعديل السعر'**
  String get sessionEditPrice;

  /// No description provided for @sessionPriceHistoryHint.
  ///
  /// In ar, this message translates to:
  /// **'مراجعة الموظف والسعر وتاريخ التغيير'**
  String get sessionPriceHistoryHint;

  /// No description provided for @sessionStatistics.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل المؤشرات والتوزيع'**
  String get sessionStatistics;

  /// No description provided for @sessionDateStaff.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ والموظف'**
  String get sessionDateStaff;

  /// No description provided for @sessionActions.
  ///
  /// In ar, this message translates to:
  /// **'الإجراءات'**
  String get sessionActions;

  /// No description provided for @sessionDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الحصة'**
  String get sessionDetails;

  /// No description provided for @sessionSearch.
  ///
  /// In ar, this message translates to:
  /// **'ابحث بالاسم أو الهاتف أو رقم الحصة'**
  String get sessionSearch;

  /// No description provided for @sessionPeriodLabel.
  ///
  /// In ar, this message translates to:
  /// **'الفترة'**
  String get sessionPeriodLabel;

  /// No description provided for @sessionMoreFilters.
  ///
  /// In ar, this message translates to:
  /// **'الباقة والموظف والترتيب'**
  String get sessionMoreFilters;

  /// No description provided for @sessionOrder.
  ///
  /// In ar, this message translates to:
  /// **'الترتيب'**
  String get sessionOrder;

  /// No description provided for @sessionVisitorSection.
  ///
  /// In ar, this message translates to:
  /// **'بيانات المتدرب — اختيارية'**
  String get sessionVisitorSection;

  /// No description provided for @sessionCollectionSection.
  ///
  /// In ar, this message translates to:
  /// **'الحصة والتحصيل'**
  String get sessionCollectionSection;

  /// No description provided for @storeTitle.
  ///
  /// In ar, this message translates to:
  /// **'المتجر'**
  String get storeTitle;

  /// No description provided for @storeDashboard.
  ///
  /// In ar, this message translates to:
  /// **'نظرة المتجر'**
  String get storeDashboard;

  /// No description provided for @storeProducts.
  ///
  /// In ar, this message translates to:
  /// **'المنتجات'**
  String get storeProducts;

  /// No description provided for @storeSales.
  ///
  /// In ar, this message translates to:
  /// **'المبيعات ونقطة البيع'**
  String get storeSales;

  /// No description provided for @storePurchases.
  ///
  /// In ar, this message translates to:
  /// **'المشتريات'**
  String get storePurchases;

  /// No description provided for @storeSuppliers.
  ///
  /// In ar, this message translates to:
  /// **'الموردون'**
  String get storeSuppliers;

  /// No description provided for @storeInventory.
  ///
  /// In ar, this message translates to:
  /// **'المخزون'**
  String get storeInventory;

  /// No description provided for @storeCustomers.
  ///
  /// In ar, this message translates to:
  /// **'العملاء والحسابات'**
  String get storeCustomers;

  /// No description provided for @storeReturns.
  ///
  /// In ar, this message translates to:
  /// **'المرتجعات'**
  String get storeReturns;

  /// No description provided for @storeReports.
  ///
  /// In ar, this message translates to:
  /// **'تقارير المتجر'**
  String get storeReports;

  /// No description provided for @storeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'بيع ومخزون وحسابات مرتبطة بالفرع الحالي'**
  String get storeSubtitle;

  /// No description provided for @storeAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة'**
  String get storeAdd;

  /// No description provided for @storeSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ واعتماد'**
  String get storeSave;

  /// No description provided for @storeCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get storeCancel;

  /// No description provided for @storeClose.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get storeClose;

  /// No description provided for @storeEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get storeEdit;

  /// No description provided for @storeDetails.
  ///
  /// In ar, this message translates to:
  /// **'التفاصيل'**
  String get storeDetails;

  /// No description provided for @storeArchive.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف / أرشفة'**
  String get storeArchive;

  /// No description provided for @storeActivate.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل'**
  String get storeActivate;

  /// No description provided for @storeSearch.
  ///
  /// In ar, this message translates to:
  /// **'بحث بالاسم أو الكود أو الباركود'**
  String get storeSearch;

  /// No description provided for @storeRefresh.
  ///
  /// In ar, this message translates to:
  /// **'تحديث'**
  String get storeRefresh;

  /// No description provided for @storeAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get storeAll;

  /// No description provided for @storeActive.
  ///
  /// In ar, this message translates to:
  /// **'النشطة'**
  String get storeActive;

  /// No description provided for @storeInactive.
  ///
  /// In ar, this message translates to:
  /// **'المؤرشفة'**
  String get storeInactive;

  /// No description provided for @storeEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد نتائج مطابقة'**
  String get storeEmpty;

  /// No description provided for @storeRetry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get storeRetry;

  /// No description provided for @storeSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم الحفظ بنجاح'**
  String get storeSaved;

  /// No description provided for @storeFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر الحفظ. راجع البيانات وحاول مجددًا.'**
  String get storeFailed;

  /// No description provided for @storeConfirm.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الإجراء'**
  String get storeConfirm;

  /// No description provided for @storeConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيتم تسجيل هذا الإجراء باسمك في سجل التدقيق. هل تريد المتابعة؟'**
  String get storeConfirmBody;

  /// No description provided for @storeName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم'**
  String get storeName;

  /// No description provided for @storeNameEn.
  ///
  /// In ar, this message translates to:
  /// **'الاسم بالإنجليزية (اختياري)'**
  String get storeNameEn;

  /// No description provided for @storeBrand.
  ///
  /// In ar, this message translates to:
  /// **'العلامة التجارية'**
  String get storeBrand;

  /// No description provided for @storeDescription.
  ///
  /// In ar, this message translates to:
  /// **'الوصف'**
  String get storeDescription;

  /// No description provided for @storeCategory.
  ///
  /// In ar, this message translates to:
  /// **'الفئة'**
  String get storeCategory;

  /// No description provided for @storeCategories.
  ///
  /// In ar, this message translates to:
  /// **'الفئات'**
  String get storeCategories;

  /// No description provided for @storeKind.
  ///
  /// In ar, this message translates to:
  /// **'النوع'**
  String get storeKind;

  /// No description provided for @storeSimple.
  ///
  /// In ar, this message translates to:
  /// **'منتج بسيط'**
  String get storeSimple;

  /// No description provided for @storeVariants.
  ///
  /// In ar, this message translates to:
  /// **'منتج بمتغيرات'**
  String get storeVariants;

  /// No description provided for @storeSku.
  ///
  /// In ar, this message translates to:
  /// **'كود SKU'**
  String get storeSku;

  /// No description provided for @storeBarcode.
  ///
  /// In ar, this message translates to:
  /// **'باركود (اختياري)'**
  String get storeBarcode;

  /// No description provided for @storeAttributes.
  ///
  /// In ar, this message translates to:
  /// **'المتغيرات: المقاس=L، اللون=أسود'**
  String get storeAttributes;

  /// No description provided for @storePrice.
  ///
  /// In ar, this message translates to:
  /// **'سعر البيع'**
  String get storePrice;

  /// No description provided for @storeReorder.
  ///
  /// In ar, this message translates to:
  /// **'حد التنبيه'**
  String get storeReorder;

  /// No description provided for @storeCost.
  ///
  /// In ar, this message translates to:
  /// **'تكلفة الوحدة'**
  String get storeCost;

  /// No description provided for @storeQuantity.
  ///
  /// In ar, this message translates to:
  /// **'الكمية'**
  String get storeQuantity;

  /// No description provided for @storeMain.
  ///
  /// In ar, this message translates to:
  /// **'المخزن الرئيسي'**
  String get storeMain;

  /// No description provided for @storeRetail.
  ///
  /// In ar, this message translates to:
  /// **'منفذ البيع'**
  String get storeRetail;

  /// No description provided for @storeQuarantine.
  ///
  /// In ar, this message translates to:
  /// **'تالف / عزل'**
  String get storeQuarantine;

  /// No description provided for @storeSaleable.
  ///
  /// In ar, this message translates to:
  /// **'صالح للبيع'**
  String get storeSaleable;

  /// No description provided for @storeStock.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد'**
  String get storeStock;

  /// No description provided for @storePriceHistory.
  ///
  /// In ar, this message translates to:
  /// **'سجل الأسعار'**
  String get storePriceHistory;

  /// No description provided for @storeMovements.
  ///
  /// In ar, this message translates to:
  /// **'سجل الحركات'**
  String get storeMovements;

  /// No description provided for @storeAddSku.
  ///
  /// In ar, this message translates to:
  /// **'إضافة متغير / SKU'**
  String get storeAddSku;

  /// No description provided for @storePhone.
  ///
  /// In ar, this message translates to:
  /// **'الهاتف (اختياري)'**
  String get storePhone;

  /// No description provided for @storeEmail.
  ///
  /// In ar, this message translates to:
  /// **'البريد (اختياري)'**
  String get storeEmail;

  /// No description provided for @storeAddress.
  ///
  /// In ar, this message translates to:
  /// **'العنوان (اختياري)'**
  String get storeAddress;

  /// No description provided for @storeCustomer.
  ///
  /// In ar, this message translates to:
  /// **'العميل'**
  String get storeCustomer;

  /// No description provided for @storeSupplier.
  ///
  /// In ar, this message translates to:
  /// **'المورد'**
  String get storeSupplier;

  /// No description provided for @storeWalkIn.
  ///
  /// In ar, this message translates to:
  /// **'عميل عام — سداد كامل'**
  String get storeWalkIn;

  /// No description provided for @storeNewSale.
  ///
  /// In ar, this message translates to:
  /// **'بيع جديد'**
  String get storeNewSale;

  /// No description provided for @storeNewPurchase.
  ///
  /// In ar, this message translates to:
  /// **'استلام مشتريات'**
  String get storeNewPurchase;

  /// No description provided for @storeCart.
  ///
  /// In ar, this message translates to:
  /// **'بنود الفاتورة'**
  String get storeCart;

  /// No description provided for @storeAddLine.
  ///
  /// In ar, this message translates to:
  /// **'إضافة بند'**
  String get storeAddLine;

  /// No description provided for @storeRemove.
  ///
  /// In ar, this message translates to:
  /// **'إزالة'**
  String get storeRemove;

  /// No description provided for @storeDiscount.
  ///
  /// In ar, this message translates to:
  /// **'خصم الفاتورة'**
  String get storeDiscount;

  /// No description provided for @storeLineDiscount.
  ///
  /// In ar, this message translates to:
  /// **'خصم البند'**
  String get storeLineDiscount;

  /// No description provided for @storeNone.
  ///
  /// In ar, this message translates to:
  /// **'بدون'**
  String get storeNone;

  /// No description provided for @storeAmount.
  ///
  /// In ar, this message translates to:
  /// **'مبلغ ثابت'**
  String get storeAmount;

  /// No description provided for @storePercent.
  ///
  /// In ar, this message translates to:
  /// **'نسبة %'**
  String get storePercent;

  /// No description provided for @storeValue.
  ///
  /// In ar, this message translates to:
  /// **'القيمة'**
  String get storeValue;

  /// No description provided for @storeShipping.
  ///
  /// In ar, this message translates to:
  /// **'الشحن — لا يوزع على تكلفة المنتج'**
  String get storeShipping;

  /// No description provided for @storeCash.
  ///
  /// In ar, this message translates to:
  /// **'نقدي'**
  String get storeCash;

  /// No description provided for @storeTransfer.
  ///
  /// In ar, this message translates to:
  /// **'تحويل يدوي'**
  String get storeTransfer;

  /// No description provided for @storeWallet.
  ///
  /// In ar, this message translates to:
  /// **'محفظة — تسجيل يدوي'**
  String get storeWallet;

  /// No description provided for @storeCreditUse.
  ///
  /// In ar, this message translates to:
  /// **'استخدام رصيد دائن'**
  String get storeCreditUse;

  /// No description provided for @storeMoneyConfirmed.
  ///
  /// In ar, this message translates to:
  /// **'أقر باستلام / دفع المبالغ الموضحة فعليًا'**
  String get storeMoneyConfirmed;

  /// No description provided for @storeDue.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الاستحقاق'**
  String get storeDue;

  /// No description provided for @storeNotes.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات'**
  String get storeNotes;

  /// No description provided for @storeTotal.
  ///
  /// In ar, this message translates to:
  /// **'الإجمالي'**
  String get storeTotal;

  /// No description provided for @storePaid.
  ///
  /// In ar, this message translates to:
  /// **'المحصّل / المسدد'**
  String get storePaid;

  /// No description provided for @storeOutstanding.
  ///
  /// In ar, this message translates to:
  /// **'المستحق'**
  String get storeOutstanding;

  /// No description provided for @storeNet.
  ///
  /// In ar, this message translates to:
  /// **'صافي المبيعات'**
  String get storeNet;

  /// No description provided for @storeReceipt.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل دفعة'**
  String get storeReceipt;

  /// No description provided for @storeReturn.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل مرتجع'**
  String get storeReturn;

  /// No description provided for @storeRefund.
  ///
  /// In ar, this message translates to:
  /// **'رد يدوي'**
  String get storeRefund;

  /// No description provided for @storeDebtReduction.
  ///
  /// In ar, this message translates to:
  /// **'تخفيض المستحق'**
  String get storeDebtReduction;

  /// No description provided for @storeCredit.
  ///
  /// In ar, this message translates to:
  /// **'رصيد دائن'**
  String get storeCredit;

  /// No description provided for @storeDamaged.
  ///
  /// In ar, this message translates to:
  /// **'البضاعة المرتجعة تالفة'**
  String get storeDamaged;

  /// No description provided for @storeReason.
  ///
  /// In ar, this message translates to:
  /// **'السبب الإلزامي'**
  String get storeReason;

  /// No description provided for @storeReturnHint.
  ///
  /// In ar, this message translates to:
  /// **'اختر كميات من الفاتورة الأصلية؛ التسوية يجب أن تساوي قيمة المرتجع بعد الخصومات.'**
  String get storeReturnHint;

  /// No description provided for @storeReturned.
  ///
  /// In ar, this message translates to:
  /// **'سبق إرجاعه'**
  String get storeReturned;

  /// No description provided for @storeReturnValue.
  ///
  /// In ar, this message translates to:
  /// **'قيمة المرتجع'**
  String get storeReturnValue;

  /// No description provided for @storeAvailableCredit.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد الدائن المتاح'**
  String get storeAvailableCredit;

  /// No description provided for @storeTransferStock.
  ///
  /// In ar, this message translates to:
  /// **'تحويل مخزني'**
  String get storeTransferStock;

  /// No description provided for @storeFrom.
  ///
  /// In ar, this message translates to:
  /// **'من المخزن'**
  String get storeFrom;

  /// No description provided for @storeTo.
  ///
  /// In ar, this message translates to:
  /// **'إلى المخزن'**
  String get storeTo;

  /// No description provided for @storeCount.
  ///
  /// In ar, this message translates to:
  /// **'اعتماد جرد'**
  String get storeCount;

  /// No description provided for @storeActual.
  ///
  /// In ar, this message translates to:
  /// **'الكمية الفعلية'**
  String get storeActual;

  /// No description provided for @storeExpected.
  ///
  /// In ar, this message translates to:
  /// **'الكمية المتوقعة'**
  String get storeExpected;

  /// No description provided for @storeRevision.
  ///
  /// In ar, this message translates to:
  /// **'نسخة الرصيد'**
  String get storeRevision;

  /// No description provided for @storePrint.
  ///
  /// In ar, this message translates to:
  /// **'معاينة وطباعة PDF'**
  String get storePrint;

  /// No description provided for @storeSavePdf.
  ///
  /// In ar, this message translates to:
  /// **'حفظ PDF'**
  String get storeSavePdf;

  /// No description provided for @storeAttach.
  ///
  /// In ar, this message translates to:
  /// **'إرفاق إثبات / صورة'**
  String get storeAttach;

  /// No description provided for @storeAttachments.
  ///
  /// In ar, this message translates to:
  /// **'المرفقات'**
  String get storeAttachments;

  /// No description provided for @storeOpenAttachment.
  ///
  /// In ar, this message translates to:
  /// **'فتح المرفق'**
  String get storeOpenAttachment;

  /// No description provided for @storePeriod.
  ///
  /// In ar, this message translates to:
  /// **'الفترة'**
  String get storePeriod;

  /// No description provided for @storeToday.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get storeToday;

  /// No description provided for @storeWeek.
  ///
  /// In ar, this message translates to:
  /// **'آخر 7 أيام'**
  String get storeWeek;

  /// No description provided for @storeMonth.
  ///
  /// In ar, this message translates to:
  /// **'هذا الشهر'**
  String get storeMonth;

  /// No description provided for @storeYear.
  ///
  /// In ar, this message translates to:
  /// **'هذه السنة'**
  String get storeYear;

  /// No description provided for @storeCustom.
  ///
  /// In ar, this message translates to:
  /// **'فترة مخصصة'**
  String get storeCustom;

  /// No description provided for @storeOffline.
  ///
  /// In ar, this message translates to:
  /// **'محلي — لا تتم مزامنة المتجر'**
  String get storeOffline;

  /// No description provided for @storeEstimate.
  ///
  /// In ar, this message translates to:
  /// **'ربح تقديري بتكلفة آخر شراء محفوظة وقت البيع، دون الشحن. الوحدات مجهولة التكلفة مستبعدة.'**
  String get storeEstimate;

  /// No description provided for @storeCurrentStock.
  ///
  /// In ar, this message translates to:
  /// **'أرصدة المخزون والذمم حالية؛ فلاتر الفترة تخص تاريخ إنشاء المستند.'**
  String get storeCurrentStock;

  /// No description provided for @storeSale.
  ///
  /// In ar, this message translates to:
  /// **'بيع'**
  String get storeSale;

  /// No description provided for @storePurchase.
  ///
  /// In ar, this message translates to:
  /// **'شراء'**
  String get storePurchase;

  /// No description provided for @storeSaleReturn.
  ///
  /// In ar, this message translates to:
  /// **'مرتجع بيع'**
  String get storeSaleReturn;

  /// No description provided for @storePurchaseReturn.
  ///
  /// In ar, this message translates to:
  /// **'مرتجع مورد'**
  String get storePurchaseReturn;

  /// No description provided for @storeStockTransfer.
  ///
  /// In ar, this message translates to:
  /// **'تحويل مخزني'**
  String get storeStockTransfer;

  /// No description provided for @storeStockCount.
  ///
  /// In ar, this message translates to:
  /// **'جرد'**
  String get storeStockCount;

  /// No description provided for @storeReceivables.
  ///
  /// In ar, this message translates to:
  /// **'ذمم العملاء'**
  String get storeReceivables;

  /// No description provided for @storePayables.
  ///
  /// In ar, this message translates to:
  /// **'ذمم الموردين'**
  String get storePayables;

  /// No description provided for @storeCollections.
  ///
  /// In ar, this message translates to:
  /// **'التحصيلات والمدفوعات'**
  String get storeCollections;

  /// No description provided for @storePerformance.
  ///
  /// In ar, this message translates to:
  /// **'حركة المنتجات والربح التقديري'**
  String get storePerformance;

  /// No description provided for @storeRecords.
  ///
  /// In ar, this message translates to:
  /// **'السجلات'**
  String get storeRecords;

  /// No description provided for @storeNumber.
  ///
  /// In ar, this message translates to:
  /// **'الرقم'**
  String get storeNumber;

  /// No description provided for @storeDate.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ'**
  String get storeDate;

  /// No description provided for @storeActor.
  ///
  /// In ar, this message translates to:
  /// **'الموظف'**
  String get storeActor;

  /// No description provided for @storeMethod.
  ///
  /// In ar, this message translates to:
  /// **'الطريقة'**
  String get storeMethod;

  /// No description provided for @storeLocation.
  ///
  /// In ar, this message translates to:
  /// **'الموقع'**
  String get storeLocation;

  /// No description provided for @storeCondition.
  ///
  /// In ar, this message translates to:
  /// **'حالة البضاعة'**
  String get storeCondition;

  /// No description provided for @storeDifference.
  ///
  /// In ar, this message translates to:
  /// **'فرق الجرد'**
  String get storeDifference;

  /// No description provided for @storeLowStock.
  ///
  /// In ar, this message translates to:
  /// **'أرصدة عند حد التنبيه'**
  String get storeLowStock;

  /// No description provided for @storeUnknownCost.
  ///
  /// In ar, this message translates to:
  /// **'وحدات دون تكلفة معروفة'**
  String get storeUnknownCost;

  /// No description provided for @storeLastSale.
  ///
  /// In ar, this message translates to:
  /// **'آخر بيع'**
  String get storeLastSale;

  /// No description provided for @storeProfit.
  ///
  /// In ar, this message translates to:
  /// **'الربح التقديري'**
  String get storeProfit;

  /// No description provided for @storeGross.
  ///
  /// In ar, this message translates to:
  /// **'قيمة السلع'**
  String get storeGross;

  /// No description provided for @storeRefunds.
  ///
  /// In ar, this message translates to:
  /// **'المرتجعات'**
  String get storeRefunds;

  /// No description provided for @storeNetCollections.
  ///
  /// In ar, this message translates to:
  /// **'صافي تحصيل المبيعات'**
  String get storeNetCollections;

  /// No description provided for @storeSupplierOutflow.
  ///
  /// In ar, this message translates to:
  /// **'صافي المدفوع للموردين'**
  String get storeSupplierOutflow;

  /// No description provided for @storeDiscounts.
  ///
  /// In ar, this message translates to:
  /// **'الخصومات'**
  String get storeDiscounts;

  /// No description provided for @storeOldPrice.
  ///
  /// In ar, this message translates to:
  /// **'السعر السابق'**
  String get storeOldPrice;

  /// No description provided for @storeNewPrice.
  ///
  /// In ar, this message translates to:
  /// **'السعر الجديد'**
  String get storeNewPrice;

  /// No description provided for @storePermissionDenied.
  ///
  /// In ar, this message translates to:
  /// **'ليست لديك صلاحية لهذا الإجراء أو الفرع.'**
  String get storePermissionDenied;

  /// No description provided for @storeNotFound.
  ///
  /// In ar, this message translates to:
  /// **'السجل غير موجود في هذا الفرع.'**
  String get storeNotFound;

  /// No description provided for @storeInvalidMoney.
  ///
  /// In ar, this message translates to:
  /// **'أدخل مبلغًا صحيحًا غير سالب بحد أقصى منزلتين عشريتين.'**
  String get storeInvalidMoney;

  /// No description provided for @storeInvalidDiscount.
  ///
  /// In ar, this message translates to:
  /// **'الخصم غير صالح أو أكبر من القيمة.'**
  String get storeInvalidDiscount;

  /// No description provided for @storeEmptyCart.
  ///
  /// In ar, this message translates to:
  /// **'أضف بندًا واحدًا على الأقل.'**
  String get storeEmptyCart;

  /// No description provided for @storeInvalidLine.
  ///
  /// In ar, this message translates to:
  /// **'راجع الكمية والمنتج وبيانات البند.'**
  String get storeInvalidLine;

  /// No description provided for @storeReturnQuantity.
  ///
  /// In ar, this message translates to:
  /// **'كمية المرتجع تتجاوز المتبقي من الفاتورة الأصلية.'**
  String get storeReturnQuantity;

  /// No description provided for @storeInvalidOperation.
  ///
  /// In ar, this message translates to:
  /// **'معرف العملية غير صالح.'**
  String get storeInvalidOperation;

  /// No description provided for @storeReplayConflict.
  ///
  /// In ar, this message translates to:
  /// **'تم استخدام معرف العملية لبيانات مختلفة. حدّث النافذة.'**
  String get storeReplayConflict;

  /// No description provided for @storeInvalidText.
  ///
  /// In ar, this message translates to:
  /// **'هذا الحقل مطلوب أو يتجاوز الطول المسموح.'**
  String get storeInvalidText;

  /// No description provided for @storeHasVariants.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن تحويل منتج بعدة متغيرات إلى منتج بسيط.'**
  String get storeHasVariants;

  /// No description provided for @storeInvalidBarcode.
  ///
  /// In ar, this message translates to:
  /// **'الباركود يجب أن يكون 3–100 حرف أو رقم إنجليزي دون مسافات.'**
  String get storeInvalidBarcode;

  /// No description provided for @storeVariantRequired.
  ///
  /// In ar, this message translates to:
  /// **'أدخل خصائص المتغير.'**
  String get storeVariantRequired;

  /// No description provided for @storeDuplicateSku.
  ///
  /// In ar, this message translates to:
  /// **'الكود أو الباركود مستخدم بالفعل في الفرع.'**
  String get storeDuplicateSku;

  /// No description provided for @storePartyRequired.
  ///
  /// In ar, this message translates to:
  /// **'اختر عميلًا / موردًا مسجلًا ومفعّلًا.'**
  String get storePartyRequired;

  /// No description provided for @storeInsufficientStock.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد القابل للبيع غير كافٍ.'**
  String get storeInsufficientStock;

  /// No description provided for @storeConfirmMoney.
  ///
  /// In ar, this message translates to:
  /// **'أكد التحصيل الفعلي وراجع مبالغ الدفع والشحن.'**
  String get storeConfirmMoney;

  /// No description provided for @storeOverpayment.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ يتجاوز المستحق.'**
  String get storeOverpayment;

  /// No description provided for @storeDueRequired.
  ///
  /// In ar, this message translates to:
  /// **'البيع الآجل يتطلب تاريخ استحقاق صالحًا من اليوم فصاعدًا.'**
  String get storeDueRequired;

  /// No description provided for @storeInactiveProduct.
  ///
  /// In ar, this message translates to:
  /// **'المنتج أو المتغير موقوف.'**
  String get storeInactiveProduct;

  /// No description provided for @storePriceChanged.
  ///
  /// In ar, this message translates to:
  /// **'تغيّر سعر البيع؛ حدّث البنود قبل الاعتماد.'**
  String get storePriceChanged;

  /// No description provided for @storeInsufficientCredit.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد الدائن المتاح غير كافٍ.'**
  String get storeInsufficientCredit;

  /// No description provided for @storeReturnSettlement.
  ///
  /// In ar, this message translates to:
  /// **'راجع التسوية: مجموع الرد وتخفيض الذمة والرصيد الدائن يجب أن يساوي المرتجع دون رد أكثر مما تم دفعه.'**
  String get storeReturnSettlement;

  /// No description provided for @storeCountChanged.
  ///
  /// In ar, this message translates to:
  /// **'تغيّر الرصيد بعد فتح الجرد؛ حدّث البيانات وأعد العد.'**
  String get storeCountChanged;

  /// No description provided for @storeInvalidDates.
  ///
  /// In ar, this message translates to:
  /// **'نهاية الفترة يجب أن تكون بعد البداية.'**
  String get storeInvalidDates;

  /// No description provided for @storeAttachmentInvalid.
  ///
  /// In ar, this message translates to:
  /// **'ملف غير صالح. اختر JPG أو PNG أو PDF سليمًا حتى 10 ميجابايت.'**
  String get storeAttachmentInvalid;

  /// No description provided for @storeFileDatabaseRequired.
  ///
  /// In ar, this message translates to:
  /// **'المرفقات تحتاج قاعدة محلية محفوظة على الجهاز.'**
  String get storeFileDatabaseRequired;

  /// No description provided for @storeArchiveConfirm.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف السجل يمنع استخدامه في عمليات جديدة ويحفظ تاريخه.'**
  String get storeArchiveConfirm;

  /// No description provided for @storeDiscard.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل التغييرات غير المحفوظة؟'**
  String get storeDiscard;

  /// No description provided for @storeOutOfStock.
  ///
  /// In ar, this message translates to:
  /// **'نفد المخزون'**
  String get storeOutOfStock;

  /// No description provided for @storeInvoicePaid.
  ///
  /// In ar, this message translates to:
  /// **'مدفوعة'**
  String get storeInvoicePaid;

  /// No description provided for @storeInvoicePartial.
  ///
  /// In ar, this message translates to:
  /// **'مدفوعة جزئيًا'**
  String get storeInvoicePartial;

  /// No description provided for @storeInvoiceCredit.
  ///
  /// In ar, this message translates to:
  /// **'آجلة'**
  String get storeInvoiceCredit;

  /// No description provided for @storeInvoiceReturned.
  ///
  /// In ar, this message translates to:
  /// **'مرتجعة بالكامل'**
  String get storeInvoiceReturned;

  /// No description provided for @storeInvoicePartialReturn.
  ///
  /// In ar, this message translates to:
  /// **'مرتجعة جزئيًا'**
  String get storeInvoicePartialReturn;

  /// No description provided for @storeGenerateBarcode.
  ///
  /// In ar, this message translates to:
  /// **'توليد باركود'**
  String get storeGenerateBarcode;

  /// No description provided for @storeUnit.
  ///
  /// In ar, this message translates to:
  /// **'وحدة البيع — كمية صحيحة'**
  String get storeUnit;

  /// No description provided for @storeUnitPiece.
  ///
  /// In ar, this message translates to:
  /// **'قطعة'**
  String get storeUnitPiece;

  /// No description provided for @storeUnitBox.
  ///
  /// In ar, this message translates to:
  /// **'صندوق'**
  String get storeUnitBox;

  /// No description provided for @storeUnitBottle.
  ///
  /// In ar, this message translates to:
  /// **'عبوة'**
  String get storeUnitBottle;

  /// No description provided for @storeUnitPack.
  ///
  /// In ar, this message translates to:
  /// **'حزمة'**
  String get storeUnitPack;

  /// No description provided for @storePeriodReturnsNote.
  ///
  /// In ar, this message translates to:
  /// **'قيم المرتجعات والمؤشرات تخص تاريخ حدوثها. رصيد وحالة كل فاتورة يعكسان وضعها الحالي.'**
  String get storePeriodReturnsNote;

  /// No description provided for @storeAudit.
  ///
  /// In ar, this message translates to:
  /// **'سجل التدقيق'**
  String get storeAudit;

  /// No description provided for @storePaymentReversal.
  ///
  /// In ar, this message translates to:
  /// **'عكس حركة غير صحيحة'**
  String get storePaymentReversal;

  /// No description provided for @storeAlreadyReversed.
  ///
  /// In ar, this message translates to:
  /// **'تم عكس هذه الحركة بالفعل.'**
  String get storeAlreadyReversed;

  /// No description provided for @storeCannotReverse.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن عكس الحركة بعد تسوية مرتجع مرتبط بها. راجع المستندات المرتبطة.'**
  String get storeCannotReverse;

  /// No description provided for @storeUnitHistory.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن تغيير وحدة صنف له حركات مسجلة.'**
  String get storeUnitHistory;

  /// No description provided for @storeInvoiceDiscount.
  ///
  /// In ar, this message translates to:
  /// **'خصم الفاتورة'**
  String get storeInvoiceDiscount;

  /// No description provided for @storeReferenceCost.
  ///
  /// In ar, this message translates to:
  /// **'آخر تكلفة شراء مرجعية'**
  String get storeReferenceCost;

  /// No description provided for @storeDashboardDescription.
  ///
  /// In ar, this message translates to:
  /// **'نظرة واضحة على المبيعات والتحصيل والمخزون في الفرع الحالي'**
  String get storeDashboardDescription;

  /// No description provided for @storeProductsDescription.
  ///
  /// In ar, this message translates to:
  /// **'المنتجات والأكواد والأسعار والأرصدة في مكان واحد'**
  String get storeProductsDescription;

  /// No description provided for @storeSalesDescription.
  ///
  /// In ar, this message translates to:
  /// **'فواتير البيع والتحصيل والأرصدة المستحقة'**
  String get storeSalesDescription;

  /// No description provided for @storePurchasesDescription.
  ///
  /// In ar, this message translates to:
  /// **'فواتير الشراء والتوريد ومدفوعات الموردين'**
  String get storePurchasesDescription;

  /// No description provided for @storeSuppliersDescription.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الموردين وحساباتهم وسجل التعاملات'**
  String get storeSuppliersDescription;

  /// No description provided for @storeInventoryDescription.
  ///
  /// In ar, this message translates to:
  /// **'أرصدة المخزن ومنفذ البيع والتحويلات والجرد'**
  String get storeInventoryDescription;

  /// No description provided for @storeCustomersDescription.
  ///
  /// In ar, this message translates to:
  /// **'بيانات العملاء وحساباتهم والمديونيات الموثقة'**
  String get storeCustomersDescription;

  /// No description provided for @storeReturnsDescription.
  ///
  /// In ar, this message translates to:
  /// **'مرتجعات البيع والشراء وتسوياتها المالية'**
  String get storeReturnsDescription;

  /// No description provided for @storeReportsDescription.
  ///
  /// In ar, this message translates to:
  /// **'تقارير تفصيلية بفلاتر واضحة ومعاينة وطباعة PDF'**
  String get storeReportsDescription;

  /// No description provided for @storePartyFilter.
  ///
  /// In ar, this message translates to:
  /// **'الطرف'**
  String get storePartyFilter;

  /// No description provided for @storeActions.
  ///
  /// In ar, this message translates to:
  /// **'الإجراءات'**
  String get storeActions;

  /// No description provided for @storeProfileSection.
  ///
  /// In ar, this message translates to:
  /// **'البيانات الأساسية'**
  String get storeProfileSection;

  /// No description provided for @storeCatalogSection.
  ///
  /// In ar, this message translates to:
  /// **'الكود والتسعير'**
  String get storeCatalogSection;

  /// No description provided for @storeInvoiceSection.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الفاتورة'**
  String get storeInvoiceSection;

  /// No description provided for @storeItemsSection.
  ///
  /// In ar, this message translates to:
  /// **'بنود الفاتورة'**
  String get storeItemsSection;

  /// No description provided for @storePaymentSection.
  ///
  /// In ar, this message translates to:
  /// **'التحصيل والتسوية'**
  String get storePaymentSection;

  /// No description provided for @storeSummarySection.
  ///
  /// In ar, this message translates to:
  /// **'ملخص الفاتورة'**
  String get storeSummarySection;

  /// No description provided for @storeReportFilters.
  ///
  /// In ar, this message translates to:
  /// **'تخصيص التقرير'**
  String get storeReportFilters;

  /// No description provided for @usersAndAccess.
  ///
  /// In ar, this message translates to:
  /// **'المستخدمون والصلاحيات'**
  String get usersAndAccess;

  /// No description provided for @usersAccessSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'إدارة حسابات الموظفين والأدوار وصلاحيات الفروع من مكان واحد.'**
  String get usersAccessSubtitle;

  /// No description provided for @usersTab.
  ///
  /// In ar, this message translates to:
  /// **'المستخدمون'**
  String get usersTab;

  /// No description provided for @roleMatrixTab.
  ///
  /// In ar, this message translates to:
  /// **'الأدوار والصلاحيات'**
  String get roleMatrixTab;

  /// No description provided for @usersAuditTab.
  ///
  /// In ar, this message translates to:
  /// **'سجل الإدارة'**
  String get usersAuditTab;

  /// No description provided for @createEmployee.
  ///
  /// In ar, this message translates to:
  /// **'إضافة موظف'**
  String get createEmployee;

  /// No description provided for @editEmployee.
  ///
  /// In ar, this message translates to:
  /// **'تعديل حساب الموظف'**
  String get editEmployee;

  /// No description provided for @searchUsers.
  ///
  /// In ar, this message translates to:
  /// **'ابحث بالاسم أو اسم الدخول أو الهاتف'**
  String get searchUsers;

  /// No description provided for @allUsers.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get allUsers;

  /// No description provided for @activeUsers.
  ///
  /// In ar, this message translates to:
  /// **'النشطون'**
  String get activeUsers;

  /// No description provided for @inactiveUsers.
  ///
  /// In ar, this message translates to:
  /// **'الموقوفون'**
  String get inactiveUsers;

  /// No description provided for @filterByRole.
  ///
  /// In ar, this message translates to:
  /// **'الدور'**
  String get filterByRole;

  /// No description provided for @filterByBranch.
  ///
  /// In ar, this message translates to:
  /// **'الفرع'**
  String get filterByBranch;

  /// No description provided for @accountCount.
  ///
  /// In ar, this message translates to:
  /// **'الحسابات'**
  String get accountCount;

  /// No description provided for @enabledCount.
  ///
  /// In ar, this message translates to:
  /// **'النشطة'**
  String get enabledCount;

  /// No description provided for @disabledCount.
  ///
  /// In ar, this message translates to:
  /// **'الموقوفة'**
  String get disabledCount;

  /// No description provided for @ownerRole.
  ///
  /// In ar, this message translates to:
  /// **'مالك النظام'**
  String get ownerRole;

  /// No description provided for @managerRole.
  ///
  /// In ar, this message translates to:
  /// **'مدير الفرع'**
  String get managerRole;

  /// No description provided for @staffRole.
  ///
  /// In ar, this message translates to:
  /// **'موظف'**
  String get staffRole;

  /// No description provided for @roleOwnerSummary.
  ///
  /// In ar, this message translates to:
  /// **'إدارة كاملة للفروع وإعدادات النظام وحسابات الموظفين.'**
  String get roleOwnerSummary;

  /// No description provided for @roleManagerSummary.
  ///
  /// In ar, this message translates to:
  /// **'إدارة العمليات والشؤون المالية في الفروع المصرح بها.'**
  String get roleManagerSummary;

  /// No description provided for @roleStaffSummary.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الأعضاء والحضور في الفروع المصرح بها.'**
  String get roleStaffSummary;

  /// No description provided for @roleManagementTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأدوار المحددة'**
  String get roleManagementTitle;

  /// No description provided for @readOnlyPresetRoles.
  ///
  /// In ar, this message translates to:
  /// **'الأدوار ثابتة لحماية الصلاحيات. تخصيص استثناءات لكل مستخدم غير متاح حاليًا.'**
  String get readOnlyPresetRoles;

  /// No description provided for @capability.
  ///
  /// In ar, this message translates to:
  /// **'الصلاحية'**
  String get capability;

  /// No description provided for @capabilityUsers.
  ///
  /// In ar, this message translates to:
  /// **'إدارة المستخدمين'**
  String get capabilityUsers;

  /// No description provided for @capabilityBranches.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الفروع'**
  String get capabilityBranches;

  /// No description provided for @capabilityFinance.
  ///
  /// In ar, this message translates to:
  /// **'العمليات المالية'**
  String get capabilityFinance;

  /// No description provided for @capabilityOperations.
  ///
  /// In ar, this message translates to:
  /// **'الأعضاء والحضور'**
  String get capabilityOperations;

  /// No description provided for @capabilityStore.
  ///
  /// In ar, this message translates to:
  /// **'المتجر والمخزون'**
  String get capabilityStore;

  /// No description provided for @capabilityReports.
  ///
  /// In ar, this message translates to:
  /// **'التقارير'**
  String get capabilityReports;

  /// No description provided for @allowed.
  ///
  /// In ar, this message translates to:
  /// **'مسموح'**
  String get allowed;

  /// No description provided for @notAllowed.
  ///
  /// In ar, this message translates to:
  /// **'غير مسموح'**
  String get notAllowed;

  /// No description provided for @accountName.
  ///
  /// In ar, this message translates to:
  /// **'اسم الموظف'**
  String get accountName;

  /// No description provided for @loginName.
  ///
  /// In ar, this message translates to:
  /// **'اسم تسجيل الدخول'**
  String get loginName;

  /// No description provided for @phoneOptional.
  ///
  /// In ar, this message translates to:
  /// **'الهاتف (اختياري)'**
  String get phoneOptional;

  /// No description provided for @accountRole.
  ///
  /// In ar, this message translates to:
  /// **'الدور'**
  String get accountRole;

  /// No description provided for @branchAccess.
  ///
  /// In ar, this message translates to:
  /// **'الفروع المصرح بها'**
  String get branchAccess;

  /// No description provided for @preferredBranch.
  ///
  /// In ar, this message translates to:
  /// **'الفرع الافتراضي'**
  String get preferredBranch;

  /// No description provided for @accountStatus.
  ///
  /// In ar, this message translates to:
  /// **'حالة الحساب'**
  String get accountStatus;

  /// No description provided for @enabledStatus.
  ///
  /// In ar, this message translates to:
  /// **'نشط'**
  String get enabledStatus;

  /// No description provided for @disabledStatus.
  ///
  /// In ar, this message translates to:
  /// **'موقوف'**
  String get disabledStatus;

  /// No description provided for @lastSignIn.
  ///
  /// In ar, this message translates to:
  /// **'آخر تسجيل دخول'**
  String get lastSignIn;

  /// No description provided for @neverSignedIn.
  ///
  /// In ar, this message translates to:
  /// **'لم يسجل الدخول بعد'**
  String get neverSignedIn;

  /// No description provided for @actions.
  ///
  /// In ar, this message translates to:
  /// **'الإجراءات'**
  String get actions;

  /// No description provided for @basicInfo.
  ///
  /// In ar, this message translates to:
  /// **'البيانات الأساسية'**
  String get basicInfo;

  /// No description provided for @accessAndBranches.
  ///
  /// In ar, this message translates to:
  /// **'الدور والفروع'**
  String get accessAndBranches;

  /// No description provided for @statusAndPermissions.
  ///
  /// In ar, this message translates to:
  /// **'الحالة والصلاحيات'**
  String get statusAndPermissions;

  /// No description provided for @effectivePermissions.
  ///
  /// In ar, this message translates to:
  /// **'ملخص الصلاحيات الفعلية'**
  String get effectivePermissions;

  /// No description provided for @assignAtLeastBranch.
  ///
  /// In ar, this message translates to:
  /// **'اختر فرعًا نشطًا واحدًا على الأقل.'**
  String get assignAtLeastBranch;

  /// No description provided for @ownerAllBranches.
  ///
  /// In ar, this message translates to:
  /// **'جميع الفروع'**
  String get ownerAllBranches;

  /// No description provided for @selectPreferredBranch.
  ///
  /// In ar, this message translates to:
  /// **'اختر الفرع الافتراضي'**
  String get selectPreferredBranch;

  /// No description provided for @temporaryPassword.
  ///
  /// In ar, this message translates to:
  /// **'كلمة مرور مؤقتة'**
  String get temporaryPassword;

  /// No description provided for @generateTemporaryPassword.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء كلمة مرور مؤقتة'**
  String get generateTemporaryPassword;

  /// No description provided for @temporaryPasswordShownOnce.
  ///
  /// In ar, this message translates to:
  /// **'تظهر كلمة المرور مرة واحدة بعد الحفظ. سلّمها للموظف مباشرةً، وسيُطلب منه تغييرها عند أول تسجيل دخول.'**
  String get temporaryPasswordShownOnce;

  /// No description provided for @passwordStrengthHint.
  ///
  /// In ar, this message translates to:
  /// **'12 حرفًا على الأقل'**
  String get passwordStrengthHint;

  /// No description provided for @saveUser.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الحساب'**
  String get saveUser;

  /// No description provided for @cancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get cancel;

  /// No description provided for @refresh.
  ///
  /// In ar, this message translates to:
  /// **'تحديث'**
  String get refresh;

  /// No description provided for @noUsersFound.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد حسابات مطابقة.'**
  String get noUsersFound;

  /// No description provided for @noAuditEntries.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تغييرات إدارية مسجلة.'**
  String get noAuditEntries;

  /// No description provided for @usernameAlreadyUsed.
  ///
  /// In ar, this message translates to:
  /// **'اسم تسجيل الدخول مستخدم بالفعل.'**
  String get usernameAlreadyUsed;

  /// No description provided for @egyptianPhoneInvalid.
  ///
  /// In ar, this message translates to:
  /// **'أدخل رقم هاتف محمول مصريًا صحيحًا أو اترك الحقل فارغًا.'**
  String get egyptianPhoneInvalid;

  /// No description provided for @userSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ الحساب. راجع البيانات وحاول مرة أخرى.'**
  String get userSaveFailed;

  /// No description provided for @userActionDenied.
  ///
  /// In ar, this message translates to:
  /// **'ليس لديك صلاحية لتنفيذ هذا الإجراء.'**
  String get userActionDenied;

  /// No description provided for @userSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ بيانات الموظف.'**
  String get userSaved;

  /// No description provided for @userCreated.
  ///
  /// In ar, this message translates to:
  /// **'تم إنشاء حساب الموظف.'**
  String get userCreated;

  /// No description provided for @confirmDisableTitle.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف حساب الموظف؟'**
  String get confirmDisableTitle;

  /// No description provided for @confirmDisableBody.
  ///
  /// In ar, this message translates to:
  /// **'لن يتمكن الموظف من تسجيل الدخول، وستظل سجلات نشاطه محفوظة.'**
  String get confirmDisableBody;

  /// No description provided for @confirmRevokeTitle.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد تغيير الدور أو الفرع'**
  String get confirmRevokeTitle;

  /// No description provided for @confirmRevokeBody.
  ///
  /// In ar, this message translates to:
  /// **'قد يفقد الموظف صلاحية الوصول إلى بعض الشاشات أو الفروع. هل تريد المتابعة؟'**
  String get confirmRevokeBody;

  /// No description provided for @disableAccount.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف الحساب'**
  String get disableAccount;

  /// No description provided for @enableAccount.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل الحساب'**
  String get enableAccount;

  /// No description provided for @resetPasswordAction.
  ///
  /// In ar, this message translates to:
  /// **'إعادة تعيين كلمة المرور'**
  String get resetPasswordAction;

  /// No description provided for @passwordResetDone.
  ///
  /// In ar, this message translates to:
  /// **'تم إنشاء كلمة مرور مؤقتة جديدة. سلّمها للموظف مباشرةً.'**
  String get passwordResetDone;

  /// No description provided for @profile.
  ///
  /// In ar, this message translates to:
  /// **'ملفي الشخصي'**
  String get profile;

  /// No description provided for @saveProfile.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الملف الشخصي'**
  String get saveProfile;

  /// No description provided for @changePassword.
  ///
  /// In ar, this message translates to:
  /// **'تغيير كلمة المرور'**
  String get changePassword;

  /// No description provided for @currentPassword.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور الحالية'**
  String get currentPassword;

  /// No description provided for @newPassword.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور الجديدة'**
  String get newPassword;

  /// No description provided for @confirmPassword.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد كلمة المرور'**
  String get confirmPassword;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In ar, this message translates to:
  /// **'كلمتا المرور غير متطابقتين.'**
  String get passwordsDoNotMatch;

  /// No description provided for @profileSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الملف الشخصي.'**
  String get profileSaved;

  /// No description provided for @profileSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ الملف الشخصي. تحقق من كلمة المرور الحالية وحاول مجددًا.'**
  String get profileSaveFailed;

  /// No description provided for @requiredPasswordTitle.
  ///
  /// In ar, this message translates to:
  /// **'يجب تغيير كلمة المرور'**
  String get requiredPasswordTitle;

  /// No description provided for @requiredPasswordText.
  ///
  /// In ar, this message translates to:
  /// **'تم تعيين كلمة مرور مؤقتة لهذا الحساب. غيّرها الآن للمتابعة إلى أحد الفروع.'**
  String get requiredPasswordText;

  /// No description provided for @temporaryPasswordIncorrect.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور المؤقتة غير صحيحة.'**
  String get temporaryPasswordIncorrect;

  /// No description provided for @passwordChanged.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث كلمة المرور.'**
  String get passwordChanged;

  /// No description provided for @auditActor.
  ///
  /// In ar, this message translates to:
  /// **'بواسطة'**
  String get auditActor;

  /// No description provided for @auditAction.
  ///
  /// In ar, this message translates to:
  /// **'الإجراء'**
  String get auditAction;

  /// No description provided for @auditTarget.
  ///
  /// In ar, this message translates to:
  /// **'السجل'**
  String get auditTarget;

  /// No description provided for @auditDate.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ والوقت'**
  String get auditDate;

  /// No description provided for @auditBranch.
  ///
  /// In ar, this message translates to:
  /// **'الفرع'**
  String get auditBranch;

  /// No description provided for @userRoleOwner.
  ///
  /// In ar, this message translates to:
  /// **'مالك النظام'**
  String get userRoleOwner;

  /// No description provided for @userRoleManager.
  ///
  /// In ar, this message translates to:
  /// **'مدير الفرع'**
  String get userRoleManager;

  /// No description provided for @userRoleStaff.
  ///
  /// In ar, this message translates to:
  /// **'موظف'**
  String get userRoleStaff;

  /// No description provided for @status.
  ///
  /// In ar, this message translates to:
  /// **'الحالة'**
  String get status;

  /// No description provided for @roleAssignedBranches.
  ///
  /// In ar, this message translates to:
  /// **'الفروع المصرح بها'**
  String get roleAssignedBranches;

  /// No description provided for @defaultBranch.
  ///
  /// In ar, this message translates to:
  /// **'الفرع الافتراضي'**
  String get defaultBranch;

  /// No description provided for @auditBootstrap.
  ///
  /// In ar, this message translates to:
  /// **'إعداد حساب المالك الأول'**
  String get auditBootstrap;

  /// No description provided for @auditBranchAccessGranted.
  ///
  /// In ar, this message translates to:
  /// **'منح صلاحية الوصول إلى الفرع'**
  String get auditBranchAccessGranted;

  /// No description provided for @auditBranchAccessRevoked.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء صلاحية الوصول إلى الفرع'**
  String get auditBranchAccessRevoked;

  /// No description provided for @auditUserCreated.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء حساب موظف'**
  String get auditUserCreated;

  /// No description provided for @auditAccountUpdated.
  ///
  /// In ar, this message translates to:
  /// **'تحديث دور الموظف أو صلاحياته'**
  String get auditAccountUpdated;

  /// No description provided for @auditPasswordReset.
  ///
  /// In ar, this message translates to:
  /// **'إعادة تعيين كلمة مرور الموظف'**
  String get auditPasswordReset;

  /// No description provided for @auditProfileUpdated.
  ///
  /// In ar, this message translates to:
  /// **'تحديث الملف الشخصي'**
  String get auditProfileUpdated;

  /// No description provided for @auditPasswordChanged.
  ///
  /// In ar, this message translates to:
  /// **'تغيير كلمة المرور'**
  String get auditPasswordChanged;

  /// No description provided for @clear.
  ///
  /// In ar, this message translates to:
  /// **'مسح'**
  String get clear;

  /// No description provided for @createdAt.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الإنشاء'**
  String get createdAt;

  /// No description provided for @nextPage.
  ///
  /// In ar, this message translates to:
  /// **'الصفحة التالية'**
  String get nextPage;

  /// No description provided for @previousPage.
  ///
  /// In ar, this message translates to:
  /// **'الصفحة السابقة'**
  String get previousPage;

  /// No description provided for @resultsCount.
  ///
  /// In ar, this message translates to:
  /// **'النتائج: {arg0}'**
  String resultsCount(String arg0);

  /// No description provided for @continueAction.
  ///
  /// In ar, this message translates to:
  /// **'متابعة'**
  String get continueAction;

  /// No description provided for @egyptianPhoneOptionalHint.
  ///
  /// In ar, this message translates to:
  /// **'أدخل رقم هاتف محمول مصريًا أو اترك الحقل فارغًا.'**
  String get egyptianPhoneOptionalHint;

  /// No description provided for @bootstrapCredentialNotice.
  ///
  /// In ar, this message translates to:
  /// **'أقرّ بأن بيانات الدخول خاصة وسأحفظها بأمان.'**
  String get bootstrapCredentialNotice;

  /// No description provided for @bootstrapAckRequired.
  ///
  /// In ar, this message translates to:
  /// **'يرجى تأكيد مسؤوليتك عن حفظ بيانات الدخول.'**
  String get bootstrapAckRequired;

  /// No description provided for @userPermissionsTab.
  ///
  /// In ar, this message translates to:
  /// **'صلاحيات المستخدم'**
  String get userPermissionsTab;

  /// No description provided for @permissionEmployee.
  ///
  /// In ar, this message translates to:
  /// **'الموظف'**
  String get permissionEmployee;

  /// No description provided for @permissionScreenVisibility.
  ///
  /// In ar, this message translates to:
  /// **'إظهار الشاشة'**
  String get permissionScreenVisibility;

  /// No description provided for @permissionSelectAll.
  ///
  /// In ar, this message translates to:
  /// **'تحديد كل الصلاحيات المتاحة'**
  String get permissionSelectAll;

  /// No description provided for @permissionResetDefaults.
  ///
  /// In ar, this message translates to:
  /// **'استعادة صلاحيات الدور الافتراضية'**
  String get permissionResetDefaults;

  /// No description provided for @permissionSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الصلاحيات'**
  String get permissionSave;

  /// No description provided for @permissionSaveSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ صلاحيات الموظف بنجاح'**
  String get permissionSaveSuccess;

  /// No description provided for @permissionDefaultsRestored.
  ///
  /// In ar, this message translates to:
  /// **'تم استعادة صلاحيات الدور الافتراضية'**
  String get permissionDefaultsRestored;

  /// No description provided for @permissionOwnerOnly.
  ///
  /// In ar, this message translates to:
  /// **'للمالك فقط'**
  String get permissionOwnerOnly;

  /// No description provided for @permissionOwnerOnlyExplanation.
  ///
  /// In ar, this message translates to:
  /// **'هذه العمليات محمية ولا يمكن تفويضها لموظف آخر.'**
  String get permissionOwnerOnlyExplanation;

  /// No description provided for @noStaffForPermissions.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد موظفون نشطون لتخصيص الصلاحيات.'**
  String get noStaffForPermissions;

  /// No description provided for @permissionCreate.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء'**
  String get permissionCreate;

  /// No description provided for @permissionEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get permissionEdit;

  /// No description provided for @permissionDetails.
  ///
  /// In ar, this message translates to:
  /// **'عرض التفاصيل'**
  String get permissionDetails;

  /// No description provided for @permissionRenew.
  ///
  /// In ar, this message translates to:
  /// **'تجديد الاشتراك'**
  String get permissionRenew;

  /// No description provided for @permissionRecordPayment.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل دفعة'**
  String get permissionRecordPayment;

  /// No description provided for @permissionRefund.
  ///
  /// In ar, this message translates to:
  /// **'رد مبلغ'**
  String get permissionRefund;

  /// No description provided for @permissionAdjustBalance.
  ///
  /// In ar, this message translates to:
  /// **'تسوية الرصيد'**
  String get permissionAdjustBalance;

  /// No description provided for @permissionFreeze.
  ///
  /// In ar, this message translates to:
  /// **'تجميد العضوية'**
  String get permissionFreeze;

  /// No description provided for @permissionCancelFreeze.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء التجميد'**
  String get permissionCancelFreeze;

  /// No description provided for @permissionCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get permissionCancel;

  /// No description provided for @permissionRestore.
  ///
  /// In ar, this message translates to:
  /// **'استعادة'**
  String get permissionRestore;

  /// No description provided for @permissionArchive.
  ///
  /// In ar, this message translates to:
  /// **'أرشفة'**
  String get permissionArchive;

  /// No description provided for @permissionPrint.
  ///
  /// In ar, this message translates to:
  /// **'طباعة'**
  String get permissionPrint;

  /// No description provided for @permissionQr.
  ///
  /// In ar, this message translates to:
  /// **'عرض رمز QR'**
  String get permissionQr;

  /// No description provided for @permissionCreateSubscription.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء اشتراك'**
  String get permissionCreateSubscription;

  /// No description provided for @permissionCorrectSubscription.
  ///
  /// In ar, this message translates to:
  /// **'تصحيح بيانات الاشتراك'**
  String get permissionCorrectSubscription;

  /// No description provided for @permissionCheckIn.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل حضور'**
  String get permissionCheckIn;

  /// No description provided for @permissionCheckOut.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل انصراف'**
  String get permissionCheckOut;

  /// No description provided for @permissionAttendanceOverride.
  ///
  /// In ar, this message translates to:
  /// **'تجاوز حالة العضوية'**
  String get permissionAttendanceOverride;

  /// No description provided for @permissionAttendanceHistory.
  ///
  /// In ar, this message translates to:
  /// **'عرض سجل الحضور'**
  String get permissionAttendanceHistory;

  /// No description provided for @permissionChangeStatus.
  ///
  /// In ar, this message translates to:
  /// **'تغيير الحالة'**
  String get permissionChangeStatus;

  /// No description provided for @permissionDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف أو أرشفة'**
  String get permissionDelete;

  /// No description provided for @permissionManageSessionPrices.
  ///
  /// In ar, this message translates to:
  /// **'إدارة أسعار الحصص'**
  String get permissionManageSessionPrices;

  /// No description provided for @permissionFinancialData.
  ///
  /// In ar, this message translates to:
  /// **'عرض البيانات المالية'**
  String get permissionFinancialData;

  /// No description provided for @permissionExport.
  ///
  /// In ar, this message translates to:
  /// **'تصدير التقارير'**
  String get permissionExport;

  /// No description provided for @permissionManageBranches.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الفروع'**
  String get permissionManageBranches;

  /// No description provided for @permissionClassifyMembers.
  ///
  /// In ar, this message translates to:
  /// **'تصنيف الأعضاء'**
  String get permissionClassifyMembers;

  /// No description provided for @permissionManageSettings.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الإعدادات'**
  String get permissionManageSettings;

  /// No description provided for @permissionManageProducts.
  ///
  /// In ar, this message translates to:
  /// **'إدارة المنتجات'**
  String get permissionManageProducts;

  /// No description provided for @permissionSell.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل بيع'**
  String get permissionSell;

  /// No description provided for @permissionCollect.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل تحصيل'**
  String get permissionCollect;

  /// No description provided for @permissionManagePurchases.
  ///
  /// In ar, this message translates to:
  /// **'إدارة المشتريات'**
  String get permissionManagePurchases;

  /// No description provided for @permissionManageInventory.
  ///
  /// In ar, this message translates to:
  /// **'إدارة المخزون'**
  String get permissionManageInventory;

  /// No description provided for @permissionManageCustomers.
  ///
  /// In ar, this message translates to:
  /// **'إدارة العملاء'**
  String get permissionManageCustomers;

  /// No description provided for @permissionManageReturns.
  ///
  /// In ar, this message translates to:
  /// **'إدارة المرتجعات'**
  String get permissionManageReturns;

  /// No description provided for @permissionManageUserAccounts.
  ///
  /// In ar, this message translates to:
  /// **'إدارة حسابات المستخدمين'**
  String get permissionManageUserAccounts;

  /// No description provided for @permissionManagePermissions.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الصلاحيات'**
  String get permissionManagePermissions;

  /// No description provided for @permissionViewAudit.
  ///
  /// In ar, this message translates to:
  /// **'عرض سجل التدقيق'**
  String get permissionViewAudit;

  /// No description provided for @permissionAction.
  ///
  /// In ar, this message translates to:
  /// **'إجراء'**
  String get permissionAction;

  /// No description provided for @permissionActionsControl.
  ///
  /// In ar, this message translates to:
  /// **'حدد الإجراءات المسموح بها لهذه الشاشة'**
  String get permissionActionsControl;

  /// No description provided for @permissionKeepOneScreen.
  ///
  /// In ar, this message translates to:
  /// **'يجب أن تظل شاشة واحدة على الأقل متاحة.'**
  String get permissionKeepOneScreen;

  /// No description provided for @permissionDiscount.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق الخصومات'**
  String get permissionDiscount;

  /// No description provided for @expensesTitle.
  ///
  /// In ar, this message translates to:
  /// **'المصروفات'**
  String get expensesTitle;

  /// No description provided for @expensesSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل ومراجعة مصروفات الفرع وأثرها المالي'**
  String get expensesSubtitle;

  /// No description provided for @expenseAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة مصروف'**
  String get expenseAdd;

  /// No description provided for @expenseEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل المصروف'**
  String get expenseEdit;

  /// No description provided for @expenseDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل المصروف'**
  String get expenseDetails;

  /// No description provided for @expenseDescription.
  ///
  /// In ar, this message translates to:
  /// **'وصف المصروف'**
  String get expenseDescription;

  /// No description provided for @expenseDate.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ المصروف'**
  String get expenseDate;

  /// No description provided for @expenseSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل المصروف'**
  String get expenseSaved;

  /// No description provided for @expenseUpdated.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث المصروف'**
  String get expenseUpdated;

  /// No description provided for @expenseVoided.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء المصروف مع حفظ سجله المالي'**
  String get expenseVoided;

  /// No description provided for @expenseVoidAction.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء المصروف'**
  String get expenseVoidAction;

  /// No description provided for @expenseVoidConfirm.
  ///
  /// In ar, this message translates to:
  /// **'سيُستبعد المصروف من الإجماليات مع الاحتفاظ بسجله وسبب الإلغاء.'**
  String get expenseVoidConfirm;

  /// No description provided for @expenseVoidReason.
  ///
  /// In ar, this message translates to:
  /// **'سبب الإلغاء'**
  String get expenseVoidReason;

  /// No description provided for @expenseVoidReasonHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب سببًا واضحًا ومختصرًا'**
  String get expenseVoidReasonHint;

  /// No description provided for @expenseVoidedStatus.
  ///
  /// In ar, this message translates to:
  /// **'ملغي'**
  String get expenseVoidedStatus;

  /// No description provided for @expenseVoidedBy.
  ///
  /// In ar, this message translates to:
  /// **'ألغاه'**
  String get expenseVoidedBy;

  /// No description provided for @expenseCount.
  ///
  /// In ar, this message translates to:
  /// **'عدد المصروفات'**
  String get expenseCount;

  /// No description provided for @expensesTotal.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي المصروفات'**
  String get expensesTotal;

  /// No description provided for @expensesEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد مصروفات تطابق البحث'**
  String get expensesEmpty;

  /// No description provided for @expenseRequired.
  ///
  /// In ar, this message translates to:
  /// **'هذا الحقل مطلوب'**
  String get expenseRequired;

  /// No description provided for @expenseDescriptionTooLong.
  ///
  /// In ar, this message translates to:
  /// **'يجب ألا يتجاوز الوصف 180 حرفًا'**
  String get expenseDescriptionTooLong;

  /// No description provided for @expenseInvalidAmount.
  ///
  /// In ar, this message translates to:
  /// **'أدخل مبلغًا صحيحًا أكبر من صفر'**
  String get expenseInvalidAmount;

  /// No description provided for @expensePermissionDenied.
  ///
  /// In ar, this message translates to:
  /// **'ليس لديك صلاحية تنفيذ هذا الإجراء للمصروف'**
  String get expensePermissionDenied;

  /// No description provided for @expenseInvalidPage.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات الصفحة غير صحيحة'**
  String get expenseInvalidPage;

  /// No description provided for @expenseInvalidFilter.
  ///
  /// In ar, this message translates to:
  /// **'فلاتر المصروفات غير صحيحة'**
  String get expenseInvalidFilter;

  /// No description provided for @expenseNotFound.
  ///
  /// In ar, this message translates to:
  /// **'المصروف غير موجود في هذا الفرع'**
  String get expenseNotFound;

  /// No description provided for @expenseAlreadyVoided.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء هذا المصروف مسبقًا'**
  String get expenseAlreadyVoided;

  /// No description provided for @expenseConflict.
  ///
  /// In ar, this message translates to:
  /// **'تغيّر المصروف منذ فتحه. حدّث البيانات ثم حاول مرة أخرى'**
  String get expenseConflict;

  /// No description provided for @expenseIdempotencyConflict.
  ///
  /// In ar, this message translates to:
  /// **'أُعيد استخدام معرّف العملية مع بيانات مختلفة'**
  String get expenseIdempotencyConflict;

  /// No description provided for @expenseInvalidDescription.
  ///
  /// In ar, this message translates to:
  /// **'راجع وصف المصروف والملاحظات'**
  String get expenseInvalidDescription;

  /// No description provided for @expenseInvalidMethod.
  ///
  /// In ar, this message translates to:
  /// **'طريقة دفع المصروف غير مدعومة'**
  String get expenseInvalidMethod;

  /// No description provided for @expenseFutureDate.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن تسجيل مصروف بتاريخ مستقبلي'**
  String get expenseFutureDate;

  /// No description provided for @expenseInvalidVoidReason.
  ///
  /// In ar, this message translates to:
  /// **'سبب الإلغاء مطلوب ولا يتجاوز 240 حرفًا'**
  String get expenseInvalidVoidReason;

  /// No description provided for @expenseCreate.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل مصروف'**
  String get expenseCreate;

  /// No description provided for @expenseEditPermission.
  ///
  /// In ar, this message translates to:
  /// **'تعديل المصروف'**
  String get expenseEditPermission;

  /// No description provided for @expenseVoidPermission.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء المصروف مع حفظ سجله'**
  String get expenseVoidPermission;

  /// No description provided for @permissionCreateExpense.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل المصروفات'**
  String get permissionCreateExpense;

  /// No description provided for @permissionEditExpense.
  ///
  /// In ar, this message translates to:
  /// **'تعديل المصروفات'**
  String get permissionEditExpense;

  /// No description provided for @permissionVoidExpense.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء المصروفات مع حفظ السجلات'**
  String get permissionVoidExpense;

  /// No description provided for @refreshExpenses.
  ///
  /// In ar, this message translates to:
  /// **'تحديث المصروفات'**
  String get refreshExpenses;

  /// No description provided for @searchExpenses.
  ///
  /// In ar, this message translates to:
  /// **'بحث في المصروفات'**
  String get searchExpenses;

  /// No description provided for @netAfterRefundsAndExpenses.
  ///
  /// In ar, this message translates to:
  /// **'صافي التحصيل بعد المبالغ المستردة والمصروفات'**
  String get netAfterRefundsAndExpenses;

  /// No description provided for @currencyEgp.
  ///
  /// In ar, this message translates to:
  /// **'جنيه مصري'**
  String get currencyEgp;

  /// No description provided for @allExpenseMethods.
  ///
  /// In ar, this message translates to:
  /// **'كل طرق الدفع'**
  String get allExpenseMethods;

  /// No description provided for @memberPhoto.
  ///
  /// In ar, this message translates to:
  /// **'الصورة الشخصية'**
  String get memberPhoto;

  /// No description provided for @memberPhotoOptionalHint.
  ///
  /// In ar, this message translates to:
  /// **'اختياري — اختر صورة من الجهاز أو التقط صورة بالكاميرا'**
  String get memberPhotoOptionalHint;

  /// No description provided for @choosePhotoFromDevice.
  ///
  /// In ar, this message translates to:
  /// **'اختيار صورة من الجهاز'**
  String get choosePhotoFromDevice;

  /// No description provided for @takeMemberPhoto.
  ///
  /// In ar, this message translates to:
  /// **'فتح الكاميرا'**
  String get takeMemberPhoto;

  /// No description provided for @changeMemberPhoto.
  ///
  /// In ar, this message translates to:
  /// **'تغيير الصورة'**
  String get changeMemberPhoto;

  /// No description provided for @removeMemberPhoto.
  ///
  /// In ar, this message translates to:
  /// **'حذف الصورة'**
  String get removeMemberPhoto;

  /// No description provided for @saveMemberPhoto.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الصورة'**
  String get saveMemberPhoto;

  /// No description provided for @cancelPhotoEditing.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get cancelPhotoEditing;

  /// No description provided for @memberPhotoPreview.
  ///
  /// In ar, this message translates to:
  /// **'معاينة الصورة'**
  String get memberPhotoPreview;

  /// No description provided for @memberPhotoNotSelected.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم اختيار صورة'**
  String get memberPhotoNotSelected;

  /// No description provided for @memberPhotoCameraUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد كاميرا متاحة على هذا الجهاز.'**
  String get memberPhotoCameraUnavailable;

  /// No description provided for @memberPhotoCameraError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تشغيل الكاميرا. تحقق من توصيلها وصلاحيات Windows.'**
  String get memberPhotoCameraError;

  /// No description provided for @memberPhotoUnsupportedFormat.
  ///
  /// In ar, this message translates to:
  /// **'اختر صورة بصيغة JPG أو PNG أو WebP.'**
  String get memberPhotoUnsupportedFormat;

  /// No description provided for @memberPhotoInvalidImage.
  ///
  /// In ar, this message translates to:
  /// **'تعذر قراءة الصورة. اختر ملف صورة صالحًا.'**
  String get memberPhotoInvalidImage;

  /// No description provided for @memberPhotoTooLarge.
  ///
  /// In ar, this message translates to:
  /// **'حجم الصورة كبير. الحد الأقصى 8 ميجابايت قبل الضغط.'**
  String get memberPhotoTooLarge;

  /// No description provided for @memberPhotoCapture.
  ///
  /// In ar, this message translates to:
  /// **'التقاط الصورة'**
  String get memberPhotoCapture;

  /// No description provided for @memberPhotoRetake.
  ///
  /// In ar, this message translates to:
  /// **'إعادة الالتقاط'**
  String get memberPhotoRetake;

  /// No description provided for @memberPhotoCameraReady.
  ///
  /// In ar, this message translates to:
  /// **'الكاميرا جاهزة'**
  String get memberPhotoCameraReady;

  /// No description provided for @memberPhotoSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الصورة الشخصية.'**
  String get memberPhotoSaved;

  /// No description provided for @memberPhotoRemoved.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف الصورة الشخصية.'**
  String get memberPhotoRemoved;

  /// No description provided for @memberPhotoStorageLocation.
  ///
  /// In ar, this message translates to:
  /// **'تُحفظ الصور محليًا على هذا الجهاز.'**
  String get memberPhotoStorageLocation;

  /// No description provided for @supportedMemberPhotoFormats.
  ///
  /// In ar, this message translates to:
  /// **'صور JPG أو PNG أو WebP'**
  String get supportedMemberPhotoFormats;

  /// No description provided for @trainingAndNutrition.
  ///
  /// In ar, this message translates to:
  /// **'التدريب والتغذية'**
  String get trainingAndNutrition;

  /// No description provided for @trainingExercises.
  ///
  /// In ar, this message translates to:
  /// **'التمارين'**
  String get trainingExercises;

  /// No description provided for @trainingMuscles.
  ///
  /// In ar, this message translates to:
  /// **'العضلات'**
  String get trainingMuscles;

  /// No description provided for @trainingFoods.
  ///
  /// In ar, this message translates to:
  /// **'المواد الغذائية'**
  String get trainingFoods;

  /// No description provided for @trainingExercisesSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'إدارة مكتبة التمارين والمعدات وخطوات الأداء.'**
  String get trainingExercisesSubtitle;

  /// No description provided for @trainingMusclesSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'إدارة مجموعات العضلات وتصنيفها وربطها بالتمارين.'**
  String get trainingMusclesSubtitle;

  /// No description provided for @trainingFoodsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الأطعمة والقيم الغذائية لكل حصة.'**
  String get trainingFoodsSubtitle;

  /// No description provided for @trainingAddExercise.
  ///
  /// In ar, this message translates to:
  /// **'إضافة تمرين'**
  String get trainingAddExercise;

  /// No description provided for @trainingAddMuscle.
  ///
  /// In ar, this message translates to:
  /// **'إضافة عضلة'**
  String get trainingAddMuscle;

  /// No description provided for @trainingAddFood.
  ///
  /// In ar, this message translates to:
  /// **'إضافة مادة غذائية'**
  String get trainingAddFood;

  /// No description provided for @trainingEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get trainingEdit;

  /// No description provided for @trainingDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف'**
  String get trainingDelete;

  /// No description provided for @trainingDetails.
  ///
  /// In ar, this message translates to:
  /// **'التفاصيل'**
  String get trainingDetails;

  /// No description provided for @trainingInstructionsAndTips.
  ///
  /// In ar, this message translates to:
  /// **'التعليمات والإرشادات'**
  String get trainingInstructionsAndTips;

  /// No description provided for @trainingDescriptions.
  ///
  /// In ar, this message translates to:
  /// **'الوصف'**
  String get trainingDescriptions;

  /// No description provided for @foodNutritionValues.
  ///
  /// In ar, this message translates to:
  /// **'القيم الغذائية للحصة'**
  String get foodNutritionValues;

  /// No description provided for @yes.
  ///
  /// In ar, this message translates to:
  /// **'نعم'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In ar, this message translates to:
  /// **'لا'**
  String get no;

  /// No description provided for @trainingRefresh.
  ///
  /// In ar, this message translates to:
  /// **'تحديث البيانات'**
  String get trainingRefresh;

  /// No description provided for @trainingSearch.
  ///
  /// In ar, this message translates to:
  /// **'بحث في السجلات'**
  String get trainingSearch;

  /// No description provided for @trainingStatusAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get trainingStatusAll;

  /// No description provided for @trainingStatusActive.
  ///
  /// In ar, this message translates to:
  /// **'النشطة'**
  String get trainingStatusActive;

  /// No description provided for @trainingStatusInactive.
  ///
  /// In ar, this message translates to:
  /// **'الموقوفة'**
  String get trainingStatusInactive;

  /// No description provided for @trainingStatusArchived.
  ///
  /// In ar, this message translates to:
  /// **'المؤرشفة'**
  String get trainingStatusArchived;

  /// No description provided for @trainingNoResults.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد سجلات مطابقة.'**
  String get trainingNoResults;

  /// No description provided for @trainingLoadError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل البيانات. أعد المحاولة.'**
  String get trainingLoadError;

  /// No description provided for @trainingSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get trainingSave;

  /// No description provided for @trainingCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get trainingCancel;

  /// No description provided for @trainingConfirmDelete.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الحذف'**
  String get trainingConfirmDelete;

  /// No description provided for @trainingDeletePrompt.
  ///
  /// In ar, this message translates to:
  /// **'هل تريد حذف هذا السجل؟'**
  String get trainingDeletePrompt;

  /// No description provided for @trainingCreated.
  ///
  /// In ar, this message translates to:
  /// **'تمت الإضافة بنجاح.'**
  String get trainingCreated;

  /// No description provided for @trainingUpdated.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ التعديلات.'**
  String get trainingUpdated;

  /// No description provided for @trainingDeleted.
  ///
  /// In ar, this message translates to:
  /// **'تم الحذف.'**
  String get trainingDeleted;

  /// No description provided for @trainingArchived.
  ///
  /// In ar, this message translates to:
  /// **'السجل مرتبط بتمارين، لذا تم إيقافه وأرشفته للحفاظ على البيانات.'**
  String get trainingArchived;

  /// No description provided for @trainingArabicName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم بالعربية'**
  String get trainingArabicName;

  /// No description provided for @trainingEnglishName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم بالإنجليزية'**
  String get trainingEnglishName;

  /// No description provided for @trainingCategory.
  ///
  /// In ar, this message translates to:
  /// **'التصنيف'**
  String get trainingCategory;

  /// No description provided for @trainingBodyPart.
  ///
  /// In ar, this message translates to:
  /// **'المنطقة'**
  String get trainingBodyPart;

  /// No description provided for @trainingDescriptionArabic.
  ///
  /// In ar, this message translates to:
  /// **'الوصف بالعربية'**
  String get trainingDescriptionArabic;

  /// No description provided for @trainingDescriptionEnglish.
  ///
  /// In ar, this message translates to:
  /// **'الوصف بالإنجليزية'**
  String get trainingDescriptionEnglish;

  /// No description provided for @trainingIcon.
  ///
  /// In ar, this message translates to:
  /// **'اسم الأيقونة'**
  String get trainingIcon;

  /// No description provided for @trainingEquipment.
  ///
  /// In ar, this message translates to:
  /// **'المعدات'**
  String get trainingEquipment;

  /// No description provided for @trainingDifficulty.
  ///
  /// In ar, this message translates to:
  /// **'المستوى'**
  String get trainingDifficulty;

  /// No description provided for @trainingMovementPattern.
  ///
  /// In ar, this message translates to:
  /// **'نمط الحركة'**
  String get trainingMovementPattern;

  /// No description provided for @trainingTargetMuscle.
  ///
  /// In ar, this message translates to:
  /// **'العضلة المستهدفة'**
  String get trainingTargetMuscle;

  /// No description provided for @trainingNoMuscle.
  ///
  /// In ar, this message translates to:
  /// **'بدون عضلة محددة'**
  String get trainingNoMuscle;

  /// No description provided for @trainingArchivedTargetMuscle.
  ///
  /// In ar, this message translates to:
  /// **'العضلة المرتبطة الحالية غير نشطة أو غير متاحة'**
  String get trainingArchivedTargetMuscle;

  /// No description provided for @trainingSecondaryMuscles.
  ///
  /// In ar, this message translates to:
  /// **'العضلات المساعدة (JSON)'**
  String get trainingSecondaryMuscles;

  /// No description provided for @trainingInstructionsArabic.
  ///
  /// In ar, this message translates to:
  /// **'خطوات الأداء بالعربية (JSON)'**
  String get trainingInstructionsArabic;

  /// No description provided for @trainingInstructionsEnglish.
  ///
  /// In ar, this message translates to:
  /// **'خطوات الأداء بالإنجليزية (JSON)'**
  String get trainingInstructionsEnglish;

  /// No description provided for @trainingTipsArabic.
  ///
  /// In ar, this message translates to:
  /// **'نصائح بالعربية (JSON)'**
  String get trainingTipsArabic;

  /// No description provided for @trainingTipsEnglish.
  ///
  /// In ar, this message translates to:
  /// **'نصائح بالإنجليزية (JSON)'**
  String get trainingTipsEnglish;

  /// No description provided for @trainingMistakesArabic.
  ///
  /// In ar, this message translates to:
  /// **'الأخطاء الشائعة بالعربية (JSON)'**
  String get trainingMistakesArabic;

  /// No description provided for @trainingMistakesEnglish.
  ///
  /// In ar, this message translates to:
  /// **'الأخطاء الشائعة بالإنجليزية (JSON)'**
  String get trainingMistakesEnglish;

  /// No description provided for @trainingSetsRange.
  ///
  /// In ar, this message translates to:
  /// **'مجموعات مقترحة'**
  String get trainingSetsRange;

  /// No description provided for @trainingRepsRange.
  ///
  /// In ar, this message translates to:
  /// **'تكرارات مقترحة'**
  String get trainingRepsRange;

  /// No description provided for @trainingRestSeconds.
  ///
  /// In ar, this message translates to:
  /// **'الراحة بالثواني'**
  String get trainingRestSeconds;

  /// No description provided for @trainingTempo.
  ///
  /// In ar, this message translates to:
  /// **'إيقاع التمرين'**
  String get trainingTempo;

  /// No description provided for @trainingVideoUrl.
  ///
  /// In ar, this message translates to:
  /// **'رابط فيديو'**
  String get trainingVideoUrl;

  /// No description provided for @trainingHighImpact.
  ///
  /// In ar, this message translates to:
  /// **'تمرين عالي التأثير'**
  String get trainingHighImpact;

  /// No description provided for @foodServingSize.
  ///
  /// In ar, this message translates to:
  /// **'حجم الحصة'**
  String get foodServingSize;

  /// No description provided for @foodServingUnit.
  ///
  /// In ar, this message translates to:
  /// **'وحدة الحصة'**
  String get foodServingUnit;

  /// No description provided for @foodCalories.
  ///
  /// In ar, this message translates to:
  /// **'السعرات الحرارية'**
  String get foodCalories;

  /// No description provided for @foodProtein.
  ///
  /// In ar, this message translates to:
  /// **'البروتين (جم)'**
  String get foodProtein;

  /// No description provided for @foodCarbs.
  ///
  /// In ar, this message translates to:
  /// **'الكربوهيدرات (جم)'**
  String get foodCarbs;

  /// No description provided for @foodFat.
  ///
  /// In ar, this message translates to:
  /// **'الدهون (جم)'**
  String get foodFat;

  /// No description provided for @foodFiber.
  ///
  /// In ar, this message translates to:
  /// **'الألياف (جم)'**
  String get foodFiber;

  /// No description provided for @foodSugar.
  ///
  /// In ar, this message translates to:
  /// **'السكر (جم)'**
  String get foodSugar;

  /// No description provided for @foodSodium.
  ///
  /// In ar, this message translates to:
  /// **'الصوديوم (ملجم)'**
  String get foodSodium;

  /// No description provided for @foodCategory.
  ///
  /// In ar, this message translates to:
  /// **'نوع الغذاء'**
  String get foodCategory;

  /// No description provided for @trainingRecordCount.
  ///
  /// In ar, this message translates to:
  /// **'عدد السجلات'**
  String get trainingRecordCount;

  /// No description provided for @trainingImageLibrary.
  ///
  /// In ar, this message translates to:
  /// **'مكتبة الصور'**
  String get trainingImageLibrary;

  /// No description provided for @trainingImageLibrarySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'صور موحدة قابلة لإعادة الاستخدام في المكتبات التدريبية والغذائية.'**
  String get trainingImageLibrarySubtitle;

  /// No description provided for @trainingImageUpload.
  ///
  /// In ar, this message translates to:
  /// **'رفع صورة'**
  String get trainingImageUpload;

  /// No description provided for @trainingImageSearch.
  ///
  /// In ar, this message translates to:
  /// **'بحث في مكتبة الصور'**
  String get trainingImageSearch;

  /// No description provided for @trainingImageNameAr.
  ///
  /// In ar, this message translates to:
  /// **'اسم الصورة بالعربية'**
  String get trainingImageNameAr;

  /// No description provided for @trainingImageNameEn.
  ///
  /// In ar, this message translates to:
  /// **'اسم الصورة بالإنجليزية'**
  String get trainingImageNameEn;

  /// No description provided for @trainingImageChoose.
  ///
  /// In ar, this message translates to:
  /// **'اختيار صورة'**
  String get trainingImageChoose;

  /// No description provided for @trainingImageSelect.
  ///
  /// In ar, this message translates to:
  /// **'استخدام الصورة'**
  String get trainingImageSelect;

  /// No description provided for @trainingImagePreview.
  ///
  /// In ar, this message translates to:
  /// **'معاينة'**
  String get trainingImagePreview;

  /// No description provided for @trainingImageNoResults.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد صور في المكتبة بعد.'**
  String get trainingImageNoResults;

  /// No description provided for @trainingImageNoAssigned.
  ///
  /// In ar, this message translates to:
  /// **'لم تُربط صورة بهذا العنصر بعد.'**
  String get trainingImageNoAssigned;

  /// No description provided for @trainingImageUsedCount.
  ///
  /// In ar, this message translates to:
  /// **'مرتبطة بـ {count} عناصر'**
  String trainingImageUsedCount(Object count);

  /// No description provided for @trainingImageUnused.
  ///
  /// In ar, this message translates to:
  /// **'غير مستخدمة'**
  String get trainingImageUnused;

  /// No description provided for @trainingImageDeleteUnused.
  ///
  /// In ar, this message translates to:
  /// **'حذف الصورة غير المستخدمة'**
  String get trainingImageDeleteUnused;

  /// No description provided for @trainingImageDeleteConfirm.
  ///
  /// In ar, this message translates to:
  /// **'حذف هذه الصورة نهائيًا من مكتبة الصور؟'**
  String get trainingImageDeleteConfirm;

  /// No description provided for @trainingImageRequiredMuscle.
  ///
  /// In ar, this message translates to:
  /// **'أضف صورة توضح موضع العضلة قبل الحفظ.'**
  String get trainingImageRequiredMuscle;

  /// No description provided for @trainingImageRequiredExercise.
  ///
  /// In ar, this message translates to:
  /// **'أضف صورة البداية وصورة النهاية للتمرين.'**
  String get trainingImageRequiredExercise;

  /// No description provided for @trainingImageRequiredFood.
  ///
  /// In ar, this message translates to:
  /// **'أضف صورة أساسية للمادة الغذائية.'**
  String get trainingImageRequiredFood;

  /// No description provided for @trainingImageMap.
  ///
  /// In ar, this message translates to:
  /// **'موضع العضلة'**
  String get trainingImageMap;

  /// No description provided for @trainingImageStart.
  ///
  /// In ar, this message translates to:
  /// **'وضعية البداية'**
  String get trainingImageStart;

  /// No description provided for @trainingImageEnd.
  ///
  /// In ar, this message translates to:
  /// **'وضعية النهاية'**
  String get trainingImageEnd;

  /// No description provided for @trainingImageCover.
  ///
  /// In ar, this message translates to:
  /// **'الصورة الأساسية'**
  String get trainingImageCover;

  /// No description provided for @trainingImageGallery.
  ///
  /// In ar, this message translates to:
  /// **'صور إضافية'**
  String get trainingImageGallery;

  /// No description provided for @trainingImageRemove.
  ///
  /// In ar, this message translates to:
  /// **'إزالة الصورة من العنصر'**
  String get trainingImageRemove;

  /// No description provided for @trainingImageUploadError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ الصورة. تحقق من الصيغة والمساحة ثم أعد المحاولة.'**
  String get trainingImageUploadError;

  /// No description provided for @trainingImageTooLarge.
  ///
  /// In ar, this message translates to:
  /// **'الصورة كبيرة جدًا. الحد الأقصى 16 ميجابايت.'**
  String get trainingImageTooLarge;

  /// No description provided for @trainingImageUnsupported.
  ///
  /// In ar, this message translates to:
  /// **'الصيغ المدعومة: JPG وPNG وWebP.'**
  String get trainingImageUnsupported;

  /// No description provided for @trainingImageInvalid.
  ///
  /// In ar, this message translates to:
  /// **'تعذر قراءة الصورة المحددة.'**
  String get trainingImageInvalid;

  /// No description provided for @trainingImageOpenError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر فتح ملف الصورة.'**
  String get trainingImageOpenError;

  /// No description provided for @trainingImageDimensions.
  ///
  /// In ar, this message translates to:
  /// **'{width} × {height}'**
  String trainingImageDimensions(Object height, Object width);

  /// No description provided for @trainingImageStorageInfo.
  ///
  /// In ar, this message translates to:
  /// **'تُحفظ الصور محليًا خارج مجلد التطبيق، وتُضغط وتُعاد الاستفادة من النسخة المطابقة تلقائيًا.'**
  String get trainingImageStorageInfo;

  /// No description provided for @trainingImageSource.
  ///
  /// In ar, this message translates to:
  /// **'مصدر الصورة'**
  String get trainingImageSource;

  /// No description provided for @trainingImageSourceUrl.
  ///
  /// In ar, this message translates to:
  /// **'رابط المصدر'**
  String get trainingImageSourceUrl;

  /// No description provided for @trainingImageLicense.
  ///
  /// In ar, this message translates to:
  /// **'الترخيص'**
  String get trainingImageLicense;

  /// No description provided for @trainingImageLicenseUrl.
  ///
  /// In ar, this message translates to:
  /// **'رابط الترخيص'**
  String get trainingImageLicenseUrl;

  /// No description provided for @trainingImageAttribution.
  ///
  /// In ar, this message translates to:
  /// **'الإسناد أو ملاحظة الاستخدام'**
  String get trainingImageAttribution;

  /// No description provided for @trainingImageCredit.
  ///
  /// In ar, this message translates to:
  /// **'اسم صاحب الصورة'**
  String get trainingImageCredit;

  /// No description provided for @trainingImageLicenseUnverified.
  ///
  /// In ar, this message translates to:
  /// **'مرفوعة من المستخدم · الترخيص غير متحقق'**
  String get trainingImageLicenseUnverified;

  /// No description provided for @trainingImageNoLicensedMatch.
  ///
  /// In ar, this message translates to:
  /// **'لم تُربط صورة مطابقة ومرخّصة للاستخدام التجاري بعد. يحتاج هذا العنصر إلى مراجعة الصور.'**
  String get trainingImageNoLicensedMatch;

  /// No description provided for @trainingImageCurationReview.
  ///
  /// In ar, this message translates to:
  /// **'مراجعة الصورة'**
  String get trainingImageCurationReview;

  /// No description provided for @trainingImageProvenance.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل المصدر والترخيص'**
  String get trainingImageProvenance;

  /// No description provided for @trainingImageSelectSource.
  ///
  /// In ar, this message translates to:
  /// **'يُحفظ مصدر الصورة وترخيصها مع كل صورة مستوردة إلى المكتبة.'**
  String get trainingImageSelectSource;

  /// No description provided for @workoutPlansTitle.
  ///
  /// In ar, this message translates to:
  /// **'أنظمة التدريب'**
  String get workoutPlansTitle;

  /// No description provided for @nutritionPlansTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأنظمة الغذائية'**
  String get nutritionPlansTitle;

  /// No description provided for @workoutPlansSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء خطط تدريبية محفوظة للأعضاء أو الأشخاص الخارجيين مع سجل الإصدارات.'**
  String get workoutPlansSubtitle;

  /// No description provided for @nutritionPlansSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'قارن معادلات الطاقة، وحدد الأهداف، وابنِ الوجبات من مكتبة الأغذية.'**
  String get nutritionPlansSubtitle;

  /// No description provided for @workoutPlansCreate.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء نظام تدريب'**
  String get workoutPlansCreate;

  /// No description provided for @nutritionPlansCreate.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء نظام غذائي'**
  String get nutritionPlansCreate;

  /// No description provided for @programSearch.
  ///
  /// In ar, this message translates to:
  /// **'بحث في البرامج'**
  String get programSearch;

  /// No description provided for @programAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get programAll;

  /// No description provided for @programDraft.
  ///
  /// In ar, this message translates to:
  /// **'مسودة'**
  String get programDraft;

  /// No description provided for @programActive.
  ///
  /// In ar, this message translates to:
  /// **'نشط'**
  String get programActive;

  /// No description provided for @programCompleted.
  ///
  /// In ar, this message translates to:
  /// **'مكتمل'**
  String get programCompleted;

  /// No description provided for @programStopped.
  ///
  /// In ar, this message translates to:
  /// **'موقوف'**
  String get programStopped;

  /// No description provided for @programArchive.
  ///
  /// In ar, this message translates to:
  /// **'أرشفة'**
  String get programArchive;

  /// No description provided for @programArchiveConfirm.
  ///
  /// In ar, this message translates to:
  /// **'سيتم أرشفة البرنامج مع الاحتفاظ بجميع إصداراته.'**
  String get programArchiveConfirm;

  /// No description provided for @programNoPlans.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد برامج بعد'**
  String get programNoPlans;

  /// No description provided for @programNoPlansHint.
  ///
  /// In ar, this message translates to:
  /// **'اختر عضوًا أو أنشئ ملف شخص مستقل لبدء الخطة.'**
  String get programNoPlansHint;

  /// No description provided for @programVersion.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار'**
  String get programVersion;

  /// No description provided for @programUpdated.
  ///
  /// In ar, this message translates to:
  /// **'آخر تحديث'**
  String get programUpdated;

  /// No description provided for @programTablePlan.
  ///
  /// In ar, this message translates to:
  /// **'البرنامج'**
  String get programTablePlan;

  /// No description provided for @programTablePerson.
  ///
  /// In ar, this message translates to:
  /// **'الشخص'**
  String get programTablePerson;

  /// No description provided for @programTableOverview.
  ///
  /// In ar, this message translates to:
  /// **'ملخص البرنامج'**
  String get programTableOverview;

  /// No description provided for @programTableActions.
  ///
  /// In ar, this message translates to:
  /// **'الإجراءات'**
  String get programTableActions;

  /// No description provided for @programWorkflowStep.
  ///
  /// In ar, this message translates to:
  /// **'الخطوة {arg0} من {arg1}'**
  String programWorkflowStep(Object arg0, Object arg1);

  /// No description provided for @programPreviousStep.
  ///
  /// In ar, this message translates to:
  /// **'السابق'**
  String get programPreviousStep;

  /// No description provided for @programNextStep.
  ///
  /// In ar, this message translates to:
  /// **'التالي'**
  String get programNextStep;

  /// No description provided for @programPerson.
  ///
  /// In ar, this message translates to:
  /// **'الشخص المستفيد'**
  String get programPerson;

  /// No description provided for @programChooseMember.
  ///
  /// In ar, this message translates to:
  /// **'اختيار عضو'**
  String get programChooseMember;

  /// No description provided for @programSearchMembers.
  ///
  /// In ar, this message translates to:
  /// **'ابحث بالاسم أو الهاتف أو رقم العضوية'**
  String get programSearchMembers;

  /// No description provided for @programCreateExternal.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء ملف شخص مستقل'**
  String get programCreateExternal;

  /// No description provided for @programExternalName.
  ///
  /// In ar, this message translates to:
  /// **'اسم الشخص'**
  String get programExternalName;

  /// No description provided for @programPhone.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف (اختياري)'**
  String get programPhone;

  /// No description provided for @programGender.
  ///
  /// In ar, this message translates to:
  /// **'الجنس'**
  String get programGender;

  /// No description provided for @programBirthDate.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الميلاد'**
  String get programBirthDate;

  /// No description provided for @programMale.
  ///
  /// In ar, this message translates to:
  /// **'ذكر'**
  String get programMale;

  /// No description provided for @programFemale.
  ///
  /// In ar, this message translates to:
  /// **'أنثى'**
  String get programFemale;

  /// No description provided for @programMemberLink.
  ///
  /// In ar, this message translates to:
  /// **'مرتبط بعضو'**
  String get programMemberLink;

  /// No description provided for @programExternalOnly.
  ///
  /// In ar, this message translates to:
  /// **'ملف مستقل؛ لا يتم إنشاء عضوية أو حضور.'**
  String get programExternalOnly;

  /// No description provided for @programMetrics.
  ///
  /// In ar, this message translates to:
  /// **'قياسات الجسم'**
  String get programMetrics;

  /// No description provided for @programWeight.
  ///
  /// In ar, this message translates to:
  /// **'الوزن (كجم)'**
  String get programWeight;

  /// No description provided for @programHeight.
  ///
  /// In ar, this message translates to:
  /// **'الطول (سم)'**
  String get programHeight;

  /// No description provided for @programBodyFat.
  ///
  /// In ar, this message translates to:
  /// **'نسبة الدهون (%)'**
  String get programBodyFat;

  /// No description provided for @programLeanMass.
  ///
  /// In ar, this message translates to:
  /// **'الكتلة الخالية من الدهون (كجم)'**
  String get programLeanMass;

  /// No description provided for @programAddMeasurement.
  ///
  /// In ar, this message translates to:
  /// **'حفظ قياس بتاريخ اليوم'**
  String get programAddMeasurement;

  /// No description provided for @programTitle.
  ///
  /// In ar, this message translates to:
  /// **'اسم البرنامج'**
  String get programTitle;

  /// No description provided for @programGoal.
  ///
  /// In ar, this message translates to:
  /// **'هدف التدريب'**
  String get programGoal;

  /// No description provided for @programCustomGoal.
  ///
  /// In ar, this message translates to:
  /// **'هدف مخصص'**
  String get programCustomGoal;

  /// No description provided for @programLevel.
  ///
  /// In ar, this message translates to:
  /// **'المستوى'**
  String get programLevel;

  /// No description provided for @programBeginner.
  ///
  /// In ar, this message translates to:
  /// **'مبتدئ'**
  String get programBeginner;

  /// No description provided for @programIntermediate.
  ///
  /// In ar, this message translates to:
  /// **'متوسط'**
  String get programIntermediate;

  /// No description provided for @programAdvanced.
  ///
  /// In ar, this message translates to:
  /// **'متقدم'**
  String get programAdvanced;

  /// No description provided for @programStartDate.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ البداية'**
  String get programStartDate;

  /// No description provided for @programEndDate.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الانتهاء'**
  String get programEndDate;

  /// No description provided for @programDurationDays.
  ///
  /// In ar, this message translates to:
  /// **'المدة بالأيام'**
  String get programDurationDays;

  /// No description provided for @programDaysPerWeek.
  ///
  /// In ar, this message translates to:
  /// **'أيام التدريب أسبوعيًا'**
  String get programDaysPerWeek;

  /// No description provided for @programCoachNotes.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات المدرب'**
  String get programCoachNotes;

  /// No description provided for @programWeeklySchedule.
  ///
  /// In ar, this message translates to:
  /// **'الجدول الأسبوعي'**
  String get programWeeklySchedule;

  /// No description provided for @workoutViewFocus.
  ///
  /// In ar, this message translates to:
  /// **'تركيز'**
  String get workoutViewFocus;

  /// No description provided for @workoutViewBoard.
  ///
  /// In ar, this message translates to:
  /// **'لوحة الأيام'**
  String get workoutViewBoard;

  /// No description provided for @workoutViewWeekly.
  ///
  /// In ar, this message translates to:
  /// **'الأسبوع'**
  String get workoutViewWeekly;

  /// No description provided for @workoutShowLibrary.
  ///
  /// In ar, this message translates to:
  /// **'إظهار مكتبة التمارين'**
  String get workoutShowLibrary;

  /// No description provided for @workoutHideLibrary.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء مكتبة التمارين'**
  String get workoutHideLibrary;

  /// No description provided for @workoutExerciseLibrary.
  ///
  /// In ar, this message translates to:
  /// **'مكتبة التمارين'**
  String get workoutExerciseLibrary;

  /// No description provided for @workoutRefreshLibrary.
  ///
  /// In ar, this message translates to:
  /// **'تحديث المكتبة'**
  String get workoutRefreshLibrary;

  /// No description provided for @workoutLibraryAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get workoutLibraryAll;

  /// No description provided for @workoutLibraryFavorites.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة'**
  String get workoutLibraryFavorites;

  /// No description provided for @workoutLibraryRecent.
  ///
  /// In ar, this message translates to:
  /// **'أُضيفت مؤخرًا'**
  String get workoutLibraryRecent;

  /// No description provided for @workoutFilterCategory.
  ///
  /// In ar, this message translates to:
  /// **'التصنيف'**
  String get workoutFilterCategory;

  /// No description provided for @workoutLibraryEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تمارين متاحة في المكتبة.'**
  String get workoutLibraryEmpty;

  /// No description provided for @workoutExercise.
  ///
  /// In ar, this message translates to:
  /// **'تمرين'**
  String get workoutExercise;

  /// No description provided for @workoutFavorite.
  ///
  /// In ar, this message translates to:
  /// **'إضافة إلى المفضلة'**
  String get workoutFavorite;

  /// No description provided for @workoutUnconfiguredDays.
  ///
  /// In ar, this message translates to:
  /// **'أيام غير مهيأة'**
  String get workoutUnconfiguredDays;

  /// No description provided for @workoutConfiguredDays.
  ///
  /// In ar, this message translates to:
  /// **'يوم مهيأ'**
  String get workoutConfiguredDays;

  /// No description provided for @workoutDayUnconfigured.
  ///
  /// In ar, this message translates to:
  /// **'غير مهيأ'**
  String get workoutDayUnconfigured;

  /// No description provided for @workoutOpenExerciseLibrary.
  ///
  /// In ar, this message translates to:
  /// **'اختيار من المكتبة'**
  String get workoutOpenExerciseLibrary;

  /// No description provided for @workoutDayInstructions.
  ///
  /// In ar, this message translates to:
  /// **'تعليمات اليوم'**
  String get workoutDayInstructions;

  /// No description provided for @workoutDuplicateExercise.
  ///
  /// In ar, this message translates to:
  /// **'تكرار التمرين'**
  String get workoutDuplicateExercise;

  /// No description provided for @workoutMoveTo.
  ///
  /// In ar, this message translates to:
  /// **'نقل إلى'**
  String get workoutMoveTo;

  /// No description provided for @workoutAdvancedSets.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل المجموعات'**
  String get workoutAdvancedSets;

  /// No description provided for @workoutAddSet.
  ///
  /// In ar, this message translates to:
  /// **'إضافة مجموعة'**
  String get workoutAddSet;

  /// No description provided for @workoutSetType.
  ///
  /// In ar, this message translates to:
  /// **'نوع المجموعة'**
  String get workoutSetType;

  /// No description provided for @workoutWarmupSet.
  ///
  /// In ar, this message translates to:
  /// **'إحماء'**
  String get workoutWarmupSet;

  /// No description provided for @workoutWorkingSet.
  ///
  /// In ar, this message translates to:
  /// **'أساسية'**
  String get workoutWorkingSet;

  /// No description provided for @workoutDropSet.
  ///
  /// In ar, this message translates to:
  /// **'تنازلية'**
  String get workoutDropSet;

  /// No description provided for @programConvertRestConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحويل اليوم إلى راحة؟'**
  String get programConvertRestConfirmTitle;

  /// No description provided for @programConvertRestConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيؤدي ذلك إلى إزالة تمارين هذا اليوم من الخطة. يمكنك التراجع فورًا من زر التراجع.'**
  String get programConvertRestConfirmBody;

  /// No description provided for @programTemplateName.
  ///
  /// In ar, this message translates to:
  /// **'اسم القالب'**
  String get programTemplateName;

  /// No description provided for @workoutTemplateSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ قالب التدريب.'**
  String get workoutTemplateSaved;

  /// No description provided for @workoutReplaceScheduleTitle.
  ///
  /// In ar, this message translates to:
  /// **'استبدال الجدول الحالي؟'**
  String get workoutReplaceScheduleTitle;

  /// No description provided for @workoutReplaceScheduleBody.
  ///
  /// In ar, this message translates to:
  /// **'سيستبدل القالب الأيام الحالية. يمكنك التراجع عن التغيير فورًا.'**
  String get workoutReplaceScheduleBody;

  /// No description provided for @workoutPdfIllustrated.
  ///
  /// In ar, this message translates to:
  /// **'خطة مصورة'**
  String get workoutPdfIllustrated;

  /// No description provided for @workoutPdfCompact.
  ///
  /// In ar, this message translates to:
  /// **'خطة مختصرة'**
  String get workoutPdfCompact;

  /// No description provided for @workoutPdfCoach.
  ///
  /// In ar, this message translates to:
  /// **'نسخة المدرب'**
  String get workoutPdfCoach;

  /// No description provided for @workoutPdfAnalytics.
  ///
  /// In ar, this message translates to:
  /// **'ملخص التدريب للمدرب'**
  String get workoutPdfAnalytics;

  /// No description provided for @programAddDay.
  ///
  /// In ar, this message translates to:
  /// **'إضافة يوم تدريب'**
  String get programAddDay;

  /// No description provided for @programCopyDay.
  ///
  /// In ar, this message translates to:
  /// **'نسخ اليوم'**
  String get programCopyDay;

  /// No description provided for @programRestDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم راحة'**
  String get programRestDay;

  /// No description provided for @programTrainingDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم تدريب'**
  String get programTrainingDay;

  /// No description provided for @programDayName.
  ///
  /// In ar, this message translates to:
  /// **'اسم اليوم'**
  String get programDayName;

  /// No description provided for @programTargetMuscles.
  ///
  /// In ar, this message translates to:
  /// **'العضلات المستهدفة'**
  String get programTargetMuscles;

  /// No description provided for @programChooseMuscles.
  ///
  /// In ar, this message translates to:
  /// **'اختيار العضلات'**
  String get programChooseMuscles;

  /// No description provided for @programSearchMuscles.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن عضلة'**
  String get programSearchMuscles;

  /// No description provided for @programNoTargetMuscles.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم اختيار عضلات مستهدفة'**
  String get programNoTargetMuscles;

  /// No description provided for @programNoMuscleResults.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد عضلات مطابقة للبحث'**
  String get programNoMuscleResults;

  /// No description provided for @programMusclesSelected.
  ///
  /// In ar, this message translates to:
  /// **'محددة'**
  String get programMusclesSelected;

  /// No description provided for @programApplySelection.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق الاختيار'**
  String get programApplySelection;

  /// No description provided for @programClearSearch.
  ///
  /// In ar, this message translates to:
  /// **'مسح البحث'**
  String get programClearSearch;

  /// No description provided for @programAddExercise.
  ///
  /// In ar, this message translates to:
  /// **'إضافة تمرين'**
  String get programAddExercise;

  /// No description provided for @programSearchExercises.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن تمرين'**
  String get programSearchExercises;

  /// No description provided for @programExercises.
  ///
  /// In ar, this message translates to:
  /// **'التمارين'**
  String get programExercises;

  /// No description provided for @programSets.
  ///
  /// In ar, this message translates to:
  /// **'المجموعات'**
  String get programSets;

  /// No description provided for @programReps.
  ///
  /// In ar, this message translates to:
  /// **'التكرارات أو المدى'**
  String get programReps;

  /// No description provided for @programTargetWeight.
  ///
  /// In ar, this message translates to:
  /// **'الوزن المستهدف (كجم)'**
  String get programTargetWeight;

  /// No description provided for @programRestSeconds.
  ///
  /// In ar, this message translates to:
  /// **'الراحة (ثانية)'**
  String get programRestSeconds;

  /// No description provided for @programTempo.
  ///
  /// In ar, this message translates to:
  /// **'سرعة الأداء'**
  String get programTempo;

  /// No description provided for @programDurationSeconds.
  ///
  /// In ar, this message translates to:
  /// **'المدة (ثانية)'**
  String get programDurationSeconds;

  /// No description provided for @programEquipment.
  ///
  /// In ar, this message translates to:
  /// **'المعدات'**
  String get programEquipment;

  /// No description provided for @programInstructions.
  ///
  /// In ar, this message translates to:
  /// **'طريقة الأداء'**
  String get programInstructions;

  /// No description provided for @programWarnings.
  ///
  /// In ar, this message translates to:
  /// **'تحذيرات الأداء'**
  String get programWarnings;

  /// No description provided for @programReplace.
  ///
  /// In ar, this message translates to:
  /// **'استبدال'**
  String get programReplace;

  /// No description provided for @programRemove.
  ///
  /// In ar, this message translates to:
  /// **'إزالة'**
  String get programRemove;

  /// No description provided for @programReorder.
  ///
  /// In ar, this message translates to:
  /// **'اسحب لإعادة الترتيب'**
  String get programReorder;

  /// No description provided for @programPreview.
  ///
  /// In ar, this message translates to:
  /// **'معاينة الخطة'**
  String get programPreview;

  /// No description provided for @programExerciseCount.
  ///
  /// In ar, this message translates to:
  /// **'عدد التمارين'**
  String get programExerciseCount;

  /// No description provided for @programSetCount.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي المجموعات'**
  String get programSetCount;

  /// No description provided for @programTrainingOverlapWarning.
  ///
  /// In ar, this message translates to:
  /// **'تكرار العضلات المستهدفة خلال الأسبوع؛ راجع توزيع الاستشفاء.'**
  String get programTrainingOverlapWarning;

  /// No description provided for @programNoOverlapWarning.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد تكرار للعضلات المستهدفة'**
  String get programNoOverlapWarning;

  /// No description provided for @programSaveDraft.
  ///
  /// In ar, this message translates to:
  /// **'حفظ كمسودة'**
  String get programSaveDraft;

  /// No description provided for @programSaveActive.
  ///
  /// In ar, this message translates to:
  /// **'حفظ وتفعيل'**
  String get programSaveActive;

  /// No description provided for @programSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get programSave;

  /// No description provided for @programCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get programCancel;

  /// No description provided for @programCopy.
  ///
  /// In ar, this message translates to:
  /// **'نسخ البرنامج'**
  String get programCopy;

  /// No description provided for @programCopyTitle.
  ///
  /// In ar, this message translates to:
  /// **'اسم النسخة الجديدة'**
  String get programCopyTitle;

  /// No description provided for @programSaveTemplate.
  ///
  /// In ar, this message translates to:
  /// **'حفظ كقالب'**
  String get programSaveTemplate;

  /// No description provided for @programApplyTemplate.
  ///
  /// In ar, this message translates to:
  /// **'استخدام قالب'**
  String get programApplyTemplate;

  /// No description provided for @programNoTemplates.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد قوالب محفوظة'**
  String get programNoTemplates;

  /// No description provided for @programHistory.
  ///
  /// In ar, this message translates to:
  /// **'سجل الإصدارات'**
  String get programHistory;

  /// No description provided for @programSaveSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ البرنامج وإضافة إصدار جديد.'**
  String get programSaveSuccess;

  /// No description provided for @programSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ البرنامج. راجع الحقول والصلاحيات ثم أعد المحاولة.'**
  String get programSaveFailed;

  /// No description provided for @programSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ التعديلات'**
  String get programSaved;

  /// No description provided for @programEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل / إصدار جديد'**
  String get programEdit;

  /// No description provided for @programPrint.
  ///
  /// In ar, this message translates to:
  /// **'معاينة وطباعة PDF'**
  String get programPrint;

  /// No description provided for @programPrintNotAllowed.
  ///
  /// In ar, this message translates to:
  /// **'لا تملك صلاحية طباعة البرامج.'**
  String get programPrintNotAllowed;

  /// No description provided for @nutritionProfile.
  ///
  /// In ar, this message translates to:
  /// **'ملف القياسات'**
  String get nutritionProfile;

  /// No description provided for @nutritionEquations.
  ///
  /// In ar, this message translates to:
  /// **'مقارنة معادلات الطاقة'**
  String get nutritionEquations;

  /// No description provided for @nutritionCompare.
  ///
  /// In ar, this message translates to:
  /// **'المقارنة بين القوانين'**
  String get nutritionCompare;

  /// No description provided for @nutritionMethod.
  ///
  /// In ar, this message translates to:
  /// **'القانون المعتمد'**
  String get nutritionMethod;

  /// No description provided for @nutritionMifflin.
  ///
  /// In ar, this message translates to:
  /// **'Mifflin-St Jeor'**
  String get nutritionMifflin;

  /// No description provided for @nutritionHarris.
  ///
  /// In ar, this message translates to:
  /// **'Revised Harris-Benedict'**
  String get nutritionHarris;

  /// No description provided for @nutritionKatch.
  ///
  /// In ar, this message translates to:
  /// **'Katch-McArdle'**
  String get nutritionKatch;

  /// No description provided for @nutritionCunningham.
  ///
  /// In ar, this message translates to:
  /// **'Cunningham RMR'**
  String get nutritionCunningham;

  /// No description provided for @nutritionRequires.
  ///
  /// In ar, this message translates to:
  /// **'يتطلب'**
  String get nutritionRequires;

  /// No description provided for @nutritionBmr.
  ///
  /// In ar, this message translates to:
  /// **'معدل الأيض الأساسي BMR'**
  String get nutritionBmr;

  /// No description provided for @nutritionRmr.
  ///
  /// In ar, this message translates to:
  /// **'معدل الأيض أثناء الراحة RMR'**
  String get nutritionRmr;

  /// No description provided for @nutritionTdee.
  ///
  /// In ar, this message translates to:
  /// **'الاحتياج اليومي TDEE'**
  String get nutritionTdee;

  /// No description provided for @nutritionActivity.
  ///
  /// In ar, this message translates to:
  /// **'مستوى النشاط'**
  String get nutritionActivity;

  /// No description provided for @nutritionActivitySedentary.
  ///
  /// In ar, this message translates to:
  /// **'خامل أو قليل الحركة'**
  String get nutritionActivitySedentary;

  /// No description provided for @nutritionActivityLight.
  ///
  /// In ar, this message translates to:
  /// **'نشاط خفيف'**
  String get nutritionActivityLight;

  /// No description provided for @nutritionActivityModerate.
  ///
  /// In ar, this message translates to:
  /// **'نشاط متوسط'**
  String get nutritionActivityModerate;

  /// No description provided for @nutritionActivityHigh.
  ///
  /// In ar, this message translates to:
  /// **'نشاط مرتفع'**
  String get nutritionActivityHigh;

  /// No description provided for @nutritionActivityVeryHigh.
  ///
  /// In ar, this message translates to:
  /// **'نشاط مرتفع جدًا'**
  String get nutritionActivityVeryHigh;

  /// No description provided for @nutritionFactor.
  ///
  /// In ar, this message translates to:
  /// **'معامل النشاط'**
  String get nutritionFactor;

  /// No description provided for @nutritionGoal.
  ///
  /// In ar, this message translates to:
  /// **'الهدف الغذائي'**
  String get nutritionGoal;

  /// No description provided for @nutritionFatLoss.
  ///
  /// In ar, this message translates to:
  /// **'خسارة الدهون'**
  String get nutritionFatLoss;

  /// No description provided for @nutritionMaintenance.
  ///
  /// In ar, this message translates to:
  /// **'تثبيت الوزن'**
  String get nutritionMaintenance;

  /// No description provided for @nutritionWeightGain.
  ///
  /// In ar, this message translates to:
  /// **'زيادة الوزن'**
  String get nutritionWeightGain;

  /// No description provided for @nutritionMuscleGain.
  ///
  /// In ar, this message translates to:
  /// **'زيادة الكتلة العضلية'**
  String get nutritionMuscleGain;

  /// No description provided for @nutritionCustomGoal.
  ///
  /// In ar, this message translates to:
  /// **'هدف مخصص'**
  String get nutritionCustomGoal;

  /// No description provided for @nutritionAdjustment.
  ///
  /// In ar, this message translates to:
  /// **'العجز / الفائض (سعرة يوميًا)'**
  String get nutritionAdjustment;

  /// No description provided for @nutritionAdjustmentPercent.
  ///
  /// In ar, this message translates to:
  /// **'نسبة التعديل من TDEE'**
  String get nutritionAdjustmentPercent;

  /// No description provided for @nutritionTargetCalories.
  ///
  /// In ar, this message translates to:
  /// **'السعرات المستهدفة يوميًا'**
  String get nutritionTargetCalories;

  /// No description provided for @nutritionMacros.
  ///
  /// In ar, this message translates to:
  /// **'توزيع المغذيات الكبرى'**
  String get nutritionMacros;

  /// No description provided for @nutritionMacroModePercent.
  ///
  /// In ar, this message translates to:
  /// **'النسب المئوية'**
  String get nutritionMacroModePercent;

  /// No description provided for @nutritionMacroModeGrams.
  ///
  /// In ar, this message translates to:
  /// **'الجرامات'**
  String get nutritionMacroModeGrams;

  /// No description provided for @nutritionProtein.
  ///
  /// In ar, this message translates to:
  /// **'البروتين'**
  String get nutritionProtein;

  /// No description provided for @nutritionCarbs.
  ///
  /// In ar, this message translates to:
  /// **'الكربوهيدرات'**
  String get nutritionCarbs;

  /// No description provided for @nutritionFat.
  ///
  /// In ar, this message translates to:
  /// **'الدهون'**
  String get nutritionFat;

  /// No description provided for @nutritionMacroTarget.
  ///
  /// In ar, this message translates to:
  /// **'المستهدف'**
  String get nutritionMacroTarget;

  /// No description provided for @nutritionMacroActual.
  ///
  /// In ar, this message translates to:
  /// **'داخل الوجبات'**
  String get nutritionMacroActual;

  /// No description provided for @nutritionMacroDifference.
  ///
  /// In ar, this message translates to:
  /// **'الفرق عن السعرات المستهدفة'**
  String get nutritionMacroDifference;

  /// No description provided for @nutritionCaloriesTarget.
  ///
  /// In ar, this message translates to:
  /// **'السعرات المستهدفة'**
  String get nutritionCaloriesTarget;

  /// No description provided for @nutritionMealPlan.
  ///
  /// In ar, this message translates to:
  /// **'جدول الوجبات'**
  String get nutritionMealPlan;

  /// No description provided for @nutritionMealAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة وجبة'**
  String get nutritionMealAdd;

  /// No description provided for @nutritionMealName.
  ///
  /// In ar, this message translates to:
  /// **'اسم الوجبة'**
  String get nutritionMealName;

  /// No description provided for @nutritionFoodAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة مادة غذائية'**
  String get nutritionFoodAdd;

  /// No description provided for @nutritionFoodSearch.
  ///
  /// In ar, this message translates to:
  /// **'ابحث في مكتبة الأغذية'**
  String get nutritionFoodSearch;

  /// No description provided for @nutritionFoodQuantity.
  ///
  /// In ar, this message translates to:
  /// **'الكمية'**
  String get nutritionFoodQuantity;

  /// No description provided for @nutritionFoodUnit.
  ///
  /// In ar, this message translates to:
  /// **'وحدة القياس'**
  String get nutritionFoodUnit;

  /// No description provided for @nutritionServing.
  ///
  /// In ar, this message translates to:
  /// **'حصة'**
  String get nutritionServing;

  /// No description provided for @nutritionPerServing.
  ///
  /// In ar, this message translates to:
  /// **'القيم حسب الحصة المسجلة'**
  String get nutritionPerServing;

  /// No description provided for @nutritionMissingNutrition.
  ///
  /// In ar, this message translates to:
  /// **'القيم الغذائية ناقصة في المكتبة؛ لن تُخمّن القيم غير المتاحة.'**
  String get nutritionMissingNutrition;

  /// No description provided for @nutritionFoodPreview.
  ///
  /// In ar, this message translates to:
  /// **'معاينة المادة الغذائية'**
  String get nutritionFoodPreview;

  /// No description provided for @nutritionMealTotals.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي الوجبة'**
  String get nutritionMealTotals;

  /// No description provided for @nutritionDayTotals.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي اليوم'**
  String get nutritionDayTotals;

  /// No description provided for @nutritionCalculatorUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'المعادلة غير متاحة؛ أدخل القياسات المطلوبة أولًا.'**
  String get nutritionCalculatorUnavailable;

  /// No description provided for @nutritionSelectMethod.
  ///
  /// In ar, this message translates to:
  /// **'اختر قانونًا واحدًا لاعتماده'**
  String get nutritionSelectMethod;

  /// No description provided for @nutritionMacroPercentWarning.
  ///
  /// In ar, this message translates to:
  /// **'يجب أن تساوي النسب 100٪ لاكتمال التوزيع.'**
  String get nutritionMacroPercentWarning;

  /// No description provided for @nutritionMacroCalorieWarning.
  ///
  /// In ar, this message translates to:
  /// **'سعرات المغذيات لا تطابق الهدف؛ راجع التوزيع.'**
  String get nutritionMacroCalorieWarning;

  /// No description provided for @nutritionExtremeAdjustment.
  ///
  /// In ar, this message translates to:
  /// **'التعديل كبير نسبيًا؛ راجعه قبل اعتماد الخطة.'**
  String get nutritionExtremeAdjustment;

  /// No description provided for @nutritionMethodSnapshotNotice.
  ///
  /// In ar, this message translates to:
  /// **'يحفظ الإصدار قياساته وقانونه ونتائجه؛ لا تغير القياسات اللاحقة البرامج السابقة.'**
  String get nutritionMethodSnapshotNotice;

  /// No description provided for @nutritionSavePlan.
  ///
  /// In ar, this message translates to:
  /// **'حفظ النظام الغذائي'**
  String get nutritionSavePlan;

  /// No description provided for @programPdfTitle.
  ///
  /// In ar, this message translates to:
  /// **'طباعة البرنامج'**
  String get programPdfTitle;

  /// No description provided for @programPdfSubject.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الشخص'**
  String get programPdfSubject;

  /// No description provided for @programPdfCoach.
  ///
  /// In ar, this message translates to:
  /// **'المدرب المسؤول'**
  String get programPdfCoach;

  /// No description provided for @programPdfSections.
  ///
  /// In ar, this message translates to:
  /// **'الأقسام المطلوبة'**
  String get programPdfSections;

  /// No description provided for @programPdfA4.
  ///
  /// In ar, this message translates to:
  /// **'حجم الصفحة A4'**
  String get programPdfA4;

  /// No description provided for @programPdfPortrait.
  ///
  /// In ar, this message translates to:
  /// **'عمودي'**
  String get programPdfPortrait;

  /// No description provided for @programPdfLandscape.
  ///
  /// In ar, this message translates to:
  /// **'أفقي'**
  String get programPdfLandscape;

  /// No description provided for @programPdfIncludeImages.
  ///
  /// In ar, this message translates to:
  /// **'إرفاق صور التمارين والأطعمة (قد يزيد عدد الصفحات)'**
  String get programPdfIncludeImages;

  /// No description provided for @programPdfPreview.
  ///
  /// In ar, this message translates to:
  /// **'معاينة PDF'**
  String get programPdfPreview;

  /// No description provided for @programPdfSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ PDF'**
  String get programPdfSave;

  /// No description provided for @programPdfPrint.
  ///
  /// In ar, this message translates to:
  /// **'طباعة'**
  String get programPdfPrint;

  /// No description provided for @programPdfSchedule.
  ///
  /// In ar, this message translates to:
  /// **'الجدول التدريبي'**
  String get programPdfSchedule;

  /// No description provided for @programPdfCalculations.
  ///
  /// In ar, this message translates to:
  /// **'حسابات الطاقة والمغذيات'**
  String get programPdfCalculations;

  /// No description provided for @programPdfMeals.
  ///
  /// In ar, this message translates to:
  /// **'الوجبات والأطعمة'**
  String get programPdfMeals;

  /// No description provided for @programPdfMetric.
  ///
  /// In ar, this message translates to:
  /// **'المؤشر'**
  String get programPdfMetric;

  /// No description provided for @programPdfMealFood.
  ///
  /// In ar, this message translates to:
  /// **'الوجبة / المادة الغذائية'**
  String get programPdfMealFood;

  /// No description provided for @programPdfCalories.
  ///
  /// In ar, this message translates to:
  /// **'السعرات'**
  String get programPdfCalories;

  /// No description provided for @programPdfSetsReps.
  ///
  /// In ar, this message translates to:
  /// **'المجموعات / التكرارات'**
  String get programPdfSetsReps;

  /// No description provided for @programPdfTempoNotes.
  ///
  /// In ar, this message translates to:
  /// **'سرعة الأداء / ملاحظات'**
  String get programPdfTempoNotes;

  /// No description provided for @programPdfMeasurements.
  ///
  /// In ar, this message translates to:
  /// **'القياسات المستخدمة'**
  String get programPdfMeasurements;

  /// No description provided for @nutritionGoalCustom.
  ///
  /// In ar, this message translates to:
  /// **'هدف مخصص'**
  String get nutritionGoalCustom;

  /// No description provided for @programNoMemberPermission.
  ///
  /// In ar, this message translates to:
  /// **'لا تملك صلاحية استعراض الأعضاء لاختيار عضو.'**
  String get programNoMemberPermission;

  /// No description provided for @programNoCatalogPermission.
  ///
  /// In ar, this message translates to:
  /// **'تحتاج صلاحية عرض مكتبة التمارين والأغذية لاستخدامها في الخطط.'**
  String get programNoCatalogPermission;

  /// No description provided for @programPlanDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الخطة'**
  String get programPlanDetails;

  /// No description provided for @programRestDuration.
  ///
  /// In ar, this message translates to:
  /// **'إحماء / كارديو (دقائق)'**
  String get programRestDuration;

  /// No description provided for @programNoMeasurements.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد قياسات حديثة؛ أضف قياسًا قبل حساب الطاقة.'**
  String get programNoMeasurements;

  /// No description provided for @programCurrentMeasurement.
  ///
  /// In ar, this message translates to:
  /// **'أحدث قياس'**
  String get programCurrentMeasurement;

  /// No description provided for @programDateRange.
  ///
  /// In ar, this message translates to:
  /// **'بداية ونهاية الخطة'**
  String get programDateRange;

  /// No description provided for @programMonday.
  ///
  /// In ar, this message translates to:
  /// **'الاثنين'**
  String get programMonday;

  /// No description provided for @programTuesday.
  ///
  /// In ar, this message translates to:
  /// **'الثلاثاء'**
  String get programTuesday;

  /// No description provided for @programWednesday.
  ///
  /// In ar, this message translates to:
  /// **'الأربعاء'**
  String get programWednesday;

  /// No description provided for @programThursday.
  ///
  /// In ar, this message translates to:
  /// **'الخميس'**
  String get programThursday;

  /// No description provided for @programFriday.
  ///
  /// In ar, this message translates to:
  /// **'الجمعة'**
  String get programFriday;

  /// No description provided for @programSaturday.
  ///
  /// In ar, this message translates to:
  /// **'السبت'**
  String get programSaturday;

  /// No description provided for @programSunday.
  ///
  /// In ar, this message translates to:
  /// **'الأحد'**
  String get programSunday;

  /// No description provided for @programGoalHypertrophy.
  ///
  /// In ar, this message translates to:
  /// **'تضخيم'**
  String get programGoalHypertrophy;

  /// No description provided for @programGoalStrength.
  ///
  /// In ar, this message translates to:
  /// **'زيادة القوة'**
  String get programGoalStrength;

  /// No description provided for @programGoalFatLoss.
  ///
  /// In ar, this message translates to:
  /// **'تخسيس'**
  String get programGoalFatLoss;

  /// No description provided for @programGoalFitness.
  ///
  /// In ar, this message translates to:
  /// **'لياقة عامة'**
  String get programGoalFitness;

  /// No description provided for @programGoalEndurance.
  ///
  /// In ar, this message translates to:
  /// **'تحسين التحمل'**
  String get programGoalEndurance;

  /// No description provided for @programGoalCustom.
  ///
  /// In ar, this message translates to:
  /// **'هدف مخصص'**
  String get programGoalCustom;

  /// No description provided for @programTabProfile.
  ///
  /// In ar, this message translates to:
  /// **'الشخص والبرنامج'**
  String get programTabProfile;

  /// No description provided for @programTabSchedule.
  ///
  /// In ar, this message translates to:
  /// **'الجدول'**
  String get programTabSchedule;

  /// No description provided for @programTabCalculator.
  ///
  /// In ar, this message translates to:
  /// **'الحسابات'**
  String get programTabCalculator;

  /// No description provided for @programTabMeals.
  ///
  /// In ar, this message translates to:
  /// **'الوجبات'**
  String get programTabMeals;

  /// No description provided for @programTabPreview.
  ///
  /// In ar, this message translates to:
  /// **'المعاينة'**
  String get programTabPreview;

  /// No description provided for @programClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح'**
  String get programClear;

  /// No description provided for @programLoadLatestMeasurement.
  ///
  /// In ar, this message translates to:
  /// **'استخدام أحدث قياس'**
  String get programLoadLatestMeasurement;

  /// No description provided for @programNoExercises.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تمارين في هذا اليوم'**
  String get programNoExercises;

  /// No description provided for @programDayAdded.
  ///
  /// In ar, this message translates to:
  /// **'تمت إضافة اليوم'**
  String get programDayAdded;

  /// No description provided for @programPersonRequired.
  ///
  /// In ar, this message translates to:
  /// **'اختر عضوًا أو أنشئ ملفًا مستقلًا أولًا.'**
  String get programPersonRequired;

  /// No description provided for @programTitleRequired.
  ///
  /// In ar, this message translates to:
  /// **'اسم البرنامج مطلوب.'**
  String get programTitleRequired;

  /// No description provided for @programMeasurementSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ القياس كسجل جديد.'**
  String get programMeasurementSaved;

  /// No description provided for @programProfileSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ بيانات الملف.'**
  String get programProfileSaved;

  /// No description provided for @programApplyTemplatePrompt.
  ///
  /// In ar, this message translates to:
  /// **'اختر قالبًا لتطبيقه على هذا الشخص.'**
  String get programApplyTemplatePrompt;

  /// No description provided for @programVersionCreated.
  ///
  /// In ar, this message translates to:
  /// **'حُفظ إصدار جديد مع الاحتفاظ بالسابق.'**
  String get programVersionCreated;

  /// No description provided for @programPersonSearchPermission.
  ///
  /// In ar, this message translates to:
  /// **'عرض الأعضاء غير متاح لحسابك. يمكنك إنشاء ملف شخص مستقل.'**
  String get programPersonSearchPermission;

  /// No description provided for @nutritionAge.
  ///
  /// In ar, this message translates to:
  /// **'العمر (سنة)'**
  String get nutritionAge;

  /// No description provided for @nutritionActivityFactorCustom.
  ///
  /// In ar, this message translates to:
  /// **'معامل النشاط'**
  String get nutritionActivityFactorCustom;

  /// No description provided for @nutritionMeasuredAt.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ القياس'**
  String get nutritionMeasuredAt;

  /// No description provided for @nutritionMeasurementSource.
  ///
  /// In ar, this message translates to:
  /// **'مصدر القياس'**
  String get nutritionMeasurementSource;

  /// No description provided for @nutritionMacroPercentProtein.
  ///
  /// In ar, this message translates to:
  /// **'البروتين ٪'**
  String get nutritionMacroPercentProtein;

  /// No description provided for @nutritionMacroPercentCarbs.
  ///
  /// In ar, this message translates to:
  /// **'الكربوهيدرات ٪'**
  String get nutritionMacroPercentCarbs;

  /// No description provided for @nutritionMacroPercentFat.
  ///
  /// In ar, this message translates to:
  /// **'الدهون ٪'**
  String get nutritionMacroPercentFat;

  /// No description provided for @nutritionMacroGramsProtein.
  ///
  /// In ar, this message translates to:
  /// **'البروتين (جم)'**
  String get nutritionMacroGramsProtein;

  /// No description provided for @nutritionMacroGramsCarbs.
  ///
  /// In ar, this message translates to:
  /// **'الكربوهيدرات (جم)'**
  String get nutritionMacroGramsCarbs;

  /// No description provided for @nutritionMacroGramsFat.
  ///
  /// In ar, this message translates to:
  /// **'الدهون (جم)'**
  String get nutritionMacroGramsFat;

  /// No description provided for @nutritionMacroMismatchConfirm.
  ///
  /// In ar, this message translates to:
  /// **'المجموع لا يطابق هدف السعرات. هل تريد الحفظ بعد المراجعة؟'**
  String get nutritionMacroMismatchConfirm;

  /// No description provided for @nutritionFoodIncompleteWarning.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد بيانات غذائية كاملة لهذا العنصر؛ ستظهر الخانات الناقصة دون تقدير.'**
  String get nutritionFoodIncompleteWarning;

  /// No description provided for @nutritionNoMealItems.
  ///
  /// In ar, this message translates to:
  /// **'أضف عناصر من مكتبة الأغذية لاحتساب القيم.'**
  String get nutritionNoMealItems;

  /// No description provided for @programStatusChanged.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث حالة البرنامج.'**
  String get programStatusChanged;

  /// No description provided for @programArchiveSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تمت أرشفة البرنامج مع الاحتفاظ بالسجل.'**
  String get programArchiveSuccess;

  /// No description provided for @programCopySuccessful.
  ///
  /// In ar, this message translates to:
  /// **'تم فتح نسخة جديدة من البرنامج.'**
  String get programCopySuccessful;

  /// No description provided for @programProgramNotFound.
  ///
  /// In ar, this message translates to:
  /// **'تعذر العثور على البرنامج المطلوب.'**
  String get programProgramNotFound;

  /// No description provided for @programStatus.
  ///
  /// In ar, this message translates to:
  /// **'حالة البرنامج'**
  String get programStatus;

  /// No description provided for @nutritionPlanEndDate.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ انتهاء الخطة'**
  String get nutritionPlanEndDate;

  /// No description provided for @nutritionFactorInvalid.
  ///
  /// In ar, this message translates to:
  /// **'معامل النشاط يجب أن يكون بين 1 و3.'**
  String get nutritionFactorInvalid;

  /// No description provided for @nutritionMacroFieldsRequired.
  ///
  /// In ar, this message translates to:
  /// **'أدخل توزيع المغذيات لعرض الحسابات وحفظ الخطة.'**
  String get nutritionMacroFieldsRequired;

  /// No description provided for @programWeekFull.
  ///
  /// In ar, this message translates to:
  /// **'تمت إضافة أيام الأسبوع السبعة بالفعل.'**
  String get programWeekFull;

  /// No description provided for @programWarmupMinutes.
  ///
  /// In ar, this message translates to:
  /// **'الإحماء بالدقائق'**
  String get programWarmupMinutes;

  /// No description provided for @programCardioMinutes.
  ///
  /// In ar, this message translates to:
  /// **'الكارديو بالدقائق'**
  String get programCardioMinutes;

  /// No description provided for @programDayActions.
  ///
  /// In ar, this message translates to:
  /// **'إجراءات اليوم'**
  String get programDayActions;

  /// No description provided for @programExerciseActions.
  ///
  /// In ar, this message translates to:
  /// **'إجراءات التمرين'**
  String get programExerciseActions;

  /// No description provided for @nutritionFoodUnitGrams.
  ///
  /// In ar, this message translates to:
  /// **'جرام'**
  String get nutritionFoodUnitGrams;

  /// No description provided for @nutritionMealActions.
  ///
  /// In ar, this message translates to:
  /// **'إجراءات الوجبة'**
  String get nutritionMealActions;

  /// No description provided for @programChangePerson.
  ///
  /// In ar, this message translates to:
  /// **'تغيير الشخص'**
  String get programChangePerson;

  /// No description provided for @programSelectValue.
  ///
  /// In ar, this message translates to:
  /// **'اختر'**
  String get programSelectValue;

  /// No description provided for @programOptional.
  ///
  /// In ar, this message translates to:
  /// **'اختياري'**
  String get programOptional;

  /// No description provided for @programTemplateSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ القالب.'**
  String get programTemplateSaved;

  /// No description provided for @nutritionMealBreakfast.
  ///
  /// In ar, this message translates to:
  /// **'الإفطار'**
  String get nutritionMealBreakfast;

  /// No description provided for @nutritionMealSnack.
  ///
  /// In ar, this message translates to:
  /// **'وجبة خفيفة'**
  String get nutritionMealSnack;

  /// No description provided for @nutritionMealLunch.
  ///
  /// In ar, this message translates to:
  /// **'الغداء'**
  String get nutritionMealLunch;

  /// No description provided for @nutritionMealPreWorkout.
  ///
  /// In ar, this message translates to:
  /// **'قبل التمرين'**
  String get nutritionMealPreWorkout;

  /// No description provided for @nutritionMealPostWorkout.
  ///
  /// In ar, this message translates to:
  /// **'بعد التمرين'**
  String get nutritionMealPostWorkout;

  /// No description provided for @nutritionMealDinner.
  ///
  /// In ar, this message translates to:
  /// **'العشاء'**
  String get nutritionMealDinner;

  /// No description provided for @programDiscardChanges.
  ///
  /// In ar, this message translates to:
  /// **'لديك تعديلات غير محفوظة. هل تريد تجاهلها؟'**
  String get programDiscardChanges;

  /// No description provided for @programBackToEditing.
  ///
  /// In ar, this message translates to:
  /// **'العودة للتعديل'**
  String get programBackToEditing;

  /// No description provided for @programDiscard.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل التعديلات'**
  String get programDiscard;

  /// No description provided for @programPdfStartPosition.
  ///
  /// In ar, this message translates to:
  /// **'وضع البداية'**
  String get programPdfStartPosition;

  /// No description provided for @programPdfEndPosition.
  ///
  /// In ar, this message translates to:
  /// **'وضع النهاية'**
  String get programPdfEndPosition;

  /// No description provided for @programPdfSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ ملف PDF'**
  String get programPdfSaved;

  /// No description provided for @programSaveProfile.
  ///
  /// In ar, this message translates to:
  /// **'حفظ بيانات الشخص'**
  String get programSaveProfile;

  /// No description provided for @programValidationFailed.
  ///
  /// In ar, this message translates to:
  /// **'راجع الحقول المطلوبة قبل الحفظ.'**
  String get programValidationFailed;

  /// No description provided for @nutritionRemaining.
  ///
  /// In ar, this message translates to:
  /// **'المتبقي'**
  String get nutritionRemaining;

  /// No description provided for @nutritionEquationFormula.
  ///
  /// In ar, this message translates to:
  /// **'صيغة المعادلة'**
  String get nutritionEquationFormula;

  /// No description provided for @nutritionValueSubstitution.
  ///
  /// In ar, this message translates to:
  /// **'التعويض بالقيم المدخلة'**
  String get nutritionValueSubstitution;

  /// No description provided for @nutritionEquationSelected.
  ///
  /// In ar, this message translates to:
  /// **'المعادلة المعتمدة'**
  String get nutritionEquationSelected;

  /// No description provided for @storeSectionTitle.
  ///
  /// In ar, this message translates to:
  /// **'المتجر'**
  String get storeSectionTitle;

  /// No description provided for @nutritionLeanMassRequirement.
  ///
  /// In ar, this message translates to:
  /// **'الكتلة الخالية من الدهون، أو الوزن مع نسبة الدهون'**
  String get nutritionLeanMassRequirement;

  /// No description provided for @nutritionLeanMassDerived.
  ///
  /// In ar, this message translates to:
  /// **'حساب الكتلة الخالية من الدهون'**
  String get nutritionLeanMassDerived;

  /// No description provided for @programWorkoutGoalHint.
  ///
  /// In ar, this message translates to:
  /// **'اختر الهدف الأساسي الذي ستُبنى عليه الخطة. يمكنك تغيير الاختيار عند إعداد إصدار جديد.'**
  String get programWorkoutGoalHint;

  /// No description provided for @programAddRestDay.
  ///
  /// In ar, this message translates to:
  /// **'إضافة يوم راحة'**
  String get programAddRestDay;

  /// No description provided for @programCopySelectedDay.
  ///
  /// In ar, this message translates to:
  /// **'نسخ اليوم المحدد'**
  String get programCopySelectedDay;

  /// No description provided for @programDeleteDay.
  ///
  /// In ar, this message translates to:
  /// **'حذف اليوم من الخطة'**
  String get programDeleteDay;

  /// No description provided for @programScheduleEmptyHint.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ بإضافة أيام التدريب والراحة، ثم اختر يومًا لإضافة التمارين وتفاصيله.'**
  String get programScheduleEmptyHint;

  /// No description provided for @programScheduledDays.
  ///
  /// In ar, this message translates to:
  /// **'الأيام المجدولة'**
  String get programScheduledDays;

  /// No description provided for @programRestDayHint.
  ///
  /// In ar, this message translates to:
  /// **'هذا اليوم مخصص للراحة؛ لن تُضاف إليه تمارين أو مجموعات.'**
  String get programRestDayHint;

  /// No description provided for @nutritionPersonalDetails.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الشخص'**
  String get nutritionPersonalDetails;

  /// No description provided for @nutritionPersonalDetailsHint.
  ///
  /// In ar, this message translates to:
  /// **'الجنس وتاريخ الميلاد من ملف الشخص. راجع العمر قبل الحساب إذا لم يتوفر تاريخ الميلاد.'**
  String get nutritionPersonalDetailsHint;

  /// No description provided for @nutritionBodyMeasurements.
  ///
  /// In ar, this message translates to:
  /// **'قياسات الجسم المستخدمة'**
  String get nutritionBodyMeasurements;

  /// No description provided for @nutritionBodyMeasurementsHint.
  ///
  /// In ar, this message translates to:
  /// **'أدخل أحدث قياس موثوق. حفظ القياس يضيف سجلًا بتاريخ اليوم ويحافظ على القياسات السابقة.'**
  String get nutritionBodyMeasurementsHint;

  /// No description provided for @nutritionCompareHint.
  ///
  /// In ar, this message translates to:
  /// **'انقر على بطاقة معادلة متاحة لاعتمادها. افتح تفاصيل المعادلة لمراجعة الصيغة والتعويض بالقيم.'**
  String get nutritionCompareHint;

  /// No description provided for @nutritionEquationDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل المعادلة'**
  String get nutritionEquationDetails;

  /// No description provided for @nutritionMacroEnergyHint.
  ///
  /// In ar, this message translates to:
  /// **'الحساب يستخدم 4 سعرات لكل جرام بروتين أو كربوهيدرات، و9 سعرات لكل جرام دهون.'**
  String get nutritionMacroEnergyHint;

  /// No description provided for @nutritionMealCopy.
  ///
  /// In ar, this message translates to:
  /// **'نسخ آخر وجبة'**
  String get nutritionMealCopy;

  /// No description provided for @programHardDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف نهائي للخطة'**
  String get programHardDelete;

  /// No description provided for @programHardDeleteConfirm.
  ///
  /// In ar, this message translates to:
  /// **'سيؤدي هذا الإجراء إلى حذف الخطة نهائيًا مع جميع إصداراتها وجداولها وتمارينها أو وجباتها. لا يمكن التراجع عن الحذف.'**
  String get programHardDeleteConfirm;

  /// No description provided for @programHardDeleteSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف الخطة وإصداراتها نهائيًا.'**
  String get programHardDeleteSuccess;

  /// No description provided for @permissionHardDelete.
  ///
  /// In ar, this message translates to:
  /// **'الحذف النهائي'**
  String get permissionHardDelete;

  /// No description provided for @nutritionCaloriesLimitReached.
  ///
  /// In ar, this message translates to:
  /// **'تم بلوغ حد السعرات المستهدف. لن تتم إضافة سعرات أخرى.'**
  String get nutritionCaloriesLimitReached;

  /// No description provided for @nutritionFoodCaloriesRequired.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن ضبط السعرات دون بيانات غذائية كاملة للطعام.'**
  String get nutritionFoodCaloriesRequired;

  /// No description provided for @nutritionCaloriesWouldExceed.
  ///
  /// In ar, this message translates to:
  /// **'ستتجاوز هذه الكمية السعرات المستهدفة. قلّل الكمية أو اختر طعامًا آخر.'**
  String get nutritionCaloriesWouldExceed;

  /// No description provided for @dashboardTodaySnapshot.
  ///
  /// In ar, this message translates to:
  /// **'ملخص اليوم'**
  String get dashboardTodaySnapshot;

  /// No description provided for @programUndo.
  ///
  /// In ar, this message translates to:
  /// **'تراجع'**
  String get programUndo;

  /// No description provided for @programRedo.
  ///
  /// In ar, this message translates to:
  /// **'إعادة'**
  String get programRedo;

  /// No description provided for @programCollapse.
  ///
  /// In ar, this message translates to:
  /// **'طي'**
  String get programCollapse;

  /// No description provided for @programExpand.
  ///
  /// In ar, this message translates to:
  /// **'توسيع'**
  String get programExpand;

  /// No description provided for @programDecrease.
  ///
  /// In ar, this message translates to:
  /// **'تقليل الكمية'**
  String get programDecrease;

  /// No description provided for @programIncrease.
  ///
  /// In ar, this message translates to:
  /// **'زيادة الكمية'**
  String get programIncrease;

  /// No description provided for @programRetry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get programRetry;

  /// No description provided for @programFoodCount.
  ///
  /// In ar, this message translates to:
  /// **'الأطعمة'**
  String get programFoodCount;

  /// No description provided for @nutritionMealCount.
  ///
  /// In ar, this message translates to:
  /// **'الوجبات'**
  String get nutritionMealCount;

  /// No description provided for @nutritionFocusMode.
  ///
  /// In ar, this message translates to:
  /// **'تركيز'**
  String get nutritionFocusMode;

  /// No description provided for @nutritionAllMealsMode.
  ///
  /// In ar, this message translates to:
  /// **'كل الوجبات'**
  String get nutritionAllMealsMode;

  /// No description provided for @nutritionCompactMode.
  ///
  /// In ar, this message translates to:
  /// **'نظرة مختصرة'**
  String get nutritionCompactMode;

  /// No description provided for @nutritionLibraryTitle.
  ///
  /// In ar, this message translates to:
  /// **'مكتبة الأغذية'**
  String get nutritionLibraryTitle;

  /// No description provided for @nutritionLibrarySearch.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن غذاء'**
  String get nutritionLibrarySearch;

  /// No description provided for @nutritionFavorites.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة'**
  String get nutritionFavorites;

  /// No description provided for @nutritionRecent.
  ///
  /// In ar, this message translates to:
  /// **'الأخيرة'**
  String get nutritionRecent;

  /// No description provided for @nutritionFrequent.
  ///
  /// In ar, this message translates to:
  /// **'الأكثر استخدامًا'**
  String get nutritionFrequent;

  /// No description provided for @nutritionDuplicateFood.
  ///
  /// In ar, this message translates to:
  /// **'تكرار عنصر الطعام'**
  String get nutritionDuplicateFood;

  /// No description provided for @nutritionNoFrequentFoods.
  ///
  /// In ar, this message translates to:
  /// **'ستظهر هنا الأطعمة المستخدمة أكثر من مرة في هذه الخطة.'**
  String get nutritionNoFrequentFoods;

  /// No description provided for @programMoveUp.
  ///
  /// In ar, this message translates to:
  /// **'تحريك لأعلى'**
  String get programMoveUp;

  /// No description provided for @programMoveDown.
  ///
  /// In ar, this message translates to:
  /// **'تحريك لأسفل'**
  String get programMoveDown;

  /// No description provided for @nutritionFoodBatchAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة المحدد'**
  String get nutritionFoodBatchAdd;

  /// No description provided for @nutritionNoFavorites.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أطعمة مفضلة بعد.'**
  String get nutritionNoFavorites;

  /// No description provided for @nutritionNoRecentFoods.
  ///
  /// In ar, this message translates to:
  /// **'ستظهر هنا الأطعمة التي تستخدمها.'**
  String get nutritionNoRecentFoods;

  /// No description provided for @nutritionLibraryEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أطعمة مطابقة للبحث.'**
  String get nutritionLibraryEmpty;

  /// No description provided for @nutritionLibraryLoadError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل مكتبة الأغذية.'**
  String get nutritionLibraryLoadError;

  /// No description provided for @nutritionAddFavorite.
  ///
  /// In ar, this message translates to:
  /// **'إضافة إلى المفضلة'**
  String get nutritionAddFavorite;

  /// No description provided for @nutritionRemoveFavorite.
  ///
  /// In ar, this message translates to:
  /// **'إزالة من المفضلة'**
  String get nutritionRemoveFavorite;

  /// No description provided for @nutritionMealTiming.
  ///
  /// In ar, this message translates to:
  /// **'موعد الوجبة'**
  String get nutritionMealTiming;

  /// No description provided for @nutritionMealAddAbove.
  ///
  /// In ar, this message translates to:
  /// **'إضافة وجبة قبلها'**
  String get nutritionMealAddAbove;

  /// No description provided for @nutritionMealAddBelow.
  ///
  /// In ar, this message translates to:
  /// **'إضافة وجبة بعدها'**
  String get nutritionMealAddBelow;

  /// No description provided for @nutritionMealClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح مكونات الوجبة'**
  String get nutritionMealClear;

  /// No description provided for @nutritionMealMerge.
  ///
  /// In ar, this message translates to:
  /// **'دمج في وجبة أخرى'**
  String get nutritionMealMerge;

  /// No description provided for @nutritionMealTemplateSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ كقالب وجبة'**
  String get nutritionMealTemplateSave;

  /// No description provided for @nutritionMealTemplateInsert.
  ///
  /// In ar, this message translates to:
  /// **'إدراج قالب وجبة'**
  String get nutritionMealTemplateInsert;

  /// No description provided for @nutritionMealTemplateSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ قالب الوجبة.'**
  String get nutritionMealTemplateSaved;

  /// No description provided for @nutritionMealDeletedUndo.
  ///
  /// In ar, this message translates to:
  /// **'حُذفت الوجبة. يمكنك التراجع عن العملية.'**
  String get nutritionMealDeletedUndo;

  /// No description provided for @nutritionMealClearedUndo.
  ///
  /// In ar, this message translates to:
  /// **'تم مسح مكونات الوجبة. يمكنك التراجع عن العملية.'**
  String get nutritionMealClearedUndo;

  /// No description provided for @nutritionFoodDeletedUndo.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف الطعام. يمكنك التراجع عن العملية.'**
  String get nutritionFoodDeletedUndo;

  /// No description provided for @nutritionNoMealsYet.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد وجبات في هذا النظام حتى الآن.'**
  String get nutritionNoMealsYet;

  /// No description provided for @nutritionCreateFirstMeal.
  ///
  /// In ar, this message translates to:
  /// **'أضف وجبة لبدء إعداد الخطة اليومية.'**
  String get nutritionCreateFirstMeal;

  /// No description provided for @nutritionEmptyMealHint.
  ///
  /// In ar, this message translates to:
  /// **'أضف أطعمة من المكتبة أو اسحبها إلى هنا.'**
  String get nutritionEmptyMealHint;

  /// No description provided for @nutritionMealEditor.
  ///
  /// In ar, this message translates to:
  /// **'محرر الوجبة'**
  String get nutritionMealEditor;

  /// No description provided for @nutritionSelectedItems.
  ///
  /// In ar, this message translates to:
  /// **'العناصر المحددة'**
  String get nutritionSelectedItems;

  /// No description provided for @nutritionMoveSelected.
  ///
  /// In ar, this message translates to:
  /// **'نقل المحدد إلى'**
  String get nutritionMoveSelected;

  /// No description provided for @nutritionFoodAlternative.
  ///
  /// In ar, this message translates to:
  /// **'بديل'**
  String get nutritionFoodAlternative;

  /// No description provided for @nutritionFoodAlternativeAdd.
  ///
  /// In ar, this message translates to:
  /// **'اختيار كبديل'**
  String get nutritionFoodAlternativeAdd;

  /// No description provided for @nutritionCancelAlternative.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء اختيار البديل'**
  String get nutritionCancelAlternative;

  /// No description provided for @nutritionFoodActions.
  ///
  /// In ar, this message translates to:
  /// **'إجراءات الطعام'**
  String get nutritionFoodActions;

  /// No description provided for @nutritionFoodMoveTo.
  ///
  /// In ar, this message translates to:
  /// **'نقل إلى'**
  String get nutritionFoodMoveTo;

  /// No description provided for @nutritionFoodCopyTo.
  ///
  /// In ar, this message translates to:
  /// **'نسخ إلى'**
  String get nutritionFoodCopyTo;

  /// No description provided for @nutritionExpandAll.
  ///
  /// In ar, this message translates to:
  /// **'توسيع كل الوجبات'**
  String get nutritionExpandAll;

  /// No description provided for @nutritionCollapseAll.
  ///
  /// In ar, this message translates to:
  /// **'طي كل الوجبات'**
  String get nutritionCollapseAll;

  /// No description provided for @nutritionClientPlan.
  ///
  /// In ar, this message translates to:
  /// **'الخطة الغذائية للمتدرب'**
  String get nutritionClientPlan;

  /// No description provided for @nutritionProfessionalReport.
  ///
  /// In ar, this message translates to:
  /// **'التقرير الغذائي للمدرب'**
  String get nutritionProfessionalReport;

  /// No description provided for @nutritionPlanNoMeals.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أطعمة مضافة إلى هذا النظام.'**
  String get nutritionPlanNoMeals;

  /// No description provided for @nutritionDraftNoMeals.
  ///
  /// In ar, this message translates to:
  /// **'مسودة — لم يكتمل جدول الوجبات'**
  String get nutritionDraftNoMeals;

  /// No description provided for @nutritionIncompleteDraft.
  ///
  /// In ar, this message translates to:
  /// **'هذا النظام غير مكتمل ومحفوظ كمسودة.'**
  String get nutritionIncompleteDraft;

  /// No description provided for @nutritionPlanReview.
  ///
  /// In ar, this message translates to:
  /// **'مراجعة النظام'**
  String get nutritionPlanReview;

  /// No description provided for @nutritionReviewChecklist.
  ///
  /// In ar, this message translates to:
  /// **'قائمة المراجعة'**
  String get nutritionReviewChecklist;

  /// No description provided for @nutritionChecklistPerson.
  ///
  /// In ar, this message translates to:
  /// **'تم اختيار المستفيد'**
  String get nutritionChecklistPerson;

  /// No description provided for @nutritionChecklistDetails.
  ///
  /// In ar, this message translates to:
  /// **'اكتملت تفاصيل النظام'**
  String get nutritionChecklistDetails;

  /// No description provided for @nutritionChecklistCalculation.
  ///
  /// In ar, this message translates to:
  /// **'تم اختيار طريقة الحساب'**
  String get nutritionChecklistCalculation;

  /// No description provided for @nutritionChecklistMeals.
  ///
  /// In ar, this message translates to:
  /// **'تمت إضافة طعام واحد على الأقل'**
  String get nutritionChecklistMeals;

  /// No description provided for @nutritionVariance.
  ///
  /// In ar, this message translates to:
  /// **'الفرق'**
  String get nutritionVariance;

  /// No description provided for @nutritionTargetVersusActual.
  ///
  /// In ar, this message translates to:
  /// **'المستهدف مقارنة بإجمالي الوجبات'**
  String get nutritionTargetVersusActual;

  /// No description provided for @nutritionPdfPreview.
  ///
  /// In ar, this message translates to:
  /// **'معاينة PDF'**
  String get nutritionPdfPreview;

  /// No description provided for @nutritionEditStep.
  ///
  /// In ar, this message translates to:
  /// **'تعديل هذه الخطوة'**
  String get nutritionEditStep;

  /// No description provided for @nutritionPlanSavedSnapshot.
  ///
  /// In ar, this message translates to:
  /// **'يعرض هذا التقرير لقطة الإصدار المحفوظ المحدد.'**
  String get nutritionPlanSavedSnapshot;

  /// No description provided for @nutritionMealTemplates.
  ///
  /// In ar, this message translates to:
  /// **'قوالب الوجبات'**
  String get nutritionMealTemplates;

  /// No description provided for @nutritionMealTemplateInserted.
  ///
  /// In ar, this message translates to:
  /// **'تمت إضافة نسخة من قالب الوجبة.'**
  String get nutritionMealTemplateInserted;

  /// No description provided for @nutritionHideLibrary.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء مكتبة الطعام'**
  String get nutritionHideLibrary;

  /// No description provided for @nutritionShowLibrary.
  ///
  /// In ar, this message translates to:
  /// **'إظهار مكتبة الطعام'**
  String get nutritionShowLibrary;

  /// No description provided for @nutritionHideMealNavigation.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء قائمة الوجبات'**
  String get nutritionHideMealNavigation;

  /// No description provided for @nutritionShowMealNavigation.
  ///
  /// In ar, this message translates to:
  /// **'إظهار قائمة الوجبات'**
  String get nutritionShowMealNavigation;

  /// No description provided for @nutritionRestoreLibraryWidth.
  ///
  /// In ar, this message translates to:
  /// **'استعادة عرض مكتبة الطعام'**
  String get nutritionRestoreLibraryWidth;

  /// No description provided for @nutritionExpandLibrary.
  ///
  /// In ar, this message translates to:
  /// **'توسيع مكتبة الطعام'**
  String get nutritionExpandLibrary;

  /// No description provided for @nutritionRestoreWorkspaceLayout.
  ///
  /// In ar, this message translates to:
  /// **'استعادة توزيع اللوحات الافتراضي'**
  String get nutritionRestoreWorkspaceLayout;

  /// No description provided for @nutritionLibraryGridView.
  ///
  /// In ar, this message translates to:
  /// **'عرض شبكي'**
  String get nutritionLibraryGridView;

  /// No description provided for @nutritionLibraryListView.
  ///
  /// In ar, this message translates to:
  /// **'عرض قائمة'**
  String get nutritionLibraryListView;

  /// No description provided for @workoutClearDay.
  ///
  /// In ar, this message translates to:
  /// **'إفراغ اليوم التدريبي'**
  String get workoutClearDay;

  /// No description provided for @workoutEditStep.
  ///
  /// In ar, this message translates to:
  /// **'تعديل هذه الخطوة'**
  String get workoutEditStep;

  /// No description provided for @programConfiguredDays.
  ///
  /// In ar, this message translates to:
  /// **'الأيام المعدة'**
  String get programConfiguredDays;

  /// No description provided for @programDuplicateExercise.
  ///
  /// In ar, this message translates to:
  /// **'تكرار التمرين'**
  String get programDuplicateExercise;

  /// No description provided for @programMoveTo.
  ///
  /// In ar, this message translates to:
  /// **'نقل إلى'**
  String get programMoveTo;

  /// No description provided for @programUnconfiguredDays.
  ///
  /// In ar, this message translates to:
  /// **'الأيام غير المعدة'**
  String get programUnconfiguredDays;

  /// No description provided for @workoutEmptyTrainingDays.
  ///
  /// In ar, this message translates to:
  /// **'أيام تدريب بلا تمارين'**
  String get workoutEmptyTrainingDays;

  /// No description provided for @workoutFrequencyMismatch.
  ///
  /// In ar, this message translates to:
  /// **'عدد أيام التدريب المعدة لا يطابق التكرار المخطط'**
  String get workoutFrequencyMismatch;

  /// No description provided for @workoutReviewChecklist.
  ///
  /// In ar, this message translates to:
  /// **'مراجعة الخطة قبل النشر'**
  String get workoutReviewChecklist;

  /// No description provided for @workoutWarningsDoNotBlock.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات للمراجعة؛ لا تمنع الحفظ'**
  String get workoutWarningsDoNotBlock;

  /// No description provided for @workoutPlannedDays.
  ///
  /// In ar, this message translates to:
  /// **'أيام التدريب المخططة'**
  String get workoutPlannedDays;

  /// No description provided for @nutritionLibraryFilters.
  ///
  /// In ar, this message translates to:
  /// **'فلاتر الأغذية'**
  String get nutritionLibraryFilters;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
