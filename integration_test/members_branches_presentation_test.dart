import 'package:integration_test/integration_test.dart';

import '../test/member_index_presentation_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  registerMemberPresentationTests(native: true);
}
