import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/backup.dart';
import '../../core/calorie_budget.dart';
import '../../core/profil.dart';
import '../../core/version.dart';
import '../../data/api.dart';
import '../../l10n/app_localizations.dart';
import '../../main.dart';
import '../../state/app_state.dart';
import '../../state/backup_sync.dart';
import '../../state/dienste.dart';
import '../../state/pull_sync.dart';
import '../../services/benachrichtigungen.dart';
import '../../services/teilen.dart';
import '../../state/settings.dart';

import 'akzent_karte.dart';
import 'funktionen_karte.dart';
import 'health_connect_karte.dart';
import '../common.dart';

/// Getrennte Bereiche für Profil, Konto, Sync, Garmin und Gerät. Kein Bereich
/// löscht lokale Daten beim Abmelden oder Trennen.
class EinstellungenScreen extends ConsumerStatefulWidget {
  const EinstellungenScreen({super.key});

  @override
  ConsumerState<EinstellungenScreen> createState() =>
      _EinstellungenScreenState();
}

class _EinstellungenScreenState extends ConsumerState<EinstellungenScreen> {
  final _garminEmail = TextEditingController();
  final _garminPasswort = TextEditingController();
  final _mfaCode = TextEditingController();
  final _neuesPasswort = TextEditingController();
  final _serverDialog = TextEditingController();

  String? _flowId;
  String _mfaHinweis = garminMfaStandardHinweis;
  bool _arbeit = false;
  VrtxStatusArt? _statusArt;
  String? _status;
  String? _bereich;

  @override
  void dispose() {
    for (final controller in [
      _garminEmail,
      _garminPasswort,
      _mfaCode,
      _neuesPasswort,
      _serverDialog,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _zeigeStatus(VrtxStatusArt art, String text) {
    if (!mounted) return;
    setState(() {
      _statusArt = art;
      _status = text;
    });
  }

  Future<void> _ausfuehren(
    Future<void> Function() aktion, {
    String? erfolg,
  }) async {
    if (_arbeit) return;
    setState(() {
      _arbeit = true;
      _status = null;
    });
    try {
      await aktion();
      if (erfolg != null) _zeigeStatus(VrtxStatusArt.erfolg, erfolg);
    } catch (fehler) {
      _zeigeStatus(
        VrtxStatusArt.fehler,
        fehler is ApiException ? fehler.meldung : 'Die Aktion konnte nicht abgeschlossen werden. Bitte versuche es erneut.',
      );
    } finally {
      if (mounted) setState(() => _arbeit = false);
    }
  }

  Future<void> _sync() => _ausfuehren(() async {
    final e = ref.read(einstellungenProvider);
    final api = ref.read(apiClientProvider);
    if (!e.authModus.istKonto || !api.bereit) {
      throw const ApiException(
        'Für die Synchronisation wird ein VRTX-Konto benötigt.',
        0,
      );
    }
    await pushUngesichert(ref);
    if (e.profilSyncAusstehend) {
      await api.profilSpeichern(e.profil.toJson());
      await ref.read(einstellungenProvider.notifier).profilSyncErledigt();
    }
    const lokalErfolg = 'Lokale Daten und Profil wurden synchronisiert.';
    if (!e.garminVerbunden) {
      _zeigeStatus(VrtxStatusArt.erfolg, lokalErfolg);
      return;
    }
    try {
      final ergebnis = await garminSynchronisieren(ref);
      _zeigeStatus(
        ergebnis?.ok == true ? VrtxStatusArt.erfolg : VrtxStatusArt.info,
        ergebnis == null ? lokalErfolg : '$lokalErfolg ${ergebnis.kurzmeldung}',
      );
    } catch (fehler) {
      _zeigeStatus(
        VrtxStatusArt.fehler,
        '$lokalErfolg Die Garmin-Synchronisation ist technisch fehlgeschlagen: '
        '${fehler is ApiException ? fehler.meldung : 'Server nicht erreichbar.'}',
      );
    }
  });

  Future<void> _datenWiederherstellen() async {
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (context) => VrtxAlertDialog(
        title: const Text('Daten wiederherstellen?'),
        content: const Text(
          'Der vollständige Stand deines Kontos wird vom Server geholt und lokal eingespielt. Lokale Einträge mit neuerem Stand bleiben erhalten: Es gewinnt immer der jeweils neueste Stand, und lokale Löschungen werden nicht durch ältere Serverdaten rückgängig gemacht.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Wiederherstellen'),
          ),
        ],
      ),
    );
    if (bestaetigt != true) return;
    await _ausfuehren(() async {
      final e = ref.read(einstellungenProvider);
      final api = ref.read(apiClientProvider);
      if (!e.authModus.istKonto || !api.bereit) {
        throw const ApiException(
          'Für die Wiederherstellung wird ein VRTX-Konto benötigt.',
          0,
        );
      }
      final ergebnis = await datenVomServerHolen(ref, voll: true);
      _zeigeStatus(
        VrtxStatusArt.erfolg,
        'Wiederherstellung abgeschlossen: ${ergebnis.zusammenfassung}',
      );
    });
  }

  Future<void> _backupErstellen() => _ausfuehren(() async {
    final json = await backupExportieren(ref);
    final anzahl = backupDatensatzAnzahl(backupParsen(json).daten);
    final groesseKb = (json.length / 1024).toStringAsFixed(1);
    // Paket 2.3: Primär über das System-Teilen-Menü als Datei teilen;
    // die Zwischenablage bleibt der Fallback (z. B. Desktop ohne
    // Teilen-Implementierung).
    final geteilt = await dateiTeilen(
      inhalt: json,
      dateiname: backupDateiname(DateTime.now()),
      mimeTyp: 'application/json',
      betreff: 'VRTX Backup',
    );
    if (geteilt) {
      _zeigeStatus(
        VrtxStatusArt.erfolg,
        'Backup erstellt ($anzahl Datensätze, $groesseKb KB) und zum Teilen geöffnet. Speichere die Datei an einem sicheren Ort.',
      );
      return;
    }
    await Clipboard.setData(ClipboardData(text: json));
    _zeigeStatus(
      VrtxStatusArt.erfolg,
      'Backup erstellt und in die Zwischenablage kopiert ($anzahl Datensätze, $groesseKb KB). Füge den Inhalt in eine Textdatei ein und bewahre sie auf, um das Backup zu sichern.',
    );
  });

