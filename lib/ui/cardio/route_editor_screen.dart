import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../core/route_models.dart';
import '../../core/util.dart';
import '../../data/api.dart';
import '../../data/db.dart' hide CardioRoute;
import '../../state/app_state.dart';
import '../../state/schema21_providers.dart';
import '../../state/settings.dart';
import '../../services/routing_dienst.dart';
import '../common.dart';
import '../common/daten_frische.dart';

class RouteEditorScreen extends ConsumerStatefulWidget {
  final TileProvider? tileProvider;

  const RouteEditorScreen({super.key, this.tileProvider});

  @override
  ConsumerState<RouteEditorScreen> createState() => _RouteEditorScreenState();
}

class _RouteEditorScreenState extends ConsumerState<RouteEditorScreen> {
  final _name = TextEditingController(text: 'Neue Route');
  final _startLat = TextEditingController();
  final _startLon = TextEditingController();
  final _zielLat = TextEditingController();
  final _zielLon = TextEditingController();
  final _distanz = TextEditingController();
  final _waypointLat = TextEditingController();
  final _waypointLon = TextEditingController();
  final List<RoutePunkt> _waypoints = [];
  RouteProfil _profil = RouteProfil.gravel;
  RoutingErgebnis? _ergebnis;
  CardioRoute? _ausgewaehlt;
  String? _status;
  bool _arbeit = false;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _startLat,
      _startLon,
      _zielLat,
      _zielLon,
      _distanz,
      _waypointLat,
      _waypointLon,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  double? _zahl(TextEditingController controller) =>
      double.tryParse(controller.text.trim().replaceAll(',', '.'));

  RoutePunkt? _punkt(TextEditingController lat, TextEditingController lon) {
    final breite = _zahl(lat);
    final laenge = _zahl(lon);
    if (breite == null || laenge == null) return null;
    if (breite < -90 || breite > 90 || laenge < -180 || laenge > 180) {
      return null;
    }
    return RoutePunkt(breite, laenge);
  }

  void _waypointHinzufuegen() {
    final punkt = _punkt(_waypointLat, _waypointLon);
    if (punkt == null) {
      setState(
        () => _status =
            'Bitte gib gültige Koordinaten für den Zwischenpunkt ein.',
      );
      return;
    }
    if (_waypoints.length >= 8) {
      setState(
        () => _status = ' Maximal acht Zwischenpunkte sind möglich.'.trim(),
      );
      return;
    }
    setState(() {
      _waypoints.add(punkt);
      _waypointLat.clear();
      _waypointLon.clear();
      _status = null;
    });
  }

  Future<void> _berechnen() async {
    if (_arbeit) return;
    final name = _name.text.trim();
    final start = _punkt(_startLat, _startLon);
    final ziel = _punkt(_zielLat, _zielLon);
    final distanzKm = _zahl(_distanz);
    final hatZielText =
        _zielLat.text.trim().isNotEmpty || _zielLon.text.trim().isNotEmpty;
    if (name.isEmpty || start == null) {
      setState(
        () => _status =
            'Bitte gib einen Namen und einen gültigen Startpunkt ein.',
      );
      return;
    }
    if (hatZielText && ziel == null) {
      setState(
        () => _status = 'Die Zielkoordinaten sind unvollständig oder ungültig.',
      );
      return;
    }
    if (ziel == null && distanzKm == null) {
      setState(() => _status = 'Bitte gib ein Ziel oder eine Zieldistanz ein.');
      return;
    }
    if (distanzKm != null && (distanzKm < 0.1 || distanzKm > 1000)) {
      setState(
        () => _status = 'Die Zieldistanz muss zwischen 0,1 und 1000 km liegen.',
      );
      return;
    }
    if (ziel == null && _waypoints.isNotEmpty) {
      setState(
        () => _status = 'Zwischenpunkte werden nur zusammen mit einem festen Ziel unterstützt.',
      );
      return;
    }
    setState(() {
      _arbeit = true;
      _status = null;
      _ergebnis = null;
      _ausgewaehlt = null;
    });
    final jetzt = clock.now();
    try {
      final ergebnis = await ref
          .read(routingDienstProvider)
          .berechnen(
            clientId: 'route-${jetzt.microsecondsSinceEpoch}',
            name: name,
            start: start,
            ziel: ziel,
            waypoints: List.unmodifiable(_waypoints),
            zielDistanzM: distanzKm == null ? null : distanzKm * 1000,
            profil: _profil,
          );
      if (!mounted) return;
      setState(() {
        _ergebnis = ergebnis;
        _ausgewaehlt = ergebnis.route;
        _status = ergebnis.statusHinweis;
      });
    } on ApiException catch (fehler) {
      if (mounted) setState(() => _status = fehler.meldung);
    } catch (_) {
      if (mounted) {
        setState(
          () => _status = 'Die Route konnte nicht berechnet werden. Bitte prüfe die Angaben und die Serververbindung.',
        );
      }
    } finally {
      if (mounted) setState(() => _arbeit = false);
    }
  }

