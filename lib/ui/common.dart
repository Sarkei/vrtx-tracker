import 'package:flutter/material.dart';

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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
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
            ),
          ),
          if (trailing != null) trailing!,
        ],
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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: hintergrund,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: fehler ? scheme.error : scheme.outlineVariant,
        ),
      ),
      child: Row(
        children: [
          if (art == VrtxStatusArt.laden)
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: vordergrund,
              ),
            )
          else
            Icon(icon, color: vordergrund, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: vordergrund),
            ),
          ),
          if (aktionsText != null && onPressed != null)
            TextButton(
              onPressed: onPressed,
              style: TextButton.styleFrom(foregroundColor: vordergrund),
              child: Text(aktionsText!),
            ),
        ],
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

Future<void> vrtxDetailsAnzeigen(
  BuildContext context, {
  required String titel,
  String? untertitel,
  List<VrtxDetailEintrag> eintraege = const [],
  List<Widget> zusaetzlich = const [],
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      final textTheme = Theme.of(context).textTheme;
      return SafeArea(
        key: const Key('vrtx_detail_sheet'),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.88,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Center(
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(titel, style: textTheme.headlineSmall),
                    if (untertitel != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        untertitel,
                        style: textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    for (final eintrag in eintraege)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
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
                    if (eintraege.isNotEmpty && zusaetzlich.isNotEmpty)
                      const Divider(height: 1),
                    ...zusaetzlich,
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.tonal(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Schließen'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
