import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/api.dart';
import '../../l10n/app_localizations.dart';
import '../../state/settings.dart';
import '../common.dart';

enum _AuthSeite { garmin, ohneGarmin, vrtxKonto }

/// Erster App-Einstieg. Garmin ist der primäre Weg, aber niemals eine
/// Voraussetzung für Onboarding oder lokale Funktionen.
class AnmeldungScreen extends ConsumerStatefulWidget {
  const AnmeldungScreen({super.key});

  @override
  ConsumerState<AnmeldungScreen> createState() => _AnmeldungScreenState();
}

class _AnmeldungScreenState extends ConsumerState<AnmeldungScreen> {
  AppLocalizations get _l10n => AppLocalizations.of(context);

  _AuthSeite _seite = _AuthSeite.garmin;
  bool _registrieren = false;

  final _garminEmail = TextEditingController();
  final _garminPasswort = TextEditingController();
  final _mfaCode = TextEditingController();
  final _email = TextEditingController();
  final _passwort = TextEditingController();
  final _server = TextEditingController();

  String? _flowId;
  String _mfaHinweis = garminMfaStandardHinweis;
  String? _fehler;
  bool _arbeit = false;
  bool _passwortSichtbar = false;

  @override
  void initState() {
    super.initState();
    _server.text = ref.read(einstellungenProvider).serverUrl;
  }

