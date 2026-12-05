# DailyVita — Manual Test Cases

| ID | Feature | Test case | Steps | Expected result | Actual result | Pass/Fail |
| --- | --- | --- | --- | --- | --- | --- |
| TC-01 | Auth | Registration validation | Open Register, enter invalid email and 4-char password, tap Create account. | Inline errors shown for email and password; no network call made. | To be filled | |
| TC-02 | Auth | Login errors | Open Login, enter wrong password, tap Sign in. | Friendly error message shown without clearing email field; button re-enabled. | To be filled | |
| TC-03 | Workouts | Add workout | Go to Train -> +, enter name, duration 45 min, add Bench Press (4x8 @ 60 kg), tap Save. | Workout appears in Train list with Pending/Synced status. | To be filled | |
| TC-04 | Workouts | Edit & delete with Undo | Swipe workout card left to delete, tap Undo on SnackBar; then open and edit duration. | Card disappears then restores on Undo; edited duration persists. | To be filled | |
| TC-05 | Workouts | Exercise types (distance, bodyweight, timed) | Add Running (5 km, 30 min), Push-ups (3x15 Bodyweight), and Plank (3x60s). | Distance shows live pace; bodyweight hides required weight; timed shows hold format. | To be filled | |
| TC-06 | Nutrition | Meal with grams & per-100 g | Go to Food -> +, pick Chicken breast, change amount to 200 g, tap Save. | Calories and macros scale automatically to 200 g and save cleanly. | To be filled | |
| TC-07 | Nutrition | Calories validation | Open Add meal, switch to Total mode, enter 0 calories, tap Save. | Validation error shown; meal is not saved. | To be filled | |
| TC-08 | Habits | Water & sleep logging | On Habits tab, tap +1 glass, tap -1 glass at 0, log 7.5 h sleep. | Water increments, never drops below 0, sleep updates Dashboard & Wellness Score. | To be filled | |
| TC-09 | Mood | Mood entry & replacement | Open Mood, select mood 4 & energy 3, save; open again today and change to mood 5. | Today's mood entry is replaced (one per day) and persists. | To be filled | |
| TC-10 | Offline & Sync | Offline add then sync | Turn off Wi-Fi/Data, log a meal, verify Offline banner & Pending chip; reconnect and tap Sync now. | Meal saves locally, banner disappears on reconnect, status becomes Synced. | To be filled | |
| TC-11 | Theme | Dark mode toggle | Open Profile -> Dark mode -> Dark, then Light. | Entire app switches cleanly between dark and light themes. | To be filled | |
| TC-12 | Accessibility | Text scaling 2.0x | Set device font size to largest (2.0x) and open Home, Train, Food, Habits, Progress. | No clipped text or RenderFlex overflow errors on any screen. | To be filled | |
| TC-13 | Auth & Data | Logout & re-login data kept | Log out from Profile (confirm dialog), then log back in. | Redirected to Login; local Drift data remains intact after re-login. | To be filled | |
| TC-14 | Reminders | Notification reminder | Enable Reminders in Profile, grant permission, set workout time. | Daily reminder scheduled without crash; denied permission handled calmly. | To be filled | |
| TC-15 | Progress | Weekly progress charts | Open Progress tab, toggle Week / Month, tap a locked badge. | Charts update between 7d and 30d; locked badge opens progress sheet. | To be filled | |
| TC-16 | Meal Planner | Plan & one-tap Log it | Open Food -> Meal plan, add a meal, tap "Log it", then tap Undo. | Meal is logged with current time and Wellness Score updates; Undo reverts both. | To be filled | |
