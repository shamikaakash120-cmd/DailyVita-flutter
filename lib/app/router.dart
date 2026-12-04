import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../presentation/auth/login_screen.dart';
import '../presentation/auth/register_screen.dart';
import '../presentation/dashboard/dashboard_screen.dart';
import '../presentation/gallery/component_gallery_screen.dart';
import '../presentation/habits/habits_screen.dart';
import '../presentation/mood/mood_screen.dart';
import '../presentation/nutrition/meal_form_screen.dart';
import '../presentation/nutrition/meal_planner_screen.dart';
import '../presentation/nutrition/nutrition_screen.dart';
import '../presentation/onboarding/onboarding_screen.dart';
import '../presentation/profile/profile_screen.dart';
import '../presentation/profile/profile_view_model.dart';
import '../presentation/progress/progress_screen.dart';
import '../presentation/progress/weekly_summary_screen.dart';
import '../presentation/shell/auth_splash_screen.dart';
import '../presentation/shell/main_shell.dart';
import '../presentation/shell/not_found_screen.dart';
import '../presentation/workouts/weekly_plan_screen.dart';
import '../presentation/workouts/workout_form_screen.dart';
import '../presentation/workouts/workout_session_screen.dart';
import '../presentation/workouts/workouts_screen.dart';
import '../providers/app_providers.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _homeBranchKey = GlobalKey<NavigatorState>();
final _trainBranchKey = GlobalKey<NavigatorState>();
final _foodBranchKey = GlobalKey<NavigatorState>();
final _habitsBranchKey = GlobalKey<NavigatorState>();
final _progressBranchKey = GlobalKey<NavigatorState>();

class _AuthRouterRefresh extends ChangeNotifier {
  _AuthRouterRefresh(Ref ref) {
    ref.listen<AsyncValue<Object?>>(
      authStateProvider,
      (_, _) => notifyListeners(),
    );
    ref.listen<AsyncValue<Object?>>(
      profileGoalsProvider,
      (_, _) => notifyListeners(),
    );
  }
}

CustomTransitionPage<void> _fadePage({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 180),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(opacity: animation, child: child);
    },
  );
}

CustomTransitionPage<void> _slideUpPage({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.10),
          end: Offset.zero,
        ).animate(curved),
        child: FadeTransition(opacity: curved, child: child),
      );
    },
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshListenable = _AuthRouterRefresh(ref);
  ref.onDispose(refreshListenable.dispose);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/home',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final authAsync = ref.read(authStateProvider);
      final location = state.matchedLocation;

      if (authAsync.isLoading) {
        return location == '/splash' ? null : '/splash';
      }

      final isSignedIn = authAsync.value != null;
      final isAuthRoute = location == '/login' || location == '/register';

      if (!isSignedIn && !isAuthRoute) {
        return '/login';
      }
      if (isSignedIn) {
        final goalsAsync = ref.read(profileGoalsProvider);
        if (goalsAsync.isLoading) {
          return (isAuthRoute || location == '/splash') ? '/splash' : null;
        }
        final onboardingDone = goalsAsync.value?.onboardingDone ?? false;
        if (!onboardingDone && location != '/onboarding') {
          return '/onboarding';
        }
        if (isAuthRoute || location == '/splash') {
          return onboardingDone ? '/home' : '/onboarding';
        }
      }
      return null;
    },
    errorBuilder: (context, state) =>
        NotFoundScreen(location: state.uri.toString()),
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const AuthSplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _fadePage(
          state: state,
          child: OnboardingScreen(
            isRecalculate: state.extra == true,
          ),
        ),
      ),
      GoRoute(
        path: '/profile',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: const ProfileScreen(),
        ),
      ),
      GoRoute(
        path: '/workouts/new',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: const WorkoutFormScreen(),
        ),
      ),
      GoRoute(
        path: '/workouts/:id/edit',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: WorkoutFormScreen(workoutId: state.pathParameters['id']),
        ),
      ),
      GoRoute(
        path: '/meals/new',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: MealFormScreen(
            initialDate: state.extra as DateTime?,
          ),
        ),
      ),
      GoRoute(
        path: '/meals/:id/edit',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: MealFormScreen(mealId: state.pathParameters['id']),
        ),
      ),
      GoRoute(
        path: '/food/plan',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: const MealPlannerScreen(),
        ),
      ),
      GoRoute(
        path: '/food/plan/new',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: MealFormScreen(
            isPlanMode: true,
            initialDate: state.extra as DateTime?,
          ),
        ),
      ),
      GoRoute(
        path: '/food/plan/:id/edit',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: MealFormScreen(
            isPlanMode: true,
            mealId: state.pathParameters['id'],
          ),
        ),
      ),
      GoRoute(
        path: '/mood',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: const MoodScreen(),
        ),
      ),
      GoRoute(
        path: '/gallery',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: const ComponentGalleryScreen(),
        ),
      ),
      GoRoute(
        path: '/weekly-summary',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: const WeeklySummaryScreen(),
        ),
      ),
      GoRoute(
        path: '/workouts/plan',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: const WeeklyPlanScreen(),
        ),
      ),
      GoRoute(
        path: '/workouts/:id/session',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: WorkoutSessionScreen(
            workoutId: state.pathParameters['id']!,
          ),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            navigatorKey: _homeBranchKey,
            routes: [
              GoRoute(
                path: '/home',
                pageBuilder: (context, state) => _fadePage(
                  state: state,
                  child: const DashboardScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _trainBranchKey,
            routes: [
              GoRoute(
                path: '/train',
                pageBuilder: (context, state) => _fadePage(
                  state: state,
                  child: const WorkoutsScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _foodBranchKey,
            routes: [
              GoRoute(
                path: '/food',
                pageBuilder: (context, state) => _fadePage(
                  state: state,
                  child: const NutritionScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _habitsBranchKey,
            routes: [
              GoRoute(
                path: '/habits',
                pageBuilder: (context, state) => _fadePage(
                  state: state,
                  child: const HabitsScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _progressBranchKey,
            routes: [
              GoRoute(
                path: '/progress',
                pageBuilder: (context, state) => _fadePage(
                  state: state,
                  child: const ProgressScreen(),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
