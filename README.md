# Hero Time

A personal, local-first habit tracker for Android (Flutter). Log habits daily, see your
consistency in GitHub-style grids and analytics, and get straight-talk insights and reminders
written by Claude from your own log.

## Run it

Needs Flutter 3.27+ (stable) and an Android device or emulator.

```bash
cd ember
flutter create --platforms=android --org com.jeevan --project-name ember .
dart run tool/setup_android.dart      # enables desugaring + notification permissions
flutter pub get
dart run flutter_launcher_icons       # launcher icon from assets/icon/
flutter run                           # or: flutter build apk --release
```

`flutter create .` only adds the missing `android/` folder; it doesn't touch `lib/`.
The setup script patches `android/app/build.gradle(.kts)` and `AndroidManifest.xml` — run it once.

## What's in it

**Habits**
- Two kinds: **Build** (do it: gym, sleep) and **Quit** (avoid it: sugar, doomscrolling).
- Weekly goal 1–7 days. `No sugar 6/7` = one free day a week. `Gym 4/7` = rest days never hurt.
- Quick tags per habit (gym ships with muscle groups) + a free-text note per day.
- Starts with: No sugar (6/7), Gym (4/7), Sleep well (7/7), No doomscrolling (7/7), Eat clean (7/7). Edit or replace any of them.

**Tracking**
- Tap ✓ to log today. Long-press (or "Add details" in the toast) for notes/tags, or to mark a miss/slip.
- Tap any square in a habit's grid to backfill or edit that day.
- Home grid = all habits combined (shade = share of habits done that day). Each habit has its own grid.

**Numbers**
- Streak: days for daily habits; *weeks where you hit the goal* for anything under 7/7.
- Score (0–100): adherence to your weekly goal over the last 4 weeks, averaged into an overall score.
- Gym-style habits show a 30-day tag breakdown (which muscles you hit, and which you haven't).

**Habit detail**
- Tap a habit card for its score: followed days / total days for this month (default), the last
  7 days or a custom range, with current and longest streaks inside that range.
- An outcome card reads the score against your weekly goal: praise and the benefits when you're
  consistent, and what research says it costs when you're not (e.g. skipped training means lost
  fitness and, after a few weeks, muscle).

**Levels**
- XP: +10 per successful day, +3 if you add a note/tags, +40 per habit per week the goal is met.
- Levels unlock extra habit slots (5 to start; +1 at Lv 2, 4, 7, 10, 15) and more colours.
  Settings → "Remove level limits" turns the gates off.
- Subtle sound effects for logging, goals and level-ups (toggle in Settings).

**Reminders**
- Three a day (morning brief, midday check, night verdict), each covering every habit: the morning
  one recaps yesterday for all of them, the night one names everything still open, and habits
  going well get credit. With a Claude API key set, Claude writes them from your log.

**Data**
- Everything lives on the device (SharedPreferences). Export/import a JSON backup from Settings.

## Files

```
lib/
  main.dart                  app entry, lifecycle refresh
  models.dart                Habit, Entry, Settings, date helpers, default habits
  store.dart                 state + persistence + backup
  stats.dart                 streaks, weekly goals, score, XP/levels
  outcomes.dart              range score and outcome analytics for the habit detail screen
  notifications.dart         daily reminder planning
  theme.dart                 graphite palette, type, panels
  widgets/heatmap.dart       contribution grid
  widgets/habit_card.dart    home habit card
  screens/                   home, analytics, insights, habit detail, editor, log sheet, settings
tool/setup_android.dart      one-time Android patch
test/widget_test.dart        logic tests (flutter test)
```

## Ideas for later
- Home-screen widget with today's checkboxes.
- Streak freeze earned per level (protects one missed day).
- Per-habit reminder times.
- Numeric values (sleep hours, weight lifted) with a small trend line.
- Monthly recap card you can share.
