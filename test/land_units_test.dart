import 'package:flutter_test/flutter_test.dart';
import 'package:agrovercity_mobile/utils/land_units.dart';

void main() {
  group('LandUnit conversion', () {
    test('acres round-trips', () {
      expect(LandUnit.acre.acresPerUnit, 1);
      expect(LandUnit.acre.toAcres(2.5), 2.5);
      expect(LandUnit.acre.fromAcres(2.5), 2.5);
    });

    test('guntha: 40 guntha = 1 acre', () {
      expect(LandUnit.guntha.toAcres(40), closeTo(1.0, 1e-9));
      expect(LandUnit.guntha.toAcres(80), closeTo(2.0, 1e-9));
      expect(LandUnit.guntha.fromAcres(2), closeTo(80.0, 1e-9));
      expect(LandUnit.guntha.fromAcres(0.025), closeTo(1.0, 1e-6));
    });

    test('bigha: 1 bigha = 0.625 acre', () {
      expect(LandUnit.bigha.toAcres(1), closeTo(0.625, 1e-9));
      expect(LandUnit.bigha.toAcres(2), closeTo(1.25, 1e-9));
      expect(LandUnit.bigha.fromAcres(0.625), closeTo(1.0, 1e-9));
      expect(LandUnit.bigha.fromAcres(2.5), closeTo(4.0, 1e-9));
    });

    test('round-trip through acres preserves the entered value', () {
      for (final unit in LandUnit.values) {
        final acres = unit.toAcres(6);
        expect(unit.fromAcres(acres), closeTo(6.0, 1e-9));
      }
    });
  });

  group('landUnitFromKey', () {
    test('parses stored keys', () {
      expect(landUnitFromKey('acre'), LandUnit.acre);
      expect(landUnitFromKey('guntha'), LandUnit.guntha);
      expect(landUnitFromKey('bigha'), LandUnit.bigha);
    });

    test('falls back to acres for unknown or missing keys', () {
      expect(landUnitFromKey(null), LandUnit.acre);
      expect(landUnitFromKey('hectare'), LandUnit.acre);
    });
  });

  group('formatLandValue', () {
    test('trims trailing zeros without breaking decimals', () {
      expect(formatLandValue(80), '80');
      expect(formatLandValue(1.5), '1.5');
      expect(formatLandValue(0.05), '0.05');
      expect(formatLandValue(100), '100');
    });
  });

  group('labelFor', () {
    test('follows the selected language', () {
      expect(LandUnit.acre.labelFor('en'), 'Acres');
      expect(LandUnit.guntha.labelFor('en'), 'Guntha');
      expect(LandUnit.bigha.labelFor('en'), 'Bigha');
      expect(LandUnit.acre.labelFor('mr'), 'एकर');
      expect(LandUnit.guntha.labelFor('mr'), 'गुंठा');
      expect(LandUnit.bigha.labelFor('mr'), 'बीघा');
      expect(LandUnit.acre.labelFor('hi'), 'एकड़');
      expect(LandUnit.guntha.labelFor('hi'), 'गुंठा');
      expect(LandUnit.bigha.labelFor('hi'), 'बीघा');
    });

    test('falls back to English for unknown languages', () {
      expect(LandUnit.guntha.labelFor('ta'), 'Guntha');
      expect(LandUnit.guntha.labelFor(''), 'Guntha');
    });
  });
}
