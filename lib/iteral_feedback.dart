/// In-app feedback for Iteral: bug reports and ideas from your Flutter app, with device
/// details and an optional screenshot, delivered to your project's Feedback in Iteral.
///
/// ```dart
/// runApp(IteralFeedback(apiKey: 'itk_…', url: 'https://your-iteral.web.app', child: MyApp()));
/// // anywhere below:
/// IteralFeedback.show(context);
/// IteralFeedback.showNews(context); // release notes ("What's new")
/// IteralFeedback.showSurvey(context, 'surveyId'); // a survey from Iteral
/// ```
library;

export 'src/client.dart';
export 'src/feedback.dart';
export 'src/news.dart' show IteralNewsBadge;
export 'src/strings.dart' show IteralStrings;
