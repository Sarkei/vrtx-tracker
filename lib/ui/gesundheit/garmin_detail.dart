import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util.dart';
import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../common.dart';
import '../widgets/werte_verlauf.dart';
import 'schlaf_uebersicht.dart';

enum GarminMessart {
  schritte,
  distanz,
  etagen,
  kalorienGesamt,
  kalorienAktiv,
  schlaf,
  schlafScore,
  bodyBattery,
  ruhepuls,
  hrv,
  stress,
  spo2,
  atem,
  vo2max,
  readiness,
}

extension GarminMessartInfo on GarminMessart {
  String get titel => switch (this) {
    GarminMessart.schritte => 'Schritte',
    GarminMessart.distanz => 'Distanz',
    GarminMessart.etagen => 'Etagen',
    GarminMessart.kalorienGesamt => 'Garmin-Gesamtverbrauch',
    GarminMessart.kalorienAktiv => 'Aktivkalorien',
    GarminMessart.schlaf => 'Schlaf',
    GarminMessart.schlafScore => 'Schlafscore',
    GarminMessart.bodyBattery => 'Body Battery',
    GarminMessart.ruhepuls => 'Ruhepuls',
    GarminMessart.hrv => 'HRV',
    GarminMessart.stress => 'Stress',
    GarminMessart.spo2 => 'SpO₂',
    GarminMessart.atem => 'Atemfrequenz',
    GarminMessart.vo2max => 'VO₂max',
    GarminMessart.readiness => 'Readiness',
  };

  String get einheit => switch (this) {
    GarminMessart.schritte => 'Schritte',
    GarminMessart.distanz => 'km',
    GarminMessart.etagen => 'Etagen',
    GarminMessart.kalorienGesamt || GarminMessart.kalorienAktiv => 'kcal',
    GarminMessart.schlaf => 'h',
    GarminMessart.schlafScore => 'Punkte',
    GarminMessart.bodyBattery => '/ 100',
    GarminMessart.ruhepuls => 'bpm',
    GarminMessart.hrv => 'ms',
    GarminMessart.stress => 'Stresswert',
    GarminMessart.spo2 => '%',
    GarminMessart.atem => '/min',
    GarminMessart.vo2max => 'ml/kg/min',
    GarminMessart.readiness => '/ 100',
  };

  IconData get icon => switch (this) {
    GarminMessart.schritte => Icons.directions_walk,
    GarminMessart.distanz => Icons.route_outlined,
    GarminMessart.etagen => Icons.stairs_outlined,
    GarminMessart.kalorienGesamt ||
    GarminMessart.kalorienAktiv => Icons.local_fire_department_outlined,
    GarminMessart.schlaf || GarminMessart.schlafScore => Icons.bedtime_outlined,
    GarminMessart.bodyBattery => Icons.battery_charging_full_outlined,
    GarminMessart.ruhepuls => Icons.favorite_border,
    GarminMessart.hrv => Icons.graphic_eq_outlined,
    GarminMessart.stress => Icons.psychology_alt_outlined,
    GarminMessart.spo2 => Icons.air_outlined,
    GarminMessart.atem => Icons.monitor_outlined,
    GarminMessart.vo2max => Icons.trending_up_outlined,
    GarminMessart.readiness => Icons.bolt_outlined,
  };

