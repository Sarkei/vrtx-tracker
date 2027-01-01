import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/readiness.dart';
import '../../core/util.dart';
import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../../state/schema21_providers.dart';
import '../common.dart';
import '../common/daten_frische.dart';

ReadinessEmpfehlung readinessEmpfehlungVon(String? wert) {
  return ReadinessEmpfehlung.values.firstWhere(
    (e) => e.name == wert,
    orElse: () => ReadinessEmpfehlung.keineDaten,
  );
}

ReadinessResult? readinessResultAusCheck(ReadinessCheck? check) {
  if (check == null) return null;
  final empfehlung = readinessEmpfehlungVon(check.empfehlung);
  return ReadinessResult(
    score: check.score,
    empfehlung: empfehlung,
    gruende: check.erklaerung == null || check.erklaerung!.isEmpty
        ? const ['Keine Begründung gespeichert.']
        : check.erklaerung!.split('\n'),
    bestaetigungErforderlich:
        check.nutzerEntscheidung == null &&
        empfehlung != ReadinessEmpfehlung.normal &&
        empfehlung != ReadinessEmpfehlung.keineDaten,
    datenVeraltet: false,
  );
}

class ReadinessScreen extends ConsumerStatefulWidget {
  const ReadinessScreen({super.key});

  @override
  ConsumerState<ReadinessScreen> createState() => _ReadinessScreenState();
}

class _ReadinessScreenState extends ConsumerState<ReadinessScreen> {
  final _schlaf = TextEditingController();
  int? _schlafQualitaet;
  int? _stress;
  int? _muskelkater;
  final Set<String> _symptome = <String>{};
  ReadinessResult? _letztesResult;
  String? _status;
  bool _arbeit = false;

  static const _symptomOptionen = <(String, String)>[
    ('fieber', 'Fieber'),
    ('husten', 'Husten'),
    ('halsschmerzen', 'Halsschmerzen'),
    ('schnupfen', 'Schnupfen'),
    ('brustschmerz', 'Brustschmerz'),
    ('atemnot', 'Atemnot'),
    ('schwindel', 'Schwindel'),
  ];

  @override
  void dispose() {
    _schlaf.dispose();
    super.dispose();
  }

  double? _schlafStunden() {
    final text = _schlaf.text.trim().replaceAll(',', '.');
    if (text.isEmpty) return null;
    final wert = double.tryParse(text);
    return wert != null && wert > 0 && wert <= 24 ? wert : null;
  }

