import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'l10n/app_localizations.dart';
import 'core/routing.dart';
import 'core/akzent.dart';
import 'core/theme.dart';
import 'services/benachrichtigungen.dart';
import 'state/dienste.dart';
import 'state/settings.dart';
import 'ui/auth/anmeldung_screen.dart';
import 'ui/onboarding/onboarding_screen.dart';
import 'ui/shell.dart';
import 'ui/common.dart';

final benachrichtigungsProvider = Provider<BenachrichtigungsDienst>((ref) {
  final dienst = BenachrichtigungsDienst();
  ref.onDispose(dienst.beenden);
  return dienst;
});

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: VrtxApp()));
}

class VrtxApp extends ConsumerStatefulWidget {
  const VrtxApp({super.key, this.sprachVorgabe});

  /// Erzwingt eine Sprache statt der System-Locale. Nur für Tests gedacht
  /// (der Durchklick-Smoketest läuft auf einem en_US-Emulator und braucht
  /// deterministisch Deutsch); in Produktion immer null.
  final Locale? sprachVorgabe;

  @override
  ConsumerState<VrtxApp> createState() => _VrtxAppState();
}

class _VrtxAppState extends ConsumerState<VrtxApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_hochfahren());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState status) {
    if (status == AppLifecycleState.resumed) {
      final e = ref.read(einstellungenProvider);
      if (e.initialisiert && e.onboardingAbgeschlossen) {
        unawaited(appDiensteStarten(ref));
      }
    }
  }

  Future<void> _hochfahren() async {
    final notifier = ref.read(einstellungenProvider.notifier);
    await notifier.laden();
    final e = ref.read(einstellungenProvider);
    try {
      final benachrichtigungen = ref.read(benachrichtigungsProvider);
      await benachrichtigungen.initialisieren();
      await benachrichtigungen.konfiguriere(
        trainingsErinnerung: e.erinnereTraining && !e.urlaubsModus,
        trainingsZeit: e.trainingsZeit,
        wasserErinnerung: e.erinnereWasser && !e.urlaubsModus,
      );
    } catch (_) {
      // Fehlende Benachrichtigungsberechtigung darf die App nicht blockieren.
    }
    await appDiensteStarten(ref);
  }

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(einstellungenProvider);
    final modus = ref.watch(themeModusProvider);
    final akzent = VrtxAkzent.ausSchluessel(e.akzent) ?? VrtxAkzent.gruen;
    ref.listen<Einstellungen>(
      einstellungenProvider,
      (alt, neu) => diensteBeiBedarfStarten(ref, alt, neu),
    );
    final ziel = bestimmeStartZiel(
      initialisiert: e.initialisiert,
      hatAuthModus: e.authModus != AuthModus.unbestimmt,
      onboardingAbgeschlossen: e.onboardingAbgeschlossen,
    );
    final start = switch (ziel) {
      AppStartZiel.laden => const _LadeBildschirm(),
      AppStartZiel.anmeldung => const AnmeldungScreen(),
      AppStartZiel.onboarding => const OnboardingScreen(),
      AppStartZiel.app => const AppShell(),
    };
    return MaterialApp(
      title: 'VRTX Tracker',
      debugShowCheckedModeBanner: false,
      theme: vrtxThemeLight(akzent),
      darkTheme: vrtxThemeDark(akzent),
      themeMode: modus,
      locale: widget.sprachVorgabe,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('de'), Locale('en')],
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: start,
      ),
    );
  }
}

class _LadeBildschirm extends StatelessWidget {
  const _LadeBildschirm();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            VrtxWortmarke(),
            SizedBox(height: 24),
            CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
