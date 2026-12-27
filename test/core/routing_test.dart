import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/routing.dart';

void main() {
  test('Start-Routing lässt keine uninitialisierte App zu', () {
    expect(
      bestimmeStartZiel(
        initialisiert: false,
        hatAuthModus: true,
        onboardingAbgeschlossen: true,
      ),
      AppStartZiel.laden,
    );
  });

  test('Auth und Onboarding sind getrennte Gates', () {
    expect(
      bestimmeStartZiel(
        initialisiert: true,
        hatAuthModus: false,
        onboardingAbgeschlossen: false,
      ),
      AppStartZiel.anmeldung,
    );
    expect(
      bestimmeStartZiel(
        initialisiert: true,
        hatAuthModus: true,
        onboardingAbgeschlossen: false,
      ),
      AppStartZiel.onboarding,
    );
    expect(
      bestimmeStartZiel(
        initialisiert: true,
        hatAuthModus: true,
        onboardingAbgeschlossen: true,
      ),
      AppStartZiel.app,
    );
  });
}
