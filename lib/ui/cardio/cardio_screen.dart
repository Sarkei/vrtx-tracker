import 'dart:async';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/backup.dart';
import '../../core/calc.dart';
import '../../core/util.dart';
import '../../data/api.dart';
import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../services/teilen.dart';
import '../../state/app_state.dart';
import '../../state/schema21_providers.dart';
import '../../state/settings.dart';
import '../common.dart';
import '../einstellungen/einstellungen_action.dart';
import '../gesundheit/readiness_screen.dart';
import 'cardio_plan_editor.dart';
import 'route_detail_screen.dart';
import 'route_editor_screen.dart';
import 'tracking_screen.dart';

/// Cardio-Bereich: Einheit starten (Laufen, Radfahren, Wandern, Sonstiges)
/// und Verlauf der aufgezeichneten Aktivitäten mit Detailansicht.

IconData _iconFuer(String typ) {
  switch (typ) {
    case 'laufen':
      return Icons.directions_run;
    case 'radfahren':
      return Icons.directions_bike;
    case 'wandern':
      return Icons.hiking;
    default:
      return Icons.more_horiz;
  }
}

Future<void> _planAktionen(
  BuildContext context,
  WidgetRef ref,
  CardioPlan plan,
  String aktion,
) async {
  if (aktion == 'start') {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => TrackingScreen(typ: plan.typ)));
    return;
  }
  if (aktion == 'edit') {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CardioPlanEditorScreen(plan: plan)),
    );
    return;
  }
  if (aktion != 'delete') return;
  // F15: Direkt per Soft-Delete löschen, statt Bestätigungsdialog eine
  // SnackBar mit „Rückgängig" zeigen.
  try {
    final db = ref.read(dbProvider);
    await (db.update(db.cardioPlans)..where((t) => t.id.equals(plan.id))).write(
      CardioPlansCompanion(
        deletedAt: Value(clock.now()),
        updatedAt: Value(clock.now()),
        synced: const Value(false),
      ),
    );
    await pushUngesichert(ref);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Der Plan konnte nicht gelöscht werden.')),
      );
    }
    return;
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('„${plan.name}“ gelöscht.'),
      duration: const Duration(seconds: 5),
      action: SnackBarAction(
        label: 'Rückgängig',
        onPressed: () => unawaited(_planWiederherstellen(ref, plan)),
      ),
    ),
  );
}

/// Kehrt das Soft-Delete eines Cardio-Plans um (Undo, F15): deletedAt wird
/// zurückgesetzt und der Stand als unsynchronisiert markiert, damit der Plan
/// beim nächsten Push wieder als normaler Plan hochgeht.
Future<void> _planWiederherstellen(WidgetRef ref, CardioPlan plan) async {
  final db = ref.read(dbProvider);
  await (db.update(db.cardioPlans)..where((t) => t.id.equals(plan.id))).write(
    CardioPlansCompanion(
      deletedAt: const Value(null),
      updatedAt: Value(clock.now()),
      synced: const Value(false),
    ),
  );
  unawaited(pushUngesichert(ref));
}

