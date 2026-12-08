import 'package:integration_test/integration_test.dart';
import '../test/localization_acceptance_test.dart' as acceptance;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  acceptance.registerLocalizationTests(native: true);
}
