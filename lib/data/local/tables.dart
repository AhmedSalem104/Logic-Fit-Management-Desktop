import 'package:drift/drift.dart';

class DateOnlyConverter extends TypeConverter<DateTime, String> {
  const DateOnlyConverter();

  @override
  DateTime fromSql(String fromDb) => DateTime.parse(fromDb);

  @override
  String toSql(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}

class Members extends Table {
  TextColumn get id => text()();
  TextColumn get branchId => text().nullable().references(Branches, #id)();
  TextColumn get sectionId =>
      text().nullable().references(BranchSections, #id)();
  TextColumn get memberCode => text().unique()();
  TextColumn get qrToken => text().nullable()();
  TextColumn get name => text().withLength(min: 1, max: 180)();
  TextColumn get phone => text()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();
  IntColumn get rowVersion => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Local-only photo metadata. The absolute file path never enters member
/// sync payloads, and deleting a member cannot leave an orphan database row.
class MemberPhotos extends Table {
  TextColumn get memberId =>
      text().references(Members, #id, onDelete: KeyAction.cascade)();
  TextColumn get path => text().unique()();
  IntColumn get sizeBytes => integer().customConstraint(
    'NOT NULL CHECK (size_bytes > 0 AND size_bytes <= 2097152)',
  )();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {memberId};
}

class MembershipPlans extends Table {
  TextColumn get id => text()();
  TextColumn get code => text().unique()();
  TextColumn get nameAr => text()();
  TextColumn get description => text().nullable()();
  IntColumn get durationMonths => integer().withDefault(const Constant(1))();
  IntColumn get defaultPriceMinor =>
      integer().customConstraint('NOT NULL CHECK (default_price_minor >= 0)')();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt =>
      dateTime().customConstraint('NOT NULL DEFAULT 0')();
  DateTimeColumn get updatedAt =>
      dateTime().customConstraint('NOT NULL DEFAULT 0')();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class MembershipTypes extends Table {
  TextColumn get id => text()();
  TextColumn get code => text().unique()();
  TextColumn get nameAr => text()();
  TextColumn get durationUnit => text()();
  IntColumn get durationValue =>
      integer().customConstraint('NOT NULL CHECK (duration_value > 0)')();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class PlanPrices extends Table {
  TextColumn get id => text()();
  TextColumn get planId => text().references(MembershipPlans, #id)();
  TextColumn get membershipTypeId => text().references(MembershipTypes, #id)();
  IntColumn get priceMinor =>
      integer().customConstraint('NOT NULL CHECK (price_minor >= 0)')();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Subscriptions extends Table {
  TextColumn get id => text()();
  TextColumn get branchId => text().nullable().references(Branches, #id)();
  TextColumn get memberId => text().references(Members, #id)();
  TextColumn get planId => text().references(MembershipPlans, #id)();
  TextColumn get previousSubscriptionId => text().nullable()();
  TextColumn get planNameSnapshot => text()();
  TextColumn get planCodeSnapshot => text()();
  TextColumn get planPriceId => text().nullable().references(PlanPrices, #id)();
  TextColumn get membershipTypeId =>
      text().nullable().references(MembershipTypes, #id)();
  TextColumn get membershipTypeNameSnapshot =>
      text().withDefault(const Constant(''))();
  TextColumn get membershipTypeCodeSnapshot =>
      text().withDefault(const Constant('monthly'))();
  TextColumn get durationUnitSnapshot =>
      text().withDefault(const Constant('months'))();
  IntColumn get durationValueSnapshot =>
      integer().withDefault(const Constant(1))();
  TextColumn get startDate => text().map(const DateOnlyConverter())();
  TextColumn get endDateInclusive => text().map(const DateOnlyConverter())();
  IntColumn get originalPriceMinor => integer()();
  TextColumn get discountType => text().nullable()();
  IntColumn get discountValue => integer().withDefault(const Constant(0))();
  IntColumn get finalPriceMinor => integer()();
  TextColumn get status => text().withDefault(const Constant('active'))();
  DateTimeColumn get cancelledEffectiveAt => dateTime().nullable()();
  TextColumn get cancellationReason => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get rowVersion => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Payments extends Table {
  TextColumn get id => text()();
  TextColumn get branchId => text().nullable().references(Branches, #id)();
  TextColumn get subscriptionId =>
      text().nullable().references(Subscriptions, #id)();
  TextColumn get sessionId =>
      text().nullable().references(SingleSessions, #id)();
  IntColumn get amountMinor =>
      integer().customConstraint('NOT NULL CHECK (amount_minor > 0)')();
  TextColumn get method => text()();
  DateTimeColumn get paidAt => dateTime()();
  TextColumn get recordedBy => text()();
  DateTimeColumn get voidedAt => dateTime().nullable()();
  TextColumn get voidReason => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Refunds extends Table {
  TextColumn get id => text()();
  TextColumn get branchId => text().nullable().references(Branches, #id)();
  TextColumn get paymentId => text().references(Payments, #id)();
  TextColumn get subscriptionId =>
      text().nullable().references(Subscriptions, #id)();
  IntColumn get amountMinor =>
      integer().customConstraint('NOT NULL CHECK (amount_minor > 0)')();
  TextColumn get method => text()();
  DateTimeColumn get refundedAt => dateTime()();
  TextColumn get reason => text()();
  TextColumn get recordedBy => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Branch-specific day-pass prices, independent of subscription prices.
class SessionPrices extends Table {
  TextColumn get id => text()();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get planId => text().references(MembershipPlans, #id)();
  IntColumn get priceMinor =>
      integer().customConstraint('NOT NULL CHECK (price_minor >= 0)')();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get updatedBy => text().references(LocalStaffAccounts, #id)();
  @override
  Set<Column<Object>> get primaryKey => {id};
  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {branchId, planId},
  ];
}

class SessionPriceChanges extends Table {
  TextColumn get id => text()();
  TextColumn get priceId => text().references(SessionPrices, #id)();
  TextColumn get beforeJson => text().nullable()();
  TextColumn get afterJson => text()();
  TextColumn get actorId => text().references(LocalStaffAccounts, #id)();
  DateTimeColumn get at => dateTime()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SingleSessions extends Table {
  TextColumn get id => text()(); // Stable client operation/idempotency ID.
  TextColumn get requestHash => text()();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get planId => text().references(MembershipPlans, #id)();
  TextColumn get priceId => text().references(SessionPrices, #id)();
  TextColumn get planNameSnapshot => text()();
  IntColumn get priceMinor =>
      integer().customConstraint('NOT NULL CHECK (price_minor >= 0)')();
  TextColumn get traineeName => text().nullable()();
  TextColumn get phone => text().nullable()();
  BoolColumn get whatsapp => boolean().withDefault(const Constant(false))();
  TextColumn get notes => text().nullable()();
  TextColumn get actorId => text().references(LocalStaffAccounts, #id)();
  DateTimeColumn get createdAt => dateTime()();

  /// Anonymous day-pass visit, deliberately separate from member attendance.
  BoolColumn get actualVisit => boolean().withDefault(const Constant(true))();
  TextColumn get collectionStatus => text()();
  TextColumn get shortfallReason => text().nullable()();
  DateTimeColumn get cancelledAt => dateTime().nullable()();
  TextColumn get cancelReason => text().nullable()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

class FinancialAdjustments extends Table {
  TextColumn get id => text()();
  TextColumn get branchId => text().nullable().references(Branches, #id)();
  TextColumn get subscriptionId => text().references(Subscriptions, #id)();
  TextColumn get type =>
      text()(); // waiver or charge; never an implicit cancellation write-off
  IntColumn get amountMinor =>
      integer().customConstraint('NOT NULL CHECK (amount_minor > 0)')();
  TextColumn get reason => text()();
  TextColumn get actorId => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class MembershipFreezes extends Table {
  TextColumn get id => text()();
  TextColumn get branchId => text().nullable().references(Branches, #id)();
  TextColumn get memberId => text().references(Members, #id)();
  TextColumn get subscriptionId => text().references(Subscriptions, #id)();
  TextColumn get startDate => text().map(const DateOnlyConverter())();
  TextColumn get endDate => text().map(const DateOnlyConverter())();
  TextColumn get status => text().withDefault(const Constant('active'))();
  TextColumn get createdBy => text()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get cancelledBy => text().nullable()();
  TextColumn get cancelReason => text().nullable()();
  DateTimeColumn get cancelledAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class AttendanceOverrideReasons extends Table {
  TextColumn get code => text()();
  TextColumn get labelAr => text()();
  BoolColumn get enabled => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {code};
}

class AttendanceVisits extends Table {
  TextColumn get id => text()();
  TextColumn get branchId => text().nullable().references(Branches, #id)();
  TextColumn get memberId => text().references(Members, #id)();
  TextColumn get subscriptionId =>
      text().nullable().references(Subscriptions, #id)();
  TextColumn get businessDate => text().map(const DateOnlyConverter())();
  DateTimeColumn get checkInAt => dateTime()();
  DateTimeColumn get autoCheckoutDueAt => dateTime()();
  DateTimeColumn get checkOutAt => dateTime().nullable()();
  TextColumn get checkoutType => text().nullable()();
  TextColumn get staffId => text()();
  TextColumn get overrideReasonCode =>
      text().nullable().references(AttendanceOverrideReasons, #code)();
  TextColumn get overrideEligibilitySnapshot => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {memberId, businessDate},
  ];
}

class AuditLogs extends Table {
  TextColumn get id => text()();
  TextColumn get branchId => text().nullable().references(Branches, #id)();
  TextColumn get actorId => text()();
  TextColumn get action => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get priorStateJson => text().nullable()();
  TextColumn get nextStateJson => text()();
  DateTimeColumn get at => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SyncOutbox extends Table {
  TextColumn get operationId => text()();
  TextColumn get branchId => text().nullable().references(Branches, #id)();
  TextColumn get entityId => text()();
  TextColumn get operationType => text()();
  IntColumn get payloadVersion => integer().withDefault(const Constant(1))();
  TextColumn get payloadJson => text()();
  TextColumn get payloadHash => text()();
  IntColumn get sequence => integer().unique()();
  TextColumn get state => text().withDefault(const Constant('pending'))();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextAttemptAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get acknowledgedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {operationId};
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

class LocalStaffAccounts extends Table {
  TextColumn get id => text()();
  TextColumn get username => text().unique()();
  TextColumn get displayName => text().withLength(min: 1, max: 120)();
  TextColumn get phone => text().nullable()();
  TextColumn get role => text().customConstraint(
    "NOT NULL CHECK (role IN ('owner', 'manager', 'staff'))",
  )();
  TextColumn get passwordSalt => text()();
  TextColumn get passwordHash => text()();
  TextColumn get photoPath => text().nullable()();
  IntColumn get photoSizeBytes => integer().nullable().customConstraint(
    'CHECK (photo_size_bytes IS NULL OR (photo_size_bytes > 0 AND photo_size_bytes <= 2097152))',
  )();
  IntColumn get hashIterations =>
      integer().withDefault(const Constant(600000))();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  BoolColumn get mustChangePassword =>
      boolean().withDefault(const Constant(false))();
  IntColumn get failedAttempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get lockedUntil => dateTime().nullable()();
  DateTimeColumn get lastSignInAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Branches extends Table {
  TextColumn get id => text()();
  TextColumn get code => text().unique()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get address => text().nullable()();
  TextColumn get phone => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class BranchSections extends Table {
  TextColumn get id => text()();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get code => text().customConstraint(
    "NOT NULL CHECK (code IN ('men', 'women', 'mixed'))",
  )();
  BoolColumn get isEnabled => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {branchId, code},
  ];
}

class UserBranchAssignments extends Table {
  @ReferenceName('userAssignments')
  TextColumn get userId => text().references(LocalStaffAccounts, #id)();
  TextColumn get branchId => text().references(Branches, #id)();
  BoolColumn get isPreferred => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  @ReferenceName('grantedAssignments')
  TextColumn get grantedBy =>
      text().nullable().references(LocalStaffAccounts, #id)();

  @override
  Set<Column<Object>> get primaryKey => {userId, branchId};
}

/// Explicit per-user overrides. A missing row inherits that user's role
/// default. Unknown permission identifiers are rejected by the domain layer.
class UserPermissionOverrides extends Table {
  @ReferenceName('permissionOverrides')
  TextColumn get userId => text().references(LocalStaffAccounts, #id)();
  TextColumn get permissionCode => text()();
  BoolColumn get isAllowed => boolean()();
  DateTimeColumn get updatedAt => dateTime()();
  @ReferenceName('permissionOverridesUpdatedBy')
  TextColumn get updatedBy => text().references(LocalStaffAccounts, #id)();

  @override
  Set<Column<Object>> get primaryKey => {userId, permissionCode};
}

/// Shared exercise reference catalog. These are device-local library records
/// until the cloud API supports canonical training-catalog operations.
class TrainingMuscles extends Table {
  TextColumn get id => text()();
  TextColumn get nameAr => text().withLength(min: 1, max: 180)();
  TextColumn get nameEn => text().nullable()();
  TextColumn get bodyPart => text().nullable()();
  TextColumn get descriptionAr => text().nullable()();
  TextColumn get icon => text().nullable()();
  TextColumn get sourceId => text().nullable().unique()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Nutrition reference values are expressed per serving. Nutrition values are
/// decimal quantities, not monetary amounts, and are kept as SQLite REALs.
class TrainingFoods extends Table {
  TextColumn get id => text()();
  TextColumn get nameAr => text().withLength(min: 1, max: 180)();
  TextColumn get nameEn => text().nullable()();
  TextColumn get category => text().nullable()();
  RealColumn get servingSize => real().nullable()();
  TextColumn get servingUnit => text().nullable()();
  RealColumn get calories => real().nullable()();
  RealColumn get protein => real().nullable()();
  RealColumn get carbs => real().nullable()();
  RealColumn get fat => real().nullable()();
  RealColumn get fiber => real().nullable()();
  RealColumn get sugar => real().nullable()();
  RealColumn get sodium => real().nullable()();
  TextColumn get sourceId => text().nullable().unique()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class TrainingExercises extends Table {
  TextColumn get id => text()();
  TextColumn get nameAr => text().withLength(min: 1, max: 180)();
  TextColumn get nameEn => text().nullable()();
  TextColumn get descriptionAr => text().nullable()();
  TextColumn get descriptionEn => text().nullable()();
  TextColumn get category => text().nullable()();
  TextColumn get difficulty => text().nullable()();
  TextColumn get equipment => text().nullable()();
  TextColumn get movementPattern => text().nullable()();
  TextColumn get targetMuscleId =>
      text().nullable().references(TrainingMuscles, #id)();
  TextColumn get secondaryMusclesJson => text().nullable()();
  TextColumn get instructionsArJson => text().nullable()();
  TextColumn get instructionsEnJson => text().nullable()();
  TextColumn get tipsArJson => text().nullable()();
  TextColumn get tipsEnJson => text().nullable()();
  TextColumn get commonMistakesArJson => text().nullable()();
  TextColumn get commonMistakesEnJson => text().nullable()();
  TextColumn get setsRange => text().nullable()();
  TextColumn get repsRange => text().nullable()();
  IntColumn get restSeconds => integer().nullable()();
  TextColumn get tempo => text().nullable()();
  TextColumn get videoUrl => text().nullable()();
  TextColumn get icon => text().nullable()();
  BoolColumn get isHighImpact => boolean().withDefault(const Constant(false))();
  TextColumn get sourceId => text().nullable().unique()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Deduplicated, device-local assets for the training and nutrition libraries.
/// The image bytes live in LocalAppData; this table stores their stable path,
/// content hash and bilingual library label.
class TrainingMediaFiles extends Table {
  TextColumn get id => text()();
  TextColumn get sha256 => text().unique()();
  TextColumn get path => text().unique()();
  TextColumn get nameAr => text().withLength(min: 1, max: 180)();
  TextColumn get nameEn => text().nullable()();
  IntColumn get width => integer()();
  IntColumn get height => integer()();
  IntColumn get sizeBytes => integer()();
  TextColumn get createdBy => text().references(LocalStaffAccounts, #id)();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Source and license record for a reusable training-library image. Entries
/// uploaded by a staff member are explicitly marked as user-provided and
/// unverified until their rights are supplied.
class TrainingMediaProvenance extends Table {
  TextColumn get mediaFileId =>
      text().references(TrainingMediaFiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get sourceName => text().withLength(min: 1, max: 240)();
  TextColumn get sourceUrl => text().nullable()();
  TextColumn get licenseName => text().withLength(min: 1, max: 120)();
  TextColumn get licenseUrl => text().nullable()();
  TextColumn get attributionText => text().nullable()();
  TextColumn get credit => text().nullable()();
  DateTimeColumn get importedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {mediaFileId};
}

/// A catalog-level explanation for missing, representative, or incomplete
/// licensed artwork. Keeps a deliberate gap visible instead of silently using
/// an unrelated image.
class TrainingMediaCurationNotes extends Table {
  TextColumn get id => text()();
  TextColumn get catalogKind => text().customConstraint(
    "NOT NULL CHECK (catalog_kind IN ('muscles', 'exercises', 'foods'))",
  )();
  TextColumn get ownerId => text()();
  TextColumn get reasonCode => text().withLength(min: 1, max: 64)();
  TextColumn get reasonTextAr => text().withLength(min: 1, max: 1000)();
  TextColumn get reasonTextEn => text().withLength(min: 1, max: 1000)();
  TextColumn get sourceQuery => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {catalogKind, ownerId},
  ];
}

class TrainingMuscleMedia extends Table {
  TextColumn get id => text()();
  TextColumn get muscleId =>
      text().references(TrainingMuscles, #id, onDelete: KeyAction.cascade)();
  TextColumn get mediaFileId => text().references(
    TrainingMediaFiles,
    #id,
    onDelete: KeyAction.restrict,
  )();
  TextColumn get role =>
      text().customConstraint("NOT NULL CHECK (role IN ('map', 'gallery'))")();
  IntColumn get position => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {muscleId, role, position},
  ];
}

class TrainingExerciseMedia extends Table {
  TextColumn get id => text()();
  TextColumn get exerciseId =>
      text().references(TrainingExercises, #id, onDelete: KeyAction.cascade)();
  TextColumn get mediaFileId => text().references(
    TrainingMediaFiles,
    #id,
    onDelete: KeyAction.restrict,
  )();
  TextColumn get role => text().customConstraint(
    "NOT NULL CHECK (role IN ('start', 'end', 'gallery'))",
  )();
  IntColumn get position => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {exerciseId, role, position},
  ];
}

class TrainingFoodMedia extends Table {
  TextColumn get id => text()();
  TextColumn get foodId =>
      text().references(TrainingFoods, #id, onDelete: KeyAction.cascade)();
  TextColumn get mediaFileId => text().references(
    TrainingMediaFiles,
    #id,
    onDelete: KeyAction.restrict,
  )();
  TextColumn get role => text().customConstraint(
    "NOT NULL CHECK (role IN ('cover', 'gallery'))",
  )();
  IntColumn get position => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {foodId, role, position},
  ];
}

/// Program subjects are either linked to an existing member or independent
/// local profiles. External people never become gym members as a side effect.
class ProgramPeople extends Table {
  TextColumn get id => text()();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get memberId => text()
      .nullable()
      .references(Members, #id, onDelete: KeyAction.setNull)();
  TextColumn get displayName => text().withLength(min: 1, max: 180)();
  TextColumn get phone => text().nullable()();
  TextColumn get gender => text().nullable()();
  TextColumn get birthDate => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get createdBy => text().references(LocalStaffAccounts, #id)();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {memberId},
  ];
}

/// Measurements are dated observations. Plan versions retain their own input
/// snapshots and never silently recalculate from a later measurement.
class ProgramMeasurements extends Table {
  TextColumn get id => text()();
  TextColumn get personId =>
      text().references(ProgramPeople, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get measuredAt => dateTime()();
  IntColumn get weightGrams => integer().customConstraint(
    'NOT NULL CHECK (weight_grams > 0)',
  )();
  IntColumn get heightMillimeters => integer().customConstraint(
    'NOT NULL CHECK (height_millimeters > 0)',
  )();
  IntColumn get bodyFatBasisPoints => integer().nullable().customConstraint(
    'CHECK (body_fat_basis_points IS NULL OR (body_fat_basis_points >= 0 AND body_fat_basis_points < 10000))',
  )();
  IntColumn get leanMassGrams => integer().nullable().customConstraint(
    'CHECK (lean_mass_grams IS NULL OR lean_mass_grams > 0)',
  )();
  TextColumn get source => text().withDefault(const Constant('coach_entry'))();
  TextColumn get notes => text().nullable()();
  TextColumn get recordedBy => text().references(LocalStaffAccounts, #id)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class WorkoutPlans extends Table {
  TextColumn get id => text()();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get personId =>
      text().references(ProgramPeople, #id, onDelete: KeyAction.restrict)();
  TextColumn get title => text().withLength(min: 1, max: 180)();
  TextColumn get goalCode => text()();
  TextColumn get customGoal => text().nullable()();
  TextColumn get level => text()();
  TextColumn get startDate => text()();
  IntColumn get durationDays => integer().customConstraint(
    'NOT NULL CHECK (duration_days > 0)',
  )();
  IntColumn get daysPerWeek => integer().customConstraint(
    'NOT NULL CHECK (days_per_week BETWEEN 1 AND 7)',
  )();
  TextColumn get notes => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  IntColumn get currentVersion => integer().withDefault(const Constant(1))();
  @ReferenceName('workoutPlanCreatedBy')
  TextColumn get createdBy => text().references(LocalStaffAccounts, #id)();
  @ReferenceName('workoutPlanUpdatedBy')
  TextColumn get updatedBy => text().references(LocalStaffAccounts, #id)();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class WorkoutPlanVersions extends Table {
  TextColumn get id => text()();
  TextColumn get planId =>
      text().references(WorkoutPlans, #id, onDelete: KeyAction.cascade)();
  IntColumn get versionNumber => integer().customConstraint(
    'NOT NULL CHECK (version_number > 0)',
  )();
  TextColumn get snapshotJson => text()();
  TextColumn get changedBy => text().references(LocalStaffAccounts, #id)();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {planId, versionNumber},
  ];
}

class WorkoutPlanDays extends Table {
  TextColumn get id => text()();
  TextColumn get versionId => text().references(
    WorkoutPlanVersions,
    #id,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get position => integer().customConstraint(
    'NOT NULL CHECK (position >= 0)',
  )();
  IntColumn get weekday => integer().customConstraint(
    'NOT NULL CHECK (weekday BETWEEN 1 AND 7)',
  )();
  TextColumn get title => text().withDefault(const Constant(''))();
  BoolColumn get isRestDay => boolean().withDefault(const Constant(false))();
  TextColumn get muscleIdsJson => text().withDefault(const Constant('[]'))();
  IntColumn get warmupMinutes => integer().withDefault(const Constant(0))();
  IntColumn get cardioMinutes => integer().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {versionId, position},
  ];
}

class WorkoutPlanExercises extends Table {
  TextColumn get id => text()();
  TextColumn get dayId =>
      text().references(WorkoutPlanDays, #id, onDelete: KeyAction.cascade)();
  TextColumn get exerciseId => text().nullable().references(
    TrainingExercises,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get position => integer().customConstraint(
    'NOT NULL CHECK (position >= 0)',
  )();
  TextColumn get exerciseSnapshotJson => text()();
  IntColumn get targetSets => integer().nullable().customConstraint(
    'CHECK (target_sets IS NULL OR target_sets > 0)',
  )();
  TextColumn get targetReps => text().nullable()();
  IntColumn get targetWeightGrams => integer().nullable().customConstraint(
    'CHECK (target_weight_grams IS NULL OR target_weight_grams >= 0)',
  )();
  IntColumn get restSeconds => integer().nullable().customConstraint(
    'CHECK (rest_seconds IS NULL OR rest_seconds >= 0)',
  )();
  TextColumn get tempo => text().nullable()();
  IntColumn get durationSeconds => integer().nullable().customConstraint(
    'CHECK (duration_seconds IS NULL OR duration_seconds > 0)',
  )();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {dayId, position},
  ];
}

class NutritionPlans extends Table {
  TextColumn get id => text()();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get personId =>
      text().references(ProgramPeople, #id, onDelete: KeyAction.restrict)();
  TextColumn get title => text().withLength(min: 1, max: 180)();
  TextColumn get goalCode => text()();
  TextColumn get customGoal => text().nullable()();
  TextColumn get startDate => text()();
  TextColumn get endDate => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  IntColumn get currentVersion => integer().withDefault(const Constant(1))();
  @ReferenceName('nutritionPlanCreatedBy')
  TextColumn get createdBy => text().references(LocalStaffAccounts, #id)();
  @ReferenceName('nutritionPlanUpdatedBy')
  TextColumn get updatedBy => text().references(LocalStaffAccounts, #id)();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class NutritionPlanVersions extends Table {
  TextColumn get id => text()();
  TextColumn get planId =>
      text().references(NutritionPlans, #id, onDelete: KeyAction.cascade)();
  IntColumn get versionNumber => integer().customConstraint(
    'NOT NULL CHECK (version_number > 0)',
  )();
  TextColumn get snapshotJson => text()();
  TextColumn get changedBy => text().references(LocalStaffAccounts, #id)();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {planId, versionNumber},
  ];
}

class NutritionPlanMeals extends Table {
  TextColumn get id => text()();
  TextColumn get versionId => text().references(
    NutritionPlanVersions,
    #id,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get position => integer().customConstraint(
    'NOT NULL CHECK (position >= 0)',
  )();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {versionId, position},
  ];
}

class NutritionPlanItems extends Table {
  TextColumn get id => text()();
  TextColumn get mealId => text().references(
    NutritionPlanMeals,
    #id,
    onDelete: KeyAction.cascade,
  )();
  TextColumn get foodId => text().nullable().references(
    TrainingFoods,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get position => integer().customConstraint(
    'NOT NULL CHECK (position >= 0)',
  )();
  TextColumn get foodSnapshotJson => text()();
  RealColumn get quantity => real().customConstraint(
    'NOT NULL CHECK (quantity > 0)',
  )();
  TextColumn get quantityUnit => text().withLength(min: 1, max: 40)();
  RealColumn get caloriesSnapshot => real().nullable()();
  RealColumn get proteinSnapshot => real().nullable()();
  RealColumn get carbsSnapshot => real().nullable()();
  RealColumn get fatSnapshot => real().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {mealId, position},
  ];
}

/// Reusable template payloads are deliberately separate from person-bound
/// plans so a template never implies a member or external client record.
class ProgramTemplates extends Table {
  TextColumn get id => text()();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get kind => text().customConstraint(
    "NOT NULL CHECK (kind IN ('workout', 'nutrition'))",
  )();
  TextColumn get title => text().withLength(min: 1, max: 180)();
  TextColumn get payloadJson => text()();
  TextColumn get createdBy => text().references(LocalStaffAccounts, #id)();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// One-time legacy tenant imports are idempotent by source-system/entity/key.
/// The raw source file stays outside the app database; this table contains only
/// stable ID mappings and non-sensitive batch metadata.
class LegacyImportBatches extends Table {
  TextColumn get id => text()();
  TextColumn get sourceFingerprint => text().unique()();
  TextColumn get sourceSystem => text()();
  TextColumn get recordCountsJson => text()();
  TextColumn get actorId => text()();
  DateTimeColumn get importedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LegacyImportMappings extends Table {
  TextColumn get sourceSystem => text()();
  TextColumn get entityType => text()();
  TextColumn get sourceId => text()();
  TextColumn get targetId => text()();
  TextColumn get batchId => text().references(
    LegacyImportBatches,
    #id,
    onDelete: KeyAction.cascade,
  )();
  DateTimeColumn get importedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {sourceSystem, entityType, sourceId};
}
