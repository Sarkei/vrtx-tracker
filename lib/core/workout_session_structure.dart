import 'dart:convert';

import 'workout_structure.dart';

/// Versionierter Speicherstand einer geführten Einheit. Die Struktur bleibt
/// unabhängig von Datenbank-IDs erhalten, damit Resume auch nach einer
/// späteren Bearbeitung der Vorlage möglich ist.
class GuidedWorkoutState {
  final List<WorkoutUebung> uebungen;
  final Map<String, dynamic> player;
  final Map<String, dynamic> drafts;

  const GuidedWorkoutState({
    required this.uebungen,
    required this.player,
    this.drafts = const {},
  });

  Map<String, dynamic> toJson() => {
    'version': 1,
    'uebungen': uebungen.map((uebung) => uebung.toJson()).toList(),
    'player': player,
    'drafts': drafts,
  };

  String encode() => jsonEncode(toJson());

  factory GuidedWorkoutState.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('Unbekannte Version der Trainingsstruktur.');
    }
    final rohUebungen = json['uebungen'];
    final rohPlayer = json['player'];
    final rohDrafts = json['drafts'];
    if (rohUebungen is! List || rohPlayer is! Map) {
      throw const FormatException('Die Trainingsstruktur ist unvollständig.');
    }
    final uebungen = <WorkoutUebung>[];
    for (final eintrag in rohUebungen) {
      if (eintrag is! Map) {
        throw const FormatException('Eine Trainingsübung ist ungültig.');
      }
      uebungen.add(WorkoutUebung.fromJson(Map<String, dynamic>.from(eintrag)));
    }
    final fehler = validateWorkoutStructure(uebungen);
    if (fehler.isNotEmpty) {
      throw FormatException(fehler.join(' '));
    }
    final drafts = <String, dynamic>{};
    if (rohDrafts != null) {
      if (rohDrafts is! Map) {
        throw const FormatException('Die Satzentwürfe sind ungültig.');
      }
      for (final eintrag in rohDrafts.entries) {
        final schluessel = eintrag.key;
        final wert = eintrag.value;
        if (schluessel is! String ||
            int.tryParse(schluessel) == null ||
            wert is! Map) {
          throw const FormatException('Ein Satzentwurf ist ungültig.');
        }
        drafts[schluessel] = Map<String, dynamic>.from(wert);
      }
    }
    return GuidedWorkoutState(
      uebungen: List.unmodifiable(uebungen),
      player: Map<String, dynamic>.from(rohPlayer),
      drafts: Map.unmodifiable(drafts),
    );
  }

  factory GuidedWorkoutState.decode(String quelle) {
    try {
      final json = jsonDecode(quelle);
      if (json is! Map) {
        throw const FormatException('Die Trainingsstruktur ist kein Objekt.');
      }
      return GuidedWorkoutState.fromJson(Map<String, dynamic>.from(json));
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Die Trainingsstruktur ist nicht lesbar.');
    }
  }
}
