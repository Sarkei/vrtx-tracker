import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';

import '../../core/gesundheit_merge.dart';
import '../../core/util.dart';
import '../../data/api.dart';
import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../../state/dienste.dart';
import '../../state/kalorien.dart';
import '../../state/lade_robustheit.dart';
import '../../state/settings.dart';
import '../common.dart';
import '../common/stille_aktualisierung.dart';
import '../einstellungen/einstellungen_action.dart';
import 'garmin_detail.dart';
import 'garmin_panel.dart';
import 'readiness_screen.dart';
import 'gewichtsverlauf_karte.dart';
import 'schlaf_uebersicht.dart';
import 'umfaenge_karte.dart';
import 'writeback_panel.dart';

String? _quellenLabel(BuildContext context, HealthDay tag, String feld) {
  final l10n = AppLocalizations.of(context);
  return switch (quelleFuerFeld(tag.syncStatusJson, feld)) {
    quelleHealthConnect => l10n.quelleHealthConnect,
    quelleGarmin => l10n.quelleGarmin,
    _ => null,
  };
}

/// Vital-Seite mit Garmin-Tageswerten, Historien und eigenen Messungen.
/// Serverbestand und externer Garmin-Abruf bleiben klar getrennt.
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
    // Heute-Serverstand bei jedem Öffnen neu laden, damit ein
    // transienter Fehler von selbst heilt statt als Banner zu kleben.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(gesundheitHeuteProvider);
    });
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
    final l10n = AppLocalizations.of(context);
    final gewicht = _double(_gewicht.text);
    final wasser = _int(_wasser.text);
    if (gewicht != null && (gewicht < 30 || gewicht > 300)) {
      _zeigeStatus(VrtxStatusArt.fehler, l10n.gesundheitGewichtBereichFehler);
      return;
    }
    if (wasser != null && (wasser < 0 || wasser > 20000)) {
      _zeigeStatus(VrtxStatusArt.fehler, l10n.gesundheitWasserBereichFehler);
      return;
    }
    if (gewicht == null && wasser == null) {
      _zeigeStatus(
        VrtxStatusArt.fehler,
        l10n.gesundheitMindestensEinWertFehler,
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
            ? l10n.gesundheitKoerperKontoGespeichert
            : e.authModus.istKonto
            ? l10n.gesundheitKoerperSyncFehler
            : l10n.gesundheitKoerperLokalGespeichert,
      );
    } catch (_) {
      _zeigeStatus(VrtxStatusArt.fehler, l10n.gesundheitKoerperSpeichernFehler);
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
    final l10n = AppLocalizations.of(context);
    final e = ref.read(einstellungenProvider);
    final api = ref.read(apiClientProvider);
    if (!e.authModus.istKonto || !api.bereit) {
      _zeigeStatus(VrtxStatusArt.info, l10n.gesundheitSerververlaufKontoNoetig);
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
        _zeigeStatus(VrtxStatusArt.info, l10n.gesundheitSerververlaufLeer);
      } else {
        _zeigeStatus(
          VrtxStatusArt.erfolg,
          l10n.gesundheitSerververlaufUebernommen(
            ergebnis.tage,
            ergebnis.tage == 1
                ? l10n.gesundheitTagSingular
                : l10n.gesundheitTagePlural,
            ergebnis.schlafTage,
            _datum(context, ergebnis.erstesDatum),
            _datum(context, ergebnis.letztesDatum),
          ),
        );
      }
    } on ApiException catch (fehler) {
      _zeigeStatus(
        VrtxStatusArt.fehler,
        l10n.gesundheitSerververlaufFehler(fehler.meldung),
      );
    } catch (_) {
      _zeigeStatus(
        VrtxStatusArt.fehler,
        l10n.gesundheitSerververlaufNichtErreichbar,
      );
    } finally {
      if (mounted) setState(() => _serverLaedt = false);
    }
  }

  Future<void> _garminSync() async {
    if (_synchronisiert) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _synchronisiert = true;
      _status = null;
    });
    try {
      final ergebnis = await garminSynchronisieren(ref);
      if (ergebnis == null) {
        _zeigeStatus(VrtxStatusArt.info, l10n.gesundheitGarminNichtVerbunden);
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
            : l10n.gesundheitGarminNichtErreichbar,
      );
    } finally {
      if (mounted) setState(() => _synchronisiert = false);
    }
  }

  Future<void> _garminHistorie() async {
    if (_historieArbeit) return;
    final l10n = AppLocalizations.of(context);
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
      fehler ?? l10n.gesundheitHistorieGeladen,
    );
  }

  Future<void> _aktualisieren() async {
    final l10n = AppLocalizations.of(context);
    final e = ref.read(einstellungenProvider);
    final api = ref.read(apiClientProvider);
    if (!e.authModus.istKonto || !api.bereit) return;
    try {
      final reihe = await mitWiederholung(
        () => garminReiheUebernehmen(ref),
        maxVersuche: 3,
      );
      if (e.garminVerbunden) {
        final ergebnis = await mitWiederholung(
          () => garminSynchronisieren(ref, reiheLaden: false),
          maxVersuche: 3,
        );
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
        l10n.gesundheitServerTageUebernommen(reihe.tage),
      );
    } catch (_) {
      _zeigeStatus(
        VrtxStatusArt.info,
        'Aktualisierung fehlgeschlagen – gespeicherte Werte werden angezeigt.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(einstellungenProvider);
    final api = ref.watch(apiClientProvider);
    final garminFehler = ref.watch(garminFehlerProvider);
    final heuteFehler = ref.watch(heuteServerFehlerProvider);
    final koerperAsync = ref.watch(koerperProvider);
    final koerper = koerperAsync.valueOrNull;
    final gesundheit = ref.watch(gesundheitHeuteProvider);
    final reihe = ref.watch(gesundheitReiheProvider);
    final tag = gesundheit.valueOrNull;
    final block = ref.watch(kalorienHeuteProvider);
    final tage = reihe.valueOrNull ?? const <HealthDay>[];
    final gespeicherteGarminDaten = tag != null || tage.isNotEmpty;
    final serverVerfuegbar = e.authModus.istKonto && api.bereit;
    final l10n = AppLocalizations.of(context);
    final kalorienQuelle = switch (block.quelle) {
      quelleHealthConnect => l10n.quelleHealthConnect,
      quelleGarmin => l10n.quelleGarmin,
      _ => null,
    };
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

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _aktualisieren,
          child: VrtxPage(
            children: [
              const StilleAktualisierungTrigger(),
              VrtxSeitenKopf(
                titel: AppLocalizations.of(context).navVital,
                beschreibung: l10n.gesundheitSeitenBeschreibung,
                aktion: const EinstellungenAction(),
              ),
              if (_status != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: VrtxStatusBand(art: _statusArt!, text: _status!),
                )
              else if (e.garminVerbunden &&
                  (heuteFehler ?? garminFehler) != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: VrtxStatusBand(
                    art: VrtxStatusArt.info,
                    text: (heuteFehler ?? garminFehler)!,
                  ),
                ),
              VrtxAbschnitt(
                l10n.gesundheitAbschnittHeute,
                beschreibung: l10n.gesundheitHeuteBeschreibung,
              ),
              if (tag == null)
                VrtxLeerZustand(
                  icon: Icons.monitor_heart_outlined,
                  titel: l10n.gesundheitHeuteLeerTitel,
                  text: serverVerfuegbar
                      ? l10n.gesundheitHeuteLeerServer
                      : tage.isNotEmpty
                      ? l10n.gesundheitHeuteLeerMitHistorie
                      : l10n.gesundheitHeuteLeerStandard,
                  aktionsText: serverVerfuegbar
                      ? l10n.gesundheitSerververlaufLaden
                      : null,
                  onPressed: serverVerfuegbar ? _serverVerlauf : null,
                )
              else ...[
                _SchlafKarte(
                  tag: tag,
                  quelleLabel: _quellenLabel(context, tag, 'schlafDauerS'),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) => GridView.count(
                    crossAxisCount: constraints.maxWidth < 520 ? 2 : 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: constraints.maxWidth < 520 ? 112 : 116,
                    children: [
                      _WertKarte(
                        icon: Icons.local_fire_department_outlined,
                        titel: l10n.gesundheitGesamtverbrauch,
                        messart: GarminMessart.kalorienGesamt,
                        wert: block.gesamt == null
                            ? '-'
                            : l10n.gesundheitKcalWert(
                                ganzzahlText(block.gesamt!),
                              ),
                        beschreibung:
                            l10n.gesundheitGesamtverbrauchBeschreibung,
                        tag: tag,
                        quelleLabel: kalorienQuelle,
                      ),
                      _WertKarte(
                        icon: Icons.local_fire_department_outlined,
                        titel: l10n.gesundheitAktivkalorien,
                        messart: GarminMessart.kalorienAktiv,
                        wert: block.aktiv == null
                            ? '-'
                            : l10n.gesundheitKcalWert(
                                ganzzahlText(block.aktiv!),
                              ),
                        beschreibung: l10n.gesundheitAktivkalorienBeschreibung,
                        tag: tag,
                        quelleLabel: kalorienQuelle,
                      ),
                      _WertKarte(
                        icon: Icons.bedtime_outlined,
                        titel: l10n.gesundheitSchlafscore,
                        messart: GarminMessart.schlafScore,
                        wert: tag.schlafScore == null
                            ? '-'
                            : '${tag.schlafScore}',
                        beschreibung: l10n.gesundheitSchlafscoreBeschreibung,
                        tag: tag,
                      ),
                      _WertKarte(
                        icon: Icons.bolt_outlined,
                        titel: 'Readiness',
                        messart: GarminMessart.readiness,
                        wert: tag.readiness == null
                            ? '-'
                            : l10n.gesundheitVonHundertWert('${tag.readiness}'),
                        beschreibung: l10n.gesundheitReadinessBeschreibung,
                        tag: tag,
                      ),
                      _WertKarte(
                        icon: Icons.route_outlined,
                        titel: l10n.gesundheitDistanz,
                        messart: GarminMessart.distanz,
                        wert: tag.distanzM == null
                            ? '-'
                            : _distanz(tag.distanzM!.toDouble()),
                        beschreibung: l10n.gesundheitDistanzBeschreibung,
                        tag: tag,
                        quelleLabel: _quellenLabel(context, tag, 'distanzM'),
                      ),
                      _WertKarte(
                        icon: Icons.favorite_outline,
                        titel: l10n.gesundheitRuhepuls,
                        messart: GarminMessart.ruhepuls,
                        wert: tag.hfRuhe == null
                            ? '-'
                            : l10n.gesundheitBpmWert('${tag.hfRuhe}'),
                        beschreibung: l10n.gesundheitRuhepulsBeschreibung,
                        tag: tag,
                        quelleLabel: _quellenLabel(context, tag, 'hfMax'),
                        zusatz: [
                          if (tag.hfMin != null)
                            VrtxDetailEintrag(
                              l10n.gesundheitNiedrigsteHerzfrequenz,
                              l10n.gesundheitBpmWert('${tag.hfMin}'),
                            ),
                          if (tag.hfMax != null)
                            VrtxDetailEintrag(
                              l10n.gesundheitHoechsteHerzfrequenz,
                              l10n.gesundheitBpmWert('${tag.hfMax}'),
                            ),
                        ],
                      ),
                      _WertKarte(
                        icon: Icons.graphic_eq_outlined,
                        titel: 'HRV',
                        messart: GarminMessart.hrv,
                        wert: tag.hrv == null
                            ? '-'
                            : l10n.gesundheitMsWert(
                                tag.hrv!.toStringAsFixed(0),
                              ),
                        beschreibung: l10n.gesundheitHrvBeschreibung,
                        tag: tag,
                        quelleLabel: _quellenLabel(context, tag, 'hrv'),
                        zusatz: [
                          if (tag.hrvStatus != null)
                            VrtxDetailEintrag(
                              l10n.gesundheitStatusLabel,
                              tag.hrvStatus!,
                            ),
                        ],
                      ),
                      _WertKarte(
                        icon: Icons.psychology_alt_outlined,
                        titel: l10n.gesundheitStressMittel,
                        messart: GarminMessart.stress,
                        wert: tag.stressAvg == null ? '-' : '${tag.stressAvg}',
                        beschreibung: l10n.gesundheitStressBeschreibung,
                        tag: tag,
                        zusatz: [
                          if (tag.stressMax != null)
                            VrtxDetailEintrag(
                              l10n.gesundheitMaximalerStresswert,
                              '${tag.stressMax}',
                            ),
                        ],
                      ),
                      _WertKarte(
                        icon: Icons.battery_charging_full_outlined,
                        titel: 'Body Battery',
                        messart: GarminMessart.bodyBattery,
                        wert: tag.bbMax == null
                            ? '-'
                            : l10n.gesundheitVonHundertWert('${tag.bbMax}'),
                        beschreibung: l10n.gesundheitBodyBatteryBeschreibung,
                        tag: tag,
                        zusatz: [
                          if (tag.bbMin != null)
                            VrtxDetailEintrag(
                              l10n.gesundheitNiedrigsterWert,
                              l10n.gesundheitVonHundertWert('${tag.bbMin}'),
                            ),
                        ],
                      ),
                      _WertKarte(
                        icon: Icons.directions_walk_outlined,
                        titel: l10n.gesundheitSchritte,
                        messart: GarminMessart.schritte,
                        wert: tag.schritte == null
                            ? '-'
                            : ganzzahlText(tag.schritte!),
                        beschreibung: l10n.gesundheitSchritteBeschreibung,
                        tag: tag,
                        quelleLabel: _quellenLabel(context, tag, 'schritte'),
                        zusatz: [
                          if (tag.distanzM != null)
                            VrtxDetailEintrag(
                              l10n.gesundheitDistanz,
                              [
                                _distanz(tag.distanzM!.toDouble()),
                                _quellenLabel(context, tag, 'distanzM'),
                              ].whereType<String>().join('\n'),
                            ),
                          if (tag.kcalAktiv != null)
                            VrtxDetailEintrag(
                              l10n.gesundheitAktivkalorien,
                              l10n.gesundheitKcalWert(
                                ganzzahlText(tag.kcalAktiv!),
                              ),
                            ),
                          if (tag.etagen != null)
                            VrtxDetailEintrag(
                              l10n.gesundheitEtagen,
                              '${tag.etagen}',
                            ),
                        ],
                      ),
                      _WertKarte(
                        icon: Icons.stairs_outlined,
                        titel: l10n.gesundheitEtagen,
                        messart: GarminMessart.etagen,
                        wert: tag.etagen == null ? '-' : '${tag.etagen}',
                        beschreibung: l10n.gesundheitEtagenBeschreibung,
                        tag: tag,
                      ),
                      _WertKarte(
                        icon: Icons.air_outlined,
                        titel: 'SpO₂',
                        messart: GarminMessart.spo2,
                        wert: tag.spo2 == null
                            ? '-'
                            : l10n.gesundheitProzentWert(
                                _dezimal(tag.spo2!, 1),
                              ),
                        beschreibung: l10n.gesundheitSpo2Beschreibung,
                        tag: tag,
                        quelleLabel: _quellenLabel(context, tag, 'spo2'),
                        zusatz: [
                          if (tag.spo2Nacht != null)
                            VrtxDetailEintrag(
                              l10n.gesundheitNaechtlicherWert,
                              l10n.gesundheitProzentWert(
                                _dezimal(tag.spo2Nacht!, 1),
                              ),
                            ),
                        ],
                      ),
                      _WertKarte(
                        icon: Icons.monitor_outlined,
                        titel: l10n.gesundheitAtemfrequenz,
                        messart: GarminMessart.atem,
                        wert: tag.atem == null
                            ? '-'
                            : l10n.gesundheitProMinuteWert(
                                _dezimal(tag.atem!, 1),
                              ),
                        beschreibung: l10n.gesundheitAtemBeschreibung,
                        tag: tag,
                        zusatz: [
                          if (tag.atemNacht != null)
                            VrtxDetailEintrag(
                              l10n.gesundheitNaechtlicherWert,
                              l10n.gesundheitProMinuteWert(
                                _dezimal(tag.atemNacht!, 1),
                              ),
                            ),
                        ],
                      ),
                      _WertKarte(
                        icon: Icons.trending_up_outlined,
                        titel: 'VO₂max',
                        messart: GarminMessart.vo2max,
                        wert: tag.vo2max == null
                            ? '-'
                            : l10n.gesundheitMlKgMinWert(
                                _dezimal(tag.vo2max!, 1),
                              ),
                        beschreibung: l10n.gesundheitVo2maxBeschreibung,
                        tag: tag,
                        zusatz: [
                          if (tag.fitnessAlter != null)
                            VrtxDetailEintrag(
                              l10n.gesundheitFitnessalter,
                              l10n.gesundheitJahreWert('${tag.fitnessAlter}'),
                            ),
                          if (tag.fitnessTrend != null)
                            VrtxDetailEintrag(
                              l10n.gesundheitFitnessTrend,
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
                        title: Text(l10n.gesundheitAlleWerte),
                        subtitle: Text(l10n.gesundheitAlleWerteUntertitel),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _alleWerteAnzeigen(context, tag),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              const ReadinessZusammenfassung(),
              const SizedBox(height: 24),
              VrtxAbschnitt(
                l10n.gesundheitEigeneMessungen,
                beschreibung: l10n.gesundheitEigeneMessungenBeschreibung,
              ),
              Card(
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  key: const Key('koerper_daten_expansion'),
                  leading: const Icon(Icons.monitor_weight_outlined),
                  title: Text(l10n.gesundheitKoerperdatenErfassen),
                  subtitle: Text(_koerperZusammenfassung(context, koerper)),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.gesundheitLeereFelderHinweis,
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
                                  decoration: InputDecoration(
                                    labelText: l10n.gesundheitGewichtLabel,
                                    suffixText: 'kg',
                                    prefixIcon: const Icon(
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
                                  decoration: InputDecoration(
                                    labelText: l10n.gesundheitWasserLabel,
                                    suffixText: 'ml',
                                    prefixIcon: const Icon(
                                      Icons.water_drop_outlined,
                                    ),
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
                              label: Text(l10n.gesundheitKoerperdatenSpeichern),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const GewichtsverlaufKarte(),
              const SizedBox(height: 12),
              const UmfaengeKarte(),
              const SizedBox(height: 12),
              const WritebackPanel(),
              if (garminBereich) ...[
                VrtxAbschnitt(
                  l10n.gesundheitAbschnittGarmin,
                  beschreibung: l10n.gesundheitGarminBeschreibung,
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
                                label: Text(l10n.gesundheitSerververlaufLaden),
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
                                label: Text(
                                  l10n.gesundheitBeiGarminAktualisieren,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          serverVerfuegbar
                              ? l10n.gesundheitSerververlaufErklaerung
                              : l10n.gesundheitSerververlaufKontoHinweis,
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
                            l10n.gesundheitGarminNichtVerbundenHinweis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        if (e.garminVerbunden)
                          ExpansionTile(
                            key: const Key('garmin_extern_expansion'),
                            tilePadding: EdgeInsets.zero,
                            childrenPadding: EdgeInsets.zero,
                            title: Text(l10n.gesundheitExternenVerlaufAbrufen),
                            subtitle: Text(
                              l10n.gesundheitExternenVerlaufUntertitel,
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
                                  label: Text(l10n.gesundheitEinJahrAbrufen),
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

  static String _koerperZusammenfassung(
    BuildContext context,
    KoerperLog? koerper,
  ) {
    final l10n = AppLocalizations.of(context);
    if (koerper == null) return l10n.gesundheitGewichtWasserHeute;
    final teile = <String>[
      if (koerper.gewichtKg != null)
        l10n.gesundheitGewichtWertKg(_dezimal(koerper.gewichtKg!, 1)),
      if (koerper.wasserMl != null)
        l10n.gesundheitWasserWertMl(ganzzahlText(koerper.wasserMl!)),
    ];
    return teile.isEmpty ? l10n.gesundheitGewichtWasserHeute : teile.join(', ');
  }

  static Future<void> _alleWerteAnzeigen(BuildContext context, HealthDay tag) {
    return vrtxDetailsAnzeigen(
      context,
      titel: AppLocalizations.of(context).gesundheitAlleWerte,
      untertitel: AppLocalizations.of(context)
          .gesundheitAlleWerteUntertitelMitDatum(
            _datum(context, tag.tagYmd),
            _zeit(context, tag.aktualisiert),
          ),
      eintraege: _alleEintraege(context, tag),
    );
  }

  static List<VrtxDetailEintrag> _alleEintraege(
    BuildContext context,
    HealthDay tag,
  ) {
    final l10n = AppLocalizations.of(context);
    return [
      if (tag.schritte != null)
        VrtxDetailEintrag(l10n.gesundheitSchritte, ganzzahlText(tag.schritte!)),
      if (tag.distanzM != null)
        VrtxDetailEintrag(
          l10n.gesundheitDistanz,
          _distanz(tag.distanzM!.toDouble()),
        ),
      if (tag.etagen != null)
        VrtxDetailEintrag(l10n.gesundheitEtagen, '${tag.etagen}'),
      if (tag.kcalAktiv != null)
        VrtxDetailEintrag(
          l10n.gesundheitAktivkalorien,
          l10n.gesundheitKcalWert(ganzzahlText(tag.kcalAktiv!)),
        ),
      if (tag.kcalGesamt != null)
        VrtxDetailEintrag(
          l10n.gesundheitGesamtverbrauch,
          l10n.gesundheitKcalWert(ganzzahlText(tag.kcalGesamt!)),
        ),
      if (tag.kcalRuhe != null)
        VrtxDetailEintrag(
          l10n.gesundheitRuheverbrauch,
          l10n.gesundheitKcalWert(ganzzahlText(tag.kcalRuhe!)),
        ),
      if (tag.hfRuhe != null)
        VrtxDetailEintrag(
          l10n.gesundheitRuhepuls,
          l10n.gesundheitBpmWert('${tag.hfRuhe}'),
        ),
      if (tag.hfMin != null)
        VrtxDetailEintrag(
          l10n.gesundheitNiedrigsteHerzfrequenz,
          l10n.gesundheitBpmWert('${tag.hfMin}'),
        ),
      if (tag.hfMax != null)
        VrtxDetailEintrag(
          l10n.gesundheitHoechsteHerzfrequenz,
          l10n.gesundheitBpmWert('${tag.hfMax}'),
        ),
      if (tag.hrv != null)
        VrtxDetailEintrag('HRV', l10n.gesundheitMsWert(_dezimal(tag.hrv!, 0))),
      if (tag.hrvStatus != null)
        VrtxDetailEintrag(l10n.gesundheitHrvStatus, tag.hrvStatus!),
      if (tag.stressAvg != null)
        VrtxDetailEintrag(
          l10n.gesundheitStressDurchschnittlich,
          '${tag.stressAvg}',
        ),
      if (tag.stressMax != null)
        VrtxDetailEintrag(l10n.gesundheitStressMaximal, '${tag.stressMax}'),
      if (tag.bbMax != null)
        VrtxDetailEintrag(
          l10n.gesundheitBodyBatteryMaximal,
          l10n.gesundheitVonHundertWert('${tag.bbMax}'),
        ),
      if (tag.bbMin != null)
        VrtxDetailEintrag(
          l10n.gesundheitBodyBatteryMinimal,
          l10n.gesundheitVonHundertWert('${tag.bbMin}'),
        ),
      if (tag.spo2 != null)
        VrtxDetailEintrag(
          l10n.gesundheitSpo2Tag,
          l10n.gesundheitProzentWert(_dezimal(tag.spo2!, 1)),
        ),
      if (tag.spo2Nacht != null)
        VrtxDetailEintrag(
          l10n.gesundheitSpo2Nacht,
          l10n.gesundheitProzentWert(_dezimal(tag.spo2Nacht!, 1)),
        ),
      if (tag.atem != null)
        VrtxDetailEintrag(
          l10n.gesundheitAtemfrequenzTag,
          l10n.gesundheitProMinuteWert(_dezimal(tag.atem!, 1)),
        ),
      if (tag.atemNacht != null)
        VrtxDetailEintrag(
          l10n.gesundheitAtemfrequenzNacht,
          l10n.gesundheitProMinuteWert(_dezimal(tag.atemNacht!, 1)),
        ),
      if (tag.vo2max != null)
        VrtxDetailEintrag(
          'VO₂max',
          l10n.gesundheitMlKgMinWert(_dezimal(tag.vo2max!, 1)),
        ),
      if (tag.fitnessAlter != null)
        VrtxDetailEintrag(
          l10n.gesundheitFitnessalter,
          l10n.gesundheitJahreWert('${tag.fitnessAlter}'),
        ),
      if (tag.fitnessTrend != null)
        VrtxDetailEintrag(
          l10n.gesundheitFitnessTrend,
          _dezimal(tag.fitnessTrend!, 1),
        ),
      if (tag.readiness != null)
        VrtxDetailEintrag('Readiness', '${tag.readiness}'),
      if (tag.readinessLevel != null)
        VrtxDetailEintrag(l10n.gesundheitReadinessLevel, tag.readinessLevel!),
      if (tag.trainingsStatus != null)
        VrtxDetailEintrag(l10n.gesundheitTrainingsstatus, tag.trainingsStatus!),
      if (tag.schlafDauerS != null)
        VrtxDetailEintrag(
          l10n.gesundheitSchlafdauer,
          _dauer(context, tag.schlafDauerS!),
        ),
      if (tag.schlafScore != null)
        VrtxDetailEintrag(l10n.gesundheitSchlafscore, '${tag.schlafScore}'),
      if (tag.schlafQualitaet != null)
        VrtxDetailEintrag(l10n.gesundheitSchlafqualitaet, tag.schlafQualitaet!),
      if (tag.tiefS != null)
        VrtxDetailEintrag(
          l10n.gesundheitTiefschlaf,
          _minuten(context, tag.tiefS!),
        ),
      if (tag.leichtS != null)
        VrtxDetailEintrag(
          l10n.gesundheitLeichtschlaf,
          _minuten(context, tag.leichtS!),
        ),
      if (tag.remS != null)
        VrtxDetailEintrag(
          l10n.gesundheitRemSchlaf,
          _minuten(context, tag.remS!),
        ),
      if (tag.wachS != null)
        VrtxDetailEintrag(
          l10n.gesundheitWachzeit,
          _minuten(context, tag.wachS!),
        ),
      if (tag.schlafStress != null)
        VrtxDetailEintrag(
          l10n.gesundheitStressImSchlaf,
          _dezimal(tag.schlafStress!, 1),
        ),
      if (tag.schlafHf != null)
        VrtxDetailEintrag(
          l10n.gesundheitHerzfrequenzImSchlaf,
          l10n.gesundheitBpmWert(_dezimal(tag.schlafHf!, 1)),
        ),
    ];
  }
}

class _SchlafKarte extends StatelessWidget {
  final HealthDay tag;
  final String? quelleLabel;

  const _SchlafKarte({required this.tag, this.quelleLabel});

  @override
  Widget build(BuildContext context) {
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
                      AppLocalizations.of(context).gesundheitSchlaf,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
              if (quelleLabel != null) ...[
                const SizedBox(height: 4),
                Text(
                  quelleLabel!,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
              const SizedBox(height: 20),
              SchlafUebersicht(tag: tag, kompakt: true),
              const SizedBox(height: 12),
              Text(
                AppLocalizations.of(context).gesundheitDetailsAntippen,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _details(BuildContext context) {
    return garminMesswertOeffnen(context, GarminMessart.schlaf);
  }
}

class _WertKarte extends StatelessWidget {
  final IconData icon;
  final String titel;
  final String wert;
  final String beschreibung;
  final HealthDay tag;
  final GarminMessart messart;
  final List<VrtxDetailEintrag> zusatz;
  final String? quelleLabel;

  const _WertKarte({
    required this.icon,
    required this.titel,
    required this.wert,
    required this.beschreibung,
    required this.tag,
    required this.messart,
    this.zusatz = const [],
    this.quelleLabel,
  });

  @override
  Widget build(BuildContext context) {
    return VrtxKennzahl(
      icon: icon,
      label: titel,
      wert: wert,
      hint: quelleLabel,
      onTap: () => garminMesswertOeffnen(
        context,
        messart,
        zusaetzlich: zusatz,
        beschreibung: beschreibung,
      ),
    );
  }
}

String _datum(BuildContext context, String? wert) {
  final datum = datumKurz(wert);
  if (datum == null) {
    return AppLocalizations.of(context).gesundheitDatumUnbekannt;
  }
  final teile = datum.split('-');
  return '${teile[2]}.${teile[1]}.${teile[0]}';
}

String _zeit(BuildContext context, DateTime wert) {
  final lokal = wert.toLocal();
  return '${_datum(context, ymd(lokal))}, ${lokal.hour.toString().padLeft(2, '0')}:${lokal.minute.toString().padLeft(2, '0')}';
}

String _dezimal(double wert, int stellen) => dezimalText(wert, stellen);

String _distanz(double meter) => meter >= 1000
    ? '${dezimalText(meter / 1000, meter >= 10000 ? 1 : 2)} km'
    : '${ganzzahlText(meter)} m';

String _minuten(BuildContext context, int sekunden) =>
    AppLocalizations.of(context)
        .gesundheitMinutenWert('${(sekunden / 60).round()}');

String _dauer(BuildContext context, int sekunden) {
  final stunden = sekunden ~/ 3600;
  final minuten = (sekunden % 3600) ~/ 60;
  return AppLocalizations.of(context).gesundheitDauerFormat(
    _dezimal(stunden + minuten / 60, 1),
    stunden,
    minuten.toString().padLeft(2, '0'),
  );
}
