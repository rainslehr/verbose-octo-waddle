# Family Timer

A shareable countdown timer and stopwatch for iPad and iPhone, built as a Swift Playgrounds app.

- **Timer and stopwatch** with presets, labels, pause/resume and laps.
- **Shortcuts actions:** Start Timer, Pause Timer, Resume Timer, Cancel Timer, Get Timer Link,
  Start Stopwatch, Stop Stopwatch, Reset Stopwatch. Start Timer returns a link, so a shortcut can
  pass it straight to "Send Message".
- **Sharing:** the Share button sends a link to a web page that shows the timer live, so family
  members can watch it without the app. The link holds only the end (or start) time and the label.
- **No data collection:** state stays on the device in UserDefaults. Notifications are local.

## Open it in Swift Playgrounds (iPad)

1. Download this repository as a ZIP (or use `FamilyTimer.zip` from the chat) and save it to Files.
2. In Files, tap the ZIP to unzip it, then tap `FamilyTimer.swiftpm` to open it in Swift Playgrounds.
3. Tap **App Settings**, choose your team, and set a bundle ID of your own,
   for example `com.yourname.familytimer`.
4. Tap **Run** to try it. Tap **App Settings > Upload to App Store Connect** to send it to TestFlight.

## Link format (web viewer)

- Countdown: `#t-<end epoch seconds>-<duration seconds>-<label-words>`
- Stopwatch: `#s-<start epoch seconds>-<label-words>`

# Family Timer for Xcode (family sync, Live Activities, Apple Watch)

`FamilyTimerXcode/` is the family version of the app. It must be built in Xcode on a Mac.

- **Shared family timer:** one timer per family, kept in the app's public iCloud database and
  found by a six-character family code. Anyone in the family can start, pause, resume or stop it.
- **Alerts on every phone and watch:** iCloud sends "Dad started Bath time · 10 min" to everyone,
  and each phone sets its own "Time's up!" alert.
- **Live Activity:** the countdown on the Lock Screen, in the Dynamic Island and in the Apple Watch
  Smart Stack, where the picture fills the tile with the countdown over it in bold white.

Folders: `App/` (app target only), `Widget/` (widget extension only), `Shared/` (both targets).
Step-by-step setup: `web/setup-guide.html`.

## This family's IDs

- Bundle identifier: `com.lehrfamily.FamilyTimer`
- iCloud container: `iCloud.com.lehrfamily.FamilyTimer`
- Widget extension bundle identifier (Xcode fills it in): `com.lehrfamily.FamilyTimer.FamilyTimerWidget`
