# DailyVita — Testing Strategy & Report

## 1. Testing Strategy
DailyVita follows a four-tier testing pyramid aligned with its offline-first MVVM + Repository architecture:

1. **Unit Tests (`test/core/`, `test/domain/`)**
   - Pure Dart logic with zero Flutter/Firebase runtime dependencies: form validators, `ErrorMapper`, `AppLogger`, `UnitsFormatter`, `WellnessScoreService`, streak & badge evaluation, `ExerciseType` pace/speed/MET math, `MealNutritionScaler`, `GoalCalculator` (BMR/TDEE/macros/BMI), `InsightService`, `CelebrationService`, `WorkoutSessionCalculator`, and `WeeklyPlanResolver`.
2. **Data Layer Tests (`test/data/`)**
   - In-memory Drift (`NativeDatabase.memory()`) tests for DAOs, full `v1 -> v7` schema migration chain, `Drift <-> Map` round-trip & malformed-data tolerance, repository validation & transactions, and `SyncService` offline/online/backoff/session-expiry behavior using `mocktail`.
3. **Widget Tests (`test/presentation/`)**
   - Feature-by-feature UI tests using `ProviderScope` overrides and `test/helpers/test_helpers.dart` (`pumpApp` + builders) covering Auth, Dashboard, Workouts, Active Session, Routines & Weekly Plan, Nutrition, Meal Planner, Habits, Mood, Progress, Profile, Onboarding, Navigation Shell, and Accessibility (2.0x text scaling, semantics, reduced motion).
4. **Integration Tests (`integration_test/app_test.dart`)**
   - End-to-end deterministic scenarios with hand-written Firebase & connectivity fakes:
     - **Scenario A**: Offline workout add -> pending local state -> reconnect -> sync to fake Firestore.
     - **Scenario B**: Meal CRUD (create with amount, edit, delete, undo) updating Dashboard calories.
     - **Scenario C**: Auth guard redirect, login, logout preserving local Drift data.

## 2. Folder Layout
```text
test/
  helpers/        # Shared builders (makeWorkout, makeMeal, ...) and pumpApp helper
  core/           # Validators, ErrorMapper, Result, AppLogger, UnitsFormatter
  domain/         # WellnessScoreService, ExerciseType, InsightService, CelebrationService
  data/           # DAOs, Mappers, Migrations (v1 -> v7), SyncService
  presentation/   # Widget tests per feature, Navigation Shell, UX & Accessibility
integration_test/
  app_test.dart   # End-to-end offline-first, CRUD, and auth guard journeys
```

## 3. How to Run Tests
- **Static analysis**:
  ```powershell
  flutter analyze
  ```
- **Unit & widget tests**:
  ```powershell
  flutter test
  ```
- **With coverage**:
  ```powershell
  flutter test --coverage
  ```
  View per-folder coverage on Windows PowerShell:
  ```powershell
  $lines = Get-Content coverage/lcov.info
  $stats = @{}
  foreach ($line in $lines) {
    if ($line.StartsWith("SF:") -and $line.Substring(3).Replace("\", "/") -match "lib/([^/]+)/") {
      $layer = $matches[1]
      if (-not $stats.ContainsKey($layer)) { $stats[$layer] = @{ lf = 0; lh = 0 } }
    } elseif ($line.StartsWith("LF:")) { $stats[$layer].lf += [int]$line.Substring(3) }
    elseif ($line.StartsWith("LH:")) { $stats[$layer].lh += [int]$line.Substring(3) }
  }
  $stats.GetEnumerator() | Sort-Object Name | ForEach-Object {
    $pct = if ($_.Value.lf -gt 0) { [math]::Round(($_.Value.lh / $_.Value.lf) * 100, 1) } else { 0 }
    "$($_.Name): $($_.Value.lh)/$($_.Value.lf) ($pct%)"
  }
  ```
- **Integration tests on Android emulator**:
  1. Find device ID:
     ```powershell
     flutter devices
     ```
  2. Run integration test:
     ```powershell
     flutter test integration_test/app_test.dart -d <device-id>
     ```

## 4. Final Counts & Stability
- **Total automated unit + widget tests**: **209** (in `test/`) + **2** end-to-end integration scenarios (in `integration_test/app_test.dart`)
- **Pass rate**: **209 / 209 (100%)**, 0 skipped, verified across 3 consecutive runs
- **`flutter analyze`**: **0 issues**

## 5. Coverage Summary (`coverage/lcov.info`)
| Layer | Lines Hit / Total | Coverage | Notes |
| --- | --- | --- | --- |
| `domain` | 598 / 691 | **86.5%** | Pure Dart business logic |
| `core` | 873 / 1080 | **80.8%** | Validators, error mapper, units, logger |
| `app` | 129 / 168 | **76.8%** | Router & root app |
| `presentation` | 5334 / 8036 | **66.4%** | Screens, view models, widgets |
| `data` | 3975 / 9653 | **41.2%** | Includes generated `*.g.dart` Drift code |
| `providers` | 132 / 427 | **30.9%** | Riverpod wiring & Firebase instance providers |
| **Overall** | **11041 / 20055** | **55.1%** | |

*Gaps*: Generated `*.g.dart` files in `lib/data/local/` and `FirebaseAuth`/`FirebaseFirestore` live wiring in `lib/providers/` account for most uncovered lines.

## 6. Real Bugs Found & Fixed During Testing
1. **`_SevenDayStrip` 8px vertical overflow (`lib/presentation/nutrition/meal_planner_screen.dart`)**: Day pill container overflowed by 8px inside the 80px horizontal strip; increased strip height to 88px and adjusted vertical padding.
2. **Duplicate-tap meal logging (`lib/data/repositories/planned_meal_repository.dart`)**: Added `_inFlightLogIds` guard so rapid double-taps cannot log a planned meal twice before Drift stream emission.
3. **Drift `QueryStream` cleanup timers in widget tests**: Overrode `weeklySummaryProvider`, `todayPlannedMealsStreamProvider`, and `isOnlineProvider` in widget test harnesses so tests do not open real background `AppDatabase` instances.