class CardioScreen extends ConsumerWidget {
  const CardioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final verlauf = ref.watch(cardioVerlaufProvider);
    final plaene = ref.watch(cardioPlaeneProvider);
    final routen = ref.watch(cardioRoutenProvider);
    final konto = ref.watch(einstellungenProvider).authModus.istKonto;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 900,
          children: [
            const VrtxSeitenKopf(
              titel: 'Cardio',
              beschreibung: 'Starte Laufen, Radfahren oder Wandern. GPS und Verlauf funktionieren ohne Garmin und ohne Konto.',
              aktion: EinstellungenAction(),
            ),
            const VrtxAbschnitt(
              'Neue Einheit',
              beschreibung: 'Wähle eine Aktivität. Die Aufzeichnung läuft auf diesem Gerät.',
            ),
            LayoutBuilder(
              builder: (context, box) {
                final zweiSpalten = box.maxWidth >= 560;
                final kacheln = [
                  for (final typ in cardioTypen) _AktivitaetsKachel(typ: typ),
                ];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: zweiSpalten
                        ? GridView.count(
                            crossAxisCount: 2,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 2.6,
                            children: kacheln,
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final kachel in kacheln)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: kachel,
                                ),
                            ],
                          ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            const ReadinessZusammenfassung(),
            const SizedBox(height: 24),
            VrtxAbschnitt(
              'Cardio-Pläne',
              beschreibung: 'Plane manuell oder lass einen erklärbaren Vorschlag aus deiner Tagesform berechnen.',
              trailing: FilledButton.icon(
                key: const Key('cardio_plan_neu'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const CardioPlanEditorScreen(),
                  ),
                ),
                icon: const Icon(Icons.add_outlined),
                label: const Text('Plan erstellen'),
              ),
            ),
            plaene.when(
              data: (liste) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (liste.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'Noch kein Cardio-Plan. Du kannst trotzdem oben direkt eine Einheit aufzeichnen.',
                        ),
                      ),
                    ),
                  for (final plan in liste) ...[
                    Card(
                      child: ListTile(
                        key: Key('cardio_plan_${plan.clientId}'),
                        leading: Icon(
                          _iconFuer(plan.typ),
                          color: scheme.primary,
                        ),
                        title: Text(plan.name),
                        subtitle: Text(
                          '${plan.tagYmd ?? 'Ohne Datum'} · ${plan.zieldistanzM != null ? distanzText(plan.zieldistanzM!) : 'keine Zieldistanz'} · ${plan.zieldauerS != null ? dauerText(plan.zieldauerS!) : 'keine Zieldauer'} · ${plan.status}',
                        ),
                        onTap: () => _planAktionen(context, ref, plan, 'edit'),
                        trailing: PopupMenuButton<String>(
                          tooltip: 'Planaktionen',
                          onSelected: (aktion) =>
                              _planAktionen(context, ref, plan, aktion),
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: 'start',
                              child: Text('Einheit starten'),
                            ),
                            PopupMenuItem(
                              value: 'edit',
                              child: Text('Bearbeiten'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Löschen'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
              loading: () => const LinearProgressIndicator(minHeight: 4),
              error: (e, _) => const VrtxStatusBand(
                art: VrtxStatusArt.fehler,
                text: 'Cardio-Pläne konnten nicht geladen werden. Die direkte Aufzeichnung bleibt verfügbar.',
              ),
            ),
            const SizedBox(height: 24),
            VrtxAbschnitt(
              'Gespeicherte Routen',
              beschreibung: 'Berechnete Shape und Manöver bleiben lokal nutzbar. Kartenkacheln benötigen online eine Verbindung.',
              trailing: FilledButton.icon(
                key: const Key('route_neu'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RouteEditorScreen()),
                ),
                icon: const Icon(Icons.route_outlined),
                label: const Text('Route planen'),
              ),
            ),
            routen.when(
              data: (liste) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (liste.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'Noch keine Route gespeichert. Du kannst direkt eine GPS-Einheit starten oder oben eine Route berechnen.',
                        ),
                      ),
                    ),
                  for (final route in liste) ...[
                    Card(
                      child: ListTile(
                        key: Key('cardio_route_${route.clientId}'),
                        leading: Icon(
                          Icons.route_outlined,
                          color: scheme.primary,
                        ),
                        title: Text(route.name),
                        subtitle: Text(
                          '${route.profil} · ${route.tatsaechlicheDistanzM != null ? distanzText(route.tatsaechlicheDistanzM!) : 'Distanz unbekannt'} · ${route.dauerS != null ? dauerText(route.dauerS!) : 'Dauer unbekannt'}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => RouteDetailScreen(zeile: route),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
              loading: () => const LinearProgressIndicator(minHeight: 4),
              error: (e, _) => const VrtxStatusBand(
                art: VrtxStatusArt.fehler,
                text: 'Gespeicherte Routen konnten nicht geladen werden. Die direkte GPS-Aufzeichnung bleibt verfügbar.',
              ),
            ),
            const SizedBox(height: 24),
            const VrtxAbschnitt(
              'Verlauf',
              beschreibung:
                  'Deine aufgezeichneten Einheiten und ihre Speicherposition.',
            ),
            verlauf.when(
              data: (liste) => Column(
                children: [
                  if (liste.isEmpty)
                    const VrtxLeerZustand(
                      icon: Icons.directions_run_outlined,
                      titel: 'Noch keine Cardio-Einheit',
                      text: 'Starte oben eine Aufzeichnung. Nach dem Speichern erscheinen Datum, Distanz, Dauer und Pace hier.',
                    ),
                  for (final a in liste) ...[
                    Card(
                      child: ListTile(
                        leading: Icon(_iconFuer(a.typ), color: scheme.primary),
                        title: Text(
                          '${cardioTypNamen[a.typ] ?? a.typ} · ${distanzText(a.distanzM)}',
                        ),
                        subtitle: Text(
                          '${a.startedAt.day}.${a.startedAt.month}.${a.startedAt.year} · ${dauerText(a.dauerS)}'
                          '${a.kcal != null ? ' · ${a.kcal} kcal' : ''}',
                        ),
                        trailing: Tooltip(
                          message: a.synced
                              ? 'Mit dem VRTX-Konto synchronisiert'
                              : konto
                              ? 'Synchronisation ausstehend'
                              : 'Nur auf diesem Gerät gespeichert',
                          child: Icon(
                            a.synced
                                ? Icons.cloud_done_outlined
                                : konto
                                ? Icons.cloud_upload_outlined
                                : Icons.phone_iphone_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => _DetailScreen(a)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => const VrtxStatusBand(
                art: VrtxStatusArt.fehler,
                text: 'Der Cardio-Verlauf konnte nicht geladen werden. Bitte öffne den Bereich erneut.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailScreen extends ConsumerWidget {
  final CardioActivity aktivitaet;

  const _DetailScreen(this.aktivitaet);

  /// GPX-Export (C3) aus dem aufgezeichneten Track der Aktivität.
  /// Paket 2.3: Primär als Datei über das Teilen-Menü; die
  /// Zwischenablage bleibt der Fallback.
  Future<void> _gpxKopieren(BuildContext context) async {
    final punkte = punkteAusTrack(aktivitaet.trackJson);
    if (punkte.length < 2) return;
    final name =
        '${cardioTypNamen[aktivitaet.typ] ?? aktivitaet.typ} '
        '${aktivitaet.startedAt.day}.${aktivitaet.startedAt.month}.${aktivitaet.startedAt.year}';
    final gpx = gpxAusPunkten(name: name, punkte: punkte);
    final geteilt = await dateiTeilen(
      inhalt: gpx,
      dateiname: gpxDateiname(name),
      mimeTyp: 'application/gpx+xml',
      betreff: 'VRTX GPX-Export',
    );
    if (geteilt) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('GPX zum Teilen geöffnet. Speichere die Datei, um sie zu verwenden.'),
          ),
        );
      }
      return;
    }
    await Clipboard.setData(ClipboardData(text: gpx));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'GPX in die Zwischenablage kopiert. Füge den Inhalt in eine Datei mit der Endung .gpx ein.',
          ),
        ),
      );
    }
  }

  /// Paket 2: Upload zu Strava (serverseitig aus dem gespeicherten
  /// Track). Nur sichtbar, wenn Strava verbunden ist.
  Future<void> _stravaHochladen(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final api = ref.read(apiClientProvider);
    try {
      await api.stravaUpload(aktivitaet.clientId);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.stravaUploadErfolg)));
      }
    } on ApiException catch (fehler) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${l10n.stravaUploadFehler}: ${fehler.meldung}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dauer = aktivitaet.dauerS;
    final distanz = aktivitaet.distanzM;
    final sekKm = paceSekProKm(dauerSek: dauer, distanzM: distanz);
    final konto = ref.watch(einstellungenProvider).authModus.istKonto;
    final hatTrack = punkteAusTrack(aktivitaet.trackJson).length >= 2;
    final stravaVerbunden =
        ref.watch(stravaStatusProvider).valueOrNull?['verbunden'] == true;

    return Scaffold(
      key: const Key('cardio_detail_page'),
      appBar: AppBar(
        title: Text(cardioTypNamen[aktivitaet.typ] ?? aktivitaet.typ),
        actions: [
          IconButton(
            key: const Key('cardio_gpx_export'),
            tooltip: 'Als GPX kopieren',
            onPressed: hatTrack ? () => _gpxKopieren(context) : null,
            icon: const Icon(Icons.file_download_outlined),
          ),
          if (stravaVerbunden)
            IconButton(
              key: const Key('cardio_strava_upload'),
              tooltip: AppLocalizations.of(context).stravaHochladen,
              onPressed: () => _stravaHochladen(context, ref),
              icon: const Icon(Icons.cloud_upload_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 720,
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Wrap(
                  alignment: WrapAlignment.spaceEvenly,
                  runSpacing: 20,
                  children: [
                    SizedBox(
                      width: 140,
                      child: _Wert('Zeit', dauerText(dauer)),
                    ),
                    SizedBox(
                      width: 140,
                      child: _Wert('Distanz', distanzText(distanz)),
                    ),
                    SizedBox(width: 140, child: _Wert('Pace', paceText(sekKm))),
                    SizedBox(
                      width: 140,
                      child: _Wert(
                        'kcal',
                        aktivitaet.kcal != null ? '${aktivitaet.kcal}' : '-',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                title: const Text('Gespeichert am'),
                subtitle: Text(
                  '${aktivitaet.startedAt.day}.${aktivitaet.startedAt.month}.${aktivitaet.startedAt.year}, '
                  '${aktivitaet.startedAt.hour.toString().padLeft(2, '0')}:${aktivitaet.startedAt.minute.toString().padLeft(2, '0')} Uhr',
                ),
                trailing: Tooltip(
                  message: aktivitaet.synced
                      ? 'Mit dem VRTX-Konto synchronisiert'
                      : konto
                      ? 'Synchronisation ausstehend'
                      : 'Nur auf diesem Gerät gespeichert',
                  child: Icon(
                    aktivitaet.synced
                        ? Icons.cloud_done_outlined
                        : konto
                        ? Icons.cloud_upload_outlined
                        : Icons.phone_iphone_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Wert extends StatelessWidget {
  final String titel;
  final String wert;

  const _Wert(this.titel, this.wert);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          wert,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        Text(titel, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _AktivitaetsKachel extends StatelessWidget {
  final String typ;

  const _AktivitaetsKachel({required this.typ});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => TrackingScreen(typ: typ))),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(_iconFuer(typ), color: scheme.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cardioTypNamen[typ] ?? typ,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    'GPS-Aufzeichnung starten',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
