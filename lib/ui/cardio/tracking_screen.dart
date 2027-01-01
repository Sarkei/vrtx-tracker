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
import '../../core/gps_draft.dart';
import '../../core/gps_quality.dart';
import '../../core/navigation.dart';
import '../../core/route_models.dart';
import '../../core/util.dart';
import '../../services/sprachausgabe.dart';
import '../../data/db.dart' hide CardioRoute;
import '../../state/app_state.dart';
import '../../state/settings.dart';
import '../../state/tracking_draft.dart';

/// GPS-Tracking: Live-Position über geolocator, Strecke und Pace laufend
/// berechnet, Karte mit bisheriger Route. Der Android-Vordergrunddienst
/// (ForegroundNotificationConfig) hält das Tracking am Leben.
class TrackingScreen extends ConsumerStatefulWidget {
  final String typ;
  final TileProvider? tileProvider;
  final CardioRoute? route;
  final Sprachausgabe? sprachausgabe;

  const TrackingScreen({
    super.key,
    required this.typ,
    this.tileProvider,
    this.route,
    this.sprachausgabe,
  });

  @override
  ConsumerState<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends ConsumerState<TrackingScreen> {
  final _punkte = <List<double>>[];
  StreamSubscription<Position>? _abo;
  LocationSettings? _standortEinstellungen;
  Timer? _uhr;
  DateTime? _gestartet;
  DateTime? _pausiertSeit;
  int _pausiertSek = 0;
  bool _laeuft = false;
  final MapController _kartenController = MapController();
  final List<GpsPunkt> _rohpunkte = [];
  late final Sprachausgabe _sprachausgabe;
  NavigationStatus? _navigation;
  String? _letzteAnsageSchluessel;
  int _verworfenGps = 0;
  int _verworfenVorSegment = 0;
  int _segmentBeginIndex = 0;
  final Set<int> _segmentStarts = <int>{0};
  String? _gpsFehler;
  double _distanzM = 0.0;
  int _segmentDistanzPunkte = 0;

  // GPS-Draft-Persistenz (F8a): Zeitpunkt/Punktestand des letzten
  // gespeicherten Drafts für die Drossel (alle 10 s oder 20 Punkte).
  DateTime? _letzterDraftZeit;
  int _letzterDraftPunkte = 0;

  /// True, sobald die Aufzeichnung regulär gespeichert oder ausdrücklich
  /// verworfen wurde — dann darf dispose keinen Draft mehr anlegen.
  bool _draftErledigt = false;

  List<int> get _segmentGrenzen {
    final grenzen = <int>{
      ..._segmentStarts,
      _punkte.length,
    }.where((index) => index >= 0 && index <= _punkte.length).toList()..sort();
    return grenzen;
  }

  List<Polyline> _trackingPolylines(Color farbe) {
    final grenzen = _segmentGrenzen;
    return [
      for (var index = 0; index < grenzen.length - 1; index += 1)
        if (grenzen[index + 1] - grenzen[index] > 1)
          Polyline(
            points: [
              for (final p in _punkte.sublist(
                grenzen[index],
                grenzen[index + 1],
              ))
                LatLng(p[0], p[1]),
            ],
            color: farbe,
            strokeWidth: 5,
          ),
    ];
  }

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
  void initState() {
    super.initState();
    _sprachausgabe = widget.sprachausgabe ?? FlutterTtsSprachausgabe();
    if (widget.route != null) {
      unawaited(
        _sprachausgabe.initialisieren().then((_) {
          if (mounted) setState(() {});
        }),
      );
    }
    // Offenen Draft einer früheren (z. B. abgestürzten) Aufzeichnung
    // desselben Typs anbieten (F8a).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_draftPruefen());
    });
  }

  @override
  void dispose() {
    // Läuft eine Aufzeichnung, bleibt ihr Stand als Draft erhalten,
    // damit sie beim nächsten Öffnen angeboten wird (F8a).
    if (!_draftErledigt && _gestartet != null && _punkte.isNotEmpty) {
      unawaited(_draftSpeichern());
    }
    _abo?.cancel();
    _uhr?.cancel();
    _kartenController.dispose();
    unawaited(_sprachausgabe.dispose());
    super.dispose();
  }

  /* ---------------------------------------------------- GPS-Draft (F8a) */

  GpsDraft _aktuellerDraft() => GpsDraft(
    typ: widget.typ,
    startedAt: _gestartet ?? clock.now(),
    punkte: List.of(_punkte),
    segmentStarts: _segmentStarts.toList(),
    distanzM: _distanzM,
    pausiertSek: _pausiertSek,
    routeClientId: widget.route?.clientId,
  );

  Future<void> _draftSpeichern() async {
    if (_gestartet == null) return;
    _letzterDraftZeit = clock.now();
    _letzterDraftPunkte = _punkte.length;
    try {
      await trackingDraftSpeichern(ref.read(dbProvider), _aktuellerDraft());
    } catch (_) {
      // Der Draft ist eine Wiederherstellungs-Hilfe; ein Fehler hier darf
      // die laufende Aufzeichnung nicht stören.
    }
  }

  /// Gedrosseltes Fortschreiben: alle 10 Sekunden oder alle 20 Punkte.
  void _draftVielleichtSpeichern() {
    if (_gestartet == null || _punkte.isEmpty) return;
    final jetzt = clock.now();
    final faelligZeit =
        _letzterDraftZeit == null ||
        jetzt.difference(_letzterDraftZeit!) >= const Duration(seconds: 10);
    final faelligPunkte = _punkte.length - _letzterDraftPunkte >= 20;
    if (faelligZeit || faelligPunkte) {
      unawaited(_draftSpeichern());
    }
  }

  Future<void> _draftPruefen() async {
    if (!mounted || _gestartet != null) return;
    final db = ref.read(dbProvider);
    final draft = await trackingDraftLesen(db);
    if (!mounted || draft == null) return;
    if (draft.typ != widget.typ) {
      // Der Draft gehört zu einer anderen Sportart und bleibt liegen,
      // bis deren Tracking geöffnet wird.
      return;
    }
    if (!draft.hatPunkte) {
      await trackingDraftLoeschen(db);
      return;
    }
    final wiederherstellen = await showDialog<bool>(
      context: context,
      builder: (ctx) => VrtxAlertDialog(
        title: const Text('Aufzeichnung wiederherstellen?'),
        content: Text(
          'Es gibt eine nicht gespeicherte Aufzeichnung vom '
          '${draft.startedAt.day}.${draft.startedAt.month}.${draft.startedAt.year} '
          'mit ${draft.punkte.length} GPS-Punkten. Wiederherstellen setzt '
          'sie im Pausenmodus fort; Verwerfen löscht sie endgültig.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Verwerfen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Wiederherstellen'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    // In beiden Fällen ist der Draft entschieden: Beim Wiederherstellen
    // lebt der Stand im Speicher weiter und wird periodisch neu
    // gespeichert, beim Verwerfen ist er weg.
    await trackingDraftLoeschen(db);
    if (wiederherstellen != true) return;
    setState(() {
      _gestartet = draft.startedAt;
      _punkte.addAll(draft.punkte);
      _segmentStarts
        ..clear()
        ..addAll(draft.segmentStarts)
        // Wiederhergestellte Punkte bilden ein geschlossenes Segment;
        // neue Punkte starten ein frisches Segment am Ende.
        ..add(_punkte.length);
      _segmentBeginIndex = _punkte.length;
      _segmentDistanzPunkte = 0;
      _distanzM = draft.distanzM;
      _pausiertSek = draft.pausiertSek;
      _pausiertSeit = clock.now();
      _laeuft = false;
      _letzterDraftPunkte = _punkte.length;
      _letzterDraftZeit = clock.now();
    });
    _uhr = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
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

    _standortEinstellungen = einstellungen;
    _positionsAboStarten();
  }

  void _pause() {
    // Abo ganz beenden statt nur zu pausieren: Ein pausiertes Abo würde
    // Positionen puffern und beim Fortsetzen nachliefern – die Strecke der
    // Pause würde fälschlich mitzählen. Frisches Abo beim Fortsetzen.
    _abo?.cancel();
    _abo = null;
    setState(() {
      _pausiertSeit = clock.now();
      _laeuft = false;
    });
    unawaited(_draftSpeichern());
  }

  void _positionsAboStarten() {
    _abo = Geolocator.getPositionStream(
      locationSettings: _standortEinstellungen!,
    ).listen((
      pos,
    ) {
      if (_pausiertSeit != null) return;
      _rohpunkte.add(
        GpsPunkt(
          latitude: pos.latitude,
          longitude: pos.longitude,
          altitudeM: pos.altitude,
          accuracyM: pos.accuracy,
          speedMps: pos.speed,
          timestamp: pos.timestamp,
        ),
      );
      final gefiltert = filterGpsPunkte(
        _rohpunkte,
        maxSpeedKmh: switch (widget.typ) {
          'radfahren' => 100.0,
          'laufen' => 40.0,
          'wandern' => 20.0,
          _ => 80.0,
        },
      );
      NavigationStatus? navigation;
      String? ansage;
      final route = widget.route;
      if (route != null && gefiltert.punkte.isNotEmpty) {
        final letzter = gefiltert.punkte.last;
        navigation = navigationStand(
          shape: route.shape,
          manoever: route.manoever,
          position: RoutePunkt(letzter.latitude, letzter.longitude),
        );
        final maneuver = navigation.naechstesManoever;
        final position = maneuver?.position;
        if (maneuver != null && position != null) {
          final schluessel =
              '${maneuver.instruction}:${position.latitude}:${position.longitude}';
          if (schluessel != _letzteAnsageSchluessel) {
            _letzteAnsageSchluessel = schluessel;
            final distanz = navigation.distanzZumNaechstenM.round();
            ansage = distanz <= 5
                ? 'Jetzt: ${maneuver.instruction}'
                : '${maneuver.instruction} in $distanz Metern';
          }
        }
      }
      setState(() {
        // Nur das aktive Segment wird bei jedem GPS-Punkt neu gefiltert.
        // Ältere Segmente bleiben unverändert und werden nicht über die
        // Pause hinweg miteinander verbunden.
        final neueSegmentPunkte = gefiltert.punkte
            .map(
              (punkt) => [punkt.latitude, punkt.longitude, punkt.altitudeM ?? 0],
            )
            .toList();
        // Distanz inkrementell: nur die Segmente zu neu akzeptierten
        // Punkten auf die laufende Summe addieren, statt die Gesamtstrecke
        // bei jedem Punkt neu zu berechnen.
        for (
          var i = _segmentDistanzPunkte == 0 ? 1 : _segmentDistanzPunkte;
          i < neueSegmentPunkte.length;
          i++
        ) {
          final a = neueSegmentPunkte[i - 1];
          final b = neueSegmentPunkte[i];
          _distanzM += haversineM(a[0], a[1], b[0], b[1]);
        }
        _segmentDistanzPunkte = neueSegmentPunkte.length;
        _punkte.removeRange(_segmentBeginIndex, _punkte.length);
        _punkte.addAll(neueSegmentPunkte);
        _verworfenGps = gefiltert.verworfenGesamt;
        _navigation = navigation;
        _gpsFehler = null;
      });
      if (ansage != null) unawaited(_sprachausgabe.ansagen(ansage));
      _draftVielleichtSpeichern();
      if (_punkte.isNotEmpty) {
        final letzte = _punkte.last;
        _kartenController.move(
          LatLng(letzte[0], letzte[1]),
          _punkte.length == 1 ? 15 : _kartenController.camera.zoom,
        );
      }
    },
    onError: (Object fehler) {
      if (!mounted) return;
      setState(() {
        _gpsFehler =
            'GPS-Aufzeichnung gestört ($fehler). Bitte prüfe Standortdienste und Berechtigung.';
      });
    },
    );
  }

  void _fortsetzen() {
    setState(() {
      if (_pausiertSeit != null) {
        _pausiertSek += clock.now().difference(_pausiertSeit!).inSeconds;
        _pausiertSeit = null;
        if (_rohpunkte.isNotEmpty) {
          _segmentStarts.add(_punkte.length);
          _segmentBeginIndex = _punkte.length;
          _rohpunkte.clear();
          _verworfenVorSegment += _verworfenGps;
          _verworfenGps = 0;
          _segmentDistanzPunkte = 0;
        }
      }
      _laeuft = true;
    });
    if (_standortEinstellungen != null) _positionsAboStarten();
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
            routeClientId: Value(widget.route?.clientId),
          ),
        );
    // Die Aufzeichnung ist jetzt regulär gespeichert: Draft löschen.
    _draftErledigt = true;
    await trackingDraftLoeschen(db);
    await pushUngesichert(ref);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final dauer = _verstrichenS;
    final distanz = _distanzM;
    final sekKm = paceSekProKm(dauerSek: dauer, distanzM: distanz);
    final startPunkt = _punkte.isNotEmpty
        ? LatLng(_punkte.last[0], _punkte.last[1])
        : widget.route?.shape.firstOrNull == null
        ? null
        : LatLng(
            widget.route!.shape.first.latitude,
            widget.route!.shape.first.longitude,
          );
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
                  initialCenter: startPunkt ?? const LatLng(51, 10),
                  initialZoom: startPunkt == null ? 6 : 15,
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
                  if (widget.route != null && widget.route!.shape.length > 1)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: [
                            for (final punkt in widget.route!.shape)
                              LatLng(punkt.latitude, punkt.longitude),
                          ],
                          color: Theme.of(context).colorScheme.tertiary,
                          strokeWidth: 4,
                        ),
                      ],
                    ),
                  if (_punkte.length > 1)
                    PolylineLayer(
                      polylines: _trackingPolylines(
                        Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  if (startPunkt != null)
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
            if (_gpsFehler != null)
              Container(
                key: const Key('gps_fehler_status'),
                width: double.infinity,
                color: Theme.of(context).colorScheme.errorContainer,
                padding: const EdgeInsets.all(16),
                child: Text(
                  _gpsFehler!,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
              ),
            if (_navigation != null)
              Container(
                key: const Key('navigation_status'),
                width: double.infinity,
                color: Theme.of(context).colorScheme.primaryContainer,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _navigation!.zielErreicht
                          ? 'Ziel erreicht'
                          : _navigation!.naechstesManoever != null
                          ? '${_navigation!.naechstesManoever!.instruction}: ${_navigation!.distanzZumNaechstenM.round()} m entlang der Route'
                          : 'Ziel: ${_navigation!.distanzZumZielM.round()} m entlang der Route',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (_navigation!.abweichungVonRouteM > 50)
                      Text(
                        'GPS-Position etwa ${_navigation!.abweichungVonRouteM.round()} m von der gespeicherten Route entfernt. Bitte prüfe deine Position.',
                      ),
                    if (_verworfenVorSegment + _verworfenGps > 0)
                      Text(
                        '${_verworfenVorSegment + _verworfenGps} unplausible GPS-Punkte verworfen.',
                      ),
                    if (_sprachausgabe.letzterFehler != null)
                      Text(_sprachausgabe.letzterFehler!),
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
      // Ausdrücklich verworfen: Auch den Draft löschen (F8a).
      _draftErledigt = true;
      await trackingDraftLoeschen(ref.read(dbProvider));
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
