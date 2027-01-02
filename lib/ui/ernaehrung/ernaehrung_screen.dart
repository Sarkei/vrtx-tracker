import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';

import '../../core/ernaehrung_entwurf.dart';
import '../../core/kalorien_block.dart';
import '../../core/makro.dart';
import '../../core/util.dart';
import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../../state/schema21_providers.dart';
import '../../state/settings.dart';
import '../common.dart';
import '../common/stille_aktualisierung.dart';
import '../einstellungen/einstellungen_action.dart';
import '../widgets/kalorien_ring.dart';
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
    final l10n = AppLocalizations.of(context);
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
    final block = kalorienBlockAufloesen(garminTag);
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
            const StilleAktualisierungTrigger(),
            VrtxSeitenKopf(
              titel: AppLocalizations.of(context).navErnaehrung,
              beschreibung: l10n.ernaehrungTagebuchBeschreibung,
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
                            l10n.ernaehrungTagesuebersicht,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    KalorienRingKarte(
                      block: block,
                      eiweissG: eiweiss,
                      kohlenhydrateG: kh,
                      fettG: fett,
                      ziele: ziele,
                      makrosAnzeigen: false,
                      onMahlzeit: _erfassenZentral,
                    ),
                    const SizedBox(height: 16),
                    _MakroZeile(
                      label: l10n.ernaehrungEiweiss,
                      ist: eiweiss,
                      ziel: ziele.eiweissG.toDouble(),
                      farbe: Theme.of(context).colorScheme.primary,
                    ),
                    _MakroZeile(
                      label: l10n.ernaehrungKohlenhydrate,
                      ist: kh,
                      ziel: ziele.kohlenhydrateG.toDouble(),
                      farbe: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFFFFB74D)
                          : const Color(0xFF9A6A00),
                    ),
                    _MakroZeile(
                      label: l10n.ernaehrungFett,
                      ist: fett,
                      ziel: ziele.fettG.toDouble(),
                      farbe: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF9FB4F0)
                          : const Color(0xFF4C6BC0),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.ernaehrungMikroZeile(ballaststoffe.round(), zucker.round(), salz.toStringAsFixed(1)),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.ernaehrungStilZeile(
                        einst.makroStyle.name,
                        einst.makroStyle.tagabhaengig
                            ? (trainingstag
                                  ? l10n.ernaehrungStilTrainingstag
                                  : l10n.ernaehrungStilRuhetag)
                            : '',
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            MahlzeitenVorlagenBereich(datum: _datum),
            TagesvorlagenBereich(datum: _datum, eintraege: eintraege),
            VrtxAbschnitt(
              l10n.ernaehrungMahlzeiten,
              beschreibung: l10n.ernaehrungMahlzeitenBeschreibung,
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
        builder: (context, setSheet) => VrtxBottomSheet(
          key: const Key('erfassen_zentral_sheet'),
          titel: AppLocalizations.of(context).ernaehrungEssenErfassen,
          kopfExtra: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in mahlzeiten)
                ChoiceChip(
                  label: Text(mahlzeitNamen[m] ?? m),
                  selected: m == mahlzeit,
                  onSelected: (_) => setSheet(() => mahlzeit = m),
                ),
            ],
          ),
          children: [
            if (ref.read(einstellungenProvider).authModus.istKonto) ...[
              ListTile(
                leading: Icon(
                  Icons.text_fields,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(AppLocalizations.of(context).ernaehrungMahlzeitAlsTextBeschreiben),
                subtitle: Text(AppLocalizations.of(context).ernaehrungKiSchaetzungPruefenHinweis),
                onTap: () => Navigator.pop(context, 'text'),
              ),
              ListTile(
                leading: Icon(
                  Icons.qr_code_scanner,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(AppLocalizations.of(context).ernaehrungBarcodeScannen),
                subtitle: Text(AppLocalizations.of(context).ernaehrungBarcodeServerHinweis),
                onTap: () => Navigator.pop(context, 'scan'),
              ),
              ListTile(
                leading: Icon(
                  Icons.photo_camera,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(AppLocalizations.of(context).ernaehrungFotoVomGericht),
                subtitle: Text(AppLocalizations.of(context).ernaehrungKiSchaetzungServerHinweis),
                onTap: () => Navigator.pop(context, 'foto'),
              ),
            ],
            ListTile(
              leading: Icon(
                Icons.search,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(AppLocalizations.of(context).ernaehrungSuchenOderManuell),
              subtitle: Text(
                ref.read(einstellungenProvider).authModus.istKonto
                    ? AppLocalizations.of(context).ernaehrungSucheOnlineHinweis
                    : AppLocalizations.of(context).ernaehrungSucheOfflineHinweis,
              ),
              onTap: () => Navigator.pop(context, 'suche'),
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
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => VrtxBottomSheet(
          key: const Key('erfassen_mahlzeit_sheet'),
          titel: AppLocalizations.of(context).ernaehrungMahlzeitHinzufuegen(mahlzeit),
          children: [
            if (mitServer) ...[
              ListTile(
                leading: Icon(
                  Icons.text_fields,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(AppLocalizations.of(context).ernaehrungMahlzeitAlsTextBeschreiben),
                subtitle: Text(AppLocalizations.of(context).ernaehrungKiSchaetzungPruefenHinweis),
                onTap: () => Navigator.pop(context, 'text'),
              ),
              ListTile(
                leading: Icon(
                  Icons.qr_code_scanner,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(AppLocalizations.of(context).ernaehrungBarcodeScannen),
                subtitle: Text(AppLocalizations.of(context).ernaehrungBarcodeServerHinweis),
                onTap: () => Navigator.pop(context, 'scan'),
              ),
              ListTile(
                leading: Icon(
                  Icons.photo_camera,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(AppLocalizations.of(context).ernaehrungFotoVomGericht),
                subtitle: Text(AppLocalizations.of(context).ernaehrungKiSchaetzungServerHinweis),
                onTap: () => Navigator.pop(context, 'foto'),
              ),
            ],
            ListTile(
              leading: Icon(
                Icons.search,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(AppLocalizations.of(context).ernaehrungSuchenOderManuell),
              subtitle: Text(
                mitServer
                    ? AppLocalizations.of(context).ernaehrungSucheOnlineHinweis
                    : AppLocalizations.of(context).ernaehrungSucheOfflineHinweis,
              ),
              onTap: () => Navigator.pop(context, 'suche'),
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
    final l10n = AppLocalizations.of(context);
    final kcal = eintraege.fold<double>(0, (summe, e) => summe + e.kcal);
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
                  tooltip: l10n.ernaehrungAlsVorlageSpeichern,
                  onPressed: onSaveTemplate,
                  icon: const Icon(Icons.bookmark_add_outlined),
                ),
                IconButton(
                  tooltip: l10n.ernaehrungMahlzeitHinzufuegen(name),
                  onPressed: onAdd,
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            if (eintraege.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  l10n.ernaehrungNochKeineEintraege,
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
                  l10n.ernaehrungEintragDetails(
                    e.kcal.round(),
                    e.gramm != null
                        ? l10n.ernaehrungGrammAnhang(
                            e.gramm!.toStringAsFixed(0),
                          )
                        : '',
                    _wert(e.eiweiss),
                    _wert(e.kohlenhydrate),
                    _wert(e.fett),
                    _wert(e.ballaststoffe),
                    _wert(e.zucker),
                    _wert(e.salz),
                    ernaehrungQuellenLabel(e.quelle),
                    e.kiKonfidenz != null
                        ? l10n.ernaehrungKonfidenzAnhang(
                            (e.kiKonfidenz! * 100).round(),
                          )
                        : '',
                    e.rezeptClientId != null
                        ? l10n.ernaehrungRezeptAnhang
                        : '',
                  ),
                ),
                isThreeLine: true,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n.ernaehrungEintragBearbeitenVerschieben(e.name),
                      onPressed: () => onEdit(e),
                      icon: const Icon(Icons.edit_outlined, size: 20),
                    ),
                    IconButton(
                      tooltip: l10n.ernaehrungEintragLoeschenTooltip(e.name),
                      onPressed: () => onDelete(e),
                      icon: const Icon(Icons.delete_outline, size: 20),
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
                AppLocalizations.of(context).ernaehrungGrammIstZiel(ist.round(), ziel.round()),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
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

