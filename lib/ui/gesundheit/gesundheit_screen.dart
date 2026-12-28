import 'package:drift/drift.dart' show Value;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';
import '../../core/util.dart';
import '../../data/api.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import '../../state/dienste.dart';
import '../../state/settings.dart';
import '../common.dart';
import '../shell.dart';
import 'garmin_panel.dart';
import 'umfaenge_karte.dart';
import 'writeback_panel.dart';

/// Lokale Körper- und Aktivitätsdaten haben Vorrang. Garmin-Inhalte erscheinen
/// nur bei Verbindung oder tatsächlich gespeicherten Werten.
class GesundheitScreen extends ConsumerStatefulWidget {
  const GesundheitScreen({super.key});

  @override
  ConsumerState<GesundheitScreen> createState() => _GesundheitScreenState();
}

class _GesundheitScreenState extends ConsumerState<GesundheitScreen> {
  final _gewicht = TextEditingController();
  final _wasser = TextEditingController();
  bool _bearbeitet = false;
  bool _speichert = false;
  bool _synchronisiert = false;
  bool _historieArbeit = false;
  String? _historieMeldung;
  VrtxStatusArt? _statusArt;
  String? _status;

  @override
  void initState() {
    super.initState();
    final e = ref.read(einstellungenProvider);
    _gewicht.text = e.gewichtKg.toStringAsFixed(1);
  }

  @override
  void dispose() {
    _gewicht.dispose();
    _wasser.dispose();
    super.dispose();
  }

  double? _double(String wert) =>
      double.tryParse(wert.trim().replaceFirst(',', '.'));
  int? _int(String wert) => int.tryParse(wert.trim());

  Future<void> _koerperSpeichern() async {
    final gewicht = _double(_gewicht.text);
    final wasser = _int(_wasser.text);
    if (gewicht != null && (gewicht < 30 || gewicht > 300)) {
      _zeigeStatus(
          VrtxStatusArt.fehler, 'Gewicht muss zwischen 30 und 300 kg liegen.');
      return;
    }
    if (wasser != null && (wasser < 0 || wasser > 20000)) {
      _zeigeStatus(
          VrtxStatusArt.fehler, 'Wasser muss zwischen 0 und 20000 ml liegen.');
      return;
    }
    if (gewicht == null && wasser == null) {
      _zeigeStatus(VrtxStatusArt.fehler,
          'Bitte erfasse mindestens Gewicht oder Wasser.');
      return;
    }
    setState(() {
      _speichert = true;
      _status = null;
    });
    final datum = ymd(clock.now());
    try {
      await ref.read(dbProvider).koerperSpeichern(KoerperLogsCompanion(
            tagYmd: Value(datum),
            gewichtKg: gewicht == null ? const Value.absent() : Value(gewicht),
            wasserMl: wasser == null ? const Value.absent() : Value(wasser),
            updatedAt: Value(clock.now()),
          ));
      final e = ref.read(einstellungenProvider);
      final api = ref.read(apiClientProvider);
      var synchronisiert = false;
      if (e.authModus.istKonto && api.bereit) {
        try {
          await api.pushKoerper({
            'datum': datum,
            if (gewicht != null) 'gewichtKg': gewicht,
            if (wasser != null) 'wasserMl': wasser,
          });
          synchronisiert = true;
        } on ApiException {
          // Der lokale Wert ist bereits gespeichert und bleibt sichtbar.
        }
      }
      _bearbeitet = false;
      _zeigeStatus(
        synchronisiert ? VrtxStatusArt.erfolg : VrtxStatusArt.info,
        synchronisiert
            ? 'Körperdaten lokal und im VRTX-Konto gespeichert.'
            : e.authModus.istKonto
                ? 'Lokal gespeichert. Die Server-Synchronisation war nicht möglich.'
                : 'Körperdaten lokal auf diesem Gerät gespeichert.',
      );
    } catch (_) {
      _zeigeStatus(VrtxStatusArt.fehler,
          'Die Körperdaten konnten nicht gespeichert werden.');
    } finally {
      if (mounted) setState(() => _speichert = false);
    }
  }

  void _zeigeStatus(VrtxStatusArt art, String text) {
    if (!mounted) return;
    setState(() {
      _statusArt = art;
      _status = text;
    });
  }

