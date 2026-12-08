import 'package:integration_test/integration_test.dart';
import '../test/sessions_widget_test.dart' as sessions;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  sessions.registerSessionUiTests(native: true);
}
