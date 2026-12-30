import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/common.dart';
import 'package:vrtx_tracker/ui/einstellungen/einstellungen_screen.dart';

import '../../test/widget/test_harness.dart';

const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'onboarding_version': 1,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
};
final _konto = {
  ..._lokal,
  'auth_mode': 'passwort',
  'token': 'visual-token',
  'email': 'tim@example.org',
  'server_url': 'https://vrtx.example.org',
  'garmin_verbunden': true,
  'garmin_email': 'tim.garmin@example.org',
};

AppDb _db() => AppDb(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  required AppDb db,
  required ApiClient api,
  required int breite,
  required bool dunkel,
  Map<String, Object> einstellungen = _lokal,
}) async {
  await pumpMitEinstellungen(
    tester,
    home,
    einstellungen: einstellungen,
    overrides: [
      dbProvider.overrideWithValue(db),
      apiClientProvider.overrideWithValue(api),
    ],
    dunkel: dunkel,
    groesse: Size(breite.toDouble(), breite == 375 ? 812 : 800),
  );
}

Future<void> _bild(WidgetTester tester, Finder finder, String name) async {
  expect(tester.takeException(), isNull);
  await expectLater(finder, matchesGoldenFile('goldens/' + name + '.png'));
}

Future<void> _ende(WidgetTester tester, ApiClient api) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
  api.dispose();
}

