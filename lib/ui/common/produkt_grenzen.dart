import 'package:flutter/material.dart';

const garminGrenzeText =
    'Garmin-Daten werden verzögert übernommen und sind keine Live-Messung. Herzfrequenz, Kalorien und Gesundheitswerte erscheinen nur, wenn die Quelle sie tatsächlich geliefert hat. Der jeweilige Datenstand bleibt sichtbar.';

const kiGrenzeText =
    'Text-, Foto- und Rezept-KI ist optional. KI- und OpenFoodFacts-Werte können ungenau sein. Quelle und Unsicherheit bleiben sichtbar, fehlende Pflichtwerte werden nicht erfunden und alle Angaben lassen sich vor dem Speichern bearbeiten.';

const standortGrenzeText =
    'Standortdaten werden nur nach deiner Freigabe für Tracking, Routing oder Navigation verwendet. Online-Kartenkacheln und gespeicherte Offline-Routen mit Shape und Manövern sind getrennt. Eine Zieldistanz ist eine Suchvorgabe, keine garantierte Routendistanz.';

const plattformGrenzeText =
    'GPS, Sprachausgabe, Audiofokus, Hintergrundausführung und Benachrichtigungen hängen vom Gerät und System ab. Unter Windows erscheinen Erinnerungen nur während der App-Laufzeit. Android-Home-Screen-Widgets sind unter Windows nicht verfügbar.';

/// Verbindliche, nüchterne Produktgrenzen an Onboarding und Einstellungen.
/// Die Texte behaupten keine erfolgreiche physische Geräteabnahme.
class ProduktGrenzenCard extends StatelessWidget {
  final bool mitPlattformgrenzen;

  const ProduktGrenzenCard({super.key, this.mitPlattformgrenzen = true});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final eintraege = [
      (Icons.watch_outlined, garminGrenzeText),
      (Icons.auto_awesome_outlined, kiGrenzeText),
      (Icons.location_on_outlined, standortGrenzeText),
      if (mitPlattformgrenzen) (Icons.devices_outlined, plattformGrenzeText),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Daten und Grenzen', style: textTheme.titleLarge),
            const SizedBox(height: 16),
            for (var index = 0; index < eintraege.length; index++) ...[
              if (index > 0) const Divider(height: 25),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    eintraege[index].$1,
                    size: 22,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      eintraege[index].$2,
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
