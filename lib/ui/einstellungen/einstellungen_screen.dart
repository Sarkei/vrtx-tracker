import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../main.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';

/// Einstellungen: Server-Adresse, Account, Garmin-Login mit 2FA-Schritt,
/// Erinnerungen, Hell-Standard mit Dunkel-Schalter und Profildaten.
class EinstellungenScreen extends ConsumerStatefulWidget {
  const EinstellungenScreen({super.key});

  @override
  ConsumerState<EinstellungenScreen> createState() =>
      _EinstellungenScreenState();
}

class _EinstellungenScreenState extends ConsumerState<EinstellungenScreen> {
  final _server = TextEditingController();
  final _email = TextEditingController();
  final _passwort = TextEditingController();
  final _garminEmail = TextEditingController();
  final _garminPasswort = TextEditingController();
  final _mfaCode = TextEditingController();
  bool _mfaAusstehend = false;
  String? _meldung;
  bool _arbeit = false;

  @override
  void initState() {
    super.initState();
    final e = ref.read(einstellungenProvider);
    _server.text = e.serverUrl;
    _email.text = e.email;
  }

  Future<void> _anmeldung(String art) async {
    setState(() => _arbeit = true);
    _meldung = null;
    final api = ref.read(apiClientProvider);
    final einst = ref.read(einstellungenProvider);
    try {
      if (art == 'register') {
        final antwort = await api.register(_email.text.trim(), _passwort.text);
        await ref.read(einstellungenProvider.notifier).speichern(
              einst.kopie(
                serverUrl: _server.text.trim(),
                token: antwort['token'] as String? ?? '',
                email: _email.text.trim(),
              ),
            );
        setState(() => _meldung = 'Konto angelegt und angemeldet.');
      } else if (art == 'login') {
        final antwort = await api.login(_email.text.trim(), _passwort.text);
        await ref.read(einstellungenProvider.notifier).speichern(
              einst.kopie(
                serverUrl: _server.text.trim(),
                token: antwort['token'] as String? ?? '',
                email: _email.text.trim(),
              ),
            );
        setState(() => _meldung = 'Angemeldet.');
      }
    } catch (e) {
      setState(() => _meldung = e.toString());
    } finally {
      if (mounted) setState(() => _arbeit = false);
    }
  }

  Future<void> _garminAnmelden() async {
    setState(() => _arbeit = true);
    _meldung = null;
    final api = ref.read(apiClientProvider);
    final einst = ref.read(einstellungenProvider);
    try {
      var antwort = await api.garminLogin(
          _garminEmail.text.trim(), _garminPasswort.text);
      var status = antwort['status'] as String?;
      if (status == 'mfa') {
        setState(() {
          _mfaAusstehend = true;
          _meldung = antwort['hinweis'] as String?;
        });
        return;
      }
      if (status != 'ok') {
        setState(() => _meldung = antwort['meldung'] as String? ?? 'Login fehlgeschlagen.');
        return;
      }
      await ref.read(einstellungenProvider.notifier).speichern(
            einst.kopie(garminVerbunden: true),
          );
      setState(() => _meldung = 'Garmin verbunden. Daten werden geladen.');
      await api.garminSync(tage: 14);
      ref.invalidate(gesundheitHeuteProvider);
      await ref.read(gesundheitHeuteProvider.future);
    } catch (e) {
      setState(() => _meldung = e.toString());
    } finally {
      if (mounted) setState(() => _arbeit = false);
    }
  }

  Future<void> _mfaBestaetigen() async {
    setState(() => _arbeit = true);
    final api = ref.read(apiClientProvider);
    final einst = ref.read(einstellungenProvider);
    try {
      final antwort = await api.garminMfa(_mfaCode.text.trim());
      if (antwort['status'] == 'ok') {
        await ref.read(einstellungenProvider.notifier).speichern(
              einst.kopie(garminVerbunden: true),
            );
        setState(() {
          _mfaAusstehend = false;
          _meldung = 'Garmin verbunden. Daten werden geladen.';
        });
        await api.garminSync(tage: 14);
        ref.invalidate(gesundheitHeuteProvider);
        await ref.read(gesundheitHeuteProvider.future);
      } else {
        setState(() => _meldung = antwort['meldung'] as String? ?? 'Code abgelehnt.');
      }
    } catch (e) {
      setState(() => _meldung = e.toString());
    } finally {
      if (mounted) setState(() => _arbeit = false);
    }
  }