  Future<void> _speichern() async {
    final route = _ausgewaehlt;
    if (route == null || _arbeit) return;
    setState(() => _arbeit = true);
    final jetzt = clock.now();
    try {
      final db = ref.read(dbProvider);
      await db
          .into(db.cardioRoutes)
          .insert(
            CardioRoutesCompanion.insert(
              userId: Value(ref.read(einstellungenProvider).userId),
              clientId: route.clientId,
              name: route.name,
              profil: route.profil.name,
              startUndZielKoordinaten: Value(
                jsonEncode({
                  'start': route.start?.toJson(),
                  'ziel': route.ziel?.toJson(),
                  'datenStand': route.datenStand?.toIso8601String(),
                  'quelle': route.quelle,
                }),
              ),
              waypointsJson: Value(
                jsonEncode(
                  route.waypoints.map((punkt) => punkt.toJson()).toList(),
                ),
              ),
              zielDistanzM: Value(route.zielDistanzM),
              tatsaechlicheDistanzM: Value(route.tatsaechlicheDistanzM),
              dauerS: Value(route.dauerS),
              shape: Value(
                jsonEncode({
                  'encodedShape': route.encodedShape,
                  'shape': route.shape.map((punkt) => punkt.toJson()).toList(),
                }),
              ),
              manoeverJson: Value(
                jsonEncode(
                  route.manoever.map((maneuver) => maneuver.toJson()).toList(),
                ),
              ),
              attribution: Value(route.attribution),
              createdAt: Value(jetzt),
              updatedAt: Value(jetzt),
            ),
          );
      await pushUngesichert(ref);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(
          () => _status = 'Die Route konnte nicht gespeichert werden. Die Berechnung bleibt sichtbar.',
        );
      }
    } finally {
      if (mounted) setState(() => _arbeit = false);
    }
  }

  Widget _koordinatenFeld(
    String label,
    TextEditingController lat,
    TextEditingController lon,
    String latKey,
    String lonKey,
  ) {
    Widget feld(
      String schluessel,
      TextEditingController controller,
      String suffix,
    ) {
      return TextField(
        key: Key(schluessel),
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        decoration: InputDecoration(labelText: '$label $suffix'),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final breitengrad = feld(latKey, lat, 'Breitengrad');
        final laengengrad = feld(lonKey, lon, 'Längengrad');
        if (constraints.maxWidth < 600) {
          return Column(
            children: [breitengrad, const SizedBox(height: 12), laengengrad],
          );
        }
        return Row(
          children: [
            Expanded(child: breitengrad),
            const SizedBox(width: 12),
            Expanded(child: laengengrad),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final route = _ausgewaehlt;
    final ergebnis = _ergebnis;
    return Scaffold(
      key: const Key('route_editor_page'),
      appBar: AppBar(title: const Text('Route planen')),
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 820,
          children: [
            const VrtxSeitenKopf(
              titel: 'Route mit echtem Routing berechnen',
              beschreibung: 'Koordinaten werden manuell eingegeben. Es gibt keine öffentliche Nominatim-Autovervollständigung. Zieldistanz ist ein Wunschwert, kein garantiertes Routenergebnis.',
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      key: const Key('route_name'),
                      controller: _name,
                      decoration: const InputDecoration(
                        labelText: 'Routenname',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<RouteProfil>(
                      initialValue: _profil,
                      decoration: const InputDecoration(labelText: 'Profil'),
                      items: [
                        for (final profil in RouteProfil.values)
                          DropdownMenuItem(
                            value: profil,
                            child: Text(profil.label),
                          ),
                      ],
                      onChanged: (wert) =>
                          setState(() => _profil = wert ?? _profil),
                    ),
                    const SizedBox(height: 16),
                    _koordinatenFeld(
                      'Start',
                      _startLat,
                      _startLon,
                      'route_start_lat',
                      'route_start_lon',
                    ),
                    const SizedBox(height: 12),
                    _koordinatenFeld(
                      'Ziel (optional)',
                      _zielLat,
                      _zielLon,
                      'route_ziel_lat',
                      'route_ziel_lon',
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('route_distanz'),
                      controller: _distanz,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Zieldistanz km (optional)',
                        helperText: 'Ohne Ziel prüft der Server vier Out-and-back-Kandidaten.',
                        helperMaxLines: 3,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Zwischenpunkte',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    _koordinatenFeld(
                      'Zwischenpunkt',
                      _waypointLat,
                      _waypointLon,
                      'route_waypoint_lat',
                      'route_waypoint_lon',
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const Key('route_waypoint_add'),
                        onPressed: _waypointHinzufuegen,
                        icon: const Icon(Icons.add_outlined),
                        label: const Text('Zwischenpunkt hinzufügen'),
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (
                          var index = 0;
                          index < _waypoints.length;
                          index += 1
                        )
                          InputChip(
                            label: Text(
                              '${index + 1}: ${_waypoints[index].latitude.toStringAsFixed(5)}, ${_waypoints[index].longitude.toStringAsFixed(5)}',
                            ),
                            onDeleted: () =>
                                setState(() => _waypoints.removeAt(index)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      key: const Key('route_berechnen'),
                      onPressed: _arbeit ? null : _berechnen,
                      icon: _arbeit
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.route_outlined),
                      label: const Text('Route berechnen'),
                    ),
                  ],
                ),
              ),
            ),
            if (_status != null) ...[
              const SizedBox(height: 16),
              VrtxStatusBand(art: VrtxStatusArt.info, text: _status!),
            ],
            if (route != null && ergebnis != null) ...[
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        route.name,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 20,
                        runSpacing: 12,
                        children: [
                          Text(
                            'Tatsächlich: ${distanzText(route.tatsaechlicheDistanzM)}',
                          ),
                          Text('Dauer: ${dauerText(route.dauerS)}'),
                          if (route.distanzAbweichungM != null)
                            Text(
                              'Abweichung vom Ziel: ${distanzText(route.distanzAbweichungM!)}',
                            ),
                          Text(
                            'Kandidaten: ${ergebnis.kandidatenErfolgreich}/${ergebnis.kandidatenGeprueft} erfolgreich',
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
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
                      const SizedBox(height: 16),
                      SizedBox(
                        key: const Key('route_map'),
                        height: 280,
                        child: FlutterMap(
                          options: MapOptions(
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .surface,
                            initialCenter: LatLng(
                              route.shape.first.latitude,
                              route.shape.first.longitude,
                            ),
                            initialZoom: 13,
                          ),
                          children: [
                            TileLayer(
                              tileProvider: widget.tileProvider,
                              tileBuilder:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? darkModeTileBuilder
                                  : null,
                              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName: 'com.sarkei.vrtx_tracker',
                            ),
                            PolylineLayer(
                              polylines: [
                                Polyline(
                                  points: [
                                    for (final punkt in route.shape)
                                      LatLng(punkt.latitude, punkt.longitude),
                                  ],
                                  color: Theme.of(context).colorScheme.primary,
                                  strokeWidth: 5,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (ergebnis.alternativen.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          'Alternativen',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        for (final alternative in ergebnis.alternativen)
                          RadioListTile<CardioRoute>(
                            value: alternative,
                            groupValue: route,
                            title: Text(alternative.name),
                            subtitle: Text(
                              '${distanzText(alternative.tatsaechlicheDistanzM)} · ${dauerText(alternative.dauerS)}',
                            ),
                            onChanged: (wert) =>
                                setState(() => _ausgewaehlt = wert),
                          ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        key: const Key('route_speichern'),
                        onPressed: _arbeit ? null : _speichern,
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Route speichern'),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Online-Kartenkacheln und Offline-Routendaten sind getrennt. Gespeichert werden Shape und Manöver für die spätere Nutzung ohne Routing-Anfrage.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
