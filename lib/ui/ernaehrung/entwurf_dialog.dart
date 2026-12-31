import 'package:flutter/material.dart';

import '../../core/ernaehrung_entwurf.dart';
import '../common.dart';

Future<ErnaehrungEntwurf?> zeigeErnaehrungEntwurfDialog(
  BuildContext context,
  ErnaehrungEntwurf initial, {
  String titel = 'Eintrag prüfen und ergänzen',
}) {
  return showDialog<ErnaehrungEntwurf>(
    context: context,
    builder: (_) => ErnaehrungEntwurfDialog(initial: initial, titel: titel),
  );
}

class ErnaehrungEntwurfDialog extends StatefulWidget {
  final ErnaehrungEntwurf initial;
  final String titel;

  const ErnaehrungEntwurfDialog({
    super.key,
    required this.initial,
    this.titel = 'Eintrag prüfen und ergänzen',
  });

  @override
  State<ErnaehrungEntwurfDialog> createState() =>
      _ErnaehrungEntwurfDialogState();
}

class _ErnaehrungEntwurfDialogState extends State<ErnaehrungEntwurfDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _gramm;
  late final TextEditingController _portionAmount;
  late final TextEditingController _portionUnit;
  late final TextEditingController _kcal;
  late final TextEditingController _eiweiss;
  late final TextEditingController _kh;
  late final TextEditingController _fett;
  late final TextEditingController _ballaststoffe;
  late final TextEditingController _zucker;
  late final TextEditingController _salz;
  String? _mengenFehler;
  double? _letzteGramm;

  @override
  void initState() {
    super.initState();
    final wert = widget.initial;
    _name = TextEditingController(text: wert.name);
    _gramm = TextEditingController(text: _text(wert.gramm));
    _portionAmount = TextEditingController(text: _text(wert.portionAmount));
    _portionUnit = TextEditingController(text: wert.portionUnit ?? 'g');
    _kcal = TextEditingController(text: _text(wert.kcal));
    _eiweiss = TextEditingController(text: _text(wert.eiweiss));
    _kh = TextEditingController(text: _text(wert.kohlenhydrate));
    _fett = TextEditingController(text: _text(wert.fett));
    _ballaststoffe = TextEditingController(text: _text(wert.ballaststoffe));
    _zucker = TextEditingController(text: _text(wert.zucker));
    _salz = TextEditingController(text: _text(wert.salz));
    _letzteGramm = wert.gramm;
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _gramm,
      _portionAmount,
      _portionUnit,
      _kcal,
      _eiweiss,
      _kh,
      _fett,
      _ballaststoffe,
      _zucker,
      _salz,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _grammGeaendert(String text) {
    final neu = _zahl(text);
    final alt = _letzteGramm;
    _letzteGramm = neu;
    if (neu == null || alt == null || alt <= 0 || neu <= 0 || neu == alt) {
      return;
    }
    final faktor = neu / alt;
    for (final controller in [
      _kcal,
      _eiweiss,
      _kh,
      _fett,
      _ballaststoffe,
      _zucker,
      _salz,
    ]) {
      final wert = _zahl(controller.text);
      if (wert != null) {
        controller.text = _text((wert * faktor * 100).round() / 100);
      }
    }
    if (_portionUnit.text.trim() == 'g' &&
        _portionAmount.text.trim().isNotEmpty) {
      _portionAmount.text = _text(neu);
    }
  }

  void _speichern() {
    final mengentext = _gramm.text.trim();
    final portionstext = _portionAmount.text.trim();
    setState(() {
      _mengenFehler = mengentext.isEmpty && portionstext.isEmpty
          ? 'Bitte Gramm oder eine Portionsmenge angeben.'
          : null;
    });
    if (_formKey.currentState?.validate() != true || _mengenFehler != null) {
      return;
    }
    final gramm = _zahl(_gramm.text);
    final einheit = _portionUnit.text.trim();
    Navigator.pop(
      context,
      ErnaehrungEntwurf(
        name: _name.text.trim(),
        gramm: gramm,
        portionAmount:
            _zahl(_portionAmount.text) ?? (einheit == 'g' ? gramm : null),
        portionUnit: einheit.isEmpty ? null : einheit,
        kcal: _zahl(_kcal.text),
        eiweiss: _zahl(_eiweiss.text),
        kohlenhydrate: _zahl(_kh.text),
        fett: _zahl(_fett.text),
        ballaststoffe: _zahl(_ballaststoffe.text),
        zucker: _zahl(_zucker.text),
        salz: _zahl(_salz.text),
        quelle: widget.initial.quelle,
        rezeptClientId: widget.initial.rezeptClientId,
        kiKonfidenz: widget.initial.kiKonfidenz,
        kiHinweis: widget.initial.kiHinweis,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.initial;
    return VrtxAlertDialog(
      title: Text(widget.titel),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 660),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VrtxStatusBand(
                  art: VrtxStatusArt.info,
                  text:
                      'Quelle: ${ernaehrungQuellenLabel(initial.quelle)}'
                      '${initial.kiKonfidenz != null ? ' · Konfidenz ${(initial.kiKonfidenz! * 100).round()} %' : ''}'
                      '. Alle Werte vor dem Speichern prüfen.',
                ),
                if (initial.kiHinweis != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    initial.kiHinweis!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (wert) => (wert?.trim().isEmpty ?? true)
                      ? 'Bitte einen Namen angeben.'
                      : null,
                ),
                const SizedBox(height: 8),
                _zahlFeld(
                  _gramm,
                  'Menge in Gramm',
                  positiv: true,
                  onChanged: _grammGeaendert,
                ),
                if (_mengenFehler != null)
                  Text(
                    _mengenFehler!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: _zahlFeld(
                        _portionAmount,
                        'Portionsmenge',
                        positiv: true,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _portionUnit,
                        decoration: const InputDecoration(labelText: 'Einheit'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _zahlFeld(_kcal, 'Kalorien in kcal', erforderlich: true),
                const SizedBox(height: 8),
                _zahlFeld(_eiweiss, 'Eiweiß in g'),
                const SizedBox(height: 8),
                _zahlFeld(_kh, 'Kohlenhydrate in g'),
                const SizedBox(height: 8),
                _zahlFeld(_fett, 'Fett in g'),
                const SizedBox(height: 8),
                _zahlFeld(_ballaststoffe, 'Ballaststoffe in g'),
                const SizedBox(height: 8),
                _zahlFeld(_zucker, 'Zucker in g'),
                const SizedBox(height: 8),
                _zahlFeld(_salz, 'Salz in g'),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(onPressed: _speichern, child: const Text('Hinzufügen')),
      ],
    );
  }

  TextFormField _zahlFeld(
    TextEditingController controller,
    String label, {
    bool erforderlich = false,
    bool positiv = false,
    ValueChanged<String>? onChanged,
  }) => TextFormField(
    controller: controller,
    onChanged: onChanged,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: label),
    validator: (wert) =>
        _validieren(wert, erforderlich: erforderlich, positiv: positiv),
  );
}

String _text(double? wert) => wert == null ? '' : wert.toString();

double? _zahl(String text) {
  final wert = text.trim().replaceFirst(',', '.');
  return wert.isEmpty ? null : double.tryParse(wert);
}

String? _validieren(
  String? text, {
  bool erforderlich = false,
  bool positiv = false,
}) {
  final roh = text?.trim() ?? '';
  if (roh.isEmpty) return erforderlich ? 'Pflichtfeld' : null;
  final wert = _zahl(roh);
  if (wert == null || !wert.isFinite || wert < 0 || (positiv && wert <= 0)) {
    return positiv ? 'Zahl größer als 0 erforderlich' : 'Ungültige Zahl';
  }
  return null;
}
