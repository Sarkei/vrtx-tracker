import 'package:drift/drift.dart' show Value;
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

/// Gesundheitsseite mit ruhiger Tagesübersicht, einklappbaren Erfassungsformen
/// und klar getrennten Aktionen für Serverbestand und externen Garmin-Abruf.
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
  bool _serverLaedt = false;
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
        VrtxStatusArt.fehler,
        'Gewicht muss zwischen 30 und 300 kg liegen.',
      );
      return;
    }
    if (wasser != null && (wasser < 0 || wasser > 20000)) {
      _zeigeStatus(
        VrtxStatusArt.fehler,
        'Wasser muss zwischen 0 und 20000 ml liegen.',
      );
      return;
    }
    if (gewicht == null && wasser == null) {
      _zeigeStatus(
        VrtxStatusArt.fehler,
        'Bitte erfasse mindestens Gewicht oder Wasser.',
      );
      return;
    }
    setState(() {
      _speichert = true;
      _status = null;
    });
    final datum = ymd(clock.now());
    try {
      await ref
          .read(dbProvider)
          .koerperSpeichern(
            KoerperLogsCompanion(
              tagYmd: Value(datum),
              gewichtKg: gewicht == null
                  ? const Value.absent()
                  : Value(gewicht),
              wasserMl: wasser == null ? const Value.absent() : Value(wasser),
              updatedAt: Value(clock.now()),
            ),
          );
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
      _zeigeStatus(
        VrtxStatusArt.fehler,
        'Die Körperdaten konnten nicht gespeichert werden.',
      );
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

  /// Übernimmt ausschließlich vorhandene Serverdaten. Diese Aktion ruft
  /// bewusst weder garminSynchronisieren noch garminHistorieLaden auf.
  Future<void> _serverVerlauf() async {
    if (_serverLaedt) return;
    final e = ref.read(einstellungenProvider);
    final api = ref.read(apiClientProvider);
    if (!e.authModus.istKonto || !api.bereit) {
      _zeigeStatus(
        VrtxStatusArt.info,
        'Für den Serververlauf wird ein verbundenes VRTX-Konto benötigt.',
      );
      return;
    }
    setState(() {
      _serverLaedt = true;
      _status = null;
      _historieMeldung = null;
    });
    try {
      final ergebnis = await garminReiheUebernehmen(ref);
      if (!mounted) return;
      if (ergebnis.tage == 0) {
        _zeigeStatus(
          VrtxStatusArt.info,
          'Auf dem Server sind für die letzten zwölf Monate keine Garmin-Tage gespeichert. Es wurde kein externer Garmin-Abruf gestartet.',
        );
      } else {
        _zeigeStatus(
          VrtxStatusArt.erfolg,
          '${ergebnis.tage} ${ergebnis.tage == 1 ? 'Tag' : 'Tage'} lokal übernommen, davon ${ergebnis.schlafTage} mit Schlafdaten. Zeitraum: ${_datum(ergebnis.erstesDatum)} bis ${_datum(ergebnis.letztesDatum)}. Es wurde kein externer Garmin-Abruf gestartet.',
        );
      }
    } on ApiException catch (fehler) {
      _zeigeStatus(
        VrtxStatusArt.fehler,
        'Serververlauf nicht geladen: ${fehler.meldung} Es wurde kein externer Garmin-Abruf gestartet.',
      );
    } catch (_) {
      _zeigeStatus(
        VrtxStatusArt.fehler,
        'Der Serververlauf ist derzeit nicht erreichbar. Lokale Daten bleiben verfügbar. Es wurde kein externer Garmin-Abruf gestartet.',
      );
    } finally {
      if (mounted) setState(() => _serverLaedt = false);
    }
  }

  Future<void> _garminSync() async {
    if (_synchronisiert) return;
    setState(() {
      _synchronisiert = true;
      _status = null;
    });
    try {
      final ergebnis = await garminSynchronisieren(ref);
      if (ergebnis == null) {
        _zeigeStatus(
          VrtxStatusArt.info,
          'Garmin ist nicht verbunden oder der Server ist nicht konfiguriert.',
        );
      } else {
        _zeigeStatus(
          ergebnis.ok ? VrtxStatusArt.erfolg : VrtxStatusArt.info,
          ergebnis.kurzmeldung,
        );
      }
    } catch (fehler) {
      _zeigeStatus(
        VrtxStatusArt.fehler,
        fehler is ApiException ? fehler.meldung : 'Garmin ist derzeit nicht erreichbar. Lokale Daten bleiben verfügbar.',
      );
    } finally {
      if (mounted) setState(() => _synchronisiert = false);
    }
  }

  Future<void> _garminHistorie() async {
    if (_historieArbeit) return;
    setState(() {
      _historieArbeit = true;
      _historieMeldung = null;
      _status = null;
    });
    final fehler = await garminHistorieLaden(
      ref,
      fortschritt: (meldung) {
        if (mounted) setState(() => _historieMeldung = meldung);
      },
    );
    if (!mounted) return;
    setState(() => _historieArbeit = false);
    _zeigeStatus(
      fehler == null ? VrtxStatusArt.erfolg : VrtxStatusArt.fehler,
      fehler ?? 'Externe Garmin-Historie geladen und lokal übernommen.',
    );
  }

  Future<void> _aktualisieren() async {
    final e = ref.read(einstellungenProvider);
    final api = ref.read(apiClientProvider);
    if (!e.authModus.istKonto || !api.bereit) return;
    try {
      final reihe = await garminReiheUebernehmen(ref);
      if (e.garminVerbunden) {
        final ergebnis = await garminSynchronisieren(ref, reiheLaden: false);
        if (ergebnis != null) {
          _zeigeStatus(
            ergebnis.ok ? VrtxStatusArt.erfolg : VrtxStatusArt.info,
            ergebnis.kurzmeldung,
          );
          return;
        }
      }
      _zeigeStatus(
        VrtxStatusArt.erfolg,
        '${reihe.tage} Server-Tage lokal übernommen. Lokaler Datenbestand aktualisiert.',
      );
    } on ApiException catch (fehler) {
      _zeigeStatus(VrtxStatusArt.fehler, fehler.meldung);
    } catch (_) {
      _zeigeStatus(
        VrtxStatusArt.fehler,
        'Die Aktualisierung war nicht möglich. Lokale Daten bleiben verfügbar.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(einstellungenProvider);
    final api = ref.watch(apiClientProvider);
    final garminFehler = ref.watch(garminFehlerProvider);
    final koerperAsync = ref.watch(koerperProvider);
    final koerper = koerperAsync.valueOrNull;
    final gesundheit = ref.watch(gesundheitHeuteProvider);
    final reihe = ref.watch(gesundheitReiheProvider);
    final cardio = ref.watch(cardioVerlaufProvider);
    final plaene = ref.watch(plaeneProvider);
    final tag = gesundheit.valueOrNull;
    final tage = reihe.valueOrNull ?? const <HealthDay>[];
    final gespeicherteGarminDaten = tag != null || tage.isNotEmpty;
    final serverVerfuegbar = e.authModus.istKonto && api.bereit;
    final garminBereich =
        e.garminVerbunden || gespeicherteGarminDaten || serverVerfuegbar;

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
          onRefresh: _aktualisieren,
          child: VrtxPage(
            children: [
              const VrtxSeitenKopf(
                titel: 'Gesundheit',
                beschreibung: 'Tageswerte, eigene Messungen und Garmin-Daten an einem Ort. Tageswerte und Kennzahlen öffnen Details.',
              ),
              if (_status != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: VrtxStatusBand(art: _statusArt!, text: _status!),
                )
              else if (e.garminVerbunden && garminFehler != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: VrtxStatusBand(
                    art: VrtxStatusArt.info,
                    text: garminFehler,
                  ),
                ),
              const VrtxAbschnitt(
                'Heute',
                beschreibung:
                    'Gespeicherte Werte für den aktuellen Kalendertag.',
              ),
              if (tag == null)
                VrtxLeerZustand(
                  icon: Icons.monitor_heart_outlined,
                  titel: 'Noch keine Tageswerte für heute',
                  text: serverVerfuegbar
                      ? 'Lade den vorhandenen Serververlauf im Abschnitt Garmin. Dabei wird nicht erneut bei Garmin abgefragt. Ältere Werte erscheinen nach der Übernahme in der Auswertung.'
                      : tage.isNotEmpty
                      ? 'Für heute ist nichts gespeichert. Ältere Werte findest du in der Auswertung.'
                      : 'Sobald Tageswerte vorhanden sind, erscheinen sie hier. Eigene Körperdaten kannst du unabhängig davon erfassen.',
                  aktionsText: serverVerfuegbar
                      ? 'Serververlauf laden'
                      : tage.isNotEmpty
                      ? 'Auswertung öffnen'
                      : null,
                  onPressed: serverVerfuegbar
                      ? _serverVerlauf
                      : tage.isNotEmpty
                      ? () => ref.read(appTabProvider.notifier).state = 3
                      : null,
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
                    childAspectRatio: constraints.maxWidth < 520 ? 1.25 : 1.45,
                    children: [
                      _WertKarte(
                        icon: Icons.favorite_outline,
                        titel: 'Ruhepuls',
                        wert: tag.hfRuhe == null ? '-' : '${tag.hfRuhe} bpm',
                        beschreibung: 'Herzfrequenz in Ruhe.',
                        tag: tag,
                        zusatz: [
                          if (tag.hfMin != null)
                            VrtxDetailEintrag(
                              'Niedrigste Herzfrequenz',
                              '${tag.hfMin} bpm',
                            ),
                          if (tag.hfMax != null)
                            VrtxDetailEintrag(
                              'Höchste Herzfrequenz',
                              '${tag.hfMax} bpm',
                            ),
                        ],
                      ),
                      _WertKarte(
                        icon: Icons.graphic_eq_outlined,
                        titel: 'HRV',
                        wert: tag.hrv == null
                            ? '-'
                            : '${tag.hrv!.toStringAsFixed(0)} ms',
                        beschreibung: 'Herzfrequenzvariabilität.',
                        tag: tag,
                        zusatz: [
                          if (tag.hrvStatus != null)
                            VrtxDetailEintrag('Status', tag.hrvStatus!),
                        ],
                      ),
                      _WertKarte(
                        icon: Icons.psychology_alt_outlined,
                        titel: 'Stress Ø',
                        wert: tag.stressAvg == null ? '-' : '${tag.stressAvg}',
                        beschreibung:
                            'Durchschnittlicher Stresswert laut Garmin.',
                        tag: tag,
                        zusatz: [
                          if (tag.stressMax != null)
                            VrtxDetailEintrag(
                              'Maximaler Stresswert',
                              '${tag.stressMax}',
                            ),
                        ],
                      ),
                      _WertKarte(
                        icon: Icons.battery_charging_full_outlined,
                        titel: 'Body Battery',
                        wert: tag.bbMax == null ? '-' : '${tag.bbMax} / 100',
                        beschreibung: 'Höchster Body-Battery-Wert des Tages auf einer Skala von 0 bis 100.',
                        tag: tag,
                        zusatz: [
                          if (tag.bbMin != null)
                            VrtxDetailEintrag(
                              'Niedrigster Wert',
                              '${tag.bbMin} / 100',
                            ),
                        ],
                      ),
                      _WertKarte(
                        icon: Icons.directions_walk_outlined,
                        titel: 'Schritte',
                        wert: tag.schritte == null
                            ? '-'
                            : ganzzahlText(tag.schritte!),
                        beschreibung: 'Tägliche Schrittzahl.',
                        tag: tag,
                        zusatz: [
                          if (tag.distanzM != null)
                            VrtxDetailEintrag(
                              'Distanz',
                              _distanz(tag.distanzM!.toDouble()),
                            ),
                          if (tag.kcalAktiv != null)
                            VrtxDetailEintrag(
                              'Aktivkalorien',
                              '${ganzzahlText(tag.kcalAktiv!)} kcal',
                            ),
                          if (tag.etagen != null)
                            VrtxDetailEintrag('Etagen', '${tag.etagen}'),
                        ],
                      ),
                      _WertKarte(
                        icon: Icons.stairs_outlined,
                        titel: 'Etagen',
                        wert: tag.etagen == null ? '-' : '${tag.etagen}',
                        beschreibung:
                            'Erfasste Etagen beziehungsweise Stockwerke.',
                        tag: tag,
                      ),
                      _WertKarte(
                        icon: Icons.air_outlined,
                        titel: 'SpO₂',
                        wert: tag.spo2 == null
                            ? '-'
                            : '${_dezimal(tag.spo2!, 1)} %',
                        beschreibung: 'Durchschnittliche Sauerstoffsättigung laut Garmin.',
                        tag: tag,
                        zusatz: [
                          if (tag.spo2Nacht != null)
                            VrtxDetailEintrag(
                              'Nächtlicher Wert',
                              '${_dezimal(tag.spo2Nacht!, 1)} %',
                            ),
                        ],
                      ),
                      _WertKarte(
                        icon: Icons.monitor_outlined,
                        titel: 'Atemfrequenz',
                        wert: tag.atem == null
                            ? '-'
                            : '${_dezimal(tag.atem!, 1)} /min',
                        beschreibung: 'Atemzüge pro Minute laut Garmin.',
                        tag: tag,
                        zusatz: [
                          if (tag.atemNacht != null)
                            VrtxDetailEintrag(
                              'Nächtlicher Wert',
                              '${_dezimal(tag.atemNacht!, 1)} /min',
                            ),
                        ],
                      ),
                      _WertKarte(
                        icon: Icons.trending_up_outlined,
                        titel: 'VO₂max',
                        wert: tag.vo2max == null
                            ? '-'
                            : '${_dezimal(tag.vo2max!, 1)} ml/kg/min',
                        beschreibung: 'Von Garmin geschätzte maximale Sauerstoffaufnahme in ml/kg/min.',
                        tag: tag,
                        zusatz: [
                          if (tag.fitnessAlter != null)
                            VrtxDetailEintrag(
                              'Fitnessalter',
                              '${tag.fitnessAlter} Jahre',
                            ),
                          if (tag.fitnessTrend != null)
                            VrtxDetailEintrag(
                              'Fitness-Trend',
                              _dezimal(tag.fitnessTrend!, 1),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.list_alt_outlined),
                        title: const Text('Alle Gesundheitswerte'),
                        subtitle: const Text(
                          'Vollständige Tagesdetails und Schlafphasen',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _alleWerteAnzeigen(context, tag),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.insights_outlined),
                        title: const Text('Verläufe in der Auswertung'),
                        subtitle: const Text(
                          'Diagramme mit Achsen, Einheiten und Einzelwerten',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () =>
                            ref.read(appTabProvider.notifier).state = 3,
                      ),
                    ],
                  ),
                ),
              ],
              const VrtxAbschnitt(
                'Erfassen und Verwalten',
                beschreibung: 'Eigene Messungen und verknüpfte Aktivitäten.',
              ),
              Card(
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  key: const Key('koerper_daten_expansion'),
                  leading: const Icon(Icons.monitor_weight_outlined),
                  title: const Text('Körperdaten erfassen'),
                  subtitle: Text(_koerperZusammenfassung(koerper)),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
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
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'[0-9.,]'),
                                    ),
                                  ],
                                  onChanged: (_) => _bearbeitet = true,
                                  decoration: const InputDecoration(
                                    labelText: 'Gewicht',
                                    suffixText: 'kg',
                                    prefixIcon: Icon(
                                      Icons.monitor_weight_outlined,
                                    ),
                                  ),
                                ),
                                TextField(
                                  controller: _wasser,
                                  enabled: !_speichert,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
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
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.save_outlined),
                              label: const Text('Körperdaten speichern'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const UmfaengeKarte(),
              const SizedBox(height: 12),
              const WritebackPanel(),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.fitness_center_outlined),
                      title: Text(
                        heuteTraining.isEmpty
                            ? 'Kein Training geplant'
                            : heuteTraining.first.$1.name,
                      ),
                      subtitle: Text(
                        heuteTraining.isEmpty
                            ? 'Training planen oder spontan starten'
                            : heuteTraining.first.$2.label ??
                                  'Heutige Trainingseinheit',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => ref.read(appTabProvider.notifier).state = 1,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.directions_run_outlined),
                      title: Text(
                        cardio.valueOrNull?.isNotEmpty == true
                            ? '${cardio.valueOrNull!.length} ${cardio.valueOrNull!.length == 1 ? 'Cardio-Aktivität' : 'Cardio-Aktivitäten'} gespeichert'
                            : 'Noch keine Cardio-Aktivität',
                      ),
                      subtitle: const Text(
                        'Eigene GPS- und Cardio-Daten verwalten',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => ref.read(appTabProvider.notifier).state = 1,
                    ),
                  ],
                ),
              ),
              if (garminBereich) ...[
                const VrtxAbschnitt(
                  'Garmin',
                  beschreibung: 'Serverbestand und externer Garmin-Abruf sind getrennte Aktionen.',
                ),
                if (e.garminVerbunden) ...[
                  const GarminStatusPanel(),
                  const SizedBox(height: 12),
                ],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            if (serverVerfuegbar)
                              FilledButton.tonalIcon(
                                onPressed: _serverLaedt ? null : _serverVerlauf,
                                icon: _serverLaedt
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.cloud_download_outlined),
                                label: const Text('Serververlauf laden'),
                              ),
                            if (e.garminVerbunden)
                              OutlinedButton.icon(
                                onPressed: _synchronisiert ? null : _garminSync,
                                icon: _synchronisiert
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.sync),
                                label: const Text('Bei Garmin aktualisieren'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          serverVerfuegbar
                              ? 'Serververlauf laden übernimmt nur vorhandene Daten vom VRTX-Server. Bei Garmin aktualisieren startet dagegen einen externen Abruf.'
                              : 'Für den Serververlauf wird ein VRTX-Konto benötigt. Lokal gespeicherte Werte bleiben sichtbar.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                        if (!e.garminVerbunden && serverVerfuegbar) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Garmin ist in der App nicht verbunden. Vorhandene Serverdaten können trotzdem übernommen werden.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        if (e.garminVerbunden)
                          ExpansionTile(
                            key: const Key('garmin_extern_expansion'),
                            tilePadding: EdgeInsets.zero,
                            childrenPadding: EdgeInsets.zero,
                            title: const Text(
                              'Externen Garmin-Verlauf abrufen',
                            ),
                            subtitle: const Text(
                              'Optional bis zu ein Jahr direkt bei Garmin abfragen.',
                            ),
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: OutlinedButton.icon(
                                  onPressed: _historieArbeit
                                      ? null
                                      : _garminHistorie,
                                  icon: _historieArbeit
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.history),
                                  label: const Text(
                                    '1 Jahr bei Garmin abrufen',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        if (_historieMeldung != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _historieMeldung!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (serverVerfuegbar &&
                    (e.garminVerbunden || gespeicherteGarminDaten)) ...[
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

  static String _koerperZusammenfassung(KoerperLog? koerper) {
    if (koerper == null) return 'Gewicht und Wasser für heute';
    final teile = <String>[
      if (koerper.gewichtKg != null)
        'Gewicht ${_dezimal(koerper.gewichtKg!, 1)} kg',
      if (koerper.wasserMl != null)
        'Wasser ${ganzzahlText(koerper.wasserMl!)} ml',
    ];
    return teile.isEmpty ? 'Gewicht und Wasser für heute' : teile.join(', ');
  }

  static Future<void> _alleWerteAnzeigen(BuildContext context, HealthDay tag) {
    return vrtxDetailsAnzeigen(
      context,
      titel: 'Alle Gesundheitswerte',
      untertitel:
          '${_datum(tag.tagYmd)}, aktualisiert ${_zeit(tag.aktualisiert)}',
      eintraege: _alleEintraege(tag),
    );
  }

  static List<VrtxDetailEintrag> _alleEintraege(HealthDay tag) => [
    if (tag.schritte != null)
      VrtxDetailEintrag('Schritte', ganzzahlText(tag.schritte!)),
    if (tag.distanzM != null)
      VrtxDetailEintrag('Distanz', _distanz(tag.distanzM!.toDouble())),
    if (tag.etagen != null) VrtxDetailEintrag('Etagen', '${tag.etagen}'),
    if (tag.kcalAktiv != null)
      VrtxDetailEintrag(
        'Aktivkalorien',
        '${ganzzahlText(tag.kcalAktiv!)} kcal',
      ),
    if (tag.kcalGesamt != null)
      VrtxDetailEintrag(
        'Gesamtverbrauch',
        '${ganzzahlText(tag.kcalGesamt!)} kcal',
      ),
    if (tag.kcalRuhe != null)
      VrtxDetailEintrag('Ruheverbrauch', '${ganzzahlText(tag.kcalRuhe!)} kcal'),
    if (tag.hfRuhe != null) VrtxDetailEintrag('Ruhepuls', '${tag.hfRuhe} bpm'),
    if (tag.hfMin != null)
      VrtxDetailEintrag('Niedrigste Herzfrequenz', '${tag.hfMin} bpm'),
    if (tag.hfMax != null)
      VrtxDetailEintrag('Höchste Herzfrequenz', '${tag.hfMax} bpm'),
    if (tag.hrv != null)
      VrtxDetailEintrag('HRV', '${_dezimal(tag.hrv!, 0)} ms'),
    if (tag.hrvStatus != null) VrtxDetailEintrag('HRV-Status', tag.hrvStatus!),
    if (tag.stressAvg != null)
      VrtxDetailEintrag('Stress durchschnittlich', '${tag.stressAvg}'),
    if (tag.stressMax != null)
      VrtxDetailEintrag('Stress maximal', '${tag.stressMax}'),
    if (tag.bbMax != null)
      VrtxDetailEintrag('Body Battery maximal', '${tag.bbMax} / 100'),
    if (tag.bbMin != null)
      VrtxDetailEintrag('Body Battery minimal', '${tag.bbMin} / 100'),
    if (tag.spo2 != null)
      VrtxDetailEintrag('SpO₂ Tag', '${_dezimal(tag.spo2!, 1)} %'),
    if (tag.spo2Nacht != null)
      VrtxDetailEintrag('SpO₂ Nacht', '${_dezimal(tag.spo2Nacht!, 1)} %'),
    if (tag.atem != null)
      VrtxDetailEintrag('Atemfrequenz Tag', '${_dezimal(tag.atem!, 1)} /min'),
    if (tag.atemNacht != null)
      VrtxDetailEintrag(
        'Atemfrequenz Nacht',
        '${_dezimal(tag.atemNacht!, 1)} /min',
      ),
    if (tag.vo2max != null)
      VrtxDetailEintrag('VO₂max', '${_dezimal(tag.vo2max!, 1)} ml/kg/min'),
    if (tag.fitnessAlter != null)
      VrtxDetailEintrag('Fitnessalter', '${tag.fitnessAlter} Jahre'),
    if (tag.fitnessTrend != null)
      VrtxDetailEintrag('Fitness-Trend', _dezimal(tag.fitnessTrend!, 1)),
    if (tag.readiness != null)
      VrtxDetailEintrag('Readiness', '${tag.readiness}'),
    if (tag.readinessLevel != null)
      VrtxDetailEintrag('Readiness-Level', tag.readinessLevel!),
    if (tag.trainingsStatus != null)
      VrtxDetailEintrag('Trainingsstatus', tag.trainingsStatus!),
    if (tag.schlafDauerS != null)
      VrtxDetailEintrag('Schlafdauer', _dauer(tag.schlafDauerS!)),
    if (tag.schlafScore != null)
      VrtxDetailEintrag('Schlafscore', '${tag.schlafScore}'),
    if (tag.schlafQualitaet != null)
      VrtxDetailEintrag('Schlafqualität', tag.schlafQualitaet!),
    if (tag.tiefS != null)
      VrtxDetailEintrag('Tiefschlaf', _minuten(tag.tiefS!)),
    if (tag.leichtS != null)
      VrtxDetailEintrag('Leichtschlaf', _minuten(tag.leichtS!)),
    if (tag.remS != null) VrtxDetailEintrag('REM-Schlaf', _minuten(tag.remS!)),
    if (tag.wachS != null) VrtxDetailEintrag('Wachzeit', _minuten(tag.wachS!)),
    if (tag.schlafStress != null)
      VrtxDetailEintrag('Stress im Schlaf', _dezimal(tag.schlafStress!, 1)),
    if (tag.schlafHf != null)
      VrtxDetailEintrag(
        'Herzfrequenz im Schlaf',
        '${_dezimal(tag.schlafHf!, 1)} bpm',
      ),
  ];
}

class _SchlafKarte extends StatelessWidget {
  final HealthDay tag;

  const _SchlafKarte({required this.tag});

  @override
  Widget build(BuildContext context) {
    final phasen = [
      ('Tiefschlaf', tag.tiefS ?? 0, const Color(0xFF275D9A)),
      ('REM', tag.remS ?? 0, const Color(0xFF6C4AB6)),
      ('Leichtschlaf', tag.leichtS ?? 0, const Color(0xFF57B887)),
      ('Wach', tag.wachS ?? 0, Colors.orange),
    ];
    final phasenSumme = phasen.fold<int>(0, (summe, phase) => summe + phase.$2);
    final dauerS = tag.schlafDauerS ?? phasenSumme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _details(context),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.bedtime_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Schlaf',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  Text(
                    tag.schlafScore == null
                        ? 'Kein Score'
                        : 'Score ${tag.schlafScore}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                dauerS > 0
                    ? '${_dezimal(dauerS / 3600, 1)} Stunden, Details antippen'
                    : 'Keine Schlafdaten für heute, Details antippen',
              ),
              if (phasenSumme > 0) ...[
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
                              flex: sekunden,
                              child: Container(color: farbe),
                            ),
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
                      if (sekunden > 0)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(width: 8, height: 8, color: farbe),
                            const SizedBox(width: 6),
                            Text('$name ${_minuten(sekunden)}'),
                          ],
                        ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _details(BuildContext context) {
    return vrtxDetailsAnzeigen(
      context,
      titel: 'Schlafdetails',
      untertitel:
          '${_datum(tag.tagYmd)}, alle Zeiten aus den gespeicherten Garmin-Daten.',
      eintraege: [
        if (tag.schlafDauerS != null)
          VrtxDetailEintrag('Gesamtdauer', _dauer(tag.schlafDauerS!)),
        if (tag.schlafScore != null)
          VrtxDetailEintrag('Schlafscore', '${tag.schlafScore}'),
        if (tag.schlafQualitaet != null)
          VrtxDetailEintrag('Qualität', tag.schlafQualitaet!),
        if (tag.tiefS != null)
          VrtxDetailEintrag('Tiefschlaf', _minuten(tag.tiefS!)),
        if (tag.leichtS != null)
          VrtxDetailEintrag('Leichtschlaf', _minuten(tag.leichtS!)),
        if (tag.remS != null)
          VrtxDetailEintrag('REM-Schlaf', _minuten(tag.remS!)),
        if (tag.wachS != null)
          VrtxDetailEintrag('Wachzeit', _minuten(tag.wachS!)),
        if (tag.schlafStress != null)
          VrtxDetailEintrag('Stress im Schlaf', _dezimal(tag.schlafStress!, 1)),
        if (tag.schlafHf != null)
          VrtxDetailEintrag(
            'Herzfrequenz im Schlaf',
            '${_dezimal(tag.schlafHf!, 1)} bpm',
          ),
        if (tag.spo2Nacht != null)
          VrtxDetailEintrag('SpO₂ Nacht', '${_dezimal(tag.spo2Nacht!, 1)} %'),
        if (tag.atemNacht != null)
          VrtxDetailEintrag(
            'Atemfrequenz Nacht',
            '${_dezimal(tag.atemNacht!, 1)} /min',
          ),
      ],
    );
  }
}

class _WertKarte extends StatelessWidget {
  final IconData icon;
  final String titel;
  final String wert;
  final String beschreibung;
  final HealthDay tag;
  final List<VrtxDetailEintrag> zusatz;

  const _WertKarte({
    required this.icon,
    required this.titel,
    required this.wert,
    required this.beschreibung,
    required this.tag,
    this.zusatz = const [],
  });

  @override
  Widget build(BuildContext context) {
    return VrtxKennzahl(
      icon: icon,
      label: titel,
      wert: wert,
      onTap: () => vrtxDetailsAnzeigen(
        context,
        titel: titel,
        untertitel: '${_datum(tag.tagYmd)}, $beschreibung',
        eintraege: [
          VrtxDetailEintrag(
            'Messwert',
            wert == '-' ? 'Für heute nicht gespeichert' : wert,
          ),
          ...zusatz,
          VrtxDetailEintrag('Zuletzt aktualisiert', _zeit(tag.aktualisiert)),
        ],
      ),
    );
  }
}

String _datum(String? wert) {
  final datum = datumKurz(wert);
  if (datum == null) return 'Datum unbekannt';
  final teile = datum.split('-');
  return '${teile[2]}.${teile[1]}.${teile[0]}';
}

String _zeit(DateTime wert) {
  final lokal = wert.toLocal();
  return '${_datum(ymd(lokal))}, ${lokal.hour.toString().padLeft(2, '0')}:${lokal.minute.toString().padLeft(2, '0')}';
}

String _dezimal(double wert, int stellen) => dezimalText(wert, stellen);

String _distanz(double meter) => meter >= 1000
    ? '${dezimalText(meter / 1000, meter >= 10000 ? 1 : 2)} km'
    : '${ganzzahlText(meter)} m';

String _minuten(int sekunden) => '${(sekunden / 60).round()} min';

String _dauer(int sekunden) {
  final stunden = sekunden ~/ 3600;
  final minuten = (sekunden % 3600) ~/ 60;
  return '${_dezimal(stunden + minuten / 60, 1)} h ($stunden h ${minuten.toString().padLeft(2, '0')} min)';
}
