import 'dart:async';

import 'package:daily_vita/core/errors/app_exception.dart';
import 'package:daily_vita/core/errors/result.dart';
import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/data/repositories/auth_repository.dart';
import 'package:daily_vita/presentation/auth/login_screen.dart';
import 'package:daily_vita/presentation/auth/register_screen.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockUser extends Mock implements User {}

void main() {
  late MockAuthRepository mockAuthRepo;

  setUp(() {
    mockAuthRepo = MockAuthRepository();
    when(() => mockAuthRepo.authStateChanges)
        .thenAnswer((_) => const Stream.empty());
  });

  Widget wrapScreen(Widget child) {
    return ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(mockAuthRepo),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: child,
      ),
    );
  }

  testWidgets('Login shows "Enter a valid email address" for a bad email',
      (tester) async {
    await tester.pumpWidget(wrapScreen(const LoginScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'not-an-email',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'StrongPass1',
    );

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address'), findsOneWidget);
    verifyNever(
      () => mockAuthRepo.login(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );
  });

  testWidgets('Register shows "Passwords do not match" for a mismatch',
      (tester) async {
    await tester.pumpWidget(wrapScreen(const RegisterScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'Alex Morgan');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'alex@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'StrongPass1');
    await tester.enterText(find.byType(TextFormField).at(3), 'Mismatch99');

    await tester.ensureVisible(find.text('Register'));
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();

    expect(find.text('Passwords do not match'), findsOneWidget);
    verifyNever(
      () => mockAuthRepo.register(
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );
  });

  testWidgets('Register button is disabled while loading', (tester) async {
    final completer = Completer<Result<User>>();
    when(
      () => mockAuthRepo.register(
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) => completer.future);

    await tester.pumpWidget(wrapScreen(const RegisterScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'Alex Morgan');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'alex@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'StrongPass1');
    await tester.enterText(find.byType(TextFormField).at(3), 'StrongPass1');

    final registerFinder = find.widgetWithText(ElevatedButton, 'Register');
    await tester.ensureVisible(registerFinder);
    await tester.tap(registerFinder);
    await tester.pump();

    final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(button.onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    completer.complete(Success(MockUser()));
    await tester.pumpAndSettle();
  });

  testWidgets('Login displays friendly server error message in SnackBar',
      (tester) async {
    when(
      () => mockAuthRepo.login(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer(
      (_) async => const Failure(
        AuthException('Invalid email or password. Please check and try again.'),
      ),
    );

    await tester.pumpWidget(wrapScreen(const LoginScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'alex@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'StrongPass1');

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();

    expect(
      find.text('Invalid email or password. Please check and try again.'),
      findsOneWidget,
    );
  });
}
