import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/services/sprachausgabe.dart';

class _FakeEngine implements TtsEngine {
  final bool autoAbschliessen;
  final List<String> texte = [];
  final List<Completer<dynamic>> speakLaeufe = [];
  int stopAufrufe = 0;
  dynamic sprachErgebnis = 1;
  void Function(dynamic message)? errorHandler;

  _FakeEngine({this.autoAbschliessen = true});

  @override
  Future<dynamic> awaitSpeakCompletion(bool wait) async {
    if (!wait) throw StateError('Die Warteschlange benötigt Completion.');
    return 1;
  }

  @override
  Future<dynamic> setLanguage(String language) async {
    if (language != 'de-DE') throw StateError('Falsche Sprache');
    return sprachErgebnis;
  }

  @override
  Future<dynamic> setSpeechRate(double rate) async => 1;
  @override
  Future<dynamic> setVolume(double volume) async => 1;
  @override
  Future<dynamic> setPitch(double pitch) async => 1;

  @override
  Future<dynamic> speak(String text, {bool focus = false}) {
    if (!focus) throw StateError('Audiofokus fehlt');
    texte.add(text);
    if (autoAbschliessen) return Future<dynamic>.value(1);
    final completer = Completer<dynamic>();
    speakLaeufe.add(completer);
    return completer.future;
  }

  @override
  Future<dynamic> stop() async {
    stopAufrufe += 1;
    return 1;
  }

  @override
  void setErrorHandler(void Function(dynamic message) handler) {
    errorHandler = handler;
  }
}

Future<void> _flush() async {
  for (var index = 0; index < 8; index += 1) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test(
    'Ansagen laufen seriell und Wiederholen nutzt den letzten Erfolg',
    () async {
      final engine = _FakeEngine(autoAbschliessen: false);
      final service = FlutterTtsSprachausgabe(engine: engine);
      final erste = service.ansagen('Erste Ansage');
      await _flush();
      final zweite = service.ansagen('Zweite Ansage');
      await _flush();
      expect(engine.texte, ['Erste Ansage']);

      engine.speakLaeufe[0].complete(1);
      expect(await erste, isTrue);
      await _flush();
      expect(engine.texte, ['Erste Ansage', 'Zweite Ansage']);
      engine.speakLaeufe[1].complete(1);
      expect(await zweite, isTrue);

      final wiederholt = service.wiederholen();
      await _flush();
      expect(engine.texte, ['Erste Ansage', 'Zweite Ansage', 'Zweite Ansage']);
      engine.speakLaeufe[2].complete(1);
      expect(await wiederholt, isTrue);
      await service.dispose();
    },
  );

  test(
    'Stopp verwirft wartende Ansagen und neue Aufträge bleiben nutzbar',
    () async {
      final engine = _FakeEngine(autoAbschliessen: false);
      final service = FlutterTtsSprachausgabe(engine: engine);
      final aktuell = service.ansagen('Aktuell');
      await _flush();
      final wartend = service.ansagen('Verworfen');
      await _flush();

      await service.stoppen();
      expect(await aktuell, isFalse);
      expect(await wartend, isFalse);
      expect(engine.texte, ['Aktuell']);

      final neu = service.ansagen('Neu');
      await _flush();
      expect(engine.texte, ['Aktuell', 'Neu']);
      engine.speakLaeufe[1].complete(1);
      expect(await neu.timeout(const Duration(seconds: 1)), isTrue);
      engine.speakLaeufe[0].complete(1);
      await _flush();
      expect(engine.texte, ['Aktuell', 'Neu']);
      await service.dispose();
      expect(await service.ansagen('Nach Dispose'), isFalse);
    },
  );

  test(
    'Fehlende deutsche Engine und Speak-Fehler bleiben nicht fatal',
    () async {
      final engine = _FakeEngine()..sprachErgebnis = 0;
      final service = FlutterTtsSprachausgabe(engine: engine);
      expect(await service.ansagen('Test'), isFalse);
      expect(service.letzterFehler, contains('deutsche Sprachausgabe'));
      expect(await service.wiederholen(), isFalse);
      await service.dispose();
    },
  );
}
