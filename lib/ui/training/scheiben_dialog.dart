import 'package:flutter/material.dart';

import '../../core/scheiben.dart';
import '../common.dart';
import '../widgets/werte_verlauf.dart';

/// Öffnet den Scheibenrechner (C6) als Dialog im Bestandsmuster
/// (`VrtxAlertDialog`). [zielKg] ist das vorbelegte Zielgewicht, z. B.
/// das aktuell im Player eingegebene Gewicht der Übung.
Future<void> scheibenRechnerAnzeigen(
  BuildContext context, {
  double? zielKg,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => ScheibenDialog(zielKg: zielKg),
  );
}

class ScheibenDialog extends StatefulWidget {
  final double? zielKg;

  const ScheibenDialog({super.key, this.zielKg});

  @override
  State<ScheibenDialog> createState() => _ScheibenDialogState();
}

class _ScheibenDialogState extends State<ScheibenDialog> {
  late final TextEditingController _ziel = TextEditingController(
    text: widget.zielKg == null
        ? ''
        : vrtxZahlText(widget.zielKg!, dezimalstellen: 1),
  );
  double _stange = stangeMaennerKg;

  @override
  void dispose() {
    _ziel.dispose();
    super.dispose();
  }

  double? get _zielWert {
    final text = _ziel.text.trim().replaceAll(',', '.');
    final wert = text.isEmpty ? null : double.tryParse(text);
    return wert != null && wert > 0 ? wert : null;
  }

  String _kg(double wert) {
    var text = vrtxZahlText(wert, dezimalstellen: 2);
    if (text.contains(',')) {
      text = text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r',$'), '');
    }
    return '$text kg';
  }

  @override
  Widget build(BuildContext context) {
    final ziel = _zielWert;
    final ergebnis = ziel == null
        ? null
        : scheibenFuer(zielKg: ziel, stangenGewichtKg: _stange);
    return VrtxAlertDialog(
      title: const Text('Scheibenrechner'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _ziel,
              decoration: const InputDecoration(
                labelText: 'Zielgewicht in kg',
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            const Text('Stange'),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('20 kg (Männer)'),
                  selected: _stange == stangeMaennerKg,
                  onSelected: (_) =>
                      setState(() => _stange = stangeMaennerKg),
                ),
                ChoiceChip(
                  label: const Text('15 kg (Frauen)'),
                  selected: _stange == stangeFrauenKg,
                  onSelected: (_) => setState(() => _stange = stangeFrauenKg),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (ergebnis == null)
              const Text('Trage ein Zielgewicht ein, um die Aufteilung zu sehen.')
            else if (ergebnis.unterStange)
              Text(
                'Das Ziel liegt unter dem Stangengewicht. Möglich ist nur die leere Stange mit ${_kg(ergebnis.erreichtKg)}.',
              )
            else ...[
              Text(
                ergebnis.proSeite.isEmpty
                    ? 'Nur die leere Stange: ${_kg(ergebnis.erreichtKg)}.'
                    : 'Pro Seite: ${ergebnis.anzahlProSeite.entries.map((e) => '${e.value} × ${_kg(e.key)}').join(', ')}',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Beide Seiten gleich bestückt. Erreichtes Gesamtgewicht: ${_kg(ergebnis.erreichtKg)}.',
              ),
              if (!ergebnis.exakt) ...[
                const SizedBox(height: 4),
                Text(
                  'Nicht exakt erreichbar — nächstniedrigeres Gewicht ${_kg(ergebnis.erreichtKg)} (Rest ${_kg(ergebnis.restKg)}).',
                ),
              ],
            ],
            const SizedBox(height: 8),
            const Text(
              'Verfügbare Scheiben pro Seite: 25 / 20 / 15 / 10 / 5 / 2,5 / 1,25 kg.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Schließen'),
        ),
      ],
    );
  }
}
