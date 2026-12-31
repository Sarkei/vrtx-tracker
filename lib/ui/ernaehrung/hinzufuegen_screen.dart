import 'dart:async';
import 'dart:math' as math;
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:clock/clock.dart';

import '../../core/bildformat.dart';
import '../../core/ernaehrung_entwurf.dart';
import '../../core/util.dart';
import '../../data/api.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';
import '../../services/ernaehrung_ki_dienst.dart';
import '../common.dart';
import 'entwurf_dialog.dart';

/// Erfassung eines Lebensmittels über drei Wege: Barcode-Scan (Kamera,
/// Android), Foto des Gerichts (Vision-Analyse über den Server) und Suche
/// (Server-Datenbank mit OpenFoodFacts plus eigene Lebensmittel, freie
/// manuelle Eingabe). Ergebnis ist immer ein Tagebucheintrag.
class HinzufuegenScreen extends ConsumerStatefulWidget {
  final String weg; // 'scan' | 'foto' | 'suche'
  final String mahlzeit;
  final DateTime? datum;
  final ImagePicker? imagePicker;
  final MobileScannerController? scannerController;
  final MobileScannerController Function()? scannerControllerFactory;

  const HinzufuegenScreen({
    super.key,
    required this.weg,
    required this.mahlzeit,
    this.datum,
    this.imagePicker,
    this.scannerController,
    this.scannerControllerFactory,
  });

  @override
  ConsumerState<HinzufuegenScreen> createState() => _HinzufuegenScreenState();
}