  Future<void> _speichern() async {
    if (_arbeit) return;
    final l10n = AppLocalizations.of(context);
    if (_schlaf.text.trim().isNotEmpty && _schlafStunden() == null) {
      setState(() => _status = l10n.readinessSchlafdauerUngueltig);
      return;
    }
    final jetzt = clock.now();
    final health = ref.read(gesundheitHeuteProvider).valueOrNull;
    final stunden = _schlafStunden();
    final input = ReadinessInput(
      schlafDauer: stunden != null
          ? Duration(minutes: (stunden * 60).round())
          : null,
      schlafQualitaet: _schlafQualitaet,
      stress: _stress,
      muskelkater: _muskelkater,
      garminReadiness: health?.readiness,
      symptome: _symptome,
      datenStand: jetzt,
      garminDatenStand: health?.readiness != null ? health?.aktualisiert : null,
      jetzt: jetzt,
    );
    if (input.hatKeineAngaben) {
      setState(() => _status = l10n.readinessMindestensEineAngabe);
      return;
    }
    final result = evaluateReadiness(input);
    setState(() {
      _arbeit = true;
      _status = null;
      _letztesResult = result;
    });
    try {
      final db = ref.read(dbProvider);
      final vorhanden = ref.read(readinessHeuteProvider).valueOrNull;
      final werte = ReadinessChecksCompanion(
        schlafDauerS: Value(input.schlafDauer?.inSeconds),
        schlafQualitaet: Value(_schlafQualitaet),
        symptomeJson: Value(jsonEncode(_symptome.toList())),
        stress: Value(_stress),
        muskelkater: Value(_muskelkater),
        score: Value(result.score),
        empfehlung: Value(result.empfehlung.name),
        erklaerung: Value(result.gruende.join('\n')),
        nutzerEntscheidung: const Value(null),
        updatedAt: Value(jetzt),
        synced: const Value(false),
      );
      if (vorhanden == null) {
        await db
            .into(db.readinessChecks)
            .insert(
              ReadinessChecksCompanion.insert(
                clientId:
                    'r-${jetzt.millisecondsSinceEpoch}-${jetzt.microsecondsSinceEpoch % 100000}',
                tagYmd: ymd(jetzt),
                schlafDauerS: Value(input.schlafDauer?.inSeconds),
                schlafQualitaet: Value(_schlafQualitaet),
                symptomeJson: Value(jsonEncode(_symptome.toList())),
                stress: Value(_stress),
                muskelkater: Value(_muskelkater),
                score: Value(result.score),
                empfehlung: Value(result.empfehlung.name),
                erklaerung: Value(result.gruende.join('\n')),
              ),
            );
      } else {
        await (db.update(
          db.readinessChecks,
        )..where((t) => t.id.equals(vorhanden.id))).write(werte);
      }
      await pushUngesichert(ref);
      if (mounted) {
        setState(() => _status = l10n.readinessLokalGespeichert);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _status = l10n.readinessSpeichernFehler);
      }
    } finally {
      if (mounted) setState(() => _arbeit = false);
    }
  }

  Future<void> _entscheiden(String entscheidung) async {
    final l10n = AppLocalizations.of(context);
    final check = ref.read(readinessHeuteProvider).valueOrNull;
    if (check == null || _arbeit) return;
    setState(() => _arbeit = true);
    try {
      final db = ref.read(dbProvider);
      await (db.update(
        db.readinessChecks,
      )..where((t) => t.id.equals(check.id))).write(
        ReadinessChecksCompanion(
          nutzerEntscheidung: Value(entscheidung),
          updatedAt: Value(clock.now()),
          synced: const Value(false),
        ),
      );
      await pushUngesichert(ref);
      if (mounted) {
        setState(
          () => _status = entscheidung == 'empfehlung_bestaetigt'
              ? l10n.readinessEmpfehlungBestaetigtStatus
              : l10n.readinessEigeneEntscheidungGespeichert,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _status = l10n.readinessEntscheidungSpeichernFehler);
      }
    } finally {
      if (mounted) setState(() => _arbeit = false);
    }
  }

  Widget _skala({
    required String label,
    required int? wert,
    required ValueChanged<int?> onChanged,
  }) {
    final l10n = AppLocalizations.of(context);
    return DropdownButtonFormField<int?>(
      initialValue: wert,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        DropdownMenuItem<int?>(
          value: null,
          child: Text(l10n.readinessKeineAngabe),
        ),
        for (var i = 1; i <= 5; i++)
          DropdownMenuItem<int?>(
            value: i,
            child: Text(l10n.readinessVonFuenfWert(i)),
          ),
      ],
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final gespeicherterCheck = ref.watch(readinessHeuteProvider).valueOrNull;
    final result =
        _letztesResult ?? readinessResultAusCheck(gespeicherterCheck);
    final health = ref.watch(gesundheitHeuteProvider).valueOrNull;
    return Scaffold(
      key: const Key('readiness_page'),
      appBar: AppBar(title: Text(l10n.readinessTagesform)),
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 760,
          children: [
            VrtxSeitenKopf(
              titel: l10n.readinessFrageTitel,
              beschreibung: l10n.readinessBeschreibung,
            ),
            if (health?.readiness != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.readinessGarminWert('${health!.readiness}'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      DatenFrische(
                        datenStand: health.aktualisiert,
                        jetzt: clock.now(),
                        quelle: 'Garmin Connect',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      key: const Key('readiness_schlaf'),
                      controller: _schlaf,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: l10n.readinessSchlafdauerStunden,
                        hintText: l10n.readinessSchlafdauerHinweis,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _skala(
                      label: l10n.readinessSchlafqualitaetSubjektiv,
                      wert: _schlafQualitaet,
                      onChanged: (v) => setState(() => _schlafQualitaet = v),
                    ),
                    const SizedBox(height: 12),
                    _skala(
                      label: l10n.readinessStress,
                      wert: _stress,
                      onChanged: (v) => setState(() => _stress = v),
                    ),
                    const SizedBox(height: 12),
                    _skala(
                      label: l10n.readinessMuskelkater,
                      wert: _muskelkater,
                      onChanged: (v) => setState(() => _muskelkater = v),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      l10n.readinessSymptome,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final option in _symptomOptionen)
                          FilterChip(
                            label: Text(option.$2),
                            selected: _symptome.contains(option.$1),
                            onSelected: (selected) => setState(() {
                              if (selected) {
                                _symptome.add(option.$1);
                              } else {
                                _symptome.remove(option.$1);
                              }
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      key: const Key('readiness_speichern'),
                      onPressed: _arbeit ? null : _speichern,
                      icon: const Icon(Icons.check_outlined),
                      label: Text(l10n.readinessAuswertenSpeichern),
                    ),
                  ],
                ),
              ),
            ),
            if (_status != null) ...[
              const SizedBox(height: 16),
              VrtxStatusBand(art: VrtxStatusArt.info, text: _status!),
            ],
            if (result != null) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        result.score == null
                            ? l10n.readinessKeineAutomatischeAnpassung
                            : l10n.readinessScoreVonHundert(result.score!),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        result.empfehlungLabel,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      for (final grund in result.gruende)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.circle, size: 8),
                              const SizedBox(width: 8),
                              Expanded(child: Text(grund)),
                            ],
                          ),
                        ),
                      if (gespeicherterCheck != null) ...[
                        const SizedBox(height: 8),
                        DatenFrische(
                          datenStand: gespeicherterCheck.updatedAt,
                          jetzt: clock.now(),
                          quelle: l10n.readinessLokaleTagesform,
                          maxAlter: const Duration(days: 365),
                          fehlendText: l10n.readinessNochKeineGespeichert,
                        ),
                      ],
                      if (result.bestaetigungErforderlich &&
                          gespeicherterCheck?.nutzerEntscheidung == null) ...[
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            FilledButton(
                              key: const Key(
                                'readiness_empfehlung_bestaetigen',
                              ),
                              onPressed: _arbeit
                                  ? null
                                  : () => _entscheiden('empfehlung_bestaetigt'),
                              child: Text(l10n.readinessEmpfehlungBestaetigen),
                            ),
                            OutlinedButton(
                              key: const Key('readiness_eigene_entscheidung'),
                              onPressed: _arbeit
                                  ? null
                                  : () => _entscheiden('eigene_entscheidung'),
                              child: Text(l10n.readinessEigeneEntscheidung),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ReadinessZusammenfassung extends ConsumerWidget {
  const ReadinessZusammenfassung({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final check = ref.watch(readinessHeuteProvider).valueOrNull;
    final result = readinessResultAusCheck(check);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.readinessTagesform,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ReadinessScreen()),
                  ),
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(
                    check == null
                        ? l10n.readinessErfassen
                        : l10n.trainingBearbeiten,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              result?.empfehlungLabel ?? l10n.readinessNochKeineErfasst,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (result != null) ...[
              const SizedBox(height: 8),
              for (final grund in result.gruende.take(2)) Text(grund),
              const SizedBox(height: 8),
              Text(
                check?.nutzerEntscheidung == null
                    ? l10n.readinessEntscheidungOffen
                    : l10n.readinessEntscheidungWert(
                        check!.nutzerEntscheidung == 'empfehlung_bestaetigt'
                            ? l10n.readinessEmpfehlungBestaetigtKurz
                            : l10n.readinessEigeneEntscheidungKurz,
                      ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
