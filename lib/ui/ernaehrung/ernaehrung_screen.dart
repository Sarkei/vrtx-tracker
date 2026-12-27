import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';
import '../../core/makro.dart';
import '../../core/theme.dart';
import '../../core/util.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';
import '../common.dart';
import 'ernaehrung_editor.dart';
import 'hinzufuegen_screen.dart';

/// Ernährungstagebuch mit Datumsnavigation, schneller Erfassung, bearbeitbaren
/// Einträgen, Mikro-Nährstoffen und wiederverwendbaren Mahlzeitenvorlagen.
class ErnaehrungScreen extends ConsumerStatefulWidget {
  const ErnaehrungScreen({super.key});

  @override
  ConsumerState<ErnaehrungScreen> createState() => _ErnaehrungScreenState();
}

class _ErnaehrungScreenState extends ConsumerState<ErnaehrungScreen> {
  DateTime _datum = clock.now();

  void _verschieben(int tage) {
    setState(() => _datum = _datum.add(Duration(days: tage)));
  }

  String get _datumsLabel {
    return '${wochentage[_datum.weekday - 1]}, ${_datum.day.toString().padLeft(2, '0')}.${_datum.month.toString().padLeft(2, '0')}.${_datum.year}';
  }

  @override
  Widget build(BuildContext context) {
    final tage = ref.watch(tagebuchProvider(ymd(_datum)));
    final einst = ref.watch(einstellungenProvider);
    final gesundheit = ref.watch(gesundheitHeuteProvider);
    final syncStatus = ref.watch(syncStatusProvider);
    final mitServer = einst.authModus.istKonto;
    final istHeute = ymd(_datum) == ymd(clock.now());

    final plaene = ref.watch(plaeneProvider);
    final trainingstag = plaene.maybeWhen(
      data: (liste) => liste.any(
          (p) => p.tage.any((t) => t.weekday == _datum.weekday)),
      orElse: () => false,
    );

    final eintraege = tage.valueOrNull ?? const <DiaryEntry>[];
    final gegessen = eintraege.fold<double>(0, (s, e) => s + e.kcal);
    final eiweiss = eintraege.fold<double>(0, (s, e) => s + (e.eiweiss ?? 0));
    final kh = eintraege.fold<double>(0, (s, e) => s + (e.kohlenhydrate ?? 0));
    final fett = eintraege.fold<double>(0, (s, e) => s + (e.fett ?? 0));
    final ballaststoffe =
        eintraege.fold<double>(0, (s, e) => s + (e.ballaststoffe ?? 0));
    final zucker = eintraege.fold<double>(0, (s, e) => s + (e.zucker ?? 0));
    final salz = eintraege.fold<double>(0, (s, e) => s + (e.salz ?? 0));
    final activKcal = istHeute ? (gesundheit.valueOrNull?.kcalAktiv ?? 0) : 0;
    final ziel = einst.kalorienZiel.toDouble();
    final budget = ziel - gegessen;
    final ziele = makroZiele(
      style: einst.makroStyle,
      gewichtKg: einst.gewichtKg,
      kcalZiel: einst.kalorienZiel,
      trainingstag: trainingstag,
    );

    return Scaffold(
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 980,
          children: [
            const VrtxSeitenKopf(
              titel: 'Ernährung',
              beschreibung:
                  'Tagebuch, Schnellereingabe, Mahlzeitenvorlagen und Nährstoffe. Alle Kernfunktionen arbeiten lokal.',
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Vorheriger Tag',
                      onPressed: () => _verschieben(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(_datumsLabel,
                              style: Theme.of(context).textTheme.titleMedium),
                          if (!istHeute)
                            TextButton(
                              onPressed: () =>
                                  setState(() => _datum = clock.now()),
                              child: const Text('Zu heute springen'),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Nächster Tag',
                      onPressed: () => _verschieben(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('Kalorienbilanz',
                              style: Theme.of(context).textTheme.labelLarge),
                        ),
                        Text(
                          '${gegessen.round()} / ${ziel.round()} kcal',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value:
                            ziel > 0 ? (gegessen / ziel).clamp(0.0, 1.0) : 0.0,
                        minHeight: 10,
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        valueColor:
                            const AlwaysStoppedAnimation(VrtxFarben.akzent),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Eiweiß ${eiweiss.round()} g · Kohlenhydrate ${kh.round()} g · Fett ${fett.round()} g',
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Ballaststoffe ${ballaststoffe.round()} g · Zucker ${zucker.round()} g · Salz ${salz.toStringAsFixed(1)} g',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      budget >= 0
                          ? '${budget.round()} kcal im Tagesbudget verbleibend'
                          : '${(-budget).round()} kcal über dem Tagesbudget',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (istHeute && activKcal > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Garmin-Aktivkalorien: $activKcal kcal. Sie werden separat ausgewiesen und nicht automatisch zum Kalorienziel addiert.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Makro-Ziele (${einst.makroStyle.name}${einst.makroStyle.tagabhaengig ? (trainingstag ? ', Trainingstag' : ', Ruhetag') : ''})',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 12),
                    _MakroZeile(
                      label: 'Eiweiß',
                      ist: eiweiss,
                      ziel: ziele.eiweissG.toDouble(),
                    ),
                    _MakroZeile(
                      label: 'Kohlenhydrate',
                      ist: kh,
                      ziel: ziele.kohlenhydrateG.toDouble(),
                    ),
                    _MakroZeile(
                      label: 'Fett',
                      ist: fett,
                      ziel: ziele.fettG.toDouble(),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Ziele aus Kalorienziel, Körpergewicht und Stil. Carb Cycling wechselt mit den Trainingstagen deines Plans.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            SchnellErfassung(datum: _datum),
            const SizedBox(height: 16),
            MahlzeitenVorlagenBereich(datum: _datum),
            const VrtxAbschnitt(
              'Mahlzeiten',
              beschreibung:
                  'Eintrag antippen zum Bearbeiten oder Verschieben. Über das Lesezeichen speicherst du die Mahlzeit als Vorlage.',
            ),
            for (final mahlzeit in mahlzeiten) ...[
              _MahlzeitSektion(
                mahlzeit: mahlzeit,
                eintraege:
                    eintraege.where((e) => e.mahlzeit == mahlzeit).toList(),
                onAdd: () =>
                    _hinzufuegen(mahlzeit: mahlzeit, mitServer: mitServer),
                onEdit: (e) => diaryEntryBearbeiten(context, ref, e),
                onDelete: (e) => diaryEntryLoeschen(context, ref, e),
                onSaveTemplate: () => mahlzeitAlsVorlageSpeichern(
                  context,
                  ref,
                  mahlzeit,
                  eintraege.where((e) => e.mahlzeit == mahlzeit).toList(),
                ),
              ),
              const SizedBox(height: 12),
            ],
            const VrtxAbschnitt(
              'Körper und Wasser',
              beschreibung:
                  'Optionale Schnellerfassung für das ausgewählte Datum. Leere Felder bleiben unverändert.',
            ),
            _KoerperSchnellerfassung(key: ValueKey(ymd(_datum)), datum: _datum),
            if (syncStatus.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(syncStatus, style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _hinzufuegen(
      {required String mahlzeit, required bool mitServer}) async {
    final weg = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(
                '${mahlzeitNamen[mahlzeit] ?? mahlzeit} · ${ymd(_datum)}',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            if (mitServer) ...[
              ListTile(
                leading:
                    const Icon(Icons.qr_code_scanner, color: VrtxFarben.akzent),
                title: const Text('Barcode scannen'),
                subtitle: const Text(
                    'Produkt per Strichcode über den Server erkennen'),
                onTap: () => Navigator.pop(ctx, 'scan'),
              ),
              ListTile(
                leading:
                    const Icon(Icons.photo_camera, color: VrtxFarben.akzent),
                title: const Text('Foto vom Gericht'),
                subtitle: const Text('KI-Schätzung über deinen VRTX-Server'),
                onTap: () => Navigator.pop(ctx, 'foto'),
              ),
            ],
            ListTile(
              leading: const Icon(Icons.search, color: VrtxFarben.akzent),
              title: const Text('Suchen oder manuell'),
              subtitle: Text(
                mitServer
                    ? 'Lokale und Online-Lebensmittel, eigene Einträge'
                    : 'Lokale Suche und manuelle Eingabe, ohne Server',
              ),
              onTap: () => Navigator.pop(ctx, 'suche'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (weg == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            HinzufuegenScreen(weg: weg, mahlzeit: mahlzeit, datum: _datum),
      ),
    );
  }
}

class _MahlzeitSektion extends StatelessWidget {
  final String mahlzeit;
  final List<DiaryEntry> eintraege;
  final VoidCallback onAdd;
  final void Function(DiaryEntry eintrag) onEdit;
  final void Function(DiaryEntry eintrag) onDelete;
  final VoidCallback onSaveTemplate;

  const _MahlzeitSektion({
    required this.mahlzeit,
    required this.eintraege,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onSaveTemplate,
  });

  @override
  Widget build(BuildContext context) {
    final kcal = eintraege.fold<double>(0, (s, e) => s + e.kcal);
    final name = mahlzeitNamen[mahlzeit] ?? mahlzeit;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                    child: Text(name,
                        style: Theme.of(context).textTheme.titleMedium)),
                if (kcal > 0) Text('${kcal.round()} kcal'),
                IconButton(
                  tooltip: 'Mahlzeit als Vorlage speichern',
                  onPressed: onSaveTemplate,
                  icon: const Icon(Icons.bookmark_add_outlined),
                ),
                IconButton(
                  tooltip: '$name hinzufügen',
                  onPressed: onAdd,
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            if (eintraege.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('Noch keine Einträge.',
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            for (final e in eintraege)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                onTap: () => onEdit(e),
                title: Text(e.name),
                subtitle: Text(
                  '${e.kcal.round()} kcal${e.gramm != null ? ' · ${e.gramm!.toStringAsFixed(0)} g' : ''}\nE ${_wert(e.eiweiss)} g · KH ${_wert(e.kohlenhydrate)} g · F ${_wert(e.fett)} g · Ballaststoffe ${_wert(e.ballaststoffe)} g · Zucker ${_wert(e.zucker)} g · Salz ${_wert(e.salz)} g',
                ),
                isThreeLine: true,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: '${e.name} bearbeiten oder verschieben',
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      onPressed: () => onEdit(e),
                    ),
                    IconButton(
                      tooltip: '${e.name} löschen',
                      icon: const Icon(Icons.delete_outline, size: 20),
                      onPressed: () => onDelete(e),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _wert(double? wert) => wert?.toStringAsFixed(1) ?? '–';
}

class _KoerperSchnellerfassung extends ConsumerStatefulWidget {
  final DateTime datum;
  const _KoerperSchnellerfassung({super.key, required this.datum});

  @override
  ConsumerState<_KoerperSchnellerfassung> createState() =>
      _KoerperSchnellerfassungState();
}

class _KoerperSchnellerfassungState
    extends ConsumerState<_KoerperSchnellerfassung> {
  final _gewicht = TextEditingController();
  final _wasser = TextEditingController();
  String? _fehler;

  @override
  void dispose() {
    _gewicht.dispose();
    _wasser.dispose();
    super.dispose();
  }

  Future<void> _speichern() async {
    final g = double.tryParse(_gewicht.text.replaceFirst(',', '.'));
    final w = int.tryParse(_wasser.text);
    if ((_gewicht.text.trim().isNotEmpty && (g == null || g <= 0)) ||
        (_wasser.text.trim().isNotEmpty && (w == null || w < 0))) {
      setState(() => _fehler =
          'Bitte gib ein gültiges Gewicht über 0 kg und Wasser ab 0 ml ein.');
      return;
    }
    if (g == null && w == null) return;
    try {
      final db = ref.read(dbProvider);
      await db.koerperSpeichern(KoerperLogsCompanion(
        tagYmd: Value(ymd(widget.datum)),
        gewichtKg: g == null ? const Value.absent() : Value(g),
        wasserMl: w == null ? const Value.absent() : Value(w),
        updatedAt: Value(clock.now()),
      ));
      _gewicht.clear();
      _wasser.clear();
      if (mounted) {
        setState(() => _fehler = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Körperwerte gespeichert.')),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() =>
            _fehler = 'Die Körperwerte konnten nicht gespeichert werden.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _gewicht,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration:
                        const InputDecoration(labelText: 'Gewicht in kg'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _wasser,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Wasser in ml'),
                  ),
                ),
              ],
            ),
            if (_fehler != null) ...[
              const SizedBox(height: 12),
              VrtxStatusBand(art: VrtxStatusArt.fehler, text: _fehler!),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: _speichern,
                icon: const Icon(Icons.check),
                label: const Text('Speichern'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class _MakroZeile extends StatelessWidget {
  final String label;
  final double ist;
  final double ziel;

  const _MakroZeile({
    required this.label,
    required this.ist,
    required this.ziel,
  });

  @override
  Widget build(BuildContext context) {
    final anteil = ziel > 0 ? (ist / ziel).clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Text(
                '${ist.round()} / ${ziel.round()} g',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: anteil,
              minHeight: 6,
              backgroundColor:
                  Theme.of(context).colorScheme.surfaceContainerHighest,
              valueColor:
                  const AlwaysStoppedAnimation(VrtxFarben.akzent),
            ),
          ),
        ],
      ),
    );
  }
}
