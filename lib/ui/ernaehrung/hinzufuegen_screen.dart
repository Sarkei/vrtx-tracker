import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';

/// Erfassung eines Lebensmittels über drei Wege: Barcode-Scan (Kamera,
/// Android), Foto des Gerichts (Vision-Analyse über den Server) und Suche
/// (Server-Datenbank mit OpenFoodFacts plus eigene Lebensmittel, freie
/// manuelle Eingabe). Ergebnis ist immer ein Tagebucheintrag.
class HinzufuegenScreen extends ConsumerStatefulWidget {
  final String weg; // 'scan' | 'foto' | 'suche'
  final String mahlzeit;
  const HinzufuegenScreen({super.key, required this.weg, required this.mahlzeit});

  @override
  ConsumerState<HinzufuegenScreen> createState() => _HinzufuegenScreenState();
}

class _HinzufuegenScreenState extends ConsumerState<HinzufuegenScreen> {
  final _suche = TextEditingController();
  List<Map<String, dynamic>> _ergebnisse = [];
  bool _laedt = false;
  String? _fehler;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (widget.weg) {
          'scan' => 'Barcode scannen',
          'foto' => 'Foto vom Gericht',
          _ => 'Lebensmittel suchen',
        }),
      ),
      body: switch (widget.weg) {
        'scan' => _scanAnsicht(),
        'foto' => _fotoAnsicht(),
        _ => _sucheAnsicht(),
      },
    );
  }

  /* ------------------------------------------------------------ Scan */

  Widget _scanAnsicht() {
    if (Platform.isWindows) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
              'Die Kamera- Erkennung ist auf Android verfügbar. Auf Windows bitte die Suche mit Barcodenummer verwenden.'),
        ),
      );
    }
    return MobileScanner(
      onDetect: (barcode) {
        final code = barcode.barcodes.firstOrNull?.rawValue;
        if (code == null || _laedt) return;
        _barcodeSuchen(code);
      },
    );
  }

  Future<void> _barcodeSuchen(String code) async {
    setState(() => _laedt = true);
    final api = ref.read(apiClientProvider);
    try {
      final antwort = await api.barcode(code);
      if (!mounted) return;
      await _portionFragen(
        name: (antwort['lebensmittel'] as Map?)?['name'] as String? ?? 'Produkt',
        kcal100: _d((antwort['lebensmittel'] as Map?)?['kcal100']),
        eiweiss100: _d((antwort['lebensmittel'] as Map?)?['eiweiss100']),
        kh100: _d((antwort['lebensmittel'] as Map?)?['kohlen100']),
        fett100: _d((antwort['lebensmittel'] as Map?)?['fett100']),
        standardGramm: _d((antwort['lebensmittel'] as Map?)?['portionG']) ?? 100,
      );
    } catch (e) {
      if (mounted) setState(() => _fehler = e.toString());
    } finally {
      if (mounted) setState(() => _laedt = false);
    }
  }

  /* ------------------------------------------------------------ Foto */

  bool _fotoLaeuft = false;
  List<Map<String, dynamic>> _gerichte = [];
  String? _hinweis;

  Widget _fotoAnsicht() {
    if (_gerichte.isNotEmpty) {
      return _gerichteListe();
    }
    return Center(
      child: _fotoLaeuft
          ? const CircularProgressIndicator()
          : Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Foto vom Gericht aufnehmen oder auswählen.'),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _fotoMachen,
                    icon: const Icon(Icons.photo_camera),
                    label: const Text('Foto aufnehmen'),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    onPressed: () => _fotoMachen(galerie: true),
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Aus Galerie'),
                  ),
                ],
              ),
            ),
    );
  }

  Future<void> _fotoMachen({bool galerie = false}) async {
    final picker = ImagePicker();
    setState(() => _fotoLaeuft = true);
    try {
      final datei = await picker.pickImage(
        source: galerie ? ImageSource.gallery : ImageSource.camera,
        maxWidth: 1280,
        imageQuality: 80,
      );
      if (datei == null) return;
      final bytes = await datei.readAsBytes();
      final api = ref.read(apiClientProvider);
      final antwort = await api.foto(base64Encode(bytes));
      if (!mounted) return;
      setState(() {
        _gerichte = ((antwort['gerichte'] as List?) ?? [])
            .map((g) => Map<String, dynamic>.from(g as Map))
            .toList();
        _hinweis = antwort['hinweis'] as String?;
      });
    } catch (e) {
      setState(() => _fehler = e.toString());
    } finally {
      if (mounted) setState(() => _fotoLaeuft = false);
    }
  }

  Widget _gerichteListe() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_hinweis != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_hinweis!),
            ),
          ),
        for (final g in _gerichte)
          Card(
            child: ListTile(
              title: Text(g['name'] as String? ?? 'Gericht'),
              subtitle: Text(
                  '${_d(g['menge_g'])?.toStringAsFixed(0) ?? '?'} g · '
                  '${_d(g['kcal'])?.toStringAsFixed(0) ?? '?'} kcal'),
              trailing: FilledButton(
                onPressed: () => _eintragEinfuegen(
                  name: g['name'] as String? ?? 'Gericht',
                  gramm: _d(g['menge_g']) ?? 0,
                  kcal: _d(g['kcal']) ?? 0,
                  eiweiss: _d(g['eiweiss_g']),
                  kh: _d(g['kohlenhydrate_g']),
                  fett: _d(g['fett_g']),
                ),
                child: const Text('Hinzufügen'),
              ),
            ),
          ),
      ],
    );
  }

  /* ----------------------------------------------------------- Suche */

  Widget _sucheAnsicht() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _suche,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _suchen(),
                  decoration: InputDecoration(
                    hintText: 'Lebensmittel oder Barcodenummer',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.search),
                      onPressed: _suchen,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _manuellDialog,
                child: const Text('Manuell'),
              ),
            ],
          ),
        ),
        if (_fehler != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(_fehler!, style: const TextStyle(color: Colors.orange)),
          ),
        if (_laedt) const CircularProgressIndicator(),
        Expanded(
          child: ListView(
            children: [
              for (final e in _ergebnisse)
                ListTile(
                  leading: Icon(
                    e['quelle'] == 'eigene' ? Icons.bookmark : Icons.public,
                    color: VrtxFarben.akzent,
                  ),
                  title: Text(e['name'] as String? ?? ''),
                  subtitle: Text(
                      '${_d(e['kcal100'])?.toStringAsFixed(0) ?? '?'} kcal je 100 g'
                      '${e['marke'] != null ? ' · ${e['marke']}' : ''}'),
                  onTap: () => _portionFragen(
                    name: e['name'] as String? ?? 'Lebensmittel',
                    kcal100: _d(e['kcal100']),
                    eiweiss100: _d(e['eiweiss100']),
                    kh100: _d(e['kohlen100']),
                    fett100: _d(e['fett100']),
                    standardGramm: _d(e['portionG']) ?? 100,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _suchen() async {
    final begriff = _suche.text.trim();
    if (begriff.length < 2) return;
    setState(() => _laedt = true);
    final api = ref.read(apiClientProvider);
    try {
      if (RegExp(r'^\d{6,14}$').hasMatch(begriff)) {
        final antwort = await api.barcode(begriff);
        final lm = antwort['lebensmittel'] as Map?;
        setState(() => _ergebnisse = [
              Map<String, dynamic>.from(lm as Map)
                ..['quelle'] = antwort['quelle'] ?? 'off',
            ]);
      } else {
        final antwort = await api.suche(begriff);
        final eigene = ((antwort['eigene'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map)
              ..['quelle'] = 'eigene'
              ..['eiweiss100'] = e['eiweiss100']
              ..['kohlen100'] = e['kohlen100']
              ..['fett100'] = e['fett100']
              ..['portionG'] = e['portion_g'])
            .toList();
        final off = ((antwort['off'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map)..['quelle'] = 'off')
            .toList();
        setState(() => _ergebnisse = [...eigene, ...off]);
      }
    } catch (e) {
      setState(() => _fehler = e.toString());
    } finally {
      if (mounted) setState(() => _laedt = false);
    }
  }

  /* --------------------------------------------------- Gemeinsames */

  Future<void> _portionFragen({
    required String name,
    required double? kcal100,
    double? eiweiss100,
    double? kh100,
    double? fett100,
    double standardGramm = 100,
  }) async {
    final gramm = TextEditingController(text: standardGramm.toStringAsFixed(0));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(name),
        content: TextField(
          controller: gramm,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Menge in Gramm'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hinzufügen')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final g = double.tryParse(gramm.text.replaceFirst(',', '.')) ?? standardGramm;
    await _eintragEinfuegen(
      name: name,
      gramm: g,
      kcal: (kcal100 ?? 0) * g / 100,
      eiweiss: eiweiss100 != null ? eiweiss100 * g / 100 : null,
      kh: kh100 != null ? kh100 * g / 100 : null,
      fett: fett100 != null ? fett100 * g / 100 : null,
    );
  }

  Future<void> _manuellDialog() async {
    final name = TextEditingController();
    final kcal100 = TextEditingController();
    final eiweiss = TextEditingController();
    final kh = TextEditingController();
    final fett = TextEditingController();
    final gramm = TextEditingController(text: '100');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Manuell erfassen'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextField(controller: kcal100, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'kcal/100g'))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: gramm, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Gramm'))),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextField(controller: eiweiss, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Eiweiß g'))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: kh, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Kohlenh. g'))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: fett, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Fett g'))),
            ]),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hinzufügen')),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    final g = double.tryParse(gramm.text.replaceFirst(',', '.')) ?? 100;
    final k100 = double.tryParse(kcal100.text.replaceFirst(',', '.')) ?? 0;
    await _eintragEinfuegen(
      name: name.text.trim(),
      gramm: g,
      kcal: k100 * g / 100,
      eiweiss: (double.tryParse(eiweiss.text.replaceFirst(',', '.')) ?? 0) * g / 100,
      kh: (double.tryParse(kh.text.replaceFirst(',', '.')) ?? 0) * g / 100,
      fett: (double.tryParse(fett.text.replaceFirst(',', '.')) ?? 0) * g / 100,
    );
  }

  Future<void> _eintragEinfuegen({
    required String name,
    required double gramm,
    required double kcal,
    double? eiweiss,
    double? kh,
    double? fett,
  }) async {
    final db = ref.read(dbProvider);
    await db.into(db.diaryEntries).insert(DiaryEntriesCompanion.insert(
          clientId: 'e-${DateTime.now().millisecondsSinceEpoch}-${DateTime.now().microsecondsSinceEpoch % 100000}',
          tagYmd: ymd(DateTime.now()),
          mahlzeit: widget.mahlzeit,
          name: name,
          gramm: Value(gramm),
          kcal: kcal,
          eiweiss: Value(eiweiss),
          kohlenhydrate: Value(kh),
          fett: Value(fett),
        ));
    await pushUngesichert(ref);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Eintrag hinzugefügt.')));
      Navigator.of(context).pop(true);
    }
  }

  double? _d(Object? v) =>
      v == null ? null : (v is num ? v.toDouble() : num.tryParse('$v')?.toDouble());
}
