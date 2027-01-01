import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/makro.dart';
import '../../core/profil.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';
import '../common.dart';
import '../common/produkt_grenzen.dart';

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

  AppLocalizations get _l10n => AppLocalizations.of(context);

  List<String> get _schrittNamen => [
    _l10n.onboardingSchrittProfil,
    _l10n.onboardingSchrittTraining,
    _l10n.onboardingSchrittKoerper,
    _l10n.onboardingSchrittErnaehrung,
    _l10n.onboardingSchrittStart,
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
        fehler = _l10n.onboardingFehlerHauptziel;
      }
    }
    if (_schritt == 1) {
      if (_level == null) {
        fehler = _l10n.onboardingFehlerTrainingserfahrung;
      } else if (_trainingstage == null) {
        fehler = _l10n.onboardingFehlerTrainingstage;
      }
    }
    if (_schritt == 2) {
      fehler = koerperFehler(
        gewichtKg: _double(_gewicht.text),
        groesseCm: _double(_groesse.text),
        alter: _int(_alter.text),
      );
      if (fehler == null && _geschlecht == null) {
        fehler = _l10n.onboardingFehlerGeschlecht;
      }
    }
    if (_schritt == 4) {
      final kalorien = _int(_kalorien.text);
      if (kalorien == null || kalorien < 1200 || kalorien > 6000) {
        fehler = _l10n.onboardingFehlerKalorienzielBereich;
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
          setState(
            () => _fehler = _l10n.onboardingFehlerVorherigeSchritte,
          );
          return;
        }
        final messung = ref.read(umsatzMessungProvider).valueOrNull;
        _kalorien.text =
            '${kalorienZielVorschlag(profil, gemessenerUmsatz: messung)}';
      }
      final naechsterSchritt = _schritt + 1;
      setState(() {
        _schritt = naechsterSchritt;
        _fehler = null;
      });
      if (MediaQuery.of(context).disableAnimations) {
        _seiten.jumpToPage(naechsterSchritt);
        return;
      }
      await _seiten.animateToPage(
        naechsterSchritt,
        duration: const Duration(milliseconds: 320),
        curve: const Cubic(0.16, 1, 0.3, 1),
      );
      return;
    }
    final profil = _profil();
    if (profil == null) {
      setState(() => _fehler = _l10n.onboardingFehlerAlleSchritte);
      return;
    }
    setState(() => _arbeit = true);
    try {
      await ref
          .read(einstellungenProvider.notifier)
          .profilLokalAbschliessen(profil);
    } catch (_) {
      if (mounted) {
        setState(
          () => _fehler = _l10n.onboardingFehlerSpeichern,
        );
      }
    } finally {
      if (mounted) setState(() => _arbeit = false);
    }
  }

  Future<void> _zurueck() async {
    if (_schritt == 0 || _arbeit) return;
    setState(() => _fehler = null);
    final vorherigerSchritt = _schritt - 1;
    setState(() {
      _schritt = vorherigerSchritt;
      _fehler = null;
    });
    if (MediaQuery.of(context).disableAnimations) {
      _seiten.jumpToPage(vorherigerSchritt);
      return;
    }
    await _seiten.animateToPage(
      vorherigerSchritt,
      duration: const Duration(milliseconds: 240),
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
                        child: Tooltip(
                          message: _l10n.onboardingAnmeldungWechseln,
                          child: Text(_l10n.onboardingWechseln),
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
                        art: VrtxStatusArt.fehler,
                        text: _fehler!,
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _schritt == 0 || _arbeit ? null : _zurueck,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          icon: const Icon(Icons.arrow_back),
                          label: Text(_l10n.onboardingZurueck),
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
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  _schritt == 4
                                      ? Icons.check
                                      : Icons.arrow_forward,
                                ),
                          label: Text(
                            _schritt == 4
                                ? _l10n.onboardingVrtxStarten
                                : _l10n.einstellungenWeiter,
                          ),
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  String? _nameHerkunft(Einstellungen e) {
    if (e.profilHatEigeneAngaben) return null;
    final vorschlag = e.garminProfilVorschlag?.displayName;
    if (vorschlag == null) return null;
    return _name.text.trim() == vorschlag
        ? _l10n.onboardingGarminVorschlagBestaetigen
        : _l10n.onboardingGarminVorschlagName(vorschlag);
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
        ? _l10n.onboardingGarminWiegung
        : _l10n.onboardingGarminWiegungVom(_datumKurz(datum));
    return _double(_gewicht.text) == gewicht
        ? _l10n.onboardingGarminGewichtBestaetigen(
            quelle,
            gewicht.toStringAsFixed(1),
          )
        : _l10n.onboardingGarminGewichtEigenerEintrag(
            quelle,
            gewicht.toStringAsFixed(1),
          );
  }

  String? _groesseHerkunft(Einstellungen e) {
    if (e.profilHatEigeneAngaben) return null;
    final groesse = e.garminProfilVorschlag?.groesseCm;
    if (groesse == null) return null;
    return _double(_groesse.text) == groesse
        ? _l10n.onboardingGarminVorschlagBestaetigen
        : _l10n.onboardingGarminGroesseVorschlag(
            groesse.toStringAsFixed(0),
          );
  }

  String? _alterHerkunft(Einstellungen e) {
    if (e.profilHatEigeneAngaben) return null;
    final geburtsdatum = e.garminProfilVorschlag?.geburtsdatum;
    if (geburtsdatum == null) return null;
    final alter = alterAusGeburtsdatum(geburtsdatum);
    if (alter == null) return null;
    return _int(_alter.text) == alter
        ? _l10n.onboardingGarminAlterBestaetigen(_datumKurz(geburtsdatum))
        : _l10n.onboardingGarminAlterVorschlag(alter);
  }

  Widget _ernaehrungSeite() => _seitenKoerper([
    Text(
      _l10n.onboardingErnaehrungFrage,
      style: Theme.of(context).textTheme.headlineMedium,
    ),
    const SizedBox(height: 12),
    Text(_l10n.onboardingErnaehrungBeschreibung),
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
            onSelected: (_) => setState(() => _makroStyle = style.schluessel),
          ),
      ],
    ),
    const SizedBox(height: 16),
    Text(
      makroStyleVonSchluessel(_makroStyle)?.beschreibung ?? '',
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  ]);

  Widget _profilSeite(Einstellungen e) => _seitenKoerper([
    Text(
      _l10n.onboardingNameFrage,
      style: Theme.of(context).textTheme.headlineMedium,
    ),
    const SizedBox(height: 12),
    Text(_l10n.onboardingNameBeschreibung),
    if (e.authModus == AuthModus.garmin && !e.profilHatEigeneAngaben) ...[
      const SizedBox(height: 20),
      VrtxStatusBand(
        art: VrtxStatusArt.info,
        text: e.garminProfilVorschauFehler
            ? (e.garminProfilVorschlag?.hatAngaben ?? false)
                  ? _l10n.onboardingGarminTeilweiseFehler
                  : _l10n.onboardingGarminFehler
            : (e.garminProfilVorschlag?.hatAngaben ?? false)
            ? _l10n.onboardingGarminVorschlaegeVorhanden
            : _l10n.onboardingGarminKeineWerte,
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
        labelText: _l10n.onboardingAnzeigename,
        hintText: _l10n.onboardingNameBeispiel,
        prefixIcon: const Icon(Icons.person_outline),
        helperText: _nameHerkunft(e),
        helperMaxLines: 2,
      ),
    ),
    const SizedBox(height: 20),
    Text(
      _l10n.onboardingHauptzielFrage,
      style: Theme.of(context).textTheme.titleLarge,
    ),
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
    Text(
      _l10n.onboardingTrainingFrage,
      style: Theme.of(context).textTheme.headlineMedium,
    ),
    const SizedBox(height: 12),
    Text(_l10n.onboardingTrainingBeschreibung),
    const SizedBox(height: 24),
    Text(
      _l10n.onboardingDeineErfahrung,
      style: Theme.of(context).textTheme.titleLarge,
    ),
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
    Text(
      _l10n.onboardingTrainingstageProWoche,
      style: Theme.of(context).textTheme.titleLarge,
    ),
    const SizedBox(height: 12),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var tag = 0; tag <= 7; tag += 1)
          ChoiceChip(
            label: Text(
              tag == 1
                  ? _l10n.onboardingEinTag
                  : _l10n.onboardingTageAnzahl(tag),
            ),
            selected: _trainingstage == tag,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: (_) => setState(() => _trainingstage = tag),
          ),
      ],
    ),
    const SizedBox(height: 12),
    Text(
      _trainingstage == null
          ? _l10n.onboardingTrainingstageHinweisLeer
          : _trainingstage == 0
          ? _l10n.onboardingTrainingstageHinweisNull
          : _l10n.onboardingTrainingstageHinweis,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  ]);

  Widget _koerperSeite(Einstellungen e) => _seitenKoerper([
    Text(
      _l10n.onboardingAusgangsdaten,
      style: Theme.of(context).textTheme.headlineMedium,
    ),
    const SizedBox(height: 12),
    Text(_l10n.onboardingAusgangsdatenBeschreibung),
    if (e.authModus == AuthModus.garmin && !e.profilHatEigeneAngaben) ...[
      const SizedBox(height: 16),
      Text(
        (e.garminProfilVorschlag?.groesseCm != null ||
                e.garminProfilVorschlag?.geburtsdatum != null)
            ? _l10n.onboardingGarminGroesseAlterHinweis
            : _l10n.onboardingGarminGroesseAlterFehlt,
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
        labelText: _l10n.gesundheitGewichtLabel,
        suffixText: _l10n.onboardingEinheitKg,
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
        labelText: _l10n.onboardingGroesse,
        suffixText: _l10n.onboardingEinheitCm,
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
        labelText: _l10n.onboardingAlter,
        suffixText: _l10n.onboardingEinheitJahre,
        helperText: _alterHerkunft(e),
        helperMaxLines: 3,
      ),
    ),
    const SizedBox(height: 20),
    Text(
      _l10n.onboardingGeschlechtFormel,
      style: Theme.of(context).textTheme.titleLarge,
    ),
    const SizedBox(height: 8),
    Text(
      _l10n.onboardingGeschlechtDiversHinweis,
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
        Text(
          _l10n.onboardingBereit,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        Text(_l10n.onboardingPruefeAngaben),
      ]);
    }
    return _seitenKoerper([
      Text(
        _l10n.onboardingBereit,
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 12),
      Text(
        e.authModus == AuthModus.lokal
            ? _l10n.onboardingProfilLokal
            : _l10n.onboardingProfilSynchronisiert,
        style: Theme.of(context).textTheme.bodyLarge
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: 24),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              _zusammenfassung(_l10n.ernaehrungName, profil.displayName),
              _zusammenfassung(
                _l10n.onboardingZiel,
                zielNamen[profil.ziel] ?? profil.ziel,
              ),
              _zusammenfassung(
                _l10n.einstellungenErfahrung,
                trainingLevelNamen[profil.trainingLevel] ??
                    profil.trainingLevel,
              ),
              _zusammenfassung(
                _l10n.einstellungenTrainingstage,
                _l10n.onboardingProWoche(profil.trainingDays),
              ),
              _zusammenfassung(
                _l10n.navErnaehrung,
                makroStyleVonSchluessel(profil.makroStyle)?.name ??
                    MakroStyle.standard.name,
              ),
              _zusammenfassung(
                _l10n.onboardingNutzungsart,
                e.authModus.bezeichnung,
              ),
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
          labelText: _l10n.onboardingTaeglichesKalorienziel,
          suffixText: _l10n.onboardingEinheitKcal,
          helperMaxLines: 3,
          helperText: messung != null
              ? _l10n.onboardingKalorienGemessen(messung.round())
              : _l10n.onboardingKalorienVorschlagHinweis,
        ),
      ),
      const SizedBox(height: 20),
      const ProduktGrenzenCard(),
    ]);
  }

  Widget _zusammenfassung(String label, String wert) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              wert,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
