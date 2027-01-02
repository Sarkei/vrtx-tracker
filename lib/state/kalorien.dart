import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/kalorien_block.dart';
import 'app_state.dart';

final kalorienHeuteProvider = Provider<KalorienBlock>(
  (ref) => kalorienBlockAufloesen(
    ref.watch(gesundheitHeuteProvider).valueOrNull,
  ),
);
