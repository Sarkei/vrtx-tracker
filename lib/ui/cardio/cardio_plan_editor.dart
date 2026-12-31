import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/readiness.dart';
import '../../core/util.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import '../../state/schema21_providers.dart';
import '../../state/settings.dart';
import '../common.dart';

class CardioPlanEditorScreen extends ConsumerStatefulWidget {
  final CardioPlan? plan;

  const CardioPlanEditorScreen({super.key, this.plan});

  @override
  ConsumerState<CardioPlanEditorScreen> createState() =>
      _CardioPlanEditorScreenState();
}

class _CardioPlanEditorScreenState
    extends ConsumerState<CardioPlanEditorScreen> {
  late final TextEditingController _name;
  late final TextEditingController _distanz;
  late final TextEditingController _dauer;
  late DateTime _datum;
  late String _typ;
  late String _intensitaet;
  late String _planStatus;
  String _quelle = 'manuell';
  String? _readinessHinweis;
  String? _status;
  bool _arbeit = false;

  @override
  void initState() {
    super.initState();
    final plan = widget.plan;
    _name = TextEditingController(text: plan?.name ?? '');
    _distanz = TextEditingController(
      text: plan?.zieldistanzM == null
          ? ''
          : (plan!.zieldistanzM! / 1000).toStringAsFixed(2),
    );
    _dauer = TextEditingController(
      text: plan?.zieldauerS == null
          ? ''
          : (plan!.zieldauerS! ~/ 60).toString(),
    );
    _datum = plan?.tagYmd != null
        ? DateTime.tryParse(plan!.tagYmd!) ?? clock.now()
        : clock.now();
    _typ = plan?.typ ?? 'laufen';
    _intensitaet = _intensitaetAusJson(plan?.intensitaetJson);
    _planStatus = plan?.status ?? 'geplant';
    _quelle = plan?.quelle ?? 'manuell';
    _readinessHinweis = plan?.readinessHinweis;
  }

  @override
  void dispose() {
    _name.dispose();
    _distanz.dispose();
    _dauer.dispose();
    super.dispose();
  }

  static String _intensitaetAusJson(String? json) {
    if (json == null) return 'moderat';
    try {
      final daten = jsonDecode(json);
      if (daten is Map<String, dynamic> && daten['stufe'] is String) {
        return daten['stufe'] as String;
      }
    } catch (_) {
      // Ein unlesbarer Bestandswert wird nicht still als Intensität interpretiert.
    }
    return 'moderat';
  }

  double? _zahl(TextEditingController controller) {
    final text = controller.text.trim().replaceAll(',', '.');
    if (text.isEmpty) return null;
    return double.tryParse(text);
  }

  double _distanzM() => (_zahl(_distanz) ?? 0) * 1000;
  int _dauerS() => ((_zahl(_dauer) ?? 0) * 60).round();

  Future<void> _datumWaehlen() async {
    final datum = await showDatePicker(
      context: context,
      initialDate: _datum,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (datum != null) setState(() => _datum = datum);
  }

  Future<void> _readinessVorschlag() async {
    final check = ref.read(readinessHeuteProvider).valueOrNull;
    if (check == null) {
      setState(
        () => _status = 'Bitte erfasse zuerst deine Tagesform. Ohne sie wird kein Plan automatisch verändert.',
      );
      return;
    }
    if (_distanzM() <= 0 && _dauerS() <= 0) {
      setState(
        () => _status =
            'Bitte gib vor dem Vorschlag eine Zieldistanz oder Zieldauer ein.',
      );
      return;
    }
    Set<String> symptome = <String>{};
    try {
      final daten = jsonDecode(check.symptomeJson ?? '[]');
      if (daten is List) symptome = daten.whereType<String>().toSet();
    } catch (_) {
      setState(
        () => _status = 'Die gespeicherten Symptome sind nicht lesbar. Bitte erfasse die Tagesform erneut.',
      );
      return;
    }
    final health = ref.read(gesundheitHeuteProvider).valueOrNull;
    final jetzt = clock.now();
    final input = ReadinessInput(
      schlafDauer: check.schlafDauerS == null
          ? null
          : Duration(seconds: check.schlafDauerS!),
      schlafQualitaet: check.schlafQualitaet,
      stress: check.stress,
      muskelkater: check.muskelkater,
      garminReadiness: health?.readiness,
      symptome: symptome,
      datenStand: check.updatedAt,
      garminDatenStand: health?.readiness != null ? health?.aktualisiert : null,
      jetzt: jetzt,
    );
    final readiness = evaluateReadiness(input);
    final vorschlag = proposeCardioAdjustment(
      readiness: readiness,
      geplanteDauer: Duration(seconds: _dauerS()),
      geplanteDistanzM: _distanzM(),
    );
    final neueDistanz = _distanzM() * vorschlag.distanzFaktor;
    final neueDauer = (_dauerS() * vorschlag.dauerFaktor).round();
    final neuesDatum = _datum.add(Duration(days: vorschlag.verschiebenUmTage));
    final angenommen = await showDialog<bool>(
      context: context,
      builder: (context) => VrtxAlertDialog(
        title: const Text('Readiness-Vorschlag'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              readiness.empfehlungLabel,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            for (final grund in readiness.gruende) Text('• $grund'),
            const SizedBox(height: 16),
            Text(
              vorschlag.pause
                  ? 'Vorschlag: Die Einheit heute pausieren.'
                  : 'Vorschlag: ${(neueDistanz / 1000).toStringAsFixed(2)} km, ${neueDauer ~/ 60} Minuten, ${ymd(neuesDatum)}.',
            ),
            const SizedBox(height: 8),
            const Text(
              'Der Vorschlag wird erst nach deiner Bestätigung in das Formular übernommen. Gespeichert wird erst mit einem weiteren ausdrücklichen Klick.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Ablehnen'),
          ),
          FilledButton(
            key: const Key('cardio_readiness_vorschlag_annehmen'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Vorschlag übernehmen'),
          ),
        ],
      ),
    );
    if (angenommen != true || !mounted) return;
    setState(() {
      _distanz.text = vorschlag.pause
          ? '0'
          : (neueDistanz / 1000).toStringAsFixed(2);
      _dauer.text = (neueDauer ~/ 60).toString();
      _datum = neuesDatum;
      _planStatus = vorschlag.pause ? 'pausiert' : 'geplant';
      _quelle = 'readiness';
      _readinessHinweis =
          '${readiness.empfehlungLabel}: ${readiness.gruende.join(' ')}';
      _status = 'Vorschlag ins Formular übernommen. Prüfe und speichere den Plan ausdrücklich.';
    });
  }

  Future<void> _speichern() async {
    final name = _name.text.trim();
    final distanzText = _zahl(_distanz);
    final dauerText = _zahl(_dauer);
    String? fehler;
    if (name.isEmpty) fehler = 'Bitte gib einen Plannamen ein.';
    if (distanzText != null && (distanzText < 0 || distanzText > 1000)) {
      fehler = 'Die Zieldistanz muss zwischen 0 und 1000 km liegen.';
    }
    if (dauerText != null && (dauerText < 0 || dauerText > 1440)) {
      fehler = 'Die Zieldauer muss zwischen 0 und 1440 Minuten liegen.';
    }
    if (_planStatus != 'pausiert' && _distanzM() <= 0 && _dauerS() <= 0) {
      fehler = 'Bitte gib eine Zieldistanz oder Zieldauer ein.';
    }
    if (fehler != null) {
      setState(() => _status = fehler);
      return;
    }
    setState(() => _arbeit = true);
    final jetzt = clock.now();
    try {
      final db = ref.read(dbProvider);
      final userId = ref.read(einstellungenProvider).userId;
      final intensitaetJson = jsonEncode({'stufe': _intensitaet});
      final vorhanden = widget.plan;
      if (vorhanden == null) {
        await db
            .into(db.cardioPlans)
            .insert(
              CardioPlansCompanion.insert(
                userId: Value(userId),
                clientId:
                    'cp-${jetzt.millisecondsSinceEpoch}-${jetzt.microsecondsSinceEpoch % 100000}',
                name: name,
                typ: _typ,
                tagYmd: Value(ymd(_datum)),
                zieldistanzM: Value(_distanzM()),
                zieldauerS: Value(_dauerS()),
                intensitaetJson: Value(intensitaetJson),
                status: Value(_planStatus),
                quelle: Value(_quelle),
                readinessHinweis: Value(_readinessHinweis),
                createdAt: Value(jetzt),
                updatedAt: Value(jetzt),
              ),
            );
      } else {
        await (db.update(
          db.cardioPlans,
        )..where((t) => t.id.equals(vorhanden.id))).write(
          CardioPlansCompanion(
            userId: Value(userId),
            name: Value(name),
            typ: Value(_typ),
            tagYmd: Value(ymd(_datum)),
            zieldistanzM: Value(_distanzM()),
            zieldauerS: Value(_dauerS()),
            intensitaetJson: Value(intensitaetJson),
            status: Value(_planStatus),
            quelle: Value(_quelle),
            readinessHinweis: Value(_readinessHinweis),
            updatedAt: Value(jetzt),
            synced: const Value(false),
          ),
        );
      }
      await pushUngesichert(ref);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _arbeit = false;
          _status = 'Der Plan konnte nicht gespeichert werden. Deine Eingaben bleiben erhalten.';
        });
      }
    }
  }

  Widget _zielFelder() {
    final distanz = TextField(
      key: const Key('cardio_plan_distanz'),
      controller: _distanz,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(labelText: 'Zieldistanz in km'),
    );
    final dauer = TextField(
      key: const Key('cardio_plan_dauer'),
      controller: _dauer,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(labelText: 'Zieldauer in Minuten'),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return Column(children: [distanz, const SizedBox(height: 12), dauer]);
        }
        return Row(
          children: [
            Expanded(child: distanz),
            const SizedBox(width: 12),
            Expanded(child: dauer),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Beide Streams müssen vor dem Button-Aufruf bereits datenführend sein.
    // Ein später ref.read würde sonst zunächst nur den Ladezustand sehen.
    ref.watch(readinessHeuteProvider);
    ref.watch(gesundheitHeuteProvider);
    return Scaffold(
      key: const Key('cardio_plan_editor_page'),
      appBar: AppBar(
        title: Text(
          widget.plan == null
              ? 'Cardio-Plan erstellen'
              : 'Cardio-Plan bearbeiten',
        ),
      ),
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 720,
          children: [
            const VrtxSeitenKopf(
              titel: 'Geplante Einheit',
              beschreibung: 'Manuelle Angaben bleiben jederzeit bearbeitbar. Eine Readiness-Empfehlung wird niemals still übernommen.',
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      key: const Key('cardio_plan_name'),
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Name'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _typ,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Aktivität'),
                      items: [
                        for (final typ in cardioTypen)
                          DropdownMenuItem(
                            value: typ,
                            child: Text(cardioTypNamen[typ] ?? typ),
                          ),
                      ],
                      onChanged: (wert) => setState(() => _typ = wert ?? _typ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _intensitaet,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Intensität',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'locker',
                          child: Text('Locker'),
                        ),
                        DropdownMenuItem(
                          value: 'moderat',
                          child: Text('Moderat'),
                        ),
                        DropdownMenuItem(
                          value: 'intensiv',
                          child: Text('Intensiv'),
                        ),
                      ],
                      onChanged: (wert) =>
                          setState(() => _intensitaet = wert ?? _intensitaet),
                    ),
                    const SizedBox(height: 12),
                    _zielFelder(),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _datumWaehlen,
                      icon: const Icon(Icons.calendar_today_outlined),
                      label: Text(
                        'Datum: ${_datum.day.toString().padLeft(2, '0')}.${_datum.month.toString().padLeft(2, '0')}.${_datum.year}',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _planStatus,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Status'),
                      items: const [
                        DropdownMenuItem(
                          value: 'geplant',
                          child: Text('Geplant'),
                        ),
                        DropdownMenuItem(
                          value: 'pausiert',
                          child: Text('Pausiert'),
                        ),
                        DropdownMenuItem(
                          value: 'abgeschlossen',
                          child: Text('Abgeschlossen'),
                        ),
                      ],
                      onChanged: (wert) =>
                          setState(() => _planStatus = wert ?? _planStatus),
                    ),
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      key: const Key('cardio_readiness_vorschlag'),
                      onPressed: _arbeit ? null : _readinessVorschlag,
                      icon: const Icon(Icons.psychology_outlined),
                      label: const Text('Vorschlag aus Tagesform berechnen'),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      key: const Key('cardio_plan_speichern'),
                      onPressed: _arbeit ? null : _speichern,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Plan speichern'),
                    ),
                  ],
                ),
              ),
            ),
            if (_readinessHinweis != null) ...[
              const SizedBox(height: 16),
              VrtxStatusBand(art: VrtxStatusArt.info, text: _readinessHinweis!),
            ],
            if (_status != null) ...[
              const SizedBox(height: 16),
              VrtxStatusBand(art: VrtxStatusArt.info, text: _status!),
            ],
          ],
        ),
      ),
    );
  }
}
