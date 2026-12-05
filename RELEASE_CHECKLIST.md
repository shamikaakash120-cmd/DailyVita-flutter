# DailyVita — Release APK Smoke-Test Checklist

Run every check below on the installed signed release APK (`DailyVita-v1.0.apk`):

- [ ] **App Identity & Visual Polish**: Launcher icon renders crisply as **DailyVita**, splash screen displays cleanly, and **no `DEBUG` banner** appears in the top-right corner.
- [ ] **Auth & Internet Permission**: Register a new account, log out, and log back in with email/password (confirms `INTERNET` permission and Firebase Auth work in release).
- [ ] **Offline-First & Sync**: Disable Wi-Fi/mobile data, confirm the offline banner appears, add a workout and a meal (saved locally with `Pending`), then re-enable connectivity and tap **Sync now**.
- [ ] **Firestore Data**: Verify the synced workout and meal documents appear in Firebase Console under `users/{uid}/workouts` and `users/{uid}/meals`.
- [ ] **Charts & Local Database (R8 check)**: Open **Progress**, **Dashboard** (`VitaRing` + weekly sparkline), **Workouts**, and **Nutrition** to confirm Drift (`sqlite3`) queries and `fl_chart` graphs render without obfuscation crashes.
- [ ] **Notifications & Reboot**: Enable reminders in **Profile**, grant `POST_NOTIFICATIONS`, trigger/verify a scheduled reminder, then reboot the device and confirm reminders remain scheduled (`RECEIVE_BOOT_COMPLETED`).
- [ ] **Theme & Restart Survival**: Toggle **Dark mode** on and off, force-close and relaunch the app, and confirm local data, theme, and active workout/session state survive intact.