  Future<void> _garminAbmelden() async {
    final api = ref.read(apiClientProvider);
    final einst = ref.read(einstellungenProvider);
    try {
      await api.garminAbmelden();
      await ref.read(einstellungenProvider.notifier).speichern(
            einst.kopie(garminVerbunden: false),
          );
      setState(() => _meldung = 'Garmin getrennt.');
    } catch (e) {
      setState(() => _meldung = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(einstellungenProvider);
    final ben = ref.watch(benachrichtigungsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _Abschnitt('Server und Konto'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _server,
                    decoration: const InputDecoration(
                      labelText: 'Server-Adresse',
                      hintText: 'https://vrtx.nas-timgreen.com',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _email,
                    decoration: const InputDecoration(labelText: 'E-Mail'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _passwort,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Passwort'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonal(
                          onPressed: _arbeit ? null : () => _anmeldung('login'),
                          child: const Text('Anmelden'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: VrtxFarben.akzent,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _arbeit ? null : () => _anmeldung('register'),
                          child: const Text('Konto anlegen'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const _Abschnitt('Garmin'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: e.garminVerbunden
                  ? Column(
                      children: [
                        const ListTile(
                          leading: Icon(Icons.watch, color: VrtxFarben.akzent),
                          title: Text('Garmin verbunden'),
                          subtitle: Text('Tagesdaten werden automatisch alle 15 Minuten geholt.'),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: _garminAbmelden,
                            icon: const Icon(Icons.link_off),
                            label: const Text('Trennen'),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        const Text('Mit Garmin-Zugangsdaten verbinden (inoffizieller Login, '
                            'mit Bestätigungscode falls Zwei-Faktor aktiv ist).'),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _garminEmail,
                          decoration: const InputDecoration(labelText: 'Garmin-E-Mail'),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _garminPasswort,
                          obscureText: true,
                          decoration: const InputDecoration(labelText: 'Garmin-Passwort'),
                        ),
                        if (_mfaAusstehend) ...[
                          const SizedBox(height: 8),
                          TextField(
                            controller: _mfaCode,
                            autofocus: true,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                                labelText: 'Bestätigungscode'),
                          ),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: _arbeit ? null : _mfaBestaetigen,
                            child: const Text('Code bestätigen'),
                          ),
                        ] else
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: VrtxFarben.akzent,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _arbeit ? null : _garminAnmelden,
                              icon: _arbeit
                                  ? const SizedBox(
                                      height: 16,
                                      width: 16,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.link),
                              label: const Text('Verbinden'),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),
          const _Abschnitt('Erinnerungen'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.fitness_center_outlined),
                  title: const Text('Trainingserinnerung'),
                  value: e.erinnereTraining,
                  onChanged: (an) async {
                    final notifier = ref.read(einstellungenProvider.notifier);
                    await notifier.speichern(e.kopie(erinnereTraining: an));
                    ben.konfiguriere(
                      trainingsErinnerung: an,
                      trainingsZeit: e.trainingsZeit,
                      wasserErinnerung: e.erinnereWasser,
                    );
                  },
                ),
                if (e.erinnereTraining)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Row(
                      children: [
                        const Text('Uhrzeit:'),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            initialValue: e.trainingsZeit,
                            decoration: const InputDecoration(hintText: '18:00'),
                            onChanged: (wert) async {
                              final notifier = ref.read(einstellungenProvider.notifier);
                              await notifier.speichern(
                                  e.kopie(trainingsZeit: wert.trim()));
                              ben.konfiguriere(
                                trainingsErinnerung: e.erinnereTraining,
                                trainingsZeit: wert.trim(),
                                wasserErinnerung: e.erinnereWasser,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                SwitchListTile(
                  secondary: const Icon(Icons.water_drop_outlined),
                  title: const Text('Wassererinnerung'),
                  value: e.erinnereWasser,
                  onChanged: (an) async {
                    final notifier = ref.read(einstellungenProvider.notifier);
                    await notifier.speichern(e.kopie(erinnereWasser: an));
                    ben.konfiguriere(
                      trainingsErinnerung: e.erinnereTraining,
                      trainingsZeit: e.trainingsZeit,
                      wasserErinnerung: an,
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const _Abschnitt('Darstellung'),
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.dark_mode_outlined),
              title: const Text('Dunkles Design'),
              subtitle: const Text('Standard ist hell.'),
              value: e.dunkel,
              onChanged: (an) async {
                await ref
                    .read(einstellungenProvider.notifier)
                    .speichern(e.kopie(dunkel: an));
              },
            ),
          ),
          const SizedBox(height: 12),
          const _Abschnitt('Profil'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _profilFeld(
                    label: 'Kalorienziel pro Tag',
                    wert: '${e.kalorienZiel}',
                    onSave: (t) => ref
                        .read(einstellungenProvider.notifier)
                        .speichern(e.kopie(kalorienZiel: int.tryParse(t) ?? e.kalorienZiel)),
                  ),
                  _profilFeld(
                    label: 'Gewicht (kg, für Kalorienverbrauch)',
                    wert: e.gewichtKg.toStringAsFixed(1),
                    onSave: (t) => ref
                        .read(einstellungenProvider.notifier)
                        .speichern(e.kopie(gewichtKg: double.tryParse(t) ?? e.gewichtKg)),
                  ),
                  _profilFeld(
                    label: 'Größe (cm)',
                    wert: e.groesseCm.toStringAsFixed(0),
                    onSave: (t) => ref
                        .read(einstellungenProvider.notifier)
                        .speichern(e.kopie(groesseCm: double.tryParse(t) ?? e.groesseCm)),
                  ),
                  _profilFeld(
                    label: 'Alter',
                    wert: '${e.alter}',
                    onSave: (t) => ref
                        .read(einstellungenProvider.notifier)
                        .speichern(e.kopie(alter: int.tryParse(t) ?? e.alter)),
                  ),
                ],
              ),
            ),
          ),
          if (_meldung != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(_meldung!),
                ),
              ),
            ),
          const SizedBox(height: 24),
          Text('VRTX Tracker · Version 1.0.0',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _profilFeld({
    required String label,
    required String wert,
    required ValueChanged<String> onSave,
  }) {
    final c = TextEditingController(text: wert);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(child: TextFormField(controller: c, decoration: InputDecoration(labelText: label))),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: () {
              onSave(c.text.trim());
              FocusManager.instance.primaryFocus?.unfocus();
            },
            icon: const Icon(Icons.check),
          ),
        ],
      ),
    );
  }
}

class _Abschnitt extends StatelessWidget {
  final String titel;
  const _Abschnitt(this.titel);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(titel, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}
