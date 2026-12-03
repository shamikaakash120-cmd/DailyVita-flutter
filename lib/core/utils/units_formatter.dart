import 'dart:math' as math;

/// Supported display weight units. Data is always persisted in kg.
enum WeightUnit {
  kg('kg'),
  lb('lb');

  const WeightUnit(this.label);
  final String label;
}

/// Supported display distance units. Data is always persisted in km.
enum DistanceUnit {
  km('km'),
  mi('mi');

  const DistanceUnit(this.label);
  final String label;
}

/// Persisted display unit preferences.
class UnitsPreference {
  const UnitsPreference({
    this.weightUnit = WeightUnit.kg,
    this.distanceUnit = DistanceUnit.km,
  });

  final WeightUnit weightUnit;
  final DistanceUnit distanceUnit;

  UnitsPreference copyWith({
    WeightUnit? weightUnit,
    DistanceUnit? distanceUnit,
  }) {
    return UnitsPreference(
      weightUnit: weightUnit ?? this.weightUnit,
      distanceUnit: distanceUnit ?? this.distanceUnit,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is UnitsPreference &&
        other.weightUnit == weightUnit &&
        other.distanceUnit == distanceUnit;
  }

  @override
  int get hashCode => Object.hash(weightUnit, distanceUnit);
}

/// Pure conversion and formatting helpers for kg/lb and km/mi.
class UnitsFormatter {
  const UnitsFormatter._();

  static const double kgToLbFactor = 2.20462262185;
  static const double kmToMiFactor = 0.62137119224;
  static const double gToOzFactor = 0.03527396195;

  static double _round(double value, int decimals) {
    final factor = math.pow(10, decimals);
    return (value * factor).round() / factor;
  }

  static String _cleanNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.round().toString();
    }
    return value.toStringAsFixed(1);
  }

  /// Converts stored [kg] to the display [unit], rounded to 1 decimal place.
  static double kgToDisplay(double kg, WeightUnit unit) {
    if (unit == WeightUnit.kg) return _round(kg, 1);
    return _round(kg * kgToLbFactor, 1);
  }

  /// Converts a user-entered weight in [unit] back to kg for storage.
  static double displayToKg(double value, WeightUnit unit) {
    if (unit == WeightUnit.kg) return _round(value, 2);
    return _round(value / kgToLbFactor, 2);
  }

  /// Formats stored [kg] for display (e.g. `80 kg` or `176.4 lb`).
  static String formatWeight(
    double kg,
    WeightUnit unit, {
    bool includeUnit = true,
  }) {
    final converted = kgToDisplay(kg, unit);
    final numStr = _cleanNumber(converted);
    return includeUnit ? '$numStr ${unit.label}' : numStr;
  }

  /// Converts stored [km] to the display [unit], rounded to 1 decimal place.
  static double kmToDisplay(double km, DistanceUnit unit) {
    if (unit == DistanceUnit.km) return _round(km, 1);
    return _round(km * kmToMiFactor, 1);
  }

  /// Converts a user-entered distance in [unit] back to km for storage.
  static double displayToKm(double value, DistanceUnit unit) {
    if (unit == DistanceUnit.km) return _round(value, 2);
    return _round(value / kmToMiFactor, 2);
  }

  /// Formats stored [km] for display (e.g. `5 km` or `3.1 mi`).
  static String formatDistance(
    double km,
    DistanceUnit unit, {
    bool includeUnit = true,
  }) {
    final converted = kmToDisplay(km, unit);
    final numStr = _cleanNumber(converted);
    return includeUnit ? '$numStr ${unit.label}' : numStr;
  }

  /// Formats stored [km] with 1 decimal place (e.g. `5.0 km` or `3.1 mi`).
  static String formatDistanceDecimal(
    double km,
    DistanceUnit unit, {
    bool includeUnit = true,
  }) {
    final converted = kmToDisplay(km, unit);
    final numStr = converted.toStringAsFixed(1);
    return includeUnit ? '$numStr ${unit.label}' : numStr;
  }

  /// Formats pace as `M:SS /km` or `M:SS /mi`, or empty string when invalid.
  static String formatPace(
    double distanceKm,
    double durationMin,
    DistanceUnit unit,
  ) {
    if (distanceKm <= 0 || durationMin <= 0) return '';
    final displayDistance =
        unit == DistanceUnit.km ? distanceKm : distanceKm * kmToMiFactor;
    if (displayDistance <= 0) return '';
    final totalSeconds = ((durationMin * 60.0) / displayDistance).round();
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    final secsStr = secs.toString().padLeft(2, '0');
    return '$mins:$secsStr /${unit.label}';
  }

  /// Converts grams to ounces, rounded to 1 decimal place.
  static double gToOz(double grams) => _round(grams * gToOzFactor, 1);

  /// Converts ounces to grams, rounded to 1 decimal place.
  static double ozToG(double oz) => _round(oz / gToOzFactor, 1);

  /// Formats stored food [grams] for display according to [unit] (`g` or `oz`).
  static String formatFoodGrams(double grams, WeightUnit unit) {
    if (unit == WeightUnit.kg) {
      return '${_cleanNumber(_round(grams, 1))} g';
    }
    return '${_cleanNumber(gToOz(grams))} oz';
  }
}
