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
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => VrtxAlertDialog(
        title: Text(l10n.trainingNeuerManuellerPlan),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l10n.trainingPlanname,
            hintText: l10n.trainingPlanBeispielHinweis,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.trainingAbbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(l10n.trainingAnlegen),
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
    final l10n = AppLocalizations.of(context);
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (ctx) => VrtxAlertDialog(
        title: Text(l10n.trainingVorlageLoeschenFrage),
        content: Text(l10n.trainingVorlageLoeschenText(v.vorlage.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.trainingAbbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.trainingLoeschen),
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
          beschreibung: l10n.trainingHubBeschreibung,
          aktion: const EinstellungenAction(),
        ),
        if (e.urlaubsModus)
          VrtxStatusBand(
            art: VrtxStatusArt.info,
            text: l10n.trainingUrlaubsmodusAktiv,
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
                        l10n.trainingAktiveEinheit,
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
                    l10n.trainingGestartetText(
                      aktiveSession.startedAt
                          .toIso8601String()
                          .substring(0, 16)
                          .replaceAll('T', ' '),
                    ),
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
                    l10n.trainingNaechsteEinheit,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(l10n.trainingNaechsteEinheitText),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _open(
                        context,
                        SessionScreen(freeName: l10n.trainingFreiesWorkout),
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
                          child: Text(l10n.trainingStartenKurz),
                        );
                        final titel = Text(
                          '${p.plan.name} · ${tag.label ?? wochentage[tag.weekday - 1]}',
                        );
                        final untertitel = Text(
                          l10n.trainingHeutigerPlantagText,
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
                VrtxAbschnitt(
                  l10n.trainingHeuteGeplant,
                  beschreibung: l10n.trainingHeuteGeplantText,
                ),
                ...kacheln,
              ],
            );
          },
          orElse: () => const SizedBox.shrink(),
        ),
        VrtxAbschnitt(
          l10n.trainingVerletzungen,
          beschreibung: l10n.trainingVerletzungenText,
        ),
        const VerletzungsKarte(),
        VrtxAbschnitt(
          l10n.trainingDeineVorlagen,
          beschreibung: l10n.trainingVorlagenText,
        ),
        vorlagen.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, s) => VrtxStatusBand(
            art: VrtxStatusArt.fehler,
            text: l10n.trainingVorlagenLadefehler,
          ),
          data: (liste) => Column(
            children: [
              if (liste.isEmpty)
                VrtxLeerZustand(
                  icon: Icons.fitness_center_outlined,
                  titel: l10n.trainingKeineVorlageTitel,
                  text: l10n.trainingKeineVorlageText,
                  aktionsText: l10n.trainingErsteVorlageErstellen,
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
                              tooltip: l10n.trainingBearbeiten,
                              onPressed: () => _open(
                                context,
                                StructuredTemplateEditorScreen(
                                  templateId: v.vorlage.id,
                                ),
                              ),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: l10n.trainingLoeschen,
                              onPressed: () => _deleteTemplate(context, ref, v),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                        Text(
                          (v.vorlage.focus?.isNotEmpty ?? false)
                              ? v.vorlage.focus!
                              : l10n.trainingVorlageMeta(
                                  v.uebungen.length,
                                  v.vorlage.estimatedMinutes,
                                ),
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
                          label: Text(l10n.trainingVorlageStarten),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        VrtxAbschnitt(
          l10n.trainingWochenplaene,
          beschreibung: l10n.trainingWochenplaeneText,
          trailing: TextButton.icon(
            onPressed: () => _neuerManuellerPlan(context, ref),
            icon: const Icon(Icons.add),
            label: Text(l10n.trainingManuellerPlan),
          ),
        ),
        plaene.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, s) => Text(l10n.trainingPlaeneLadefehler),
          data: (liste) => Column(
            children: [
              if (liste.isEmpty)
                VrtxLeerZustand(
                  icon: Icons.calendar_month_outlined,
                  titel: l10n.trainingKeinWochenplanTitel,
                  text: l10n.trainingKeinWochenplanText,
                  aktionsText: l10n.trainingErstenManuellenPlanAnlegen,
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
                                      ? l10n.trainingPlanAdaptivMeta(
                                          p.tage.length,
                                        )
                                      : l10n.trainingPlanTageMeta(
                                          p.tage.length,
                                        ),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.trainingPlanBearbeiten,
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
                              tooltip: l10n.trainingEinheitStartenTooltip,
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
        VrtxAbschnitt(
          l10n.trainingVerlauf,
          beschreibung: l10n.trainingVerlaufText,
        ),
        verlauf.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, s) => Text(l10n.trainingVerlaufLadefehler),
          data: (liste) {
            final abgeschlossen = liste
                .where((s) => s.endedAt != null && s.deletedAt == null)
                .take(10)
                .toList();
            if (abgeschlossen.isEmpty) {
              return Text(l10n.trainingKeineAbgeschlosseneEinheit);
            }
            return Column(
              children: [
                for (final s in abgeschlossen)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(s.name),
                      subtitle: Text(
                        l10n.trainingVerlaufMeta(
                          s.startedAt.toIso8601String().substring(0, 10),
                          s.endedAt!.difference(s.startedAt).inMinutes,
                        ),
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