class _HinzufuegenScreenState extends ConsumerState<HinzufuegenScreen>
    with WidgetsBindingObserver {
  final _suche = TextEditingController();
  final _textEingabe = TextEditingController();
  List<Map<String, dynamic>> _ergebnisse = [];
  bool _laedt = false;
  bool _barcodeVerarbeitung = false;
  String? _fehler;
  Timer? _debounce;
  int _suchRevision = 0;
  MobileScannerController? _scannerController;
  bool _scannerControllerGehoertUns = false;
  bool _scannerAngefordert = false;
  bool _scannerStartet = false;
  String? _scannerFehler;
  String _aktiverWeg = 'suche';
  bool _fotoAutoGestartet = false;
  AppLifecycleState _lifecycle = AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lifecycle =
        WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
    _suche.addListener(_suchtextGeaendert);
    _scannerController = widget.scannerController;
    _scannerControllerGehoertUns = _scannerController == null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _suche.removeListener(_suchtextGeaendert);
    _debounce?.cancel();
    _suchRevision++;
    if (_scannerControllerGehoertUns) _scannerController?.dispose();
    _suche.dispose();
    _textEingabe.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycle = state;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(_scannerController?.stop());
    } else if (state == AppLifecycleState.resumed &&
        _aktiverWeg == 'scan' &&
        _scannerAngefordert &&
        !_laedt) {
      unawaited(_scannerStarten());
    }
  }

  MobileScannerController _neuerScannerController() =>
      widget.scannerControllerFactory?.call() ??
      MobileScannerController(autoStart: false);

  void _ansichtVorbereiten(String weg) {
    _aktiverWeg = weg;
    if (weg == 'scan' && !Platform.isWindows) {
      _scannerController ??= _neuerScannerController();
      if (!_scannerAngefordert) {
        _scannerAngefordert = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_scannerStarten());
        });
      }
    }
    if (weg == 'foto' && !_fotoAutoGestartet) {
      _fotoAutoGestartet = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_fotoMachen());
      });
    }
  }

  void _suchtextGeaendert() {
    _debounce?.cancel();
    final revision = ++_suchRevision;
    final begriff = _suche.text.trim();
    if (begriff.length < 2) {
      setState(() {
        _ergebnisse = [];
        _fehler = null;
        _laedt = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 320), () {
      unawaited(_suchen(revision: revision));
    });
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(einstellungenProvider).authModus.istKonto;
    final weg = online ? widget.weg : 'suche';
    _ansichtVorbereiten(weg);
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (weg) {
          'scan' => 'Barcode scannen',
          'foto' => 'Foto vom Gericht',
          'text' => 'Mahlzeit beschreiben',
          _ => 'Lebensmittel suchen',
        }),
      ),
      body: SafeArea(
        child: switch (weg) {
          'scan' => _scanAnsicht(),
          'foto' => _fotoAnsicht(),
          'text' => _textAnsicht(),
          _ => _sucheAnsicht(),
        },
      ),
    );
  }

  /* ------------------------------------------------------------ Scan */

  Widget _scanAnsicht() {
    if (Platform.isWindows) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Die Kamera-Erkennung ist auf Android verfügbar. Auf Windows bitte die Suche mit Barcodenummer verwenden.',
          ),
        ),
      );
    }
    return Column(
      children: [
        if (_fehler != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: VrtxStatusBand(art: VrtxStatusArt.fehler, text: _fehler!),
          ),
        Expanded(child: _scannerInhalt()),
      ],
    );
  }

  Widget _scannerInhalt() {
    if (_scannerFehler != null) {
      return _scannerFehlerWidget(_scannerFehler!);
    }
    final controller = _scannerController;
    if (controller == null) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Kamera wird gestartet …'),
          ],
        ),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        KeyedSubtree(
          key: ValueKey(controller),
          child: MobileScanner(
            key: const Key('barcode_scanner'),
            controller: controller,
            onDetect: (capture) {
              final code = capture.barcodes.firstOrNull?.rawValue?.trim();
              if (code == null ||
                  code.isEmpty ||
                  _laedt ||
                  _barcodeVerarbeitung) {
                return;
              }
              _barcodeVerarbeitung = true;
              unawaited(_barcodeSuchen(code));
            },
            errorBuilder: (context, error, child) => _scannerFehlerWidget(
              'Die Kamera konnte nicht gestartet werden. Bitte prüfe die Kamera-Berechtigung und versuche es erneut.',
            ),
            placeholderBuilder: (context, child) => const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Kamerabild wird geladen …'),
                ],
              ),
            ),
            overlayBuilder: (context, constraints) => Center(
              child: Container(
                width: math.min(constraints.maxWidth * 0.8, 320),
                height: 180,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Theme.of(context).colorScheme.primary,
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ),
        if (_laedt)
          const ColoredBox(
            color: Color(0x66000000),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }

  Widget _scannerFehlerWidget(String text) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SizedBox(
          key: const Key('scanner_fehler_inhalt'),
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.no_photography_outlined, size: 48),
                const SizedBox(height: 16),
                Text(text, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _scannerWiederholen,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Kamera erneut starten'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _scannerWiederholen() async {
    if (!mounted) return;
    if (_scannerControllerGehoertUns) {
      final alterController = _scannerController;
      _scannerController = _neuerScannerController();
      setState(() => _scannerFehler = null);
      if (alterController != null) {
        try {
          await alterController.dispose();
        } catch (_) {
          // Ein alter nativer Controller darf die Wiederholung nicht blockieren.
        }
      }
    }
    await _scannerStarten();
  }

  Future<void> _scannerStarten({bool trotzVerarbeitung = false}) async {
    if (_scannerStartet ||
        (!trotzVerarbeitung && (_laedt || _barcodeVerarbeitung)) ||
        !mounted ||
        _lifecycle == AppLifecycleState.paused ||
        _lifecycle == AppLifecycleState.hidden ||
        _lifecycle == AppLifecycleState.detached) {
      return;
    }
    setState(() {
      _scannerStartet = true;
      _scannerFehler = null;
      _fehler = null;
    });
    final controller = _scannerController ??= _neuerScannerController();
    try {
      await controller.start();
      if (mounted) {
        setState(() {
          _scannerStartet = false;
          if (controller.value.error != null) {
            _scannerFehler = 'Die Kamera konnte nicht gestartet werden. Bitte prüfe die Kamera-Berechtigung und versuche es erneut.';
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _scannerStartet = false;
          _scannerFehler = 'Die Kamera konnte nicht gestartet werden. Bitte prüfe die Kamera-Berechtigung und versuche es erneut.';
        });
      }
    }
  }

  Future<void> _barcodeSuchen(String code) async {
    if (!mounted) {
      _barcodeVerarbeitung = false;
      return;
    }
    setState(() {
      _laedt = true;
      _fehler = null;
    });
    final api = ref.read(apiClientProvider);
    var gespeichert = false;
    try {
      await _scannerController?.stop();
      final antwort = await api.barcode(code);
      if (!mounted) return;
      gespeichert = await _portionFragen(
        name:
            (antwort['lebensmittel'] as Map?)?['name'] as String? ?? 'Produkt',
        kcal100: _d((antwort['lebensmittel'] as Map?)?['kcal100']),
        eiweiss100: _d((antwort['lebensmittel'] as Map?)?['eiweiss100']),
        kh100: _d((antwort['lebensmittel'] as Map?)?['kohlen100']),
        fett100: _d((antwort['lebensmittel'] as Map?)?['fett100']),
        ballaststoffe100: _d(
          (antwort['lebensmittel'] as Map?)?['ballaststoffe100'],
        ),
        zucker100: _d((antwort['lebensmittel'] as Map?)?['zucker100']),
        salz100: _d((antwort['lebensmittel'] as Map?)?['salz100']),
        standardGramm:
            _d((antwort['lebensmittel'] as Map?)?['portionG']) ?? 100,
        quelle: 'off',
      );
    } catch (e) {
      if (mounted) setState(() => _fehler = e.toString());
    } finally {
      if (mounted && !gespeichert) {
        setState(() => _laedt = false);
        if (_aktiverWeg == 'scan') {
          await _scannerStarten(trotzVerarbeitung: true);
        }
      }
      _barcodeVerarbeitung = false;
    }
  }

  /* ------------------------------------------------------------ Foto */

  bool _fotoLaeuft = false;
  List<Map<String, dynamic>> _gerichte = [];
  String? _hinweis;

  Widget _fotoAnsicht() {
    if (_gerichte.isNotEmpty) {
      return _gerichteListe();
    }
    final Widget inhalt = _fotoLaeuft
        ? const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text(
                'Foto wird geladen und analysiert …',
                textAlign: TextAlign.center,
              ),
            ],
          )
        : Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_fehler != null) ...[
                  VrtxStatusBand(art: VrtxStatusArt.fehler, text: _fehler!),
                  const SizedBox(height: 16),
                ],
                const Text(
                  'Foto vom Gericht aufnehmen oder auswählen.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _fotoMachen,
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Foto aufnehmen'),
                ),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  onPressed: () => _fotoMachen(galerie: true),
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Aus Galerie'),
                ),
              ],
            ),
          );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: SizedBox(
          key: const Key('foto_start_inhalt'),
          width: double.infinity,
          child: inhalt,
        ),
      ),
    );
  }

  Future<void> _fotoMachen({bool galerie = false}) async {
    if (_fotoLaeuft || !mounted) return;
    final picker = widget.imagePicker ?? ImagePicker();
    setState(() {
      _fotoLaeuft = true;
      _fehler = null;
    });
    try {
      final datei = await picker.pickImage(
        source: galerie ? ImageSource.gallery : ImageSource.camera,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 80,
      );
      if (datei == null) return;
      final bytes = await datei.readAsBytes();
      final mimeType = mimeTypeFuerBild(bytes);
      if (mimeType == null) {
        throw const ApiException(
          ungueltigesBildFormatMeldung,
          0,
          'unsupported_image',
        );
      }
      final api = ref.read(apiClientProvider);
      final antwort = await api.foto(base64Encode(bytes), mimeType: mimeType);
      final gerichte = ((antwort['gerichte'] as List?) ?? [])
          .map((g) => Map<String, dynamic>.from(g as Map))
          .toList();
      if (!mounted) return;
      setState(() {
        _gerichte = gerichte;
        _hinweis = antwort['hinweis'] as String?;
        _fehler = gerichte.isEmpty
            ? 'Auf dem Foto wurde kein Gericht erkannt. Bitte versuche es mit einem schärferen Foto erneut.'
            : null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _fehler = e.meldung);
    } on IOException {
      if (mounted) {
        setState(() => _fehler = 'Foto konnte nicht gelesen werden.');
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _fehler = 'Das Foto konnte nicht verarbeitet werden. Bitte versuche es erneut.';
        });
      }
    } finally {
      if (mounted) setState(() => _fotoLaeuft = false);
    }
  }

  Widget _gerichteListe() {
    final entwuerfe = _gerichte
        .map((g) => ErnaehrungEntwurf.fromJson({...g, 'quelle': 'ki-foto'}))
        .toList();
    return _entwuerfeListe(
      entwuerfe,
      hinweis: _hinweis,
      listenKey: const Key('foto_ergebnis_liste'),
    );
  }

  Widget _entwuerfeListe(
    List<ErnaehrungEntwurf> entwuerfe, {
    String? hinweis,
    Key? listenKey,
  }) {
    String meta(ErnaehrungEntwurf entwurf) =>
        '${entwurf.gramm?.toStringAsFixed(0) ?? entwurf.portionAmount?.toString() ?? '?'} '
        '${entwurf.gramm != null ? 'g' : entwurf.portionUnit ?? ''} · '
        '${entwurf.kcal?.toStringAsFixed(0) ?? '?'} kcal · '
        '${ernaehrungQuellenLabel(entwurf.quelle)}';

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          key: listenKey,
          padding: const EdgeInsets.all(16),
          children: [
            if (hinweis != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(hinweis),
                ),
              ),
            for (final entwurf in entwuerfe)
              Card(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final kompakt = constraints.maxWidth < 600;
                    Future<void> pruefen() async {
                      final bearbeitet = await zeigeErnaehrungEntwurfDialog(
                        context,
                        entwurf,
                      );
                      if (bearbeitet != null && mounted) {
                        await _entwurfEinfuegen(bearbeitet);
                      }
                    }

                    final button = FilledButton(
                      onPressed: pruefen,
                      child: const Text('Prüfen'),
                    );
                    final tile = ListTile(
                      title: Text(entwurf.name),
                      subtitle: Text(
                        '${meta(entwurf)}${entwurf.kiKonfidenz != null ? ' · Konfidenz ${(entwurf.kiKonfidenz! * 100).round()} %' : ''}',
                      ),
                      trailing: kompakt ? null : button,
                      onTap: pruefen,
                    );
                    if (!kompakt) return tile;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        tile,
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: button,
                        ),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  /* ------------------------------------------------------------ Text-KI */

  List<ErnaehrungEntwurf> _textEntwuerfe = [];
  String? _textHinweis;

  Widget _textAnsicht() {
    if (_textEntwuerfe.isNotEmpty) {
      return Column(
        children: [
          TextButton.icon(
            onPressed: () => setState(() {
              _textEntwuerfe = [];
              _textHinweis = null;
            }),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Beschreibung ändern'),
          ),
          Expanded(
            child: _entwuerfeListe(_textEntwuerfe, hinweis: _textHinweis),
          ),
        ],
      );
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Beschreibe die Mahlzeit mit Mengen, zum Beispiel „80 g Haferflocken, 150 g Joghurt und ein Apfel“. Die KI liefert unsichere Entwürfe. Du musst alle Werte vor dem Speichern prüfen und fehlende Kalorien ergänzen.',
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('ernaehrung_text_eingabe'),
                controller: _textEingabe,
                minLines: 4,
                maxLines: 8,
                maxLength: 4000,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Mahlzeit beschreiben',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_fehler != null) ...[
                const SizedBox(height: 8),
                VrtxStatusBand(art: VrtxStatusArt.fehler, text: _fehler!),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _laedt ? null : _textAnalysieren,
                icon: _laedt
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome),
                label: const Text('Entwürfe erstellen'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _textAnalysieren() async {
    final text = _textEingabe.text.trim();
    if (text.length < 2 || _laedt) return;
    setState(() {
      _laedt = true;
      _fehler = null;
    });
    try {
      final entwuerfe = await ref.read(ernaehrungKiDienstProvider).text(text);
      if (!mounted) return;
      setState(() {
        _textEntwuerfe = entwuerfe;
        _textHinweis = 'KI-Schätzung, keine vermessenen Laborwerte. Bitte Namen, Mengen und alle Nährwerte kontrollieren.';
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _fehler = e.meldung);
    } catch (_) {
      if (mounted) {
        setState(
          () => _fehler = 'Die Textanalyse ist derzeit nicht verfügbar.',
        );
      }
    } finally {
      if (mounted) setState(() => _laedt = false);
    }
  }

  /* ----------------------------------------------------------- Suche */

  Widget _sucheAnsicht() {
    final online = ref.watch(einstellungenProvider).authModus.istKonto;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _suche,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _suchen(),
                  decoration: InputDecoration(
                    labelText: 'Lebensmittel suchen',
                    hintText: 'Name oder Barcodenummer',
                    suffixIcon: IconButton(
                      tooltip: 'Suchen',
                      icon: const Icon(Icons.search),
                      onPressed: () => _suchen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: _manuellDialog,
                icon: const Icon(Icons.add),
                label: const Text('Manuell'),
              ),
            ],
          ),
        ),
        if (_fehler != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: VrtxStatusBand(art: VrtxStatusArt.info, text: _fehler!),
          ),
        if (_laedt)
          const Padding(
            padding: EdgeInsets.all(8),
            child: CircularProgressIndicator(),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              if (_ergebnisse.isEmpty && !_laedt)
                VrtxLeerZustand(
                  icon: Icons.search_outlined,
                  titel: 'Lebensmittel finden',
                  text: online
                      ? 'Suche zuerst in deinen gespeicherten Lebensmitteln und anschließend online. Über „Manuell“ legst du einen wiederverwendbaren Eintrag an.'
                      : 'Suche in deinen auf diesem Gerät gespeicherten Lebensmitteln. Über „Manuell“ legst du einen neuen wiederverwendbaren Eintrag an, ganz ohne Server.',
                ),
              for (final e in _ergebnisse)
                Card(
                  child: ListTile(
                    leading: Icon(switch (e['quelle']) {
                      'lokal' => Icons.bookmark_outline,
                      'eigene' => Icons.cloud_done_outlined,
                      _ => Icons.public,
                    }, color: Theme.of(context).colorScheme.primary),
                    title: Text(e['name'] as String? ?? ''),
                    subtitle: Text(
                      '${_d(e['kcal100'])?.toStringAsFixed(0) ?? '?'} kcal je 100 g'
                      '${e['marke'] != null ? ' · ${e['marke']}' : ''}'
                      '${e['quelle'] == 'lokal' ? ' · auf diesem Gerät' : ''}',
                    ),
                    onTap: () => _portionFragen(
                      name: e['name'] as String? ?? 'Lebensmittel',
                      kcal100: _d(e['kcal100']),
                      eiweiss100: _d(e['eiweiss100']),
                      kh100: _d(e['kohlen100']),
                      fett100: _d(e['fett100']),
                      ballaststoffe100: _d(e['ballaststoffe100']),
                      zucker100: _d(e['zucker100']),
                      salz100: _d(e['salz100']),
                      standardGramm: _d(e['portionG']) ?? 100,
                      quelle: e['quelle']?.toString() ?? 'manuell',
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _suchen({int? revision}) async {
    _debounce?.cancel();
    final begriff = _suche.text.trim();
    final lauf = revision ?? ++_suchRevision;
    bool aktuell() =>
        mounted && lauf == _suchRevision && begriff == _suche.text.trim();

    if (begriff.length < 2) {
      if (mounted) {
        setState(() {
          _ergebnisse = [];
          _fehler = null;
          _laedt = false;
        });
      }
      return;
    }
    setState(() {
      _laedt = true;
      _fehler = null;
    });
    try {
      List<Food> lokaleTreffer;
      try {
        lokaleTreffer = await ref.read(dbProvider).lebensmittelSuchen(begriff);
      } catch (_) {
        if (aktuell()) {
          setState(
            () => _fehler =
                'Die lokalen Lebensmittel konnten nicht geladen werden.',
          );
        }
        return;
      }
      final lokal = lokaleTreffer.map(_foodMap).toList();
      if (!aktuell()) return;
      setState(() => _ergebnisse = lokal);
      if (!ref.read(einstellungenProvider).authModus.istKonto) return;

      try {
        final api = ref.read(apiClientProvider);
        List<Map<String, dynamic>> onlineTreffer;
        if (RegExp(r'^\d{6,14}$').hasMatch(begriff)) {
          final antwort = await api.barcode(begriff);
          final lm = antwort['lebensmittel'];
          onlineTreffer = lm is Map
              ? [
                  Map<String, dynamic>.from(lm)
                    ..['quelle'] = antwort['quelle'] ?? 'off',
                ]
              : [];
        } else {
          final antwort = await api.suche(begriff);
          final eigene = ((antwort['eigene'] as List?) ?? [])
              .map(
                (e) => Map<String, dynamic>.from(e as Map)
                  ..['quelle'] = 'eigene'
                  ..['portionG'] = e['portion_g'],
              )
              .toList();
          final off = ((antwort['off'] as List?) ?? [])
              .map(
                (e) => Map<String, dynamic>.from(e as Map)..['quelle'] = 'off',
              )
              .toList();
          onlineTreffer = [...eigene, ...off];
        }
        if (!aktuell()) return;
        setState(
          () => _ergebnisse = _ohneDuplikate([...lokal, ...onlineTreffer]),
        );
      } catch (_) {
        if (aktuell()) {
          setState(
            () => _fehler = 'Die Online-Suche ist gerade nicht verfügbar. Deine lokalen Treffer bleiben nutzbar.',
          );
        }
      }
    } finally {
      if (aktuell()) setState(() => _laedt = false);
    }
  }

  Map<String, dynamic> _foodMap(Food food) => {
    'name': food.name,
    'marke': food.marke,
    'barcode': food.barcode,
    'kcal100': food.kcal100,
    'eiweiss100': food.eiweiss100,
    'kohlen100': food.kohlen100,
    'fett100': food.fett100,
    'ballaststoffe100': food.ballaststoffe100,
    'zucker100': food.zucker100,
    'salz100': food.salz100,
    'portionG': food.portionG,
    'portionLabel': food.portionLabel,
    'quelle': 'lokal',
  };

  List<Map<String, dynamic>> _ohneDuplikate(List<Map<String, dynamic>> liste) {
    final gesehen = <String>{};
    final ergebnis = <Map<String, dynamic>>[];
    for (final eintrag in liste) {
      final barcode = eintrag['barcode']?.toString().trim() ?? '';
      final name = eintrag['name']?.toString().trim().toLowerCase() ?? '';
      final marke = eintrag['marke']?.toString().trim().toLowerCase() ?? '';
      final schluessel = barcode.isNotEmpty
          ? 'barcode:$barcode'
          : 'name:$name|$marke';
      if (gesehen.add(schluessel)) ergebnis.add(eintrag);
    }
    return ergebnis;
  }

  /* --------------------------------------------------- Gemeinsames */

  Future<bool> _portionFragen({
    required String name,
    required double? kcal100,
    double? eiweiss100,
    double? kh100,
    double? fett100,
    double? ballaststoffe100,
    double? zucker100,
    double? salz100,
    double standardGramm = 100,
    String quelle = 'manuell',
  }) async {
    final gramm = standardGramm > 0 ? standardGramm : 100.0;
    final faktor = gramm / 100;
    final initial = ErnaehrungEntwurf(
      name: name,
      gramm: gramm,
      portionAmount: gramm,
      portionUnit: 'g',
      kcal: kcal100 == null ? null : kcal100 * faktor,
      eiweiss: eiweiss100 == null ? null : eiweiss100 * faktor,
      kohlenhydrate: kh100 == null ? null : kh100 * faktor,
      fett: fett100 == null ? null : fett100 * faktor,
      ballaststoffe: ballaststoffe100 == null
          ? null
          : ballaststoffe100 * faktor,
      zucker: zucker100 == null ? null : zucker100 * faktor,
      salz: salz100 == null ? null : salz100 * faktor,
      quelle: quelle,
      kiHinweis: kcal100 == null
          ? 'Die Kalorien fehlen in der Quelle und müssen ergänzt werden.'
          : null,
    );
    final bearbeitet = await zeigeErnaehrungEntwurfDialog(context, initial);
    if (bearbeitet == null || !mounted) return false;
    await _entwurfEinfuegen(bearbeitet);
    return true;
  }

  Future<void> _manuellDialog() async {
    final eingabe = await showDialog<_ManuellEingabe>(
      context: context,
      builder: (_) => const _ManuellDialog(),
    );
    if (eingabe == null || !mounted) return;

    try {
      await ref
          .read(dbProvider)
          .lebensmittelSpeichern(
            name: eingabe.name,
            kcal100: eingabe.kcal100,
            eiweiss100: eingabe.eiweiss100,
            kohlen100: eingabe.kh100,
            fett100: eingabe.fett100,
            ballaststoffe100: eingabe.ballaststoffe100,
            zucker100: eingabe.zucker100,
            salz100: eingabe.salz100,
            portionG: eingabe.gramm,
          );
      await _eintragEinfuegen(
        name: eingabe.name,
        gramm: eingabe.gramm,
        kcal: eingabe.kcal100 * eingabe.gramm / 100,
        eiweiss: eingabe.eiweiss100 != null
            ? eingabe.eiweiss100! * eingabe.gramm / 100
            : null,
        kh: eingabe.kh100 != null ? eingabe.kh100! * eingabe.gramm / 100 : null,
        fett: eingabe.fett100 != null
            ? eingabe.fett100! * eingabe.gramm / 100
            : null,
        ballaststoffe: eingabe.ballaststoffe100 != null
            ? eingabe.ballaststoffe100! * eingabe.gramm / 100
            : null,
        zucker: eingabe.zucker100 != null
            ? eingabe.zucker100! * eingabe.gramm / 100
            : null,
        salz: eingabe.salz100 != null
            ? eingabe.salz100! * eingabe.gramm / 100
            : null,
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _fehler = 'Das Lebensmittel konnte nicht gespeichert werden.',
        );
      }
    }
  }

  Future<void> _eintragEinfuegen({
    required String name,
    required double gramm,
    required double kcal,
    double? eiweiss,
    double? kh,
    double? fett,
    double? ballaststoffe,
    double? zucker,
    double? salz,
  }) => _entwurfEinfuegen(
    ErnaehrungEntwurf(
      name: name,
      gramm: gramm,
      portionAmount: gramm,
      portionUnit: 'g',
      kcal: kcal,
      eiweiss: eiweiss,
      kohlenhydrate: kh,
      fett: fett,
      ballaststoffe: ballaststoffe,
      zucker: zucker,
      salz: salz,
    ),
  );

  Future<void> _entwurfEinfuegen(ErnaehrungEntwurf entwurf) async {
    final fehler = entwurf.validierungsFehler();
    if (fehler.isNotEmpty) {
      throw StateError('Eintrag nicht gespeichert: ${fehler.join(', ')}.');
    }
    final db = ref.read(dbProvider);
    await db
        .into(db.diaryEntries)
        .insert(
          DiaryEntriesCompanion.insert(
            clientId:
                'e-${clock.now().millisecondsSinceEpoch}-${clock.now().microsecondsSinceEpoch % 100000}',
            tagYmd: ymd(widget.datum ?? clock.now()),
            mahlzeit: widget.mahlzeit,
            name: entwurf.name,
            gramm: Value(entwurf.gramm),
            portionAmount: Value(entwurf.portionAmount),
            portionUnit: Value(entwurf.portionUnit),
            kcal: entwurf.kcal!,
            eiweiss: Value(entwurf.eiweiss),
            kohlenhydrate: Value(entwurf.kohlenhydrate),
            fett: Value(entwurf.fett),
            ballaststoffe: Value(entwurf.ballaststoffe),
            zucker: Value(entwurf.zucker),
            salz: Value(entwurf.salz),
            rezeptClientId: Value(entwurf.rezeptClientId),
            quelle: Value(entwurf.quelle),
            kiKonfidenz: Value(entwurf.kiKonfidenz),
            kiHinweis: Value(entwurf.kiHinweis),
            updatedAt: Value(clock.now()),
          ),
        );
    await pushUngesichert(ref);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Eintrag hinzugefügt.')));
      Navigator.of(context).pop(true);
    }
  }

  double? _d(Object? v) => v == null
      ? null
      : (v is num ? v.toDouble() : num.tryParse('$v')?.toDouble());
}

class _PortionDialog extends StatefulWidget {
  final String name;
  final double standardGramm;

  const _PortionDialog({required this.name, required this.standardGramm});

  @override
  State<_PortionDialog> createState() => _PortionDialogState();
}

class _PortionDialogState extends State<_PortionDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _gramm;

  @override
  void initState() {
    super.initState();
    _gramm = TextEditingController(
      text: widget.standardGramm.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _gramm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return VrtxAlertDialog(
      title: Text(widget.name),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _gramm,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Menge in Gramm'),
          validator: (wert) => _zahlValidierung(wert, positiv: true),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() == true) {
              Navigator.pop(context, _parseZahl(_gramm.text));
            }
          },
          child: const Text('Hinzufügen'),
        ),
      ],
    );
  }
}

