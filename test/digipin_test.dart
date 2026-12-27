import 'package:flutter_test/flutter_test.dart';
import 'package:talkloc/digipin.dart';

void main() {
  group('Digipin', () {
    test('round-trips Rajahmundry Godavari ghat coordinates offline', () {
      const lat = 17.0005;
      const lng = 81.7799;

      final code = Digipin.encode(lat, lng);
      expect(code, isNotNull);
      expect(code!.length, 12); // XXX-XXX-XXXX
      expect(code[3], '-');
      expect(code[7], '-');

      final back = Digipin.decode(code);
      expect(back, isNotNull);
      expect(back!.lat, closeTo(lat, 0.0001));
      expect(back.lng, closeTo(lng, 0.0001));
    });

    test('accepts unhyphenated lowercase input', () {
      final code = Digipin.encode(28.6139, 77.2090, hyphenated: false);
      expect(code, isNotNull);
      final back = Digipin.decode(code!.toLowerCase());
      expect(back, isNotNull);
      expect(back!.lat, closeTo(28.6139, 0.0001));
      expect(back.lng, closeTo(77.2090, 0.0001));
    });

    test('returns null outside India bounds', () {
      expect(Digipin.encode(51.5074, -0.1278), isNull);
      expect(Digipin.decode('INVALID123'), isNull);
    });
  });
}
