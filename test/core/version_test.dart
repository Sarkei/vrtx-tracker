import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/version.dart';

void main() {
  test('sichtbare App-Version entspricht der pubspec', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final treffer = RegExp(
      r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+',
      multiLine: true,
    ).firstMatch(pubspec);

    expect(treffer, isNotNull, reason: 'Version in pubspec.yaml fehlt');
    expect(vrtxVersion, treffer!.group(1));
  });
}
