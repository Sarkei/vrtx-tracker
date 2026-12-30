import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util.dart';
import '../../data/db.dart';
import '../../data/tagesvorlagen.dart';
import '../../state/app_state.dart';
import '../common.dart';

/// Verwaltet ganze Tage als Vorlagen. Anwenden ergänzt ausschließlich neue
/// Tagebucheinträge am ausgewählten Datum.
class TagesvorlagenBereich extends ConsumerStatefulWidget {
  final DateTime datum;
  final List<DiaryEntry> eintraege;

  const TagesvorlagenBereich({
    super.key,
    required this.datum,
    required this.eintraege,
  });

  @override
  ConsumerState<TagesvorlagenBereich> createState() =>
      _TagesvorlagenBereichState();
}

class _TagesvorlagenBereichState extends ConsumerState<TagesvorlagenBereich> {
  bool _arbeit = false;
  bool _dialogOffen = false;
  String? _fehler;

  Future<void> _mitArbeitsGuard(
    Future<void> Function() aktion,
    String fehlerText, {
    bool mitDialog = false,
  }) async {
    if (_arbeit) return;
    setState(() {
      _arbeit = true;
      _dialogOffen = mitDialog;
      _fehler = null;
    });
    try {
      await aktion();
    } catch (_) {
      if (mounted) setState(() => _fehler = fehlerText);
    } finally {
      if (mounted) {
        setState(() {
          _arbeit = false;
          _dialogOffen = false;
        });
      }
    }
  }

