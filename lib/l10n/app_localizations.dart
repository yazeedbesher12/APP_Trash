import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'WISBIN'**
  String get appName;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Smart waste, cleaner future'**
  String get appTagline;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get login;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @emailRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address'**
  String get emailRequired;

  /// No description provided for @invalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address'**
  String get invalidEmail;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get passwordRequired;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBack;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to manage your smart sorting station.'**
  String get loginSubtitle;

  /// No description provided for @demoCredentials.
  ///
  /// In en, this message translates to:
  /// **'Administrator access'**
  String get demoCredentials;

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// No description provided for @bins.
  ///
  /// In en, this message translates to:
  /// **'Bins'**
  String get bins;

  /// No description provided for @activity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get activity;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @alerts.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get alerts;

  /// No description provided for @deviceControl.
  ///
  /// In en, this message translates to:
  /// **'Device control'**
  String get deviceControl;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @itemsDisposedToday.
  ///
  /// In en, this message translates to:
  /// **'Items disposed today'**
  String get itemsDisposedToday;

  /// No description provided for @totalDisposals.
  ///
  /// In en, this message translates to:
  /// **'Total disposals'**
  String get totalDisposals;

  /// No description provided for @classificationSuccessRate.
  ///
  /// In en, this message translates to:
  /// **'Classification success rate'**
  String get classificationSuccessRate;

  /// No description provided for @mostDisposedWasteType.
  ///
  /// In en, this message translates to:
  /// **'Most disposed waste type'**
  String get mostDisposedWasteType;

  /// No description provided for @wasteDistribution.
  ///
  /// In en, this message translates to:
  /// **'Waste distribution'**
  String get wasteDistribution;

  /// No description provided for @stationOverview.
  ///
  /// In en, this message translates to:
  /// **'Station overview'**
  String get stationOverview;

  /// No description provided for @recentActivity.
  ///
  /// In en, this message translates to:
  /// **'Recent activity'**
  String get recentActivity;

  /// No description provided for @viewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get viewAll;

  /// No description provided for @fillLevel.
  ///
  /// In en, this message translates to:
  /// **'Fill level'**
  String get fillLevel;

  /// No description provided for @online.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get online;

  /// No description provided for @offline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get offline;

  /// No description provided for @busy.
  ///
  /// In en, this message translates to:
  /// **'Busy'**
  String get busy;

  /// No description provided for @returnHome.
  ///
  /// In en, this message translates to:
  /// **'Return home'**
  String get returnHome;

  /// No description provided for @markAsEmptied.
  ///
  /// In en, this message translates to:
  /// **'Mark as emptied'**
  String get markAsEmptied;

  /// No description provided for @emptyBinQuestion.
  ///
  /// In en, this message translates to:
  /// **'Mark Bin {number} as empty?'**
  String emptyBinQuestion(int number);

  /// No description provided for @emptyBinDescription.
  ///
  /// In en, this message translates to:
  /// **'Use this only after physically emptying the bin. Its fill level will be reset to 0%.'**
  String get emptyBinDescription;

  /// No description provided for @emergencyStop.
  ///
  /// In en, this message translates to:
  /// **'Emergency stop'**
  String get emergencyStop;

  /// No description provided for @emergencyStopQuestion.
  ///
  /// In en, this message translates to:
  /// **'Stop the sorting device now?'**
  String get emergencyStopQuestion;

  /// No description provided for @emergencyStopDescription.
  ///
  /// In en, this message translates to:
  /// **'The conveyor and sorting arm will stop immediately.'**
  String get emergencyStopDescription;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirmStop.
  ///
  /// In en, this message translates to:
  /// **'Stop device'**
  String get confirmStop;

  /// No description provided for @deviceStopped.
  ///
  /// In en, this message translates to:
  /// **'Device stopped safely'**
  String get deviceStopped;

  /// No description provided for @deviceReady.
  ///
  /// In en, this message translates to:
  /// **'Device is ready'**
  String get deviceReady;

  /// No description provided for @emptyBinSuccess.
  ///
  /// In en, this message translates to:
  /// **'Bin marked as emptied'**
  String get emptyBinSuccess;

  /// No description provided for @metal.
  ///
  /// In en, this message translates to:
  /// **'Metal'**
  String get metal;

  /// No description provided for @plastic.
  ///
  /// In en, this message translates to:
  /// **'Plastic'**
  String get plastic;

  /// No description provided for @paper.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get paper;

  /// No description provided for @other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get other;

  /// No description provided for @binNumber.
  ///
  /// In en, this message translates to:
  /// **'Bin {number}'**
  String binNumber(int number);

  /// No description provided for @confidence.
  ///
  /// In en, this message translates to:
  /// **'{value}% confidence'**
  String confidence(int value);

  /// No description provided for @routedTo.
  ///
  /// In en, this message translates to:
  /// **'Routed to {bin}'**
  String routedTo(String bin);

  /// No description provided for @minutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute ago} other{{count} minutes ago}}'**
  String minutesAgo(int count);

  /// No description provided for @hoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour ago} other{{count} hours ago}}'**
  String hoursAgo(int count);

  /// No description provided for @daysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day ago} other{{count} days ago}}'**
  String daysAgo(int count);

  /// No description provided for @monthsAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 month ago} other{{count} months ago}}'**
  String monthsAgo(int count);

  /// No description provided for @yearsAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 year ago} other{{count} years ago}}'**
  String yearsAgo(int count);

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @noActivity.
  ///
  /// In en, this message translates to:
  /// **'No activity to display'**
  String get noActivity;

  /// No description provided for @noAlerts.
  ///
  /// In en, this message translates to:
  /// **'No active alerts'**
  String get noAlerts;

  /// No description provided for @noAlertsDescription.
  ///
  /// In en, this message translates to:
  /// **'Your station is operating normally.'**
  String get noAlertsDescription;

  /// No description provided for @highFillAlert.
  ///
  /// In en, this message translates to:
  /// **'High fill level'**
  String get highFillAlert;

  /// No description provided for @lowConfidenceAlert.
  ///
  /// In en, this message translates to:
  /// **'Low-confidence classification'**
  String get lowConfidenceAlert;

  /// No description provided for @needsAttention.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get needsAttention;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get system;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @arabic.
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get arabic;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance and language'**
  String get appearance;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @pushNotifications.
  ///
  /// In en, this message translates to:
  /// **'Push notifications'**
  String get pushNotifications;

  /// No description provided for @pushNotificationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Receive station status and alert updates'**
  String get pushNotificationsSubtitle;

  /// No description provided for @thresholds.
  ///
  /// In en, this message translates to:
  /// **'Alert thresholds'**
  String get thresholds;

  /// No description provided for @fillAlertThreshold.
  ///
  /// In en, this message translates to:
  /// **'Fill-level alert threshold'**
  String get fillAlertThreshold;

  /// No description provided for @lowConfidenceThreshold.
  ///
  /// In en, this message translates to:
  /// **'Low-confidence alert threshold'**
  String get lowConfidenceThreshold;

  /// No description provided for @administratorProfile.
  ///
  /// In en, this message translates to:
  /// **'Administrator profile'**
  String get administratorProfile;

  /// No description provided for @administrator.
  ///
  /// In en, this message translates to:
  /// **'Station administrator'**
  String get administrator;

  /// No description provided for @adminEmail.
  ///
  /// In en, this message translates to:
  /// **'admin@wisbin.local'**
  String get adminEmail;

  /// No description provided for @application.
  ///
  /// In en, this message translates to:
  /// **'Application'**
  String get application;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String version(String version);

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logout;

  /// No description provided for @logoutQuestion.
  ///
  /// In en, this message translates to:
  /// **'Log out of WISBIN?'**
  String get logoutQuestion;

  /// No description provided for @logoutDescription.
  ///
  /// In en, this message translates to:
  /// **'You will return to the sign-in screen.'**
  String get logoutDescription;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @deviceMode.
  ///
  /// In en, this message translates to:
  /// **'Device mode'**
  String get deviceMode;

  /// No description provided for @automatic.
  ///
  /// In en, this message translates to:
  /// **'Automatic sorting'**
  String get automatic;

  /// No description provided for @conveyor.
  ///
  /// In en, this message translates to:
  /// **'Conveyor'**
  String get conveyor;

  /// No description provided for @sortingArm.
  ///
  /// In en, this message translates to:
  /// **'Sorting arm'**
  String get sortingArm;

  /// No description provided for @connected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get connected;

  /// No description provided for @lastSync.
  ///
  /// In en, this message translates to:
  /// **'Last synced just now'**
  String get lastSync;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading station data…'**
  String get loading;

  /// No description provided for @offlineMessage.
  ///
  /// In en, this message translates to:
  /// **'Station data is unavailable while offline.'**
  String get offlineMessage;

  /// No description provided for @errorMessage.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorMessage;

  /// No description provided for @success.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get success;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @configurationTitle.
  ///
  /// In en, this message translates to:
  /// **'Configuration required'**
  String get configurationTitle;

  /// No description provided for @configurationMissing.
  ///
  /// In en, this message translates to:
  /// **'Supabase mode requires a valid URL and publishable key. Start with the required --dart-define values.'**
  String get configurationMissing;

  /// No description provided for @checkingSession.
  ///
  /// In en, this message translates to:
  /// **'Checking administrator session…'**
  String get checkingSession;

  /// No description provided for @signingIn.
  ///
  /// In en, this message translates to:
  /// **'Signing in…'**
  String get signingIn;

  /// No description provided for @invalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'The email address or password is incorrect.'**
  String get invalidCredentials;

  /// No description provided for @administratorRequired.
  ///
  /// In en, this message translates to:
  /// **'This account is not an active WISBIN administrator.'**
  String get administratorRequired;

  /// No description provided for @networkError.
  ///
  /// In en, this message translates to:
  /// **'Could not reach WISBIN. Check your connection and try again.'**
  String get networkError;

  /// No description provided for @noDevice.
  ///
  /// In en, this message translates to:
  /// **'No WISBIN device found'**
  String get noDevice;

  /// No description provided for @noDeviceDescription.
  ///
  /// In en, this message translates to:
  /// **'Add and activate a device before opening the dashboard.'**
  String get noDeviceDescription;

  /// No description provided for @acknowledge.
  ///
  /// In en, this message translates to:
  /// **'Acknowledge'**
  String get acknowledge;

  /// No description provided for @acknowledged.
  ///
  /// In en, this message translates to:
  /// **'Acknowledged'**
  String get acknowledged;

  /// No description provided for @commandQueued.
  ///
  /// In en, this message translates to:
  /// **'Command queued securely'**
  String get commandQueued;

  /// No description provided for @invalidCommand.
  ///
  /// In en, this message translates to:
  /// **'The command parameters are invalid.'**
  String get invalidCommand;

  /// No description provided for @commandFailed.
  ///
  /// In en, this message translates to:
  /// **'The command could not be created.'**
  String get commandFailed;

  /// No description provided for @maintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get maintenance;

  /// No description provided for @errorStatus.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get errorStatus;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
