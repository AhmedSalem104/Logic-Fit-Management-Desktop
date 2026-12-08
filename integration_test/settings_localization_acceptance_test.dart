import 'package:integration_test/integration_test.dart';
import '../test/shell_chrome_visual_test.dart' as shell;
import '../test/localization_acceptance_test.dart' as localization;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  shell.registerShellChromeTests(
    native: true,
    evidenceRoot: 'dist/.staging/settings-1.0.33-evidence',
    captureSettings: true,
  );
  localization.registerLocalizationTests(native: true);
}