Widget _dialogStart(Widget inhalt, String titel, List<Widget> aktionen) {
  return Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: FilledButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => VrtxAlertDialog(
              title: Text(titel),
              content: inhalt,
              actions: aktionen,
            ),
          ),
          child: const Text('Dialog öffnen'),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('IBMPlexSans');
    for (final datei in [
      'IBMPlexSans-Regular.ttf',
      'IBMPlexSans-Medium.ttf',
      'IBMPlexSans-SemiBold.ttf',
      'IBMPlexSans-Bold.ttf',
    ]) {
      loader.addFont(rootBundle.load('assets/fonts/$datei'));
    }
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  for (final variante in ['langtext', 'formular', 'lange_aktionen']) {
    for (final breite in [320, 375]) {
      for (final dunkel in [false, true]) {
        final theme = dunkel ? 'dunkel' : 'hell';
        testWidgets(
          'dialog_' + variante + '_' + breite.toString() + '_' + theme,
          (tester) async {
            final db = _db();
            addTearDown(db.close);
            final api = mockApi([], <http.Request>[]);
            final aktionen = variante == 'lange_aktionen'
                ? [
                    TextButton(
                      onPressed: () {},
                      child: const Text('Abbrechen und Änderungen verwerfen'),
                    ),
                    FilledButton(
                      onPressed: () {},
                      child: const Text('Änderungen endgültig speichern'),
                    ),
                  ]
                : [
                    TextButton(
                      onPressed: () {},
                      child: const Text('Abbrechen'),
                    ),
                    FilledButton(
                      onPressed: () {},
                      child: const Text('Speichern'),
                    ),
                  ];
            final inhalt = variante == 'langtext'
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < 24; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Erläuternde Zeile $i mit ausreichend langem Text für den Umbruch.',
                          ),
                        ),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const TextField(
                        decoration: InputDecoration(labelText: 'Name'),
                      ),
                      const SizedBox(height: 12),
                      const TextField(
                        decoration: InputDecoration(labelText: 'Zielwert'),
                      ),
                      const SizedBox(height: 12),
                      const TextField(
                        decoration: InputDecoration(labelText: 'Notiz'),
                        maxLines: 3,
                      ),
                    ],
                  );
            await _pump(
              tester,
              _dialogStart(
                inhalt,
                variante == 'langtext'
                    ? 'Ausführlicher Dialog mit einem langen Titel'
                    : 'Formular im Dialog',
                aktionen,
              ),
              db: db,
              api: api,
              breite: breite,
              dunkel: dunkel,
            );
            await tester.tap(find.text('Dialog öffnen'));
            await tester.pumpAndSettle();
            final name =
                'dialog_' + variante + '_' + breite.toString() + '_' + theme;
            await _bild(tester, find.byType(Dialog), name);
            if (variante == 'langtext') {
              final scroll = find.descendant(
                of: find.byType(VrtxAlertDialog),
                matching: find.byType(SingleChildScrollView),
              );
              expect(scroll, findsOneWidget);
              await tester.drag(scroll, const Offset(0, -5000));
              await tester.pumpAndSettle();
              await _bild(tester, find.byType(Dialog), name + '_ende');
            }
            await _ende(tester, api);
          },
        );
      }
    }
  }

  for (final breite in [320, 375]) {
    for (final dunkel in [false, true]) {
      final theme = dunkel ? 'dunkel' : 'hell';
      testWidgets('statusband_' + breite.toString() + '_' + theme, (
        tester,
      ) async {
        final db = _db();
        addTearDown(db.close);
        final api = mockApi([], <http.Request>[]);
        await _pump(
          tester,
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: VrtxStatusBand(
                art: VrtxStatusArt.fehler,
                text: 'Die Synchronisation wurde unterbrochen. Deine lokalen Änderungen bleiben erhalten und können erneut übertragen werden.',
                aktionsText: 'Erneut versuchen',
                onPressed: () {},
              ),
            ),
          ),
          db: db,
          api: api,
          breite: breite,
          dunkel: dunkel,
        );
        await _bild(
          tester,
          find.byType(VrtxStatusBand),
          'statusband_' + breite.toString() + '_' + theme,
        );
        await _ende(tester, api);
      });

      testWidgets('bottomsheet_' + breite.toString() + '_' + theme, (
        tester,
      ) async {
        final db = _db();
        addTearDown(db.close);
        final api = mockApi([], <http.Request>[]);
        await _pump(
          tester,
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    builder: (_) => VrtxBottomSheet(
                      titel: 'Erfassungsart wählen',
                      untertitel: 'Wähle eine Möglichkeit, um deinen Eintrag hinzuzufügen.',
                      children: [
                        for (var i = 0; i < 16; i++)
                          ListTile(
                            leading: const Icon(Icons.restaurant_outlined),
                            title: Text('Mahlzeit oder Lebensmittel $i'),
                            subtitle: const Text('Zusätzliche Beschreibung'),
                            onTap: () {},
                          ),
                      ],
                    ),
                  ),
                  child: const Text('Sheet öffnen'),
                ),
              ),
            ),
          ),
          db: db,
          api: api,
          breite: breite,
          dunkel: dunkel,
        );
        await tester.tap(find.text('Sheet öffnen'));
        await tester.pumpAndSettle();
        final name = 'bottomsheet_' + breite.toString() + '_' + theme;
        await _bild(tester, find.byType(VrtxBottomSheet), name);
        final scroll = find.descendant(
          of: find.byType(VrtxBottomSheet),
          matching: find.byType(SingleChildScrollView),
        );
        await tester.drag(scroll, const Offset(0, -5000));
        await tester.pumpAndSettle();
        await _bild(tester, find.byType(VrtxBottomSheet), name + '_ende');
        await _ende(tester, api);
      });
    }
  }

  for (final variante in [
    'konto_hinzufuegen',
    'abmelden',
    'server_wechseln',
    'garmin_trennen',
  ]) {
    for (final breite in [320, 375]) {
      for (final dunkel in [false, true]) {
        final theme = dunkel ? 'dunkel' : 'hell';
        testWidgets(
          'einstellungen_dialog_' +
              variante +
              '_' +
              breite.toString() +
              '_' +
              theme,
          (tester) async {
            final db = _db();
            addTearDown(db.close);
            final api = mockApi([], <http.Request>[]);
            final konto =
                variante == 'server_wechseln' || variante == 'garmin_trennen';
            await _pump(
              tester,
              const EinstellungenScreen(),
              db: db,
              api: api,
              breite: breite,
              dunkel: dunkel,
              einstellungen: konto ? _konto : _lokal,
            );
            final gruppe = variante == 'garmin_trennen'
                ? 'garmin'
                : variante == 'abmelden'
                ? 'sitzung'
                : 'konto';
            final kachel = find.byKey(Key('einstellungen_gruppe_' + gruppe));
            await tester.ensureVisible(kachel);
            await tester.tap(kachel);
            await tester.pumpAndSettle();
            final ausloeser = switch (variante) {
              'konto_hinzufuegen' => find.text('Konto hinzufügen'),
              'abmelden' => find.text('Lokales Profil verlassen'),
              'server_wechseln' => find.text('Server wechseln'),
              _ => find.text('Garmin trennen'),
            };
            await tester.ensureVisible(ausloeser);
            await tester.tap(ausloeser);
            await tester.pumpAndSettle();
            expect(find.byType(VrtxAlertDialog), findsOneWidget);
            await _bild(
              tester,
              find.byType(Dialog),
              'einstellungen_dialog_' +
                  variante +
                  '_' +
                  breite.toString() +
                  '_' +
                  theme,
            );
            await _ende(tester, api);
          },
        );
      }
    }
  }
}
