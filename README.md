# ✅ Taskly — To-Do & Reminders

**Plan More. Forget Nothing.** A polished Flutter to-do app with real alarms, a home-screen widget, Firebase cloud sync and over-the-air updates.

![Flutter](https://img.shields.io/badge/Flutter-3.29-02569B?style=flat&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?style=flat&logo=dart&logoColor=white)
![State](https://img.shields.io/badge/State-Cubit%20%2F%20BLoC-0A66C2?style=flat)
![Firebase](https://img.shields.io/badge/Firebase-FFCA28?style=flat&logo=firebase&logoColor=black)
![Shorebird](https://img.shields.io/badge/Code%20push-Shorebird-1E88E5?style=flat)
![CI](https://img.shields.io/badge/CI%2FCD-GitHub%20Actions-2088FF?style=flat&logo=githubactions&logoColor=white)

<p>
  <a href="https://github.com/ahmedhazsm223-png/taskly/releases/latest">
    <img src="https://img.shields.io/badge/Download-APK%20for%20Android-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Download APK" height="44" />
  </a>
</p>

> Install the APK on Android (allow "Install unknown apps"). Updates arrive inside the app automatically.

<p>
  <img src="docs/screenshots/home.png" width="160" />
  <img src="docs/screenshots/calendar.png" width="160" />
  <img src="docs/screenshots/daily.png" width="160" />
  <img src="docs/screenshots/messages.png" width="160" />
  <img src="docs/screenshots/updates.png" width="160" />
</p>

## ✨ Features

**Tasks**
- Notes, checklists (each step can have its own time and reminder), photos, files and voice notes
- Categories with 3D emoji, priorities, pinned tasks, search, sort and filters
- Repeat daily, weekly or monthly — "Done for today" or "Finish for good"
- Archive and recently deleted, with undo

**Reminders that really work**
- Scheduled notifications or a full-screen **alarm**, with Done / Snooze / Open buttons that work while the app is closed
- Repeat the reminder every 30 min / 1 h / 2 h until the task is done
- Quick actions: a task can call someone, open WhatsApp, a link or another app

**Plan and stay motivated**
- Calendar (month / week) with a day timeline
- Statistics, streaks, daily goal and a focus timer
- **Android home-screen widget** to tick and add tasks without opening the app

**Cloud, safety and updates**
- Optional **cloud save** with Google sign-in (Firebase Auth + Firestore)
- In-app messages and update notes from **Firebase Remote Config** (real-time)
- **App lock** with PIN or fingerprint
- Backup / restore (ZIP) and export to PDF, CSV or JSON
- **Over-the-air updates with Shorebird**: fixes reach users without a new APK
- Feedback box, Analytics and Crashlytics

**Look and feel**
- Light / dark theme, Arabic (RTL) and English, custom app icons, text size, smooth animations

## 🧱 Tech stack

| Area | Tools |
|---|---|
| UI & state | Flutter, Cubit (`flutter_bloc`) |
| Local data | SharedPreferences, file storage |
| Notifications | `flutter_local_notifications`, exact alarms, full-screen intents |
| Native Android | Kotlin: home-screen widget, platform channels, app-icon aliases |
| Firebase | Auth, Firestore, Remote Config, Analytics, Crashlytics |
| Updates | Shorebird code push |
| CI/CD | GitHub Actions: build, sign, verify and publish releases and patches |
| Tests | Unit and widget tests (`test/`) |

## 🗂️ Project structure

```
lib/
├── core/          # app-wide services
│   ├── notifications/  cloud/  firebase/  update/  security/
│   ├── home_widget/    backup/ l10n/      theme/   settings/ …
├── home/          # the to-do feature
│   ├── cubit/     # AddTaskCubit: tasks, reminders, history
│   ├── models/    # Task, Subtask, TaskAction …
│   ├── pages/     # home, calendar, stats, focus, alarm, archive
│   └── widgets/   # task card, editor sheet, settings, updates …
├── welcome/       # splash and first-run name screen
└── main.dart
android/app/src/main/kotlin/…   # widget provider, MainActivity channels
.github/workflows/              # Shorebird CI/CD
```

## 🚀 Run it

```bash
git clone https://github.com/ahmedhazsm223-png/taskly.git
cd taskly
flutter pub get
flutter run
```

Requires Flutter 3.29. Firebase features need your own `google-services.json`.

## 👤 Author

**Ahmed Hazem** — Flutter Developer · [GitHub](https://github.com/ahmedhazsm223-png) · [LinkedIn](https://www.linkedin.com/in/ahmed-hazem-b59b3730b)
