// Anzeige-Bausteine: Leerzustand, Statusband, Fortschritt, Kennzahl und Detailseite (aus common.dart ausgelagert, F9).
import 'package:flutter/material.dart';

import 'layout.dart';

class VrtxLeerZustand extends StatelessWidget {
  final IconData icon;
  final String titel;
  final String text;
  final String? aktionsText;
  final VoidCallback? onPressed;

  const VrtxLeerZustand({
    super.key,
    required this.icon,
    required this.titel,
    required this.text,
    this.aktionsText,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: scheme.primary),
            ),
            const SizedBox(height: 16),
            Text(titel, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
            if (aktionsText != null && onPressed != null) ...[
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  onPressed: onPressed,
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(aktionsText!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum VrtxStatusArt { info, laden, fehler, erfolg }

class VrtxStatusBand extends StatelessWidget {
  final VrtxStatusArt art;
  final String text;
  final String? aktionsText;
  final VoidCallback? onPressed;

  const VrtxStatusBand({
    super.key,
    required this.art,
    required this.text,
    this.aktionsText,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fehler = art == VrtxStatusArt.fehler;
    final erfolg = art == VrtxStatusArt.erfolg;
    final hintergrund = fehler
        ? scheme.errorContainer
        : erfolg
        ? scheme.primaryContainer
        : scheme.surfaceContainerHigh;
    final vordergrund = fehler
        ? scheme.onErrorContainer
        : erfolg
        ? scheme.onPrimaryContainer
        : scheme.onSurface;
    final icon = switch (art) {
      VrtxStatusArt.laden => Icons.sync,
      VrtxStatusArt.fehler => Icons.error_outline,
      VrtxStatusArt.erfolg => Icons.check_circle_outline,
      VrtxStatusArt.info => Icons.info_outline,
    };
    final leading = art == VrtxStatusArt.laden
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: vordergrund,
            ),
          )
        : Icon(icon, color: vordergrund, size: 22);
    final textWidget = Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: vordergrund),
    );
    final hatAktion = aktionsText != null && onPressed != null;
    final aktion = hatAktion
        ? TextButton(
            onPressed: onPressed,
            style: TextButton.styleFrom(foregroundColor: vordergrund),
            child: Text(aktionsText!),
          )
        : null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: hintergrund,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: fehler ? scheme.error : scheme.outlineVariant,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final kompakt = hatAktion && constraints.maxWidth < 420;
          if (kompakt) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    leading,
                    const SizedBox(width: 12),
                    Expanded(child: textWidget),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(width: double.infinity, child: aktion),
              ],
            );
          }
          return Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(child: textWidget),
              if (aktion != null) ...[const SizedBox(width: 8), aktion],
            ],
          );
        },
      ),
    );
  }
}

class VrtxFortschritt extends StatelessWidget {
  final int schritt;
  final int gesamt;
  final String name;

  const VrtxFortschritt({
    super.key,
    required this.schritt,
    required this.gesamt,
    required this.name,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(name, style: Theme.of(context).textTheme.labelLarge),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Schritt $schritt von $gesamt',
                textAlign: TextAlign.right,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: schritt / gesamt,
            minHeight: 6,
            backgroundColor: scheme.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }
}

class VrtxKennzahl extends StatelessWidget {
  final IconData icon;
  final String label;
  final String wert;
  final String? hint;
  final VoidCallback? onTap;

  const VrtxKennzahl({
    super.key,
    required this.icon,
    required this.label,
    required this.wert,
    this.hint,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final callback = onTap;
    final inhalt = Padding(
      padding: const EdgeInsets.all(16),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topLeft,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: scheme.primary, size: 22),
            const SizedBox(height: 12),
            Text(
              wert,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 4),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            if (hint != null)
              Text(
                hint!,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
          ],
        ),
      ),
    );
    if (callback == null) return Card(child: inhalt);
    return Semantics(
      button: true,
      label: '$label: $wert. Details öffnen',
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: callback,
          child: Stack(
            children: [
              inhalt,
              Positioned(
                top: 12,
                right: 12,
                child: Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class VrtxDetailEintrag {
  final String label;
  final String wert;

  const VrtxDetailEintrag(this.label, this.wert);
}

class VrtxDetailSeite extends StatelessWidget {
  final String titel;
  final String? untertitel;
  final List<VrtxDetailEintrag> eintraege;
  final List<Widget> zusaetzlich;

  const VrtxDetailSeite({
    super.key,
    required this.titel,
    this.untertitel,
    this.eintraege = const [],
    this.zusaetzlich = const [],
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      key: const Key('vrtx_detail_page'),
      appBar: AppBar(title: Text(titel)),
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 760,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            if (untertitel != null)
              Text(
                untertitel!,
                style: textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            if (untertitel != null) const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    for (final eintrag in eintraege)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                eintrag.label,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Flexible(
                              child: Text(
                                eintrag.wert,
                                textAlign: TextAlign.right,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (eintraege.isNotEmpty && zusaetzlich.isNotEmpty)
              const SizedBox(height: 20),
            ...zusaetzlich,
            const SizedBox(height: 24),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(
                onPressed: () => Navigator.maybePop(context),
                child: const Text('Schließen'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> vrtxDetailsAnzeigen(
  BuildContext context, {
  required String titel,
  String? untertitel,
  List<VrtxDetailEintrag> eintraege = const [],
  List<Widget> zusaetzlich = const [],
}) {
  return Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (routeContext) => VrtxDetailSeite(
        titel: titel,
        untertitel: untertitel,
        eintraege: eintraege,
        zusaetzlich: zusaetzlich,
      ),
    ),
  );
}
