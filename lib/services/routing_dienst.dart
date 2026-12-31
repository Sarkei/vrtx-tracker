import 'dart:convert';

import 'package:clock/clock.dart';

import '../core/route_models.dart';
import '../data/api.dart';
import '../data/db.dart' as db;

CardioRoute routeAusDb(db.CardioRoute zeile) {
  Map<String, dynamic> objekt(String? roh) {
    if (roh == null || roh.isEmpty) return {};
    try {
      final wert = jsonDecode(roh);
      return wert is Map ? Map<String, dynamic>.from(wert) : {};
    } catch (_) {
      return {};
    }
  }

  List<dynamic> liste(String? roh) {
    if (roh == null || roh.isEmpty) return const [];
    try {
      final wert = jsonDecode(roh);
      return wert is List ? wert : const [];
    } catch (_) {
      return const [];
    }
  }

  final shape = objekt(zeile.shape);
  final startZiel = objekt(zeile.startUndZielKoordinaten);
  return CardioRoute.fromJson({
    'clientId': zeile.clientId,
    'name': zeile.name,
    'profil': zeile.profil,
    'zielDistanzM': zeile.zielDistanzM,
    'tatsaechlicheDistanzM': zeile.tatsaechlicheDistanzM,
    'dauerS': zeile.dauerS,
    'encodedShape': shape['encodedShape'],
    'shape': shape['shape'],
    'manoever': liste(zeile.manoeverJson),
    'attribution': zeile.attribution,
    'start': startZiel['start'],
    'ziel': startZiel['ziel'],
    'waypoints': liste(zeile.waypointsJson),
    'datenStand': startZiel['datenStand'],
    'quelle': startZiel['quelle'],
    'erstelltAm': zeile.createdAt.toIso8601String(),
  });
}

class RoutingErgebnis {
  final CardioRoute route;
  final List<CardioRoute> alternativen;
  final int kandidatenGeprueft;
  final int kandidatenErfolgreich;
  final String? statusHinweis;

  const RoutingErgebnis({
    required this.route,
    required this.alternativen,
    required this.kandidatenGeprueft,
    required this.kandidatenErfolgreich,
    required this.statusHinweis,
  });
}

class RoutingStatus {
  final bool verfuegbar;
  final String? version;
  final bool? hasTiles;
  final DateTime? datenStand;

  const RoutingStatus({
    required this.verfuegbar,
    required this.version,
    required this.hasTiles,
    required this.datenStand,
  });

  factory RoutingStatus.fromJson(Map<String, dynamic> json) => RoutingStatus(
    verfuegbar: json['verfuegbar'] as bool? ?? false,
    version: json['version'] as String?,
    hasTiles: json['hasTiles'] as bool?,
    datenStand: DateTime.tryParse(json['datenStand'] as String? ?? ''),
  );
}

/// Schmaler Adapter zwischen VRTX-Backend und den fachlichen Routenmodellen.
/// Niemals werden Ziel-, Distanz- oder Kartenstandswerte lokal erfunden.
class RoutingDienst {
  final ApiClient _api;

  const RoutingDienst(this._api);

  Future<RoutingStatus> status() async =>
      RoutingStatus.fromJson(await _api.routingStatus());

  Future<RoutingErgebnis> berechnen({
    required String clientId,
    required String name,
    required RoutePunkt start,
    required RouteProfil profil,
    RoutePunkt? ziel,
    List<RoutePunkt> waypoints = const [],
    double? zielDistanzM,
  }) async {
    if (ziel == null && zielDistanzM == null) {
      throw const ApiException(
        'Bitte gib ein Ziel oder eine Zieldistanz ein.',
        0,
      );
    }
    final antwort = await _api.routingRoute({
      'start': start.toJson(),
      if (ziel != null) 'ziel': ziel.toJson(),
      'waypoints': waypoints.map((punkt) => punkt.toJson()).toList(),
      if (zielDistanzM != null) 'zielDistanzM': zielDistanzM,
      'profil': profil.name,
    });
    final jetzt = clock.now().toIso8601String();
    final route = CardioRoute.fromJson({
      ...antwort,
      'clientId': clientId,
      'name': name,
      'erstelltAm': jetzt,
    });
    final alternativenRoh = antwort['alternativen'] as List? ?? const [];
    final alternativen = <CardioRoute>[];
    for (var index = 0; index < alternativenRoh.length; index += 1) {
      final wert = alternativenRoh[index];
      if (wert is! Map) continue;
      alternativen.add(
        CardioRoute.fromJson({
          ...Map<String, dynamic>.from(wert),
          'profil': profil.name,
          'start': start.toJson(),
          'ziel': ziel?.toJson(),
          'waypoints': waypoints.map((punkt) => punkt.toJson()).toList(),
          'zielDistanzM': zielDistanzM,
          'clientId': '$clientId-alt-${index + 1}',
          'name': '$name, Alternative ${index + 1}',
          'erstelltAm': jetzt,
          'datenStand': antwort['datenStand'],
          'quelle': antwort['quelle'],
          'attribution': antwort['attribution'],
        }),
      );
    }
    return RoutingErgebnis(
      route: route,
      alternativen: List.unmodifiable(alternativen),
      kandidatenGeprueft: (antwort['kandidatenGeprueft'] as num?)?.toInt() ?? 1,
      kandidatenErfolgreich:
          (antwort['kandidatenErfolgreich'] as num?)?.toInt() ?? 1,
      statusHinweis: antwort['statusHinweis'] as String?,
    );
  }
}
