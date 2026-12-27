import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';
import '../../core/nutrition_parser.dart';
import '../../core/util.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import '../common.dart';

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
  await (db.update(db.diaryEntries)..where((t) => t.id.equals(eintrag.id)))
      .write(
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
      const SnackBar(content: Text('Eintrag aktualisiert.')),
    );
  }
}

Future<void> diaryEntryLoeschen(
  BuildContext context,
  WidgetRef ref,
  DiaryEntry eintrag,
) async {
  final bestaetigt = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Eintrag löschen?'),
      content: Text('„${eintrag.name}“ wird aus dem Tagebuch entfernt.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Löschen')),
      ],
    ),
  );
  if (bestaetigt != true || !context.mounted) return;
  final db = ref.read(dbProvider);
  final jetzt = clock.now();
  await db.transaction(() async {
    await (db.update(db.diaryEntries)..where((t) => t.id.equals(eintrag.id)))
        .write(
      DiaryEntriesCompanion(
        deletedAt: Value(jetzt),
        updatedAt: Value(jetzt),
        synced: const Value(false),
      ),
    );
    await db.tombstone('diary', eintrag.clientId);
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
    _portionAmount =
        TextEditingController(text: e.portionAmount?.toString() ?? '');
    _portionUnit = TextEditingController(text: e.portionUnit ?? '');
    _kcal = TextEditingController(text: e.kcal.toString());
    _eiweiss = TextEditingController(text: e.eiweiss?.toString() ?? '');
    _kh = TextEditingController(text: e.kohlenhydrate?.toString() ?? '');
    _fett = TextEditingController(text: e.fett?.toString() ?? '');
    _ballaststoffe =
        TextEditingController(text: e.ballaststoffe?.toString() ?? '');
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
      _salz
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  TextFormField _feld(TextEditingController controller, String label,
      {bool erforderlich = false}) {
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
        ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Eintrag bearbeiten'),
      content: LayoutBuilder(
        builder: (context, constraints) {
          final verfuegbar =
              constraints.maxWidth.isFinite ? constraints.maxWidth : 520.0;
          final breite = verfuegbar < 520 ? verfuegbar : 520.0;
          final feldBreite = breite >= 472 ? 230.0 : breite;
          return SizedBox(
            width: breite,
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Name'),
                      validator: (wert) =>
                          (wert?.trim().isEmpty ?? true) ? 'Name fehlt.' : null,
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
                            decoration:
                                const InputDecoration(labelText: 'Mahlzeit'),
                            items: [
                              for (final m in mahlzeiten)
                                DropdownMenuItem(
                                    value: m,
                                    child: Text(mahlzeitNamen[m] ?? m)),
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
                            width: feldBreite, child: _feld(_gramm, 'Gramm')),
                        SizedBox(
                            width: feldBreite,
                            child: _feld(_portionAmount, 'Portionsmenge')),
                        SizedBox(
                          width: feldBreite,
                          child: TextFormField(
                            controller: _portionUnit,
                            decoration: const InputDecoration(
                                labelText: 'Einheit', isDense: true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _feld(_kcal, 'Kalorien in kcal', erforderlich: true),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                            width: feldBreite,
                            child: _feld(_eiweiss, 'Eiweiß g')),
                        SizedBox(
                            width: feldBreite,
                            child: _feld(_kh, 'Kohlenhydrate g')),
                        SizedBox(
                            width: feldBreite, child: _feld(_fett, 'Fett g')),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                            width: feldBreite,
                            child: _feld(_ballaststoffe, 'Ballaststoffe g')),
                        SizedBox(
                            width: feldBreite,
                            child: _feld(_zucker, 'Zucker g')),
                        SizedBox(
                            width: feldBreite, child: _feld(_salz, 'Salz g')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Abbrechen')),
        FilledButton(onPressed: _speichern, child: const Text('Speichern')),
      ],
    );
  }
}

class SchnellErfassung extends ConsumerStatefulWidget {
  final DateTime datum;
  const SchnellErfassung({super.key, required this.datum});

  @override
  ConsumerState<SchnellErfassung> createState() => _SchnellErfassungState();
}

class _SchnellErfassungState extends ConsumerState<SchnellErfassung> {
  final _text = TextEditingController();
  String _mahlzeit = 'fruehstueck';
  String? _status;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pruefen() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final db = ref.read(dbProvider);
      final foods = await db.lebensmittelSuchen('');
      if (!mounted) return;
      final refs = foods
          .map((f) => NutritionFoodRef(
                name: f.name,
                portionG: f.portionG,
                portionLabel: f.portionLabel,
              ))
          .toList();
      final parsed = parseNutritionText(_text.text, refs);
      if (!parsed.erkannt || parsed.food == null || parsed.gramm == null) {
        setState(() => _status =
            parsed.fehler ?? 'Der Eintrag konnte nicht gelesen werden.');
        return;
      }
      final food = foods.firstWhere((f) => f.name == parsed.food!.name);
      final gramm = parsed.gramm!;
      final werte = _Werterechner(food, gramm);
      final bestaetigt = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Eintrag bestätigen'),
          content: Text(
            '${food.name}\n${parsed.amount.toStringAsFixed(parsed.amount % 1 == 0 ? 0 : 1)} ${parsed.unit}${gramm > 0 ? ' · ${gramm.toStringAsFixed(0)} g' : ''}\n\n${werte.kcal.round()} kcal · Eiweiß ${_rund(werte.eiweiss)} g · KH ${_rund(werte.kh)} g · Fett ${_rund(werte.fett)} g\nBallaststoffe ${_rund(werte.ballaststoffe)} g · Zucker ${_rund(werte.zucker)} g · Salz ${_rund(werte.salz)} g',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Abbrechen')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Hinzufügen')),
          ],
        ),
      );
      if (bestaetigt != true || !mounted) return;
      final jetzt = clock.now();
      await db.into(db.diaryEntries).insert(DiaryEntriesCompanion.insert(
            clientId: 'e-${jetzt.microsecondsSinceEpoch}',
            foodId: Value(food.id),
            tagYmd: ymd(widget.datum),
            mahlzeit: _mahlzeit,
            name: food.name,
            gramm: Value(gramm),
            portionAmount: Value(parsed.amount),
            portionUnit: Value(parsed.unit),
            kcal: werte.kcal,
            eiweiss: Value(werte.eiweiss),
            kohlenhydrate: Value(werte.kh),
            fett: Value(werte.fett),
            ballaststoffe: Value(werte.ballaststoffe),
            zucker: Value(werte.zucker),
            salz: Value(werte.salz),
            updatedAt: Value(jetzt),
          ));
      unawaited(pushUngesichert(ref));
      _text.clear();
      if (mounted) setState(() => _status = 'Eintrag hinzugefügt.');
    } catch (_) {
      if (mounted) {
        setState(
            () => _status = 'Der Eintrag konnte nicht gespeichert werden.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Schnellerfassung',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text(
                'Beispiel: 150 g Haferflocken. Nährwerte stammen nur aus deinem gespeicherten Lebensmittel.'),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final eingabe = TextField(
                  controller: _text,
                  onSubmitted: (_) => _pruefen(),
                  decoration: const InputDecoration(
                    labelText: 'Menge und Lebensmittel',
                    hintText: '150 g Haferflocken',
                  ),
                );
                final auswahl = DropdownButton<String>(
                  value: _mahlzeit,
                  items: [
                    for (final m in mahlzeiten)
                      DropdownMenuItem(
                          value: m, child: Text(mahlzeitNamen[m] ?? m)),
                  ],
                  onChanged: (wert) =>
                      setState(() => _mahlzeit = wert ?? _mahlzeit),
                );
                if (constraints.maxWidth < 560) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      eingabe,
                      const SizedBox(height: 8),
                      Align(alignment: Alignment.centerLeft, child: auswahl),
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: eingabe),
                    const SizedBox(width: 12),
                    auswahl,
                  ],
                );
              },
            ),
            if (_status != null) ...[
              const SizedBox(height: 8),
              Text(_status!, style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: _busy ? null : _pruefen,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check),
                label: const Text('Prüfen und hinzufügen'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Werterechner {
  final double kcal;
  final double? eiweiss;
  final double? kh;
  final double? fett;
  final double? ballaststoffe;
  final double? zucker;
  final double? salz;

  _Werterechner(Food food, double gramm)
      : kcal = food.kcal100 * gramm / 100,
        eiweiss =
            food.eiweiss100 == null ? null : food.eiweiss100! * gramm / 100,
        kh = food.kohlen100 == null ? null : food.kohlen100! * gramm / 100,
        fett = food.fett100 == null ? null : food.fett100! * gramm / 100,
        ballaststoffe = food.ballaststoffe100 == null
            ? null
            : food.ballaststoffe100! * gramm / 100,
        zucker = food.zucker100 == null ? null : food.zucker100! * gramm / 100,
        salz = food.salz100 == null ? null : food.salz100! * gramm / 100;
}

Future<void> mahlzeitAlsVorlageSpeichern(
  BuildContext context,
  WidgetRef ref,
  String mahlzeit,
  List<DiaryEntry> eintraege,
) async {
  if (eintraege.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content:
              Text('Füge zuerst mindestens einen Eintrag zur Mahlzeit hinzu.')),
    );
    return;
  }
  final controller = TextEditingController();
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Mahlzeit als Vorlage speichern'),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Name der Vorlage'),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Abbrechen')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text.trim()),
          child: const Text('Speichern'),
        ),
      ],
    ),
  );
  unawaited(Future<void>.delayed(
      const Duration(milliseconds: 300), controller.dispose));
  if (name == null || name.isEmpty || !context.mounted) return;
  final db = ref.read(dbProvider);
  final jetzt = clock.now();
  await db.transaction(() async {
    final id =
        await db.into(db.mealTemplates).insert(MealTemplatesCompanion.insert(
              clientId: 'm-${jetzt.microsecondsSinceEpoch}',
              name: name,
              mahlzeit: mahlzeit,
              updatedAt: Value(jetzt),
            ));
    for (var index = 0; index < eintraege.length; index++) {
      final e = eintraege[index];
      await db
          .into(db.mealTemplateItems)
          .insert(MealTemplateItemsCompanion.insert(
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
          ));
    }
  });
  unawaited(pushUngesichert(ref));
}

