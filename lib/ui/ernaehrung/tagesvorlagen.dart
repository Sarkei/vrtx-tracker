import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util.dart';
import '../../data/db.dart';
import '../../data/tagesvorlagen.dart';
import '../../l10n/app_localizations.dart';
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
          SnackBar(
            content: Text(
              AppLocalizations.of(context).ernaehrungTagesvorlageGespeichert(name),
            ),
          ),
        );
      },
      AppLocalizations.of(context).ernaehrungTagesvorlageSpeichernFehler,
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
              AppLocalizations.of(context).ernaehrungTagesvorlageAngewendet(
                vorlage.vorlage.name,
                angelegt,
              ),
            ),
          ),
        );
      },
      AppLocalizations.of(context).ernaehrungTagesvorlageAnwendenFehler,
    );
  }

  Future<void> _loeschen(TagesvorlageMitItems vorlage) async {
    await _mitArbeitsGuard(
      () async {
        final bestaetigt = await showDialog<bool>(
          context: context,
          builder: (ctx) => VrtxAlertDialog(
            title: Text(AppLocalizations.of(ctx).ernaehrungTagesvorlageLoeschenFrage),
            content: Text(
              AppLocalizations.of(ctx).ernaehrungTagesvorlageLoeschenText(
                vorlage.vorlage.name,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(AppLocalizations.of(ctx).ernaehrungAbbrechen),
              ),
              FilledButton(
                key: const Key('tagesvorlage_delete_confirm'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(AppLocalizations.of(ctx).ernaehrungLoeschen),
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
          SnackBar(
            content: Text(
              AppLocalizations.of(context).ernaehrungTagesvorlageGeloescht,
            ),
          ),
        );
      },
      AppLocalizations.of(context).ernaehrungTagesvorlageLoeschenFehler,
      mitDialog: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vorlagen = ref.watch(tagesvorlagenProvider);
    return Column(
      key: const Key('tagesvorlagen_bereich'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VrtxAbschnitt(
          l10n.ernaehrungTagesvorlagen,
          beschreibung: l10n.ernaehrungTagesvorlagenBeschreibung,
        ),
        if (_arbeit && !_dialogOffen) ...[
          VrtxStatusBand(
            art: VrtxStatusArt.laden,
            text: l10n.ernaehrungTagesvorlagenVerarbeiten,
          ),
          const SizedBox(height: 12),
        ],
        if (_fehler != null) ...[
          VrtxStatusBand(art: VrtxStatusArt.fehler, text: _fehler!),
          const SizedBox(height: 12),
        ],
        vorlagen.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => VrtxStatusBand(
            art: VrtxStatusArt.fehler,
            text: l10n.ernaehrungTagesvorlagenNichtGeladen,
          ),
          data: _inhalt,
        ),
      ],
    );
  }

  Widget _inhalt(List<TagesvorlageMitItems> liste) {
    final l10n = AppLocalizations.of(context);
    if (liste.isEmpty) {
      final speicherbar = widget.eintraege.isNotEmpty && !_arbeit;
      return VrtxLeerZustand(
        key: const Key('tagesvorlagen_leer'),
        icon: Icons.calendar_today_outlined,
        titel: l10n.ernaehrungNochKeineTagesvorlage,
        text: widget.eintraege.isEmpty
            ? l10n.ernaehrungTagesvorlageLeerText
            : l10n.ernaehrungTagesvorlageSpeicherText(widget.eintraege.length),
        aktionsText: speicherbar ? l10n.ernaehrungTagAlsVorlageSpeichern : null,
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
            label: Text(l10n.ernaehrungAktuellenTagSpeichern),
          ),
        ),
        if (widget.eintraege.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(l10n.ernaehrungTagesvorlageEintraegeNoetig),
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
    final l10n = AppLocalizations.of(context);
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
          l10n.ernaehrungEintraegeKcal(vorlage.items.length, kcal.round()),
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
      label: Text(l10n.ernaehrungAnwenden),
    );
    final loeschen = OutlinedButton.icon(
      key: Key('tagesvorlage_loeschen_${vorlage.vorlage.clientId}'),
      onPressed: _arbeit ? null : () => _loeschen(vorlage),
      icon: const Icon(Icons.delete_outline),
      label: Text(l10n.ernaehrungLoeschen),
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
      setState(() => _fehler = AppLocalizations.of(context).ernaehrungBitteNameEingeben);
      return;
    }
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    return VrtxAlertDialog(
      title: Text(AppLocalizations.of(context).ernaehrungTagAlsVorlageSpeichern),
      content: TextField(
        key: const Key('tagesvorlage_name_field'),
        controller: _controller,
        autofocus: true,
        maxLength: 200,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: AppLocalizations.of(context).ernaehrungNameDerTagesvorlage,
          hintText: AppLocalizations.of(context).ernaehrungTagesvorlageNameBeispiel,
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
          child: Text(AppLocalizations.of(context).ernaehrungAbbrechen),
        ),
        FilledButton(
          key: const Key('tagesvorlage_save_confirm'),
          onPressed: _speichern,
          child: Text(AppLocalizations.of(context).ernaehrungSpeichern),
        ),
      ],
    );
  }
}
