import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/profil.dart';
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
  String _ziel = 'allgemein';
  String _level = 'neu';
  int _trainingstage = 3;
  String _geschlecht = 'mann';
  String? _fehler;
  bool _arbeit = false;

  static const _schrittNamen = ['Dein Profil', 'Dein Training', 'Dein Körper', 'Dein Start'];

  @override
  void initState() {
    super.initState();
    final profil = ref.read(einstellungenProvider).profil;
    _name.text = profil.displayName;
    _ziel = profil.ziel;
    _level = profil.trainingLevel;
    _trainingstage = profil.trainingDays;
    _geschlecht = profil.geschlecht;
    _gewicht.text = profil.gewichtKg.toStringAsFixed(1);
    _groesse.text = profil.groesseCm.toStringAsFixed(0);
    _alter.text = '${profil.alter}';
    _kalorien.text = '${profil.kalorienZiel}';
  }

  @override
  void dispose() {
    _seiten.dispose();
    for (final controller in [_name, _gewicht, _groesse, _alter, _kalorien]) {
      controller.dispose();
    }
    super.dispose();
  }

  double? _double(String wert) => double.tryParse(wert.trim().replaceFirst(',', '.'));
  int? _int(String wert) => int.tryParse(wert.trim());

  ProfilDaten _profil() => ProfilDaten(
        displayName: _name.text.trim(),
        ziel: _ziel,
        trainingLevel: _level,
        trainingDays: _trainingstage,
        gewichtKg: _double(_gewicht.text) ?? 80,
        groesseCm: _double(_groesse.text) ?? 180,
        alter: _int(_alter.text) ?? 22,
        geschlecht: _geschlecht,
        kalorienZiel: _int(_kalorien.text) ?? 2400,
      );

  bool _schrittPruefen() {
    String? fehler;
    if (_schritt == 0) fehler = nameFehler(_name.text);
    if (_schritt == 2) {
      fehler = koerperFehler(
        gewichtKg: _double(_gewicht.text),
        groesseCm: _double(_groesse.text),
        alter: _int(_alter.text),
      );
    }
    if (_schritt == 3) {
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
    if (_schritt < 3) {
      if (_schritt == 2) {
        _kalorien.text = '${kalorienZielVorschlag(_profil())}';
      }
      final animationen = MediaQuery.of(context).disableAnimations;
      await _seiten.animateToPage(
        _schritt + 1,
        duration: animationen ? Duration.zero : const Duration(milliseconds: 320),
        curve: const Cubic(0.16, 1, 0.3, 1),
      );
      return;
    }
    setState(() => _arbeit = true);
    try {
      await ref.read(einstellungenProvider.notifier).profilLokalAbschliessen(_profil());
    } catch (_) {
      if (mounted) {
        setState(() => _fehler = 'Das Profil konnte nicht gespeichert werden. Bitte versuche es erneut.');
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
                        onPressed: _arbeit ? null : () => ref.read(einstellungenProvider.notifier).abmelden(),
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
                    gesamt: 4,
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
                      children: [_profilSeite(), _trainingSeite(), _koerperSeite(), _abschlussSeite(e)],
                    ),
                  ),
                  if (_fehler != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: VrtxStatusBand(art: VrtxStatusArt.fehler, text: _fehler!),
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
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : Icon(_schritt == 3 ? Icons.check : Icons.arrow_forward),
                          label: Text(_schritt == 3 ? 'VRTX starten' : 'Weiter'),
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
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }

  Widget _profilSeite() => _seitenKoerper([
        Text('Wie dürfen wir dich nennen?', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        const Text('Dein Name und dein Ziel personalisieren Startseite und Tagesübersicht.'),
        const SizedBox(height: 24),
        TextField(
          controller: _name,
          enabled: !_arbeit,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          maxLength: 80,
          autofillHints: const [AutofillHints.name],
          decoration: const InputDecoration(
            labelText: 'Anzeigename',
            hintText: 'Zum Beispiel Tim',
            prefixIcon: Icon(Icons.person_outline),
          ),
        ),
        const SizedBox(height: 20),
        Text('Was ist dein Hauptziel?', style: Theme.of(context).textTheme.titleLarge),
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
        Text('Wie sieht dein Training aus?', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        const Text('Diese Angaben steuern den Kalorienvorschlag und die spätere Trainingsplanung.'),
        const SizedBox(height: 24),
        Text('Deine Erfahrung', style: Theme.of(context).textTheme.titleLarge),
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
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text('Trainingstage pro Woche', style: Theme.of(context).textTheme.titleLarge),
            ),
            const SizedBox(width: 12),
            Text('$_trainingstage', style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
        Slider(
          value: _trainingstage.toDouble(),
          min: 0,
          max: 7,
          divisions: 7,
          label: '$_trainingstage Tage',
          onChanged: (wert) => setState(() => _trainingstage = wert.round()),
        ),
        Text(
          _trainingstage == 0
              ? 'Du startest ohne feste Trainingstage. Du kannst jederzeit ein Training erfassen.'
              : 'Du kannst diese Planung später in den Einstellungen ändern.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ]);

  Widget _koerperSeite() => _seitenKoerper([
        Text('Deine Ausgangsdaten', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        const Text(
          'Die Angaben werden nur für Kalorien- und Fortschrittsberechnungen verwendet. Sie sind keine medizinische Diagnose.',
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _gewicht,
          enabled: !_arbeit,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          decoration: const InputDecoration(labelText: 'Gewicht', suffixText: 'kg'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _groesse,
          enabled: !_arbeit,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          decoration: const InputDecoration(labelText: 'Größe', suffixText: 'cm'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _alter,
          enabled: !_arbeit,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: 'Alter', suffixText: 'Jahre'),
        ),
        const SizedBox(height: 20),
        Text('Geschlecht für die Kalorienformel', style: Theme.of(context).textTheme.titleLarge),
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
    return _seitenKoerper([
      Text('Dein VRTX ist bereit', style: Theme.of(context).textTheme.headlineMedium),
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
              _zusammenfassung('Erfahrung', trainingLevelNamen[profil.trainingLevel] ?? profil.trainingLevel),
              _zusammenfassung('Trainingstage', '${profil.trainingDays} pro Woche'),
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
        decoration: const InputDecoration(
          labelText: 'Tägliches Kalorienziel',
          suffixText: 'kcal',
          helperText: 'Vorschlag nach Mifflin-St Jeor und deinem Aktivitätslevel. Du kannst ihn ändern.',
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
          Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              wert,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
