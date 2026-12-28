import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/api.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';

/// Status der Garmin-Rückschreibewarteschlange: was wurde an Garmin Connect
/// übertragen, was ist offen, was braucht Connect+.
class WritebackPanel extends ConsumerStatefulWidget {
  const WritebackPanel({super.key});

  @override
  ConsumerState<WritebackPanel> createState() => _WritebackPanelState();
}

class _WritebackPanelState extends ConsumerState<WritebackPanel> {
  bool _laeuft = false;

  static const _typNamen = {
    'weigh_in': 'Gewicht',
    'body_composition': 'Körperfett',
    'hydration': 'Wasser',
    'strength_activity': 'Krafttraining',
    'cardio_activity': 'Cardio',
    'nutrition': 'Ernährung',
  };

  static const _statusNamen = {
    'offen': 'offen',
    'erledigt': 'übertragen',
    'fehlgeschlagen': 'fehlgeschlagen',
    'nicht_verfuegbar': 'braucht Garmin Connect+',
  };

  Future<void> _jetzt() async {
    setState(() => _laeuft = true);
    final api = ref.read(apiClientProvider);
    try {
      await api.writebackJetzt();
      ref.invalidate(writebackStatusProvider);
    } on ApiException catch (_) {
      // Der Status-Provider zeigt den Zustand nach dem Invalidate ohnehin.
    }
    if (mounted) setState(() => _laeuft = false);
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(writebackStatusProvider).value ?? {};
    final jobs = (status['jobs'] as List?) ?? [];
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (jobs.isEmpty) {
      return const SizedBox.shrink();
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.cloud_upload_outlined, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('An Garmin übertragen',
                      style: textTheme.titleMedium),
                ),
                TextButton.icon(
                  onPressed: _laeuft ? null : _jetzt,
                  icon: _laeuft
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child:
                              CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_outlined),
                  label: const Text('Jetzt senden'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final job in jobs.cast<Map<String, dynamic>>())
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${_typNamen[job['typ']] ?? job['typ']}: ${_statusNamen[job['status']] ?? job['status']} (${job['anzahl']})',
                  style: textTheme.bodySmall?.copyWith(
                    color: job['status'] == 'fehlgeschlagen'
                        ? scheme.error
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
