enum AppStartZiel { laden, anmeldung, onboarding, app }

AppStartZiel bestimmeStartZiel({
  required bool initialisiert,
  required bool hatAuthModus,
  required bool onboardingAbgeschlossen,
}) {
  if (!initialisiert) return AppStartZiel.laden;
  if (!hatAuthModus) return AppStartZiel.anmeldung;
  if (!onboardingAbgeschlossen) return AppStartZiel.onboarding;
  return AppStartZiel.app;
}
