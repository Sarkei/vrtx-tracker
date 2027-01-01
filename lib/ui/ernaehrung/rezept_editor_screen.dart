import 'dart:async';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ernaehrung_entwurf.dart';
import '../../core/recipe_scaling.dart';
import '../../core/util.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import '../../services/ernaehrung_ki_dienst.dart';
import '../common.dart';
import 'entwurf_dialog.dart';
import 'rezept_ki_dialog.dart';

class RezeptEditorScreen extends ConsumerStatefulWidget {
  final MahlzeitVorlageMitItems? vorlage;
  final RezeptKiErgebnis? kiErgebnis;

  const RezeptEditorScreen({super.key, this.vorlage, this.kiErgebnis});

  @override
  ConsumerState<RezeptEditorScreen> createState() => _RezeptEditorScreenState();
}

class _RezeptEditorScreenState extends ConsumerState<RezeptEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _portionen;
  late final TextEditingController _anleitung;
  late String _mahlzeit;
  late String _clientId;
  late String _quelle;
  double? _kiKonfidenz;
  String? _kiHinweis;
  List<String> _warnungen = [];
  late List<RezeptZutat> _zutaten;
  bool _speichert = false;

  @override
  void initState() {
    super.initState();
    final vorlage = widget.vorlage;
    final ki = widget.kiErgebnis;
    final initial =
        ki?.rezept ??
        (vorlage == null
            ? Rezept(
                clientId: 'r-${clock.now().microsecondsSinceEpoch}',
                name: '',
                mahlzeit: 'mittag',
                zutaten: const [],
              )
            : Rezept(
                clientId: vorlage.vorlage.clientId,
                name: vorlage.vorlage.name,
                mahlzeit: vorlage.vorlage.mahlzeit,
                portionen: vorlage.vorlage.portionen,
                anleitung: vorlage.vorlage.anleitung,
                quelle: vorlage.vorlage.quelle,
                kiKonfidenz: vorlage.vorlage.kiKonfidenz,
                kiHinweis: vorlage.vorlage.kiHinweis,
                zutaten: [
                  for (final item in vorlage.items)
                    RezeptZutat(
                      foodId: item.foodId,
                      name: item.name,
                      gramm: item.gramm,
                      portionAmount: item.portionAmount,
                      portionUnit: item.portionUnit,
                      kcal: item.kcal,
                      eiweiss: item.eiweiss,
                      kohlenhydrate: item.kohlenhydrate,
                      fett: item.fett,
                      ballaststoffe: item.ballaststoffe,
                      zucker: item.zucker,
                      salz: item.salz,
                      quelle: item.quelle,
                      kiKonfidenz: item.kiKonfidenz,
                      kiHinweis: item.kiHinweis,
                      sortIndex: item.sortIndex,
                    ),
                ],
              ));
    _clientId = initial.clientId;
    _name = TextEditingController(text: initial.name);
    _portionen = TextEditingController(text: initial.portionen.toString());
    _anleitung = TextEditingController(text: initial.anleitung ?? '');
    _mahlzeit = initial.mahlzeit;
    _quelle = initial.quelle;
    _kiKonfidenz = initial.kiKonfidenz;
    _kiHinweis = initial.kiHinweis;
    _warnungen = List.of(ki?.warnungen ?? const []);
    _zutaten = List.of(initial.zutaten);
  }

  @override
  void dispose() {
    _name.dispose();
    _portionen.dispose();
    _anleitung.dispose();
    super.dispose();
  }

  Future<void> _zutatBearbeiten([int? index]) async {
    final bestehend = index == null ? null : _zutaten[index];
    final initial =
        bestehend?.toEntwurf() ??
        const ErnaehrungEntwurf(
          name: '',
          gramm: 100,
          portionAmount: 100,
          portionUnit: 'g',
        );
    final bearbeitet = await zeigeErnaehrungEntwurfDialog(
      context,
      initial,
      titel: bestehend == null ? 'Zutat hinzufügen' : 'Zutat bearbeiten',
    );
    if (bearbeitet == null || !mounted) return;
    setState(() {
      final zutat = RezeptZutat.fromEntwurf(
        bearbeitet,
        foodId: bestehend?.foodId,
        sortIndex: bestehend?.sortIndex ?? _zutaten.length,
      );
      if (index == null) {
        _zutaten.add(zutat);
      } else {
        _zutaten[index] = zutat;
      }
    });
  }

  void _verschieben(int index, int richtung) {
    final ziel = index + richtung;
    if (ziel < 0 || ziel >= _zutaten.length) return;
    setState(() {
      final temp = _zutaten[index];
      _zutaten[index] = _zutaten[ziel];
      _zutaten[ziel] = temp;
      for (var i = 0; i < _zutaten.length; i++) {
        final zutat = _zutaten[i];
        _zutaten[i] = RezeptZutat(
          foodId: zutat.foodId,
          name: zutat.name,
          gramm: zutat.gramm,
          portionAmount: zutat.portionAmount,
          portionUnit: zutat.portionUnit,
          kcal: zutat.kcal,
          eiweiss: zutat.eiweiss,
          kohlenhydrate: zutat.kohlenhydrate,
          fett: zutat.fett,
          ballaststoffe: zutat.ballaststoffe,
          zucker: zutat.zucker,
          salz: zutat.salz,
          quelle: zutat.quelle,
          kiKonfidenz: zutat.kiKonfidenz,
          kiHinweis: zutat.kiHinweis,
          sortIndex: i,
        );
      }
    });
  }

  Future<void> _kiVorschlag() async {
    final ergebnis = await showDialog<RezeptKiErgebnis>(
      context: context,
      builder: (_) => const RezeptKiDialog(),
    );
    if (ergebnis == null || !mounted) return;
    if (_zutaten.isNotEmpty) {
      final bestaetigt = await showDialog<bool>(
        context: context,
        builder: (ctx) => VrtxAlertDialog(
          title: const Text('Aktuellen Entwurf ersetzen?'),
          content: const Text(
            'Der KI-Vorschlag ersetzt Name und Zutaten dieses noch nicht gespeicherten Entwurfs.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Ersetzen'),
            ),
          ],
        ),
      );
      if (bestaetigt != true) return;
    }
    setState(() {
      final rezept = ergebnis.rezept;
      _clientId = rezept.clientId;
      _name.text = rezept.name;
      _portionen.text = rezept.portionen.toString();
      _anleitung.text = rezept.anleitung ?? '';
      _mahlzeit = rezept.mahlzeit;
      _quelle = rezept.quelle;
      _kiKonfidenz = rezept.kiKonfidenz;
      _kiHinweis = rezept.kiHinweis;
      _warnungen = List.of(ergebnis.warnungen);
      _zutaten = List.of(rezept.zutaten);
    });
  }

  Future<void> _speichern() async {
    if (_speichert || _formKey.currentState?.validate() != true) return;
    if (_zutaten.isEmpty) {
      _meldung('Bitte mindestens eine Zutat hinzufügen.');
      return;
    }
    for (var index = 0; index < _zutaten.length; index++) {
      final fehler = _zutaten[index].toEntwurf().validierungsFehler();
      if (fehler.isNotEmpty) {
        _meldung(
          'Bitte bei „${_zutaten[index].name}“ ergänzen: ${fehler.join(', ')}.',
        );
        await _zutatBearbeiten(index);
        return;
      }
    }
    setState(() => _speichert = true);
    try {
      final db = ref.read(dbProvider);
      final jetzt = clock.now();
      final portionen = double.parse(_portionen.text.replaceFirst(',', '.'));
      await db.transaction(() async {
        final vorlagenId = widget.vorlage?.vorlage.id;
        final id =
            vorlagenId ??
            await db
                .into(db.mealTemplates)
                .insert(
                  MealTemplatesCompanion.insert(
                    clientId: _clientId,
                    name: _name.text.trim(),
                    mahlzeit: _mahlzeit,
                    portionen: Value(portionen),
                    anleitung: Value(
                      _anleitung.text.trim().isEmpty
                          ? null
                          : _anleitung.text.trim(),
                    ),
                    quelle: Value(_quelle),
                    kiKonfidenz: Value(_kiKonfidenz),
                    kiHinweis: Value(_kiHinweis),
                    updatedAt: Value(jetzt),
                    synced: const Value(false),
                  ),
                );
        if (vorlagenId != null) {
          await (db.update(
            db.mealTemplates,
          )..where((t) => t.id.equals(vorlagenId))).write(
            MealTemplatesCompanion(
              name: Value(_name.text.trim()),
              mahlzeit: Value(_mahlzeit),
              portionen: Value(portionen),
              anleitung: Value(
                _anleitung.text.trim().isEmpty ? null : _anleitung.text.trim(),
              ),
              quelle: Value(_quelle),
              kiKonfidenz: Value(_kiKonfidenz),
              kiHinweis: Value(_kiHinweis),
              updatedAt: Value(jetzt),
              synced: const Value(false),
            ),
          );
          await (db.delete(
            db.mealTemplateItems,
          )..where((t) => t.templateId.equals(vorlagenId))).go();
        }
        for (var index = 0; index < _zutaten.length; index++) {
          final zutat = _zutaten[index];
          await db
              .into(db.mealTemplateItems)
              .insert(
                MealTemplateItemsCompanion.insert(
                  templateId: id,
                  foodId: Value(zutat.foodId),
                  name: zutat.name,
                  gramm: Value(zutat.gramm),
                  portionAmount: Value(zutat.portionAmount),
                  portionUnit: Value(zutat.portionUnit),
                  kcal: zutat.kcal!,
                  eiweiss: Value(zutat.eiweiss),
                  kohlenhydrate: Value(zutat.kohlenhydrate),
                  fett: Value(zutat.fett),
                  ballaststoffe: Value(zutat.ballaststoffe),
                  zucker: Value(zutat.zucker),
                  salz: Value(zutat.salz),
                  quelle: Value(zutat.quelle),
                  kiKonfidenz: Value(zutat.kiKonfidenz),
                  kiHinweis: Value(zutat.kiHinweis),
                  sortIndex: Value(index),
                ),
              );
        }
      });
      unawaited(pushUngesichert(ref));
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) _meldung('Das Rezept konnte nicht gespeichert werden.');
    } finally {
      if (mounted) setState(() => _speichert = false);
    }
  }

  void _meldung(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final vollstaendig =
        _zutaten.isNotEmpty && _zutaten.every((z) => z.kcal != null);
    final summe = _zutaten.fold<double>(0, (s, z) => s + (z.kcal ?? 0));
    final portionen =
        double.tryParse(_portionen.text.replaceFirst(',', '.')) ?? 1;
    Widget portionenFeld() => TextFormField(
      controller: _portionen,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(labelText: 'Portionen im Rezept'),
      validator: (wert) {
        final zahl = double.tryParse((wert ?? '').replaceFirst(',', '.'));
        return zahl == null || zahl < 0.25 || zahl > 100
            ? '0,25 bis 100 Portionen'
            : null;
      },
    );
    Widget mahlzeitFeld() => DropdownButtonFormField<String>(
      initialValue: _mahlzeit,
      decoration: const InputDecoration(labelText: 'Mahlzeit'),
      items: [
        for (final m in mahlzeiten)
          DropdownMenuItem(value: m, child: Text(mahlzeitNamen[m] ?? m)),
      ],
      onChanged: (wert) => setState(() => _mahlzeit = wert ?? _mahlzeit),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.vorlage == null ? 'Rezept erstellen' : 'Rezept bearbeiten',
        ),
        actions: [
          IconButton(
            key: const Key('rezept_speichern'),
            tooltip: 'Rezept speichern',
            onPressed: _speichert ? null : _speichern,
            icon: const Icon(Icons.save_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  VrtxStatusBand(
                    art: VrtxStatusArt.info,
                    text:
                        'Quelle: ${ernaehrungQuellenLabel(_quelle)}'
                        '${_kiKonfidenz != null ? ' · Konfidenz ${(_kiKonfidenz! * 100).round()} %' : ''}. Werte vor dem Speichern prüfen.',
                  ),
                  if (_kiHinweis != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _kiHinweis!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  for (final warnung in _warnungen)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: VrtxStatusBand(
                        art: VrtxStatusArt.fehler,
                        text: warnung,
                      ),
                    ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _name,
                    decoration: const InputDecoration(labelText: 'Rezeptname'),
                    validator: (wert) =>
                        (wert?.trim().isEmpty ?? true) ? 'Pflichtfeld' : null,
                  ),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth < 600) {
                        return Column(
                          children: [
                            portionenFeld(),
                            const SizedBox(height: 8),
                            mahlzeitFeld(),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: portionenFeld()),
                          const SizedBox(width: 12),
                          Expanded(child: mahlzeitFeld()),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _anleitung,
                    minLines: 2,
                    maxLines: 5,
                    maxLength: 20000,
                    decoration: const InputDecoration(
                      labelText: 'Zubereitung, optional',
                    ),
                  ),
                  Text(
                    vollstaendig
                        ? 'Gesamt ${summe.round()} kcal · je Portion ${(summe / portionen).round()} kcal'
                        : 'Kalorienangaben unvollständig. Fehlende Werte werden nicht als 0 gezählt.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () => _zutatBearbeiten(),
                        icon: const Icon(Icons.add),
                        label: const Text('Zutat hinzufügen'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _kiVorschlag,
                        icon: const Icon(Icons.auto_awesome),
                        label: const Text('Mit KI vorschlagen'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (var index = 0; index < _zutaten.length; index++) ...[
                    Card(
                      child: ListTile(
                        title: Text(_zutaten[index].name),
                        subtitle: Text(
                          '${_zutaten[index].gramm?.toStringAsFixed(0) ?? _zutaten[index].portionAmount?.toString() ?? '?'} '
                          '${_zutaten[index].gramm != null ? 'g' : _zutaten[index].portionUnit ?? ''} · '
                          '${_zutaten[index].kcal?.toStringAsFixed(0) ?? 'Kcal fehlen'} · '
                          '${ernaehrungQuellenLabel(_zutaten[index].quelle)}',
                        ),
                        onTap: () => _zutatBearbeiten(index),
                        trailing: PopupMenuButton<String>(
                          tooltip: 'Zutat ändern',
                          onSelected: (wert) {
                            if (wert == 'up') _verschieben(index, -1);
                            if (wert == 'down') _verschieben(index, 1);
                            if (wert == 'delete') {
                              setState(() => _zutaten.removeAt(index));
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'up',
                              enabled: index > 0,
                              child: const Text('Nach oben'),
                            ),
                            PopupMenuItem(
                              value: 'down',
                              enabled: index < _zutaten.length - 1,
                              child: const Text('Nach unten'),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Zutat entfernen'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
