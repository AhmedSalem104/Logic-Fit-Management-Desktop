import 'package:integration_test/integration_test.dart';
import '../test/store_widget_test.dart' as store;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  store.registerStoreWidgetTests(native: true);
}