  Future<void> _speichern() async {
    if (widget.eintraege.isEmpty) return;
    await _mitArbeitsGuard(
      () async {
        final name = await showDialog<String>(
          context: context,
          builder: (_) => const _TagesvorlagenNameDialog(),
        );
        if (name == null || !mounted) return;
        setState(() => _dialogOffen = false);
        await tagesvorlageSpeichern(
          ref.read(dbProvider),
          name: name,
          eintraege: widget.eintraege,
        );
        if (!mounted) return;
        unawaited(pushUngesichert(ref));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Tagesvorlage „$name“ gespeichert.')),
        );
      },
      'Die Tagesvorlage konnte nicht gespeichert werden. Deine Tagebucheinträge sind unverändert. Bitte versuche es erneut.',
      mitDialog: true,
    );
  }

  Future<void> _anwenden(TagesvorlageMitItems vorlage) async {
    await _mitArbeitsGuard(
      () async {
        final angelegt = await tagesvorlageAnwenden(
          ref.read(dbProvider),
          vorlage: vorlage.vorlage,
          items: vorlage.items,
          tagYmd: ymd(widget.datum),
        );
        if (!mounted) return;
        unawaited(pushUngesichert(ref));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '„${vorlage.vorlage.name}“ hinzugefügt: $angelegt neue Einträge. Bestehende Einträge blieben unverändert.',
            ),
          ),
        );
      },
      'Die Tagesvorlage konnte nicht angewendet werden. Der Vorgang wurde vollständig zurückgenommen. Bitte versuche es erneut.',
    );
  }

  Future<void> _loeschen(TagesvorlageMitItems vorlage) async {
    await _mitArbeitsGuard(
      () async {
        final bestaetigt = await showDialog<bool>(
          context: context,
          builder: (ctx) => VrtxAlertDialog(
            title: const Text('Tagesvorlage löschen?'),
            content: Text(
              '„${vorlage.vorlage.name}“ wird entfernt. Bereits angewendete Tagebucheinträge bleiben unverändert.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                key: const Key('tagesvorlage_delete_confirm'),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Löschen'),
              ),
            ],
          ),
        );
        if (bestaetigt != true || !mounted) return;
        setState(() => _dialogOffen = false);
        await tagesvorlageLoeschen(ref.read(dbProvider), vorlage.vorlage);
        if (!mounted) return;
        unawaited(pushUngesichert(ref));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tagesvorlage gelöscht. Tagebucheinträge bleiben erhalten.',
            ),
          ),
        );
      },
      'Die Tagesvorlage konnte nicht gelöscht werden. Bitte versuche es erneut.',
      mitDialog: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vorlagen = ref.watch(tagesvorlagenProvider);
    return Column(
      key: const Key('tagesvorlagen_bereich'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const VrtxAbschnitt(
          'Tagesvorlagen',
          beschreibung: 'Alle vier Mahlzeiten speichern. Anwenden ergänzt neue Einträge am ausgewählten Datum und überschreibt nichts.',
        ),
        if (_arbeit && !_dialogOffen) ...[
          const VrtxStatusBand(
            art: VrtxStatusArt.laden,
            text: 'Tagesvorlagen werden verarbeitet.',
          ),
          const SizedBox(height: 12),
        ],
        if (_fehler != null) ...[
          VrtxStatusBand(art: VrtxStatusArt.fehler, text: _fehler!),
          const SizedBox(height: 12),
        ],
        vorlagen.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => const VrtxStatusBand(
            art: VrtxStatusArt.fehler,
            text: 'Tagesvorlagen konnten nicht geladen werden. Bitte öffne die Ansicht erneut.',
          ),
          data: _inhalt,
        ),
      ],
    );
  }

  Widget _inhalt(List<TagesvorlageMitItems> liste) {
    if (liste.isEmpty) {
      final speicherbar = widget.eintraege.isNotEmpty && !_arbeit;
      return VrtxLeerZustand(
        key: const Key('tagesvorlagen_leer'),
        icon: Icons.calendar_today_outlined,
        titel: 'Noch keine Tagesvorlage',
        text: widget.eintraege.isEmpty
            ? 'Füge zuerst Einträge zu mindestens einer Mahlzeit hinzu. Danach kannst du den gesamten Tag als Vorlage speichern.'
            : 'Speichere die ${widget.eintraege.length} Einträge des ausgewählten Tags mit allen Mahlzeiten, Portionen und Nährwerten.',
        aktionsText: speicherbar ? 'Tag als Vorlage speichern' : null,
        onPressed: speicherbar ? _speichern : null,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            key: const Key('tagesvorlage_speichern'),
            onPressed: widget.eintraege.isEmpty || _arbeit ? null : _speichern,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Aktuellen Tag speichern'),
          ),
        ),
        if (widget.eintraege.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Zum Speichern einer neuen Vorlage werden Einträge am ausgewählten Tag benötigt.',
            ),
          ),
        const SizedBox(height: 12),
        Card(
          clipBehavior: Clip.antiAlias,
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (var index = 0; index < liste.length; index++) ...[
                if (index > 0) const Divider(height: 1),
                _vorlagenZeile(liste[index]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _vorlagenZeile(TagesvorlageMitItems vorlage) {
    final kcal = vorlage.items.fold<double>(0, (summe, i) => summe + i.kcal);
    final mahlzeitLabels = mahlzeiten
        .where((m) => vorlage.items.any((i) => i.mahlzeit == m))
        .map((m) => mahlzeitNamen[m] ?? m)
        .join(' · ');
    final beschreibung = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          vorlage.vorlage.name,
          style: Theme.of(context).textTheme.titleMedium,
          softWrap: true,
        ),
        const SizedBox(height: 4),
        Text(
          '${vorlage.items.length} Einträge · ${kcal.round()} kcal',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        Text(
          mahlzeitLabels,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          softWrap: true,
        ),
      ],
    );
    final anwenden = FilledButton.tonalIcon(
      key: Key('tagesvorlage_anwenden_${vorlage.vorlage.clientId}'),
      onPressed: _arbeit ? null : () => _anwenden(vorlage),
      icon: const Icon(Icons.add_circle_outline),
      label: const Text('Anwenden'),
    );
    final loeschen = OutlinedButton.icon(
      key: Key('tagesvorlage_loeschen_${vorlage.vorlage.clientId}'),
      onPressed: _arbeit ? null : () => _loeschen(vorlage),
      icon: const Icon(Icons.delete_outline),
      label: const Text('Löschen'),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 560) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                beschreibung,
                const SizedBox(height: 12),
                // Unter 340 px Kartenbreite erhalten die Aktionen jeweils die volle Zeile.
                if (constraints.maxWidth < 340) ...[
                  anwenden,
                  const SizedBox(height: 8),
                  loeschen,
                ] else ...[
                  Row(
                    children: [
                      Expanded(child: anwenden),
                      const SizedBox(width: 8),
                      Expanded(child: loeschen),
                    ],
                  ),
                ],
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(child: beschreibung),
              const SizedBox(width: 16),
              anwenden,
              const SizedBox(width: 8),
              loeschen,
            ],
          ),
        );
      },
    );
  }
}

class _TagesvorlagenNameDialog extends StatefulWidget {
  const _TagesvorlagenNameDialog();

  @override
  State<_TagesvorlagenNameDialog> createState() =>
      _TagesvorlagenNameDialogState();
}

class _TagesvorlagenNameDialogState extends State<_TagesvorlagenNameDialog> {
  final _controller = TextEditingController();
  String? _fehler;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _speichern() {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _fehler = 'Bitte gib einen Namen ein.');
      return;
    }
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    return VrtxAlertDialog(
      title: const Text('Tag als Vorlage speichern'),
      content: TextField(
        key: const Key('tagesvorlage_name_field'),
        controller: _controller,
        autofocus: true,
        maxLength: 200,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: 'Name der Tagesvorlage',
          hintText: 'z. B. Trainingsalltag',
          errorText: _fehler,
        ),
        onChanged: (_) {
          if (_fehler != null) setState(() => _fehler = null);
        },
        onSubmitted: (_) => _speichern(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          key: const Key('tagesvorlage_save_confirm'),
          onPressed: _speichern,
          child: const Text('Speichern'),
        ),
      ],
    );
  }
}
