import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/einkaufsliste.dart';
import '../../core/recipe_scaling.dart';
import '../../state/app_state.dart';
import '../../state/einkaufsliste.dart';
import '../common.dart';

/// Einkaufsliste (C7): Zutaten aus gewählten Rezepten aggregiert
/// übernehmen, Einträge abhaken, manuell ergänzen und entfernen.
///
/// Die Liste liegt lokal in den SharedPreferences (siehe
/// state/einkaufsliste.dart) und wird nicht mit dem Server
/// synchronisiert. Übernommen wird mit den im Rezept hinterlegten
/// Portionen; die Zutaten selbst sind strukturiert gespeichert,
/// nur die manuelle Eingabe nutzt den Zeilen-Parser aus
/// core/einkaufsliste.dart.
class EinkaufslisteScreen extends ConsumerStatefulWidget {
  const EinkaufslisteScreen({super.key});

  @override
  ConsumerState<EinkaufslisteScreen> createState() =>
      _EinkaufslisteScreenState();
}

class _EinkaufslisteScreenState extends ConsumerState<EinkaufslisteScreen> {
  final _manuellController = TextEditingController();
  final Set<String> _ausgewaehlteRezepte = {};

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(einkaufslisteProvider.notifier).laden());
  }

  @override
  void dispose() {
    _manuellController.dispose();
    super.dispose();
  }

  Rezept _rezeptAus(MahlzeitVorlageMitItems v) => Rezept(
    clientId: v.vorlage.clientId,
    name: v.vorlage.name,
    mahlzeit: v.vorlage.mahlzeit,
    portionen: v.vorlage.portionen,
    anleitung: v.vorlage.anleitung,
    quelle: v.vorlage.quelle,
    kiKonfidenz: v.vorlage.kiKonfidenz,
    kiHinweis: v.vorlage.kiHinweis,
    zutaten: [
      for (final i in v.items)
        RezeptZutat(
          foodId: i.foodId,
          name: i.name,
          gramm: i.gramm,
          portionAmount: i.portionAmount,
          portionUnit: i.portionUnit,
          kcal: i.kcal,
          eiweiss: i.eiweiss,
          kohlenhydrate: i.kohlenhydrate,
          fett: i.fett,
          ballaststoffe: i.ballaststoffe,
          zucker: i.zucker,
          salz: i.salz,
          quelle: i.quelle,
          kiKonfidenz: i.kiKonfidenz,
          kiHinweis: i.kiHinweis,
          sortIndex: i.sortIndex,
        ),
    ],
  );

  Future<void> _auswahlUebernehmen(
    List<MahlzeitVorlageMitItems> vorlagen,
  ) async {
    final gewaehlt = [
      for (final v in vorlagen)
        if (_ausgewaehlteRezepte.contains(v.vorlage.clientId)) v,
    ];
    if (gewaehlt.isEmpty) return;
    final zutaten = <EinkaufsZutat>[
      for (final v in gewaehlt) ...zutatenAusRezept(_rezeptAus(v)),
    ];
    await ref
        .read(einkaufslisteProvider.notifier)
        .zutatenUebernehmen(zutaten);
    if (!mounted) return;
    setState(() => _ausgewaehlteRezepte.clear());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Zutaten aus ${gewaehlt.length} '
          '${gewaehlt.length == 1 ? 'Rezept' : 'Rezepten'} übernommen.',
        ),
      ),
    );
  }

  Future<void> _manuellHinzufuegen() async {
    final zutat = parseZutatenZeile(_manuellController.text);
    if (zutat == null) return;
    await ref
        .read(einkaufslisteProvider.notifier)
        .eintragHinzufuegen(zutat);
    _manuellController.clear();
  }

  Widget _eintragKarte(EinkaufsEintrag eintrag, int index) {
    final untertitel = [
      if (eintrag.mengenText.isNotEmpty) eintrag.mengenText,
      if (eintrag.quellen.isNotEmpty)
        'aus: ${eintrag.quellen.join(', ')}',
    ].join(' · ');
    return Card(
      child: CheckboxListTile(
        value: eintrag.erledigt,
        onChanged: (_) =>
            ref.read(einkaufslisteProvider.notifier).umschalten(index),
        title: Text(
          eintrag.name,
          style: eintrag.erledigt
              ? const TextStyle(decoration: TextDecoration.lineThrough)
              : null,
        ),
        subtitle: untertitel.isEmpty ? null : Text(untertitel),
        secondary: IconButton(
          tooltip: '${eintrag.name} entfernen',
          icon: const Icon(Icons.delete_outline, size: 20),
          onPressed: () =>
              ref.read(einkaufslisteProvider.notifier).entfernen(index),
        ),
        controlAffinity: ListTileControlAffinity.leading,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vorlagen = ref.watch(mahlzeitenVorlagenProvider);
    final eintraege = ref.watch(einkaufslisteProvider);
    final hatErledigte = eintraege.any((e) => e.erledigt);

    return Scaffold(
      appBar: AppBar(title: const Text('Einkaufsliste')),
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 820,
          children: [
            const VrtxAbschnitt(
              'Aus Rezepten übernehmen',
              beschreibung:
                  'Rezepte auswählen und ihre Zutaten zusammengefasst auf die Liste setzen. Gleiche Zutaten werden addiert, wenn die Einheit übereinstimmt; übernommen wird mit den hinterlegten Portionen.',
            ),
            ...vorlagen.when(
              loading: () => [const LinearProgressIndicator()],
              error: (e, s) => [
                const Text('Rezepte konnten nicht geladen werden.'),
              ],
              data: (liste) => [
                if (liste.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Noch keine Rezepte gespeichert.'),
                    ),
                  ),
                for (final v in liste)
                  CheckboxListTile(
                    value: _ausgewaehlteRezepte.contains(
                      v.vorlage.clientId,
                    ),
                    onChanged: (wert) => setState(() {
                      if (wert == true) {
                        _ausgewaehlteRezepte.add(v.vorlage.clientId);
                      } else {
                        _ausgewaehlteRezepte.remove(v.vorlage.clientId);
                      }
                    }),
                    title: Text(v.vorlage.name),
                    subtitle: Text(
                      '${v.items.length} Zutaten · '
                      '${v.vorlage.portionen} Portionen',
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                  ),
                if (liste.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      key: const Key('einkaufsliste_uebernehmen'),
                      onPressed: _ausgewaehlteRezepte.isEmpty
                          ? null
                          : () => _auswahlUebernehmen(liste),
                      icon: const Icon(Icons.playlist_add),
                      label: const Text('Zutaten übernehmen'),
                    ),
                  ),
                ],
              ],
            ),
            const VrtxAbschnitt(
              'Einkaufsliste',
              beschreibung:
                  'Abhaken, sobald die Zutat im Korb ist. Die Liste bleibt nur auf diesem Gerät gespeichert.',
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('einkaufsliste_manuell'),
                    controller: _manuellController,
                    decoration: const InputDecoration(
                      labelText: 'Eintrag hinzufügen',
                      hintText: 'z. B. 200 g Mehl oder Eier',
                    ),
                    onSubmitted: (_) => _manuellHinzufuegen(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Eintrag hinzufügen',
                  onPressed: _manuellHinzufuegen,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (eintraege.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Die Einkaufsliste ist leer.'),
                ),
              ),
            for (var i = 0; i < eintraege.length; i++)
              _eintragKarte(eintraege[i], i),
            if (hatErledigte) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: const Key('einkaufsliste_erledigte_entfernen'),
                  onPressed: () => ref
                      .read(einkaufslisteProvider.notifier)
                      .erledigteEntfernen(),
                  icon: const Icon(Icons.cleaning_services_outlined),
                  label: const Text('Erledigte entfernen'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
