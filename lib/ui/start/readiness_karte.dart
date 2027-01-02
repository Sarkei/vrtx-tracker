import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calc.dart';
import '../../state/app_state.dart';
import '../shell.dart';

class GarminReadinessKarte extends ConsumerWidget {
  const GarminReadinessKarte({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tag = ref.watch(gesundheitHeuteProvider).valueOrNull;
    if (tag == null) return const _LeereReadinessKarte();

    final readiness = tag.readiness;
    final hatBestandswerte =
        tag.schlafScore != null ||
        tag.bbMax != null ||
        tag.stressAvg != null ||
        tag.schritte != null;
    if (readiness == null && !hatBestandswerte) {
      return const _LeereReadinessKarte();
    }

    final form = readiness == null
        ? tagesform(
            schlafScore: tag.schlafScore,
            bodyBattery: tag.bbMax,
            stressAvg: tag.stressAvg,
            schritte: tag.schritte,
          )
        : null;
    final wert = readiness != null
        ? '$readiness / 100'
        : form == null
        ? '–'
        : '${form.round()} / 100';
    final komponenten = <(String, String)>[
      if (tag.schlafScore != null)
        ('Schlafscore', '${tag.schlafScore}'),
      if (tag.schlafDauerS != null)
        ('Schlafdauer', _schlafdauer(tag.schlafDauerS!)),
      if (tag.hrv != null) ('HRV', '${tag.hrv!.toStringAsFixed(0)} ms'),
      if (tag.bbMax != null) ('Body Battery', '${tag.bbMax}'),
      if (tag.stressAvg != null) ('Stress Ø', '${tag.stressAvg}'),
    ];

    return Card(
      key: const Key('start_readiness_karte'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => ref.read(appTabProvider.notifier).state = 3,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                readiness == null ? 'Tagesform' : 'Readiness',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                wert,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              if (tag.readinessLevel != null) ...[
                const SizedBox(height: 4),
                Text(tag.readinessLevel!),
              ],
              if (komponenten.isNotEmpty) ...[
                const SizedBox(height: 16),
                for (final komponente in komponenten) ...[
                  Row(
                    children: [
                      Expanded(child: Text(komponente.$1)),
                      Text(komponente.$2),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _schlafdauer(int sekunden) {
    final stunden = sekunden ~/ 3600;
    final minuten = (sekunden % 3600) ~/ 60;
    return '$stunden Std. ${minuten.toString().padLeft(2, '0')} Min.';
  }
}

class _LeereReadinessKarte extends StatelessWidget {
  const _LeereReadinessKarte();

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('start_readiness_karte'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          'Noch keine Garmin-Werte für heute.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
