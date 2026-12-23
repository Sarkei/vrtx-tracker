import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme.dart';
import 'services/benachrichtigungen.dart';
import 'state/app_state.dart';
import 'state/settings.dart';
import 'ui/shell.dart';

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
  const VrtxApp({super.key});

  @override
  ConsumerState<VrtxApp> createState() => _VrtxAppState();
}

class _VrtxAppState extends ConsumerState<VrtxApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hochfahren();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _hochfahren() async {
    await ref.read(benachrichtigungsProvider).initialisieren();
    final e = ref.read(einstellungenProvider);
    ref.read(benachrichtigungsProvider).konfiguriere(
          trainingsErinnerung: e.erinnereTraining,
          trainingsZeit: e.trainingsZeit,
          wasserErinnerung: e.erinnereWasser,
        );
    /* Ungesicherte Daten bei jedem Start zum Server schieben. */
    await pushUngesichert(ref);
    ref.invalidate(gesundheitHeuteProvider);
    try {
      await ref.read(gesundheitHeuteProvider.future);
    } catch (_) {
      /* Offline ist kein Fehler. */
    }
  }

  @override
  Widget build(BuildContext context) {
    final modus = ref.watch(themeModusProvider);
    return MaterialApp(
      title: 'VRTX Tracker',
      debugShowCheckedModeBanner: false,
      theme: vrtxThemeLight(),
      darkTheme: vrtxThemeDark(),
      themeMode: modus,
      home: const AppShell(),
    );
  }
}
