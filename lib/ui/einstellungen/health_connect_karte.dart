import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../../state/health_connect.dart';
import '../../state/settings.dart';

/// Einstellungen-Eintrag für Health Connect (Paket 2.2, C9): Status,
/// Berechtigungs-Anfrage und manueller Sync. Health Connect liefert die
/// Basisdaten, Garmin seine Exklusivwerte. Nicht gerätegetestet — ohne
/// Health Connect auf dem Gerät zeigt die Karte nur den
/// Nicht-verfügbar-Status und der Sync ist ein stiller No-op.
class HealthConnectKarte extends ConsumerStatefulWidget {
  const HealthConnectKarte({super.key});

  @override
  ConsumerState<HealthConnectKarte> createState() => _HealthConnectKarteState();
}

class _HealthConnectKarteState extends ConsumerState<HealthConnectKarte> {
  bool _laeuft = false;
  String? _ergebnis;

  Future<void> _berechtigungAnfragen() async {
    setState(() => _laeuft = true);
    try {
      await ref.read(healthConnectQuelleProvider).berechtigungAnfragen();
      ref.invalidate(healthConnectStatusProvider);
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  Future<void> _jetztSynchronisieren() async {
    setState(() {
      _laeuft = true;
      _ergebnis = null;
    });
    try {
      final ergebnis = await healthConnectSynchronisierenMitBackfill(ref);
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      final ergebnisText = !ergebnis.aktiv
          ? l10n.healthConnectSyncKeine
          : ergebnis.tageAktualisiert > 0
          ? l10n.healthConnectSyncFertig(ergebnis.tageAktualisiert)
          : l10n.healthConnectSyncKeine;
      setState(() {
        _ergebnis = [
          ergebnisText,
          if (ergebnis.aktivitaetenImportiert > 0)
            l10n.healthConnectAktivitaeten(ergebnis.aktivitaetenImportiert),
        ].join('\n');
      });
      ref.invalidate(healthConnectStatusProvider);
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final e = ref.watch(einstellungenProvider);
    final status = ref.watch(healthConnectStatusProvider);
    final statusText = status.when(
      data: (wert) => switch (wert) {
        HealthConnectStatus.nichtVerfuegbar =>
          l10n.healthConnectNichtVerfuegbar,
        HealthConnectStatus.updateNoetig => l10n.healthConnectUpdateNoetig,
        HealthConnectStatus.berechtigungFehlt =>
          l10n.healthConnectBerechtigungFehlt,
        HealthConnectStatus.aktiv => l10n.healthConnectAktiv,
      },
      loading: () => '…',
      error: (_, _) => l10n.healthConnectNichtVerfuegbar,
    );
    final wert = status.valueOrNull;
    return Card(
      key: const Key('settings_health_connect_karte'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.health_and_safety_outlined),
              title: Text(l10n.healthConnectTitel),
              subtitle: Text(statusText),
            ),
            Text(l10n.healthConnectBeschreibung),
            if (e.hcLetzterSync != null)
              Text(
                l10n.healthConnectLetzterSync(
                  DateFormat('dd.MM.yyyy HH:mm').format(e.hcLetzterSync!),
                  e.hcLetzteDatensaetze,
                ),
                key: const Key('settings_health_connect_letzter_sync'),
              ),
            if (e.hcLetzterFehler.isNotEmpty)
              Text(
                l10n.healthConnectFehler(e.hcLetzterFehler),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (wert == HealthConnectStatus.berechtigungFehlt)
                  FilledButton.tonalIcon(
                    key: const Key('settings_health_connect_berechtigung'),
                    onPressed: _laeuft ? null : _berechtigungAnfragen,
                    icon: const Icon(Icons.lock_open_outlined),
                    label: Text(l10n.healthConnectBerechtigungAnfragen),
                  ),
                if (wert == HealthConnectStatus.aktiv)
                  FilledButton.tonalIcon(
                    key: const Key('settings_health_connect_sync'),
                    onPressed: _laeuft ? null : _jetztSynchronisieren,
                    icon: const Icon(Icons.sync),
                    label: Text(l10n.healthConnectJetztSync),
                  ),
              ],
            ),
            if (_ergebnis != null) ...[
              const SizedBox(height: 8),
              Text(
                _ergebnis!,
                key: const Key('settings_health_connect_ergebnis'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
