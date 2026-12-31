import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/sprachausgabe.dart';

final sprachausgabeProvider = Provider<Sprachausgabe>((ref) {
  final dienst = FlutterTtsSprachausgabe();
  ref.onDispose(() => unawaited(dienst.dispose()));
  return dienst;
});
