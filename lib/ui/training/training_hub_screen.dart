import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:clock/clock.dart';

import '../../core/util.dart';
import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';
import '../cardio/cardio_screen.dart';
import '../common.dart';
import '../einstellungen/einstellungen_action.dart';
import 'guided_session_screen.dart';
import 'plan_generator_dialog.dart';
import 'session_screen.dart';
import 'structured_template_editor_screen.dart';
import 'training_session_navigation.dart';
import 'training_screen.dart' show PlanEditorScreen;
import 'verletzungs_karte.dart';

/// Dark-Lab-Trainingszentrale: aktive Einheit, Vorlagen, Pläne und Verlauf.
class TrainingHubScreen extends ConsumerStatefulWidget {
  const TrainingHubScreen({super.key});

  @override
  ConsumerState<TrainingHubScreen> createState() => _TrainingHubScreenState();
}

class _TrainingHubScreenState extends ConsumerState<TrainingHubScreen> {
  String _bereich = 'kraft';
  static const _wochentage = [
    'Montag',
    'Dienstag',
    'Mittwoch',
    'Donnerstag',
    'Freitag',
    'Samstag',
    'Sonntag',
  ];

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _generator(BuildContext context) async {
    final ergebnis = await Navigator.of(context).push<(int, String)>(
      MaterialPageRoute<(int, String)>(
        builder: (_) => const PlanGeneratorDialog(),
      ),
    );
    if (ergebnis == null || !context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PlanEditorScreen(planId: ergebnis.$1, planName: ergebnis.$2),
      ),
    );
  }

  Future<void> _neuerManuellerPlan(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => VrtxAlertDialog(
        title: const Text('Neuer manueller Trainingsplan'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Planname',
            hintText: 'z. B. Push/Pull/Beine',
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
    unawaited(
      Future<void>.delayed(
        const Duration(milliseconds: 300),
        controller.dispose,
      ),
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    final db = ref.read(dbProvider);
    final id = await db
        .into(db.workoutPlans)
        .insert(
          WorkoutPlansCompanion.insert(
            name: name,
            adaptive: const Value(false),
          ),
        );
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlanEditorScreen(planId: id, planName: name),
      ),
    );
  }

  Future<void> _deleteTemplate(
    BuildContext context,
    WidgetRef ref,
    VorlageMitUebungen v,
  ) async {
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (ctx) => VrtxAlertDialog(
        title: const Text('Trainingsvorlage löschen?'),
        content: Text(
          '„${v.vorlage.name}“ wird entfernt. Absolvierte Einheiten bleiben erhalten.',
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
    final jetzt = clock.now();
    await db.transaction(() async {
      await (db.update(
        db.workoutTemplates,
      )..where((t) => t.id.equals(v.vorlage.id))).write(
        WorkoutTemplatesCompanion(
          deletedAt: Value(jetzt),
          updatedAt: Value(jetzt),
          synced: const Value(false),
        ),
      );
      await (db.delete(
        db.templateExercises,
      )..where((t) => t.templateId.equals(v.vorlage.id))).go();
      await db.tombstone('training_template', v.vorlage.clientId);
    });
    unawaited(pushUngesichert(ref));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'kraft',
                    icon: const Icon(Icons.fitness_center_outlined),
                    label: Text(l10n.trainingKraft),
                  ),
                  ButtonSegment(
                    value: 'cardio',
                    icon: const Icon(Icons.directions_run_outlined),
                    label: Text(l10n.trainingCardio),
                  ),
                ],
                selected: {_bereich},
                onSelectionChanged: (auswahl) =>
                    setState(() => _bereich = auswahl.first),
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _bereich == 'kraft' ? 0 : 1,
                children: [_kraftSeite(context), const CardioScreen()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kraftSeite(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final e = ref.watch(einstellungenProvider);
    final aktiv = ref.watch(aktiveSessionProvider);
    final vorlagen = ref.watch(trainingsVorlagenProvider);
    final plaene = ref.watch(plaeneProvider);
    final verlauf = ref.watch(sessionsVerlaufProvider);
    final syncStatus = ref.watch(syncStatusProvider);
    final aktiveSession = aktiv.valueOrNull;

    return VrtxPage(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        VrtxSeitenKopf(
          titel: l10n.navTraining,
          beschreibung: 'Trainiere frei, nach Vorlage oder mit einem adaptiven Wochenplan. Deine aktive Einheit bleibt gespeichert.',
          aktion: const EinstellungenAction(),
        ),
        if (e.urlaubsModus)
          const VrtxStatusBand(
            art: VrtxStatusArt.info,
            text: 'Urlaubsmodus aktiv: Der Trainingsplan pausiert, Erinnerungen sind aus. Alle Daten bleiben erhalten.',
          ),
        if (aktiveSession != null)
          Card(
            elevation: 0,
            color: Theme.of(context).colorScheme.primaryContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Theme.of(context).colorScheme.primary),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.play_circle_filled,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Aktive Einheit',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    aktiveSession.name,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Gestartet ${aktiveSession.startedAt.toIso8601String().substring(0, 16).replaceAll('T', ' ')} Uhr. Alle bisher erfassten Sätze sind gespeichert.',
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () =>
                          _open(context, sessionScreenFuer(aktiveSession)),
                      icon: const Icon(Icons.play_arrow),
                      label: Text(l10n.trainingFortsetzen),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Card(
            elevation: 0,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Nächste Einheit',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Starte direkt ein freies Workout oder wähle weiter unten eine Vorlage oder den Plan für heute.',
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _open(
                        context,
                        const SessionScreen(freeName: 'Freies Workout'),
                      ),
                      icon: const Icon(Icons.play_arrow),
                      label: Text(l10n.trainingStarten),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _open(
                          context,
                          const StructuredTemplateEditorScreen(),
                        ),
                        icon: const Icon(Icons.add),
                        label: Text(l10n.trainingNeueVorlage),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _generator(context),
                        icon: const Icon(Icons.auto_awesome_outlined),
                        label: Text(l10n.trainingPlanErzeugen),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
        plaene.maybeWhen(
          data: (liste) {
            final kacheln = <Widget>[];
            for (final p in liste) {
              for (final tag in p.tage) {
                if (tag.weekday != clock.now().weekday) continue;
                kacheln.add(
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final starten = FilledButton.tonal(
                          onPressed: () => _open(
                            context,
                            SessionScreen(planId: p.plan.id, tag: tag),
                          ),
                          child: const Text('Starten'),
                        );
                        final titel = Text(
                          '${p.plan.name} · ${tag.label ?? wochentage[tag.weekday - 1]}',
                        );
                        const untertitel = Text(
                          'Heutiger Plantag. Starten öffnet die Einheit.',
                        );
                        if (constraints.maxWidth < 430) {
                          return Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.event_available_outlined,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(child: titel),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                untertitel,
                                const SizedBox(height: 12),
                                starten,
                              ],
                            ),
                          );
                        }
                        return ListTile(
                          leading: Icon(
                            Icons.event_available_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          title: titel,
                          subtitle: untertitel,
                          trailing: starten,
                        );
                      },
                    ),
                  ),
                );
              }
            }
            if (kacheln.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const VrtxAbschnitt(
                  'Heute geplant',
                  beschreibung: 'Deine Plantage für den heutigen Wochentag.',
                ),
                ...kacheln,
              ],
            );
          },
          orElse: () => const SizedBox.shrink(),
        ),
        const VrtxAbschnitt(
          'Verletzungen',
          beschreibung: 'Aktive Verletzungen blenden betroffene Übungen beim Start einer Einheit aus.',
        ),
        const VerletzungsKarte(),
        const VrtxAbschnitt(
          'Deine Vorlagen',
          beschreibung: 'Wiederverwendbare Workouts mit Sätzen, Wiederholungsbereichen und Pausen.',
        ),
        vorlagen.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, s) => const VrtxStatusBand(
            art: VrtxStatusArt.fehler,
            text: 'Vorlagen konnten nicht geladen werden.',
          ),
          data: (liste) => Column(
            children: [
              if (liste.isEmpty)
                VrtxLeerZustand(
                  icon: Icons.fitness_center_outlined,
                  titel: 'Noch keine Trainingsvorlage',
                  text: 'Erstelle eine eigene Routine oder erzeuge einen Plan mit direkt verwendbaren Vorlagen.',
                  aktionsText: 'Erste Vorlage erstellen',
                  onPressed: () =>
                      _open(context, const StructuredTemplateEditorScreen()),
                ),
              for (final v in liste)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                v.vorlage.name,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Bearbeiten',
                              onPressed: () => _open(
                                context,
                                StructuredTemplateEditorScreen(
                                  templateId: v.vorlage.id,
                                ),
                              ),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: 'Löschen',
                              onPressed: () => _deleteTemplate(context, ref, v),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                        Text(
                          (v.vorlage.focus?.isNotEmpty ?? false)
                              ? v.vorlage.focus!
                              : '${v.uebungen.length} Übungen  ·  ca. ${v.vorlage.estimatedMinutes} min',
                        ),
                        const SizedBox(height: 8),
                        Text(
                          v.uebungen.take(4).map((u) => u.name).join('  ·  ') +
                              (v.uebungen.length > 4 ? '  ·  …' : ''),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.tonalIcon(
                          onPressed: v.uebungen.isEmpty
                              ? null
                              : () => _open(
                                  context,
                                  GuidedSessionScreen(templateId: v.vorlage.id),
                                ),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Vorlage starten'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        VrtxAbschnitt(
          'Wochenpläne',
          beschreibung: 'Generierte Pläne sind adaptiv. Manuelle Pläne bleiben frei editierbar.',
          trailing: TextButton.icon(
            onPressed: () => _neuerManuellerPlan(context, ref),
            icon: const Icon(Icons.add),
            label: const Text('Manueller Plan'),
          ),
        ),
        plaene.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, s) => const Text('Pläne konnten nicht geladen werden.'),
          data: (liste) => Column(
            children: [
              if (liste.isEmpty)
                VrtxLeerZustand(
                  icon: Icons.calendar_month_outlined,
                  titel: 'Noch kein Wochenplan vorhanden',
                  text: 'Erzeuge einen adaptiven Plan oder lege einen manuellen Plan mit eigenen Wochentagen an.',
                  aktionsText: 'Ersten manuellen Plan anlegen',
                  onPressed: () => _neuerManuellerPlan(context, ref),
                ),
              for (final p in liste)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(p.plan.name),
                                subtitle: Text(
                                  p.plan.adaptive
                                      ? 'Adaptiv  ·  ${p.tage.length} Tage'
                                      : '${p.tage.length} Trainingstage',
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Plan bearbeiten',
                              onPressed: () => _open(
                                context,
                                PlanEditorScreen(planMitTagen: p),
                              ),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                          ],
                        ),
                        for (final tag in p.tage)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              tag.label ??
                                  _wochentage[(tag.weekday - 1).clamp(0, 6)],
                            ),
                            subtitle: Text(
                              _wochentage[(tag.weekday - 1).clamp(0, 6)],
                            ),
                            trailing: IconButton.filledTonal(
                              tooltip: 'Einheit starten',
                              onPressed: () => _open(
                                context,
                                SessionScreen(planId: p.plan.id, tag: tag),
                              ),
                              icon: const Icon(Icons.play_arrow),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const VrtxAbschnitt(
          'Verlauf',
          beschreibung:
              'Abgeschlossene Einheiten lassen sich öffnen und nachbearbeiten.',
        ),
        verlauf.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, s) => const Text('Verlauf konnte nicht geladen werden.'),
          data: (liste) {
            final abgeschlossen = liste
                .where((s) => s.endedAt != null && s.deletedAt == null)
                .take(10)
                .toList();
            if (abgeschlossen.isEmpty) {
              return const Text('Noch keine abgeschlossene Einheit.');
            }
            return Column(
              children: [
                for (final s in abgeschlossen)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(s.name),
                      subtitle: Text(
                        '${s.startedAt.toIso8601String().substring(0, 10)}  ·  ${s.endedAt!.difference(s.startedAt).inMinutes} min',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _open(context, sessionScreenFuer(s)),
                    ),
                  ),
              ],
            );
          },
        ),
        if (syncStatus.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              syncStatus,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}
