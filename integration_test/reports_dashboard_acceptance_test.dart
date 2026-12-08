import 'package:integration_test/integration_test.dart';
import '../test/reports_dashboard_widget_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  registerReportsDashboardTests(native: true);
}
