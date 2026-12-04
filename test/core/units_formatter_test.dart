import 'package:daily_vita/core/utils/units_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UnitsFormatter', () {
    test('converts kg to lb and back accurately', () {
      const kg = 70.0;
      final lb = UnitsFormatter.kgToDisplay(kg, WeightUnit.lb);
      expect(lb, closeTo(154.32, 0.1));
      final roundTrip = UnitsFormatter.displayToKg(lb, WeightUnit.lb);
      expect(roundTrip, closeTo(kg, 0.05));
    });

    test('converts km to mi and formats distance', () {
      final mi = UnitsFormatter.kmToDisplay(5.0, DistanceUnit.mi);
      expect(mi, closeTo(3.1068, 0.01));
      expect(UnitsFormatter.formatDistance(5.0, DistanceUnit.km), '5 km');
      expect(UnitsFormatter.formatDistance(5.0, DistanceUnit.mi), '3.1 mi');
    });

    test('formats pace per km and per mile and guards zero distance', () {
      expect(
        UnitsFormatter.formatPace(5.0, 30.0, DistanceUnit.km),
        '6:00 /km',
      );
      expect(
        UnitsFormatter.formatPace(0.0, 30.0, DistanceUnit.km),
        '',
      );
      final milePace = UnitsFormatter.formatPace(5.0, 30.0, DistanceUnit.mi);
      expect(milePace, endsWith('/mi'));
    });

    test('formats food grams in metric and oz', () {
      expect(UnitsFormatter.formatFoodGrams(150, WeightUnit.kg), '150 g');
      expect(UnitsFormatter.formatFoodGrams(150, WeightUnit.lb), endsWith('oz'));
    });
  });
}
