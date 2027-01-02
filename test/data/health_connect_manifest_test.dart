import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Health-Connect-Manifest', () {
    test('enthält alle Leseberechtigungen und keine Schreibberechtigungen', () {
      final manifest = File(
        'platform-overlays/android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();

      const leseberechtigungen = [
        'READ_STEPS',
        'READ_SLEEP',
        'READ_HEART_RATE',
        'READ_RESTING_HEART_RATE',
        'READ_WEIGHT',
        'READ_DISTANCE',
        'READ_TOTAL_CALORIES_BURNED',
        'READ_ACTIVE_CALORIES_BURNED',
        'READ_BASAL_METABOLIC_RATE',
        'READ_FLOORS_CLIMBED',
        'READ_BLOOD_OXYGEN',
        'READ_RESPIRATORY_RATE',
        'READ_HEART_RATE_VARIABILITY',
        'READ_VO2_MAX',
        'READ_BODY_FAT',
        'READ_EXERCISE',
      ];

      for (final berechtigung in leseberechtigungen) {
        expect(
          manifest,
          contains('android.permission.health.$berechtigung'),
          reason: 'Fehlende Berechtigung: $berechtigung',
        );
      }

      expect(manifest, isNot(contains('android.permission.health.WRITE_')));
    });
  });
}
