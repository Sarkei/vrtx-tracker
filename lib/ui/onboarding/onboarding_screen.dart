import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/makro.dart';
import '../../core/profil.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';
import '../common.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _seiten = PageController();
  final _name = TextEditingController();
  final _gewicht = TextEditingController();
  final _groesse = TextEditingController();
  final _alter = TextEditingController();
  final _kalorien = TextEditingController();

  int _schritt = 0;
  String? _ziel;
  String? _level;
  int? _trainingstage;
  String? _geschlecht;
  String _makroStyle = 'standard';
  String? _fehler;
  bool _arbeit = false;

  static const _schrittNamen = [
    'Dein Profil',
    'Dein Training',
    'Dein Körper',
    'Deine Ernährung',
    'Dein Start',
  ];

  @override
  void initState() {
    super.initState();
    final e = ref.read(einstellungenProvider);
    final profil = e.profil;
    final eigeneAngaben = e.profilHatEigeneAngaben;
    final vorschlag = e.garminProfilVorschlag;
    _name.text = eigeneAngaben
        ? profil.displayName
        : (vorschlag?.displayName ?? '');
    _ziel = eigeneAngaben ? profil.ziel : null;
    _level = eigeneAngaben ? profil.trainingLevel : null;
    _trainingstage = eigeneAngaben ? profil.trainingDays : null;
    _geschlecht = eigeneAngaben ? profil.geschlecht : null;
    _makroStyle = eigeneAngaben ? profil.makroStyle : 'standard';
    _gewicht.text = eigeneAngaben
        ? profil.gewichtKg.toStringAsFixed(1)
        : (vorschlag?.gewichtKg?.toStringAsFixed(1) ?? '');
    final vorschlagsGroesse = vorschlag?.groesseCm;
    if (eigeneAngaben) {
      _groesse.text = profil.groesseCm.toStringAsFixed(0);
    } else if (vorschlagsGroesse != null) {
      _groesse.text = vorschlagsGroesse.toStringAsFixed(0);
    }
    final vorschlagsAlter = eigeneAngaben
        ? profil.alter
        : alterAusGeburtsdatum(vorschlag?.geburtsdatum ?? '');
    if (vorschlagsAlter != null) {
      _alter.text = '$vorschlagsAlter';
    }
    _kalorien.text = eigeneAngaben ? '${profil.kalorienZiel}' : '';
  }

  @override
  void dispose() {
    _seiten.dispose();
    for (final controller in [_name, _gewicht, _groesse, _alter, _kalorien]) {
      controller.dispose();
    }
    super.dispose();
  }

  double? _double(String wert) =>
      double.tryParse(wert.trim().replaceFirst(',', '.'));
  int? _int(String wert) => int.tryParse(wert.trim());

  ProfilDaten? _profil({bool mitKalorien = true}) {
    final name = _name.text.trim();
    final ziel = _ziel;
    final level = _level;
    final trainingstage = _trainingstage;
    final geschlecht = _geschlecht;
    final gewicht = _double(_gewicht.text);
    final groesse = _double(_groesse.text);
    final alter = _int(_alter.text);
    final kalorien = _int(_kalorien.text);
    if (name.isEmpty ||
        ziel == null ||
        level == null ||
        trainingstage == null ||
        geschlecht == null ||
        gewicht == null ||
        groesse == null ||
        alter == null ||
        (mitKalorien && kalorien == null)) {
      return null;
    }
    return ProfilDaten(
      displayName: name,
      ziel: ziel,
      trainingLevel: level,
      trainingDays: trainingstage,
      gewichtKg: gewicht,
      groesseCm: groesse,
      alter: alter,
      geschlecht: geschlecht,
      // Nur beim Kalkulationsaufruf ohne Kalorienfeld ungenutzter Platzhalter.
      kalorienZiel: kalorien ?? 0,
      makroStyle: _makroStyle,
    );
  }

  bool _schrittPruefen() {
    String? fehler;
    if (_schritt == 0) {
      fehler = nameFehler(_name.text);
      if (fehler == null && _ziel == null) {
        fehler = 'Bitte wähle dein Hauptziel.';
      }
    }
    if (_schritt == 1) {
      if (_level == null) {
        fehler = 'Bitte wähle deine Trainingserfahrung.';
      } else if (_trainingstage == null) {
        fehler = 'Bitte wähle deine Trainingstage pro Woche.';
      }
    }
    if (_schritt == 2) {
      fehler = koerperFehler(
        gewichtKg: _double(_gewicht.text),
        groesseCm: _double(_groesse.text),
        alter: _int(_alter.text),
      );
      if (fehler == null && _geschlecht == null) {
        fehler = 'Bitte wähle das Geschlecht für die Kalorienformel.';
      }
    }
    if (_schritt == 4) {
      final kalorien = _int(_kalorien.text);
      if (kalorien == null || kalorien < 1200 || kalorien > 6000) {
        fehler = 'Das Kalorienziel muss zwischen 1200 und 6000 kcal liegen.';
      }
    }
    setState(() => _fehler = fehler);
    return fehler == null;
  }

  Future<void> _weiter() async {
    if (!_schrittPruefen()) return;
    if (_schritt < 4) {
      if (_schritt == 3) {
        final profil = _profil(mitKalorien: false);
        if (profil == null) {
          setState(() =>
              _fehler = 'Bitte prüfe deine Angaben in den vorherigen Schritten.');
          return;
        }
        double? messung;
        try {
          messung = await ref.read(umsatzMessungProvider.future);
        } catch (_) {
          messung = null;
        }
        _kalorien.text =
            '${kalorienZielVorschlag(profil, gemessenerUmsatz: messung)}';
      }
      final animationen = MediaQuery.of(context).disableAnimations;
      await _seiten.animateToPage(
        _schritt + 1,
        duration:
            animationen ? Duration.zero : const Duration(milliseconds: 320),
        curve: const Cubic(0.16, 1, 0.3, 1),
      );
      return;
    }
    final profil = _profil();
    if (profil == null) {
      setState(() => _fehler = 'Bitte prüfe deine Angaben in allen Schritten.');
      return;
    }
    setState(() => _arbeit = true);
    try {
      await ref
          .read(einstellungenProvider.notifier)
          .profilLokalAbschliessen(profil);
    } catch (_) {
      if (mounted) {
        setState(() => _fehler =
            'Das Profil konnte nicht gespeichert werden. Bitte versuche es erneut.');
      }
    } finally {
      if (mounted) setState(() => _arbeit = false);
    }
  }

  Future<void> _zurueck() async {
    if (_schritt == 0 || _arbeit) return;
    setState(() => _fehler = null);
    final animationen = MediaQuery.of(context).disableAnimations;
    await _seiten.animateToPage(
      _schritt - 1,
      duration: animationen ? Duration.zero : const Duration(milliseconds: 240),
      curve: const Cubic(0.16, 1, 0.3, 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(einstellungenProvider);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Expanded(child: VrtxWortmarke(kompakt: true)),
                      TextButton(
                        onPressed: _arbeit
                            ? null
                            : () => ref
                                .read(einstellungenProvider.notifier)
                                .abmelden(),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Tooltip(
                          message: 'Anmeldung wechseln',
                          child: Text('Wechseln'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  VrtxFortschritt(
                    schritt: _schritt + 1,
                    gesamt: 5,
                    name: _schrittNamen[_schritt],
                  ),
                  Expanded(
                    child: PageView(
                      controller: _seiten,
                      physics: const NeverScrollableScrollPhysics(),
                      onPageChanged: (wert) => setState(() {
                        _schritt = wert;
                        _fehler = null;
                      }),
                      children: [
                        _profilSeite(e),
                        _trainingSeite(),
                        _koerperSeite(e),
                        _ernaehrungSeite(),
                        _abschlussSeite(e),
                      ],
                    ),
                  ),
                  if (_fehler != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: VrtxStatusBand(
                          art: VrtxStatusArt.fehler, text: _fehler!),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              _schritt == 0 || _arbeit ? null : _zurueck,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('Zurück'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: _arbeit ? null : _weiter,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          icon: _arbeit
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Icon(_schritt == 4
                                  ? Icons.check
                                  : Icons.arrow_forward),
                          label: Text(
                              _schritt == 4 ? 'VRTX starten' : 'Weiter'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _seitenKoerper(List<Widget> children) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }

  String? _nameHerkunft(Einstellungen e) {
    if (e.profilHatEigeneAngaben) return null;
    final vorschlag = e.garminProfilVorschlag?.displayName;
    if (vorschlag == null) return null;
    return _name.text.trim() == vorschlag
        ? 'Vorschlag aus Garmin. Bitte bestätigen oder ändern.'
        : 'Garmin schlug vor: $vorschlag. Dein Eintrag wird verwendet.';
  }

  static String _datumKurz(String wert) {
    final datum = DateTime.tryParse(wert);
    if (datum == null) return wert;
    final tag = datum.day.toString().padLeft(2, '0');
    final monat = datum.month.toString().padLeft(2, '0');
    return '$tag.$monat.${datum.year}';
  }

  String? _gewichtHerkunft(Einstellungen e) {
    if (e.profilHatEigeneAngaben) return null;
    final vorschlag = e.garminProfilVorschlag;
    final gewicht = vorschlag?.gewichtKg;
    if (vorschlag == null || gewicht == null) return null;
    final datum = vorschlag.gewichtDatum;
    final quelle = datum == null
        ? 'Garmin-Wiegung'
        : 'Garmin-Wiegung vom ${_datumKurz(datum)}';
    return _double(_gewicht.text) == gewicht
        ? '$quelle: ${gewicht.toStringAsFixed(1)} kg. Bitte bestätigen oder ändern.'
        : '$quelle: ${gewicht.toStringAsFixed(1)} kg. Dein Eintrag wird verwendet.';
  }

  String? _groesseHerkunft(Einstellungen e) {
    if (e.profilHatEigeneAngaben) return null;
    final groesse = e.garminProfilVorschlag?.groesseCm;
    if (groesse == null) return null;
    return _double(_groesse.text) == groesse
        ? 'Vorschlag aus Garmin. Bitte bestätigen oder ändern.'
        : 'Garmin schlug ${groesse.toStringAsFixed(0)} cm vor. Dein Eintrag wird verwendet.';
  }

  String? _alterHerkunft(Einstellungen e) {
    if (e.profilHatEigeneAngaben) return null;
    final geburtsdatum = e.garminProfilVorschlag?.geburtsdatum;
    if (geburtsdatum == null) return null;
    final alter = alterAusGeburtsdatum(geburtsdatum);
    if (alter == null) return null;
    return _int(_alter.text) == alter
        ? 'Vorschlag aus Garmin (Geburtsdatum ${_datumKurz(geburtsdatum)}). Bitte bestätigen oder ändern.'
        : 'Garmin schlug $alter Jahre vor. Dein Eintrag wird verwendet.';
  }

  Widget _ernaehrungSeite() => _seitenKoerper([
        Text('Wie möchtest du dich ernähren?',
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        const Text(
          'Der Stil legt deine Tagesziele für Eiweiß, Kohlenhydrate und Fett fest. Carb Cycling unterscheidet Trainings- und Ruhetage. Alles ist später änderbar.',
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final style in MakroStyle.values)
              ChoiceChip(
                label: Text(style.name),
                selected: _makroStyle == style.schluessel,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) =>
                    setState(() => _makroStyle = style.schluessel),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          makroStyleVonSchluessel(_makroStyle)?.beschreibung ?? '',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ]);

  Widget _profilSeite(Einstellungen e) => _seitenKoerper([
        Text('Wie dürfen wir dich nennen?',
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        const Text(
            'Dein Name und dein Ziel personalisieren Startseite und Tagesübersicht.'),
        if (e.authModus == AuthModus.garmin &&
            !e.profilHatEigeneAngaben) ...[
          const SizedBox(height: 20),
          VrtxStatusBand(
            art: VrtxStatusArt.info,
            text: e.garminProfilVorschauFehler
                ? (e.garminProfilVorschlag?.hatAngaben ?? false)
                    ? 'Einige Garmin-Profildaten konnten nicht geladen werden. Dein Login bleibt bestehen. Vorhandene Vorschläge sind editierbar; bitte ergänze die fehlenden Angaben.'
                    : 'Die Garmin-Profildaten konnten nicht geladen werden. Dein Login bleibt bestehen. Bitte gib die Angaben selbst ein oder melde dich erneut an.'
                : (e.garminProfilVorschlag?.hatAngaben ?? false)
                    ? 'Vorhandene Garmin-Werte sind editierbare Vorschläge. Bitte prüfe und bestätige sie.'
                    : 'Garmin hat keine verwertbaren Profilwerte geliefert. Bitte gib deine Angaben selbst ein.',
          ),
        ],
        const SizedBox(height: 24),
        TextField(
          controller: _name,
          enabled: !_arbeit,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          maxLength: 80,
          autofillHints: const [AutofillHints.name],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Anzeigename',
            hintText: 'Zum Beispiel Tim',
            prefixIcon: const Icon(Icons.person_outline),
            helperText: _nameHerkunft(e),
            helperMaxLines: 2,
          ),
        ),
        const SizedBox(height: 20),
        Text('Was ist dein Hauptziel?',
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final eintrag in zielNamen.entries)
              ChoiceChip(
                label: Text(eintrag.value),
                selected: _ziel == eintrag.key,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) => setState(() => _ziel = eintrag.key),
              ),
          ],
        ),
      ]);

  Widget _trainingSeite() => _seitenKoerper([
        Text('Wie sieht dein Training aus?',
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        const Text(
            'Diese Angaben steuern den Kalorienvorschlag und die spätere Trainingsplanung.'),
        const SizedBox(height: 24),
        Text('Deine Erfahrung',
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final eintrag in trainingLevelNamen.entries)
              ChoiceChip(
                label: Text(eintrag.value),
                selected: _level == eintrag.key,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) => setState(() => _level = eintrag.key),
              ),
          ],
        ),
        const SizedBox(height: 28),
        Text('Trainingstage pro Woche',
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var tag = 0; tag <= 7; tag += 1)
              ChoiceChip(
                label: Text(tag == 1 ? '1 Tag' : '$tag Tage'),
                selected: _trainingstage == tag,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) =>
                    setState(() => _trainingstage = tag),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          _trainingstage == null
              ? 'Bitte wähle die Tage, die du realistisch einplanen kannst.'
              : _trainingstage == 0
                  ? 'Du startest ohne feste Trainingstage. Du kannst jederzeit ein Training erfassen.'
                  : 'Du kannst diese Planung später in den Einstellungen ändern.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ]);

  Widget _koerperSeite(Einstellungen e) => _seitenKoerper([
        Text('Deine Ausgangsdaten',
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        const Text(
          'Die Angaben werden nur für Kalorien- und Fortschrittsberechnungen verwendet. Sie sind keine medizinische Diagnose.',
        ),
        if (e.authModus == AuthModus.garmin &&
            !e.profilHatEigeneAngaben) ...[
          const SizedBox(height: 16),
          Text(
            (e.garminProfilVorschlag?.groesseCm != null ||
                    e.garminProfilVorschlag?.geburtsdatum != null)
                ? 'Größe und Alter sind editierbare Vorschläge aus Garmin. Geschlecht wird nicht übernommen; bitte wähle es selbst.'
                : 'Größe, Alter und Geschlecht werden aus Garmin hier nicht zuverlässig übernommen. Bitte ergänze und bestätige alle Angaben.',
          ),
        ],
        const SizedBox(height: 24),
        TextField(
          controller: _gewicht,
          enabled: !_arbeit,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Gewicht',
            suffixText: 'kg',
            helperText: _gewichtHerkunft(e),
            helperMaxLines: 3,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _groesse,
          enabled: !_arbeit,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Größe',
            suffixText: 'cm',
            helperText: _groesseHerkunft(e),
            helperMaxLines: 3,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _alter,
          enabled: !_arbeit,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Alter',
            suffixText: 'Jahre',
            helperText: _alterHerkunft(e),
            helperMaxLines: 3,
          ),
        ),
        const SizedBox(height: 20),
        Text('Geschlecht für die Kalorienformel',
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          'Bei divers wird der Mittelwert der beiden Formelkonstanten verwendet.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final eintrag in geschlechtNamen.entries)
              ChoiceChip(
                label: Text(eintrag.value),
                selected: _geschlecht == eintrag.key,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) => setState(() => _geschlecht = eintrag.key),
              ),
          ],
        ),
      ]);

  Widget _abschlussSeite(Einstellungen e) {
    final profil = _profil();
    final messung = ref.watch(umsatzMessungProvider).valueOrNull;
    if (profil == null) {
      return _seitenKoerper([
        Text('Dein VRTX ist bereit',
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        const Text('Bitte prüfe deine Angaben in allen vorherigen Schritten.'),
      ]);
    }
    return _seitenKoerper([
      Text('Dein VRTX ist bereit',
          style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 12),
      Text(
        e.authModus == AuthModus.lokal
            ? 'Dein Profil wird lokal auf diesem Gerät gespeichert. Ein Server ist nicht erforderlich.'
            : 'Dein Profil wird lokal gespeichert und anschließend mit deinem VRTX-Konto synchronisiert.',
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
      const SizedBox(height: 24),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              _zusammenfassung('Name', profil.displayName),
              _zusammenfassung('Ziel', zielNamen[profil.ziel] ?? profil.ziel),
              _zusammenfassung(
                  'Erfahrung',
                  trainingLevelNamen[profil.trainingLevel] ??
                      profil.trainingLevel),
              _zusammenfassung(
                  'Trainingstage', '${profil.trainingDays} pro Woche'),
              _zusammenfassung(
                'Ernährung',
                makroStyleVonSchluessel(profil.makroStyle)?.name ??
                    MakroStyle.standard.name,
              ),
              _zusammenfassung('Nutzungsart', e.authModus.bezeichnung),
            ],
          ),
        ),
      ),
      const SizedBox(height: 20),
      TextField(
        controller: _kalorien,
        enabled: !_arbeit,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: 'Tägliches Kalorienziel',
          suffixText: 'kcal',
          helperMaxLines: 3,
          helperText: messung != null
              ? 'Grundlage: dein gemessener Garmin-Verbrauch (Ø ${messung.round()} kcal), angepasst um dein Ziel. Du kannst den Wert ändern.'
              : 'Vorschlag nach Mifflin-St Jeor und deinem Aktivitätslevel. Du kannst ihn ändern.',
        ),
      ),
    ]);
  }

  Widget _zusammenfassung(String label, String wert) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
              child: Text(label,
                  style: Theme.of(context).textTheme.bodyMedium)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              wert,
              textAlign: TextAlign.right,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