  Future<void> _garminHistorie() async {
    if (_historieArbeit) return;
    setState(() {
      _historieArbeit = true;
      _historieMeldung = null;
    });
    final fehler = await garminHistorieLaden(
      ref,
      fortschritt: (meldung) {
        if (mounted) setState(() => _historieMeldung = meldung);
      },
    );
    if (!mounted) return;
    setState(() {
      _historieArbeit = false;
      _historieMeldung =
          fehler ?? 'Garmin-Historie geladen und lokal übernommen.';
    });
  }

  Future<void> _garminSync() async {
    setState(() {
      _synchronisiert = true;
      _status = null;
    });
    try {
      final ergebnis = await garminSynchronisieren(ref);
      if (ergebnis == null) {
        _zeigeStatus(VrtxStatusArt.info,
            'Garmin ist nicht verbunden oder der Server ist nicht konfiguriert.');
      } else {
        _zeigeStatus(
          ergebnis.ok ? VrtxStatusArt.erfolg : VrtxStatusArt.info,
          ergebnis.kurzmeldung,
        );
      }
    } catch (fehler) {
      _zeigeStatus(
        VrtxStatusArt.fehler,
        fehler is ApiException
            ? fehler.meldung
            : 'Garmin ist derzeit nicht erreichbar. Lokale Daten bleiben verfügbar.',
      );
    } finally {
      if (mounted) setState(() => _synchronisiert = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(einstellungenProvider);
    final garminFehler = ref.watch(garminFehlerProvider);
    ref.watch(koerperProvider);
    final gesundheit = ref.watch(gesundheitHeuteProvider);
    final reihe = ref.watch(gesundheitReiheProvider);
    final cardio = ref.watch(cardioVerlaufProvider);
    final plaene = ref.watch(plaeneProvider);
    final tag = gesundheit.valueOrNull;
    final gespeicherteGarminDaten =
        tag != null || (reihe.valueOrNull?.isNotEmpty ?? false);

    ref.listen(koerperProvider, (alt, neu) {
      final wert = neu.valueOrNull;
      if (wert != null && !_bearbeitet) {
        if (wert.gewichtKg != null) {
          _gewicht.text = wert.gewichtKg!.toStringAsFixed(1);
        }
        if (wert.wasserMl != null) {
          _wasser.text = '${wert.wasserMl}';
        }
      }
    });

    final heuteTraining = plaene.maybeWhen(
      data: (liste) => [
        for (final p in liste)
          for (final t in p.tage)
            if (t.weekday == clock.now().weekday) (p.plan, t),
      ],
      orElse: () => <(WorkoutPlan, PlanDay)>[],
    );

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _garminSyncQuiet,
          child: VrtxPage(
            children: [
            const VrtxSeitenKopf(
              titel: 'Gesundheit und Körper',
              beschreibung:
                  'Erfasse deine eigenen Werte und sieh optionale Garmin-Daten an einem Ort.',
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Icon(Icons.sync,
                      size: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Live-Sync mit Garmin: Server-Takt alle 10 Minuten, App-Takt alle 5 Minuten im Vordergrund. Ziehe nach unten zum sofortigen Abruf.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Heute erfassen',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      'Leere Felder bleiben unverändert. Wasser kann auch 0 ml sein.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final felder = [
                          TextField(
                            controller: _gewicht,
                            enabled: !_speichert,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9.,]'))
                            ],
                            onChanged: (_) => _bearbeitet = true,
                            decoration: const InputDecoration(
                              labelText: 'Gewicht',
                              suffixText: 'kg',
                              prefixIcon: Icon(Icons.monitor_weight_outlined),
                            ),
                          ),
                          TextField(
                            controller: _wasser,
                            enabled: !_speichert,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly
                            ],
                            onChanged: (_) => _bearbeitet = true,
                            decoration: const InputDecoration(
                              labelText: 'Wasser',
                              suffixText: 'ml',
                              prefixIcon: Icon(Icons.water_drop_outlined),
                            ),
                          ),
                        ];
                        if (constraints.maxWidth < 560) {
                          return Column(
                            children: [
                              felder[0],
                              const SizedBox(height: 12),
                              felder[1],
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: felder[0]),
                            const SizedBox(width: 12),
                            Expanded(child: felder[1]),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        onPressed: _speichert ? null : _koerperSpeichern,
                        icon: _speichert
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.save_outlined),
                        label: const Text('Körperdaten speichern'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_status != null) ...[
              const SizedBox(height: 12),
              VrtxStatusBand(art: _statusArt!, text: _status!),
            ] else if (e.garminVerbunden && garminFehler != null) ...[
              const SizedBox(height: 12),
              VrtxStatusBand(art: VrtxStatusArt.info, text: garminFehler),
            ],
            const VrtxAbschnitt('Deine Aktivitäten'),
            const SizedBox(height: 16),
            const UmfaengeKarte(),
            const SizedBox(height: 8),
            const WritebackPanel(),
            Card(
              child: Column(
                children: [
                  ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    leading: const Icon(Icons.fitness_center_outlined),
                    title: Text(heuteTraining.isEmpty
                        ? 'Kein Training geplant'
                        : heuteTraining.first.$1.name),
                    subtitle: Text(
                      heuteTraining.isEmpty
                          ? 'Plane eine Einheit oder trainiere spontan.'
                          : heuteTraining.first.$2.label ??
                              'Heutige Trainingseinheit',
                    ),
                    trailing: const Icon(Icons.arrow_forward),
                    onTap: () => ref.read(appTabProvider.notifier).state = 1,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    leading: const Icon(Icons.directions_run_outlined),
                    title: Text(
                      cardio.valueOrNull?.isNotEmpty == true
                          ? '${cardio.valueOrNull!.length} ${cardio.valueOrNull!.length == 1 ? 'Cardio-Aktivität' : 'Cardio-Aktivitäten'} gespeichert'
                          : 'Noch keine Cardio-Aktivität',
                    ),
                    subtitle: const Text(
                        'Eigene GPS- und Cardio-Daten bleiben ohne Garmin nutzbar.'),
                    trailing: const Icon(Icons.arrow_forward),
                    onTap: () => ref.read(appTabProvider.notifier).state = 1,
                  ),
                ],
              ),
            ),
            if (e.garminVerbunden || gespeicherteGarminDaten) ...[
              VrtxAbschnitt(
                e.garminVerbunden
                    ? 'Garmin Gesundheit'
                    : 'Gespeicherte Garmin-Daten',
                beschreibung: e.garminVerbunden
                    ? 'Schlaf, Erholung und Gesundheitswerte aus deinem verbundenen Konto.'
                    : 'Diese Werte bleiben lokal sichtbar, auch nach dem Trennen von Garmin.',
                trailing: e.garminVerbunden
                    ? TextButton.icon(
                        onPressed: _synchronisiert ? null : _garminSync,
                        icon: _synchronisiert
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.sync),
                        label: const Text('Aktualisieren'),
                      )
                    : null,
              ),
              if (e.garminVerbunden) ...[
                const SizedBox(height: 12),
                const GarminStatusPanel(),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _historieArbeit ? null : _garminHistorie,
                    icon: _historieArbeit
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.history),
                    label: const Text('Historie laden (1 Jahr)'),
                  ),
                ),
                if (_historieMeldung != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _historieMeldung!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 12),
              ],
              if (tag == null)
                VrtxLeerZustand(
                  icon: Icons.watch_outlined,
                  titel: 'Noch keine Tageswerte geladen',
                  text: e.garminVerbunden
                      ? 'Synchronisiere dein Garmin-Konto. Bis dahin bleiben alle lokalen Funktionen uneingeschränkt nutzbar.'
                      : 'Für heute sind keine Garmin-Tageswerte gespeichert.',
                  aktionsText:
                      e.garminVerbunden ? 'Jetzt synchronisieren' : null,
                  onPressed: e.garminVerbunden ? _garminSync : null,
                )
              else ...[
                _SchlafKarte(tag: tag),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) => GridView.count(
                    crossAxisCount: constraints.maxWidth < 520 ? 2 : 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.45,
                    children: [
                      _WertKarte('Ruhepuls',
                          tag.hfRuhe == null ? '-' : '${tag.hfRuhe} bpm'),
                      _WertKarte(
                          'HRV',
                          tag.hrv == null
                              ? '-'
                              : '${tag.hrv!.toStringAsFixed(0)} ms'),
                      _WertKarte('Stress Ø', '${tag.stressAvg ?? '-'}'),
                      _WertKarte('Body Battery',
                          tag.bbMax == null ? '-' : '${tag.bbMax} %'),
                      _WertKarte('Etagen', '${tag.etagen ?? '-'}'),
                      _WertKarte(
                          'SpO₂',
                          tag.spo2 == null
                              ? '-'
                              : '${tag.spo2!.toStringAsFixed(1)} %'),
                      _WertKarte(
                          'Atemfrequenz',
                          tag.atem == null
                              ? '-'
                              : '${tag.atem!.toStringAsFixed(1)} /min'),
                      _WertKarte(
                          'VO₂max', tag.vo2max?.toStringAsFixed(1) ?? '-'),
                      _WertKarte('Schritte', '${tag.schritte ?? '-'}'),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _VerlaufKarte(reihe: reihe.valueOrNull ?? const <HealthDay>[]),
              ],
              if (e.garminVerbunden) ...[
                const SizedBox(height: 16),
                const GarminAktivitaetenPanel(),
              ],
            ],
          ],
          ),
        ),
      ),
    );
  }

  Future<void> _garminSyncQuiet() async {
    try {
      await garminSynchronisieren(ref);
    } catch (_) {
      // Pull-to-Refresh schluckt technische Fehler still; der naechste Takt
      // oder der manuelle Abruf im Garmin-Panel meldet sie sichtbar.
    }
  }
}

