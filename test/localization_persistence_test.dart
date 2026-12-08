import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/features/settings/data/system_settings_repository.dart';
import 'package:top_gym_app/features/settings/domain/system_settings.dart';
import 'package:top_gym_app/features/reports/domain/gym_report.dart';
import 'package:top_gym_app/security/local_auth_service.dart';
import 'package:top_gym_app/l10n/logic_fit_localizations.dart';

void main() {
  test(
    'saved English locale survives file-backed restart without altering members or outbox',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'logic-fit-language-test-',
      );
      final file = File('${directory.path}/isolated.sqlite');
      var db = AppDatabase.forTesting(NativeDatabase(file));
      final owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
        username: 'language.owner',
        displayName: 'مالك تجريبي',
        password: 'language-test-password',
      );
      final repo = GymRepository(db, actorId: owner.id);
      await repo.createMember(
        actor: owner.id,
        memberCode: 'LOCALE-01',
        name: 'اسم العضو الأصلي',
        phone: '01012345678',
      );
      final members = await db.select(db.members).get();
      final outbox = await db.select(db.syncOutbox).get();
      final accounts = await db.select(db.localStaffAccounts).get();
      await SystemSettingsRepository(db).save(
        actorId: owner.id,
        settings: const SystemSettings(locale: 'en'),
      );
      await db.close();
      db = AppDatabase.forTesting(NativeDatabase(file));
      try {
        expect((await SystemSettingsRepository(db).load()).locale, 'en');
        expect(await db.select(db.members).get(), members);
        expect(await db.select(db.syncOutbox).get(), outbox);
        expect(await db.select(db.localStaffAccounts).get(), accounts);
      } finally {
        await db.close();
      }
    },
  );

  test(
    'report labels localize while Arabic user records stay byte-for-byte unchanged',
    () {
      const row = GymReportRow('1', [
        'نقدي',
        'ABC',
        '01012345678',
        '2026/11/25',
        'حالي',
      ]);
      const report = GymReport(
        filter: GymReportFilter(kind: GymReportKind.members),
        rows: [row],
        count: 1,
        branchName: 'فرع خاص',
      );
      final en = report.localizedCells(row, L10n.english);
      expect(
        en.first,
        'نقدي',
        reason: 'Even a member name matching a system label is user data',
      );
      expect(en.last, 'Current');
      expect(report.localizedCells(row, L10n.arabic), row.cells);
      expect(report.branchName, 'فرع خاص');
      expect(GymReport.money(12345, locale: 'en'), '\u2066123.45\u2069 EGP');
    },
  );
}
