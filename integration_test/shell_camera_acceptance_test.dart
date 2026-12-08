import 'package:integration_test/integration_test.dart';
import '../test/shell_chrome_visual_test.dart';
import '../test/attendance_scanner_widget_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  registerShellChromeTests(native: true);
  registerAttendanceTests(native: true);
}
