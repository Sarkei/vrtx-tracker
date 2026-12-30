import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/bildformat.dart';

void main() {
  test('JPEG, PNG und WebP werden an der Byte-Signatur erkannt', () {
    expect(mimeTypeFuerBild([0xFF, 0xD8, 0xFF, 0xE0, 0, 0]), 'image/jpeg');
    expect(
      mimeTypeFuerBild([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
      'image/png',
    );
    expect(
      mimeTypeFuerBild([
        0x52,
        0x49,
        0x46,
        0x46,
        0,
        0,
        0,
        0,
        0x57,
        0x45,
        0x42,
        0x50,
      ]),
      'image/webp',
    );
  });

  test('Kurze und unbekannte Daten werden nicht als Bild ausgegeben', () {
    expect(mimeTypeFuerBild([]), isNull);
    expect(mimeTypeFuerBild([1, 2, 3]), isNull);
    expect(mimeTypeFuerBild(List.filled(32, 0)), isNull);
  });
}
