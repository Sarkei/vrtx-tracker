import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vrtx_tracker/core/akzent.dart';
import 'package:vrtx_tracker/core/theme.dart';
import 'package:vrtx_tracker/l10n/app_localizations.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/state/settings.dart';

const MethodChannel secureChannel = MethodChannel(
  'plugins.it_nomads.com/flutter_secure_storage',
);

void mockSecureStorage(Map<String, String> speicher) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(secureChannel, (call) async {
        final argumente = call.arguments as Map<Object?, Object?>? ?? {};
        final schluessel = argumente['key'] as String?;
        switch (call.method) {
          case 'read':
            return schluessel == null ? null : speicher[schluessel];
          case 'write':
            speicher[schluessel!] = argumente['value'] as String;
            return null;
          case 'delete':
            if (schluessel != null) speicher.remove(schluessel);
            return null;
          case 'deleteAll':
            speicher.clear();
            return null;
          default:
            return null;
        }
      });
  addTearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, null),
  );
}

ApiClient mockApi(
  List<Map<String, dynamic>> antworten,
  List<http.Request> anfragen, {
  int status = 200,
}) {
  return ApiClient(
    client: MockClient((request) async {
      anfragen.add(request);
      final antwort = antworten.isEmpty
          ? <String, dynamic>{}
          : antworten.removeAt(0);
      return http.Response(jsonEncode(antwort), status);
    }),
  );
}

Future<void> pumpMitEinstellungen(
  WidgetTester tester,
  Widget home, {
  Map<String, Object> einstellungen = const {},
  List<Override> overrides = const [],
  bool dunkel = false,
  Size? groesse,
  bool settle = true,
  bool debugBanner = true,
}) async {
  SharedPreferences.setMockInitialValues({
    'settings_version': 2,
    ...einstellungen,
  });
  mockSecureStorage({});
  if (groesse != null) {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = groesse;
    addTearDown(tester.view.reset);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: Consumer(
        builder: (context, ref, _) {
          final e = ref.watch(einstellungenProvider);
          final akzent = VrtxAkzent.ausSchluessel(e.akzent) ?? VrtxAkzent.gruen;
          return MaterialApp(
            // Tests laufen bewusst auf Deutsch: Die migrierten Strings
            // (C10) kommen aus AppLocalizations, die Bestandstexte in den
            // Assertions sind deutsch. Ohne festes Locale wuerde die
            // Testumgebung auf en_US aufloesen.
            locale: const Locale('de'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('de'), Locale('en')],
            theme: vrtxThemeLight(akzent),
            darkTheme: vrtxThemeDark(akzent),
            themeMode: dunkel ? ThemeMode.dark : ThemeMode.light,
            debugShowCheckedModeBanner: debugBanner,
            home: e.initialisiert ? home : const SizedBox.shrink(),
          );
        },
      ),
    ),
  );
  await tester.pump();
  if (settle) await tester.pumpAndSettle();
}

ProviderContainer containerVon(WidgetTester tester) {
  final context = tester.element(find.byType(Scaffold).first);
  return ProviderScope.containerOf(context);
}
