import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';

import '../../core/util.dart';
import '../../core/ernaehrung_entwurf.dart';
import '../../core/recipe_scaling.dart';
import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../common.dart';
import 'einkaufsliste_screen.dart';
import 'rezept_editor_screen.dart';

Future<void> diaryEntryBearbeiten(
  BuildContext context,
  WidgetRef ref,
  DiaryEntry eintrag,
) async {
  final ergebnis = await showDialog<_DiaryEditResult>(
    context: context,
    builder: (_) => _DiaryEntryDialog(eintrag: eintrag),
  );
  if (ergebnis == null || !context.mounted) return;
  final db = ref.read(dbProvider);
  await (db.update(
    db.diaryEntries,
  )..where((t) => t.id.equals(eintrag.id))).write(
    DiaryEntriesCompanion(
      tagYmd: Value(ymd(ergebnis.datum)),
      mahlzeit: Value(ergebnis.mahlzeit),
      name: Value(ergebnis.name),
      gramm: Value(ergebnis.gramm),
      portionAmount: Value(ergebnis.portionAmount),
      portionUnit: Value(ergebnis.portionUnit),
      kcal: Value(ergebnis.kcal),
      eiweiss: Value(ergebnis.eiweiss),
      kohlenhydrate: Value(ergebnis.kohlenhydrate),
      fett: Value(ergebnis.fett),
      ballaststoffe: Value(ergebnis.ballaststoffe),
      zucker: Value(ergebnis.zucker),
      salz: Value(ergebnis.salz),
      updatedAt: Value(clock.now()),
      synced: const Value(false),
    ),
  );
  unawaited(pushUngesichert(ref));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context).ernaehrungEintragAktualisiert,
        ),
      ),
    );
  }
}

/// Löscht den Eintrag direkt per Soft-Delete und bietet statt eines
/// Bestätigungsdialogs eine SnackBar mit „Rückgängig" an (F15).
Future<void> diaryEntryLoeschen(
  BuildContext context,
  WidgetRef ref,
  DiaryEntry eintrag,
) async {
  // Messenger VOR der async-Lücke sichern: Nach dem Soft-Delete baut der
  // Stream den Screen neu auf; ein erst danach per context gesuchter
  // Messenger kann ins Leere laufen und die Undo-SnackBar ginge verloren.
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  final db = ref.read(dbProvider);
  final jetzt = clock.now();
  await db.transaction(() async {
    await (db.update(
      db.diaryEntries,
    )..where((t) => t.id.equals(eintrag.id))).write(
      DiaryEntriesCompanion(
        deletedAt: Value(jetzt),
        updatedAt: Value(jetzt),
        synced: const Value(false),
      ),
    );
    await db.tombstone('diary', eintrag.clientId);
  });
  unawaited(pushUngesichert(ref));
  messenger.showSnackBar(
    SnackBar(
      content: Text(l10n.ernaehrungEintragGeloescht(eintrag.name)),
      duration: const Duration(seconds: 5),
      action: SnackBarAction(
        label: l10n.ernaehrungRueckgaengig,
        onPressed: () => unawaited(diaryEntryWiederherstellen(ref, eintrag)),
      ),
    ),
  );
}

/// Kehrt [diaryEntryLoeschen] um (Undo, F15): deletedAt wird zurückgesetzt,
/// der Tombstone entfernt und der Stand als unsynchronisiert markiert, damit
/// der Eintrag beim nächsten Push wieder als normaler Eintrag hochgeht.
Future<void> diaryEntryWiederherstellen(
  WidgetRef ref,
  DiaryEntry eintrag,
) async {
  final db = ref.read(dbProvider);
  final jetzt = clock.now();
  await db.transaction(() async {
    await (db.update(
      db.diaryEntries,
    )..where((t) => t.id.equals(eintrag.id))).write(
      DiaryEntriesCompanion(
        deletedAt: const Value(null),
        updatedAt: Value(jetzt),
        synced: const Value(false),
      ),
    );
    await db.tombstoneEntfernen('diary', eintrag.clientId);
  });
  unawaited(pushUngesichert(ref));
}

class _DiaryEditResult {
  final DateTime datum;
  final String mahlzeit;
  final String name;
  final double? gramm;
  final double? portionAmount;
  final String? portionUnit;
  final double kcal;
  final double? eiweiss;
  final double? kohlenhydrate;
  final double? fett;
  final double? ballaststoffe;
  final double? zucker;
  final double? salz;