  String get beschreibung => switch (this) {
    GarminMessart.schritte =>
      'Tägliche Schrittzahl aus den gespeicherten Garmin-Tageswerten.',
    GarminMessart.distanz => 'Täglich zurückgelegte Distanz laut Garmin.',
    GarminMessart.etagen => 'Erfasste Stockwerke pro Tag.',
    GarminMessart.kalorienGesamt => 'Gesamtverbrauch inklusive Grund- und Aktivumsatz. Dieser Wert wird nicht zusätzlich zum Essensbudget addiert.',
    GarminMessart.kalorienAktiv =>
      'Aktiver Anteil des Garmin-Gesamtverbrauchs.',
    GarminMessart.schlaf =>
      'Gemeldete Schlafdauer und Schlafphasen ohne geschätzte Fehlwerte.',
    GarminMessart.schlafScore =>
      'Von Garmin berechneter Schlafscore mit Dauer und Phasen der Nacht.',
    GarminMessart.bodyBattery => 'Höchster Body-Battery-Wert des Tages.',
    GarminMessart.ruhepuls => 'Täglich gemeldete Herzfrequenz in Ruhe.',
    GarminMessart.hrv => 'Herzfrequenzvariabilität laut Garmin.',
    GarminMessart.stress => 'Durchschnittlicher Stresswert pro Tag.',
    GarminMessart.spo2 => 'Durchschnittliche Sauerstoffsättigung laut Garmin.',
    GarminMessart.atem => 'Atemzüge pro Minute laut Garmin.',
    GarminMessart.vo2max =>
      'Von Garmin geschätzte maximale Sauerstoffaufnahme.',
    GarminMessart.readiness => 'Garmin-Bereitschaftswert des Tages.',
  };

  int get dezimalstellen => switch (this) {
    GarminMessart.distanz => 2,
    GarminMessart.schlaf ||
    GarminMessart.spo2 ||
    GarminMessart.atem ||
    GarminMessart.vo2max => 1,
    _ => 0,
  };

  bool get nullBasis => switch (this) {
    GarminMessart.ruhepuls ||
    GarminMessart.hrv ||
    GarminMessart.stress ||
    GarminMessart.spo2 ||
    GarminMessart.atem ||
    GarminMessart.vo2max ||
    GarminMessart.readiness => false,
    _ => true,
  };

  double? wert(HealthDay tag) => switch (this) {
    GarminMessart.schritte => tag.schritte?.toDouble(),
    GarminMessart.distanz => tag.distanzM == null ? null : tag.distanzM! / 1000,
    GarminMessart.etagen => tag.etagen?.toDouble(),
    GarminMessart.kalorienGesamt => tag.kcalGesamt?.toDouble(),
    GarminMessart.kalorienAktiv => tag.kcalAktiv?.toDouble(),
    GarminMessart.schlaf =>
      tag.schlafDauerS == null ? null : tag.schlafDauerS! / 3600,
    GarminMessart.schlafScore => tag.schlafScore?.toDouble(),
    GarminMessart.bodyBattery => tag.bbMax?.toDouble(),
    GarminMessart.ruhepuls => tag.hfRuhe?.toDouble(),
    GarminMessart.hrv => tag.hrv,
    GarminMessart.stress => tag.stressAvg?.toDouble(),
    GarminMessart.spo2 => tag.spo2,
    GarminMessart.atem => tag.atem,
    GarminMessart.vo2max => tag.vo2max,
    GarminMessart.readiness => tag.readiness?.toDouble(),
  };

  String format(double? wert) {
    if (wert == null) return 'Nicht gespeichert';
    return '${vrtxZahlText(wert, dezimalstellen: dezimalstellen)} $einheit';
  }

  List<(DateTime, double)> historie(Iterable<HealthDay> tage) {
    final werte = <(DateTime, double)>[];
    for (final tag in tage) {
      final datumText = datumKurz(tag.tagYmd);
      final messwert = wert(tag);
      if (datumText == null || messwert == null) continue;
      werte.add((DateTime.parse(datumText), messwert));
    }
    werte.sort((a, b) => a.$1.compareTo(b.$1));
    return werte;
  }

