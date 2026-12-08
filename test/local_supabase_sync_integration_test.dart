import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:top_gym_app/cloud/owner_access.dart';
import 'package:top_gym_app/cloud/sync_result.dart';
import 'package:top_gym_app/cloud/sync_service.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/domain/calendar_rules.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/security/local_auth_service.dart';
import 'package:uuid/uuid.dart';

void main() {
  final localUrl = Platform.environment['TOP_GYM_LOCAL_SUPABASE_URL'];
  final publishableKey =
      Platform.environment['TOP_GYM_LOCAL_SUPABASE_PUBLISHABLE_KEY'];
  final serviceRoleKey =
      Platform.environment['TOP_GYM_LOCAL_SUPABASE_SERVICE_ROLE_KEY'];
  final enabled =
      localUrl != null &&
      publishableKey != null &&
      serviceRoleKey != null &&
      localUrl.startsWith('http://127.0.0.1:');

  test(
    'authenticated Flutter outbox applies ordered canonical rows and retries safely',
    () async {
      final endpoint = localUrl!;
      final admin = SupabaseClient(endpoint, serviceRoleKey!);
      final client = SupabaseClient(endpoint, publishableKey!);
      final suffix = const Uuid().v4();
      final compactSuffix = suffix.replaceAll('-', '');
      final email = 'parity-$suffix@topgym.invalid';
      final ownerEmail = 'owner-$suffix@topgym.invalid';
      final password = 'Alpha-${const Uuid().v4()}-9!';
      final ownerPassword = 'Owner-${const Uuid().v4()}-9!';
      final userResponse = await admin.auth.admin.createUser(
        AdminUserAttributes(
          email: email,
          password: password,
          emailConfirm: true,
        ),
      );
      final cloudUser = userResponse.user!;
      final ownerUser = (await admin.auth.admin.createUser(
        AdminUserAttributes(
          email: ownerEmail,
          password: ownerPassword,
          emailConfirm: true,
        ),
      )).user!;
      final ownerClient = SupabaseClient(endpoint, publishableKey);
      final organizationId = const Uuid().v4();
      AppDatabase? db;
      File? restoredBackup;
      try {
        await admin.from('gym_organizations').insert({
          'id': organizationId,
          'name': 'Temporary local sync acceptance $suffix',
        });
        await admin.from('gym_user_roles').insert({
          'organization_id': organizationId,
          'user_id': cloudUser.id,
          'role': 'staff_sync',
          'enabled': true,
          'can_manage_finance': true,
        });
        await admin.from('gym_devices').insert({
          'organization_id': organizationId,
          'user_id': cloudUser.id,
          'enabled': true,
        });
        await client.auth.signInWithPassword(email: email, password: password);

        db = AppDatabase.forTesting(NativeDatabase.memory());
        await db.seedApprovedPlans();
        final localPlan = (await (db.select(
          db.membershipPlans,
        )..where((row) => row.code.equals('gym_only'))).getSingle());
        final localType = (await (db.select(
          db.membershipTypes,
        )..where((row) => row.code.equals('monthly'))).getSingle());
        final localPrice =
            (await (db.select(db.planPrices)..where(
                  (row) =>
                      row.planId.equals(localPlan.id) &
                      row.membershipTypeId.equals(localType.id),
                ))
                .getSingle());
        final catalogTimestamp = DateTime.now().toUtc().toIso8601String();
        await admin.from('membership_plans').insert({
          'id': localPlan.id,
          'organization_id': organizationId,
          'code': localPlan.code,
          'name_ar': localPlan.nameAr,
          'duration_months': 1,
          'default_price_minor': localPrice.priceMinor,
          'active': true,
          'is_active': true,
          'created_at': catalogTimestamp,
          'updated_at': catalogTimestamp,
        });
        await admin.from('membership_types').insert({
          'id': localType.id,
          'organization_id': organizationId,
          'code': localType.code,
          'name_ar': localType.nameAr,
          'duration_unit': localType.durationUnit,
          'duration_value': localType.durationValue,
          'is_active': true,
          'created_at': catalogTimestamp,
          'updated_at': catalogTimestamp,
        });
        await admin.from('plan_prices').insert({
          'id': localPrice.id,
          'organization_id': organizationId,
          'plan_id': localPlan.id,
          'membership_type_id': localType.id,
          'price_minor': localPrice.priceMinor,
          'is_active': true,
          'created_at': catalogTimestamp,
          'updated_at': catalogTimestamp,
        });
        final owner = await LocalAuthService(db, iterations: 1000)
            .createFirstOwner(
              username: 'sync.$compactSuffix',
              displayName: 'Local Sync Owner',
              password: 'Local-sync-test-passphrase',
            );
        var repository = GymRepository(db);
        final clock = BusinessClock();
        final now = DateTime.now().toUtc();
        final businessDay = dateOnly(clock.cairoDate(now));
        final registration = await repository.registerMember(
          actor: owner.id,
          name: 'Before cloud update',
          phone: '01012345678',
          registrationDate: businessDay,
          planCode: 'gym_only',
          membershipTypeCode: 'monthly',
          startDate: businessDay,
          now: now,
          initialPaymentMinor: 10000,
          paymentMethod: PaymentMethod.cash,
          collectedAt: now,
        );
        final memberId = registration.memberId;
        await repository.updateMember(
          memberId: memberId,
          actor: owner.id,
          name: 'After cloud update',
          phone: '01012345678',
          notes: 'Ordered local outbox integration',
        );
        final events = await (db.select(
          db.syncOutbox,
        )..orderBy([(row) => OrderingTerm.asc(row.sequence)])).get();
        expect(events, hasLength(4));
        expect(events.map((row) => row.sequence), [1, 2, 3, 4]);

        restoredBackup = File(
          '${Directory.systemTemp.path}${Platform.pathSeparator}'
          'top_gym_cloud_restore_${const Uuid().v4()}.sqlite',
        );
        final preSyncDatabase = db;
        await preSyncDatabase.customStatement('VACUUM INTO ?', [
          restoredBackup.path,
        ]);
        await preSyncDatabase.close();
        db = AppDatabase.forTesting(NativeDatabase(restoredBackup));
        repository = GymRepository(db);
        final restoredPending = await (db.select(
          db.syncOutbox,
        )..orderBy([(row) => OrderingTerm.asc(row.sequence)])).get();
        expect(restoredPending.map((row) => row.sequence), [1, 2, 3, 4]);
        expect(restoredPending.every((row) => row.state == 'pending'), isTrue);

        final sync = SupabaseSyncService(db, client);
        final result = await sync.flush();
        expect(result.disposition, SyncDisposition.acknowledged);
        expect(result.acknowledged, 4);
        final canonical = await admin
            .from('members')
            .select('name,phone,notes')
            .eq('organization_id', organizationId)
            .eq('id', memberId)
            .single();
        expect(canonical['name'], 'After cloud update');
        expect(canonical['notes'], 'Ordered local outbox integration');
        final localSubscription =
            (await (db.select(db.subscriptions)
                  ..where((row) => row.id.equals(registration.subscriptionId)))
                .getSingle());
        final canonicalSubscription = await admin
            .from('subscriptions')
            .select(
              'original_price_minor,final_price_minor,end_date_inclusive,plan_name_snapshot,duration_unit_snapshot,duration_value_snapshot',
            )
            .eq('organization_id', organizationId)
            .eq('id', registration.subscriptionId)
            .single();
        expect(
          canonicalSubscription['original_price_minor'],
          localSubscription.originalPriceMinor,
        );
        expect(
          canonicalSubscription['final_price_minor'],
          localSubscription.finalPriceMinor,
        );
        expect(
          canonicalSubscription['end_date_inclusive'],
          localSubscription.endDateInclusive.toIso8601String().substring(0, 10),
        );
        expect(
          canonicalSubscription['duration_value_snapshot'],
          localSubscription.durationValueSnapshot,
        );
        final localPaymentMinor =
            (await (db.select(db.payments)..where(
                      (row) => row.subscriptionId.equals(
                        registration.subscriptionId,
                      ),
                    ))
                    .get())
                .fold<int>(0, (sum, row) => sum + row.amountMinor);
        final canonicalPayments = await admin
            .from('payments')
            .select('amount_minor')
            .eq('organization_id', organizationId)
            .eq('subscription_id', registration.subscriptionId);
        expect(canonicalPayments, hasLength(1));
        expect(canonicalPayments.single['amount_minor'], localPaymentMinor);
        final canonicalCount = await admin
            .from('members')
            .select('id')
            .eq('organization_id', organizationId)
            .eq('id', memberId);
        expect(canonicalCount, hasLength(1));
        var receipts = await admin
            .from('sync_operations')
            .select('operation_id,sequence')
            .eq('organization_id', organizationId)
            .order('sequence', ascending: true);
        expect(receipts, hasLength(4));
        expect(receipts.map((row) => row['sequence']), [1, 2, 3, 4]);

        final replay = events.last;
        await (db.update(
          db.syncOutbox,
        )..where((row) => row.operationId.equals(replay.operationId))).write(
          const SyncOutboxCompanion(
            state: Value('pending'),
            acknowledgedAt: Value(null),
          ),
        );
        final replayResult = await sync.flush();
        expect(replayResult.disposition, SyncDisposition.acknowledged);
        expect(replayResult.acknowledged, 1);
        receipts = await admin
            .from('sync_operations')
            .select('operation_id,sequence')
            .eq('organization_id', organizationId)
            .order('sequence', ascending: true);
        expect(receipts, hasLength(4));
        final remoteMemberCount = await admin
            .from('members')
            .select('id')
            .eq('organization_id', organizationId)
            .eq('id', memberId);
        expect(remoteMemberCount, hasLength(1));

        await admin.from('gym_user_roles').insert({
          'organization_id': organizationId,
          'user_id': ownerUser.id,
          'role': 'owner',
          'enabled': true,
        });
        await ownerClient.auth.signInWithPassword(
          email: ownerEmail,
          password: ownerPassword,
        );
        final ownerRead = SupabaseOwnerReadRepository(ownerClient);
        final ownerOrganizations = await ownerRead.organizations();
        expect(
          ownerOrganizations.map((row) => row['id']),
          contains(organizationId),
        );
        final ownerMembers = await ownerRead.entities(
          organizationId: organizationId,
          entityType: 'member',
        );
        expect(
          ownerMembers.any(
            (row) =>
                row['entity_id'] == memberId &&
                (row['state'] as Map)['name'] == 'After cloud update',
          ),
          isTrue,
        );
        expect(await ownerRead.lastSuccessfulSync(organizationId), isNotNull);
        await expectLater(
          ownerClient
              .from('members')
              .update({'name': 'Forbidden owner write'})
              .eq('organization_id', organizationId)
              .eq('id', memberId),
          throwsA(isA<PostgrestException>()),
        );

        await repository.createMember(
          actor: owner.id,
          memberCode: 'TG-${compactSuffix.substring(8, 16)}',
          name: 'Retry remains queued',
          phone: '01012345679',
        );
        final outageClient = SupabaseClient(
          'http://127.0.0.1:1',
          publishableKey,
        );
        final retry = await SupabaseSyncService(db, outageClient).flush();
        expect(retry.disposition, SyncDisposition.retryableFailure);
        final queued = await (db.select(
          db.syncOutbox,
        )..where((row) => row.state.equals('pending'))).getSingle();
        expect(queued.attempts, 1);
        expect(queued.nextAttemptAt, isNotNull);
      } finally {
        await db?.close();
        if (restoredBackup != null && await restoredBackup.exists()) {
          await restoredBackup.delete();
        }
        await client.auth.signOut();
        await ownerClient.auth.signOut();
        await admin
            .from('payments')
            .delete()
            .eq('organization_id', organizationId);
        await admin
            .from('subscriptions')
            .delete()
            .eq('organization_id', organizationId);
        await admin
            .from('plan_prices')
            .delete()
            .eq('organization_id', organizationId);
        await admin
            .from('membership_types')
            .delete()
            .eq('organization_id', organizationId);
        await admin
            .from('membership_plans')
            .delete()
            .eq('organization_id', organizationId);
        await admin
            .from('owner_read_model')
            .delete()
            .eq('organization_id', organizationId);
        await admin
            .from('sync_operations')
            .delete()
            .eq('organization_id', organizationId);
        await admin
            .from('audit_logs')
            .delete()
            .eq('organization_id', organizationId);
        await admin
            .from('members')
            .delete()
            .eq('organization_id', organizationId);
        await admin
            .from('gym_devices')
            .delete()
            .eq('organization_id', organizationId);
        await admin
            .from('gym_user_roles')
            .delete()
            .eq('organization_id', organizationId);
        await admin.from('gym_organizations').delete().eq('id', organizationId);
        await admin.auth.admin.deleteUser(ownerUser.id);
        await admin.auth.admin.deleteUser(cloudUser.id);
        await ownerClient.dispose();
        await client.dispose();
        await admin.dispose();
      }
    },
    skip: enabled
        ? false
        : 'Requires explicit temporary credentials for the local Supabase stack.',
  );
}
