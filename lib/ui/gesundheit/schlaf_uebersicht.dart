import 'package:flutter/material.dart';

import '../../core/schlaf.dart';
import '../../core/theme.dart';
import '../../core/util.dart';
import '../../data/db.dart';

/// Verdichtete Schlafansicht für Karte und Vollbilddetail.
/// Fehlende Phasen bleiben sichtbar als fehlende Werte und werden nie zu null.
class SchlafUebersicht extends StatelessWidget {
  final HealthDay tag;
  final bool kompakt;
  final bool mitNachtwerten;

  const SchlafUebersicht({
    super.key,
    required this.tag,
    this.kompakt = false,
    this.mitNachtwerten = false,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final farben = Theme.of(context).extension<VrtxSchlafFarben>()!;
    final daten = SchlafTagDaten(
      dauerS: tag.schlafDauerS,
      score: tag.schlafScore,
      qualitaet: tag.schlafQualitaet,
      phasen: [
        SchlafPhaseWert(SchlafPhase.tief, tag.tiefS),
        SchlafPhaseWert(SchlafPhase.leicht, tag.leichtS),
        SchlafPhaseWert(SchlafPhase.rem, tag.remS),
        SchlafPhaseWert(SchlafPhase.wach, tag.wachS),
      ],
    );
    final phasenSumme = daten.phasenSumme;
    final nachtwerte = [
      if (tag.schlafHf != null)
        'Herzfrequenz: ${dezimalText(tag.schlafHf!, 1)} bpm',
      if (tag.spo2Nacht != null) 'SpO₂: ${dezimalText(tag.spo2Nacht!, 1)} %',
      if (tag.atemNacht != null)
        'Atemfrequenz: ${dezimalText(tag.atemNacht!, 1)} /min',
      if (tag.schlafStress != null)
        'Stress: ${dezimalText(tag.schlafStress!, 1)}',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Kennzahl(
                label: 'Schlafdauer',
                wert: schlafDauerText(daten.dauerS),
                key: const Key('schlaf_dauer_hauptwert'),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: _Kennzahl(
                label: 'Schlafscore',
                wert: daten.score == null
                    ? 'Nicht gespeichert'
                    : '${daten.score} / 100',
                key: const Key('schlaf_score_hauptwert'),
              ),
            ),
          ],
        ),
        if (daten.qualitaet != null && daten.qualitaet!.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Qualität: ${daten.qualitaet}', style: textTheme.titleMedium),
        ],
        const SizedBox(height: 20),
        Text('Schlafphasen', style: textTheme.titleMedium),
        const SizedBox(height: 10),
        if (daten.hatPhasen && phasenSumme != null && phasenSumme > 0)
          Semantics(
            label: 'Proportionaler Balken der gespeicherten Schlafphasen',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: kompakt ? 12 : 18,
                child: Row(
                  children: [
                    for (final phase in daten.gemeldetePhasen)
                      if (phase.sekundenOderNull > 0)
                        Expanded(
                          flex: phase.sekundenOderNull,
                          child: Container(
                            color: _phasenFarbe(phase.phase, farben),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          )
        else
          Text(
            'Keine Schlafphasen gespeichert.',
            style: textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final zweispaltig = constraints.maxWidth >= 600;
            final breite = zweispaltig
                ? (constraints.maxWidth - 16) / 2
                : constraints.maxWidth;
            return Wrap(
              spacing: 16,
              runSpacing: 10,
              children: [
                for (final phase in daten.phasen)
                  SizedBox(
                    width: breite,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: phase.vorhanden
                                  ? _phasenFarbe(phase.phase, farben)
                                  : Colors.transparent,
                              border: Border.all(
                                color: phase.vorhanden
                                    ? _phasenFarbe(phase.phase, farben)
                                    : scheme.outline,
                              ),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${phase.phase.bezeichnung}: ${schlafMinutenText(phase.sekunden)}',
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        if (phasenSumme != null && daten.gemeldetePhasen.length < 4) ...[
          const SizedBox(height: 8),
          Text(
            'Der Balken zeigt nur die tatsächlich gemeldeten Phasen. Fehlende Werte werden nicht geschätzt.',
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
        if (mitNachtwerten && nachtwerte.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Weitere Nachtwerte', style: textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final wert in nachtwerte)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(wert),
            ),
        ],
      ],
    );
  }

  Color _phasenFarbe(SchlafPhase phase, VrtxSchlafFarben farben) =>
      switch (phase) {
        SchlafPhase.tief => farben.tief,
        SchlafPhase.leicht => farben.leicht,
        SchlafPhase.rem => farben.rem,
        SchlafPhase.wach => farben.wach,
      };
}

class _Kennzahl extends StatelessWidget {
  final String label;
  final String wert;

  const _Kennzahl({required this.label, required this.wert, super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            wert,
            maxLines: 1,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ),
      ],
    );
  }
}
