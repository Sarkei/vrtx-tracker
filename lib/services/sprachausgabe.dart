import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';

/// Austauschbare Sprachausgabe. Die Player-Logik hängt nicht am Plugin und
/// kann in Tests mit einer Fake-Implementierung geführt werden.
abstract interface class Sprachausgabe {
  bool get initialisiert;
  String? get letzterFehler;
  Future<bool> initialisieren();
  Future<bool> ansagen(String text);
  Future<bool> wiederholen();
  Future<void> stoppen();
  Future<void> dispose();
}

/// Schmale Engine-Grenze für deterministische Tests ohne Plattform-Plugin.
abstract interface class TtsEngine {
  Future<dynamic> awaitSpeakCompletion(bool wait);
  Future<dynamic> setLanguage(String language);
  Future<dynamic> setSpeechRate(double rate);
  Future<dynamic> setVolume(double volume);
  Future<dynamic> setPitch(double pitch);
  Future<dynamic> speak(String text, {bool focus = false});
  Future<dynamic> stop();
  void setErrorHandler(void Function(dynamic message) handler);
}

class _FlutterTtsEngine implements TtsEngine {
  final FlutterTts _tts = FlutterTts();

  @override
  Future<dynamic> awaitSpeakCompletion(bool wait) =>
      _tts.awaitSpeakCompletion(wait);

  @override
  Future<dynamic> setLanguage(String language) => _tts.setLanguage(language);

  @override
  Future<dynamic> setSpeechRate(double rate) => _tts.setSpeechRate(rate);

  @override
  Future<dynamic> setVolume(double volume) => _tts.setVolume(volume);

  @override
  Future<dynamic> setPitch(double pitch) => _tts.setPitch(pitch);

  @override
  Future<dynamic> speak(String text, {bool focus = false}) =>
      _tts.speak(text, focus: focus);

  @override
  Future<dynamic> stop() => _tts.stop();

  @override
  void setErrorHandler(void Function(dynamic message) handler) {
    _tts.setErrorHandler(handler);
  }
}

class _SprachAuftrag {
  final String text;
  final int generation;
  final Completer<bool> completer = Completer<bool>();

  _SprachAuftrag(this.text, this.generation);
}

/// Serielle deutsche Sprachausgabe mit FIFO-Warteschlange. Stopp invalidiert
/// aktuelle und wartende Aufträge, damit eine verworfene Ansage nicht später
/// doch noch erscheint. Die Engine meldet mit awaitSpeakCompletion(true) das
/// Ende einer Ansage, erst danach startet die nächste.
class FlutterTtsSprachausgabe implements Sprachausgabe {
  final TtsEngine _tts;
  final List<_SprachAuftrag> _warteschlange = [];
  final Map<int, _SprachAuftrag> _aktuelle = {};
  final Set<int> _aktiveWorker = {};
  Future<bool>? _initialisierungsLauf;
  bool _initialisiert = false;
  bool _verworfen = false;
  int _generation = 0;
  String? _letzterFehler;
  String? _letzterErfolgreicherText;

  FlutterTtsSprachausgabe({TtsEngine? engine})
    : _tts = engine ?? _FlutterTtsEngine();

  @override
  bool get initialisiert => _initialisiert;

  @override
  String? get letzterFehler => _letzterFehler;

  @override
  Future<bool> initialisieren() async {
    if (_verworfen) return false;
    if (_initialisiert) return true;
    final bestehenderLauf = _initialisierungsLauf;
    if (bestehenderLauf != null) return bestehenderLauf;
    final lauf = _initialisierenIntern();
    _initialisierungsLauf = lauf;
    try {
      return await lauf;
    } finally {
      _initialisierungsLauf = null;
    }
  }

  Future<bool> _initialisierenIntern() async {
    try {
      await _tts.awaitSpeakCompletion(true);
      final sprachErgebnis = await _tts.setLanguage('de-DE');
      if (sprachErgebnis == 0) {
        throw StateError('Die Sprache wurde vom System abgelehnt.');
      }
      await _tts.setSpeechRate(0.95);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      _tts.setErrorHandler((_) {
        _letzterFehler = 'Die Sprachausgabe ist derzeit nicht verfügbar. Das Training funktioniert weiter ohne Ton.';
        _initialisiert = false;
      });
      _initialisiert = true;
      _letzterFehler = null;
    } catch (_) {
      _initialisiert = false;
      _letzterFehler = 'Die deutsche Sprachausgabe konnte nicht gestartet werden. Prüfe die Systemstimme. Das Training funktioniert weiter ohne Ton.';
    }
    return _initialisiert;
  }

  @override
  Future<bool> ansagen(String text) {
    final bereiterText = text.trim();
    if (bereiterText.isEmpty || _verworfen) {
      return Future<bool>.value(false);
    }
    final generation = _generation;
    final auftrag = _SprachAuftrag(bereiterText, generation);
    _warteschlange.add(auftrag);
    unawaited(_arbeiteWarteschlange(generation));
    return auftrag.completer.future;
  }

  Future<void> _arbeiteWarteschlange(int generation) async {
    if (_aktiveWorker.contains(generation)) return;
    _aktiveWorker.add(generation);
    try {
      while (generation == _generation && !_verworfen) {
        final index = _warteschlange.indexWhere(
          (auftrag) => auftrag.generation == generation,
        );
        if (index < 0) break;
        final auftrag = _warteschlange.removeAt(index);
        _aktuelle[generation] = auftrag;
        final erfolg = await _ansagenDirekt(auftrag);
        _abschliessen(auftrag, erfolg);
        if (identical(_aktuelle[generation], auftrag)) {
          _aktuelle.remove(generation);
        }
      }
    } finally {
      _aktiveWorker.remove(generation);
    }
  }

  void _abschliessen(_SprachAuftrag auftrag, bool erfolg) {
    if (!auftrag.completer.isCompleted) auftrag.completer.complete(erfolg);
  }

  Future<bool> _ansagenDirekt(_SprachAuftrag auftrag) async {
    if (auftrag.generation != _generation) return false;
    if (!_initialisiert && !await initialisieren()) return false;
    if (auftrag.generation != _generation) return false;
    try {
      final ergebnis = await _tts.speak(auftrag.text, focus: true);
      if (ergebnis == 0) {
        throw StateError('Die Ansage wurde vom System abgelehnt.');
      }
      if (auftrag.generation != _generation) return false;
      _letzterErfolgreicherText = auftrag.text;
      _letzterFehler = null;
      return true;
    } catch (_) {
      if (auftrag.generation == _generation) {
        _letzterFehler = 'Die Ansage konnte nicht abgespielt werden. Das Training funktioniert weiter ohne Ton.';
      }
      return false;
    }
  }

  @override
  Future<bool> wiederholen() {
    final text = _letzterErfolgreicherText;
    if (text == null) return Future<bool>.value(false);
    return ansagen(text);
  }

  @override
  Future<void> stoppen() async {
    _generation += 1;
    final wartend = List<_SprachAuftrag>.from(_warteschlange);
    _warteschlange.clear();
    final aktuelle = List<_SprachAuftrag>.from(_aktuelle.values);
    _aktuelle.clear();
    for (final auftrag in [...wartend, ...aktuelle]) {
      _abschliessen(auftrag, false);
    }
    try {
      await _tts.stop();
    } catch (_) {
      // Beim Beenden darf ein fehlendes Plugin den Player nicht blockieren.
    }
  }

  @override
  Future<void> dispose() async {
    _verworfen = true;
    await stoppen();
  }
}
