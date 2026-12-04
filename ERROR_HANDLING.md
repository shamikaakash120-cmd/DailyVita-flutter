# DailyVita — Error Handling & Robustness Architecture

## 1. Failure Hierarchy (`lib/core/errors/app_exception.dart`)
All errors across repositories, services, and sync are represented by a single sealed `AppException` (`AppFailure`) hierarchy. Every failure carries:
- `message`: short, user-friendly, actionable text (from `ErrorMessages`)
- `technicalDetail`: optional diagnostic string for `AppLogger` only (never shown to users)
- `retryable`: `bool` indicating whether retrying may succeed

| Failure Type | Default `retryable` | Purpose |
| --- | --- | --- |
| `NetworkFailure` | `true` | Offline / socket / Firestore `unavailable` |
| `TimeoutFailure` | `true` | 15s remote or auth call timeout / `deadline-exceeded` |
| `AuthFailure` | `false` | Firebase Auth errors, rate limits, expired/revoked session |
| `PermissionFailure` | `false` | Firestore `permission-denied` |
| `NotFoundFailure` | `false` | Missing document or unknown route entity ID |
| `ValidationFailure` | `false` | Invalid form or repository input, `FormatException` |
| `ConflictFailure` | `true` | Firestore `already-exists` / `aborted` |
| `StorageFailure` | `true` | Drift / SQLite read, write, or migration failure |
| `SyncFailure` | `true` | Sync pause / `resource-exhausted` |
| `UnknownFailure` | `true` | Unexpected fallback |

## 2. Error Flow (Data Layer -> UI)
1. **Remote & Auth Calls**: `AuthRepository` and `FirestoreCollectionSource` enforce a **15-second timeout** on every network call.
2. **Error Mapping (`ErrorMapper.map`)**: Converts `FirebaseAuthException`, `FirebaseException`, `SocketException`, `TimeoutException`, `FormatException`, and Drift/SQLite exceptions into the appropriate `AppFailure`.
3. **Repositories (`Result<T>`)**: All repository write/auth methods return `Result<T>` (`Success<T>` or `Failure<T>`), using `guardLocalWrite` for offline-first Drift writes. Raw exceptions never reach the UI.
4. **Global Logging (`AppLogger`)**: Retains the last 100 entries in memory, prints only in `kDebugMode`, and redacts emails and auth tokens.
5. **Global Error Boundaries**: `main.dart` sets up `runZonedGuarded`, `FlutterError.onError`, `PlatformDispatcher.instance.onError`, and `ErrorWidget.builder` (`VitaErrorFallback`) in release mode.

## 3. Examples of User-Friendly Messages (`lib/core/errors/error_messages.dart`)
- **Offline save**: `"No internet connection. Your changes are saved and will sync later."`
- **Network-required action offline**: `"You are offline. Please connect to the internet and try again."`
- **Timeout**: `"The request timed out. Please check your connection and try again."`
- **Expired session**: `"Your session has expired. Please log in again."`
- **Rate limiting**: `"Too many attempts. Please wait a moment before trying again."`

## 4. Sync Retry Strategy & Offline Behavior (`lib/data/sync/sync_service.dart`)
- **Offline-first**: Normal saves (meals, workouts, habits, mood, plans, custom foods, body metrics, set logs) write to Drift as `SyncStatus.pending` and succeed immediately even when offline.
- **Connectivity Banner**: `MainShell` displays a non-blocking `OfflineBanner` (`"You are offline. Changes will sync later."`) driven by `connectivity_plus`.
- **Exponential Backoff**: Failed push upserts retry up to **5 attempts** (`400ms`, `800ms`, `1600ms`, `3200ms`).
- **Per-Record Isolation**: Permanent non-retryable failures (`!failure.retryable`) mark only that record as `SyncStatus.failed` and continue syncing remaining records.
- **Session Expiry**: `AuthFailure` / `PermissionFailure` (`unauthenticated` / `permission-denied`) halts sync immediately, preserves all local Drift data, logs out cleanly, and redirects to `/login`.
- **Visibility**: `VitaSyncChip` and the Profile sync card display `pendingCount`, `failedCount`, friendly `lastError`, and a **"Retry failed items"** action.
- **Tolerant Pull**: Malformed remote documents are logged via `AppLogger` and skipped without crashing sync.

## 5. Migration Safety (`lib/data/local/app_database.dart`)
- Drift `schemaVersion` 7 upgrades step-by-step from v1 through v7 (`workout_exercises` fields, `meals` quantity fields, `user_goals` profile/macro fields + `body_metrics`, `set_logs`, `workouts.is_routine` + `weekly_plans`, `planned_meals` + `custom_foods`).
- `onUpgrade` is wrapped in `try/catch`, logging failures via `AppLogger` and throwing a friendly `StorageFailure`.

## 6. Problems Found & Fixed in This Review
1. **Unified Failure Model**: Expanded `AppException` into the 10-type `AppFailure` hierarchy with `technicalDetail`, `retryable`, `ErrorMessages`, and `ErrorMapper`.
2. **Timeouts**: Added 15-second timeouts to all `AuthRepository` and `FirestoreCollectionSource` calls.
3. **Silent `catch` Block**: Replaced the empty `catch (_) {}` in `RecentExercisesStore` with `AppLogger.instance.warning`.
4. **Sync Resilience**: Fixed `_pushWithRetry` so one failing record no longer aborts remaining records, added `failedCount` + `retryFailedItems()` + `sessionExpired` handling, and wrapped `_pullCollection` per-doc parsing in `try/catch`.
5. **Mapper NaN/Infinity Guards**: Hardened `FirestoreMapperUtils` against `NaN`, `Infinity`, and malformed numeric/string values.
6. **Global Offline Banner & Error Handling**: Added `OfflineBanner` to `MainShell`, `runZonedGuarded` + `ErrorWidget.builder` (`VitaErrorFallback`) in `main.dart`, and inline error+retry for Dashboard's `weeklySummaryProvider`.
7. **Notification Resilience**: Guarded `NotificationService` init/permission/scheduling/cancel calls against revoked permissions or timezone errors.
8. **Not-Found Navigation**: Added `"Not found"` title and `"Go back"` button to `VitaErrorView` for invalid route IDs (`/workouts/unknown/edit`, `/workouts/unknown/session`, `/meals/unknown/edit`).
9. **Double-Tap Log Guard**: Added `_inFlightLogIds` in `PlannedMealRepository.logPlannedMeal` to prevent duplicate meal logs on rapid taps.