class _SchlafKarte extends StatelessWidget {
  final HealthDay tag;
  const _SchlafKarte({required this.tag});

  @override
  Widget build(BuildContext context) {
    final stunden = (tag.schlafDauerS ?? 0) / 3600;
    final phasen = [
      ('Tief', tag.tiefS ?? 0, const Color(0xFF275D9A)),
      ('REM', tag.remS ?? 0, const Color(0xFF6C4AB6)),
      ('Leicht', tag.leichtS ?? 0, const Color(0xFF57B887)),
      ('Wach', tag.wachS ?? 0, Colors.orange),
    ];
    final gesamt = phasen.fold<int>(0, (summe, phase) => summe + phase.$2);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    'Schlaf',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    tag.schlafScore == null
                        ? 'Kein Score'
                        : 'Score ${tag.schlafScore}',
                    style: Theme.of(context).textTheme.titleMedium,
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(gesamt > 0
                ? '${stunden.toStringAsFixed(1)} Stunden'
                : 'Keine Schlafdaten für heute.'),
            if (gesamt > 0) ...[
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 14,
                  child: Row(
                    children: [
                      for (final (_, sekunden, farbe) in phasen)
                        if (sekunden > 0)
                          Expanded(
                              flex: sekunden, child: Container(color: farbe)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  for (final (name, sekunden, farbe) in phasen)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 8, height: 8, color: farbe),
                        const SizedBox(width: 6),
                        Text('$name ${(sekunden / 60).round()} min'),
                      ],
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WertKarte extends StatelessWidget {
  final String titel;
  final String wert;
  const _WertKarte(this.titel, this.wert);

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              titel,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 6),
            Text(wert, style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
      ),
    );
  }
}

class _VerlaufKarte extends ConsumerStatefulWidget {
  final List<HealthDay> reihe;
  const _VerlaufKarte({required this.reihe});

