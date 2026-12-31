import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Gemeinsame Kopf- und Listenstruktur für modale Bottom Sheets.
class VrtxBottomSheet extends StatelessWidget {
  final String titel;
  final String? untertitel;
  final Widget? kopfExtra;
  final List<Widget> children;

  const VrtxBottomSheet({
    super.key,
    required this.titel,
    this.untertitel,
    this.kopfExtra,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final maxHoehe = math.max(
      0.0,
      media.size.height - media.viewInsets.bottom - 48,
    );
    return SafeArea(
      key: key,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHoehe),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titel, style: textTheme.titleLarge),
                  if (untertitel != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      untertitel!,
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (kopfExtra != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: kopfExtra!,
              ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gemeinsame Dialoghülle mit festem Titel- und Aktionsbereich.
/// Nur der Inhalt scrollt. Schmale Dialoge stapeln Aktionen vollflächig.
class VrtxAlertDialog extends StatelessWidget {
  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;

  const VrtxAlertDialog({super.key, this.title, this.content, this.actions});

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final kompakt = media.size.width < 375;
    final horizontal = kompakt ? 16.0 : 24.0;
    final vertikal = media.size.height < 500 ? 12.0 : 24.0;
    final maxBreite = math.max(
      0.0,
      media.size.width - media.viewInsets.horizontal - 2 * horizontal,
    );
    final maxHoehe = math.max(
      0.0,
      media.size.height - media.viewInsets.vertical - 2 * vertikal,
    );
    final dialogBreite = math.min(560.0, maxBreite);
    final aktionen = actions ?? const <Widget>[];

    return Dialog(
      key: key,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(
        horizontal: horizontal,
        vertical: vertikal,
      ),
      constraints: BoxConstraints(
        minWidth: dialogBreite < 560 ? dialogBreite : 280.0,
        maxWidth: dialogBreite,
        maxHeight: maxHoehe,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Semantics(
              namesRoute: true,
              container: true,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  24,
                  24,
                  content == null ? 20 : 12,
                ),
                child: DefaultTextStyle(
                  style: textTheme.titleLarge ?? const TextStyle(),
                  child: title!,
                ),
              ),
            ),
          if (content != null)
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  24,
                  title == null ? 24 : 0,
                  24,
                  aktionen.isEmpty ? 24 : 16,
                ),
                child: DefaultTextStyle(
                  style:
                      textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ) ??
                      const TextStyle(),
                  child: content!,
                ),
              ),
            ),
          if (aktionen.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(
                kompakt ? 16 : 24,
                0,
                kompakt ? 16 : 24,
                kompakt ? 16 : 24,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (kompakt) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < aktionen.length; i++) ...[
                          if (i > 0) const SizedBox(height: 8),
                          SizedBox(width: double.infinity, child: aktionen[i]),
                        ],
                      ],
                    );
                  }
                  return Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final aktion in aktionen)
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth,
                          ),
                          child: aktion,
                        ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class VrtxWortmarke extends StatelessWidget {
  final bool kompakt;
  const VrtxWortmarke({super.key, this.kompakt = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      'VRTX',
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: kompakt ? 3 : 5,
        color: scheme.onSurface,
      ),
    );
  }
}

class VrtxPage extends StatelessWidget {
  final List<Widget> children;
  final double maxBreite;
  final EdgeInsetsGeometry padding;
  final CrossAxisAlignment crossAxisAlignment;

  const VrtxPage({
    super.key,
    required this.children,
    this.maxBreite = 1180,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 32),
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final breite = (constraints.maxWidth - padding.horizontal)
            .clamp(0.0, maxBreite)
            .toDouble();
        return SingleChildScrollView(
          padding: padding,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: breite,
                maxWidth: breite,
                minHeight: (constraints.maxHeight - padding.vertical)
                    .clamp(0, double.infinity)
                    .toDouble(),
              ),
              child: Column(
                crossAxisAlignment: crossAxisAlignment,
                children: children,
              ),
            ),
          ),
        );
      },
    );
  }
}

class VrtxSeitenKopf extends StatelessWidget {
  final String titel;
  final String? beschreibung;
  final Widget? aktion;

  const VrtxSeitenKopf({
    super.key,
    required this.titel,
    this.beschreibung,
    this.aktion,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titel, style: textTheme.headlineMedium),
                if (beschreibung != null) ...[
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Text(
                      beschreibung!,
                      style: textTheme.bodyLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (aktion != null) ...[const SizedBox(width: 16), aktion!],
        ],
      ),
    );
  }
}

class VrtxAbschnitt extends StatelessWidget {
  final String titel;
  final String? beschreibung;
  final Widget? trailing;

  const VrtxAbschnitt(
    this.titel, {
    super.key,
    this.beschreibung,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 20, 0, 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final texte = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titel, style: Theme.of(context).textTheme.titleLarge),
              if (beschreibung != null) ...[
                const SizedBox(height: 4),
                Text(
                  beschreibung!,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          );
          if (trailing == null) return texte;
          if (constraints.maxWidth < 600) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                texte,
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerRight, child: trailing!),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: texte),
              const SizedBox(width: 16),
              trailing!,
            ],
          );
        },
      ),
    );
  }
}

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