class _ManuellEingabe {
  final String name;
  final double kcal100;
  final double gramm;
  final double? eiweiss100;
  final double? kh100;
  final double? fett100;
  final double? ballaststoffe100;
  final double? zucker100;
  final double? salz100;

  const _ManuellEingabe({
    required this.name,
    required this.kcal100,
    required this.gramm,
    required this.eiweiss100,
    required this.kh100,
    required this.fett100,
    required this.ballaststoffe100,
    required this.zucker100,
    required this.salz100,
  });
}

class _ManuellDialog extends StatefulWidget {
  const _ManuellDialog();

  @override
  State<_ManuellDialog> createState() => _ManuellDialogState();
}

class _ManuellDialogState extends State<_ManuellDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _kcal100 = TextEditingController();
  final _eiweiss = TextEditingController();
  final _kh = TextEditingController();
  final _fett = TextEditingController();
  final _ballaststoffe = TextEditingController();
  final _zucker = TextEditingController();
  final _salz = TextEditingController();
  final _gramm = TextEditingController(text: '100');

  @override
  void dispose() {
    for (final controller in [
      _name,
      _kcal100,
      _eiweiss,
      _kh,
      _fett,
      _ballaststoffe,
      _zucker,
      _salz,
      _gramm,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  TextFormField _zahlFeld(
    TextEditingController controller,
    String label, {
    bool erforderlich = false,
    bool positiv = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label),
      validator: (wert) =>
          _zahlValidierung(wert, erforderlich: erforderlich, positiv: positiv),
    );
  }

  void _speichern() {
    if (_formKey.currentState?.validate() != true) return;
    Navigator.pop(
      context,
      _ManuellEingabe(
        name: _name.text.trim(),
        kcal100: _parseZahl(_kcal100.text) ?? 0,
        gramm: _parseZahl(_gramm.text) ?? 100,
        eiweiss100: _parseZahl(_eiweiss.text),
        kh100: _parseZahl(_kh.text),
        fett100: _parseZahl(_fett.text),
        ballaststoffe100: _parseZahl(_ballaststoffe.text),
        zucker100: _parseZahl(_zucker.text),
        salz100: _parseZahl(_salz.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return VrtxAlertDialog(
      title: const Text('Lebensmittel manuell erfassen'),
      content: SizedBox(
        width: 500,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (wert) => (wert?.trim().isEmpty ?? true)
                    ? 'Bitte gib einen Namen ein.'
                    : null,
              ),
              const SizedBox(height: 12),
              _zahlFeld(_kcal100, 'Kalorien pro 100 g', erforderlich: true),
              const SizedBox(height: 12),
              _zahlFeld(
                _gramm,
                'Übliche Portion in Gramm',
                erforderlich: true,
                positiv: true,
              ),
              const SizedBox(height: 12),
              _zahlFeld(_eiweiss, 'Eiweiß in g pro 100 g'),
              const SizedBox(height: 12),
              _zahlFeld(_kh, 'Kohlenhydrate in g pro 100 g'),
              const SizedBox(height: 12),
              _zahlFeld(_fett, 'Fett in g pro 100 g'),
              const SizedBox(height: 12),
              _zahlFeld(_ballaststoffe, 'Ballaststoffe in g pro 100 g'),
              const SizedBox(height: 12),
              _zahlFeld(_zucker, 'Zucker in g pro 100 g'),
              const SizedBox(height: 12),
              _zahlFeld(_salz, 'Salz in g pro 100 g'),
              const SizedBox(height: 12),
              Text(
                'Das Lebensmittel wird auf diesem Gerät gespeichert und steht bei der nächsten Suche wieder zur Verfügung.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(onPressed: _speichern, child: const Text('Speichern')),
      ],
    );
  }
}

double? _parseZahl(String text) {
  final wert = text.trim().replaceFirst(',', '.');
  if (wert.isEmpty) return null;
  return double.tryParse(wert);
}

String? _zahlValidierung(
  String? text, {
  bool erforderlich = false,
  bool positiv = false,
}) {
  final wert = text?.trim() ?? '';
  if (wert.isEmpty) {
    return erforderlich ? 'Bitte gib einen Wert ein.' : null;
  }
  final zahl = _parseZahl(wert);
  if (zahl == null || zahl < 0 || (positiv && zahl <= 0)) {
    return positiv
        ? 'Bitte gib eine Zahl größer als 0 ein.'
        : 'Bitte gib eine gültige Zahl ein.';
  }
  return null;
}
