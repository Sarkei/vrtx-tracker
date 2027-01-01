// Gemeinsame Dialog- und Bottom-Sheet-Hüllen (aus common.dart ausgelagert, F9).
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
