# Iteral feedback – test app

A small app ("Wanderer") with the SDK built in: Iteral's button and window, "What's new", automatic
surveys and surveys from code, three named routes to try page filters.

Run it with the key of one of your projects (Iteral → project menu → In-app feedback):

```sh
flutter run --dart-define=ITERAL_URL=https://iteral.web.app --dart-define=ITERAL_KEY=itk_…
```

Without these it talks to an Iteral on this computer (`http://localhost:5173`, with the demo
key of Iteral's seed data), which is how Iteral itself is developed. The Android emulator
reaches your computer as `10.0.2.2`: `--dart-define=ITERAL_URL=http://10.0.2.2:5173`.

"Reset surveys" on the home screen forgets which surveys were answered, so they show again
on the next start.

## iOS Simulator with Xcode 27

Flutter 3.41 asks `lipo` for two architectures at once, which the `lipo` in Xcode 27 no
longer accepts, so `flutter run` / `flutter build ios --simulator` fail with "does not
contain architectures". Until Flutter catches up, build for the Mac's architecture only:

```sh
xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  ONLY_ACTIVE_ARCH=YES ARCHS=arm64 -derivedDataPath build/xcode build
xcrun simctl install booted build/xcode/Build/Products/Debug-iphonesimulator/Runner.app
xcrun simctl launch booted at.iteral.iteralFeedbackExample
```
