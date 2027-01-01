import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../core/backup.dart';
import '../../core/route_models.dart';
import '../../core/util.dart';
import '../../data/api.dart';
import '../../data/db.dart' as db;
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';
import '../../services/routing_dienst.dart';
import '../../services/teilen.dart';
import '../common.dart';
import '../common/daten_frische.dart';
import 'tracking_screen.dart';

class RouteDetailScreen extends ConsumerWidget {
  final db.CardioRoute zeile;
  final TileProvider? tileProvider;

  const RouteDetailScreen({super.key, required this.zeile, this.tileProvider});

  String get _typ => zeile.profil == 'wandern' ? 'wandern' : 'radfahren';

  /// GPX-Export (C3). Paket 2.3: Primär als Datei über das Teilen-Menü;
  /// die Zwischenablage bleibt der Fallback.
  Future<void> _gpxKopieren(BuildContext context, CardioRoute route) async {
    final gpx = gpxAusPunkten(
      name: route.name,
      punkte: [
        for (final punkt in route.shape)
          GpxPunkt(punkt.latitude, punkt.longitude),
      ],
    );
    final geteilt = await dateiTeilen(
      inhalt: gpx,
      dateiname: gpxDateiname(route.name),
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
  /// Shape). Nur sichtbar, wenn Strava verbunden ist.
  Future<void> _stravaHochladen(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final api = ref.read(apiClientProvider);
    try {
      await api.stravaUpload(zeile.clientId);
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

  Future<void> _loeschen(BuildContext context, WidgetRef ref) async {
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (context) => VrtxAlertDialog(
        title: const Text('Route löschen?'),
        content: const Text(
          'Die Route wird als gelöscht markiert und synchronisiert. Aufgezeichnete Einheiten bleiben erhalten.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    if (bestaetigt != true) return;
    final jetzt = clock.now();
    final database = ref.read(dbProvider);
    await (database.update(
      database.cardioRoutes,
    )..where((tabellenZeile) => tabellenZeile.id.equals(zeile.id))).write(
      db.CardioRoutesCompanion(
        deletedAt: Value(jetzt),
        updatedAt: Value(jetzt),
        synced: const Value(false),
      ),
    );
    await pushUngesichert(ref);
    if (context.mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final route = routeAusDb(zeile);
    final scheme = Theme.of(context).colorScheme;
    final stravaVerbunden =
        ref.watch(stravaStatusProvider).valueOrNull?['verbunden'] == true;
    return Scaffold(
      key: const Key('route_detail_page'),
      appBar: AppBar(
        title: Text(route.name),
        actions: [
          IconButton(
            key: const Key('route_gpx_export'),
            tooltip: 'Als GPX kopieren',
            onPressed: route.shape.length >= 2
                ? () => _gpxKopieren(context, route)
                : null,
            icon: const Icon(Icons.file_download_outlined),
          ),
          if (stravaVerbunden)
            IconButton(
              key: const Key('route_strava_upload'),
              tooltip: AppLocalizations.of(context).stravaHochladen,
              onPressed: () => _stravaHochladen(context, ref),
              icon: const Icon(Icons.cloud_upload_outlined),
            ),
          IconButton(
            key: const Key('route_delete'),
            tooltip: 'Route löschen',
            onPressed: () => _loeschen(context, ref),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 820,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 20,
                      runSpacing: 12,
                      children: [
                        Text(
                          'Distanz: ${distanzText(route.tatsaechlicheDistanzM)}',
                        ),
                        Text('Dauer: ${dauerText(route.dauerS)}'),
                        Text('Profil: ${route.profil.label}'),
                        if (route.distanzAbweichungM != null)
                          Text(
                            'Zielabweichung: ${distanzText(route.distanzAbweichungM!)}',
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    DatenFrische(
                      datenStand: route.datenStand,
                      jetzt: clock.now(),
                      quelle: route.quelle,
                      maxAlter: const Duration(days: 3650),
                      fehlendText: 'Kartenstand unbekannt',
                    ),
                    const SizedBox(height: 8),
                    Text(
                      route.attribution,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (route.shape.length >= 2)
              SizedBox(
                height: 320,
                child: FlutterMap(
                  options: MapOptions(
                    backgroundColor: scheme.surface,
                    initialCenter: LatLng(
                      route.shape.first.latitude,
                      route.shape.first.longitude,
                    ),
                    initialZoom: 13,
                  ),
                  children: [
                    TileLayer(
                      tileProvider: tileProvider,
                      tileBuilder:
                          Theme.of(context).brightness == Brightness.dark
                          ? darkModeTileBuilder
                          : null,
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.sarkei.vrtx_tracker',
                    ),
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: [
                            for (final punkt in route.shape)
                              LatLng(punkt.latitude, punkt.longitude),
                          ],
                          color: scheme.primary,
                          strokeWidth: 5,
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else
              const VrtxStatusBand(
                art: VrtxStatusArt.info,
                text: 'Diese Route enthält keine auswertbare Shape. Navigation ist nicht möglich.',
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('route_navigation_start'),
              onPressed: route.istOfflineNutzbar
                  ? () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TrackingScreen(typ: _typ, route: route),
                      ),
                    )
                  : null,
              icon: const Icon(Icons.navigation_outlined),
              label: const Text('GPS-Navigation starten'),
            ),
            const SizedBox(height: 8),
            const Text(
              'Shape und Manöver sind lokal gespeichert. Für Kartenkacheln wird eine Internetverbindung benötigt; GPS und Ansagen benötigen keine Routing-Anfrage.',
            ),
            const SizedBox(height: 24),
            VrtxAbschnitt(
              'Manöver',
              beschreibung: '${route.manoever.length} gespeicherte Anweisungen',
            ),
            if (route.manoever.isEmpty)
              const Text('Keine Manöver gespeichert.'),
            for (var index = 0; index < route.manoever.length; index += 1)
              Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text('${index + 1}')),
                  title: Text(route.manoever[index].instruction),
                  subtitle: Text(
                    [
                      if (route.manoever[index].distanzM != null)
                        distanzText(route.manoever[index].distanzM!),
                      if (route.manoever[index].dauerS != null)
                        dauerText(route.manoever[index].dauerS!),
                    ].join(' · '),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
