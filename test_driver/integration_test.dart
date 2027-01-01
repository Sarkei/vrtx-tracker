// Driver für den Durchklick-Smoketest (flutter drive): nimmt die im Test
// per takeScreenshot gemeldeten Bilder entgegen und schreibt sie als
// screenshots/<name>.png in den Arbeitsbaum, damit der CI-Workflow sie als
// Artefakt hochladen kann.
import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() {
  return integrationDriver(
    onScreenshot:
        (
          String screenshotName,
          List<int> screenshotBytes, [
          Map<String, Object?>? args,
        ]) async {
          final datei = File('screenshots/$screenshotName.png');
          await datei.create(recursive: true);
          await datei.writeAsBytes(screenshotBytes);
          return true;
        },
  );
}
