# DailyVita — Project Context

**Project:** "DailyVita", a Health & Fitness mobile app for university Flutter coursework (Android).
**Tagline:** "Your daily health, in one place."

## Tech Stack
- `flutter_riverpod`
- `go_router`
- `firebase_core`, `firebase_auth`, `cloud_firestore`
- `drift` + `sqlite3_flutter_libs`, `path_provider`, `path`
- `connectivity_plus`
- `fl_chart`
- `flutter_local_notifications`
- `google_fonts`
- `intl`
- `uuid`
- `shared_preferences`
- `mocktail`

## Architecture
- Clean layered MVVM with Repository pattern:
  `UI (presentation)` -> `Riverpod Notifiers (view models)` -> `Repositories` -> `(Drift local DB + Firestore remote)`
- **Offline-first:** UI always reads from Drift; writes go to Drift first with `syncStatus = pending`, then `SyncService` pushes to Firestore when online (last-write-wins using `updatedAt`; soft deletes via `isDeleted`).

## Features
- **Auth:** login / register
- **Dashboard:** Wellness Score ring (`VitaRing`)
- **Workouts:** full CRUD, search, filter
- **Nutrition / Meals:** CRUD
- **Habits & Hydration:** water, sleep, streaks
- **Mood Journal:** CRUD
- **Progress:** charts, personal bests, badges
- **Profile & Settings:** goals, reminders, dark mode, units, sync now, logout

## Design System
- Primary: `#00796B`
- Tint: `#E0F2EF`
- Ink: `#1B2B2A`
- Secondary text: `#4A5857`
- Border: `#C9D8D5`
- Background: `#F6FAF9`
- Error: `#B3261E`
- Font: `Inter` (`google_fonts`)
- Material 3
- 16px card radius, 12px button radius, minimum touch target 48px
- Bottom navigation with 5 tabs: Home, Train, Food, Habits, Progress
- Support light and dark mode

## Engineering Rules
- Null-safe clean Dart, small files, meaningful comments on non-obvious logic
- No hard-coded colors outside the theme
- Every form validated
- Every async call has loading / empty / error states with friendly messages
- Run `flutter analyze` and fix all warnings
- Never leave TODO placeholders; deliver working code
