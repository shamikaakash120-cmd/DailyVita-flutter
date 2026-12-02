import 'package:daily_vita/core/validators/form_validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('requiredField validates non-empty input', () {
    expect(FormValidators.requiredField(null, label: 'Title'), 'Title is required');
    expect(FormValidators.requiredField('   ', label: 'Title'), 'Title is required');
    expect(FormValidators.requiredField('Cardio', label: 'Title'), isNull);
  });

  test('fullName requires at least 2 non-whitespace characters', () {
    expect(FormValidators.fullName(''), 'Full name is required');
    expect(FormValidators.fullName('A'), 'Full name must be at least 2 characters');
    expect(FormValidators.fullName('Alex'), isNull);
  });

  test('email validates standard email format', () {
    expect(FormValidators.email(''), 'Email is required');
    expect(FormValidators.email('bad-email'), 'Enter a valid email address');
    expect(FormValidators.email('user@dailyvita.app'), isNull);
  });

  test('password enforces min 8 chars and at least one number', () {
    expect(FormValidators.password(''), 'Password is required');
    expect(
      FormValidators.password('short1'),
      'Password must be at least 8 characters',
    );
    expect(
      FormValidators.password('NoNumbersHere'),
      'Password must include at least one number',
    );
    expect(FormValidators.password('StrongPass1'), isNull);
  });

  test('confirmPassword checks non-empty and equality', () {
    expect(
      FormValidators.confirmPassword('', 'StrongPass1'),
      'Please confirm your password',
    );
    expect(
      FormValidators.confirmPassword('Different1', 'StrongPass1'),
      'Passwords do not match',
    );
    expect(
      FormValidators.confirmPassword('StrongPass1', 'StrongPass1'),
      isNull,
    );
  });

  test('positiveInt and positiveDouble reject zero and negative values', () {
    expect(FormValidators.positiveInt('0', label: 'Duration'), isNotNull);
    expect(FormValidators.positiveInt('-5', label: 'Duration'), isNotNull);
    expect(FormValidators.positiveInt('30', label: 'Duration'), isNull);

    expect(FormValidators.positiveDouble('0', label: 'Sleep'), isNotNull);
    expect(FormValidators.positiveDouble('7.5', label: 'Sleep'), isNull);
  });
}