  List<VrtxDetailEintrag> zugehoerigeWerte(HealthDay tag) {
    String zahl(num? wert, [int stellen = 0]) => wert == null
        ? 'Nicht gespeichert'
        : vrtxZahlText(wert, dezimalstellen: stellen);
    String minuten(int? sekunden) => sekunden == null
        ? 'Nicht gespeichert'
        : '${(sekunden / 60).round()} min';
    return switch (this) {
      GarminMessart.schritte => [
        if (tag.distanzM != null)
          VrtxDetailEintrag('Distanz', '${zahl(tag.distanzM! / 1000, 2)} km'),
        if (tag.kcalAktiv != null)
          VrtxDetailEintrag('Aktivkalorien', '${zahl(tag.kcalAktiv)} kcal'),
        if (tag.etagen != null) VrtxDetailEintrag('Etagen', zahl(tag.etagen)),
      ],
      GarminMessart.distanz => [
        if (tag.schritte != null)
          VrtxDetailEintrag('Schritte', zahl(tag.schritte)),
        if (tag.etagen != null) VrtxDetailEintrag('Etagen', zahl(tag.etagen)),
      ],
      GarminMessart.etagen => [
        if (tag.schritte != null)
          VrtxDetailEintrag('Schritte', zahl(tag.schritte)),
        if (tag.distanzM != null)
          VrtxDetailEintrag('Distanz', '${zahl(tag.distanzM! / 1000, 2)} km'),
      ],
      GarminMessart.kalorienGesamt => [
        VrtxDetailEintrag(
          'Aktivanteil',
          tag.kcalAktiv == null
              ? 'Nicht gespeichert'
              : '${zahl(tag.kcalAktiv)} kcal',
        ),
        VrtxDetailEintrag(
          'Ruheanteil',
          tag.kcalRuhe == null
              ? 'Nicht gespeichert'
              : '${zahl(tag.kcalRuhe)} kcal',
        ),
        if (tag.datenBis != null)
          VrtxDetailEintrag('Garmin-Datenstand', tag.datenBis!),
      ],
      GarminMessart.kalorienAktiv => [
        VrtxDetailEintrag(
          'Gesamtverbrauch',
          tag.kcalGesamt == null
              ? 'Nicht gespeichert'
              : '${zahl(tag.kcalGesamt)} kcal',
        ),
        VrtxDetailEintrag(
          'Ruheanteil',
          tag.kcalRuhe == null
              ? 'Nicht gespeichert'
              : '${zahl(tag.kcalRuhe)} kcal',
        ),
      ],
      GarminMessart.schlaf => [
        if (tag.schlafScore != null)
          VrtxDetailEintrag('Schlafscore', zahl(tag.schlafScore)),
        if (tag.schlafQualitaet != null)
          VrtxDetailEintrag('Qualität', tag.schlafQualitaet!),
        VrtxDetailEintrag('Tiefschlaf', minuten(tag.tiefS)),
        VrtxDetailEintrag('Leichtschlaf', minuten(tag.leichtS)),
        VrtxDetailEintrag('REM-Schlaf', minuten(tag.remS)),
        VrtxDetailEintrag('Wachzeit', minuten(tag.wachS)),
        if (tag.schlafHf != null)
          VrtxDetailEintrag(
            'Herzfrequenz im Schlaf',
            '${zahl(tag.schlafHf, 1)} bpm',
          ),
        if (tag.spo2Nacht != null)
          VrtxDetailEintrag('SpO₂ Nacht', '${zahl(tag.spo2Nacht, 1)} %'),
        if (tag.atemNacht != null)
          VrtxDetailEintrag(
            'Atemfrequenz Nacht',
            '${zahl(tag.atemNacht, 1)} /min',
          ),
      ],
      GarminMessart.schlafScore => [
        if (tag.schlafDauerS != null)
          VrtxDetailEintrag(
            'Schlafdauer',
            '${zahl(tag.schlafDauerS! / 3600, 1)} h',
          ),
        if (tag.schlafQualitaet != null)
          VrtxDetailEintrag('Qualität', tag.schlafQualitaet!),
      ],
      GarminMessart.bodyBattery => [
        VrtxDetailEintrag(
          'Niedrigster Wert',
          tag.bbMin == null ? 'Nicht gespeichert' : '${zahl(tag.bbMin)} / 100',
        ),
        VrtxDetailEintrag(
          'Höchster Wert',
          tag.bbMax == null ? 'Nicht gespeichert' : '${zahl(tag.bbMax)} / 100',
        ),
        if (tag.stressAvg != null)
          VrtxDetailEintrag('Stress durchschnittlich', zahl(tag.stressAvg)),
      ],
      GarminMessart.ruhepuls => [
        if (tag.hfMin != null)
          VrtxDetailEintrag(
            'Niedrigste Herzfrequenz',
            '${zahl(tag.hfMin)} bpm',
          ),
        if (tag.hfMax != null)
          VrtxDetailEintrag('Höchste Herzfrequenz', '${zahl(tag.hfMax)} bpm'),
        if (tag.hrv != null) VrtxDetailEintrag('HRV', '${zahl(tag.hrv)} ms'),
      ],
      GarminMessart.hrv => [
        if (tag.hrvStatus != null) VrtxDetailEintrag('Status', tag.hrvStatus!),
        if (tag.hfRuhe != null)
          VrtxDetailEintrag('Ruhepuls', '${zahl(tag.hfRuhe)} bpm'),
      ],
      GarminMessart.stress => [
        if (tag.stressMax != null)
          VrtxDetailEintrag('Maximaler Stresswert', zahl(tag.stressMax)),
        if (tag.bbMax != null)
          VrtxDetailEintrag('Body Battery maximal', '${zahl(tag.bbMax)} / 100'),
      ],
      GarminMessart.spo2 => [
        VrtxDetailEintrag(
          'Nächtlicher Wert',
          tag.spo2Nacht == null
              ? 'Nicht gespeichert'
              : '${zahl(tag.spo2Nacht, 1)} %',
        ),
      ],
      GarminMessart.atem => [
        VrtxDetailEintrag(
          'Nächtlicher Wert',
          tag.atemNacht == null
              ? 'Nicht gespeichert'
              : '${zahl(tag.atemNacht, 1)} /min',
        ),
      ],
      GarminMessart.vo2max => [
        if (tag.fitnessAlter != null)
          VrtxDetailEintrag('Fitnessalter', '${zahl(tag.fitnessAlter)} Jahre'),
        if (tag.fitnessTrend != null)
          VrtxDetailEintrag('Fitness-Trend', zahl(tag.fitnessTrend, 1)),
      ],
      GarminMessart.readiness => [
        if (tag.readinessLevel != null)
          VrtxDetailEintrag('Level', tag.readinessLevel!),
        if (tag.trainingsStatus != null)
          VrtxDetailEintrag('Trainingsstatus', tag.trainingsStatus!),
        if (tag.schlafScore != null)
          VrtxDetailEintrag('Schlafscore', zahl(tag.schlafScore)),
      ],
    };
  }
}

