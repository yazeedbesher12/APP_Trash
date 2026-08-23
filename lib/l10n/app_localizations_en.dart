// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'WISBIN';

  @override
  String get appTagline => 'Smart waste, cleaner future';

  @override
  String get login => 'Sign in';

  @override
  String get email => 'Email address';

  @override
  String get password => 'Password';

  @override
  String get emailRequired => 'Enter your email address';

  @override
  String get invalidEmail => 'Enter a valid email address';

  @override
  String get passwordRequired => 'Enter your password';

  @override
  String get welcomeBack => 'Welcome back';

  @override
  String get loginSubtitle => 'Sign in to manage your smart sorting station.';

  @override
  String get demoCredentials => 'Administrator access';

  @override
  String get dashboard => 'Dashboard';

  @override
  String get bins => 'Bins';

  @override
  String get activity => 'Activity';

  @override
  String get more => 'More';

  @override
  String get alerts => 'Alerts';

  @override
  String get deviceControl => 'Device control';

  @override
  String get settings => 'Settings';

  @override
  String get itemsDisposedToday => 'Items disposed today';

  @override
  String get totalDisposals => 'Total disposals';

  @override
  String get classificationSuccessRate => 'Classification success rate';

  @override
  String get mostDisposedWasteType => 'Most disposed waste type';

  @override
  String get wasteDistribution => 'Waste distribution';

  @override
  String get stationOverview => 'Station overview';

  @override
  String get recentActivity => 'Recent activity';

  @override
  String get viewAll => 'View all';

  @override
  String get fillLevel => 'Fill level';

  @override
  String get online => 'Online';

  @override
  String get offline => 'Offline';

  @override
  String get busy => 'Busy';

  @override
  String get returnHome => 'Return home';

  @override
  String get markAsEmptied => 'Mark as emptied';

  @override
  String emptyBinQuestion(int number) {
    return 'Mark Bin $number as empty?';
  }

  @override
  String get emptyBinDescription =>
      'Use this only after physically emptying the bin. Its fill level will be reset to 0%.';

  @override
  String get emergencyStop => 'Emergency stop';

  @override
  String get emergencyStopQuestion => 'Stop the sorting device now?';

  @override
  String get emergencyStopDescription =>
      'The conveyor and sorting arm will stop immediately.';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirmStop => 'Stop device';

  @override
  String get deviceStopped => 'Device stopped safely';

  @override
  String get deviceReady => 'Device is ready';

  @override
  String get emptyBinSuccess => 'Bin marked as emptied';

  @override
  String get metal => 'Metal';

  @override
  String get plastic => 'Plastic';

  @override
  String get paper => 'Paper';

  @override
  String get other => 'Other';

  @override
  String binNumber(int number) {
    return 'Bin $number';
  }

  @override
  String confidence(int value) {
    return '$value% confidence';
  }

  @override
  String routedTo(String bin) {
    return 'Routed to $bin';
  }

  @override
  String minutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes ago',
      one: '1 minute ago',
    );
    return '$_temp0';
  }

  @override
  String hoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours ago',
      one: '1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String monthsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months ago',
      one: '1 month ago',
    );
    return '$_temp0';
  }

  @override
  String yearsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count years ago',
      one: '1 year ago',
    );
    return '$_temp0';
  }

  @override
  String get all => 'All';

  @override
  String get noActivity => 'No activity to display';

  @override
  String get noAlerts => 'No active alerts';

  @override
  String get noAlertsDescription => 'Your station is operating normally.';

  @override
  String get highFillAlert => 'High fill level';

  @override
  String get lowConfidenceAlert => 'Low-confidence classification';

  @override
  String get needsAttention => 'Needs attention';

  @override
  String get theme => 'Theme';

  @override
  String get language => 'Language';

  @override
  String get light => 'Light';

  @override
  String get dark => 'Dark';

  @override
  String get system => 'System';

  @override
  String get english => 'English';

  @override
  String get arabic => 'Arabic';

  @override
  String get appearance => 'Appearance and language';

  @override
  String get notifications => 'Notifications';

  @override
  String get pushNotifications => 'Push notifications';

  @override
  String get pushNotificationsSubtitle =>
      'Receive station status and alert updates';

  @override
  String get thresholds => 'Alert thresholds';

  @override
  String get fillAlertThreshold => 'Fill-level alert threshold';

  @override
  String get lowConfidenceThreshold => 'Low-confidence alert threshold';

  @override
  String get administratorProfile => 'Administrator profile';

  @override
  String get administrator => 'Station administrator';

  @override
  String get adminEmail => 'admin@wisbin.local';

  @override
  String get application => 'Application';

  @override
  String version(String version) {
    return 'Version $version';
  }

  @override
  String get logout => 'Log out';

  @override
  String get logoutQuestion => 'Log out of WISBIN?';

  @override
  String get logoutDescription => 'You will return to the sign-in screen.';

  @override
  String get status => 'Status';

  @override
  String get deviceMode => 'Device mode';

  @override
  String get automatic => 'Automatic sorting';

  @override
  String get conveyor => 'Conveyor';

  @override
  String get sortingArm => 'Sorting arm';

  @override
  String get connected => 'Connected';

  @override
  String get lastSync => 'Last synced just now';

  @override
  String get retry => 'Try again';

  @override
  String get loading => 'Loading station data…';

  @override
  String get offlineMessage => 'Station data is unavailable while offline.';

  @override
  String get errorMessage => 'Something went wrong. Please try again.';

  @override
  String get success => 'Success';

  @override
  String get close => 'Close';

  @override
  String get configurationTitle => 'Configuration required';

  @override
  String get configurationMissing =>
      'Supabase mode requires a valid URL and publishable key. Start with the required --dart-define values.';

  @override
  String get checkingSession => 'Checking administrator session…';

  @override
  String get signingIn => 'Signing in…';

  @override
  String get invalidCredentials =>
      'The email address or password is incorrect.';

  @override
  String get administratorRequired =>
      'This account is not an active WISBIN administrator.';

  @override
  String get networkError =>
      'Could not reach WISBIN. Check your connection and try again.';

  @override
  String get noDevice => 'No WISBIN device found';

  @override
  String get noDeviceDescription =>
      'Add and activate a device before opening the dashboard.';

  @override
  String get acknowledge => 'Acknowledge';

  @override
  String get acknowledged => 'Acknowledged';

  @override
  String get commandQueued => 'Command queued securely';

  @override
  String get invalidCommand => 'The command parameters are invalid.';

  @override
  String get commandFailed => 'The command could not be created.';

  @override
  String get maintenance => 'Maintenance';

  @override
  String get errorStatus => 'Error';
}
