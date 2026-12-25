# Journal Whisper

Journal Whisper is a journaling app for iPhone. You write, and it uses Apple Intelligence on the device to suggest a mood, ask a few follow-up questions, and write a short summary of your week. Your entries stay on your phone. There's no account, no server and no analytics.

<a href="https://apps.apple.com/in/app/journal-whisper/id6837158651"><img src="https://developer.apple.com/assets/elements/badges/download-on-the-app-store.svg" alt="Download on the App Store" height="48"></a>

<p>
  <img src="docs/screenshots/journal.png" width="24%" alt="Journal home screen with greeting, lantern and today's question">
  <img src="docs/screenshots/reflection.png" width="24%" alt="Entry editor with three reflection prompts">
  <img src="docs/screenshots/mood.png" width="24%" alt="Mood picker with eight moods and an intensity scale">
  <img src="docs/screenshots/insights.png" width="24%" alt="Insights with the lantern, writing streak and progress bars">
  <img src="docs/screenshots/weekly-summary.png" width="24%" alt="Week in review, mood timeline and badges">
  <img src="docs/screenshots/badges.png" width="24%" alt="Badge shelf and keepsakes">
  <img src="docs/screenshots/settings.png" width="24%" alt="Settings in the Forest theme, with theme and app icon choices">
  <img src="docs/screenshots/privacy.png" width="24%" alt="Welcome screen explaining that entries stay on the iPhone">
</p>

## Get the app

Point your iPhone camera at the code to open Journal Whisper on the App Store.

<p align="center">
  <a href="https://apps.apple.com/in/app/journal-whisper/id6837158651"><img src="docs/slides/app-store-qr.png" width="260" alt="QR code that opens Journal Whisper on the App Store"></a>
</p>

## New in 1.1

- Runs on iOS 26 and later
- A Settings screen in place of the three-dot menu
- Four themes with matching app icons
- Progress bars, badges and keepsakes in Insights
- A Progress widget for the Home Screen and Lock Screen

## What it does

- **Writing.** A plain editor with a question of the day, plus starters like "Three good things" and "Small wins" for when you don't know where to begin.
- **Reflect.** Tap Reflect after writing and you get three follow-up questions based on the entry.
- **Moods.** The app suggests a mood while you write. You can pick one of eight moods and set how strong it is. Suggested moods are marked so you can tell them apart from ones you picked yourself.
- **Insights.** Writing streak, a mood timeline by week or month, and your most common moods.
- **Week in review.** A short summary of the week and a question to think about going into the next one.
- **The lantern.** A small companion that grows from a spark to a beacon the more you write. If you miss a day it dims, but it doesn't go out.
- **Progress.** Bars for your week, your lantern and your next badge, plus badges and keepsakes to collect. Missing a day never takes one away, and you can turn it all off.
- **Themes.** Four looks (Cozy, Forest, Ocean and Blossom) with matching app icons.
- **Widgets.** Home Screen and Lock Screen widgets with your lantern, your progress and the question of the day. They don't show any entry text or moods.
- **Lock.** Face ID or passcode, and the app is blurred in the app switcher.
- **Recently Deleted.** Deleted entries can be restored for 30 days.
- **Safety.** If an entry mentions self-harm or danger, it isn't sent to the model. The app shows helpline numbers instead.

## How the lantern grows

<p align="center">
  <img src="docs/slides/lantern-stages.png" width="100%" alt="The five lantern stages: Spark at day 0, Candle at 3 days, Lantern at 7, Bright at 14 and Beacon at 30. Miss a few days and it simply rests.">
</p>

## Privacy

Entries are stored locally with SwiftData and don't sync anywhere. The AI features run on Apple's on-device model through the Foundation Models framework, so the text is processed on the phone and isn't sent to Apple or anyone else.

If Apple Intelligence is turned off or not supported on your device, the app falls back to a simpler offline engine, so everything still works.

The widgets only get your name, the lantern state and which days you wrote.

More detail is in [PRIVACY.md](PRIVACY.md).

## How it's built

- SwiftUI, Swift Charts and WidgetKit for the interface
- SwiftData with a versioned schema for storage
- Foundation Models (`LanguageModelSession` and `@Generable` types) for the AI features, with a heuristic fallback when the model isn't available
- A `SafetyGate` that checks entries before they reach the model, along with handling for guardrail errors
- LocalAuthentication for Face ID, Touch ID and passcode
- Swift Testing and XCTest UI tests, plus Evaluations to check prompt quality

```
Journal-Whisper/
├── Journal-Whisper/
│   ├── App/            App entry point
│   ├── Model/          SwiftData models: entries, moods, weekly summaries
│   ├── Services/
│   │   ├── AI/         Reflection engines, prompts, safety gate
│   │   ├── Summary/    Weekly summary generation
│   │   ├── Insights/   Streaks and mood statistics
│   │   └── Support/    Crisis resources and privacy policy
│   └── Views/          SwiftUI screens
├── Shared/             Code shared with the widgets (lantern, theme, deep links)
├── WhisperWidgets/     Home Screen and Lock Screen widgets
├── Journal-WhisperTests/     Unit tests and AI evaluations
└── Journal-WhisperUITests/   UI tests and App Store screenshot generation
```

## Running it

You'll need Xcode with the iOS 27 SDK. The app runs on iOS 26 or later. The AI features also need an iPhone or Mac that supports Apple Intelligence, with it turned on.

```bash
git clone https://github.com/rookie-wiz/Journal-Whisper-.git
cd Journal-Whisper-
open Journal-Whisper/Journal-Whisper.xcodeproj
```

Choose the Journal-Whisper scheme and run with Cmd+R. If you want some sample entries to start with, add `-uiTesting -seedWeek` as launch arguments in the scheme (this only works in Debug builds). Tests run with Cmd+U.

## Support

For bugs or questions, see [SUPPORT.md](SUPPORT.md).

Journal Whisper is a journal, not a medical or crisis service. If you're in danger, please call your local emergency number.

Built by Shubh Chauhan.