  @override
  ConsumerState<_VerlaufKarte> createState() => _VerlaufKarteState();
}

class _VerlaufKarteState extends ConsumerState<_VerlaufKarte> {
  int _bereich = 30;
  static const _bereiche = [7, 30, 90, 365];

  @override
  Widget build(BuildContext context) {
    final tage = widget.reihe.where((tag) => tag.schritte != null).toList();
    if (tage.isEmpty) return const SizedBox.shrink();
    final letzte = tage.length > _bereich
        ? tage.sublist(tage.length - _bereich)
        : tage;
    final maximum = letzte.fold<int>(
        0, (max, tag) => max > (tag.schritte ?? 0) ? max : (tag.schritte ?? 0));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Schritte der letzten ${letzte.length} Tage',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final bereich in _bereiche)
                  ChoiceChip(
                    label: Text('$bereich Tage'),
                    selected: _bereich == bereich,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => setState(() => _bereich = bereich),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 180,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: (maximum * 1.15).clamp(1, double.infinity).toDouble(),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (gruppe, nr, stab, stabIndex) =>
                          BarTooltipItem(
                        '${stab.toY.round()} Schritte',
                        const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (wert, meta) {
                          final index = wert.toInt();
                          if (index < 0 || index >= letzte.length) {
                            return const SizedBox.shrink();
                          }
                          final datum = letzte[index].tagYmd;
                          return Text(
                              '${datum.substring(8)}.${datum.substring(5, 7)}');
                        },
                      ),
                    ),
                  ),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  barGroups: [
                    for (var i = 0; i < letzte.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: (letzte[i].schritte ?? 0).toDouble(),
                            color: Theme.of(context).colorScheme.primary,
                            width: 18,
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6)),
                          ),
                        ],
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
}