  const _DiaryEditResult({
    required this.datum,
    required this.mahlzeit,
    required this.name,
    required this.gramm,
    required this.portionAmount,
    required this.portionUnit,
    required this.kcal,
    required this.eiweiss,
    required this.kohlenhydrate,
    required this.fett,
    required this.ballaststoffe,
    required this.zucker,
    required this.salz,
  });
}

class _DiaryEntryDialog extends StatefulWidget {
  final DiaryEntry eintrag;
  const _DiaryEntryDialog({required this.eintrag});

  @override
  State<_DiaryEntryDialog> createState() => _DiaryEntryDialogState();
}

class _DiaryEntryDialogState extends State<_DiaryEntryDialog> {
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
  late DateTime _datum;
  late String _mahlzeit;

  @override
  void initState() {
    super.initState();
    final e = widget.eintrag;
    _name = TextEditingController(text: e.name);
    _gramm = TextEditingController(text: e.gramm?.toString() ?? '');
    _portionAmount = TextEditingController(
      text: e.portionAmount?.toString() ?? '',
    );
    _portionUnit = TextEditingController(text: e.portionUnit ?? '');
    _kcal = TextEditingController(text: e.kcal.toString());
    _eiweiss = TextEditingController(text: e.eiweiss?.toString() ?? '');
    _kh = TextEditingController(text: e.kohlenhydrate?.toString() ?? '');
    _fett = TextEditingController(text: e.fett?.toString() ?? '');
    _ballaststoffe = TextEditingController(
      text: e.ballaststoffe?.toString() ?? '',
    );
    _zucker = TextEditingController(text: e.zucker?.toString() ?? '');
    _salz = TextEditingController(text: e.salz?.toString() ?? '');
    _datum = DateTime.tryParse(e.tagYmd) ?? clock.now();
    _mahlzeit = e.mahlzeit;
  }

  @override
  void dispose() {
    for (final c in [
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
      c.dispose();
    }
    super.dispose();
  }

  TextFormField _feld(
    TextEditingController controller,
    String label, {
    bool erforderlich = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label, isDense: true),
      validator: (wert) => _validiereZahl(wert, erforderlich: erforderlich),
    );
  }

