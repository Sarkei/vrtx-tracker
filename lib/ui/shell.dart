import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/widget_dienst.dart';
import '../state/settings.dart';
import 'cardio/cardio_screen.dart';
import 'common.dart';
import 'einstellungen/einstellungen_screen.dart';
import 'ernaehrung/ernaehrung_screen.dart';
import 'gesundheit/gesundheit_screen.dart';
import 'start/start_screen.dart';
import 'training/aktive_trainingsleiste.dart';
import 'training/training_hub_screen.dart';

/// Navigationshülle mit Bottom Bar auf schmalen und Seitenschiene auf breiten
/// Oberflächen. Sie wird erst nach Authentifizierung und Onboarding gezeigt.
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
    CardioScreen(),
    ErnaehrungScreen(),
    GesundheitScreen(),
    EinstellungenScreen(),
  ];

  static const _eintraege = [
    (Icons.today_outlined, Icons.today, 'Start'),
    (Icons.fitness_center_outlined, Icons.fitness_center, 'Training'),
    (Icons.directions_run_outlined, Icons.directions_run, 'Cardio'),
    (Icons.restaurant_outlined, Icons.restaurant, 'Ernährung'),
    (Icons.monitor_heart_outlined, Icons.monitor_heart, 'Werte'),
    (Icons.settings_outlined, Icons.settings, 'Mehr'),
  ];

  @override
  void initState() {
    super.initState();
    unawaited(WidgetDienst.initialisieren());
  }

  void _waehlen(int index) {
    ref.read(appTabProvider.notifier).state = index;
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
                    labelType:
                        breite >= 1200 ? null : NavigationRailLabelType.all,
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
                        key: ValueKey(index), child: _seiten[index]),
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
                for (final (icon, selectedIcon, titel) in _eintraege)
                  NavigationDestination(
                    icon: Icon(icon),
                    selectedIcon: Icon(selectedIcon),
                    label: titel,
                  ),
              ],
            ),
    );
  }
}
