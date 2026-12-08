import 'package:integration_test/integration_test.dart';
import '../test/member_management_revision_test.dart' as acceptance;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  acceptance.registerMemberManagementTests(native: true);
}
