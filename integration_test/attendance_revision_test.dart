import 'package:integration_test/integration_test.dart';
import '../test/attendance_scanner_widget_test.dart' as acceptance;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  acceptance.registerAttendanceTests(native: true);
}