  Future<void> _datumWaehlen() async {
    final datum = await showDatePicker(
      context: context,
      initialDate: _datum,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (datum != null) setState(() => _datum = datum);
  }

  void _speichern() {
    if (_formKey.currentState?.validate() != true) return;
    Navigator.pop(
      context,
      _DiaryEditResult(
        datum: _datum,
        mahlzeit: _mahlzeit,
        name: _name.text.trim(),
        gramm: _zahl(_gramm.text),
        portionAmount: _zahl(_portionAmount.text),
        portionUnit: _portionUnit.text.trim().isEmpty
            ? null
            : _portionUnit.text.trim(),
        kcal: _zahl(_kcal.text) ?? 0,
        eiweiss: _zahl(_eiweiss.text),
        kohlenhydrate: _zahl(_kh.text),
        fett: _zahl(_fett.text),
        ballaststoffe: _zahl(_ballaststoffe.text),
        zucker: _zahl(_zucker.text),
        salz: _zahl(_salz.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return VrtxAlertDialog(
      title: Text(l10n.ernaehrungEintragBearbeiten),
      content: LayoutBuilder(
        builder: (context, constraints) {
          final verfuegbar = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 520.0;
          final breite = verfuegbar < 520 ? verfuegbar : 520.0;
          final feldBreite = breite >= 472 ? 230.0 : breite;
          return SizedBox(
            width: breite,
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VrtxStatusBand(
                    art: VrtxStatusArt.info,
                    text:
                        l10n.ernaehrungQuelleLabel(
                          ernaehrungQuellenLabel(widget.eintrag.quelle),
                        ) +
                        (widget.eintrag.kiKonfidenz != null
                            ? l10n.ernaehrungKonfidenzAnhang(
                                (widget.eintrag.kiKonfidenz! * 100).round(),
                              )
                            : ''),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _name,
                    decoration: InputDecoration(labelText: l10n.ernaehrungName),
                    validator: (wert) => (wert?.trim().isEmpty ?? true)
                        ? l10n.ernaehrungNameFehlt
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: feldBreite,
                        child: DropdownButtonFormField<String>(
                          initialValue: _mahlzeit,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: l10n.ernaehrungMahlzeit,
                          ),
                          items: [
                            for (final m in mahlzeiten)
                              DropdownMenuItem(
                                value: m,
                                child: Text(mahlzeitNamen[m] ?? m),
                              ),
                          ],
                          onChanged: (wert) =>
                              setState(() => _mahlzeit = wert ?? _mahlzeit),
                        ),
                      ),
                      SizedBox(
                        width: feldBreite,
                        child: OutlinedButton.icon(
                          onPressed: _datumWaehlen,
                          icon: const Icon(Icons.calendar_today_outlined),
                          label: Text(ymd(_datum)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: feldBreite,
                        child: _feld(_gramm, l10n.ernaehrungGramm),
                      ),
                      SizedBox(
                        width: feldBreite,
                        child: _feld(
                          _portionAmount,
                          l10n.ernaehrungPortionsmenge,
                        ),
                      ),
                      SizedBox(
                        width: feldBreite,
                        child: TextFormField(
                          controller: _portionUnit,
                          decoration: InputDecoration(
                            labelText: l10n.ernaehrungEinheit,
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _feld(_kcal, l10n.ernaehrungKalorienKcal, erforderlich: true),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: feldBreite,
                        child: _feld(_eiweiss, l10n.ernaehrungEiweissG),
                      ),
                      SizedBox(
                        width: feldBreite,
                        child: _feld(_kh, l10n.ernaehrungKohlenhydrateG),
                      ),
                      SizedBox(
                        width: feldBreite,
                        child: _feld(_fett, l10n.ernaehrungFettG),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: feldBreite,
                        child: _feld(
                          _ballaststoffe,
                          l10n.ernaehrungBallaststoffeG,
                        ),
                      ),
                      SizedBox(
                        width: feldBreite,
                        child: _feld(_zucker, l10n.ernaehrungZuckerG),
                      ),
                      SizedBox(
                        width: feldBreite,
                        child: _feld(_salz, l10n.ernaehrungSalzG),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.ernaehrungAbbrechen),
        ),
        FilledButton(
          onPressed: _speichern,
          child: Text(l10n.ernaehrungSpeichern),
        ),
      ],
    );
  }
}

Future<void> mahlzeitAlsVorlageSpeichern(
  BuildContext context,
  WidgetRef ref,
  String mahlzeit,
  List<DiaryEntry> eintraege,
) async {
  if (eintraege.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context).ernaehrungZuerstEintragHinzufuegen,
        ),
      ),
    );
    return;
  }
  final controller = TextEditingController();
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => VrtxAlertDialog(
      title: Text(AppLocalizations.of(ctx).ernaehrungAlsVorlageSpeichern),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(
          labelText: AppLocalizations.of(ctx).ernaehrungNameDerVorlage,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(AppLocalizations.of(ctx).ernaehrungAbbrechen),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text.trim()),
          child: Text(AppLocalizations.of(ctx).ernaehrungSpeichern),
        ),
      ],
    ),
  );
  unawaited(
    Future<void>.delayed(const Duration(milliseconds: 300), controller.dispose),
  );
  if (name == null || name.isEmpty || !context.mounted) return;
  final db = ref.read(dbProvider);
  final jetzt = clock.now();
  await db.transaction(() async {
    final id = await db
        .into(db.mealTemplates)
        .insert(
          MealTemplatesCompanion.insert(
            clientId: 'm-${jetzt.microsecondsSinceEpoch}',
            name: name,
            mahlzeit: mahlzeit,
            updatedAt: Value(jetzt),
          ),
        );
    for (var index = 0; index < eintraege.length; index++) {
      final e = eintraege[index];
      await db
          .into(db.mealTemplateItems)
          .insert(
            MealTemplateItemsCompanion.insert(
              templateId: id,
              foodId: Value(e.foodId),
              name: e.name,
              gramm: Value(e.gramm),
              portionAmount: Value(e.portionAmount),
              portionUnit: Value(e.portionUnit),
              kcal: e.kcal,
              eiweiss: Value(e.eiweiss),
              kohlenhydrate: Value(e.kohlenhydrate),
              fett: Value(e.fett),
              ballaststoffe: Value(e.ballaststoffe),
              zucker: Value(e.zucker),
              salz: Value(e.salz),
              sortIndex: Value(index),
            ),
          );
    }
  });
  unawaited(pushUngesichert(ref));
}

class MahlzeitenVorlagenBereich extends ConsumerWidget {
  final DateTime datum;
  const MahlzeitenVorlagenBereich({super.key, required this.datum});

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

