import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/api.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';
import '../common.dart';

/// Status der Garmin-Rückschreibewarteschlange mit Detailübersicht und
/// separater manueller Übertragung.
class WritebackPanel extends ConsumerStatefulWidget {
  const WritebackPanel({super.key});

  @override
  ConsumerState<WritebackPanel> createState() => _WritebackPanelState();
}

class _WritebackPanelState extends ConsumerState<WritebackPanel> {
  bool _laeuft = false;
  String? _meldung;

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
    if (_laeuft) return;
    setState(() {
      _laeuft = true;
      _meldung = null;
    });
    final api = ref.read(apiClientProvider);
    try {
      await api.writebackJetzt();
      ref.invalidate(writebackStatusProvider);
      if (mounted) setState(() => _meldung = 'Übertragung wurde angestoßen.');
    } on ApiException catch (fehler) {
      if (mounted) setState(() => _meldung = fehler.meldung);
    } catch (_) {
      if (mounted) {
        setState(() => _meldung = 'Die Übertragung ist derzeit nicht möglich.');
      }
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(writebackStatusProvider).valueOrNull ?? {};
    final jobs = (status['jobs'] as List?) ?? [];
    if (jobs.isEmpty) return const SizedBox.shrink();
    final eintraege = jobs.whereType<Map>().map((job) {
      final typ = job['typ']?.toString() ?? 'Unbekannt';
      final statusWert = job['status']?.toString() ?? 'unbekannt';
      final anzahl = job['anzahl']?.toString() ?? '0';
      return VrtxDetailEintrag(
        _typNamen[typ] ?? typ,
        '${_statusNamen[statusWert] ?? statusWert} ($anzahl)',
      );
    }).toList();
    final hatFehler = jobs.whereType<Map>().any(
      (job) => job['status'] == 'fehlgeschlagen',
    );
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            key: const Key('writeback_details'),
            leading: Icon(
              Icons.cloud_upload_outlined,
              color: hatFehler ? scheme.error : scheme.primary,
            ),
            title: const Text('Übertragung an Garmin'),
            subtitle: Text(
              hatFehler
                  ? 'Mindestens eine Übertragung ist fehlgeschlagen. Details antippen.'
                  : '${eintraege.length} Statusgruppen, Details antippen.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => vrtxDetailsAnzeigen(
              context,
              titel: 'Übertragung an Garmin',
              untertitel: 'Offene, übertragene und nicht verfügbare Rückschreibungen. Manche Datentypen benötigen Garmin Connect+.',
              eintraege: eintraege,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _meldung ??
                        'Die Warteschlange kann manuell gesendet werden.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
                const SizedBox(width: 12),
                TextButton.icon(
                  onPressed: _laeuft ? null : _jetzt,
                  icon: _laeuft
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_outlined),
                  label: const Text('Jetzt senden'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
