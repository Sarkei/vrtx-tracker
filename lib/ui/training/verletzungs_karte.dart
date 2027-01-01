import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../common.dart';

import 'package:clock/clock.dart';

import '../../core/util.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';

/// Verwaltung aktiver Verletzungen: je Eintrag Körperbereich, Zeitraum und
/// Notiz. Aktive Einträge blenden betroffene Übungen in neuen Einheiten aus.
class VerletzungsKarte extends ConsumerWidget {
  const VerletzungsKarte({super.key});

  static const _bereiche = [
    'alle',
    'Brust',
    'Rücken',
    'Beine',
    'Schultern',
    'Bizeps',
    'Trizeps',
    'Bauch',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liste = ref.watch(verletzungenProvider).value ?? [];
    return Card(
      child: Column(
        children: [
          for (final v in liste)
            ListTile(
              leading: const Icon(Icons.healing),
              title: Text(v.bereich == 'alle' ? 'Alle Bereiche' : v.bereich),
              subtitle: Text(
                '${v.vonYmd}${v.bisYmd == null ? ' bis offen' : ' bis ${v.bisYmd}'}${v.notiz == null ? '' : ' · ${v.notiz}'}',
              ),
              trailing: IconButton(
                tooltip: 'Verletzung beenden',
                icon: const Icon(Icons.check),
                onPressed: () => _beendenMitUndo(context, ref, v),
              ),
            ),
          ListTile(
            leading: const Icon(Icons.add),
            title: const Text('Verletzung eintragen'),
            subtitle: liste.isEmpty
                ? const Text('Keine aktive Verletzung erfasst.')
                : null,
            onTap: () => _anlegen(context, ref),
          ),
        ],
      ),
    );
  }

  /// Beendet die Verletzung per Soft-Delete und bietet per SnackBar ein
  /// „Rückgängig" an (F15).
  Future<void> _beendenMitUndo(
    BuildContext context,
    WidgetRef ref,
    Verletzung v,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    await verletzungLoeschen(ref, v);
    messenger.showSnackBar(
      SnackBar(
        content: const Text('Verletzung beendet.'),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Rückgängig',
          onPressed: () => verletzungWiederherstellen(ref, v),
        ),
      ),
    );
  }

  Future<void> _anlegen(BuildContext context, WidgetRef ref) async {
    var bereich = _bereiche[1];
    final von = TextEditingController(text: ymd(clock.now()));
    final bis = TextEditingController();
    final notiz = TextEditingController();
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => VrtxAlertDialog(
          title: const Text('Verletzung eintragen'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: bereich,
                  decoration: const InputDecoration(labelText: 'Körperbereich'),
                  items: [
                    for (final b in _bereiche)
                      DropdownMenuItem(
                        value: b,
                        child: Text(b == 'alle' ? 'Alle Bereiche' : b),
                      ),
                  ],
                  onChanged: (wert) =>
                      setDialog(() => bereich = wert ?? bereich),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: von,
                  decoration: const InputDecoration(
                    labelText: 'Von (JJJJ-MM-TT)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: bis,
                  decoration: const InputDecoration(
                    labelText: 'Bis (JJJJ-MM-TT, optional)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notiz,
                  decoration: const InputDecoration(
                    labelText: 'Notiz (optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Speichern'),
            ),
          ],
        ),
      ),
    );
    if (bestaetigt != true) return;
    final format = RegExp(r'^\d{4}-\d{2}-\d{2}$');
    if (!format.hasMatch(von.text.trim())) return;
    await verletzungSpeichern(
      ref,
      bereich: bereich,
      vonYmd: von.text.trim(),
      bisYmd: format.hasMatch(bis.text.trim()) ? bis.text.trim() : null,
      notiz: notiz.text.trim().isEmpty ? null : notiz.text.trim(),
    );
  }
}
