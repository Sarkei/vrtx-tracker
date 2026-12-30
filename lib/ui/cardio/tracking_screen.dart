import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../common.dart';

import 'package:latlong2/latlong.dart';

import 'package:clock/clock.dart';

import '../../core/calc.dart';
import '../../core/util.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';

/// GPS-Tracking: Live-Position über geolocator, Strecke und Pace laufend
/// berechnet, Karte mit bisheriger Route. Der Android-Vordergrunddienst
/// (ForegroundNotificationConfig) hält das Tracking am Leben.
class TrackingScreen extends ConsumerStatefulWidget {
  final String typ;
  final TileProvider? tileProvider;

  const TrackingScreen({super.key, required this.typ, this.tileProvider});

  @override
  ConsumerState<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends ConsumerState<TrackingScreen> {
  final _punkte = <List<double>>[];
  StreamSubscription<Position>? _abo;
  Timer? _uhr;
  DateTime? _gestartet;
  DateTime? _pausiertSeit;
  int _pausiertSek = 0;
  bool _laeuft = false;
  final MapController _kartenController = MapController();

  double get _distanzM => streckeM(_punkte);
  int get _verstrichenS {
    final start = _gestartet;
    if (start == null) return 0;
    final jetzt = clock.now();
    final brutto = jetzt.difference(start).inSeconds;
    final pauseJetzt = _pausiertSeit != null
        ? jetzt.difference(_pausiertSeit!).inSeconds
        : 0;
    return brutto - _pausiertSek - pauseJetzt;
  }

  @override
  void dispose() {
    _abo?.cancel();
    _uhr?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    var erlaubnis = await Geolocator.checkPermission();
    if (erlaubnis == LocationPermission.denied) {
      erlaubnis = await Geolocator.requestPermission();
    }
    if (erlaubnis == LocationPermission.denied ||
        erlaubnis == LocationPermission.deniedForever) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Standortberechtigung ist nötig.')),
        );
      }
      return;
    }
    setState(() {
      _laeuft = true;
      _gestartet = clock.now();
      _pausiertSek = 0;
    });
    _uhr = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });

    late LocationSettings einstellungen;
    if (Platform.isAndroid) {
      einstellungen = AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 5,
        intervalDuration: const Duration(seconds: 3),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'VRTX Tracker',
          notificationText: 'Cardio-Aufzeichnung läuft.',
          enableWakeLock: true,
        ),
      );
    } else {
      einstellungen = const LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 5,
      );
    }

    _abo = Geolocator.getPositionStream(locationSettings: einstellungen)
        .listen((pos) {
          if (_pausiertSeit != null) return;
          setState(() {
            _punkte.add([pos.latitude, pos.longitude, pos.altitude]);
          });
          if (_punkte.length > 1) {
            final letzte = _punkte.last;
            _kartenController.move(
              LatLng(letzte[0], letzte[1]),
              _kartenController.camera.zoom,
            );
          }
        });
  }

  void _pause() {
    setState(() {
      _pausiertSeit = clock.now();
      _laeuft = false;
    });
  }

  void _fortsetzen() {
    setState(() {
      if (_pausiertSeit != null) {
        _pausiertSek += clock.now().difference(_pausiertSeit!).inSeconds;
        _pausiertSeit = null;
      }
      _laeuft = true;
    });
  }

  Future<void> _speichernUndBeenden() async {
    _abo?.cancel();
    _uhr?.cancel();
    final db = ref.read(dbProvider);
    final dauer = _verstrichenS;
    final distanz = _distanzM;
    final einst = ref.read(einstellungenProvider);
    final kcal = cardioKcal(
      typ: widget.typ,
      gewichtKg: einst.gewichtKg,
      dauerSek: dauer,
    );
    await db
        .into(db.cardioActivities)
        .insert(
          CardioActivitiesCompanion.insert(
            clientId:
                'c-${clock.now().millisecondsSinceEpoch}-${clock.now().microsecondsSinceEpoch % 100000}',
            typ: widget.typ,
            startedAt: _gestartet ?? clock.now(),
            dauerS: dauer,
            distanzM: distanz,
            kcal: Value(kcal.round()),
            trackJson: Value(jsonEncode(_punkte)),
          ),
        );
    await pushUngesichert(ref);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final dauer = _verstrichenS;
    final distanz = _distanzM;
    final sekKm = paceSekProKm(dauerSek: dauer, distanzM: distanz);
    final startPunkt = _punkte.isEmpty
        ? const LatLng(50.11, 8.68)
        : LatLng(_punkte.last[0], _punkte.last[1]);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (warPop, ergebnis) async {
        if (warPop) return;
        await _beenden();
      },
      child: Scaffold(
        key: const Key('gps_tracking_page'),
        appBar: AppBar(
          title: Text(cardioTypNamen[widget.typ] ?? 'Cardio'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: _beenden,
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: FlutterMap(
                mapController: _kartenController,
                options: MapOptions(
                  initialCenter: startPunkt,
                  initialZoom: 15,
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
                  ),
                ),
                children: [
                  TileLayer(
                    tileProvider: widget.tileProvider,
                    tileBuilder: Theme.of(context).brightness == Brightness.dark
                        ? darkModeTileBuilder
                        : null,
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.sarkei.vrtx_tracker',
                  ),
                  if (_punkte.length > 1)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: [for (final p in _punkte) LatLng(p[0], p[1])],
                          color: Theme.of(context).colorScheme.primary,
                          strokeWidth: 5,
                        ),
                      ],
                    ),
                  if (_punkte.isNotEmpty)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: startPunkt,
                          width: 18,
                          height: 18,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  key: const Key('gps_tracking_controls'),
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _Stat('Zeit', dauerText(dauer)),
                          _Stat('Distanz', distanzText(distanz)),
                          _Stat('Pace', paceText(sekKm)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _laeuft
                                ? FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: Colors.orange,
                                    ),
                                    onPressed: _pause,
                                    icon: const Icon(Icons.pause),
                                    label: const Text('Pause'),
                                  )
                                : FilledButton.icon(
                                    onPressed: _gestartet == null
                                        ? _start
                                        : _fortsetzen,
                                    icon: const Icon(Icons.play_arrow),
                                    label: Text(
                                      _gestartet == null
                                          ? 'Start'
                                          : 'Fortsetzen',
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Theme.of(context)
                                    .colorScheme
                                    .primary,
                                foregroundColor: Theme.of(context)
                                    .colorScheme
                                    .onPrimary,
                                disabledBackgroundColor: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest,
                                disabledForegroundColor: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                              onPressed: _gestartet == null
                                  ? null
                                  : _speichernUndBeenden,
                              icon: const Icon(Icons.stop),
                              label: const Text('Speichern'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _beenden() async {
    if (_gestartet == null) {
      Navigator.of(context).pop(false);
      return;
    }
    final aktion = await showDialog<_BeendenAktion>(
      context: context,
      builder: (ctx) => VrtxAlertDialog(
        title: const Text('Einheit beenden?'),
        content: const Text(
          'Speichere die aufgezeichnete Strecke, verwirf sie oder kehre zur laufenden Einheit zurück.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, _BeendenAktion.verwerfen),
            child: const Text('Verwerfen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, _BeendenAktion.speichern),
            child: const Text('Speichern'),
          ),
        ],
      ),
    );
    if (!mounted || aktion == null) return;
    if (aktion == _BeendenAktion.speichern) {
      await _speichernUndBeenden();
    } else {
      // Der Dialog-Route muss zuerst vollständig aus dem Navigator entfernt
      // werden. Sonst kann ein sofortiges pop die falsche Route treffen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop(false);
      });
    }
  }
}

enum _BeendenAktion { speichern, verwerfen }

class _Stat extends StatelessWidget {
  final String titel;
  final String wert;
  const _Stat(this.titel, this.wert);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          wert,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        Text(titel, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