class MahlzeitenVorlagenBereich extends ConsumerWidget {
  final DateTime datum;
  const MahlzeitenVorlagenBereich({super.key, required this.datum});

  Future<void> _anwenden(
      BuildContext context, WidgetRef ref, MahlzeitVorlageMitItems v) async {
    final ziel = await showDialog<String>(
      context: context,
      builder: (ctx) => _MahlzeitZielDialog(initial: v.vorlage.mahlzeit),
    );
    if (ziel == null || !context.mounted) return;
    final db = ref.read(dbProvider);
    final jetzt = clock.now();
    await db.transaction(() async {
      for (var index = 0; index < v.items.length; index++) {
        final i = v.items[index];
        await db.into(db.diaryEntries).insert(DiaryEntriesCompanion.insert(
              clientId: 'e-${jetzt.microsecondsSinceEpoch}-$index',
              foodId: Value(i.foodId),
              tagYmd: ymd(datum),
              mahlzeit: ziel,
              name: i.name,
              gramm: Value(i.gramm),
              portionAmount: Value(i.portionAmount),
              portionUnit: Value(i.portionUnit),
              kcal: i.kcal,
              eiweiss: Value(i.eiweiss),
              kohlenhydrate: Value(i.kohlenhydrate),
              fett: Value(i.fett),
              ballaststoffe: Value(i.ballaststoffe),
              zucker: Value(i.zucker),
              salz: Value(i.salz),
              updatedAt: Value(jetzt),
            ));
      }
    });
    unawaited(pushUngesichert(ref));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Vorlage „${v.vorlage.name}“ hinzugefügt.')),
      );
    }
  }

  Future<void> _loeschen(
      BuildContext context, WidgetRef ref, MahlzeitVorlageMitItems v) async {
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mahlzeitenvorlage löschen?'),
        content: Text(
            '„${v.vorlage.name}“ wird entfernt. Tagebucheinträge bleiben erhalten.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Löschen')),
        ],
      ),
    );
    if (bestaetigt != true || !context.mounted) return;
    final db = ref.read(dbProvider);
    final jetzt = clock.now();
    await db.transaction(() async {
      await (db.update(db.mealTemplates)
            ..where((t) => t.id.equals(v.vorlage.id)))
          .write(
        MealTemplatesCompanion(
          deletedAt: Value(jetzt),
          updatedAt: Value(jetzt),
          synced: const Value(false),
        ),
      );
      await (db.delete(db.mealTemplateItems)
            ..where((t) => t.templateId.equals(v.vorlage.id)))
          .go();
      await db.tombstone('meal_template', v.vorlage.clientId);
    });
    unawaited(pushUngesichert(ref));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vorlagen = ref.watch(mahlzeitenVorlagenProvider);
    return vorlagen.when(
      loading: () => const LinearProgressIndicator(),
      error: (e, s) =>
          const Text('Mahlzeitenvorlagen konnten nicht geladen werden.'),
      data: (liste) {
        if (liste.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const VrtxAbschnitt('Mahlzeitenvorlagen',
                beschreibung:
                    'Gespeicherte Kombinationen mit einem Tipp auf das ausgewählte Datum anwenden.'),
            for (final v in liste)
              Card(
                child: ListTile(
                  title: Text(v.vorlage.name),
                  subtitle: Text(
                    '${v.items.length} Einträge · ${v.items.fold<double>(0, (s, i) => s + i.kcal).round()} kcal',
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (wert) {
                      if (wert == 'apply') _anwenden(context, ref, v);
                      if (wert == 'delete') _loeschen(context, ref, v);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                          value: 'apply', child: Text('Auf Datum anwenden')),
                      PopupMenuItem(
                          value: 'delete', child: Text('Vorlage löschen')),
                    ],
                  ),
                  onTap: () => _anwenden(context, ref, v),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MahlzeitZielDialog extends StatefulWidget {
  final String initial;
  const _MahlzeitZielDialog({required this.initial});

  @override
  State<_MahlzeitZielDialog> createState() => _MahlzeitZielDialogState();
}

class _MahlzeitZielDialogState extends State<_MahlzeitZielDialog> {
  late String _ziel = widget.initial;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Zielmahlzeit wählen'),
      content: DropdownButton<String>(
        value: _ziel,
        isExpanded: true,
        items: [
          for (final m in mahlzeiten)
            DropdownMenuItem(value: m, child: Text(mahlzeitNamen[m] ?? m)),
        ],
        onChanged: (wert) => setState(() => _ziel = wert ?? _ziel),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Abbrechen')),
        FilledButton(
            onPressed: () => Navigator.pop(context, _ziel),
            child: const Text('Anwenden')),
      ],
    );
  }
}

String _rund(double? wert) => wert?.toStringAsFixed(1) ?? '–';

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
