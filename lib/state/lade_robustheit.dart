import 'dart:async';

import '../data/api.dart';

bool istTransienterFehler(Object fehler) {
  if (fehler is ApiException) {
    return fehler.status == 0 || fehler.status >= 500;
  }
  return true;
}

Future<T> mitWiederholung<T>(
  Future<T> Function() aufruf, {
  int maxVersuche = 3,
  Duration basis = const Duration(milliseconds: 400),
  Future<void> Function(Duration)? warten,
}) async {
  var versuch = 1;
  while (true) {
    try {
      return await aufruf();
    } catch (fehler) {
      if (!istTransienterFehler(fehler) || versuch >= maxVersuche) {
        rethrow;
      }
      final wartezeit = basis * (1 << (versuch - 1));
      if (warten != null) {
        await warten(wartezeit);
      } else {
        await Future.delayed(wartezeit);
      }
      versuch += 1;
    }
  }
}
