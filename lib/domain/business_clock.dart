import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class BusinessClock {
  BusinessClock() {
    tz_data.initializeTimeZones();
  }

  static final tz.Location _cairo = tz.getLocation('Africa/Cairo');

  DateTime nowUtc() => DateTime.now().toUtc();

  DateTime cairoDate(DateTime instant) {
    final local = tz.TZDateTime.from(instant.toUtc(), _cairo);
    return DateTime(local.year, local.month, local.day);
  }

  DateTime cairoLocalDateTime(DateTime instant) {
    final local = tz.TZDateTime.from(instant.toUtc(), _cairo);
    return DateTime(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
      local.second,
    );
  }

  DateTime cairoDayStartUtc(DateTime day) =>
      tz.TZDateTime(_cairo, day.year, day.month, day.day).toUtc();

  DateTime cairoNextDayStartUtc(DateTime day) =>
      tz.TZDateTime(_cairo, day.year, day.month, day.day + 1).toUtc();

  String cairoTime(DateTime instant) {
    final local = tz.TZDateTime.from(instant.toUtc(), _cairo);
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}
