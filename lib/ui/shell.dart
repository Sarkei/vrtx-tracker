import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/widget_dienst.dart';
import '../state/dienste.dart';
import '../state/settings.dart';
import 'common.dart';
import 'einstellungen/einstellungen_screen.dart';
import 'ernaehrung/ernaehrung_screen.dart';
import 'gesundheit/gesundheit_screen.dart';
import 'start/start_screen.dart';
import 'statistik/statistik_screen.dart';
import 'training/aktive_trainingsleiste.dart';
import 'training/training_hub_screen.dart';

/// Navigationshülle im MCI-Stil: Dashboard, vereinigtes Training, Ernährung,
/// Auswertung und Garmin-Gesundheit. Unten ziehen oder der 5-Minuten-Takt
/// halten die Garmin-Daten aktuell, solange die App im Vordergrund ist.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

final appTabProvider = StateProvider<int>((ref) => 0);

class _AppShellState extends ConsumerState<AppShell> {
  static const _seiten = [
    StartScreen(),
    TrainingHubScreen(),
    ErnaehrungScreen(),
    StatistikScreen(),
    GesundheitScreen(),
    EinstellungenScreen(),
  ];

  static const _eintraege = [
    (Icons.space_dashboard_outlined, Icons.space_dashboard, 'Dashboard'),
    (Icons.fitness_center_outlined, Icons.fitness_center, 'Training'),
    (Icons.restaurant_outlined, Icons.restaurant, 'Ernährung'),
    (Icons.insights_outlined, Icons.insights, 'Auswertung'),
    (Icons.monitor_heart_outlined, Icons.monitor_heart, 'Gesundheit'),
    (Icons.settings_outlined, Icons.settings, 'Mehr'),
  ];

  static String _kurzTitel(String titel) => switch (titel) {
    'Dashboard' => 'Start',
    'Ernährung' => 'Essen',
    'Auswertung' => 'Werte',
    'Gesundheit' => 'Vital',
    _ => titel,
  };

  Timer? _liveTakt;

  @override
  void initState() {
    super.initState();
    unawaited(WidgetDienst.initialisieren());
    _liveTakt = Timer.periodic(const Duration(minutes: 5), (_) {
      if (!mounted) return;
      if (!ref.read(einstellungenProvider).garminVerbunden) return;
      unawaited(garminSynchronisieren(ref));
    });
  }

  @override
  void dispose() {
    _liveTakt?.cancel();
    super.dispose();
  }

  void _waehlen(int index) {
    ref.read(appTabProvider.notifier).state = index;
  }

  Widget _navigationZiel(int index, double breite) {
    final eintrag = _eintraege[index];
    final ziel = NavigationDestination(
      icon: Icon(eintrag.$1),
      selectedIcon: Icon(eintrag.$2),
      label: breite < 420 ? _kurzTitel(eintrag.$3) : eintrag.$3,
      tooltip: eintrag.$3,
    );
    if (breite >= 420) return ziel;
    return Semantics(
      button: true,
      label: eintrag.$3,
      onTap: () => _waehlen(index),
      child: ExcludeSemantics(child: ziel),
    );
  }

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(appTabProvider);
    ref.listen<Einstellungen>(einstellungenProvider, (alt, neu) {
      if (neu.authModus == AuthModus.unbestimmt) {
        ref.read(appTabProvider.notifier).state = 0;
      }
    });
    final breite = MediaQuery.sizeOf(context).width;
    final breit = breite >= 900;
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: Row(
              children: [
                if (breit) ...[
                  NavigationRail(
                    selectedIndex: index,
                    onDestinationSelected: _waehlen,
                    labelType: breite >= 1200
                        ? null
                        : NavigationRailLabelType.all,
                    extended: breite >= 1200,
                    minExtendedWidth: 220,
                    leading: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: VrtxWortmarke(kompakt: true),
                    ),
                    destinations: [
                      for (final (icon, selectedIcon, titel) in _eintraege)
                        NavigationRailDestination(
                          icon: Icon(icon),
                          selectedIcon: Icon(selectedIcon),
                          label: Text(titel),
                        ),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                ],
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: KeyedSubtree(
                      key: ValueKey(index),
                      child: _seiten[index],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const AktiveTrainingsleiste(),
        ],
      ),
      bottomNavigationBar: breit
          ? null
          : NavigationBar(
              selectedIndex: index,
              onDestinationSelected: _waehlen,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              labelTextStyle: breite < 420
                  ? WidgetStateProperty.resolveWith((states) {
                      final scheme = Theme.of(context).colorScheme;
                      return Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontSize: 10,
                        color: states.contains(WidgetState.selected)
                            ? scheme.onSurface
                            : scheme.onSurfaceVariant,
                      );
                    })
                  : null,
              destinations: [
                for (var index = 0; index < _eintraege.length; index++)
                  _navigationZiel(index, breite),
              ],
            ),
    );
  }
}
