import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/widget_dienst.dart';
import 'cardio/cardio_screen.dart';
import 'ernaehrung/ernaehrung_screen.dart';
import 'gesundheit/gesundheit_screen.dart';
import 'start/start_screen.dart';
import 'training/training_screen.dart';
import 'einstellungen/einstellungen_screen.dart';

/// Navigationshülle: unten auf schmalen Geräten, als Seitenschiene auf
/// breiten Fenstern (Windows und Tablets).
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;

  final _seiten = const [
    StartScreen(),
    TrainingScreen(),
    CardioScreen(),
    ErnaehrungScreen(),
    GesundheitScreen(),
    EinstellungenScreen(),
  ];

  static const _eintraege = [
    (Icons.today_outlined, 'Start'),
    (Icons.fitness_center_outlined, 'Training'),
    (Icons.directions_run_outlined, 'Cardio'),
    (Icons.restaurant_outlined, 'Ernährung'),
    (Icons.monitor_heart_outlined, 'Gesundheit'),
    (Icons.settings_outlined, 'Mehr'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetDienst.initialisieren();
  }

  @override
  Widget build(BuildContext context) {
    final breit = MediaQuery.sizeOf(context).width >= 900;
    final koerper = Row(children: [
      if (breit)
        NavigationRail(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          extended: MediaQuery.sizeOf(context).width >= 1200,
          destinations: [
            for (final (icon, titel) in _eintraege)
              NavigationRailDestination(
                icon: Icon(icon),
                selectedIcon: Icon(icon),
                label: Text(titel),
              ),
          ],
        ),
      Expanded(
        child: _seiten[_index],
      ),
    ]);
    return Scaffold(
      body: koerper,
      bottomNavigationBar: breit
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: [
                for (final (icon, titel) in _eintraege)
                  NavigationDestination(
                    icon: Icon(icon),
                    selectedIcon: Icon(icon),
                    label: titel,
                  ),
              ],
            ),
    );
  }
}
