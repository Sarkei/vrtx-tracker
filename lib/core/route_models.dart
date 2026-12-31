import 'dart:math' as math;

enum RouteProfil {
  rennrad,
  gravel,
  mountainbike,
  wandern;

  String get label => switch (this) {
    RouteProfil.rennrad => 'Rennrad',
    RouteProfil.gravel => 'Gravel',
    RouteProfil.mountainbike => 'Mountainbike',
    RouteProfil.wandern => 'Wandern',
  };

  static RouteProfil fromStorage(String? wert) =>
      values.asNameMap()[wert] ?? RouteProfil.gravel;
}

extension on List<RouteProfil> {
  Map<String, RouteProfil> asNameMap() => {
    for (final wert in this) wert.name: wert,
  };
}

class RoutePunkt {
  final double latitude;
  final double longitude;

  const RoutePunkt(this.latitude, this.longitude);

  Map<String, dynamic> toJson() => {'lat': latitude, 'lon': longitude};

  factory RoutePunkt.fromJson(Map<String, dynamic> json) => RoutePunkt(
    (json['lat'] as num).toDouble(),
    (json['lon'] as num).toDouble(),
  );
}

class RouteManaver {
  final String instruction;
  final double? distanzM;
  final int? dauerS;
  final RoutePunkt? position;

  const RouteManaver({
    required this.instruction,
    this.distanzM,
    this.dauerS,
    this.position,
  });

  Map<String, dynamic> toJson() => {
    'instruction': instruction,
    'distanzM': distanzM,
    'dauerS': dauerS,
    'position': position?.toJson(),
  };

  factory RouteManaver.fromJson(Map<String, dynamic> json) => RouteManaver(
    instruction: json['instruction'] as String? ?? '',
    distanzM: (json['distanzM'] as num?)?.toDouble(),
    dauerS: (json['dauerS'] as num?)?.toInt(),
    position: json['position'] == null
        ? null
        : RoutePunkt.fromJson(
            Map<String, dynamic>.from(json['position'] as Map),
          ),
  );
}

class CardioRoute {
  final String clientId;
  final String name;
  final RouteProfil profil;
  final double? zielDistanzM;
  final double tatsaechlicheDistanzM;
  final int dauerS;
  final String encodedShape;
  final List<RoutePunkt> shape;
  final List<RouteManaver> manoever;
  final String attribution;
  final RoutePunkt? start;
  final RoutePunkt? ziel;
  final List<RoutePunkt> waypoints;
  final DateTime? datenStand;
  final String quelle;
  final DateTime erstelltAm;

  const CardioRoute({
    required this.clientId,
    required this.name,
    required this.profil,
    required this.zielDistanzM,
    required this.tatsaechlicheDistanzM,
    required this.dauerS,
    required this.encodedShape,
    required this.shape,
    required this.manoever,
    this.attribution = '© OpenStreetMap-Mitwirkende, ODbL',
    this.start,
    this.ziel,
    this.waypoints = const [],
    this.datenStand,
    this.quelle = 'Manuell',
    required this.erstelltAm,
  });

  double? get distanzAbweichungM {
    final ziel = zielDistanzM;
    if (ziel == null || ziel <= 0) return null;
    return (tatsaechlicheDistanzM - ziel).abs();
  }

  bool get istOfflineNutzbar => shape.length >= 2 && manoever.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'clientId': clientId,
    'name': name,
    'profil': profil.name,
    'zielDistanzM': zielDistanzM,
    'tatsaechlicheDistanzM': tatsaechlicheDistanzM,
    'dauerS': dauerS,
    'encodedShape': encodedShape,
    'shape': shape.map((punkt) => punkt.toJson()).toList(),
    'manoever': manoever.map((manaver) => manaver.toJson()).toList(),
    'attribution': attribution,
    'start': start?.toJson(),
    'ziel': ziel?.toJson(),
    'waypoints': waypoints.map((punkt) => punkt.toJson()).toList(),
    'datenStand': datenStand?.toIso8601String(),
    'quelle': quelle,
    'erstelltAm': erstelltAm.toIso8601String(),
  };

  factory CardioRoute.fromJson(Map<String, dynamic> json) {
    final encoded = json['encodedShape'] as String? ?? '';
    final shapeRoh = json['shape'] as List? ?? const [];
    final shape = shapeRoh.isNotEmpty
        ? shapeRoh
              .map(
                (punkt) => RoutePunkt.fromJson(
                  Map<String, dynamic>.from(punkt as Map),
                ),
              )
              .toList()
        : decodeValhallaShape(encoded);
    return CardioRoute(
      clientId: json['clientId'] as String? ?? '',
      name: json['name'] as String? ?? 'Route',
      profil: RouteProfil.fromStorage(json['profil'] as String?),
      zielDistanzM: (json['zielDistanzM'] as num?)?.toDouble(),
      tatsaechlicheDistanzM:
          (json['tatsaechlicheDistanzM'] as num?)?.toDouble() ?? 0,
      dauerS: (json['dauerS'] as num?)?.toInt() ?? 0,
      encodedShape: encoded,
      shape: List.unmodifiable(shape),
      manoever: List.unmodifiable(
        (json['manoever'] as List? ?? const []).map(
          (manaver) =>
              RouteManaver.fromJson(Map<String, dynamic>.from(manaver as Map)),
        ),
      ),
      attribution:
          json['attribution'] as String? ?? '© OpenStreetMap-Mitwirkende, ODbL',
      start: json['start'] == null
          ? null
          : RoutePunkt.fromJson(
              Map<String, dynamic>.from(json['start'] as Map),
            ),
      ziel: json['ziel'] == null
          ? null
          : RoutePunkt.fromJson(Map<String, dynamic>.from(json['ziel'] as Map)),
      waypoints: List.unmodifiable(
        (json['waypoints'] as List? ?? const []).whereType<Map>().map(
          (punkt) => RoutePunkt.fromJson(Map<String, dynamic>.from(punkt)),
        ),
      ),
      datenStand: DateTime.tryParse(json['datenStand'] as String? ?? ''),
      quelle: json['quelle'] as String? ?? 'Manuell',
      erstelltAm:
          DateTime.tryParse(json['erstelltAm'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// Dekodiert Valhallas encoded Polyline. Valhalla verwendet standardmäßig
/// Präzision 6; der Parameter ermöglicht auch den standardisierten Testvektor
/// mit Präzision 5.
List<RoutePunkt> decodeValhallaShape(String encoded, {int precision = 6}) {
  if (precision < 0 || precision > 8) {
    throw ArgumentError.value(precision, 'precision');
  }
  var index = 0;
  var latitude = 0;
  var longitude = 0;
  final factor = math.pow(10, precision).toInt();
  final punkte = <RoutePunkt>[];

  int readDelta() {
    var result = 0;
    var shift = 0;
    int byte;
    do {
      if (index >= encoded.length || shift > 30) {
        throw const FormatException('Die Polyline ist unvollständig.');
      }
      byte = encoded.codeUnitAt(index++) - 63;
      if (byte < 0) throw const FormatException('Ungültiges Polyline-Zeichen.');
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);
    return (result & 1) != 0 ? ~(result >> 1) : result >> 1;
  }

  while (index < encoded.length) {
    latitude += readDelta();
    longitude += readDelta();
    punkte.add(RoutePunkt(latitude / factor, longitude / factor));
  }
  return List.unmodifiable(punkte);
}
