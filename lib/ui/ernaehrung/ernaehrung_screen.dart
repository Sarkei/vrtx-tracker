import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';
import 'hinzufuegen_screen.dart';

/// Ernährungstagebuch: Kalorien- und Makrobilanz des Tages, Mahlzeiten mit
/// Einträgen, drei Wege zum Erfassen (Barcode-Scan, Foto, Suche/Manuell)
/// und Schnellerfassung für Gewicht und Wasser.
class ErnaehrungScreen extends ConsumerWidget {
  const ErnaehrungScreen({super.key});

  @override
  Widget build(BuildContext context, ref) {
    final heute = DateTime.now();
    final tage = ref.watch(tagebuchProvider(ymd(heute)));
    final einst = ref.watch(einstellungenProvider);
    final gesundheit = ref.watch(gesundheitHeuteProvider);

    final eintraege = tage.valueOrNull ?? const <DiaryEntry>[];
    final gegessen = eintraege.fold<double>(0, (s, e) => s + e.kcal);
    final eiweiss = eintraege.fold<double>(0, (s, e) => s + (e.eiweiss ?? 0));
    final kh = eintraege.fold<double>(0, (s, e) => s + (e.kohlenhydrate ?? 0));
    final fett = eintraege.fold<double>(0, (s, e) => s + (e.fett ?? 0));
    final verbrannt = (gesundheit.valueOrNull?.kcalAktiv ?? 0).toDouble();
    final ziel = einst.kalorienZiel.toDouble();
    final budget = ziel + verbrannt - gegessen;

    return Scaffold(
      appBar: AppBar(title: const Text('Ernährung')),
      floatingActionButton: FloatingActionButton(
        backgroundColor: VrtxFarben.akzent,
        foregroundColor: Colors.white,
        onPressed: () => _hinzufuegen(context, ref),
        tooltip: 'Eintrag hinzufügen',
        child: const Icon(Icons.add),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Kalorien',
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              )),
                      Text(
                        '${gegessen.round()} / ${(ziel + verbrannt).round()}',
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
                      value: (ziel + verbrannt) > 0
                          ? (gegessen / (ziel + verbrannt)).clamp(0.0, 1.0)
                          : 0.0,
                      minHeight: 10,
                      backgroundColor:
                          Theme.of(context).colorScheme.surfaceContainerHighest,
                      valueColor: const AlwaysStoppedAnimation(VrtxFarben.akzent),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'E ${eiweiss.round()} g · K ${kh.round()} g · F ${fett.round()} g'
                    ' · ${budget >= 0 ? '${budget.round()} übrig' : '${(-budget).round()} drüber'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (final mahlzeit in mahlzeiten)
            _MahlzeitSektion(
              mahlzeit: mahlzeit,
              eintraege: eintraege.where((e) => e.mahlzeit == mahlzeit).toList(),
            ),
          const SizedBox(height: 12),
          _KoerperSchnellerfassung(),
        ],
      ),
    );
  }

  Future<void> _hinzufuegen(BuildContext context, WidgetRef ref) async {
    final weg = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.qr_code_scanner, color: VrtxFarben.akzent),
              title: const Text('Barcode scannen'),
              subtitle: const Text('Produkt per Strichcode erkennen'),
              onTap: () => Navigator.pop(ctx, 'scan'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera, color: VrtxFarben.akzent),
              title: const Text('Foto vom Gericht'),
              subtitle: const Text('Künstliche Intelligenz schätzt Portion und Nährwerte'),
              onTap: () => Navigator.pop(ctx, 'foto'),
            ),
            ListTile(
              leading: const Icon(Icons.search, color: VrtxFarben.akzent),
              title: const Text('Suchen oder manuell'),
              subtitle: const Text('Datenbank, eigene Lebensmittel, freie Eingabe'),
              onTap: () => Navigator.pop(ctx, 'suche'),
            ),
          ],
        ),
      ),
    );
    if (weg == null || !context.mounted) return;
    if (context.mounted) {
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => HinzufuegenScreen(weg: weg, mahlzeit: 'mittag'),
      ));
    }
  }
}

class _MahlzeitSektion extends ConsumerWidget {
  final String mahlzeit;
  final List<DiaryEntry> eintraege;
  const _MahlzeitSektion({required this.mahlzeit, required this.eintraege});

  @override
  Widget build(BuildContext context, ref) {
    final kcal = eintraege.fold<double>(0, (s, e) => s + e.kcal);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(mahlzeitNamen[mahlzeit] ?? mahlzeit,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        )),
                if (kcal > 0)
                  Text('${kcal.round()} kcal', style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
            if (eintraege.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('Keine Einträge.',
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            for (final e in eintraege)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(e.name),
                subtitle: Text(
                    '${e.kcal.round()} kcal'
                    '${e.gramm != null ? ' · ${e.gramm!.toStringAsFixed(0)} g' : ''}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () async {
                    final db = ref.read(dbProvider);
                    await (db.delete(db.diaryEntries)..where((t) => t.id.equals(e.id))).go();
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _KoerperSchnellerfassung extends ConsumerStatefulWidget {
  @override
  ConsumerState<_KoerperSchnellerfassung> createState() =>
      _KoerperSchnellerfassungState();
}

class _KoerperSchnellerfassungState extends ConsumerState<_KoerperSchnellerfassung> {
  final _gewicht = TextEditingController();
  final _wasser = TextEditingController();

  @override
  void dispose() {
    _gewicht.dispose();
    _wasser.dispose();
    super.dispose();
  }

  Future<void> _speichern() async {
    final db = ref.read(dbProvider);
    final heute = ymd(DateTime.now());
    final g = double.tryParse(_gewicht.text.replaceFirst(',', '.'));
    final w = int.tryParse(_wasser.text);
    if (g == null && w == null) return;
    await db.koerperSpeichern(KoerperLogsCompanion.insert(
      tagYmd: heute,
      gewichtKg: Value(g),
      wasserMl: Value(w),
      updatedAt: DateTime.now(),
    ));
    _gewicht.clear();
    _wasser.clear();
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Gespeichert.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Körper', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _gewicht,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Gewicht kg'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _wasser,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Wasser ml'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _speichern,
                  icon: const Icon(Icons.check),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
