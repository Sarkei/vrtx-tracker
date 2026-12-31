import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/bildformat.dart';
import '../../data/api.dart';
import '../../services/ernaehrung_ki_dienst.dart';
import '../../state/settings.dart';
import '../common.dart';

class RezeptKiDialog extends ConsumerStatefulWidget {
  final ImagePicker? imagePicker;

  const RezeptKiDialog({super.key, this.imagePicker});

  @override
  ConsumerState<RezeptKiDialog> createState() => _RezeptKiDialogState();
}

class _RezeptKiDialogState extends ConsumerState<RezeptKiDialog> {
  final _text = TextEditingController();
  final _barcodes = TextEditingController();
  final _suche = TextEditingController();
  final Set<int> _ausgewaehlt = {};
  List<Map<String, dynamic>> _treffer = [];
  String? _bildBase64;
  String? _mimeType;
  String? _bildName;
  String? _fehler;
  bool _laedt = false;

  @override
  void dispose() {
    _text.dispose();
    _barcodes.dispose();
    _suche.dispose();
    super.dispose();
  }

  Future<void> _suchen() async {
    final begriff = _suche.text.trim();
    if (begriff.length < 2 || _laedt) return;
    setState(() {
      _laedt = true;
      _fehler = null;
    });
    try {
      final antwort = await ref.read(apiClientProvider).suche(begriff);
      final eigene = ((antwort['eigene'] as List?) ?? []).map(
        (e) => Map<String, dynamic>.from(e as Map)
          ..['portionG'] = e['portion_g']
          ..['quelle'] = 'eigene',
      );
      final off = ((antwort['off'] as List?) ?? []).map(
        (e) => Map<String, dynamic>.from(e as Map)..['quelle'] = 'off',
      );
      if (!mounted) return;
      setState(() {
        _treffer = [...eigene, ...off];
        _ausgewaehlt.clear();
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _fehler = e.meldung);
    } finally {
      if (mounted) setState(() => _laedt = false);
    }
  }

  Future<void> _foto() async {
    final picker = widget.imagePicker ?? ImagePicker();
    final datei = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 80,
    );
    if (datei == null) return;
    final bytes = await datei.readAsBytes();
    final mimeType = mimeTypeFuerBild(bytes);
    if (mimeType == null) {
      setState(() => _fehler = ungueltigesBildFormatMeldung);
      return;
    }
    setState(() {
      _bildBase64 = base64Encode(bytes);
      _mimeType = mimeType;
      _bildName = datei.name;
      _fehler = null;
    });
  }

  Future<void> _generieren() async {
    if (_laedt) return;
    final barcodes = _barcodes.text
        .split(RegExp(r'[^0-9]+'))
        .map((wert) => wert.trim())
        .where((wert) => RegExp(r'^\d{6,14}$').hasMatch(wert))
        .toSet()
        .toList();
    if (_text.text.trim().isEmpty &&
        barcodes.isEmpty &&
        _ausgewaehlt.isEmpty &&
        _bildBase64 == null) {
      setState(
        () => _fehler = 'Bitte Text, Barcode, OFF-Treffer oder Foto angeben.',
      );
      return;
    }
    setState(() {
      _laedt = true;
      _fehler = null;
    });
    try {
      final ergebnis = await ref
          .read(ernaehrungKiDienstProvider)
          .rezept(
            text: _text.text.trim().isEmpty ? null : _text.text.trim(),
            suchtreffer: [for (final index in _ausgewaehlt) _treffer[index]],
            barcodes: barcodes,
            bildBase64: _bildBase64,
            mimeType: _mimeType,
          );
      if (mounted) Navigator.pop(context, ergebnis);
    } on ApiException catch (e) {
      if (mounted) setState(() => _fehler = e.meldung);
    } catch (_) {
      if (mounted) {
        setState(
          () => _fehler = 'Der Rezeptvorschlag ist derzeit nicht verfügbar.',
        );
      }
    } finally {
      if (mounted) setState(() => _laedt = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return VrtxAlertDialog(
      title: const Text('Rezept mit KI vorschlagen'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 700),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const VrtxStatusBand(
                art: VrtxStatusArt.info,
                text: 'Optionale KI auf deinem Server. Alle Vorschläge sind unsicher und werden vor dem Speichern vollständig bearbeitet.',
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('rezept_ki_text'),
                controller: _text,
                minLines: 3,
                maxLines: 6,
                maxLength: 4000,
                decoration: const InputDecoration(
                  labelText: 'Welches Rezept soll erstellt werden?',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('rezept_ki_barcodes'),
                controller: _barcodes,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Barcodes, optional durch Komma getrennt',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _suche,
                      decoration: const InputDecoration(
                        labelText: 'OpenFoodFacts oder eigene Lebensmittel',
                      ),
                      onSubmitted: (_) => _suchen(),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Lebensmittel suchen',
                    onPressed: _laedt ? null : _suchen,
                    icon: const Icon(Icons.search),
                  ),
                ],
              ),
              if (_treffer.isNotEmpty)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (var index = 0; index < _treffer.length; index++)
                        CheckboxListTile(
                          value: _ausgewaehlt.contains(index),
                          onChanged: (wert) => setState(() {
                            if (wert == true) {
                              _ausgewaehlt.add(index);
                            } else {
                              _ausgewaehlt.remove(index);
                            }
                          }),
                          title: Text(
                            _treffer[index]['name']?.toString() ?? '',
                          ),
                          subtitle: Text(
                            '${_treffer[index]['kcal100'] ?? '?'} kcal/100 g · ${_treffer[index]['quelle']}',
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _laedt ? null : _foto,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(_bildName ?? 'Foto als Kontext hinzufügen'),
              ),
              if (_fehler != null) ...[
                const SizedBox(height: 8),
                VrtxStatusBand(art: VrtxStatusArt.fehler, text: _fehler!),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _laedt ? null : () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton.icon(
          onPressed: _laedt ? null : _generieren,
          icon: _laedt
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.auto_awesome),
          label: const Text('Vorschlag erstellen'),
        ),
      ],
    );
  }
}
