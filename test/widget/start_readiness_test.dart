import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/core/makro.dart';
import '../../lib/data/db.dart' hide Einstellungen;
import '../../lib/l10n/app_localizations.dart';
import '../../lib/state/app_state.dart';
import '../../lib/state/settings.dart';
import '../../lib/ui/start/start_screen.dart';

void main() {
  testWidgets('Start zeigt automatische Readiness ohne manuellen Eintrag', (
    tester,
  ) async {
    await _pumpStart(
      tester,
      const _HealthDayFake(
        readiness: 77,
        readinessLevel: 'Gut erholt',
        schlafScore: 79,
      ),
    );

    final karte = find.byKey(const Key('start_readiness_karte'));
    expect(karte, findsOneWidget);
    expect(
      find.descendant(of: karte, matching: find.text('77 / 100')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: karte, matching: find.text('Gut erholt')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: karte,
        matching: find.textContaining('Erfassen'),
      ),
      findsNothing,
    );
    expect(find.text('Tagesform erfassen'), findsNothing);
  });

  testWidgets('Start-Ring zeigt Blockwert statt Zielbudget', (tester) async {
    await _pumpStart(
      tester,
      const _HealthDayFake(kcalGesamt: 1800),
    );

    final ring = find.byKey(const Key('kalorien_ring_karte'));
    expect(ring, findsOneWidget);
    expect(
      find.descendant(
        of: ring,
        matching: find.byKey(const Key('kalorien_ring_gesamt')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: ring, matching: find.text('1.800')),
      findsOneWidget,
    );

    final text = tester
        .widgetList<Text>(find.descendant(of: ring, matching: find.byType(Text)))
        .map((widget) => widget.data ?? '')
        .join('\n');
    expect(text, isNot(contains('2.820')));
    expect(text, isNot(contains('2820')));
  });
}

Future<void> _pumpStart(WidgetTester tester, HealthDay tag) async {
  await withClock(Clock.fixed(DateTime(2027, 1, 2, 12)), () async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          einstellungenProvider.overrideWith(
            () => _EinstellungenNotifierFake(),
          ),
          gesundheitHeuteProvider.overrideWith(
            (ref) => Future<HealthDay?>.value(tag),
          ),
          plaeneProvider.overrideWith(
            (ref) => Stream.value(const <PlanMitTagen>[]),
          ),
          tagebuchProvider('2027-01-02').overrideWith(
            (ref) => Stream.value(const <DiaryEntry>[]),
          ),
          koerperProvider.overrideWith(
            (ref) => Stream<KoerperLog?>.value(null),
          ),
          cardioVerlaufProvider.overrideWith(
            (ref) => Stream.value(const <CardioActivity>[]),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const StartScreen(),
        ),
      ),
    );
    await tester.pump();
  });
}

class _EinstellungenNotifierFake extends EinstellungenNotifier {
  @override
  Einstellungen build() => const _EinstellungenFake();
}

class _HealthDayFake implements HealthDay {
  @override
  final int? readiness;
  @override
  final String? readinessLevel;
  @override
  final int? schlafScore;
  @override
  final int? kcalGesamt;

  const _HealthDayFake({
    this.readiness,
    this.readinessLevel,
    this.schlafScore,
    this.kcalGesamt,
  });

  @override
  int? get kcalAktiv => null;
  @override
  int? get kcalRuhe => null;
  @override
  int? get schritte => null;
  @override
  int? get bbMax => null;
  @override
  int? get stressAvg => null;
  @override
  int? get schlafDauerS => null;
  @override
  int? get hfRuhe => null;
  @override
  double? get hrv => null;
  @override
  String? get syncStatusJson => null;
  @override
  String? get datenBis => null;
  @override
  DateTime get aktualisiert => DateTime(2027, 1, 2, 12);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _EinstellungenFake implements Einstellungen {
  const _EinstellungenFake();

  @override
  String get displayName => 'Test';
  @override
  int get kalorienZiel => 2820;
  @override
  double get gewichtKg => 80;
  @override
  MakroStyle get makroStyle => MakroStyle.standard;
  @override
  bool get garminVerbunden => false;
  @override
  String get serverUrl => '';
  @override
  String get token => '';
  @override
  String get garminEmail => '';
  @override
  AuthModus get authModus => AuthModus.unbestimmt;
  @override
  String get ziel => '';

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
