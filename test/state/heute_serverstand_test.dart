import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';

import '../widget/test_harness.dart';

class FakeApiClient extends ApiClient {
  Object? fehler;
  Map<String, dynamic> antwort = const {'tag': null, 'schlaf': null};

  FakeApiClient() {
    konfiguriere(url: 'https://test.invalid', token: 't');
  }

  @override
  Future<Map<String, dynamic>> garminTag(String datum) async {
    final f = fehler;
    if (f != null) throw f;
    return antwort;
  }
}

void main() {
  late AppDb db;
  late FakeApiClient fakeApi;
  late WidgetRef refErfasst;

  Future<void> aufbau(WidgetTester tester) async {
    db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpMitEinstellungen(
      tester,
      Consumer(
        builder: (context, ref, _) {
          refErfasst = ref;
          ref.watch(gesundheitHeuteProvider);
          return const SizedBox.shrink();
        },
      ),
      einstellungen: const {
        'auth_mode': 'konto',
        'onboarding_completed': true,
        'garmin_verbunden': true,
      },
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(fakeApi),
      ],
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Fehler setzt nur den Heute-State', (tester) async {
    fakeApi = FakeApiClient();
    fakeApi.fehler = const ApiException('Server nicht erreichbar.', 0);

    await aufbau(tester);

    final heuteFehler = refErfasst.read(heuteServerFehlerProvider);
    expect(heuteFehler, isNotNull);
    expect(heuteFehler, contains('Server nicht erreichbar'));
    expect(refErfasst.read(garminFehlerProvider), isNull);
  });

  testWidgets('Erfolg danach löscht den Heute-State', (tester) async {
    fakeApi = FakeApiClient();
    fakeApi.fehler = const ApiException('Server nicht erreichbar.', 0);
    await aufbau(tester);
    expect(refErfasst.read(heuteServerFehlerProvider), isNotNull);

    fakeApi.fehler = null;
    refErfasst.invalidate(gesundheitHeuteProvider);
    await tester.pump();
    await tester.pumpAndSettle();

    expect(refErfasst.read(heuteServerFehlerProvider), isNull);
    expect(refErfasst.read(garminFehlerProvider), isNull);
  });
}
