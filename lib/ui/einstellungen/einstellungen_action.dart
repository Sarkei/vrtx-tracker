import 'package:flutter/material.dart';

import 'einstellungen_screen.dart';

Future<void> einstellungenOeffnen(BuildContext context) {
  return Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => const EinstellungenScreen()));
}

class EinstellungenAction extends StatelessWidget {
  const EinstellungenAction({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      key: const Key('einstellungen_action'),
      tooltip: 'Einstellungen öffnen',
      onPressed: () => einstellungenOeffnen(context),
      icon: const Icon(Icons.settings_outlined),
    );
  }
}
