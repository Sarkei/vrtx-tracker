import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:clock/clock.dart';
import '../../core/util.dart';
import '../../data/api.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';
import '../common.dart';

/// Körperumfänge mit Tageseingabe, siebentägigem Verlauf und geführter
/// KFA-Foto-Schätzung über den Server.
class UmfaengeKarte extends ConsumerStatefulWidget {
  const UmfaengeKarte({super.key});

  @override
  ConsumerState<UmfaengeKarte> createState() => _UmfaengeKarteState();
}

class _UmfaengeKarteState extends ConsumerState<UmfaengeKarte> {
  final _felder = <String, TextEditingController>{};
  bool _laeuft = false;
  String? _meldung;

  static const _namen = {
    'bauchCm': 'Bauch',
    'brustCm': 'Brust',
    'bizepsCm': 'Bizeps',
    'oberschenkelCm': 'Oberschenkel',
    'wadeCm': 'Wade',
    'halsCm': 'Hals',
  };

  @override
  void initState() {
    super.initState();
    for (final schluessel in _namen.keys) {
      _felder[schluessel] = TextEditingController();
    }
  }

  @override
  void dispose() {
    for (final c in _felder.values) {
      c.dispose();
    }
    super.dispose();
  }

  double? _wert(String schluessel) =>
      double.tryParse(_felder[schluessel]!.text.trim().replaceFirst(',', '.'));

  Future<void> _speichern() async {
    setState(() {
      _laeuft = true;
      _meldung = null;
    });
    await umfangSpeichern(
      ref,
      tagYmd: ymd(clock.now()),
      bauchCm: _wert('bauchCm'),
      brustCm: _wert('brustCm'),
      bizepsCm: _wert('bizepsCm'),
      oberschenkelCm: _wert('oberschenkelCm'),
      wadeCm: _wert('wadeCm'),
      halsCm: _wert('halsCm'),
    );
    if (mounted) {
      setState(() {
        _laeuft = false;
        _meldung = 'Umfänge gespeichert.';
      });
    }
  }

  Future<void> _kfaFoto() async {
    final picker = ImagePicker();
    final aufnahme = await picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1536,
      maxHeight: 1536,
      imageQuality: 85,
    );
    if (aufnahme == null) return;
    setState(() => _meldung = 'Analysiere Foto…');
    final bytes = await aufnahme.readAsBytes();
    final e = ref.read(einstellungenProvider);
    final api = ref.read(apiClientProvider);
    try {
      final antwort = await api.kfaFoto(
        base64Encode(bytes),
        groesseCm: e.groesseCm > 0 ? e.groesseCm.round() : null,
        gewichtKg: e.gewichtKg > 0 ? e.gewichtKg : null,
        alter: e.alter > 0 ? e.alter : null,
        geschlecht: e.geschlecht.isEmpty ? null : e.geschlecht,
      );
      final kfa = (antwort['kfaProzent'] as num?)?.toDouble();
      final min = (antwort['bereichMin'] as num?)?.toDouble();
      final max = (antwort['bereichMax'] as num?)?.toDouble();
      final hinweis = antwort['hinweis'] as String?;
      if (kfa == null || kfa <= 0) {
        setState(() => _meldung = hinweis ?? 'Schätzung nicht möglich.');
        return;
      }
      await umfangSpeichern(ref, tagYmd: ymd(clock.now()), kfaProzent: kfa);
      if (!mounted) return;
      setState(() => _meldung = 'Geschätzt: ${kfa.toStringAsFixed(1)} % KFA (zwischen ${(min ?? kfa - 1.5).toStringAsFixed(1)} und ${(max ?? kfa + 1.5).toStringAsFixed(1)} %).');
    } on ApiException catch (e) {
      if (mounted) setState(() => _meldung = e.meldung);
    } on IOException catch (_) {
      if (mounted) setState(() => _meldung = 'Foto konnte nicht gelesen werden.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final heute = ref.watch(umfangHeuteProvider).value;
    final reihe = ref.watch(umfangReiheProvider).value ?? [];
    final textTheme = Theme.of(context).textTheme;
    if (heute != null && _felder['bauchCm']!.text.isEmpty) {
      _felder['bauchCm']!.text = _format(heute.bauchCm);
      _felder['brustCm']!.text = _format(heute.brustCm);
      _felder['bizepsCm']!.text = _format(heute.bizepsCm);
      _felder['oberschenkelCm']!.text = _format(heute.oberschenkelCm);
      _felder['wadeCm']!.text = _format(heute.wadeCm);
      _felder['halsCm']!.text = _format(heute.halsCm);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VrtxAbschnitt(
          'Körperumfänge',
          beschreibung: 'Bauch, Brust, Arme und Beine im Verlauf verfolgen.',
          trailing: TextButton.icon(
            onPressed: _kfaFoto,
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('KFA-Foto'),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (final schluessel in _namen.keys)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextField(
                      controller: _felder[schluessel],
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      decoration: InputDecoration(
                        labelText: '${_namen[schluessel]!} in cm',
                        isDense: true,
                      ),
                    ),
                  ),
                if (heute?.kfaProzent != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.monitor_weight_outlined),
                        const SizedBox(width: 8),
                        Text(
                          'KFA heute: ${heute!.kfaProzent!.toStringAsFixed(1)} %',
                          style: textTheme.bodyMedium?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                if (_meldung != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_meldung!, style: textTheme.bodyMedium),
                  ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _laeuft ? null : _speichern,
                    icon: _laeuft
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: const Text('Umfänge speichern'),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (reihe.length > 1) ...[
          const SizedBox(height: 8),
          _Verlauf(reihe: reihe.take(7).toList().reversed.toList()),
        ],
      ],
    );
  }

  static String _format(double? wert) =>
      wert == null ? '' : wert.toStringAsFixed(1);
}

class _Verlauf extends StatelessWidget {
  final List<KoerperUmfang> reihe;

  const _Verlauf({required this.reihe});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Verlauf', style: textTheme.titleSmall),
            const SizedBox(height: 8),
            for (var i = 0; i < reihe.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${reihe[i].tagYmd}: Bauch ${_v(reihe[i].bauchCm)}, Brust ${_v(reihe[i].brustCm)}, Bizeps ${_v(reihe[i].bizepsCm)}',
                  style: textTheme.bodySmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _v(double? wert) => wert == null ? '–' : wert.toStringAsFixed(1);
}