  Future<void> _editor(
    BuildContext context,
    WidgetRef ref, [
    MahlzeitVorlageMitItems? vorlage,
  ]) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RezeptEditorScreen(vorlage: vorlage)),
    );
  }

  Future<void> _anwenden(
    BuildContext context,
    WidgetRef ref,
    MahlzeitVorlageMitItems v,
  ) async {
    final auswahl = await showDialog<_MahlzeitZiel>(
      context: context,
      builder: (ctx) => _MahlzeitZielDialog(
        initial: v.vorlage.mahlzeit,
        initialPortionen: v.vorlage.portionen,
      ),
    );
    if (auswahl == null || !context.mounted) return;
    final db = ref.read(dbProvider);
    final jetzt = clock.now();
    final eintraege = _rezeptAus(v).diaryEintraege(
      tagYmd: ymd(datum),
      mahlzeit: auswahl.ziel,
      zielPortionen: auswahl.portionen,
    );
    await db.transaction(() async {
      for (var index = 0; index < eintraege.length; index++) {
        final e = eintraege[index];
        await db
            .into(db.diaryEntries)
            .insert(
              DiaryEntriesCompanion.insert(
                clientId: 'e-${jetzt.microsecondsSinceEpoch}-$index',
                foodId: Value(e['foodId'] as int?),
                tagYmd: e['tagYmd'] as String,
                mahlzeit: e['mahlzeit'] as String,
                name: e['name'] as String,
                gramm: Value(e['gramm'] as double?),
                portionAmount: Value(e['portionAmount'] as double?),
                portionUnit: Value(e['portionUnit'] as String?),
                kcal: e['kcal'] as double,
                eiweiss: Value(e['eiweiss'] as double?),
                kohlenhydrate: Value(e['kohlenhydrate'] as double?),
                fett: Value(e['fett'] as double?),
                ballaststoffe: Value(e['ballaststoffe'] as double?),
                zucker: Value(e['zucker'] as double?),
                salz: Value(e['salz'] as double?),
                rezeptClientId: Value(e['rezeptClientId'] as String?),
                quelle: Value(e['quelle'] as String? ?? 'manuell'),
                kiKonfidenz: Value(e['kiKonfidenz'] as double?),
                kiHinweis: Value(e['kiHinweis'] as String?),
                updatedAt: Value(jetzt),
              ),
            );
      }
    });
    unawaited(pushUngesichert(ref));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)
                .ernaehrungRezeptHinzugefuegt(v.vorlage.name, eintraege.length),
          ),
        ),
      );
    }
  }

  Future<void> _loeschen(
    BuildContext context,
    WidgetRef ref,
    MahlzeitVorlageMitItems v,
  ) async {
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (ctx) => VrtxAlertDialog(
        title: Text(AppLocalizations.of(ctx).ernaehrungVorlageLoeschenFrage),
        content: Text(
          AppLocalizations.of(ctx)
              .ernaehrungVorlageLoeschenText(v.vorlage.name),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(ctx).ernaehrungAbbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(ctx).ernaehrungLoeschen),
          ),
        ],
      ),
    );
    if (bestaetigt != true || !context.mounted) return;
    final db = ref.read(dbProvider);
    final jetzt = clock.now();
    await db.transaction(() async {
      await (db.update(
        db.mealTemplates,
      )..where((t) => t.id.equals(v.vorlage.id))).write(
        MealTemplatesCompanion(
          deletedAt: Value(jetzt),
          updatedAt: Value(jetzt),
          synced: const Value(false),
        ),
      );
      await (db.delete(
        db.mealTemplateItems,
      )..where((t) => t.templateId.equals(v.vorlage.id))).go();
      await db.tombstone('meal_template', v.vorlage.clientId);
    });
    unawaited(pushUngesichert(ref));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final vorlagen = ref.watch(mahlzeitenVorlagenProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VrtxAbschnitt(
          l10n.ernaehrungRezepteUndVorlagen,
          beschreibung: l10n.ernaehrungRezepteBeschreibung,
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              key: const Key('rezept_neu'),
              onPressed: () => _editor(context, ref),
              icon: const Icon(Icons.add),
              label: Text(l10n.ernaehrungNeuesRezept),
            ),
            FilledButton.tonalIcon(
              key: const Key('einkaufsliste_oeffnen'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const EinkaufslisteScreen()),
              ),
              icon: const Icon(Icons.shopping_cart_outlined),
              label: Text(l10n.ernaehrungEinkaufsliste),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...vorlagen.when(
          loading: () => [const LinearProgressIndicator()],
          error: (e, s) => [Text(l10n.ernaehrungVorlagenNichtGeladen)],
          data: (liste) => [
            if (liste.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(l10n.ernaehrungKeineRezepte),
                ),
              ),
            for (final v in liste)
              Card(
                child: ListTile(
                  title: Text(v.vorlage.name),
                  subtitle: Text(
                    l10n.ernaehrungVorlageMeta(
                      v.items.length,
                      v.vorlage.portionen.toString(),
                      v.items.fold<double>(0, (s, i) => s + i.kcal).round(),
                      v.vorlage.quelle,
                    ),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (wert) {
                      if (wert == 'apply') _anwenden(context, ref, v);
                      if (wert == 'edit') _editor(context, ref, v);
                      if (wert == 'delete') _loeschen(context, ref, v);
                    },
                    itemBuilder: (ctx) => [
                      PopupMenuItem(
                        value: 'apply',
                        child: Text(
                          AppLocalizations.of(ctx).ernaehrungAufDatumAnwenden,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(
                          AppLocalizations.of(ctx).ernaehrungRezeptBearbeiten,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          AppLocalizations.of(ctx).ernaehrungVorlageLoeschen,
                        ),
                      ),
                    ],
                  ),
                  onTap: () => _anwenden(context, ref, v),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _MahlzeitZiel {
  final String ziel;
  final double portionen;

  const _MahlzeitZiel(this.ziel, this.portionen);
}

class _MahlzeitZielDialog extends StatefulWidget {
  final String initial;
  final double initialPortionen;

  const _MahlzeitZielDialog({required this.initial, this.initialPortionen = 1});

  @override
  State<_MahlzeitZielDialog> createState() => _MahlzeitZielDialogState();
}

class _MahlzeitZielDialogState extends State<_MahlzeitZielDialog> {
  late String _ziel = widget.initial;
  late final TextEditingController _portionen = TextEditingController(
    text: widget.initialPortionen.toString(),
  );
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _portionen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return VrtxAlertDialog(
      title: Text(l10n.ernaehrungZielmahlzeitWaehlen),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButton<String>(
              value: _ziel,
              isExpanded: true,
              items: [
                for (final m in mahlzeiten)
                  DropdownMenuItem(
                    value: m,
                    child: Text(mahlzeitNamen[m] ?? m),
                  ),
              ],
              onChanged: (wert) => setState(() => _ziel = wert ?? _ziel),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _portionen,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: l10n.ernaehrungGewuenschtePortionen,
              ),
              validator: (wert) {
                final zahl = double.tryParse(
                  (wert ?? '').replaceFirst(',', '.'),
                );
                return zahl == null || zahl < 0.25 || zahl > 100
                    ? l10n.ernaehrungPortionenBereich
                    : null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.ernaehrungAbbrechen),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() != true) return;
            Navigator.pop(
              context,
              _MahlzeitZiel(
                _ziel,
                double.parse(_portionen.text.replaceFirst(',', '.')),
              ),
            );
          },
          child: Text(l10n.ernaehrungAnwenden),
        ),
      ],
    );
  }
}

double? _zahl(String text) {
  final wert = text.trim().replaceFirst(',', '.');
  return wert.isEmpty ? null : double.tryParse(wert);
}

String? _validiereZahl(String? text, {bool erforderlich = false}) {
  final wert = text?.trim() ?? '';
  if (wert.isEmpty) return erforderlich ? 'Pflichtfeld' : null;
  final zahl = _zahl(wert);
  return zahl == null || zahl < 0 ? 'Ungültige Zahl' : null;
}