Future<void> garminMesswertOeffnen(
  BuildContext context,
  GarminMessart messart, {
  List<VrtxDetailEintrag> zusaetzlich = const [],
  String? beschreibung,
}) {
  return Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => GarminDetailSeite(
        messart: messart,
        zusaetzlich: zusaetzlich,
        beschreibung: beschreibung,
      ),
    ),
  );
}

class GarminDetailSeite extends ConsumerStatefulWidget {
  final GarminMessart messart;
  final List<VrtxDetailEintrag> zusaetzlich;
  final String? beschreibung;

  const GarminDetailSeite({
    super.key,
    required this.messart,
    this.zusaetzlich = const [],
    this.beschreibung,
  });

  @override
  ConsumerState<GarminDetailSeite> createState() => _GarminDetailSeiteState();
}

class _GarminDetailSeiteState extends ConsumerState<GarminDetailSeite> {
  static const _bereiche = [7, 30, 90, 365];
  int _bereich = 30;

  @override
  Widget build(BuildContext context) {
    final messart = widget.messart;
    final istSchlaf =
        messart == GarminMessart.schlaf || messart == GarminMessart.schlafScore;
    final heute = ref.watch(gesundheitHeuteProvider).valueOrNull;
    final reihe =
        ref.watch(gesundheitReiheProvider).valueOrNull ?? const <HealthDay>[];
    final sortiert = reihe.toList()
      ..sort((a, b) => a.tagYmd.compareTo(b.tagYmd));
    final aktuell = heute ?? (sortiert.isEmpty ? null : sortiert.last);
    final jetzt = clock.now();
    final ab = DateTime(
      jetzt.year,
      jetzt.month,
      jetzt.day,
    ).subtract(Duration(days: _bereich - 1));
    final fenster = sortiert.where((tag) {
      final datum = datumKurz(tag.tagYmd);
      if (datum == null) return false;
      return !DateTime.parse(datum).isBefore(ab);
    }).toList();
    final werte = messart.historie(fenster);
    const schlafLabels = <String>{
      'Schlafscore',
      'Schlafdauer',
      'Qualität',
      'Schlafqualität',
      'Tiefschlaf',
      'Leichtschlaf',
      'REM-Schlaf',
      'Wachzeit',
      'Herzfrequenz im Schlaf',
      'SpO₂ Nacht',
      'Atemfrequenz Nacht',
      'Stress im Schlaf',
    };
    final zugehoerige = <VrtxDetailEintrag>[
      if (aktuell != null && !istSchlaf) ...messart.zugehoerigeWerte(aktuell),
      if (aktuell != null)
        ...widget.zusaetzlich.where(
          (eintrag) => !istSchlaf || !schlafLabels.contains(eintrag.label),
        ),
    ];
    final beschriftungen = <String>{};
    final eindeutigeZugehoerige = zugehoerige
        .where((eintrag) => beschriftungen.add(eintrag.label))
        .toList();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      key: const Key('garmin_detail_page'),
      appBar: AppBar(title: Text(messart.titel)),
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 900,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Card(
              color: istSchlaf ? scheme.surface : scheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: istSchlaf && aktuell != null
                    ? SchlafUebersicht(tag: aktuell, mitNachtwerten: true)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(messart.icon, size: 32, color: scheme.primary),
                          const SizedBox(height: 16),
                          Text(
                            aktuell == null
                                ? l10n.garminKeineDaten
                                : messart.format(messart.wert(aktuell)),
                            style: textTheme.headlineMedium?.copyWith(
                              color: scheme.onPrimaryContainer,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                aktuell == null
                                    ? l10n.garminKeineDatenBeschreibung
                                    : l10n.garminAktualisiertAm(
                                        _datum(context, aktuell.tagYmd),
                                        _zeit(context, aktuell.aktualisiert),
                                      ),
                                maxLines: 1,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: scheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              widget.beschreibung ?? messart.beschreibung,
              style: textTheme.bodyLarge,
            ),
            if (eindeutigeZugehoerige.isNotEmpty) ...[
              VrtxAbschnitt(l10n.garminZugehoerigeWerte),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: [
                      for (final eintrag in eindeutigeZugehoerige)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              Expanded(child: Text(eintrag.label)),
                              const SizedBox(width: 16),
                              Flexible(
                                child: Text(
                                  eintrag.wert,
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            VrtxAbschnitt(
              l10n.garminVerlauf,
              beschreibung: l10n.garminVerlaufBeschreibung,
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tage in _bereiche)
                  ChoiceChip(
                    label: Text(
                      tage == 365
                          ? l10n.garminZwoelfMonate
                          : l10n.garminTageWert(tage),
                    ),
                    selected: _bereich == tage,
                    onSelected: (_) => setState(() => _bereich = tage),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: werte.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(l10n.garminKeineMesswerteZeitraum),
                      )
                    : WerteVerlaufDiagramm(
                        werte: werte,
                        einheit: messart.einheit,
                        dezimalstellen: messart.dezimalstellen,
                        nullBasis: messart.nullBasis,
                      ),
              ),
            ),
            VrtxAbschnitt(
              l10n.garminHistorie,
              beschreibung: l10n.garminHistorieBeschreibung,
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: werte.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(l10n.garminKeineHistorie),
                      )
                    : Column(
                        children: [
                          for (final wert in werte.reversed)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  Expanded(child: Text(vrtxDatumText(wert.$1))),
                                  Text(
                                    messart.format(wert.$2),
                                    style: const TextStyle(
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _datum(BuildContext context, String? wert) {
    final datum = datumKurz(wert);
    if (datum == null) return AppLocalizations.of(context).garminDatumUnbekannt;
    final teile = datum.split('-');
    return '${teile[2]}.${teile[1]}.${teile[0]}';
  }

  static String _zeit(BuildContext context, DateTime wert) {
    final lokal = wert.toLocal();
    return AppLocalizations.of(context).garminUhrWert(
      '${lokal.hour.toString().padLeft(2, '0')}:${lokal.minute.toString().padLeft(2, '0')}',
    );
  }
}
