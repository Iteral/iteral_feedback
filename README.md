# iteral_feedback

In-app bug reports and ideas for [Iteral](https://iteral.web.app). People write a message,
optionally leave their email and attach a screenshot of the current screen; the report
shows up under your project's **Feedback** with device details and your app version. There
the team adds it to an issue (your app version becomes its "Found in") or dismisses it.

## Setup

1. In Iteral, open the project menu (…) → **In-app feedback** and create a key.
2. Add the package:

   ```sh
   flutter pub add iteral_feedback
   ```

3. Wrap your app, above `MaterialApp`:

   ```dart
   void main() {
     runApp(
       IteralFeedback(
         apiKey: 'itk_…',
         url: 'https://iteral.web.app',
         appVersion: '1.4.0',
         child: const MyApp(),
       ),
     );
   }
   ```

That is all. A small "Feedback" button now sits bottom right on every screen. It opens
Iteral's own bottom sheet with the report form, a screenshot of the screen and "What's
new".

## Versions and betas

`appVersion` connects a report to a release: a bug arrives with "Found in" set to this
text, and Iteral counts it for the release whose version is exactly the same. So send
what your releases in Iteral are called.

In a beta, usually only the build number goes up, but every build is a new beta that you
plan for. Make each one a release in Iteral, with version and build as its version
(`1.4.0+43`, the way `pubspec.yaml` writes it) and a name such as "Beta 3", and send both
from the app, here with [`package_info_plus`](https://pub.dev/packages/package_info_plus):

```dart
final info = await PackageInfo.fromPlatform();

runApp(
  IteralFeedback(
    apiKey: 'itk_…',
    url: 'https://iteral.web.app',
    appVersion: '${info.version}+${info.buildNumber}', // "1.4.0+43"
    child: const MyApp(),
  ),
);
```

Builds sort by number (1.4.0+99 before 1.4.0+100) and before the version itself, so the
next beta is the lowest planned one. Don't know the build number of the next beta yet?
Create it with the number you expect and correct the version when it ships: issues planned
for it move along.

## Iteral's look, not your app's

The button and the sheet use the colours, shapes and type of the Iteral web app
(Inter is bundled with the package, under the SIL Open Font License), light or dark
after the device. They ignore your app's theme on purpose: people can tell that the
sheet belongs to Iteral and not to the app. The sheet slides up over the app and keeps its
content above the keyboard; it closes when dragged down by its handle, on a tap beside
it, or with the system back button, which closes it before any route of your app. A
switch attaches a screenshot of the current screen.

```dart
IteralFeedback(
  // Lifts the button above a bottom bar or a floating action button.
  launcherPadding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
  // Or no button at all; open the sheet from your own menu instead:
  launcher: false,
  …
)

IteralFeedback.show(context);                        // bug report
IteralFeedback.show(context, kind: IteralKind.idea); // idea
```

## What's new

Release notes your team writes on a release in Iteral show up in the app once the
release is out:

```dart
IteralFeedback.showNews(context); // opens "What's new"

// A dot on your own button while a release is new to this person:
IconButton(
  icon: const IteralNewsBadge(child: Icon(Icons.campaign_outlined)),
  onPressed: () => IteralFeedback.showNews(context),
)
```

The Iteral sheet links to it, and its button carries the same dot. Turn it off with
`news: false`.

## Surveys

Surveys your team sets up in Iteral (Feedback → Surveys) show as a small sheet: an NPS
question from 0 to 10, a choice or an open question, each optionally followed by "why?".
Dragging it away after a score still sends the score.

When a survey shows is set in Iteral and decided on the device:

- **On opening:** once the person has used the app for its delay in this session. Time in
  the background doesn't count: the delay pauses and goes on when the app is back; after
  30 minutes away a new session starts from zero. Never right as the app opens or comes
  back (at least 5 seconds).
- **Once settled in:** the same, from the person's n-th day of use. A day of use is a
  calendar day the app was opened; the SDK counts them from the version that brought
  this, so people who already had the app start at day 1 then.
- **From a date:** the same, from that day on. Someone who doesn't open the app that day
  sees it on the next start.
- **From your code:** only through `showSurvey` (below).

Under "Who and how often" the team picks everyone, only identified people (`identify`
with an id) or only anonymous ones, a share in percent, once or every n days, whether
someone who closes it without answering is asked once more, an end date and a page
filter. Between two automatic surveys a person gets a pause (14 days unless the team
changes it). Surveys never show while Iteral's sheet or a dialog of the app is open.

Surveys are looked up on start, on returning to the foreground and every five minutes in
between, so one created while the app is open shows within a few minutes;
`IteralFeedback.of(context).refreshSurveys()` looks them up at once. A page filter set in
Iteral (e.g. `/settings`) is matched against the current route's name, so give your
routes names. Iteral finds your app's navigator by itself; with several navigators, pass
`navigatorKey:` (the key you give `MaterialApp`).

Surveys set to "from your code" show only when you ask, e.g. after a purchase. Audience,
share, end date and repetition apply; the pause between automatic surveys doesn't:

```dart
IteralFeedback.showSurvey(context, 'surveyId'); // id: Iteral → the survey's page
```

Turn automatic surveys off with `surveys: false`.

## Follow-up questions

When your team asks something about a report in Iteral, the person reads and answers it
in the sheet under "My reports": the sheet links to it once they sent something, and
the button carries a dot while there is an unread question. Their answer goes to your
team in Iteral. With an email address they also get an email with a link to reply.

```dart
IteralFeedback.showReports(context); // opens "My reports"

// A dot on your own menu entry while the team wrote something new:
ValueListenableBuilder<bool>(
  valueListenable: IteralFeedback.of(context).hasReplies,
  builder: (context, unread, child) =>
      Badge(isLabelVisible: unread, smallSize: 8, child: child),
  child: const Icon(Icons.chat_bubble_outline),
)
```

The reports are remembered on the device (`shared_preferences`), one token each; a
token opens only its own conversation. Turn it off with `replies: false`: questions then
reach people only by email.

## Optional

```dart
// After sign-in: the account id shows on the issue (to look the person up in your
// systems). With a name or email the sheet says "Sent as Anna" instead of asking for an
// email address. Not signed in yet? Skip it: reports work without an account, and the
// sheet offers an optional email field. identify() without arguments on sign-out.
IteralFeedback.of(context).identify(id: user.id, name: 'Anna', email: 'anna@example.com');

// Extra details shown on the issue.
IteralFeedback.of(context).setContext({'plan': 'pro', 'offlineMaps': true});
```

Texts follow the app's locale (English and German built in); pass `strings:` for others.
Screenshots never include Iteral's own button or sheet.
Turn off screenshots with `screenshots: false`.

Without the UI, use the client directly:

```dart
final client = IteralClient(apiKey: 'itk_…', url: 'https://iteral.web.app');
final key = await client.send(const IteralReport(message: 'Crash on start'));
```

## Notes

- Intake keys are public by design: they can only create reports for one project and are
  rate limited (120 per hour). Revoke a key in Iteral to stop its reports.
- Every report includes platform and OS version, locale, screen size and the current
  route name (if your routes have names).

## Test app

`example/` is a small app with everything built in (feedback, "What's new", surveys,
named routes). Run it with a key of your own; see [example/README.md](example/README.md).

## Development

```sh
flutter pub get
flutter analyze
flutter test
```
