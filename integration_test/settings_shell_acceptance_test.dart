import 'package:integration_test/integration_test.dart';
import '../test/shell_chrome_visual_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  registerShellChromeTests(
    native: true,
    evidenceRoot: 'dist/.staging/settings-1.0.33-evidence',
    captureSettings: true,
  );
}
