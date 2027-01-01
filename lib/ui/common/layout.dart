// Seiten-Gerüst: Wortmarke, Seitencontainer, Kopf- und Abschnitts-Widgets (aus common.dart ausgelagert, F9).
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
