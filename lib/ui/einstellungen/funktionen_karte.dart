import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/api.dart';
import '../../services/routing_dienst.dart';
import '../../state/schema21_providers.dart';
import '../../state/sprachausgabe_provider.dart';
import '../common.dart';
import '../common/daten_frische.dart';
import '../common/produkt_grenzen.dart';

/// Routing- und TTS-Diagnose mit ausdrücklicher Nutzeraktion. Lokalmodus und
/// Offline-Nutzung lösen dadurch keinen versteckten Netzwerk- oder Audioaufruf aus.
class FunktionenKarte extends ConsumerStatefulWidget {
  const FunktionenKarte({super.key});

  @override
  ConsumerState<FunktionenKarte> createState() => _FunktionenKarteState();
}

class _FunktionenKarteState extends ConsumerState<FunktionenKarte> {
  RoutingStatus? _routing;
  String? _routingFehler;
  String? _ttsMeldung;
  bool _routingLaedt = false;
  bool _ttsLaedt = false;
  bool _ttsErfolg = false;

  bool get _arbeitet => _routingLaedt || _ttsLaedt;

  Future<void> _routingPruefen() async {
    if (_arbeitet) return;
    setState(() {
      _routingLaedt = true;
      _routingFehler = null;
    });
    try {
      final status = await ref.read(routingDienstProvider).status();
      if (!mounted) return;
      setState(() => _routing = status);
    } catch (fehler) {
      if (!mounted) return;
      setState(() {
        _routing = null;
        _routingFehler = fehler is ApiException ? fehler.meldung : 'Der Routing-Status konnte nicht geladen werden. Prüfe Server und internes Routing.';
      });
    } finally {
      if (mounted) setState(() => _routingLaedt = false);
    }
  }

  Future<void> _ttsTesten() async {
    if (_arbeitet) return;
    setState(() {
      _ttsLaedt = true;
      _ttsMeldung = null;
    });
    final sprache = ref.read(sprachausgabeProvider);
    final angenommen = await sprache.ansagen('VRTX Sprachausgabe ist bereit.');
    if (!mounted) return;
    setState(() {
      _ttsLaedt = false;
      _ttsErfolg = angenommen;
      _ttsMeldung = angenommen
          ? 'Das System hat die Testansage angenommen. Hörbarkeit, deutsche Stimme, Lautstärke und Audiofokus musst du auf diesem Gerät prüfen.'
          : sprache.letzterFehler ?? 'Die Testansage wurde nicht angenommen. Prüfe die deutsche Systemstimme und die Audioeinstellungen.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final routing = _routing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Routing und Karten', style: textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(
                  'Die Prüfung fragt ausschließlich deinen konfigurierten VRTX-Server nach dem internen Valhalla-Dienst. Sie verändert keine Routendaten.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  key: const Key('routing_status_pruefen'),
                  onPressed: _arbeitet ? null : _routingPruefen,
                  icon: _routingLaedt
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.network_check_outlined),
                  label: Text(
                    _routingLaedt
                        ? 'Routing wird geprüft'
                        : 'Routing-Status prüfen',
                  ),
                ),
                if (_routingFehler != null) ...[
                  const SizedBox(height: 16),
                  VrtxStatusBand(
                    art: VrtxStatusArt.fehler,
                    text: _routingFehler!,
                  ),
                ],
                if (routing != null) ...[
                  const SizedBox(height: 16),
                  if (!routing.verfuegbar)
                    const VrtxStatusBand(
                      art: VrtxStatusArt.info,
                      text: 'Der Routing-Dienst antwortet, meldet aber keine verfügbaren Karten. Routing ist erst nach dem Einspielen passender Kartendaten nutzbar.',
                    ),
                  if (!routing.verfuegbar) const SizedBox(height: 12),
                  _StatusZeile(
                    'Dienst',
                    routing.verfuegbar ? 'verfügbar' : 'nicht verfügbar',
                  ),
                  _StatusZeile('Version', routing.version ?? 'nicht gemeldet'),
                  _StatusZeile(
                    'Kartenmaterial',
                    routing.hasTiles == true
                        ? 'vorhanden'
                        : routing.hasTiles == false
                        ? 'fehlt'
                        : 'nicht gemeldet',
                  ),
                  _StatusZeile(
                    'Datenstand',
                    routing.datenStand == null
                        ? 'nicht gemeldet'
                        : DatenFrische.format(routing.datenStand!),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Quelle: Valhalla und OpenStreetMap-Mitwirkende, ODbL.',
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Deutsche Sprachausgabe', style: textTheme.titleLarge),
                const SizedBox(height: 8),
                const Text(
                  'Der geführte Player kann Schritte und Pausen ansagen. Bei einem Fehler läuft das Training ohne Ton weiter. Der Test ersetzt keine Prüfung mit den Systemlautsprechern oder einem Headset.',
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  key: const Key('tts_test_starten'),
                  onPressed: _arbeitet ? null : _ttsTesten,
                  icon: _ttsLaedt
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.record_voice_over_outlined),
                  label: Text(
                    _ttsLaedt
                        ? 'Testansage wird gestartet'
                        : 'Testansage abspielen',
                  ),
                ),
                if (_ttsMeldung != null) ...[
                  const SizedBox(height: 16),
                  VrtxStatusBand(
                    art: _ttsErfolg ? VrtxStatusArt.info : VrtxStatusArt.fehler,
                    text: _ttsMeldung!,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const ProduktGrenzenCard(),
      ],
    );
  }
}

class _StatusZeile extends StatelessWidget {
  final String label;
  final String wert;

  const _StatusZeile(this.label, this.wert);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(wert)),
        ],
      ),
    );
  }
}
