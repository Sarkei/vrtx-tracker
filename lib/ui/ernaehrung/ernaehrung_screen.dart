import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';

import '../../core/calc.dart';
import '../../core/ernaehrung_entwurf.dart';
import '../../core/calorie_budget.dart';
import '../../core/makro.dart';
import '../../core/util.dart';
import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../../state/schema21_providers.dart';
import '../../state/settings.dart';
import '../common.dart';
import '../common/daten_frische.dart';
import '../einstellungen/einstellungen_action.dart';
import '../widgets/garmin_verbrauch_info.dart';
import 'ernaehrung_editor.dart';
import 'fasten_karte.dart';
import 'hinzufuegen_screen.dart';
import 'supplement_karte.dart';
import 'tagesvorlagen.dart';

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
      data: (liste) =>
          liste.any((p) => p.tage.any((t) => t.weekday == _datum.weekday)),
      orElse: () => false,
    );

    final eintraege = tage.valueOrNull ?? const <DiaryEntry>[];
    final gegessen = eintraege.fold<double>(0, (s, e) => s + e.kcal);
    final eiweiss = eintraege.fold<double>(0, (s, e) => s + (e.eiweiss ?? 0));
    final kh = eintraege.fold<double>(0, (s, e) => s + (e.kohlenhydrate ?? 0));
    final fett = eintraege.fold<double>(0, (s, e) => s + (e.fett ?? 0));
    final ballaststoffe = eintraege.fold<double>(
      0,
      (s, e) => s + (e.ballaststoffe ?? 0),
    );
    final zucker = eintraege.fold<double>(0, (s, e) => s + (e.zucker ?? 0));
    final salz = eintraege.fold<double>(0, (s, e) => s + (e.salz ?? 0));
    final garminTag = istHeute
        ? gesundheit.valueOrNull
        : ref.watch(gesundheitTagProvider(ymd(_datum))).valueOrNull;
    final kalorienModell = calculateCalorieBudgetFromTarget(
      profilZielKcal: einst.kalorienZiel.toDouble(),
      trainingsZiel: einst.ziel,
      nutzerOffset: einst.kalorienOffset,
      istGesamtverbrauchKcal: garminTag?.kcalGesamt?.toDouble(),
      istAktivverbrauchKcal: garminTag?.kcalAktiv?.toDouble(),
      istRuheverbrauchKcal: garminTag?.kcalRuhe?.toDouble(),
      gegessenKcal: gegessen,
      datenStand: garminTag?.aktualisiert,
      jetzt: clock.now(),
    );
    final ziel = kalorienModell.zielBudgetKcal;
    final kalorienBudget = KalorienBudget(ziel: ziel, gegessen: gegessen);
    final budget = kalorienModell.restKcal;
    final hatGarminGesamt = garminTag?.kcalGesamt != null;
    final ziele = makroZiele(
      style: einst.makroStyle,
      gewichtKg: einst.gewichtKg,
      kcalZiel: ziel.round(),
      trainingstag: trainingstag,
    );

    return Scaffold(
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 980,
          children: [
            VrtxSeitenKopf(
              titel: AppLocalizations.of(context).navErnaehrung,
              beschreibung: 'Tagebuch mit zentraler Erfassung, Mahlzeiten und Nährwerten. Alle Kernfunktionen arbeiten lokal.',
              aktion: const EinstellungenAction(),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: AppLocalizations.of(
                        context,
                      ).ernaehrungVorherigerTag,
                      onPressed: () => _verschieben(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            _datumsLabel,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (!istHeute)
                            TextButton(
                              onPressed: () =>
                                  setState(() => _datum = clock.now()),
                              child: Text(
                                AppLocalizations.of(
                                  context,
                                ).ernaehrungZuHeuteSpringen,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: AppLocalizations.of(
                        context,
                      ).ernaehrungNaechsterTag,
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
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _erfassenZentral,
                    icon: const Icon(Icons.restaurant_menu),
                    label: Text(
                      AppLocalizations.of(context).ernaehrungEssenErfassen,
                    ),
                  ),
                ),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Tagesübersicht',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ),
                        Text(
                          '${gegessen.round()} / ${ziel.round()} kcal',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (hatGarminGesamt) ...[
                      GarminVerbrauchInfo(
                        key: const Key('tageskalorien_garmin_info'),
                        tag: garminTag,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Essensbudget: ${budget.abs().round()} kcal ${budget >= 0 ? 'übrig' : 'über Ziel'}',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: kalorienBudget.anteil,
                          minHeight: 10,
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          color: budget >= 0
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.error,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${gegessen.round()} von ${ziel.round()} kcal erfasst',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ] else
                      Center(
                        child: _KalorienRing(
                          gegessen: gegessen,
                          ziel: ziel,
                          budget: budget,
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      'Ist-Gesamtverbrauch und Essensbudget sind getrennt. Zielbudget ${kalorienModell.zielBudgetKcal.round()} kcal: Basis ${kalorienModell.basisBudgetKcal.round()} kcal, Offset ${kalorienModell.zielOffsetKcal >= 0 ? '+' : ''}${kalorienModell.zielOffsetKcal} kcal. Quelle: ${kalorienModell.quelle}.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    DatenFrische(
                      datenStand: kalorienModell.datenStand,
                      jetzt: clock.now(),
                      quelle: kalorienModell.quelle,
                      fehlendText: 'Kein Garmin-Tageswert für diesen Tag',
                    ),
                    const SizedBox(height: 16),
                    _MakroZeile(
                      label: 'Eiweiß',
                      ist: eiweiss,
                      ziel: ziele.eiweissG.toDouble(),
                      farbe: Theme.of(context).colorScheme.primary,
                    ),
                    _MakroZeile(
                      label: 'Kohlenhydrate',
                      ist: kh,
                      ziel: ziele.kohlenhydrateG.toDouble(),
                      farbe: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFFFFB74D)
                          : const Color(0xFF9A6A00),
                    ),
                    _MakroZeile(
                      label: 'Fett',
                      ist: fett,
                      ziel: ziele.fettG.toDouble(),
                      farbe: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF9FB4F0)
                          : const Color(0xFF4C6BC0),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Ballaststoffe ${ballaststoffe.round()} g · Zucker ${zucker.round()} g · Salz ${salz.toStringAsFixed(1)} g',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Stil: ${einst.makroStyle.name}${einst.makroStyle.tagabhaengig ? (trainingstag ? ', Trainingstag' : ', Ruhetag') : ''}. Ziele aus Kalorienziel, Körpergewicht und Stil.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            MahlzeitenVorlagenBereich(datum: _datum),
            TagesvorlagenBereich(datum: _datum, eintraege: eintraege),
            const VrtxAbschnitt(
              'Mahlzeiten',
              beschreibung: 'Eintrag antippen zum Bearbeiten oder Verschieben. Über das Lesezeichen speicherst du die Mahlzeit als Vorlage.',
            ),
            for (final mahlzeit in mahlzeiten) ...[
              _MahlzeitSektion(
                mahlzeit: mahlzeit,
                eintraege: eintraege
                    .where((e) => e.mahlzeit == mahlzeit)
                    .toList(),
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
            const SizedBox(height: 16),
            const SupplementKarte(),
            const SizedBox(height: 16),
            const FastenKarte(),
            if (syncStatus.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(syncStatus, style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _erfassenZentral() async {
    var mahlzeit = mahlzeiten.first;
    final weg = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => VrtxBottomSheet(
          key: const Key('erfassen_zentral_sheet'),
          titel: 'Essen erfassen',
          kopfExtra: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in mahlzeiten)
                ChoiceChip(
                  label: Text(mahlzeitNamen[m] ?? m),
                  selected: mahlzeit == m,
                  onSelected: (_) => setSheet(() => mahlzeit = m),
                ),
            ],
          ),
          children: [
            if (ref.read(einstellungenProvider).authModus.istKonto) ...[
              ListTile(
                leading: Icon(
                  Icons.text_fields,
                  color: Theme.of(ctx).colorScheme.primary,
                ),
                title: const Text('Mahlzeit als Text beschreiben'),
                subtitle: const Text(
                  'Optionale KI-Schätzung, vor dem Speichern vollständig prüfen',
                ),
                onTap: () => Navigator.pop(ctx, 'text'),
              ),
              ListTile(
                leading: Icon(
                  Icons.qr_code_scanner,
                  color: Theme.of(ctx).colorScheme.primary,
                ),
                title: const Text('Barcode scannen'),
                subtitle: const Text(
                  'Produkt per Strichcode über den Server erkennen',
                ),
                onTap: () => Navigator.pop(ctx, 'scan'),
              ),
              ListTile(
                leading: Icon(
                  Icons.photo_camera,
                  color: Theme.of(ctx).colorScheme.primary,
                ),
                title: const Text('Foto vom Gericht'),
                subtitle: const Text('KI-Schätzung über deinen VRTX-Server'),
                onTap: () => Navigator.pop(ctx, 'foto'),
              ),
            ],
            ListTile(
              leading: Icon(
                Icons.search,
                color: Theme.of(ctx).colorScheme.primary,
              ),
              title: const Text('Suchen oder manuell'),
              subtitle: Text(
                ref.read(einstellungenProvider).authModus.istKonto
                    ? 'Lokale und Online-Lebensmittel, eigene Einträge'
                    : 'Lokale Suche und manuelle Eingabe, ohne Server',
              ),
              onTap: () => Navigator.pop(ctx, 'suche'),
            ),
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

  Future<void> _hinzufuegen({
    required String mahlzeit,
    required bool mitServer,
  }) async {
    final weg = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => VrtxBottomSheet(
        key: const Key('erfassen_mahlzeit_sheet'),
        titel: mahlzeitNamen[mahlzeit] ?? mahlzeit,
        untertitel: ymd(_datum),
        children: [
          if (mitServer) ...[
            ListTile(
              leading: Icon(
                Icons.text_fields,
                color: Theme.of(ctx).colorScheme.primary,
              ),
              title: const Text('Mahlzeit als Text beschreiben'),
              subtitle: const Text(
                'Optionale KI-Schätzung, vor dem Speichern vollständig prüfen',
              ),
              onTap: () => Navigator.pop(ctx, 'text'),
            ),
            ListTile(
              leading: Icon(
                Icons.qr_code_scanner,
                color: Theme.of(ctx).colorScheme.primary,
              ),
              title: const Text('Barcode scannen'),
              subtitle: const Text(
                'Produkt per Strichcode über den Server erkennen',
              ),
              onTap: () => Navigator.pop(ctx, 'scan'),
            ),
            ListTile(
              leading: Icon(
                Icons.photo_camera,
                color: Theme.of(ctx).colorScheme.primary,
              ),
              title: const Text('Foto vom Gericht'),
              subtitle: const Text('KI-Schätzung über deinen VRTX-Server'),
              onTap: () => Navigator.pop(ctx, 'foto'),
            ),
          ],
          ListTile(
            leading: Icon(
              Icons.search,
              color: Theme.of(ctx).colorScheme.primary,
            ),
            title: const Text('Suchen oder manuell'),
            subtitle: Text(
              mitServer
                  ? 'Lokale und Online-Lebensmittel, eigene Einträge'
                  : 'Lokale Suche und manuelle Eingabe, ohne Server',
            ),
            onTap: () => Navigator.pop(ctx, 'suche'),
          ),
        ],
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
                  child: Text(
                    name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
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
                child: Text(
                  'Noch keine Einträge.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            for (final e in eintraege)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                onTap: () => onEdit(e),
                title: Text(e.name),
                subtitle: Text(
                  '${e.kcal.round()} kcal${e.gramm != null ? ' · ${e.gramm!.toStringAsFixed(0)} g' : ''}\nE ${_wert(e.eiweiss)} g · KH ${_wert(e.kohlenhydrate)} g · F ${_wert(e.fett)} g · Ballaststoffe ${_wert(e.ballaststoffe)} g · Zucker ${_wert(e.zucker)} g · Salz ${_wert(e.salz)} g\n${ernaehrungQuellenLabel(e.quelle)}${e.kiKonfidenz != null ? ' · Konfidenz ${(e.kiKonfidenz! * 100).round()} %' : ''}${e.rezeptClientId != null ? ' · Rezept' : ''}',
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

class _MakroZeile extends StatelessWidget {
  final String label;
  final double ist;
  final double ziel;
  final Color farbe;

  const _MakroZeile({
    required this.label,
    required this.ist,
    required this.ziel,
    required this.farbe,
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
                style: Theme.of(context).textTheme.bodyMedium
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
              backgroundColor: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation(farbe),
            ),
          ),
        ],
      ),
    );
  }
}

class _KalorienRing extends StatelessWidget {
  final double gegessen;
  final double ziel;
  final double budget;

  const _KalorienRing({
    required this.gegessen,
    required this.ziel,
    required this.budget,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fortschritt = KalorienBudget(ziel: ziel, gegessen: gegessen).anteil;
    final ueber = budget < 0;
    return SizedBox(
      width: 168,
      height: 168,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(168, 168),
            painter: _RingPainter(
              fortschritt: fortschritt,
              farbe: ueber ? scheme.error : scheme.primary,
              track: scheme.surfaceContainerHighest,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${budget.abs().round()}',
                style: Theme.of(context).textTheme.displaySmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                ueber ? 'kcal über Ziel' : 'kcal übrig',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: ueber ? scheme.error : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'von ${ziel.round()} kcal Ziel',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fortschritt;
  final Color farbe;
  final Color track;

  _RingPainter({
    required this.fortschritt,
    required this.farbe,
    required this.track,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 13.0;
    final radius = (size.shortestSide - stroke) / 2;
    final mitte = Offset(size.width / 2, size.height / 2);
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    final progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = farbe;
    canvas.drawCircle(mitte, radius, trackPaint);
    if (fortschritt > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: mitte, radius: radius),
        -math.pi / 2,
        2 * math.pi * fortschritt,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter alt) =>
      alt.fortschritt != fortschritt ||
      alt.farbe != farbe ||
      alt.track != track;
}