  @override
  void dispose() {
    for (final controller in [
      _garminEmail,
      _garminPasswort,
      _mfaCode,
      _email,
      _passwort,
      _server,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _wechseln(_AuthSeite seite) {
    setState(() {
      _seite = seite;
      _fehler = null;
      _flowId = null;
      _mfaHinweis = garminMfaStandardHinweis;
      _mfaCode.clear();
      _garminPasswort.clear();
      _passwort.clear();
    });
  }

  Future<void> _garminAnmelden() async {
    final email = _garminEmail.text.trim();
    final passwort = _garminPasswort.text;
    if (!email.contains('@') || passwort.isEmpty) {
      setState(
        () => _fehler = _l10n.anmeldungFehlerGarminDaten,
      );
      return;
    }
    await _ausfuehren(() async {
      final api = ref.read(apiClientProvider);
      final e = ref.read(einstellungenProvider);
      api.konfiguriere(url: e.serverUrl, token: '');
      final antwort = await api.garminAppLogin(email, passwort);
      if (antwort['status'] == 'mfa') {
        _flowId = antwort['flowId'] as String?;
        if (_flowId == null) {
          throw ApiException(_l10n.anmeldungMfaStartFehler, 0);
        }
        _mfaHinweis = garminMfaHinweis(antwort);
        _garminPasswort.clear();
        setState(() => _fehler = null);
        return;
      }
      if (antwort['status'] != 'ok') {
        throw ApiException(
          antwort['meldung'] as String? ?? _l10n.anmeldungGarminAbgelehnt,
          0,
        );
      }
      _garminPasswort.clear();
      await ref
          .read(einstellungenProvider.notifier)
          .authAntwortUebernehmen(antwort, AuthModus.garmin);
    });
  }

  Future<void> _mfaBestaetigen() async {
    final flowId = _flowId;
    final code = _mfaCode.text.trim();
    if (flowId == null || code.isEmpty) {
      setState(
        () => _fehler = _l10n.anmeldungFehlerMfaCode,
      );
      return;
    }
    await _ausfuehren(() async {
      final antwort = await ref
          .read(apiClientProvider)
          .garminAppMfa(flowId, code);
      if (antwort['status'] != 'ok') {
        throw ApiException(
          antwort['meldung'] as String? ?? _l10n.anmeldungMfaAbgelehnt,
          0,
        );
      }
      _mfaCode.clear();
      await ref
          .read(einstellungenProvider.notifier)
          .authAntwortUebernehmen(antwort, AuthModus.garmin);
    });
  }

  Future<void> _vrtxAnmelden() async {
    final email = _email.text.trim();
    final passwort = _passwort.text;
    final server = _server.text.trim();
    final serverFehler = serverUrlFehler(server);
    if (serverFehler != null) {
      setState(() => _fehler = serverFehler);
      return;
    }
    if (!email.contains('@')) {
      setState(() => _fehler = _l10n.anmeldungFehlerEmail);
      return;
    }
    if (passwort.length < 8) {
      setState(
        () => _fehler = _l10n.anmeldungFehlerPasswortLaenge,
      );
      return;
    }
    await _ausfuehren(() async {
      final notifier = ref.read(einstellungenProvider.notifier);
      await notifier.speichern(
        ref.read(einstellungenProvider).kopie(serverUrl: server, token: ''),
      );
      final api = ref.read(apiClientProvider);
      api.konfiguriere(url: server, token: '');
      final antwort = _registrieren
          ? await api.register(email, passwort)
          : await api.login(email, passwort);
      _passwort.clear();
      await notifier.authAntwortUebernehmen(antwort, AuthModus.passwort);
    });
  }

  Future<void> _lokalStarten() async {
    await _ausfuehren(
      () => ref.read(einstellungenProvider.notifier).lokalStarten(),
    );
  }

  Future<void> _ausfuehren(Future<void> Function() aktion) async {
    if (_arbeit) return;
    setState(() {
      _arbeit = true;
      _fehler = null;
    });
    try {
      await aktion();
    } catch (fehler) {
      if (!mounted) return;
      setState(() {
        _fehler = fehler is ApiException
            ? fehler.meldung
            : _l10n.anmeldungFehlerAllgemein;
      });
    } finally {
      if (mounted) setState(() => _arbeit = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: VrtxPage(
          key: ValueKey(_seite),
          maxBreite: 520,
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: VrtxWortmarke(),
            ),
            const SizedBox(height: 24),
            if (_seite == _AuthSeite.garmin) _garminSeite(),
            if (_seite == _AuthSeite.ohneGarmin) _ohneGarminSeite(),
            if (_seite == _AuthSeite.vrtxKonto) _vrtxSeite(),
          ],
        ),
      ),
    );
  }

  Widget _garminSeite() {
    final mfa = _flowId != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          mfa ? _l10n.anmeldungBestaetigenTitel : _l10n.anmeldungSlogan,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        Text(
          mfa
              ? _l10n.anmeldungMfaBeschreibung
              : _l10n.anmeldungGarminBeschreibung,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        if (!mfa) ...[
          TextField(
            controller: _garminEmail,
            enabled: !_arbeit,
            autofillHints: const [AutofillHints.username],
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: _l10n.anmeldungGarminEmail,
              prefixIcon: const Icon(Icons.alternate_email),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _garminPasswort,
            enabled: !_arbeit,
            obscureText: !_passwortSichtbar,
            autofillHints: const [AutofillHints.password],
            onSubmitted: (_) => _garminAnmelden(),
            decoration: InputDecoration(
              labelText: _l10n.anmeldungGarminPasswort,
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _passwortSichtbar
                    ? _l10n.anmeldungPasswortVerbergen
                    : _l10n.anmeldungPasswortAnzeigen,
                onPressed: () =>
                    setState(() => _passwortSichtbar = !_passwortSichtbar),
                icon: Icon(
                  _passwortSichtbar ? Icons.visibility_off : Icons.visibility,
                ),
              ),
            ),
          ),
        ] else ...[
          TextField(
            controller: _mfaCode,
            enabled: !_arbeit,
            autofocus: true,
            keyboardType: TextInputType.number,
            onSubmitted: (_) => _mfaBestaetigen(),
            decoration: InputDecoration(
              labelText: _l10n.anmeldungBestaetigungscode,
              prefixIcon: const Icon(Icons.verified_user_outlined),
              helperText: _mfaHinweis,
              helperMaxLines: 4,
            ),
          ),
        ],
        if (_fehler != null) ...[
          const SizedBox(height: 16),
          VrtxStatusBand(art: VrtxStatusArt.fehler, text: _fehler!),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _arbeit ? null : (mfa ? _mfaBestaetigen : _garminAnmelden),
          icon: _arbeit
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(mfa ? Icons.verified_user_outlined : Icons.watch_outlined),
          label: Text(
            mfa
                ? _l10n.einstellungenCodeBestaetigen
                : _l10n.anmeldungMitGarmin,
          ),
        ),
        if (mfa)
          TextButton(
            onPressed: _arbeit ? null : () => _wechseln(_AuthSeite.garmin),
            child: Text(_l10n.anmeldungNeuStarten),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(_l10n.anmeldungOder),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _arbeit ? null : () => _wechseln(_AuthSeite.ohneGarmin),
          icon: const Icon(Icons.person_outline),
          label: Text(_l10n.anmeldungOhneGarmin),
        ),
        const SizedBox(height: 12),
        Text(
          _l10n.anmeldungOhneGarminHinweis,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _ohneGarminSeite() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _l10n.anmeldungNutzungsartFrage,
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 12),
        Text(
          _l10n.anmeldungNutzungsartBeschreibung,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 32),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.cloud_outlined, size: 28),
                const SizedBox(height: 16),
                Text(
                  _l10n.anmeldungMitKonto,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(_l10n.anmeldungMitKontoBeschreibung),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _arbeit
                      ? null
                      : () => _wechseln(_AuthSeite.vrtxKonto),
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(_l10n.anmeldungKontoVerwenden),
                ),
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
                const Icon(Icons.phone_iphone, size: 28),
                const SizedBox(height: 16),
                Text(
                  _l10n.anmeldungNurGeraet,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(_l10n.anmeldungNurGeraetBeschreibung),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _arbeit ? null : _lokalStarten,
                  icon: _arbeit
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.arrow_forward),
                  label: Text(_l10n.anmeldungLokalFortfahren),
                ),
              ],
            ),
          ),
        ),
        if (_fehler != null) ...[
          const SizedBox(height: 16),
          VrtxStatusBand(art: VrtxStatusArt.fehler, text: _fehler!),
        ],
        const SizedBox(height: 16),
        TextButton.icon(
          onPressed: _arbeit ? null : () => _wechseln(_AuthSeite.garmin),
          icon: const Icon(Icons.arrow_back),
          label: Text(_l10n.anmeldungZurueckGarmin),
        ),
      ],
    );
  }

  Widget _vrtxSeite() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _registrieren
              ? _l10n.anmeldungKontoErstellenTitel
              : _l10n.anmeldungKontoAnmeldenTitel,
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 12),
        Text(
          _l10n.anmeldungKontoBeschreibung,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(
              value: false,
              label: Text(_l10n.anmeldungAnmelden),
              icon: const Icon(Icons.login),
            ),
            ButtonSegment(
              value: true,
              label: Text(_l10n.anmeldungRegistrieren),
              icon: const Icon(Icons.person_add_outlined),
            ),
          ],
          selected: {_registrieren},
          showSelectedIcon: false,
          onSelectionChanged: _arbeit
              ? null
              : (auswahl) => setState(() {
                  _registrieren = auswahl.first;
                  _fehler = null;
                }),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _server,
          enabled: !_arbeit,
          autocorrect: false,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            labelText: _l10n.anmeldungServer,
            hintText: 'https://vrtx.example.de',
            helperText: _l10n.anmeldungServerHinweis,
            helperMaxLines: 2,
            prefixIcon: const Icon(Icons.dns_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _email,
          enabled: !_arbeit,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          autofillHints: const [AutofillHints.username],
          decoration: InputDecoration(
            labelText: _l10n.einstellungenEmail,
            prefixIcon: const Icon(Icons.alternate_email),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _passwort,
          enabled: !_arbeit,
          obscureText: !_passwortSichtbar,
          autofillHints: [
            (_registrieren
                ? AutofillHints.newPassword
                : AutofillHints.password),
          ],
          onSubmitted: (_) => _vrtxAnmelden(),
          decoration: InputDecoration(
            labelText: _l10n.einstellungenPasswort,
            helperText: _registrieren
                ? _l10n.einstellungenMindestens8Zeichen
                : null,
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              tooltip: _passwortSichtbar
                  ? _l10n.anmeldungPasswortVerbergen
                  : _l10n.anmeldungPasswortAnzeigen,
              onPressed: () =>
                  setState(() => _passwortSichtbar = !_passwortSichtbar),
              icon: Icon(
                _passwortSichtbar ? Icons.visibility_off : Icons.visibility,
              ),
            ),
          ),
        ),
        if (_fehler != null) ...[
          const SizedBox(height: 16),
          VrtxStatusBand(art: VrtxStatusArt.fehler, text: _fehler!),
        ],
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _arbeit ? null : _vrtxAnmelden,
          icon: _arbeit
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(_registrieren ? Icons.person_add_outlined : Icons.login),
          label: Text(
            _registrieren
                ? _l10n.anmeldungKontoErstellen
                : _l10n.anmeldungAnmelden,
          ),
        ),
        TextButton.icon(
          onPressed: _arbeit ? null : () => _wechseln(_AuthSeite.ohneGarmin),
          icon: const Icon(Icons.arrow_back),
          label: Text(_l10n.anmeldungAndereNutzungsart),
        ),
      ],
    );
  }
}
