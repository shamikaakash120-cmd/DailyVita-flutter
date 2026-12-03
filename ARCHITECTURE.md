# DailyVita Architecture

DailyVita follows a **clean layered MVVM** architecture with the **Repository pattern** and an **offline-first** data strategy.

## Layers

1. **Presentation (`lib/presentation/`, `lib/app/`)**:
   - Flutter widgets, screens, and GoRouter navigation.
   - Observes Riverpod providers and renders loading, empty, error, and data states.
   - Contains no direct database or network calls.
2. **Providers / ViewModels (`lib/providers/`)**:
   - Riverpod `Provider` and `Notifier` instances that expose reactive state to the UI and coordinate user actions with repositories and domain services.
3. **Domain (`lib/domain/`)**:
   - Pure Dart entities and business logic services (such as `WellnessScoreService`) with zero Flutter or database dependencies.
4. **Data (`lib/data/`)**:
   - **Local (`data/local/`)**: Drift SQLite database (`AppDatabase`), tables, and DAOs. This is the single source of truth for the UI.
   - **Remote (`data/remote/`)**: Cloud Firestore sources for cloud backup and multi-device sync.
   - **Repositories (`data/repositories/`)**: Expose Drift streams to ViewModels and commit writes locally first with `syncStatus = 'pending'`, `updatedAt`, and soft deletes (`isDeleted = true`).
   - **Sync (`data/sync/`)**: `SyncService` checks connectivity and pushes pending records to Firestore using last-write-wins (`updatedAt`).

## Offline-First Data Flow

```text
+-------------------------------------------------------------------+
|                        Presentation (UI)                          |
|   Dashboard | Workouts | Nutrition | Habits | Mood | Progress     |
+---------------------------------+---------------------------------+
                                  | watches / dispatches actions
                                  v
+-------------------------------------------------------------------+
|                   Riverpod Providers / Notifiers                  |
+----------------+---------------------------------+----------------+
                 | reads/writes                    | pure logic
                 v                                 v
+---------------------------------+   +-----------------------------+
|          Repositories           |   |      Domain Services        |
|  (WorkoutRepository, etc.)      |   |  (WellnessScoreService)     |
+--------+---------------+--------+   +-----------------------------+
         |               |
         | stream reads  | local writes (syncStatus = pending,
         v               |               updatedAt, isDeleted)
+---------------------------------+
|      Drift Local SQLite DB      |  <-- Single source of truth for UI
+----------------+----------------+
                 |
                 | SyncService (when online, last-write-wins)
                 v
+---------------------------------+
|      Cloud Firestore Remote     |
+---------------------------------+
```

## Exercise Types & Schema v2 Notes
- **`ExerciseType` (`lib/domain/exercise_type.dart`)**: Each `WorkoutExercise` carries `exerciseType` (`strength`, `bodyweight`, `distance`, or `timed`), defaulting to `strength` for backward compatibility with v1 rows and legacy Firestore documents.
- **Storage choices in `WorkoutExercises`**:
  - `sets` and `reps` remain non-nullable integers defaulting to `0` when unused by `distance` or `timed` exercises (avoiding null checks across legacy queries while `0` safely indicates unused).
  - Type-specific columns (`distanceKm`, `durationMin`, `holdSeconds`, `addedWeightKg`) are nullable `real`/`int` columns added in Drift `schemaVersion = 2`.
- **`UserGoals.bodyWeightKg`**: Optional nullable `real` column added in `schemaVersion = 2` for optional MET-based workout calorie estimates.
