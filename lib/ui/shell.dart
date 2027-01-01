import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/util.dart';
import '../l10n/app_localizations.dart';
import '../services/widget_dienst.dart';
import '../state/app_state.dart';
import '../state/dienste.dart';
import '../state/settings.dart';
import 'common.dart';
import 'einstellungen/einstellungen_action.dart';
import 'ernaehrung/ernaehrung_screen.dart';
import 'gesundheit/gesundheit_screen.dart';
import 'start/start_screen.dart';
import 'statistik/statistik_screen.dart';
import 'training/aktive_trainingsleiste.dart';
import 'training/training_hub_screen.dart';

/// Navigationshuelle mit fuenf klaren Hauptbereichen. Einstellungen ist eine
/// eigene Vollbildroute und belegt keinen engen Bottom-Navigation-Platz.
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
    GesundheitScreen(),
    StatistikScreen(),
  ];

  // Die Beschriftungen kommen aus AppLocalizations (C10) und werden deshalb
  // erst im build() aus dem Context gelesen, nicht mehr als const-Liste.
  List<(IconData, IconData, String, String)> _eintraege(
    AppLocalizations l10n,
  ) => [
    (
      Icons.space_dashboard_outlined,
      Icons.space_dashboard,
      l10n.navStart,
      l10n.navStart,
    ),
    (
      Icons.fitness_center_outlined,
      Icons.fitness_center,
      l10n.navTraining,
      l10n.navTraining,
    ),
    (
      Icons.restaurant_outlined,
      Icons.restaurant,
      l10n.navErnaehrung,
      l10n.navErnaehrungKurz,
    ),
    (
      Icons.monitor_heart_outlined,
      Icons.monitor_heart,
      l10n.navVital,
      l10n.navVital,
    ),
    (
      Icons.insights_outlined,
      Icons.insights,
      l10n.navStatistiken,
      l10n.navStatistiken,
    ),
  ];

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_widgetsAktualisieren());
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

  Future<void> _widgetsAktualisieren() async {
    final datum = ymd(clock.now());
    final tag = ref.read(gesundheitHeuteProvider).valueOrNull;
    final eintraege = ref.read(tagebuchProvider(datum)).valueOrNull ?? [];
    final e = ref.read(einstellungenProvider);
    final plaene =
        ref.read(plaeneProvider).valueOrNull ?? const <PlanMitTagen>[];
    final trainingHeute = [
      for (final eintrag in plaene)
        for (final tag in eintrag.tage)
          if (tag.weekday == clock.now().weekday) (eintrag.plan, tag),
    ];
    DateTime? trainingStand;
    for (final eintrag in plaene) {
      final stand = eintrag.plan.updatedAt ?? eintrag.plan.createdAt;
      if (trainingStand == null || stand.isAfter(trainingStand)) {
        trainingStand = stand;
      }
    }
    await WidgetDienst.trainingAktualisieren(
      titel: trainingHeute.isEmpty
          ? 'Kein Training geplant'
          : trainingHeute.first.$1.name,
      details: trainingHeute.isEmpty
          ? 'Ruhetag'
          : '${trainingHeute.first.$2.label ?? 'Geplante Trainingseinheit'}\n'
                '${trainingHeute.length > 1 ? '+ ${trainingHeute.length - 1} weitere Einheiten' : ''}',
      datenStand: trainingStand,
    );
    await WidgetDienst.tagesformAktualisieren(
      schritte: tag?.schritte,
      kcalGesamt: tag?.kcalGesamt,
      kcalAktiv: tag?.kcalAktiv,
      schlafScore: tag?.schlafScore,
      bodyBattery: tag?.bbMax,
      stressAvg: tag?.stressAvg,
      datenStand: tag?.aktualisiert,
      quelle: tag == null ? null : 'Garmin Connect',
    );
    await WidgetDienst.kalorienAktualisieren(
      gegessen: eintraege.fold<double>(
        0,
        (summe, eintrag) => summe + eintrag.kcal,
      ),
      ziel: e.kalorienZiel.toDouble(),
      garminGesamt: tag?.kcalGesamt?.toDouble(),
      garminDatenStand: tag?.aktualisiert,
    );
  }

  @override
  Widget build(BuildContext context) {
    final index = ref
        .watch(appTabProvider)
        .clamp(0, _seiten.length - 1)
        .toInt();
    ref.listen<Einstellungen>(einstellungenProvider, (alt, neu) {
      if (neu.authModus == AuthModus.unbestimmt) {
        ref.read(appTabProvider.notifier).state = 0;
      }
      unawaited(_widgetsAktualisieren());
    });
    final datum = ymd(clock.now());
    ref.listen(
      gesundheitHeuteProvider,
      (alt, neu) => unawaited(_widgetsAktualisieren()),
    );
    ref.listen(
      tagebuchProvider(datum),
      (alt, neu) => unawaited(_widgetsAktualisieren()),
    );
    ref.listen(
      plaeneProvider,
      (alt, neu) => unawaited(_widgetsAktualisieren()),
    );
    final breite = MediaQuery.sizeOf(context).width;
    final breit = breite >= 900;
    final l10n = AppLocalizations.of(context);
    final eintraege = _eintraege(l10n);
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
                      for (final (icon, selectedIcon, titel, _) in eintraege)
                        NavigationRailDestination(
                          icon: Icon(icon),
                          selectedIcon: Icon(selectedIcon),
                          label: Text(titel),
                        ),
                    ],
                    trailing: Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: IconButton(
                            key: const Key('rail_einstellungen_action'),
                            tooltip: l10n.einstellungenOeffnen,
                            onPressed: () => einstellungenOeffnen(context),
                            icon: const Icon(Icons.settings_outlined),
                          ),
                        ),
                      ),
                    ),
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
              labelTextStyle: breite < 360
                  ? WidgetStateProperty.resolveWith((states) {
                      final scheme = Theme.of(context).colorScheme;
                      return Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontSize: 11,
                        letterSpacing: 0,
                        color: states.contains(WidgetState.selected)
                            ? scheme.onSurface
                            : scheme.onSurfaceVariant,
                      );
                    })
                  : null,
              destinations: [
                for (final (icon, selectedIcon, titel, kurz) in eintraege)
                  NavigationDestination(
                    icon: Icon(icon),
                    selectedIcon: Icon(selectedIcon),
                    label: breite < 420 ? kurz : titel,
                    tooltip: titel,
                  ),
              ],
            ),
    );
  }
}
