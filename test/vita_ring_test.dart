import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/core/widgets/vita_ring.dart';
import 'package:daily_vita/core/widgets/vita_streak_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('VitaRing renders score and exposes expected Semantics label',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: Center(
            child: VitaRing(value: 72, label: 'Good'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('72'), findsOneWidget);
    expect(find.text('Good'), findsOneWidget);
    expect(find.bySemanticsLabel('Wellness score 72 of 100'), findsOneWidget);
  });

  testWidgets('VitaRing renders at boundary values 0 and 100 without errors',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(
          body: Column(
            children: [
              VitaRing(value: 0),
              VitaRing(value: 100),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0'), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
    expect(find.bySemanticsLabel('Wellness score 0 of 100'), findsOneWidget);
    expect(find.bySemanticsLabel('Wellness score 100 of 100'), findsOneWidget);
  });

  testWidgets('VitaStreakCard displays streak count and best streak',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: VitaStreakCard(currentStreak: 5, bestStreak: 12),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('5'), findsOneWidget);
    expect(find.text('5 day streak'), findsOneWidget);
    expect(find.text('Best streak: 12 days'), findsOneWidget);
    expect(
      find.bySemanticsLabel('5 day streak, best streak 12 days'),
      findsOneWidget,
    );
  });
}
