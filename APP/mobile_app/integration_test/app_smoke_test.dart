import 'package:integration_test/integration_test.dart';

import '../test/support/app_smoke_scenarios.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  runLocalAppSmokeScenarios(useCompactViewport: false);
}
