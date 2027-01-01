import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:clock/clock.dart';

import '../../core/bildformat.dart';
import '../../core/util.dart';
import '../../data/api.dart';
import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';
import '../common.dart';

/// Körperumfänge mit einklappbarer Tageseingabe, Verlaufsdetails und
/// geführter KFA-Foto-Schätzung über den Server.
class UmfaengeKarte extends ConsumerStatefulWidget {
  const UmfaengeKarte({super.key});

  @override
  ConsumerState<UmfaengeKarte> createState() => _UmfaengeKarteState();
}

class _UmfaengeKarteState extends ConsumerState<UmfaengeKarte> {
  final _felder = <String, TextEditingController>{};
  bool _laeuft = false;
  bool _fotoLaeuft = false;
  bool _felderInitialisiert = false;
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
    for (final controller in _felder.values) {
      controller.dispose();
    }
    super.dispose();
  }

  double? _wert(String schluessel) =>
      double.tryParse(_felder[schluessel]!.text.trim().replaceFirst(',', '.'));

  Future<void> _speichern() async {
    final l10n = AppLocalizations.of(context);
    final werte = {
      'bauchCm': _wert('bauchCm'),
      'brustCm': _wert('brustCm'),
      'bizepsCm': _wert('bizepsCm'),
      'oberschenkelCm': _wert('oberschenkelCm'),
      'wadeCm': _wert('wadeCm'),
      'halsCm': _wert('halsCm'),
    };
    if (werte.values.every((wert) => wert == null)) {
      setState(() => _meldung = l10n.gesundheitUmfaengeMindestensEiner);
      return;
    }
    setState(() {
      _laeuft = true;
      _meldung = null;
    });
    try {
      await umfangSpeichern(
        ref,
        tagYmd: ymd(clock.now()),
        bauchCm: werte['bauchCm'],
        brustCm: werte['brustCm'],
        bizepsCm: werte['bizepsCm'],
        oberschenkelCm: werte['oberschenkelCm'],
        wadeCm: werte['wadeCm'],
        halsCm: werte['halsCm'],
      );
      if (mounted) {
        setState(() => _meldung = l10n.gesundheitUmfaengeGespeichert);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _meldung = l10n.gesundheitUmfaengeSpeichernFehler);
      }
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  Future<void> _kfaFoto() async {
    if (_fotoLaeuft) return;
    final l10n = AppLocalizations.of(context);
    final picker = ImagePicker();
    final aufnahme = await picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1536,
      maxHeight: 1536,
      imageQuality: 85,
    );
    if (aufnahme == null) return;
    setState(() {
      _fotoLaeuft = true;
      _meldung = l10n.gesundheitKfaFotoAnalysiere;
    });
    try {
      final bytes = await aufnahme.readAsBytes();
      final mimeType = mimeTypeFuerBild(bytes);
      if (mimeType == null) {
        throw const ApiException(
          ungueltigesBildFormatMeldung,
          0,
          'unsupported_image',
        );
      }
      final e = ref.read(einstellungenProvider);
      final api = ref.read(apiClientProvider);
      final antwort = await api.kfaFoto(
        base64Encode(bytes),
        groesseCm: e.groesseCm > 0 ? e.groesseCm.round() : null,
        gewichtKg: e.gewichtKg > 0 ? e.gewichtKg : null,
        alter: e.alter > 0 ? e.alter : null,
        geschlecht: e.geschlecht.isEmpty ? null : e.geschlecht,
        mimeType: mimeType,
      );
      final kfa = (antwort['kfaProzent'] as num?)?.toDouble();
      final min = (antwort['bereichMin'] as num?)?.toDouble();
      final max = (antwort['bereichMax'] as num?)?.toDouble();
      final hinweis = antwort['hinweis'] as String?;
      if (kfa == null || kfa <= 0) {
        if (mounted) {
          setState(
            () =>
                _meldung = hinweis ?? l10n.gesundheitKfaSchaetzungNichtMoeglich,
          );
        }
        return;
      }
      await umfangSpeichern(ref, tagYmd: ymd(clock.now()), kfaProzent: kfa);
      if (!mounted) return;
      setState(() {
        _meldung = l10n.gesundheitKfaGeschaetzt(
          _dezimal(kfa),
          _dezimal(min ?? kfa - 1.5),
          _dezimal(max ?? kfa + 1.5),
        );
      });
    } on ApiException catch (fehler) {
      if (mounted) setState(() => _meldung = fehler.meldung);
    } on IOException {
      if (mounted) {
        setState(() => _meldung = l10n.gesundheitKfaFotoNichtLesbar);
      }
    } finally {
      if (mounted) setState(() => _fotoLaeuft = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final heute = ref.watch(umfangHeuteProvider).valueOrNull;
    final reihe = ref.watch(umfangReiheProvider).valueOrNull ?? [];
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (!_felderInitialisiert && heute != null) {
      _felder['bauchCm']!.text = _format(heute.bauchCm);
      _felder['brustCm']!.text = _format(heute.brustCm);
      _felder['bizepsCm']!.text = _format(heute.bizepsCm);
      _felder['oberschenkelCm']!.text = _format(heute.oberschenkelCm);
      _felder['wadeCm']!.text = _format(heute.wadeCm);
      _felder['halsCm']!.text = _format(heute.halsCm);
      _felderInitialisiert = true;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            key: const Key('umfaenge_expansion'),
            leading: const Icon(Icons.straighten_outlined),
            title: Text(l10n.gesundheitKoerperumfaenge),
            subtitle: Text(_zusammenfassung(heute)),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final breit = constraints.maxWidth >= 560;
                        final feldBreite = breit
                            ? (constraints.maxWidth - 12) / 2
                            : constraints.maxWidth;
                        return Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            for (final schluessel in _namen.keys)
                              SizedBox(
                                width: feldBreite,
                                child: TextField(
                                  controller: _felder[schluessel],
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText: l10n.gesundheitUmfangInCm(
                                      _namen[schluessel]!,
                                    ),
                                    isDense: true,
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    if (heute?.kfaProzent != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        l10n.gesundheitKfaHeuteWert(
                          _dezimal(heute!.kfaProzent!),
                        ),
                        style: textTheme.bodyMedium?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      l10n.gesundheitKfaFotoHinweis,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (_meldung != null) ...[
                      const SizedBox(height: 12),
                      Text(_meldung!, style: textTheme.bodyMedium),
                    ],
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        FilledButton.icon(
                          onPressed: _laeuft || _fotoLaeuft ? null : _speichern,
                          icon: _laeuft
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.save_outlined),
                          label: Text(l10n.gesundheitUmfaengeSpeichern),
                        ),
                        OutlinedButton.icon(
                          onPressed: _fotoLaeuft || _laeuft ? null : _kfaFoto,
                          icon: _fotoLaeuft
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.photo_camera_outlined),
                          label: Text(l10n.gesundheitKfaFoto),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (reihe.isNotEmpty) ...[
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              key: const Key('umfaenge_verlauf'),
              leading: const Icon(Icons.insights_outlined),
              title: Text(l10n.gesundheitUmfaengeVerlaufDetails),
              subtitle: Text(
                reihe.length == 1
                    ? l10n.gesundheitUmfaengeEintragSingular(reihe.length)
                    : l10n.gesundheitUmfaengeEintraegePlural(reihe.length),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _verlaufAnzeigen(context, reihe),
            ),
          ),
        ],
      ],
    );
  }

  static String _zusammenfassung(KoerperUmfang? heute) {
    if (heute == null) return 'Umfänge und KFA für heute erfassen';
    final werte = _messungen(heute);
    return werte.isEmpty
        ? 'Heute noch keine Umfänge erfasst'
        : werte.join(', ');
  }

  static List<String> _messungen(KoerperUmfang tag) => [
    if (tag.bauchCm != null) 'Bauch ${_dezimal(tag.bauchCm!)} cm',
    if (tag.brustCm != null) 'Brust ${_dezimal(tag.brustCm!)} cm',
    if (tag.bizepsCm != null) 'Bizeps ${_dezimal(tag.bizepsCm!)} cm',
    if (tag.oberschenkelCm != null)
      'Oberschenkel ${_dezimal(tag.oberschenkelCm!)} cm',
    if (tag.wadeCm != null) 'Wade ${_dezimal(tag.wadeCm!)} cm',
    if (tag.halsCm != null) 'Hals ${_dezimal(tag.halsCm!)} cm',
    if (tag.kfaProzent != null) 'KFA ${_dezimal(tag.kfaProzent!)} %',
  ];

  static Future<void> _verlaufAnzeigen(
    BuildContext context,
    List<KoerperUmfang> reihe,
  ) {
    final l10n = AppLocalizations.of(context);
    return vrtxDetailsAnzeigen(
      context,
      titel: l10n.gesundheitUmfaengeVerlaufTitel,
      untertitel: l10n.gesundheitUmfaengeVerlaufBeschreibung,
      eintraege: [
        for (final tag in reihe.reversed)
          VrtxDetailEintrag(
            _datum(tag.tagYmd),
            _messungen(tag).isEmpty
                ? l10n.gesundheitUmfaengeKeineMesswerte
                : _messungen(tag).join('\n'),
          ),
      ],
    );
  }

  static String _format(double? wert) =>
      wert == null ? '' : wert.toStringAsFixed(1);

  static String _dezimal(double wert) =>
      wert.toStringAsFixed(1).replaceAll('.', ',');

  static String _datum(String wert) {
    final datum = datumKurz(wert) ?? wert;
    final teile = datum.split('-');
    return teile.length == 3 ? '${teile[2]}.${teile[1]}.${teile[0]}' : datum;
  }
}
