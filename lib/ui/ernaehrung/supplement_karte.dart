import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';

import '../../core/util.dart';
import '../../state/app_state.dart';
import '../common.dart';

/// Tageskarte für Supplemente: je aktivem Supplement eine Checkbox, die
/// direkt in das Tageslogbuch schreibt. Verwaltung über einen Dialog.
class SupplementKarte extends ConsumerWidget {
  const SupplementKarte({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tag = ymd(clock.now());
    final supplements = ref.watch(supplementsProvider).value ?? [];
    final logs = ref.watch(supplementLogsTagProvider(tag)).value ?? [];
    final aktiv = supplements
        .where((s) => s.aktiv && s.deletedAt == null)
        .toList();
    final genommen = logs
        .where((l) => l.genommen)
        .map((l) => l.supplementId)
        .toSet();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VrtxAbschnitt(
          'Supplemente',
          beschreibung: aktiv.isEmpty
              ? 'Lege Supplemente an, die du täglich einnimmst.'
              : 'Heute ${genommen.length} von ${aktiv.length} eingenommen.',
          trailing: IconButton(
            tooltip: 'Supplemente verwalten',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _verwalten(context, ref),
          ),
        ),
        if (aktiv.isEmpty)
          Card(
            child: ListTile(
              leading: const Icon(Icons.medication_outlined),
              title: const Text('Noch keine Supplemente'),
              subtitle: const Text(
                'Kreatin, Magnesium, Vitamin D und mehr per Checkbox erfassen.',
              ),
              trailing: const Icon(Icons.add),
              onTap: () => _verwalten(context, ref),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (var i = 0; i < aktiv.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  CheckboxListTile(
                    value: genommen.contains(aktiv[i].id),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(aktiv[i].name),
                    subtitle: aktiv[i].dosisMg == null
                        ? null
                        : Text('Dosis: ${_dosisText(aktiv[i].dosisMg!)}'),
                    onChanged: (wert) => supplementLogSetzen(
                      ref,
                      supplement: aktiv[i],
                      tagYmd: tag,
                      genommen: wert ?? false,
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  static String _dosisText(double mg) => mg >= 1000
      ? '${(mg / 1000).toStringAsFixed(mg % 1000 == 0 ? 0 : 1)} g'
      : '${mg.toStringAsFixed(0)} mg';

  void _verwalten(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (dContext) => _SupplementVerwaltung(),
    );
  }
}

class _SupplementVerwaltung extends ConsumerStatefulWidget {
  @override
  ConsumerState<_SupplementVerwaltung> createState() =>
      _SupplementVerwaltungState();
}

class _SupplementVerwaltungState extends ConsumerState<_SupplementVerwaltung> {
  final _name = TextEditingController();
  final _dosis = TextEditingController();
  String? _fehler;

  @override
  void dispose() {
    _name.dispose();
    _dosis.dispose();
    super.dispose();
  }

  Future<void> _anlegen() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _fehler = 'Bitte einen Namen angeben.');
      return;
    }
    final dosis = double.tryParse(_dosis.text.trim().replaceFirst(',', '.'));
    await supplementAnlegen(ref, name: name, dosisMg: dosis);
    _name.clear();
    _dosis.clear();
    setState(() => _fehler = null);
  }

  @override
  Widget build(BuildContext context) {
    final liste = ref.watch(supplementsProvider).value ?? [];
    return VrtxAlertDialog(
      title: const Text('Supplemente verwalten'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final s in liste)
              ListTile(
                dense: true,
                leading: Icon(
                  s.deletedAt == null
                      ? Icons.check_circle_outline
                      : Icons.cancel_outlined,
                  size: 20,
                ),
                title: Text(s.name),
                subtitle: s.dosisMg == null
                    ? null
                    : Text(SupplementKarte._dosisText(s.dosisMg!)),
                trailing: s.deletedAt == null
                    ? IconButton(
                        tooltip: '${s.name} löschen',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => supplementLoeschen(ref, s),
                      )
                    : TextButton(
                        onPressed: () => supplementWiederherstellen(ref, s),
                        child: const Text('Wiederherstellen'),
                      ),
              ),
            const Divider(),
            TextField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'z. B. Kreatin',
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _dosis,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Dosis in mg (optional)',
                hintText: 'z. B. 5000',
                isDense: true,
              ),
            ),
            if (_fehler != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _fehler!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fertig'),
        ),
        FilledButton(onPressed: _anlegen, child: const Text('Anlegen')),
      ],
    );
  }
}
