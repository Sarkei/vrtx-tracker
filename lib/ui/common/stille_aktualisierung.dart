import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/dienste.dart';

class StilleAktualisierungTrigger extends ConsumerStatefulWidget {
  const StilleAktualisierungTrigger({super.key});

  @override
  ConsumerState<StilleAktualisierungTrigger> createState() =>
      _StilleAktualisierungTriggerState();
}

class _StilleAktualisierungTriggerState
    extends ConsumerState<StilleAktualisierungTrigger> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) stilleAktualisierung(ref);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
