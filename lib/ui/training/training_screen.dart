import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';

import '../../core/util.dart';
import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';
import '../common.dart';
import 'session_screen.dart';

/// Trainingsbereich: Pläne anlegen und bearbeiten, heutige Einheit starten,
/// Verlauf der absolvierten Einheiten.
class TrainingScreen extends ConsumerWidget {
  const TrainingScreen({super.key});

  @override
  Widget build(BuildContext context, ref) {
    final plaene = ref.watch(plaeneProvider);
    final verlauf = ref.watch(sessionsVerlaufProvider);
    final heute = clock.now().weekday;
    final konto = ref.watch(einstellungenProvider).authModus.istKonto;

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => _planDialog(context, ref),
        tooltip: 'Neuen Trainingsplan anlegen',
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 1180,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            VrtxSeitenKopf(
              titel: AppLocalizations.of(context).navTraining,
              beschreibung: 'Plane deine Woche und starte eine Einheit. Alle Pläne und Verläufe funktionieren lokal.',
            ),
            const VrtxAbschnitt('Trainingspläne'),
            plaene.when(
              data: (liste) => Column(
                children: [
                  if (liste.isEmpty)
                    VrtxLeerZustand(
                      icon: Icons.fitness_center_outlined,
                      titel: 'Noch kein Trainingsplan',
                      text: 'Lege einen Plan an, zum Beispiel Push/Pull/Beine, und verteile die Einheiten auf deine Wochentage.',
                      aktionsText: 'Ersten Plan anlegen',
                      onPressed: () => _planDialog(context, ref),
                    ),
                  for (final p in liste) ...[
                    _PlanKarte(
                      plan: p,
                      heute: heute,
                      onEdit: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PlanEditorScreen(planMitTagen: p),
                        ),
                      ),
                      onStart: (tag) => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              SessionScreen(planId: p.plan.id, tag: tag),
                        ),
                      ),
                      onDelete: () async {
                        final bestaetigt = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => VrtxAlertDialog(
                            title: const Text('Trainingsplan löschen?'),
                            content: Text(
                              '„${p.plan.name}“ und die zugehörigen Plan-Tage werden gelöscht. Absolvierte Einheiten bleiben erhalten.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Abbrechen'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Löschen'),
                              ),
                            ],
                          ),
                        );
                        if (bestaetigt != true || !context.mounted) return;
                        final db = ref.read(dbProvider);
                        final tage = await (db.select(
                          db.planDays,
                        )..where((t) => t.planId.equals(p.plan.id))).get();
                        for (final tag in tage) {
                          await (db.delete(
                            db.planExercises,
                          )..where((t) => t.dayId.equals(tag.id))).go();
                        }
                        await (db.delete(
                          db.planDays,
                        )..where((t) => t.planId.equals(p.plan.id))).go();
                        await (db.delete(
                          db.workoutPlans,
                        )..where((t) => t.id.equals(p.plan.id))).go();
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => const VrtxStatusBand(
                art: VrtxStatusArt.fehler,
                text: 'Die Daten konnten nicht geladen werden. Bitte öffne den Bereich erneut.',
              ),
            ),
            const VrtxAbschnitt('Verlauf'),
            verlauf.when(
              data: (liste) => Column(
                children: [
                  if (liste.isEmpty)
                    const VrtxLeerZustand(
                      icon: Icons.history_outlined,
                      titel: 'Noch keine abgeschlossenen Einheiten',
                      text: 'Starte oben eine geplante Trainingseinheit. Nach dem Abschluss erscheint sie hier mit Datum und Dauer.',
                    ),
                  for (final s in liste.take(20)) ...[
                    Card(
                      child: ListTile(
                        title: Text(s.name),
                        subtitle: Text(
                          '${s.startedAt.day}.${s.startedAt.month}.${s.startedAt.year}'
                          '${s.endedAt != null ? ' · ${dauerText(s.endedAt!.difference(s.startedAt).inSeconds)}' : ' · läuft'}',
                        ),
                        trailing: Tooltip(
                          message: !konto
                              ? 'Lokal gespeichert'
                              : s.synced
                              ? 'Mit dem VRTX-Konto synchronisiert'
                              : 'Synchronisation ausstehend',
                          child: Icon(
                            !konto
                                ? Icons.phone_iphone
                                : s.synced
                                ? Icons.cloud_done_outlined
                                : Icons.cloud_upload_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
              loading: () => const SizedBox.shrink(),
              error: (e, _) => const VrtxStatusBand(
                art: VrtxStatusArt.fehler,
                text: 'Die Daten konnten nicht geladen werden. Bitte öffne den Bereich erneut.',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _planDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final db = ref.read(dbProvider);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => VrtxAlertDialog(
        title: const Text('Neuer Trainingsplan'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Name, z. B. Push/Pull/Beine',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Anlegen'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    final id = await db
        .into(db.workoutPlans)
        .insert(WorkoutPlansCompanion.insert(name: name));
    if (context.mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PlanEditorScreen(planId: id, planName: name),
        ),
      );
    }
  }
}

class _PlanKarte extends StatelessWidget {
  final PlanMitTagen plan;
  final int heute;
  final VoidCallback onEdit;
  final void Function(PlanDay tag) onStart;
  final VoidCallback onDelete;

  const _PlanKarte({
    required this.plan,
    required this.heute,
    required this.onEdit,
    required this.onStart,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    plan.plan.name,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                PopupMenuEntryHelper.menu(context, onEdit, onDelete),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in plan.tage)
                  ActionChip(
                    label: Text(
                      wochentage[tag.weekday - 1].substring(0, 2),
                      style: TextStyle(
                        color: tag.weekday == heute ? scheme.onPrimary : null,
                      ),
                    ),
                    backgroundColor: tag.weekday == heute
                        ? scheme.primary
                        : null,
                    onPressed: () => onStart(tag),
                  ),
              ],
            ),
            if (plan.tage.isEmpty)
              Text(
                'Noch keine Tage. Bearbeiten zum Hinzufügen.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}

class PopupMenuEntryHelper {
  static Widget menu(
    BuildContext context,
    VoidCallback onEdit,
    VoidCallback onDelete,
  ) {
    return PopupMenuButton<String>(
      onSelected: (wert) {
        if (wert == 'edit') onEdit();
        if (wert == 'loeschen') onDelete();
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
        PopupMenuItem(value: 'loeschen', child: Text('Löschen')),
      ],
    );
  }
}

/// Editor für Plan, Wochentage und Übungen.
class PlanEditorScreen extends ConsumerStatefulWidget {
  final int? planId;
  final String planName;
  final PlanMitTagen? planMitTagen;

  const PlanEditorScreen({
    super.key,
    this.planId,
    this.planName = 'Plan',
    this.planMitTagen,
  });

  @override
  ConsumerState<PlanEditorScreen> createState() => _PlanEditorScreenState();
}

class _PlanEditorScreenState extends ConsumerState<PlanEditorScreen> {
  int get _planId => widget.planMitTagen?.plan.id ?? widget.planId ?? 0;

  @override
  Widget build(BuildContext context) {
    final tage = ref.watch(_tageProvider(_planId));
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.planMitTagen?.plan.name ?? widget.planName),
      ),
      body: tage.when(
        data: (liste) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final tag in liste) _TagKarte(planId: _planId, tag: tag),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () => _tagHinzu(context),
              icon: const Icon(Icons.add),
              label: const Text('Wochentag hinzufügen'),
            ),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Fehler: $e')),
      ),
    );
  }

  Future<void> _tagHinzu(BuildContext context) async {
    final db = ref.read(dbProvider);
    int? wochentag = await showDialog<int>(
      context: context,
      builder: (ctx) => VrtxAlertDialog(
        title: const Text('Welcher Wochentag?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i <= 7; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(wochentage[i - 1]),
                onTap: () => Navigator.pop(ctx, i),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Abbrechen'),
          ),
        ],
      ),
    );
    if (wochentag == null) return;
    await db
        .into(db.planDays)
        .insert(PlanDaysCompanion.insert(planId: _planId, weekday: wochentag));
    ref.invalidate(_tageProvider(_planId));
  }
}

final _tageProvider = StreamProvider.family.autoDispose<List<PlanDay>, int>((
  ref,
  planId,
) {
  final db = ref.watch(dbProvider);
  return (db.select(db.planDays)
        ..where((t) => t.planId.equals(planId))
        ..orderBy([(t) => OrderingTerm.asc(t.weekday)]))
      .watch();
});

class _TagKarte extends ConsumerWidget {
  final int planId;
  final PlanDay tag;
  const _TagKarte({required this.planId, required this.tag});

  @override
  Widget build(BuildContext context, ref) {
    final uebungen = ref.watch(_uebungenProvider(tag.id));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    wochentage[tag.weekday - 1] +
                        (tag.label != null ? ' · ${tag.label}' : ''),
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  tooltip: 'Tag benennen',
                  onPressed: () async {
                    final c = TextEditingController(text: tag.label ?? '');
                    final text = await showDialog<String>(
                      context: context,
                      builder: (ctx) => VrtxAlertDialog(
                        title: Text('${wochentage[tag.weekday - 1]} benennen'),
                        content: TextField(
                          controller: c,
                          decoration: const InputDecoration(
                            hintText: 'z. B. Push',
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Abbrechen'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, c.text.trim()),
                            child: const Text('Speichern'),
                          ),
                        ],
                      ),
                    );
                    if (text != null) {
                      final db = ref.read(dbProvider);
                      await (db.update(
                        db.planDays,
                      )..where((t) => t.id.equals(tag.id))).write(
                        PlanDaysCompanion(
                          label: Value(text.isEmpty ? null : text),
                        ),
                      );
                    }
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20),
                  tooltip: 'Tag löschen',
                  onPressed: () async {
                    final db = ref.read(dbProvider);
                    await (db.delete(
                      db.planExercises,
                    )..where((t) => t.dayId.equals(tag.id))).go();
                    await (db.delete(
                      db.planDays,
                    )..where((t) => t.id.equals(tag.id))).go();
                  },
                ),
              ],
            ),
            uebungen.when(
              data: (liste) => Column(
                children: [
                  for (final u in liste)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(u.name),
                      subtitle: Text(
                        '${u.sets} x ${u.reps}'
                        '${u.weightKg != null ? ' · ${u.weightKg} kg' : ''}'
                        ' · Pause ${u.restSec}s',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () async {
                          final db = ref.read(dbProvider);
                          await (db.delete(
                            db.planExercises,
                          )..where((t) => t.id.equals(u.id))).go();
                        },
                      ),
                    ),
                ],
              ),
              loading: () => const SizedBox.shrink(),
              error: (e, _) => const VrtxStatusBand(
                art: VrtxStatusArt.fehler,
                text: 'Die Daten konnten nicht geladen werden. Bitte öffne den Bereich erneut.',
              ),
            ),
            TextButton.icon(
              onPressed: () => _uebungHinzu(context, ref, tag.id),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Übung hinzufügen'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _uebungHinzu(
    BuildContext context,
    WidgetRef ref,
    int dayId,
  ) async {
    final name = TextEditingController();
    final saetze = TextEditingController(text: '3');
    final wdhs = TextEditingController(text: '10');
    final gewicht = TextEditingController();
    final pause = TextEditingController(text: '90');
    final db = ref.read(dbProvider);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => VrtxAlertDialog(
        title: const Text('Übung hinzufügen'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Übung'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: saetze,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Sätze'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: wdhs,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Wdh.'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: gewicht,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'kg (optional)',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: pause,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Pause s'),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hinzufügen'),
          ),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    await db
        .into(db.planExercises)
        .insert(
          PlanExercisesCompanion.insert(
            dayId: dayId,
            name: name.text.trim(),
            sortIndex: clock.now().millisecondsSinceEpoch,
            sets: Value(int.tryParse(saetze.text) ?? 3),
            reps: Value(int.tryParse(wdhs.text) ?? 10),
            weightKg: Value(
              double.tryParse(gewicht.text.replaceFirst(',', '.')),
            ),
            restSec: Value(int.tryParse(pause.text) ?? 90),
          ),
        );
  }
}

final _uebungenProvider = StreamProvider.family
    .autoDispose<List<PlanExercise>, int>((ref, dayId) {
      final db = ref.watch(dbProvider);
      return (db.select(db.planExercises)
            ..where((t) => t.dayId.equals(dayId))
            ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
          .watch();
    });
