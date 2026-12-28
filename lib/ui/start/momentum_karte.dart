import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';

/// Wochenfortschritt und Streak: wie viele der letzten sieben Tage hatten ein
/// abgeschlossenes Training, eine Ernährungserfassung und Supplemente.
class MomentumKarte extends ConsumerWidget {
  const MomentumKarte({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final momentum = ref.watch(momentumProvider).value;
    final scheme = Theme.of(context).colorScheme;
    if (momentum == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: LinearProgressIndicator(minHeight: 6),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.local_fire_department_outlined,
                    color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Momentum',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  '${momentum.streak} Tage',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: scheme.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _Balken(
              label: 'Training',
              erfuellt: momentum.trainingsTage7,
              soll: 4,
            ),
            const SizedBox(height: 8),
            _Balken(
              label: 'Ernährung erfasst',
              erfuellt: momentum.ernaehrungsTage7,
              soll: 7,
            ),
            const SizedBox(height: 8),
            _Balken(
              label: 'Supplemente',
              erfuellt: momentum.supplementTage7,
              soll: 7,
            ),
          ],
        ),
      ),
    );
  }
}

class _Balken extends StatelessWidget {
  final String label;
  final int erfuellt;
  final int soll;

  const _Balken({required this.label, required this.erfuellt, required this.soll});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
            ),
            Text(
              '$erfuellt/$soll',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: soll == 0 ? 0 : (erfuellt / soll).clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: scheme.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }
}
