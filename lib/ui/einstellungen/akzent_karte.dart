import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/akzent.dart';
import '../../state/settings.dart';

/// Auswahl der Akzentfarbe. Die Primärfarben der App folgen der Wahl
/// unmittelbar in beiden Designs; gespeichert wird der Enum-Name.
class AkzentKarte extends ConsumerWidget {
  const AkzentKarte({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(einstellungenProvider);
    return Card(
      key: const Key('akzent_karte'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.palette_outlined),
              title: Text('Akzentfarbe'),
              subtitle: Text(
                'Wirkt auf Schaltflächen, Hervorhebungen und Fortschritte.',
              ),
            ),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final a in VrtxAkzent.values)
                  AkzentKreis(
                    akzent: a,
                    gewaehlt: e.akzent == a.schluessel,
                    onWahl: () => ref
                        .read(einstellungenProvider.notifier)
                        .speichern(e.kopie(akzent: a.schluessel)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class AkzentKreis extends StatelessWidget {
  const AkzentKreis({
    super.key,
    required this.akzent,
    required this.gewaehlt,
    required this.onWahl,
  });

  final VrtxAkzent akzent;
  final bool gewaehlt;
  final VoidCallback onWahl;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    final dunkel = schema.brightness == Brightness.dark;
    return Semantics(
      label: akzent.titel,
      button: true,
      selected: gewaehlt,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: akzent.titel,
            child: InkWell(
              onTap: onWahl,
              customBorder: const CircleBorder(),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: akzent.farbe(schema.brightness),
                  border: Border.fromBorderSide(
                    BorderSide(
                      width: gewaehlt ? 3 : 1,
                      color: gewaehlt
                          ? schema.primary
                          : (dunkel ? Colors.white : Colors.black).withValues(
                              alpha: 0.12,
                            ),
                    ),
                  ),
                ),
                child: gewaehlt
                    ? Icon(
                        Icons.check,
                        size: 22,
                        color: akzent.vordergrund(schema.brightness),
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 56,
            child: Text(
              akzent.titel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