  Future<void> _backupWiederherstellen() async {
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (context) => VrtxAlertDialog(
        title: const Text('Backup wiederherstellen?'),
        content: const Text(
          'Das Backup wird aus der Zwischenablage gelesen und lokal eingespielt. Kopiere vorher den vollständigen Inhalt deiner Backup-Datei in die Zwischenablage. Es gilt dieselbe Konfliktregel wie bei der Server-Wiederherstellung: Neuere lokale Einträge werden durch ein älteres Backup nicht überschrieben, und lokale Löschungen werden nicht rückgängig gemacht.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Wiederherstellen'),
          ),
        ],
      ),
    );
    if (bestaetigt != true) return;
    await _ausfuehren(() async {
      final daten = await Clipboard.getData(Clipboard.kTextPlain);
      final text = daten?.text ?? '';
      if (text.trim().isEmpty) {
        throw const ApiException(
          'Die Zwischenablage ist leer. Kopiere zuerst den vollständigen Inhalt deiner Backup-Datei.',
          0,
        );
      }
      try {
        final ergebnis = await backupImportieren(ref, text);
        _zeigeStatus(
          VrtxStatusArt.erfolg,
          'Backup wiederhergestellt: ${ergebnis.zusammenfassung}',
        );
      } on BackupFormatException catch (fehler) {
        // Klare Format-Meldung statt der allgemeinen Fehlerzeile.
        throw ApiException(fehler.meldung, 0);
      }
    });
  }

  Future<void> _serverPruefen() => _ausfuehren(() async {
    await ref.read(apiClientProvider).ping();
  }, erfolg: 'Der konfigurierte VRTX-Server ist erreichbar.');

  Future<void> _nachGarminVerbindung() async {
    const verbunden = 'Garmin wurde verbunden.';
    try {
      final ergebnis = await garminSynchronisieren(ref);
      if (ergebnis == null) {
        _zeigeStatus(
          VrtxStatusArt.info,
          '$verbunden Die Synchronisation ist derzeit nicht verfügbar.',
        );
        return;
      }
      _zeigeStatus(
        ergebnis.ok ? VrtxStatusArt.erfolg : VrtxStatusArt.info,
        ergebnis.ok
            ? '$verbunden ${ergebnis.kurzmeldung}'
            : '$verbunden Die Datenübernahme ist unvollständig. ${ergebnis.kurzmeldung}',
      );
    } catch (fehler) {
      _zeigeStatus(
        VrtxStatusArt.fehler,
        '$verbunden Die Synchronisation ist technisch fehlgeschlagen: '
        '${fehler is ApiException ? fehler.meldung : 'Server nicht erreichbar.'}',
      );
    }
  }

  Future<void> _garminVerbinden() => _ausfuehren(() async {
    final email = _garminEmail.text.trim();
    final passwort = _garminPasswort.text;
    if (!email.contains('@') || passwort.isEmpty) {
      throw const ApiException('Bitte gib Garmin-E-Mail und Passwort ein.', 0);
    }
    final api = ref.read(apiClientProvider);
    final antwort = await api.garminLogin(email, passwort);
    if (antwort['status'] == 'mfa') {
      _flowId = antwort['flowId'] as String?;
      if (_flowId == null) {
        throw const ApiException(
          'Der Bestätigungscode konnte nicht gestartet werden.',
          0,
        );
      }
      _mfaHinweis = garminMfaHinweis(antwort);
      _garminPasswort.clear();
      _zeigeStatus(
        VrtxStatusArt.info,
        'Bitte gib jetzt den Bestätigungscode ein.',
      );
      return;
    }
    if (antwort['status'] != 'ok') {
      throw ApiException(
        antwort['meldung'] as String? ?? 'Garmin-Anmeldung abgelehnt.',
        0,
      );
    }
    _garminPasswort.clear();
    await ref
        .read(einstellungenProvider.notifier)
        .garminVerknuepfungUebernehmen(antwort);
    await _nachGarminVerbindung();
  });

  Future<void> _mfaBestaetigen() => _ausfuehren(() async {
    final flowId = _flowId;
    if (flowId == null || _mfaCode.text.trim().isEmpty) {
      throw const ApiException('Bitte gib den Bestätigungscode ein.', 0);
    }
    final antwort = await ref
        .read(apiClientProvider)
        .garminMfa(flowId, _mfaCode.text.trim());
    if (antwort['status'] != 'ok') {
      throw ApiException(antwort['meldung'] as String? ?? 'Code abgelehnt.', 0);
    }
    _flowId = null;
    _mfaHinweis = garminMfaStandardHinweis;
    _mfaCode.clear();
    await ref
        .read(einstellungenProvider.notifier)
        .garminVerknuepfungUebernehmen(antwort);
    await _nachGarminVerbindung();
  });

  Future<void> _garminTrennen() async {
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (context) => VrtxAlertDialog(
        title: const Text('Garmin trennen?'),
        content: const Text(
          'Die Verbindung und serverseitigen Garmin-Zugangsdaten werden entfernt. Lokale Trainings- und Gesundheitsdaten bleiben erhalten.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Trennen'),
          ),
        ],
      ),
    );
    if (bestaetigt != true) return;
    await _ausfuehren(() async {
      await ref.read(apiClientProvider).garminAbmelden();
      final e = ref.read(einstellungenProvider);
      await ref
          .read(einstellungenProvider.notifier)
          .speichern(e.kopie(garminVerbunden: false, garminEmail: ''));
      _flowId = null;
      _mfaHinweis = garminMfaStandardHinweis;
      _garminEmail.clear();
      _garminPasswort.clear();
      _mfaCode.clear();
    }, erfolg: 'Garmin wurde getrennt. Lokale Daten bleiben erhalten.');
  }

  Future<void> _passwortSetzen() => _ausfuehren(() async {
    final passwort = _neuesPasswort.text;
    if (passwort.length < 8) {
      throw const ApiException(
        'Das VRTX-Passwort muss mindestens 8 Zeichen lang sein.',
        0,
      );
    }
    final e = ref.read(einstellungenProvider);
    // Die Antwort enthält ein frisches Token-Paar, weil der Server beim
    // Passwortwechsel alle bisherigen Sitzungen entwertet; ohne Übernahme
    // wäre die hier gespeicherte Sitzung sofort ungültig.
    final antwort = await ref.read(apiClientProvider).passwortSetzen(passwort);
    await ref
        .read(einstellungenProvider.notifier)
        .authAntwortUebernehmen(antwort, e.authModus);
    _neuesPasswort.clear();
  }, erfolg: 'Das VRTX-Passwort wurde für künftige Anmeldungen hinterlegt.');

  Future<void> _passwortAendern() async {
    final e = ref.read(einstellungenProvider);
    final aenderung = await showDialog<_PasswortAenderung>(
      context: context,
      builder: (context) =>
          _PasswortAendernDialog(aktuellesErforderlich: e.hatPasswort),
    );
    if (aenderung == null) return;
    await _ausfuehren(() async {
      final aktuell = ref.read(einstellungenProvider);
      if (!aktuell.authModus.istKonto) {
        throw const ApiException(
          'Zum Ändern des Passworts wird ein VRTX-Konto benötigt.',
          0,
        );
      }
      final Map<String, dynamic> antwort;
      try {
        antwort = await ref
            .read(apiClientProvider)
            .passwortSetzen(
              aenderung.neu,
              aktuellesPasswort: aenderung.aktuell.isEmpty
                  ? null
                  : aenderung.aktuell,
            );
      } on ApiException catch (fehler) {
        if (fehler.status == 401) {
          throw const ApiException(
            'Das aktuelle Passwort ist falsch. Das Passwort wurde nicht geändert.',
            401,
          );
        }
        rethrow;
      }
      await ref
          .read(einstellungenProvider.notifier)
          .authAntwortUebernehmen(antwort, aktuell.authModus);
    }, erfolg: 'Dein Passwort wurde geändert. Alle anderen Sitzungen wurden abgemeldet.');
  }

  Future<void> _datenExportieren() => _ausfuehren(() async {
    final e = ref.read(einstellungenProvider);
    final api = ref.read(apiClientProvider);
    if (!e.authModus.istKonto || !api.bereit) {
      throw const ApiException(
        'Für den Export wird ein VRTX-Konto benötigt.',
        0,
      );
    }
    final export = await api.kontoExport();
    // Paket 2.3: Primär als Datei über das Teilen-Menü; Zwischenablage
    // bleibt Fallback.
    final geteilt = await dateiTeilen(
      inhalt: export.inhalt,
      dateiname: export.dateiname,
      mimeTyp: 'application/json',
      betreff: 'VRTX Export',
    );
    if (geteilt) {
      _zeigeStatus(
        VrtxStatusArt.erfolg,
        'Export ${export.dateiname} wurde erstellt und zum Teilen geöffnet. Speichere die Datei, um den Export aufzubewahren.',
      );
      return;
    }
    await Clipboard.setData(ClipboardData(text: export.inhalt));
    _zeigeStatus(
      VrtxStatusArt.erfolg,
      'Export ${export.dateiname} wurde erstellt und in die Zwischenablage kopiert. Füge den Inhalt in eine Textdatei ein und speichere sie unter diesem Namen, um den Export aufzubewahren.',
    );
  });

  /// Paket 2: Strava-Verbindung starten. Der Server liefert die
  /// Autorisierungs-URL; sie geht wie die übrigen Exporte in die
  /// Zwischenablage (das Projekt nutzt kein url_launcher), der Nutzer
  /// öffnet sie im Browser und erlaubt dort die Verbindung.
  Future<void> _stravaVerbinden() => _ausfuehren(
    () async {
      final e = ref.read(einstellungenProvider);
      final api = ref.read(apiClientProvider);
      if (!e.authModus.istKonto || !api.bereit) {
        throw const ApiException(
          'Für die Strava-Verbindung wird ein VRTX-Konto benötigt.',
          0,
        );
      }
      final antwort = await api.stravaAuthUrl();
      final url = antwort['url'] as String?;
      if (url == null || url.isEmpty) {
        throw const ApiException(
          'Der Server hat keinen Strava-Link geliefert.',
          0,
        );
      }
      await Clipboard.setData(ClipboardData(text: url));
      ref.invalidate(stravaStatusProvider);
    },
    erfolg: AppLocalizations.of(context).stravaLinkKopiert,
  );

  void _stravaStatusAktualisieren() {
    ref.invalidate(stravaStatusProvider);
  }

  Future<void> _stravaTrennen() async {
    final l10n = AppLocalizations.of(context);
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (context) => VrtxAlertDialog(
        title: Text(l10n.stravaTrennen),
        content: Text(l10n.stravaTrennenFrage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.stravaTrennen),
          ),
        ],
      ),
    );
    if (bestaetigt != true) return;
    await _ausfuehren(
      () async {
        final api = ref.read(apiClientProvider);
        await api.stravaTrennen();
        ref.invalidate(stravaStatusProvider);
      },
      erfolg: AppLocalizations.of(context).stravaGetrennt,
    );
  }

  Future<void> _kontoLoeschen() async {
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (context) => VrtxAlertDialog(
        title: const Text('Konto löschen?'),
        content: const Text(
          'Alle Daten deines Kontos auf dem Server werden unwiderruflich gelöscht, einschließlich Profil, Trainings-, Ernährungs- und Gesundheitsdaten sowie der Garmin-Verknüpfung. Das lässt sich nicht rückgängig machen. Lokale Daten auf diesem Gerät bleiben erhalten. Lade vorher einen Export herunter, wenn du deine Daten aufbewahren willst.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Weiter'),
          ),
        ],
      ),
    );
    if (bestaetigt != true) return;
    if (!mounted) return;
    final passwort = await showDialog<String>(
      context: context,
      builder: (context) => const _KontoLoeschenDialog(),
    );
    if (passwort == null) return;
    await _ausfuehren(() async {
      final e = ref.read(einstellungenProvider);
      final api = ref.read(apiClientProvider);
      if (!e.authModus.istKonto || !api.bereit) {
        throw const ApiException(
          'Zum Löschen wird ein VRTX-Konto benötigt.',
          0,
        );
      }
      try {
        await api.kontoLoeschen(passwort);
      } on ApiException catch (fehler) {
        if (fehler.status == 401) {
          throw const ApiException(
            'Das Passwort ist falsch. Das Konto wurde nicht gelöscht.',
            401,
          );
        }
        rethrow;
      }
      // Erst nach serverseitigem Erfolg lokal abmelden; bei einem Fehler
      // bleibt die Anmeldung und alles Lokale unverändert.
      await ref.read(einstellungenProvider.notifier).abmelden();
    }, erfolg: 'Dein Konto wurde auf dem Server gelöscht.');
  }

  Future<void> _abmelden() async {
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (context) => VrtxAlertDialog(
        title: const Text('Anmeldung beenden?'),
        content: const Text(
          'Du gelangst zurück zum Start. Lokale Daten und Profile bleiben auf diesem Gerät erhalten und werden nicht zwischen Konten vermischt.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Abmelden'),
          ),
        ],
      ),
    );
    if (bestaetigt == true) {
      await ref.read(einstellungenProvider.notifier).abmelden();
    }
  }

  Future<void> _kontoHinzufuegen() async {
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (context) => VrtxAlertDialog(
        title: const Text('VRTX-Konto hinzufügen?'),
        content: const Text(
          'Deine lokalen Daten bleiben auf diesem Gerät erhalten. Sie werden nicht automatisch in das neue Konto übertragen. Nach der Anmeldung verwendet das Konto eine eigene Datenbank.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Zur Anmeldung'),
          ),
        ],
      ),
    );
    if (bestaetigt == true) {
      await ref.read(einstellungenProvider.notifier).abmelden();
    }
  }

  Future<void> _serverWechseln() async {
    final e = ref.read(einstellungenProvider);
    _serverDialog.text = e.serverUrl;
    final url = await showDialog<String>(
      context: context,
      builder: (dialogContext) => VrtxAlertDialog(
        title: const Text('VRTX-Server wechseln'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Nach dem Wechsel ist eine neue Anmeldung auf dem anderen Server erforderlich.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _serverDialog,
              autofocus: true,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(labelText: 'Server-Adresse'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () {
              final fehler = serverUrlFehler(_serverDialog.text);
              if (fehler != null) {
                ScaffoldMessenger.of(dialogContext)
                    .showSnackBar(SnackBar(content: Text(fehler)));
                return;
              }
              Navigator.pop(dialogContext, _serverDialog.text.trim());
            },
            child: const Text('Wechseln und neu anmelden'),
          ),
        ],
      ),
    );
    if (url == null || url == e.serverUrl) return;
    final notifier = ref.read(einstellungenProvider.notifier);
    await notifier.speichern(e.kopie(serverUrl: url));
    await notifier.abmelden();
  }

  void _zurueckZurUebersicht() {
    setState(() => _bereich = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final e = ref.watch(einstellungenProvider);
    final ben = ref.watch(benachrichtigungsProvider);
    final messung = ref.watch(umsatzMessungProvider).valueOrNull;
    final gruppen = <_EinstellungsGruppe>[
      _EinstellungsGruppe(
        id: 'profil',
        titel: l10n.einstellungenProfil,
        beschreibung: 'Ziele, Körperdaten und Onboarding',
        icon: Icons.person_outline,
        inhalt: () => _profilInhalt(context, e, messung),
      ),
      _EinstellungsGruppe(
        id: 'konto',
        titel: l10n.einstellungenKonto,
        beschreibung: 'Anmeldung, Server und Datenaustausch',
        icon: Icons.cloud_outlined,
        inhalt: () => _kontoInhalt(context, e),
      ),
      _EinstellungsGruppe(
        id: 'garmin',
        titel: l10n.einstellungenGarmin,
        beschreibung: 'Verbindung und optionale Gesundheitsdaten',
        icon: Icons.watch_outlined,
        inhalt: () => _garminInhalt(context, e),
      ),
      _EinstellungsGruppe(
        id: 'funktionen',
        titel: l10n.einstellungenFunktionen,
        beschreibung: 'Routing, Sprachausgabe und Plattformhinweise',
        icon: Icons.tune_outlined,
        inhalt: () => const [FunktionenKarte()],
      ),
      _EinstellungsGruppe(
        id: 'erinnerungen',
        titel: l10n.einstellungenErinnerungen,
        beschreibung: 'Training, Wasser und Urlaubsmodus',
        icon: Icons.notifications_outlined,
        inhalt: () => _erinnerungenInhalt(context, e, ben),
      ),
      _EinstellungsGruppe(
        id: 'darstellung',
        titel: l10n.einstellungenDarstellung,
        beschreibung: 'Hell oder dunkel und Akzentfarbe',
        icon: Icons.palette_outlined,
        inhalt: () => _darstellungInhalt(context, e),
      ),
      _EinstellungsGruppe(
        id: 'sitzung',
        titel: l10n.einstellungenSitzung,
        beschreibung: 'Abmelden und App-Information',
        icon: Icons.logout,
        inhalt: () => _sitzungInhalt(context, e),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final breit = constraints.maxWidth >= 900;
        _EinstellungsGruppe? ausgewaehlt;
        for (final gruppe in gruppen) {
          if (gruppe.id == _bereich) ausgewaehlt = gruppe;
        }
        final detail = breit ? (ausgewaehlt ?? gruppen.first) : ausgewaehlt;
        final mobilDetail = !breit && detail != null;

        return PopScope(
          canPop: !mobilDetail,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && mobilDetail) _zurueckZurUebersicht();
          },
          child: Scaffold(
            appBar: AppBar(
              leading: mobilDetail
                  ? BackButton(onPressed: _zurueckZurUebersicht)
                  : null,
              title: Text(l10n.einstellungenTitel),
            ),
            body: SafeArea(
              child: breit
                  ? Row(
                      children: [
                        SizedBox(
                          width: 320,
                          child: _uebersicht(
                            context,
                            gruppen,
                            breit: true,
                            ausgewaehlt: detail!.id,
                            mitStatus: false,
                          ),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(child: _detail(context, detail)),
                      ],
                    )
                  : detail != null
                  ? _detail(context, detail)
                  : _uebersicht(
                      context,
                      gruppen,
                      breit: false,
                      ausgewaehlt: null,
                      mitStatus: true,
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _uebersicht(
    BuildContext context,
    List<_EinstellungsGruppe> gruppen, {
    required bool breit,
    required String? ausgewaehlt,
    required bool mitStatus,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return VrtxPage(
      maxBreite: 900,
      children: [
        if (mitStatus && _status != null) ...[
          VrtxStatusBand(art: _statusArt!, text: _status!),
          const SizedBox(height: 16),
        ],
        Card(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < gruppen.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  key: Key('einstellungen_gruppe_${gruppen[i].id}'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  leading: Icon(
                    gruppen[i].icon,
                    color: breit && ausgewaehlt == gruppen[i].id
                        ? scheme.primary
                        : null,
                  ),
                  title: Text(gruppen[i].titel),
                  subtitle: Text(gruppen[i].beschreibung),
                  isThreeLine: true,
                  selected: breit && ausgewaehlt == gruppen[i].id,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => setState(() => _bereich = gruppen[i].id),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _detail(BuildContext context, _EinstellungsGruppe gruppe) {
    return VrtxPage(
      key: ValueKey('einstellungen_detail_${gruppe.id}'),
      maxBreite: 900,
      children: [
        if (_status != null) ...[
          VrtxStatusBand(art: _statusArt!, text: _status!),
          const SizedBox(height: 16),
        ],
        if (_arbeit) ...[
          const LinearProgressIndicator(minHeight: 4),
          const SizedBox(height: 16),
        ],
        VrtxAbschnitt(gruppe.titel, beschreibung: gruppe.beschreibung),
        ...gruppe.inhalt(),
      ],
    );
  }

  Future<void> _kalorienOffsetBearbeiten(Einstellungen e) async {
    final ergebnis = await showDialog<String>(
      context: context,
      builder: (_) => _KalorienOffsetDialog(offset: e.kalorienOffset),
    );
    if (ergebnis == null || ergebnis == 'cancel' || !mounted) return;
    int? offset;
    if (ergebnis != 'default' && ergebnis.isNotEmpty) {
      offset = int.tryParse(ergebnis);
      if (offset == null || offset < -500 || offset > 500) {
        _zeigeStatus(
          VrtxStatusArt.fehler,
          'Der Offset muss eine ganze Zahl zwischen -500 und +500 kcal sein.',
        );
        return;
      }
    }
    final alterOffset = defaultCalorieOffset(
      e.ziel,
      nutzerOffset: e.kalorienOffset,
    );
    final neuerOffset = defaultCalorieOffset(e.ziel, nutzerOffset: offset);
    final neuesZiel = (e.kalorienZiel - alterOffset + neuerOffset).clamp(
      1200,
      6000,
    );
    final profil = e.profil.copyWith(
      kalorienOffset: offset,
      kalorienZiel: neuesZiel,
    );
    await _ausfuehren(
      () => ref
          .read(einstellungenProvider.notifier)
          .speichern(
            e.kopie(
              profil: profil,
              profilHatEigeneAngaben: true,
              profilSyncAusstehend: e.authModus.istKonto,
            ),
          ),
      erfolg: 'Kalorien-Offset und Zielbudget wurden aktualisiert.',
    );
  }

  List<Widget> _profilInhalt(
    BuildContext context,
    Einstellungen e,
    double? messung,
  ) {
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                e.displayName,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              _ProfilZeile(
                'Hauptziel',
                zielNamen[e.ziel] ?? 'Allgemein fitter werden',
              ),
              _ProfilZeile(
                'Erfahrung',
                trainingLevelNamen[e.trainingLevel] ?? e.trainingLevel,
              ),
              _ProfilZeile('Trainingstage', '${e.trainingDays} pro Woche'),
              _ProfilZeile('Kalorienziel', '${e.kalorienZiel} kcal pro Tag'),
              _ProfilZeile(
                'Ziel-Offset',
                '${defaultCalorieOffset(e.ziel, nutzerOffset: e.kalorienOffset)} kcal${e.kalorienOffset == null ? ' (Standard des Ziels)' : ' (eigene Angabe)'}',
              ),
              _ProfilZeile(
                'Kalorien-Grundlage',
                messung != null
                    ? 'Garmin-Verbrauch Ø ${messung.round()} kcal'
                    : 'Schätzung (Mifflin-St Jeor)',
              ),
              _ProfilZeile('Ernährungsstil', e.makroStyle.name),
              _ProfilZeile(
                'Körperdaten',
                '${e.gewichtKg.toStringAsFixed(1)} kg  |  ${e.groesseCm.toStringAsFixed(0)} cm  |  ${e.alter} Jahre',
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _arbeit
                    ? null
                    : () => ref
                          .read(einstellungenProvider.notifier)
                          .speichern(e.kopie(onboardingAbgeschlossen: false)),
                icon: const Icon(Icons.tune),
                label: const Text('Profil und Onboarding bearbeiten'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('settings_offset_oeffnen'),
                onPressed: _arbeit ? null : () => _kalorienOffsetBearbeiten(e),
                icon: const Icon(Icons.calculate_outlined),
                label: const Text('Kalorien-Offset anpassen'),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _kontoInhalt(BuildContext context, Einstellungen e) {
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: e.authModus == AuthModus.lokal
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.phone_iphone),
                      title: Text('Nur lokale Nutzung'),
                      subtitle: Text(
                        'Kein Konto, kein Server und keine Netzwerkverbindung erforderlich.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Wenn du später ein Konto hinzufügst, bleibt die lokale Datenbank erhalten. Sie wird nicht automatisch in ein Konto übertragen oder mit anderen Konten vermischt.',
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _arbeit ? null : _kontoHinzufuegen,
                      icon: const Icon(Icons.cloud_outlined),
                      label: const Text('Konto hinzufügen'),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ProfilZeile('Kontoart', e.authModus.bezeichnung),
                    _ProfilZeile(
                      'E-Mail',
                      e.email.isEmpty ? 'Nicht verfügbar' : e.email,
                    ),
                    _ProfilZeile('Server', e.serverUrl),
                    _ProfilZeile(
                      'Profil-Sync',
                      e.profilSyncAusstehend
                          ? 'Ausstehend'
                          : 'Auf dem aktuellen Stand',
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: _arbeit ? null : _sync,
                          icon: const Icon(Icons.sync),
                          label: const Text('Jetzt synchronisieren'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _arbeit ? null : _serverPruefen,
                          icon: const Icon(Icons.network_check),
                          label: const Text('Server prüfen'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _arbeit ? null : _serverWechseln,
                          icon: const Icon(Icons.dns_outlined),
                          label: const Text('Server wechseln'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 16),
                    Text(
                      'Daten wiederherstellen',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Holt den vollständigen Stand vom Server auf dieses Gerät, etwa nach einer Neuinstallation. Lokale Einträge mit neuerem Stand bleiben durch die Konfliktregel erhalten.',
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        key: const Key('settings_daten_wiederherstellen'),
                        onPressed: _arbeit ? null : _datenWiederherstellen,
                        icon: const Icon(Icons.cloud_download_outlined),
                        label: const Text('Daten wiederherstellen'),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 16),
                    Text(
                      e.hatPasswort ? 'Passwort ändern' : 'Passwort festlegen',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      e.hatPasswort
                          ? 'Zum Ändern musst du dein aktuelles Passwort eingeben. Danach sind alle anderen Sitzungen abgemeldet; dieses Gerät bleibt mit einem frischen Token angemeldet.'
                          : 'Lege ein VRTX-Passwort fest, mit dem du dich künftig ohne Garmin anmelden kannst. Dein Garmin-Passwort wird dafür nicht verwendet.',
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        key: const Key('settings_passwort_aendern'),
                        onPressed: _arbeit ? null : _passwortAendern,
                        icon: const Icon(Icons.lock_outline),
                        label: Text(
                          e.hatPasswort
                              ? 'Passwort ändern'
                              : 'Passwort festlegen',
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 16),
                    Text(
                      'Daten exportieren',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Lädt den vollständigen Stand deines Kontos als JSON-Export vom Server. Der Export wird in die Zwischenablage kopiert, damit du ihn in eine Datei einfügen und aufbewahren kannst.',
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        key: const Key('settings_daten_exportieren'),
                        onPressed: _arbeit ? null : _datenExportieren,
                        icon: const Icon(Icons.download_outlined),
                        label: const Text('Daten exportieren'),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 16),
                    Text(
                      'Konto löschen',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(
                            color: Theme.of(context).colorScheme.error,
                          ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Löscht dein Konto und alle zugehörigen Daten auf dem Server unwiderruflich. Lokale Daten auf diesem Gerät bleiben erhalten. Zur Bestätigung ist dein Passwort nötig.',
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        key: const Key('settings_konto_loeschen'),
                        onPressed: _arbeit ? null : _kontoLoeschen,
                        icon: const Icon(Icons.delete_forever_outlined),
                        label: const Text('Konto löschen'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Theme.of(
                            context,
                          ).colorScheme.error,
                        ),
                      ),
                    ),
                    if (e.authModus == AuthModus.garmin) ...[
                      const SizedBox(height: 20),
                      const Divider(),
                      const SizedBox(height: 16),
                      Text(
                        e.hatPasswort
                            ? 'VRTX-Passwort zur Wiederherstellung ist hinterlegt.'
                            : 'VRTX-Passwort zur Wiederherstellung festlegen',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Damit kannst du dich später ohne Garmin mit E-Mail und einem separaten VRTX-Passwort anmelden. Dein Garmin-Passwort wird dafür nicht verwendet.',
                      ),
                      if (!e.hatPasswort) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: _neuesPasswort,
                          enabled: !_arbeit,
                          obscureText: true,
                          autofillHints: const [AutofillHints.newPassword],
                          decoration: const InputDecoration(
                            labelText: 'Neues VRTX-Passwort',
                            helperText: 'Mindestens 8 Zeichen.',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton(
                            onPressed: _arbeit ? null : _passwortSetzen,
                            child: const Text('VRTX-Passwort speichern'),
                          ),
                        ),
                      ],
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
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Lokales Backup',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              const Text(
                'Sichert alle Daten dieses Geräts als JSON — ohne Konto und ohne Server, auch im reinen Lokalmodus, einschließlich Trainingsplänen, Übungsbibliothek und Einstellungen (ohne Zugangsdaten). Das Backup wird als Datei über das Teilen-Menü angeboten; ohne Teilen-Funktion geht es in die Zwischenablage. Zum Wiederherstellen kopierst du den Dateiinhalt in die Zwischenablage.',
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const Key('settings_backup_erstellen'),
                    onPressed: _arbeit ? null : _backupErstellen,
                    icon: const Icon(Icons.backup_outlined),
                    label: const Text('Backup erstellen'),
                  ),
                  OutlinedButton.icon(
                    key: const Key('settings_backup_wiederherstellen'),
                    onPressed: _arbeit ? null : _backupWiederherstellen,
                    icon: const Icon(Icons.restore_outlined),
                    label: const Text(
                      'Backup aus Zwischenablage wiederherstellen',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      _StravaKarte(
        authModus: e.authModus,
        onVerbinden: _stravaVerbinden,
        onTrennen: _stravaTrennen,
        onAktualisieren: _stravaStatusAktualisieren,
      ),
    ];
  }

  List<Widget> _garminInhalt(BuildContext context, Einstellungen e) {
    return [
      const Card(
        child: ListTile(
          leading: Icon(Icons.sync_outlined),
          title: Text('Live-Sync'),
          subtitle: Text(
            'Der Server ruft Garmin alle 10 Minuten ab; die App synchronisiert bei jedem Start, alle 5 Minuten im Vordergrund und beim Nach-unten-Ziehen von Dashboard und Gesundheit.',
          ),
        ),
      ),
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: e.authModus == AuthModus.lokal
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Für eine Garmin-Verbindung wird ein VRTX-Konto benötigt. Die lokale Nutzung bleibt davon unberührt.',
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _arbeit ? null : _kontoHinzufuegen,
                      icon: const Icon(Icons.cloud_outlined),
                      label: const Text('Zuerst VRTX-Konto einrichten'),
                    ),
                  ],
                )
              : e.garminVerbunden
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.watch_outlined),
                      title: const Text('Garmin verbunden'),
                      subtitle: Text(e.garminEmail),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: _arbeit ? null : _sync,
                          icon: const Icon(Icons.sync),
                          label: const Text('Garmin-Daten laden'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _arbeit ? null : _garminTrennen,
                          icon: const Icon(Icons.link_off),
                          label: const Text('Garmin trennen'),
                        ),
                      ],
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Verbinde ein Garmin-Konto mit deinem vorhandenen VRTX-Konto. Die Anmeldung nutzt den inoffiziellen Garmin-Login und unterstützt Zwei-Faktor-Authentifizierung.',
                    ),
                    const SizedBox(height: 16),
                    if (_flowId == null) ...[
                      TextField(
                        controller: _garminEmail,
                        enabled: !_arbeit,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Garmin-E-Mail',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _garminPasswort,
                        enabled: !_arbeit,
                        obscureText: true,
                        autofillHints: const [AutofillHints.password],
                        decoration: const InputDecoration(
                          labelText: 'Garmin-Passwort',
                        ),
                      ),
                    ] else ...[
                      TextField(
                        controller: _mfaCode,
                        enabled: !_arbeit,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Garmin-Bestätigungscode',
                          helperText: _mfaHinweis,
                          helperMaxLines: 4,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        onPressed: _arbeit
                            ? null
                            : (_flowId == null
                                  ? _garminVerbinden
                                  : _mfaBestaetigen),
                        icon: _arbeit
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.link),
                        label: Text(
                          _flowId == null
                              ? 'Garmin verbinden'
                              : 'Code bestätigen',
                        ),
                      ),
                    ),
                    if (_flowId != null)
                      TextButton(
                        onPressed: _arbeit
                            ? null
                            : () => setState(() {
                                _flowId = null;
                                _mfaHinweis = garminMfaStandardHinweis;
                                _mfaCode.clear();
                                _status = null;
                              }),
                        child: const Text('Verbindung neu starten'),
                      ),
                  ],
                ),
        ),
      ),
      const SizedBox(height: 16),
      const HealthConnectKarte(),
    ];
  }

  List<Widget> _erinnerungenInhalt(
    BuildContext context,
    Einstellungen e,
    BenachrichtigungsDienst ben,
  ) {
    final schmal = MediaQuery.sizeOf(context).width < 420;
    return [
      Card(
        child: Column(
          children: [
            SwitchListTile(
              secondary: schmal
                  ? null
                  : const Icon(Icons.fitness_center_outlined),
              title: const Text('Trainingserinnerung'),
              value: e.erinnereTraining,
              onChanged: (an) async {
                await ref
                    .read(einstellungenProvider.notifier)
                    .speichern(e.kopie(erinnereTraining: an));
                await ben.konfiguriere(
                  trainingsErinnerung: an,
                  trainingsZeit: e.trainingsZeit,
                  wasserErinnerung: e.erinnereWasser && !e.urlaubsModus,
                );
              },
            ),
            if (e.erinnereTraining)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: TextFormField(
                  initialValue: e.trainingsZeit,
                  decoration: const InputDecoration(
                    labelText: 'Uhrzeit',
                    hintText: '18:00',
                  ),
                  onChanged: (wert) async {
                    await ref
                        .read(einstellungenProvider.notifier)
                        .speichern(e.kopie(trainingsZeit: wert.trim()));
                    await ben.konfiguriere(
                      trainingsErinnerung:
                          e.erinnereTraining && !e.urlaubsModus,
                      trainingsZeit: wert.trim(),
                      wasserErinnerung: e.erinnereWasser && !e.urlaubsModus,
                    );
                  },
                ),
              ),
            SwitchListTile(
              secondary: schmal
                  ? null
                  : const Icon(Icons.beach_access_outlined),
              title: const Text('Urlaubsmodus'),
              subtitle: const Text(
                'Pausiert den Trainingsplan und alle Erinnerungen.',
              ),
              value: e.urlaubsModus,
              onChanged: (an) async {
                await ref
                    .read(einstellungenProvider.notifier)
                    .speichern(e.kopie(urlaubsModus: an));
                await ben.konfiguriere(
                  trainingsErinnerung: e.erinnereTraining && !an,
                  trainingsZeit: e.trainingsZeit,
                  wasserErinnerung: e.erinnereWasser && !an,
                );
              },
            ),
            SwitchListTile(
              secondary: schmal ? null : const Icon(Icons.water_drop_outlined),
              title: const Text('Wassererinnerung'),
              value: e.erinnereWasser,
              onChanged: (an) async {
                await ref
                    .read(einstellungenProvider.notifier)
                    .speichern(e.kopie(erinnereWasser: an));
                await ben.konfiguriere(
                  trainingsErinnerung: e.erinnereTraining && !e.urlaubsModus,
                  trainingsZeit: e.trainingsZeit,
                  wasserErinnerung: an && !e.urlaubsModus,
                );
              },
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _darstellungInhalt(BuildContext context, Einstellungen e) {
    final schmal = MediaQuery.sizeOf(context).width < 420;
    return [
      Card(
        child: SwitchListTile(
          secondary: schmal ? null : const Icon(Icons.dark_mode_outlined),
          title: const Text('Dunkles Design'),
          subtitle: const Text(
            'Hell und dunkel verwenden dieselben Inhalte und Funktionen.',
          ),
          value: e.dunkel,
          onChanged: (an) => ref
              .read(einstellungenProvider.notifier)
              .speichern(e.kopie(dunkel: an)),
        ),
      ),
      const AkzentKarte(),
    ];
  }

  List<Widget> _sitzungInhalt(BuildContext context, Einstellungen e) {
    return [
      Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 8,
          ),
          leading: const Icon(Icons.logout),
          title: Text(
            e.authModus == AuthModus.lokal
                ? 'Lokales Profil verlassen'
                : 'Abmelden',
          ),
          subtitle: const Text(
            'Lokale Daten bleiben auf diesem Gerät erhalten.',
          ),
          onTap: _arbeit ? null : _abmelden,
        ),
      ),
      const SizedBox(height: 24),
      Text(
        'VRTX Tracker  |  Version $vrtxVersion',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ];
  }
}

class _KalorienOffsetDialog extends StatefulWidget {
  final int? offset;

  const _KalorienOffsetDialog({required this.offset});

  @override
  State<_KalorienOffsetDialog> createState() => _KalorienOffsetDialogState();
}

class _KalorienOffsetDialogState extends State<_KalorienOffsetDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.offset?.toString() ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return VrtxAlertDialog(
      title: const Text('Kalorien-Offset anpassen'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const Key('settings_kalorien_offset'),
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Offset in kcal von -500 bis +500',
              hintText: 'Leer für den Standard des Trainingsziels',
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Der Offset verändert das Zielbudget, nicht den gemessenen Garmin-Gesamtverbrauch. Das vorhandene Ziel wird um die Differenz angepasst.',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop('cancel'),
          child: const Text('Abbrechen'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop('default'),
          child: const Text('Standard verwenden'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Speichern'),
        ),
      ],
    );
  }
}

class _PasswortAenderung {
  final String aktuell;
  final String neu;

  const _PasswortAenderung({required this.aktuell, required this.neu});
}

/// Dialog für „Passwort ändern/festlegen": aktuelles Passwort (nur wenn das
/// Konto bereits eines hat), neues Passwort und Wiederholung. Die Prüfung
/// des aktuellen Passworts macht der Server; hier wird nur lokal validiert
/// (Pflichtfeld, Mindestlänge wie bei der Registrierung, Übereinstimmung).
class _PasswortAendernDialog extends StatefulWidget {
  final bool aktuellesErforderlich;

  const _PasswortAendernDialog({required this.aktuellesErforderlich});

  @override
  State<_PasswortAendernDialog> createState() => _PasswortAendernDialogState();
}

class _PasswortAendernDialogState extends State<_PasswortAendernDialog> {
  final _aktuell = TextEditingController();
  final _neu = TextEditingController();
  final _wiederholung = TextEditingController();
  String? _fehler;

  @override
  void dispose() {
    _aktuell.dispose();
    _neu.dispose();
    _wiederholung.dispose();
    super.dispose();
  }

  void _uebernehmen() {
    final aktuell = _aktuell.text;
    final neu = _neu.text;
    String? fehler;
    if (widget.aktuellesErforderlich && aktuell.isEmpty) {
      fehler = 'Bitte gib dein aktuelles Passwort ein.';
    } else if (neu.length < 8) {
      fehler = 'Das neue Passwort muss mindestens 8 Zeichen lang sein.';
    } else if (_wiederholung.text != neu) {
      fehler = 'Die Wiederholung stimmt nicht mit dem neuen Passwort überein.';
    }
    if (fehler != null) {
      setState(() => _fehler = fehler);
      return;
    }
    Navigator.of(context).pop(_PasswortAenderung(aktuell: aktuell, neu: neu));
  }

  @override
  Widget build(BuildContext context) {
    return VrtxAlertDialog(
      title: Text(
        widget.aktuellesErforderlich
            ? 'Passwort ändern'
            : 'Passwort festlegen',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.aktuellesErforderlich) ...[
            TextField(
              key: const Key('settings_passwort_aktuell'),
              controller: _aktuell,
              autofocus: true,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: const InputDecoration(
                labelText: 'Aktuelles Passwort',
              ),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            key: const Key('settings_passwort_neu'),
            controller: _neu,
            autofocus: !widget.aktuellesErforderlich,
            obscureText: true,
            autofillHints: const [AutofillHints.newPassword],
            decoration: const InputDecoration(
              labelText: 'Neues Passwort',
              helperText: 'Mindestens 8 Zeichen.',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('settings_passwort_wiederholung'),
            controller: _wiederholung,
            obscureText: true,
            autofillHints: const [AutofillHints.newPassword],
            decoration: const InputDecoration(
              labelText: 'Neues Passwort wiederholen',
            ),
            onSubmitted: (_) => _uebernehmen(),
          ),
          if (_fehler != null) ...[
            const SizedBox(height: 12),
            Text(
              _fehler!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: _uebernehmen,
          child: Text(
            widget.aktuellesErforderlich
                ? 'Passwort ändern'
                : 'Passwort festlegen',
          ),
        ),
      ],
    );
  }
}

/// Zweite Stufe der Konto-Löschung: Passwort-Bestätigung. Gibt das Passwort
/// zurück oder `null` beim Abbrechen. Ob es stimmt, prüft der Server; ein
/// falsches Passwort löscht nichts.
class _KontoLoeschenDialog extends StatefulWidget {
  const _KontoLoeschenDialog();

  @override
  State<_KontoLoeschenDialog> createState() => _KontoLoeschenDialogState();
}

class _KontoLoeschenDialogState extends State<_KontoLoeschenDialog> {
  final _passwort = TextEditingController();
  String? _fehler;

  @override
  void dispose() {
    _passwort.dispose();
    super.dispose();
  }

  void _uebernehmen() {
    if (_passwort.text.isEmpty) {
      setState(
        () => _fehler = 'Bitte gib dein Passwort zur Bestätigung ein.',
      );
      return;
    }
    Navigator.of(context).pop(_passwort.text);
  }

  @override
  Widget build(BuildContext context) {
    return VrtxAlertDialog(
      title: const Text('Konto endgültig löschen?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Bestätige die Löschung mit deinem Passwort. Danach sind dein Konto und alle Serverdaten unwiderruflich gelöscht; lokale Daten auf diesem Gerät bleiben erhalten.',
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('settings_konto_loeschen_passwort'),
            controller: _passwort,
            autofocus: true,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Passwort'),
            onSubmitted: (_) => _uebernehmen(),
          ),
          if (_fehler != null) ...[
            const SizedBox(height: 12),
            Text(
              _fehler!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: _uebernehmen,
          child: const Text('Konto endgültig löschen'),
        ),
      ],
    );
  }
}

class _EinstellungsGruppe {
  final String id;
  final String titel;
  final String beschreibung;
  final IconData icon;
  final List<Widget> Function() inhalt;

  const _EinstellungsGruppe({
    required this.id,
    required this.titel,
    required this.beschreibung,
    required this.icon,
    required this.inhalt,
  });
}

class _ProfilZeile extends StatelessWidget {
  final String label;
  final String wert;
  const _ProfilZeile(this.label, this.wert);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textTheme = Theme.of(context).textTheme;
        final scheme = Theme.of(context).colorScheme;
        final labelText = Text(
          label,
          style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        );
        final wertText = Text(wert, style: textTheme.bodyMedium);
        final kompakt = constraints.maxWidth < 340;

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: kompakt
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [labelText, const SizedBox(height: 2), wertText],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 130, child: labelText),
                    const SizedBox(width: 16),
                    Expanded(child: wertText),
                  ],
                ),
        );
      },
    );
  }
}

/// Paket 2: Strava-Karte im Konto-Bereich. Rendert nichts, solange der
/// Server keine Strava-Anbindung konfiguriert hat (konfiguriert=false),
/// im lokalen Modus oder solange der Status lädt bzw. fehlschlägt —
/// die Anbindung bleibt damit vollständig dormant, bis der Server
/// Strava-Credentials hat.
class _StravaKarte extends ConsumerWidget {
  final AuthModus authModus;
  final VoidCallback onVerbinden;
  final VoidCallback onTrennen;
  final VoidCallback onAktualisieren;

  const _StravaKarte({
    required this.authModus,
    required this.onVerbinden,
    required this.onTrennen,
    required this.onAktualisieren,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (authModus == AuthModus.lokal) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final daten = ref.watch(stravaStatusProvider).valueOrNull;
    if (daten == null || daten['konfiguriert'] != true) {
      return const SizedBox.shrink();
    }
    final verbunden = daten['verbunden'] == true;
    final athleteId = daten['athleteId'] as String?;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.directions_run_outlined),
              title: Text(l10n.stravaTitel),
              subtitle: Text(l10n.stravaBeschreibung),
            ),
            const SizedBox(height: 8),
            Text(
              verbunden
                  ? (athleteId != null
                        ? '${l10n.stravaVerbunden} · Athlete-ID: $athleteId'
                        : l10n.stravaVerbunden)
                  : l10n.stravaNichtVerbunden,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!verbunden)
                  FilledButton.icon(
                    key: const Key('settings_strava_verbinden'),
                    onPressed: onVerbinden,
                    icon: const Icon(Icons.link),
                    label: Text(l10n.stravaVerbinden),
                  ),
                if (verbunden)
                  OutlinedButton.icon(
                    key: const Key('settings_strava_trennen'),
                    onPressed: onTrennen,
                    icon: const Icon(Icons.link_off),
                    label: Text(l10n.stravaTrennen),
                  ),
                TextButton.icon(
                  onPressed: onAktualisieren,
                  icon: const Icon(Icons.refresh),
                  label: Text(l10n.stravaStatusAktualisieren),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
