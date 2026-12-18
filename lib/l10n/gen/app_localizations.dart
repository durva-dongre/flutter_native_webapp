import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_kn.dart';
import 'app_localizations_mr.dart';
import 'app_localizations_pa.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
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
    Locale('en'),
    Locale('hi'),
    Locale('kn'),
    Locale('mr'),
    Locale('pa'),
  ];

  /// Title of the page shown when nobody is signed in.
  ///
  /// In en, this message translates to:
  /// **'Open your TAP link'**
  String get openLinkTitle;

  /// No description provided for @openLinkBody.
  ///
  /// In en, this message translates to:
  /// **'Go to the WhatsApp message from TAP and tap the link in it. You will come back here and be ready to learn.'**
  String get openLinkBody;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navGallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get navGallery;

  /// No description provided for @navMe.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navMe;

  /// No description provided for @linkOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening your link...'**
  String get linkOpening;

  /// No description provided for @linkNotWorkingTitle.
  ///
  /// In en, this message translates to:
  /// **'This link is not working'**
  String get linkNotWorkingTitle;

  /// No description provided for @linkNotWorkingMessage.
  ///
  /// In en, this message translates to:
  /// **'Please ask for a new link on WhatsApp.'**
  String get linkNotWorkingMessage;

  /// No description provided for @buttonOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get buttonOk;

  /// No description provided for @buttonTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get buttonTryAgain;

  /// No description provided for @errorCourseNotReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'This course is not ready'**
  String get errorCourseNotReadyTitle;

  /// No description provided for @errorCourseNotReadyMessage.
  ///
  /// In en, this message translates to:
  /// **'We could not open your course. Please tell your teacher.'**
  String get errorCourseNotReadyMessage;

  /// No description provided for @errorSessionEndedTitle.
  ///
  /// In en, this message translates to:
  /// **'Please open your link again'**
  String get errorSessionEndedTitle;

  /// No description provided for @errorSessionEndedMessage.
  ///
  /// In en, this message translates to:
  /// **'Your session has ended. Open the link that TAP sent you on WhatsApp to carry on.'**
  String get errorSessionEndedMessage;

  /// No description provided for @errorWaitTitle.
  ///
  /// In en, this message translates to:
  /// **'Please wait a little'**
  String get errorWaitTitle;

  /// No description provided for @errorWaitMessage.
  ///
  /// In en, this message translates to:
  /// **'Too many tries. Wait a minute, then try again.'**
  String get errorWaitMessage;

  /// No description provided for @errorNoCourseTitle.
  ///
  /// In en, this message translates to:
  /// **'No course yet'**
  String get errorNoCourseTitle;

  /// No description provided for @errorNoCourseMessage.
  ///
  /// In en, this message translates to:
  /// **'You are not in a course yet. Ask your teacher, then try again.'**
  String get errorNoCourseMessage;

  /// No description provided for @errorNoInternetTitle.
  ///
  /// In en, this message translates to:
  /// **'No internet'**
  String get errorNoInternetTitle;

  /// No description provided for @errorNoInternetMessage.
  ///
  /// In en, this message translates to:
  /// **'Check your internet connection, then try again.'**
  String get errorNoInternetMessage;

  /// No description provided for @errorGenericTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorGenericTitle;

  /// No description provided for @errorGenericMessage.
  ///
  /// In en, this message translates to:
  /// **'We could not load this. Please try again.'**
  String get errorGenericMessage;

  /// No description provided for @errorNotFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'We could not find you'**
  String get errorNotFoundTitle;

  /// No description provided for @errorNotFoundMessage.
  ///
  /// In en, this message translates to:
  /// **'This phone number is not signed up for TAP yet. Please ask your teacher.'**
  String get errorNotFoundMessage;

  /// No description provided for @homeTitle.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get homeTitle;

  /// No description provided for @homeCourseNotReady.
  ///
  /// In en, this message translates to:
  /// **'Your course is not ready yet. Please tell your teacher.'**
  String get homeCourseNotReady;

  /// No description provided for @homeCongrats.
  ///
  /// In en, this message translates to:
  /// **'Congrats {name}!'**
  String homeCongrats(String name);

  /// No description provided for @homeActivityComplete.
  ///
  /// In en, this message translates to:
  /// **'Activity\ncomplete 🥳'**
  String get homeActivityComplete;

  /// No description provided for @homeDoneForWeek.
  ///
  /// In en, this message translates to:
  /// **'Done for the\nweek 🥳'**
  String get homeDoneForWeek;

  /// No description provided for @homeKeepWinning.
  ///
  /// In en, this message translates to:
  /// **'Keep winning'**
  String get homeKeepWinning;

  /// No description provided for @homePoints.
  ///
  /// In en, this message translates to:
  /// **'Points'**
  String get homePoints;

  /// No description provided for @homeReadyForNext.
  ///
  /// In en, this message translates to:
  /// **'Ready to continue with your next activity?'**
  String get homeReadyForNext;

  /// No description provided for @homeSeeYouNextWeek.
  ///
  /// In en, this message translates to:
  /// **'See you next week champ with a new activity video!'**
  String get homeSeeYouNextWeek;

  /// No description provided for @homeLetsGo.
  ///
  /// In en, this message translates to:
  /// **'Let\'s go 🎉'**
  String get homeLetsGo;

  /// No description provided for @homePendingQuiz.
  ///
  /// In en, this message translates to:
  /// **'Pending: Quiz'**
  String get homePendingQuiz;

  /// No description provided for @homeStartQuiz.
  ///
  /// In en, this message translates to:
  /// **'Start Quiz'**
  String get homeStartQuiz;

  /// No description provided for @homeStartActivity.
  ///
  /// In en, this message translates to:
  /// **'Start Activity'**
  String get homeStartActivity;

  /// No description provided for @homeFeedbackReady.
  ///
  /// In en, this message translates to:
  /// **'Feedback ready'**
  String get homeFeedbackReady;

  /// No description provided for @homePendingFeedback.
  ///
  /// In en, this message translates to:
  /// **'Pending: Feedback'**
  String get homePendingFeedback;

  /// No description provided for @homeFeedbackReadyText.
  ///
  /// In en, this message translates to:
  /// **'Hi champ, I saw your work! Click below to read what I think'**
  String get homeFeedbackReadyText;

  /// No description provided for @homeFeedbackWaitingText.
  ///
  /// In en, this message translates to:
  /// **'I am looking at your work. Please wait, and come back later to read my thoughts.\n\nRemember: You will only get points if you share correct work.'**
  String get homeFeedbackWaitingText;

  /// No description provided for @homeSeeFeedback.
  ///
  /// In en, this message translates to:
  /// **'Read Now'**
  String get homeSeeFeedback;

  /// No description provided for @homeCheckAgain.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get homeCheckAgain;

  /// No description provided for @homeToDoSend.
  ///
  /// In en, this message translates to:
  /// **'Pending: Submission'**
  String get homeToDoSend;

  /// No description provided for @homeSendProject.
  ///
  /// In en, this message translates to:
  /// **'Send your work'**
  String get homeSendProject;

  /// No description provided for @meSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Here’s how you’re doing this year'**
  String get meSubtitle;

  /// No description provided for @meClass.
  ///
  /// In en, this message translates to:
  /// **'Class {grade}'**
  String meClass(String grade);

  /// No description provided for @meTotalPoints.
  ///
  /// In en, this message translates to:
  /// **'Total points earned'**
  String get meTotalPoints;

  /// No description provided for @mePointsHelp.
  ///
  /// In en, this message translates to:
  /// **'Earn points by completing TAP Activities every week!'**
  String get mePointsHelp;

  /// No description provided for @meProjectsTitle.
  ///
  /// In en, this message translates to:
  /// **'Projects this year'**
  String get meProjectsTitle;

  /// No description provided for @meProjectsOfTotal.
  ///
  /// In en, this message translates to:
  /// **'/ {total} done'**
  String meProjectsOfTotal(int total);

  /// No description provided for @meNoProjects.
  ///
  /// In en, this message translates to:
  /// **'No projects yet. Finish an activity to see it here.'**
  String get meNoProjects;

  /// No description provided for @meSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get meSettings;

  /// No description provided for @switchProfileFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not switch profile. Please try again.'**
  String get switchProfileFailed;

  /// No description provided for @projectNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get projectNotStarted;

  /// No description provided for @projectFeedbackPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting for TAP Buddy’s reply'**
  String get projectFeedbackPending;

  /// No description provided for @projectFeedbackGiven.
  ///
  /// In en, this message translates to:
  /// **'Feedback given'**
  String get projectFeedbackGiven;

  /// No description provided for @projectWrongFormat.
  ///
  /// In en, this message translates to:
  /// **'Not a photo or video'**
  String get projectWrongFormat;

  /// No description provided for @projectNotSentDetail.
  ///
  /// In en, this message translates to:
  /// **'You have not sent this project yet.'**
  String get projectNotSentDetail;

  /// No description provided for @projectWaitingDetail.
  ///
  /// In en, this message translates to:
  /// **'I\'m looking at your work. Please wait. Points will be provided after feedback.'**
  String get projectWaitingDetail;

  /// No description provided for @projectValidDetail.
  ///
  /// In en, this message translates to:
  /// **'Your project is valid. Well done!'**
  String get projectValidDetail;

  /// No description provided for @projectNotValidDefault.
  ///
  /// In en, this message translates to:
  /// **'This project needs another try.'**
  String get projectNotValidDefault;

  /// No description provided for @galleryThisActivity.
  ///
  /// In en, this message translates to:
  /// **'THIS WEEK\'S ACTIVITY'**
  String get galleryThisActivity;

  /// No description provided for @galleryYourSubmission.
  ///
  /// In en, this message translates to:
  /// **'Your work'**
  String get galleryYourSubmission;

  /// No description provided for @galleryFromStudents.
  ///
  /// In en, this message translates to:
  /// **'From TAP students like you'**
  String get galleryFromStudents;

  /// No description provided for @galleryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load the Gallery. Please try again.'**
  String get galleryLoadFailed;

  /// No description provided for @galleryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No shared work yet. Be the first to share yours!'**
  String get galleryEmpty;

  /// No description provided for @galleryLoadMoreFailed.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load more. Please try again.'**
  String get galleryLoadMoreFailed;

  /// No description provided for @galleryLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get galleryLoadMore;

  /// No description provided for @galleryShareWork.
  ///
  /// In en, this message translates to:
  /// **'Share your work'**
  String get galleryShareWork;

  /// No description provided for @galleryYouShared.
  ///
  /// In en, this message translates to:
  /// **'You\'ve shared'**
  String get galleryYouShared;

  /// No description provided for @galleryVideoBy.
  ///
  /// In en, this message translates to:
  /// **'Video by {initials}'**
  String galleryVideoBy(String initials);

  /// No description provided for @galleryWorkBy.
  ///
  /// In en, this message translates to:
  /// **'Work by {initials}'**
  String galleryWorkBy(String initials);

  /// No description provided for @galleryClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get galleryClose;

  /// No description provided for @galleryPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get galleryPrevious;

  /// No description provided for @galleryNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get galleryNext;

  /// No description provided for @galleryPosition.
  ///
  /// In en, this message translates to:
  /// **'{n}/{total}'**
  String galleryPosition(int n, int total);

  /// No description provided for @gallerySwipe.
  ///
  /// In en, this message translates to:
  /// **'Swipe to see more'**
  String get gallerySwipe;

  /// No description provided for @galleryWantToShare.
  ///
  /// In en, this message translates to:
  /// **'Want to share your work too?'**
  String get galleryWantToShare;

  /// No description provided for @galleryWantToTry.
  ///
  /// In en, this message translates to:
  /// **'Want to try making this yourself?'**
  String get galleryWantToTry;

  /// No description provided for @galleryOpenVideo.
  ///
  /// In en, this message translates to:
  /// **'Open video'**
  String get galleryOpenVideo;

  /// No description provided for @profileNotYou.
  ///
  /// In en, this message translates to:
  /// **'Not {name}? Switch to your profile'**
  String profileNotYou(String name);

  /// No description provided for @profileSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch Profile'**
  String get profileSwitch;

  /// No description provided for @profileSwitchButton.
  ///
  /// In en, this message translates to:
  /// **'Switch profile'**
  String get profileSwitchButton;

  /// No description provided for @profileSheetSwitch.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get profileSheetSwitch;

  /// No description provided for @subjectScience.
  ///
  /// In en, this message translates to:
  /// **'Science'**
  String get subjectScience;

  /// No description provided for @subjectArts.
  ///
  /// In en, this message translates to:
  /// **'Art'**
  String get subjectArts;

  /// No description provided for @subjectCoding.
  ///
  /// In en, this message translates to:
  /// **'Coding'**
  String get subjectCoding;

  /// No description provided for @subjectFinLit.
  ///
  /// In en, this message translates to:
  /// **'Financial Literacy'**
  String get subjectFinLit;

  /// No description provided for @profileSheetSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get profileSheetSelected;

  /// No description provided for @profilePickPrompt.
  ///
  /// In en, this message translates to:
  /// **'Who is learning with me today?'**
  String get profilePickPrompt;

  /// No description provided for @profilesNone.
  ///
  /// In en, this message translates to:
  /// **'No student profiles found for this account.'**
  String get profilesNone;

  /// No description provided for @profilesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load profiles. Please try again.'**
  String get profilesLoadFailed;

  /// No description provided for @profileLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load that profile. Please try again.'**
  String get profileLoadFailed;

  /// No description provided for @profileStudent.
  ///
  /// In en, this message translates to:
  /// **'Student'**
  String get profileStudent;

  /// No description provided for @profileSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected ✓'**
  String get profileSelected;

  /// No description provided for @profileSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get profileSelect;

  /// No description provided for @welcomeThere.
  ///
  /// In en, this message translates to:
  /// **'there'**
  String get welcomeThere;

  /// No description provided for @buttonContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get buttonContinue;

  /// No description provided for @splashWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome to TAP!'**
  String get splashWelcome;

  /// No description provided for @splashBroughtBy.
  ///
  /// In en, this message translates to:
  /// **'Brought to you by MCD Delhi'**
  String get splashBroughtBy;

  /// No description provided for @splashGovt.
  ///
  /// In en, this message translates to:
  /// **'Govt. of Delhi x TAP Initiative'**
  String get splashGovt;

  /// No description provided for @errorPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorPageTitle;

  /// No description provided for @errorPageMessage.
  ///
  /// In en, this message translates to:
  /// **'We had trouble loading this page. Please check your internet connection and try again.'**
  String get errorPageMessage;

  /// No description provided for @errorPageButton.
  ///
  /// In en, this message translates to:
  /// **'Try Again'**
  String get errorPageButton;

  /// No description provided for @errorPageDesktopTitle.
  ///
  /// In en, this message translates to:
  /// **'Hi Champ!\nThe app is not working right now.'**
  String get errorPageDesktopTitle;

  /// No description provided for @errorPageDesktopMessage.
  ///
  /// In en, this message translates to:
  /// **'Looks like you\'re offline. Click below to try again.'**
  String get errorPageDesktopMessage;

  /// No description provided for @errorPageDesktopButton.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get errorPageDesktopButton;

  /// No description provided for @headerHi.
  ///
  /// In en, this message translates to:
  /// **'Hi {name} 👋'**
  String headerHi(String name);

  /// No description provided for @loadingDefault.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loadingDefault;

  /// No description provided for @buttonRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get buttonRetry;

  /// No description provided for @settingsPersonal.
  ///
  /// In en, this message translates to:
  /// **'Your details'**
  String get settingsPersonal;

  /// No description provided for @settingsFirstName.
  ///
  /// In en, this message translates to:
  /// **'First name'**
  String get settingsFirstName;

  /// No description provided for @settingsLastName.
  ///
  /// In en, this message translates to:
  /// **'Last name'**
  String get settingsLastName;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsSibling.
  ///
  /// In en, this message translates to:
  /// **'Is a brother or sister also using TAP?'**
  String get settingsSibling;

  /// No description provided for @settingsYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get settingsYes;

  /// No description provided for @settingsNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get settingsNo;

  /// No description provided for @settingsPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get settingsPhone;

  /// No description provided for @settingsVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get settingsVerified;

  /// No description provided for @classFileReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read that file. Please try again.'**
  String get classFileReadFailed;

  /// No description provided for @classFileAccessFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t access that. Please try again.'**
  String get classFileAccessFailed;

  /// No description provided for @classTodaysActivity.
  ///
  /// In en, this message translates to:
  /// **'TODAY\'S ACTIVITY 🏎️🏎️'**
  String get classTodaysActivity;

  /// No description provided for @classStep.
  ///
  /// In en, this message translates to:
  /// **'STEP {n}/{total}'**
  String classStep(int n, int total);

  /// No description provided for @classWillCheck.
  ///
  /// In en, this message translates to:
  /// **'I will check for: {criteria}'**
  String classWillCheck(String criteria);

  /// No description provided for @classFileLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load that file. Please try picking it again.'**
  String get classFileLoadFailed;

  /// No description provided for @classHintText.
  ///
  /// In en, this message translates to:
  /// **'Type your answer here...'**
  String get classHintText;

  /// No description provided for @classHintAudio.
  ///
  /// In en, this message translates to:
  /// **'Type or transcribe your answer here...'**
  String get classHintAudio;

  /// No description provided for @classShareSubmission.
  ///
  /// In en, this message translates to:
  /// **'Share submission'**
  String get classShareSubmission;

  /// No description provided for @classSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get classSubmit;

  /// No description provided for @classSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get classSent;

  /// No description provided for @classDoLater.
  ///
  /// In en, this message translates to:
  /// **'I\'ll do it later'**
  String get classDoLater;

  /// No description provided for @classFriendsSent.
  ///
  /// In en, this message translates to:
  /// **'Friends sent 👀'**
  String get classFriendsSent;

  /// No description provided for @classFriendsSaid.
  ///
  /// In en, this message translates to:
  /// **'See what your friends wrote 👀'**
  String get classFriendsSaid;

  /// No description provided for @classSeeFriends.
  ///
  /// In en, this message translates to:
  /// **'See what your friends made 👀'**
  String get classSeeFriends;

  /// No description provided for @classKindEmoji.
  ///
  /// In en, this message translates to:
  /// **'👉 Emoji'**
  String get classKindEmoji;

  /// No description provided for @classKindText.
  ///
  /// In en, this message translates to:
  /// **'💬 Text'**
  String get classKindText;

  /// No description provided for @classKindAudio.
  ///
  /// In en, this message translates to:
  /// **'🎤 Audio'**
  String get classKindAudio;

  /// No description provided for @classKindTextAudio.
  ///
  /// In en, this message translates to:
  /// **'💬 Text / 🎤 Audio'**
  String get classKindTextAudio;

  /// No description provided for @classKindPhoto.
  ///
  /// In en, this message translates to:
  /// **'📸 Photo'**
  String get classKindPhoto;

  /// No description provided for @classKindVideo.
  ///
  /// In en, this message translates to:
  /// **'🎥 Video'**
  String get classKindVideo;

  /// No description provided for @classKindPhotoVideo.
  ///
  /// In en, this message translates to:
  /// **'📸 Photo / 🎥 Video'**
  String get classKindPhotoVideo;

  /// No description provided for @classHowToSubmit.
  ///
  /// In en, this message translates to:
  /// **'How to submit'**
  String get classHowToSubmit;

  /// No description provided for @classCheck.
  ///
  /// In en, this message translates to:
  /// **'Check: {criteria}'**
  String classCheck(String criteria);

  /// No description provided for @classScore.
  ///
  /// In en, this message translates to:
  /// **'Score: {score}'**
  String classScore(String score);

  /// No description provided for @classNoSubmissionPoints.
  ///
  /// In en, this message translates to:
  /// **'No submission points were added for this attempt.'**
  String get classNoSubmissionPoints;

  /// No description provided for @classCongratsName.
  ///
  /// In en, this message translates to:
  /// **'Congratulations {name}! 🥳'**
  String classCongratsName(String name);

  /// No description provided for @classPointsPill.
  ///
  /// In en, this message translates to:
  /// **'+{points} points'**
  String classPointsPill(int points);

  /// No description provided for @classSubmissionHelp.
  ///
  /// In en, this message translates to:
  /// **'Submission Help'**
  String get classSubmissionHelp;

  /// No description provided for @classWantToContinue.
  ///
  /// In en, this message translates to:
  /// **'Want to continue?'**
  String get classWantToContinue;

  /// No description provided for @classStartNext.
  ///
  /// In en, this message translates to:
  /// **'Start the next activity when you are ready.'**
  String get classStartNext;

  /// No description provided for @classLetsGo.
  ///
  /// In en, this message translates to:
  /// **'Let\'s go'**
  String get classLetsGo;

  /// No description provided for @classMaybeLater.
  ///
  /// In en, this message translates to:
  /// **'Maybe later'**
  String get classMaybeLater;

  /// No description provided for @classBackHome.
  ///
  /// In en, this message translates to:
  /// **'Back to home'**
  String get classBackHome;

  /// No description provided for @classCourseComplete.
  ///
  /// In en, this message translates to:
  /// **'Course complete! 🎉'**
  String get classCourseComplete;

  /// No description provided for @classCourseCompleteBody.
  ///
  /// In en, this message translates to:
  /// **'You completed every activity in this course.'**
  String get classCourseCompleteBody;

  /// No description provided for @classWatchAnother.
  ///
  /// In en, this message translates to:
  /// **'Watch another video?'**
  String get classWatchAnother;

  /// No description provided for @classYoullEarn.
  ///
  /// In en, this message translates to:
  /// **'YOU\'LL EARN'**
  String get classYoullEarn;

  /// No description provided for @classDidWell.
  ///
  /// In en, this message translates to:
  /// **'You did really well! 🎉'**
  String get classDidWell;

  /// No description provided for @classFinishedForNow.
  ///
  /// In en, this message translates to:
  /// **'You\'ve finished your activities for now. Come back soon for the next one!'**
  String get classFinishedForNow;

  /// No description provided for @classTodaysPicture.
  ///
  /// In en, this message translates to:
  /// **'Today’s puzzle'**
  String get classTodaysPicture;

  /// No description provided for @classPictureUnlocked.
  ///
  /// In en, this message translates to:
  /// **'Congratulations !!🎉 You have unlocked today\'s picture'**
  String get classPictureUnlocked;

  /// No description provided for @classPictureLocked.
  ///
  /// In en, this message translates to:
  /// **'Finish each step to open today\'s secret picture! ✨'**
  String get classPictureLocked;

  /// No description provided for @classPictureSemantics.
  ///
  /// In en, this message translates to:
  /// **'Today\'s picture, {n} of 4 pieces'**
  String classPictureSemantics(int n);

  /// No description provided for @classPanelPieces0.
  ///
  /// In en, this message translates to:
  /// **'Finish each step to collect all the puzzle pieces!'**
  String get classPanelPieces0;

  /// No description provided for @classPanelPieces1.
  ///
  /// In en, this message translates to:
  /// **'1 piece open! 🎉\nSend your work to open piece 2'**
  String get classPanelPieces1;

  /// No description provided for @classPanelPieces2.
  ///
  /// In en, this message translates to:
  /// **'2 of 4 pieces collected — halfway!'**
  String get classPanelPieces2;

  /// No description provided for @classPanelPieces3.
  ///
  /// In en, this message translates to:
  /// **'3 of 4 pieces uncovered. Almost there!'**
  String get classPanelPieces3;

  /// No description provided for @classPanelOneQuiz.
  ///
  /// In en, this message translates to:
  /// **'1 piece unlocked! 🎉\nComplete the quiz to unlock piece 2'**
  String get classPanelOneQuiz;

  /// No description provided for @classPanelTwoSend.
  ///
  /// In en, this message translates to:
  /// **'Halfway there! 2 pieces open\nAdd your work to open piece 3.'**
  String get classPanelTwoSend;

  /// No description provided for @classPanelJustOne.
  ///
  /// In en, this message translates to:
  /// **'Just 1 piece left!\nSee your results to unlock it.'**
  String get classPanelJustOne;

  /// No description provided for @classPanelComplete.
  ///
  /// In en, this message translates to:
  /// **'Congratulations!!! 🥳\nYou completed the puzzle!\nYou did a great job, champion! I am so proud of you 👏'**
  String get classPanelComplete;

  /// No description provided for @classQuizQuestion.
  ///
  /// In en, this message translates to:
  /// **'Q{n}. {question}'**
  String classQuizQuestion(int n, String question);

  /// No description provided for @classConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get classConfirm;

  /// No description provided for @classCorrectPoints.
  ///
  /// In en, this message translates to:
  /// **'Correct! +{points} points'**
  String classCorrectPoints(int points);

  /// No description provided for @classCorrect.
  ///
  /// In en, this message translates to:
  /// **'Correct Answer!'**
  String get classCorrect;

  /// No description provided for @classToastPoints.
  ///
  /// In en, this message translates to:
  /// **'+{points} points'**
  String classToastPoints(int points);

  /// No description provided for @classNotQuite.
  ///
  /// In en, this message translates to:
  /// **'Oh no champ 😭'**
  String get classNotQuite;

  /// No description provided for @classCorrectAnswerIs.
  ///
  /// In en, this message translates to:
  /// **'Correct answer: {answer}'**
  String classCorrectAnswerIs(String answer);

  /// No description provided for @classQuizDone.
  ///
  /// In en, this message translates to:
  /// **'Quiz done!'**
  String get classQuizDone;

  /// No description provided for @classQuizScore.
  ///
  /// In en, this message translates to:
  /// **'You got {correct} out of {total} correct.'**
  String classQuizScore(int correct, int total);

  /// No description provided for @classWatchVideo.
  ///
  /// In en, this message translates to:
  /// **'Watch the video 📹 below to earn *10 points* 🪙👇👇👇'**
  String get classWatchVideo;

  /// No description provided for @chatWatchFull.
  ///
  /// In en, this message translates to:
  /// **'Champ watch the full video till end to win points 🪙'**
  String get chatWatchFull;

  /// No description provided for @classWatchTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch: {title}'**
  String classWatchTitle(String title);

  /// No description provided for @classTapBuddy.
  ///
  /// In en, this message translates to:
  /// **'TAP Buddy'**
  String get classTapBuddy;

  /// No description provided for @chatSaveVideoFailed.
  ///
  /// In en, this message translates to:
  /// **'We could not save that you watched the video. Please check your connection and retry.'**
  String get chatSaveVideoFailed;

  /// No description provided for @chatVideoReward.
  ///
  /// In en, this message translates to:
  /// **'Wow! That’s amazing {name} 🤩, you just earned {points} points🪙 for watching the video 🥳🥳🥳\n\nNow it’s time to make your project 🌟'**
  String chatVideoReward(String name, int points);

  /// No description provided for @chatTryPractice.
  ///
  /// In en, this message translates to:
  /// **'That\'s a good try — let\'s keep practicing this one.'**
  String get chatTryPractice;

  /// No description provided for @chatBackHome.
  ///
  /// In en, this message translates to:
  /// **'Back to Home'**
  String get chatBackHome;

  /// No description provided for @chatValidDefault.
  ///
  /// In en, this message translates to:
  /// **'Great work! Your project is valid ✅'**
  String get chatValidDefault;

  /// No description provided for @chatYesYesYes.
  ///
  /// In en, this message translates to:
  /// **'Yes Yes Yes 😍'**
  String get chatYesYesYes;

  /// No description provided for @chatSendCorrected.
  ///
  /// In en, this message translates to:
  /// **'{reason}\n\nNo worries, just send it again!'**
  String chatSendCorrected(String reason);

  /// No description provided for @chatReadyShare.
  ///
  /// In en, this message translates to:
  /// **'Great quiz! 🎉 Ready to send your work now?'**
  String get chatReadyShare;

  /// No description provided for @chatFileTooBig.
  ///
  /// In en, this message translates to:
  /// **'That file is too big 😅\nPlease choose a smaller photo or a shorter video.'**
  String get chatFileTooBig;

  /// No description provided for @chatSubmitAgain.
  ///
  /// In en, this message translates to:
  /// **'Submit Again'**
  String get chatSubmitAgain;

  /// No description provided for @chatAlreadySent.
  ///
  /// In en, this message translates to:
  /// **'You already sent this work. Let\'s go on! 💪'**
  String get chatAlreadySent;

  /// No description provided for @chatSendWorkFailed.
  ///
  /// In en, this message translates to:
  /// **'We could not send your work. Please check your connection and retry.'**
  String get chatSendWorkFailed;

  /// No description provided for @chatSaveSubmissionFailed.
  ///
  /// In en, this message translates to:
  /// **'We could not save your completed submission. Please check your connection and retry.'**
  String get chatSaveSubmissionFailed;

  /// No description provided for @chatProTip.
  ///
  /// In en, this message translates to:
  /// **'Pro tip: Take the photo in good lighting and make sure your whole work is in it 📸.\n\nI can’t wait to see what you made! 🤩 You can do this! 💪'**
  String get chatProTip;

  /// No description provided for @chatQuizComplete.
  ///
  /// In en, this message translates to:
  /// **'Quiz complete!'**
  String get chatQuizComplete;

  /// No description provided for @chatStartQuiz.
  ///
  /// In en, this message translates to:
  /// **'Let’s start the {unit} Quiz🚀🚀🚀'**
  String chatStartQuiz(String unit);

  /// No description provided for @chatQuizButton.
  ///
  /// In en, this message translates to:
  /// **'Quiz'**
  String get chatQuizButton;

  /// No description provided for @chatTodayPlay.
  ///
  /// In en, this message translates to:
  /// **'Today we will build with {unit}!\nWatch a short video, then make your own project.'**
  String chatTodayPlay(String unit);

  /// No description provided for @chatWatchButton.
  ///
  /// In en, this message translates to:
  /// **'Watch video'**
  String get chatWatchButton;

  /// No description provided for @chatSaveQuizFailed.
  ///
  /// In en, this message translates to:
  /// **'We could not save your quiz result. Please check your connection and retry.'**
  String get chatSaveQuizFailed;

  /// No description provided for @chatSaveSubmissionStill.
  ///
  /// In en, this message translates to:
  /// **'Still could not save your submission progress. Please check your connection and retry.'**
  String get chatSaveSubmissionStill;

  /// No description provided for @chatSaveVideoStill.
  ///
  /// In en, this message translates to:
  /// **'We still could not save the video checkpoint. Please check your connection and retry.'**
  String get chatSaveVideoStill;

  /// No description provided for @chatSaveGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong saving your progress.'**
  String get chatSaveGeneric;

  /// No description provided for @chatLaterEcho.
  ///
  /// In en, this message translates to:
  /// **'I\'ll do it later 🕒'**
  String get chatLaterEcho;

  /// No description provided for @chatPraise.
  ///
  /// In en, this message translates to:
  /// **'I am SO proud of you {name} 🥹 That\'s the spirit! [+{points} pts]'**
  String chatPraise(String name, int points);

  /// No description provided for @classPictureFullTitle.
  ///
  /// In en, this message translates to:
  /// **'You completed the whole puzzle! 🥳'**
  String get classPictureFullTitle;

  /// No description provided for @classPictureFullBody.
  ///
  /// In en, this message translates to:
  /// **'You finished all 4 steps. Great job, champ!'**
  String get classPictureFullBody;

  /// No description provided for @classPicturePartTitle.
  ///
  /// In en, this message translates to:
  /// **'{n} of 4 pieces opened'**
  String classPicturePartTitle(int n);

  /// No description provided for @classPicturePartBody.
  ///
  /// In en, this message translates to:
  /// **'Finish each step to open the whole picture'**
  String get classPicturePartBody;

  /// No description provided for @chatVideoRepeat.
  ///
  /// In en, this message translates to:
  /// **'Points are given only the first time you watch the video 🎬\n\nNow it’s time to do the activity submission 🌟'**
  String get chatVideoRepeat;

  /// No description provided for @chatSendCorrectedOnly.
  ///
  /// In en, this message translates to:
  /// **'Hi {name} 👋\nI couldn’t check your work 🥺 The photo was a bit blurry, or it wasn’t from today’s activity.\n\nNo worries, just send it again!'**
  String chatSendCorrectedOnly(String name);

  /// TAP Buddy, a work that is not valid (Figma M-C25A). The points are the config's.
  ///
  /// In en, this message translates to:
  /// **'*Oh no {name}!!!*💔\nYou did not submit the work correctly🥺\n\nYou will get {points} points only if you submit your work as photo/video📷\n\nI know you will do better next time 💪'**
  String chatWrongSubmission(String name, int points);

  /// The same, when the points are not known.
  ///
  /// In en, this message translates to:
  /// **'*Oh no {name}!!!*💔\nYou did not submit the work correctly🥺\n\nYou will get points only if you submit your work as photo/video📷\n\nI know you will do better next time 💪'**
  String chatWrongSubmissionNoPoints(String name);

  /// No description provided for @profileWelcome.
  ///
  /// In en, this message translates to:
  /// **'Hi Champ! I am TAP Buddy 😊'**
  String get profileWelcome;

  /// No description provided for @profileClass.
  ///
  /// In en, this message translates to:
  /// **'Class {grade}'**
  String profileClass(String grade);

  /// No description provided for @classStepWatch.
  ///
  /// In en, this message translates to:
  /// **'Watch'**
  String get classStepWatch;

  /// No description provided for @classStepMake.
  ///
  /// In en, this message translates to:
  /// **'Make'**
  String get classStepMake;

  /// Design M-C03, the step bar: the Make step the student put off until after the quiz
  ///
  /// In en, this message translates to:
  /// **'Make (later)'**
  String get classStepMakeLater;

  /// No description provided for @classStepQuiz.
  ///
  /// In en, this message translates to:
  /// **'Quiz'**
  String get classStepQuiz;

  /// No description provided for @classStepResults.
  ///
  /// In en, this message translates to:
  /// **'Result'**
  String get classStepResults;

  /// No description provided for @classGreatJob.
  ///
  /// In en, this message translates to:
  /// **'You did a great job, champion!'**
  String get classGreatJob;

  /// No description provided for @chatSubmissionProud.
  ///
  /// In en, this message translates to:
  /// **'I am so proud of you {name}🤩👑'**
  String chatSubmissionProud(String name);

  /// Welcome screen, the class is known (copy sheet TXT-0113).
  ///
  /// In en, this message translates to:
  /// **'Welcome back, {name}!\nYou\'re now in Class {grade}! Let\'s see what\'s new.'**
  String welcomeHeading(String name, String grade);

  /// The same, when the class is not known.
  ///
  /// In en, this message translates to:
  /// **'Welcome back, {name}!\nLet\'s see what\'s new.'**
  String welcomeHeadingNoClass(String name);

  /// No description provided for @headerPoints.
  ///
  /// In en, this message translates to:
  /// **'{points, plural, =1{1 Point} other{{points} Points}}'**
  String headerPoints(int points);

  /// No description provided for @chatLaterReply.
  ///
  /// In en, this message translates to:
  /// **'No problem, {name}! Let\'s do the quiz first 🧠 You can send your work after.'**
  String chatLaterReply(String name);

  /// No description provided for @classAddMyWork.
  ///
  /// In en, this message translates to:
  /// **'Add your work 📷'**
  String get classAddMyWork;

  /// No description provided for @classCheckBeforeSending.
  ///
  /// In en, this message translates to:
  /// **'Check your work before sending'**
  String get classCheckBeforeSending;

  /// No description provided for @classSendToBuddy.
  ///
  /// In en, this message translates to:
  /// **'Send to TAP Buddy'**
  String get classSendToBuddy;

  /// No description provided for @classChangeFile.
  ///
  /// In en, this message translates to:
  /// **'Change file'**
  String get classChangeFile;

  /// No description provided for @classRightPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo · right kind for this activity'**
  String get classRightPhoto;

  /// No description provided for @classRightVideo.
  ///
  /// In en, this message translates to:
  /// **'Video · right kind for this activity'**
  String get classRightVideo;

  /// No description provided for @classSendingPercent.
  ///
  /// In en, this message translates to:
  /// **'Sending… {percent}%'**
  String classSendingPercent(int percent);

  /// No description provided for @classPhotoNeeded.
  ///
  /// In en, this message translates to:
  /// **'1 photo needed'**
  String get classPhotoNeeded;

  /// No description provided for @classVideoNeeded.
  ///
  /// In en, this message translates to:
  /// **'1 video needed'**
  String get classVideoNeeded;

  /// No description provided for @classPhotoOrVideoNeeded.
  ///
  /// In en, this message translates to:
  /// **'1 photo or video needed'**
  String get classPhotoOrVideoNeeded;

  /// No description provided for @classNotAPhoto.
  ///
  /// In en, this message translates to:
  /// **'Oh no champ! 😞 This is not a photo. Try another one 🙂'**
  String get classNotAPhoto;

  /// No description provided for @classNotAVideo.
  ///
  /// In en, this message translates to:
  /// **'Oh no champ! 😞 This is not a video. Try another one 🙂'**
  String get classNotAVideo;

  /// No description provided for @classNeedHelp.
  ///
  /// In en, this message translates to:
  /// **'Need help? 🙋'**
  String get classNeedHelp;

  /// No description provided for @chatResultsHi.
  ///
  /// In en, this message translates to:
  /// **'Hi {name} 👋🤩,\nI looked at the work you sent me!\nHere is what I think 👀'**
  String chatResultsHi(String name);

  /// No description provided for @chatResultsAsk.
  ///
  /// In en, this message translates to:
  /// **'Great job {name}!\nDo you want to know the total points you collected so far?'**
  String chatResultsAsk(String name);

  /// No description provided for @chatWaitingHi.
  ///
  /// In en, this message translates to:
  /// **'Hey {name}! 🥳🎉\nThanks for sending me your work.'**
  String chatWaitingHi(String name);

  /// No description provided for @chatWaitingStill.
  ///
  /// In en, this message translates to:
  /// **'I am still checking it and will share my thoughts with you real soon! 🌟'**
  String get chatWaitingStill;

  /// No description provided for @chatWaitingKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep completing the activities and share your work to win more! 💎\n\nI will meet you again ✌️\n\nByeeee 👋👋'**
  String get chatWaitingKeep;

  /// No description provided for @classActivityPoints.
  ///
  /// In en, this message translates to:
  /// **'Activity Points'**
  String get classActivityPoints;

  /// No description provided for @classYourPoints.
  ///
  /// In en, this message translates to:
  /// **'Your points'**
  String get classYourPoints;

  /// No description provided for @classOfflineTitle.
  ///
  /// In en, this message translates to:
  /// **'Hi {name}!\nThe app is not working right now.'**
  String classOfflineTitle(String name);

  /// No description provided for @classOfflineHint.
  ///
  /// In en, this message translates to:
  /// **'Looks like your internet is off. Tap the button below to try again.'**
  String get classOfflineHint;

  /// No description provided for @headerAskTap.
  ///
  /// In en, this message translates to:
  /// **'Ask TAP'**
  String get headerAskTap;

  /// No description provided for @headerAskTapBuddy.
  ///
  /// In en, this message translates to:
  /// **'Ask TAP Buddy'**
  String get headerAskTapBuddy;

  /// No description provided for @askTapTitle.
  ///
  /// In en, this message translates to:
  /// **'TAP Buddy'**
  String get askTapTitle;

  /// No description provided for @askTapSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your learning didi'**
  String get askTapSubtitle;

  /// No description provided for @askTapToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get askTapToday;

  /// No description provided for @askTapHello.
  ///
  /// In en, this message translates to:
  /// **'Hello {name}!\nHow may I help you?'**
  String askTapHello(String name);

  /// No description provided for @askTapHint.
  ///
  /// In en, this message translates to:
  /// **'Type here...'**
  String get askTapHint;

  /// No description provided for @askTapBusy.
  ///
  /// In en, this message translates to:
  /// **'I need a short rest 😅 Please ask me again in a little while.'**
  String get askTapBusy;

  /// No description provided for @askTapFailed.
  ///
  /// In en, this message translates to:
  /// **'I could not answer right now. Please try again.'**
  String get askTapFailed;

  /// No description provided for @askTapBack.
  ///
  /// In en, this message translates to:
  /// **'Back to activity'**
  String get askTapBack;

  /// No description provided for @chatQuizEnd.
  ///
  /// In en, this message translates to:
  /// **'You are very smart {name}!🤩\nYou answered *{correct}/{total}* questions correctly🥳 and earned *{points} points* 🪙 in total!😱💃\n\nAmazing champ!🙂'**
  String chatQuizEnd(String name, int correct, int total, int points);

  /// Quiz end, 0 to 2 answers right (product team, 8 Dec). More than 2 right: chatQuizEnd.
  ///
  /// In en, this message translates to:
  /// **'You gave your best {name}!🙂\nYou answered *{correct}/{total}* questions correctly and earned *{points} points* 🪙 in total!😱💃\n\nI know you will do better next time 🤩'**
  String chatQuizEndLow(String name, int correct, int total, int points);

  /// No description provided for @galleryNotHere.
  ///
  /// In en, this message translates to:
  /// **'Your work isn\'t here yet'**
  String get galleryNotHere;

  /// No description provided for @galleryNotHereBody.
  ///
  /// In en, this message translates to:
  /// **'Share your work to show it to TAP students.'**
  String get galleryNotHereBody;

  /// Gallery, not shared yet (design M-GA-02) without the timer part of the sentence. The points are the Worker's submission points.
  ///
  /// In en, this message translates to:
  /// **'Share it to earn +{points} points and show it to TAP students.'**
  String galleryNotHerePoints(int points);

  /// Gallery viewer, not shared yet (design M-GA-03b) without the timer part of the sentence.
  ///
  /// In en, this message translates to:
  /// **'Share it to earn +{points} points.'**
  String galleryWantToSharePoints(int points);

  /// No description provided for @galleryYouSuffix.
  ///
  /// In en, this message translates to:
  /// **'{name} (You)'**
  String galleryYouSuffix(String name);

  /// No description provided for @galleryFromStudentsSub.
  ///
  /// In en, this message translates to:
  /// **'Class {grade} · Shared from schools across TAP'**
  String galleryFromStudentsSub(String grade);

  /// No description provided for @meWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome, {name} 👋'**
  String meWelcome(String name);

  /// No description provided for @meSubtitleNew.
  ///
  /// In en, this message translates to:
  /// **'Let\'s start your TAP journey'**
  String get meSubtitleNew;

  /// No description provided for @meMyLevel.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get meMyLevel;

  /// No description provided for @meYourLevel.
  ///
  /// In en, this message translates to:
  /// **'Your level'**
  String get meYourLevel;

  /// No description provided for @meSkillsTitle.
  ///
  /// In en, this message translates to:
  /// **'You’re getting better at'**
  String get meSkillsTitle;

  /// No description provided for @meSkillsNone.
  ///
  /// In en, this message translates to:
  /// **'Skills you get good at will show up here'**
  String get meSkillsNone;

  /// No description provided for @meSkill1.
  ///
  /// In en, this message translates to:
  /// **'💡 Making new things'**
  String get meSkill1;

  /// No description provided for @meSkill2.
  ///
  /// In en, this message translates to:
  /// **'🧩 Solving tricky problems'**
  String get meSkill2;

  /// No description provided for @meSkill3.
  ///
  /// In en, this message translates to:
  /// **'🗣️ Sharing ideas'**
  String get meSkill3;

  /// No description provided for @meSkill4.
  ///
  /// In en, this message translates to:
  /// **'⏰ Being on time'**
  String get meSkill4;

  /// No description provided for @meLevelPoints.
  ///
  /// In en, this message translates to:
  /// **'{label} points'**
  String meLevelPoints(String label);

  /// No description provided for @meMorePoints.
  ///
  /// In en, this message translates to:
  /// **'You need {n} more points for {name}'**
  String meMorePoints(int n, String name);

  /// No description provided for @meFirstActivity.
  ///
  /// In en, this message translates to:
  /// **'Finish your first activity to start earning points'**
  String get meFirstActivity;

  /// No description provided for @mePointsHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'What are points?'**
  String get mePointsHelpTitle;

  /// No description provided for @meStartActivity.
  ///
  /// In en, this message translates to:
  /// **'Start Activity'**
  String get meStartActivity;

  /// No description provided for @meShareSubmission.
  ///
  /// In en, this message translates to:
  /// **'Send your work'**
  String get meShareSubmission;

  /// No description provided for @meStartQuiz.
  ///
  /// In en, this message translates to:
  /// **'Start Quiz'**
  String get meStartQuiz;

  /// No description provided for @meCheckFeedback.
  ///
  /// In en, this message translates to:
  /// **'Check Feedback'**
  String get meCheckFeedback;

  /// No description provided for @meReshareSubmission.
  ///
  /// In en, this message translates to:
  /// **'Reshare Submission'**
  String get meReshareSubmission;

  /// No description provided for @meProjectsHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a project to see your work and TAP Buddy’s reply 👆'**
  String get meProjectsHint;

  /// No description provided for @meYouAreHere.
  ///
  /// In en, this message translates to:
  /// **'You are here'**
  String get meYouAreHere;

  /// No description provided for @meJourneyStart.
  ///
  /// In en, this message translates to:
  /// **'🚩 Start of this year'**
  String get meJourneyStart;

  /// No description provided for @meUpNext.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get meUpNext;

  /// No description provided for @meUnlocksSoon.
  ///
  /// In en, this message translates to:
  /// **'Unlocks soon'**
  String get meUnlocksSoon;

  /// No description provided for @meProjectN.
  ///
  /// In en, this message translates to:
  /// **'Project {n}'**
  String meProjectN(int n);

  /// No description provided for @projectSeeMyWork.
  ///
  /// In en, this message translates to:
  /// **'See my work'**
  String get projectSeeMyWork;

  /// No description provided for @projectShared.
  ///
  /// In en, this message translates to:
  /// **'Shared {date}'**
  String projectShared(String date);

  /// No description provided for @projectThinks.
  ///
  /// In en, this message translates to:
  /// **'What TAP Buddy thinks'**
  String get projectThinks;

  /// No description provided for @projectThinksWaiting.
  ///
  /// In en, this message translates to:
  /// **'I\'m still looking at your work. I\'ll share what I think very soon!'**
  String get projectThinksWaiting;

  /// No description provided for @projectWarning.
  ///
  /// In en, this message translates to:
  /// **'You’ll get points only when you send your work as a photo or video 📷\nI know you’ll do better next time 💪'**
  String get projectWarning;

  /// No description provided for @projectSendAgain.
  ///
  /// In en, this message translates to:
  /// **'Send again'**
  String get projectSendAgain;

  /// Design M-ME-04, Settings. Screen only: nothing is saved yet
  ///
  /// In en, this message translates to:
  /// **'Ask a grown-up before changing these'**
  String get settingsSheetSubtitle;

  /// Design M-ME-04, Settings. Screen only: nothing is saved yet
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get settingsAppLanguage;

  /// Design M-ME-04, Settings. Screen only: nothing is saved yet
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get settingsLangOther;

  /// Design M-ME-04, Settings. Screen only: nothing is saved yet)
  ///
  /// In en, this message translates to:
  /// **'Read messages aloud'**
  String get settingsReadAloud;

  /// Design M-ME-04, Settings. Screen only: nothing is saved yet)
  ///
  /// In en, this message translates to:
  /// **'Buddy reads every message out loud'**
  String get settingsReadAloudHint;

  /// Design M-ME-04, Settings. Screen only: nothing is saved yet)
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// Design M-ME-04, Settings. Screen only: nothing is saved yet)
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get settingsThemeDefault;

  /// Design M-ME-04, Settings. Screen only: nothing is saved yet)
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// Design M-ME-04, Settings. Screen only: nothing is saved yet)
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// Design M-ME-04, Settings. Screen only: nothing is saved yet)
  ///
  /// In en, this message translates to:
  /// **'Your account'**
  String get settingsAccount;

  /// Design M-ME-04, Settings. Screen only: nothing is saved yet)
  ///
  /// In en, this message translates to:
  /// **'Hi {name}! Want to take a break or delete your account forever? Ask a grown-up first, then do it here.'**
  String settingsAccountBody(String name);

  /// Design M-ME-04, Settings. Screen only: nothing is saved yet)
  ///
  /// In en, this message translates to:
  /// **'Deactivate Account'**
  String get settingsDeactivate;

  /// Design M-ME-04, Settings. Screen only: nothing is saved yet)
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get settingsDelete;

  /// Design M-ME-03, Edit profile. Screen only: nothing is saved yet)
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfile;

  /// Design M-ME-03, Edit profile. Screen only: nothing is saved yet)
  ///
  /// In en, this message translates to:
  /// **'Update your details'**
  String get editProfileSubtitle;

  /// Design M-ME-03, Edit profile. Saves the name and language.
  ///
  /// In en, this message translates to:
  /// **'Save and continue'**
  String get editUpdate;

  /// Edit profile: shown when the save fails (no network, or too many tries). Not in the Figma yet.
  ///
  /// In en, this message translates to:
  /// **'We could not save your changes. Please try again in a minute.'**
  String get editProfileSaveFailed;

  /// Design M-ME-01 and M-ME-02, Me. The projects left come from the journey; the year from the date
  ///
  /// In en, this message translates to:
  /// **'Halfway there! Finish {n} more projects to complete TAP activities 💪'**
  String meHalfway(int n, String year);

  /// Design M-ME-01 and M-ME-02, Me. The projects left come from the journey; the year from the date
  ///
  /// In en, this message translates to:
  /// **'Your journey starts here! Finish a project to unlock the next one 🚀'**
  String get meJourneyStarts;

  /// Design M-ME-01 and M-ME-02, Me. Project sheet and page, while the feedback is pending
  ///
  /// In en, this message translates to:
  /// **'Points after TAP Buddy’s reply'**
  String get mePointsAfterFeedback;

  /// Design M-ME-01 and M-ME-02, Me. Project sheet and page: the points of the project
  ///
  /// In en, this message translates to:
  /// **'+{n} points'**
  String meProjectPoints(int n);

  /// NOT IN THE APP YET (design M-ME-01 and M-ME-02, Me. Project page, for voice work (later))
  ///
  /// In en, this message translates to:
  /// **'Voice note · {time}'**
  String meVoiceNote(String time);

  /// NOT IN THE APP YET (design M-ME-01 and M-ME-02, Me. A second kind of "not right" pill)
  ///
  /// In en, this message translates to:
  /// **'Wrong submission'**
  String get projectWrongSubmission;

  /// Design M-ME-01 and M-ME-02, Me. Project sheet, while the feedback is pending
  ///
  /// In en, this message translates to:
  /// **'TAP Buddy is still checking your work. Check back soon!'**
  String get projectSheetWaiting;

  /// Design M-ME-01 and M-ME-02, Me. The caution box of work that was not right, with the number of points
  ///
  /// In en, this message translates to:
  /// **'You’ll get {points} points only when you send your work as a photo or video 📷\nI know you’ll do better next time 💪'**
  String projectWarningPoints(int points);

  /// NOT IN THE APP YET (design M-GA-01 to M-GA-03b, Gallery. No deadline in v1 (R-72))
  ///
  /// In en, this message translates to:
  /// **'Ends in {days} days {hours} hrs'**
  String galleryEndsIn(int days, int hours);

  /// The points of the activity, on the Home card (design M-F2-01)
  ///
  /// In en, this message translates to:
  /// **'+{points} points'**
  String homePointsPill(int points);

  /// NOT IN THE APP YET (design M-C01 and M-D-03, Activity. Audio is later (R-17))
  ///
  /// In en, this message translates to:
  /// **'Play audio'**
  String get classHearAgain;

  /// NOT IN THE APP YET (design M-C01 and M-D-03, Activity. Audio is later (R-17))
  ///
  /// In en, this message translates to:
  /// **'Speaking'**
  String get classSpeaking;

  /// NOT IN THE APP YET (design M-D-03, after "Back to my activity")
  ///
  /// In en, this message translates to:
  /// **'Ready? Add your work here 👇'**
  String get chatReadyAddWork;

  /// NOT IN THE APP YET (design M-S-08, after the quiz)
  ///
  /// In en, this message translates to:
  /// **'Great quiz! 🎉 Ready to send your work now? You\'ll get +{points} points'**
  String chatGreatQuizPoints(int points);

  /// No description provided for @classChooseAction.
  ///
  /// In en, this message translates to:
  /// **'Choose an action'**
  String get classChooseAction;

  /// No description provided for @classCameraOption.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get classCameraOption;

  /// No description provided for @classVideoOption.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get classVideoOption;

  /// No description provided for @classPhotosOption.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get classPhotosOption;

  /// No description provided for @chatIMadeThis.
  ///
  /// In en, this message translates to:
  /// **'I made this'**
  String get chatIMadeThis;

  /// No description provided for @schoolFieldRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get schoolFieldRequired;

  /// No description provided for @schoolEntryTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in through your school'**
  String get schoolEntryTitle;

  /// No description provided for @schoolEntryPrompt.
  ///
  /// In en, this message translates to:
  /// **'Enter your school code.'**
  String get schoolEntryPrompt;

  /// No description provided for @schoolIdHint.
  ///
  /// In en, this message translates to:
  /// **'School code'**
  String get schoolIdHint;

  /// No description provided for @schoolClassTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your class code'**
  String get schoolClassTitle;

  /// No description provided for @schoolClassPrompt.
  ///
  /// In en, this message translates to:
  /// **'Your teacher has it. It has 6 characters.'**
  String get schoolClassPrompt;

  /// No description provided for @schoolClassConfirmPrompt.
  ///
  /// In en, this message translates to:
  /// **'Is this your class?'**
  String get schoolClassConfirmPrompt;

  /// No description provided for @schoolClassConfirmYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, that\'s my class'**
  String get schoolClassConfirmYes;

  /// No description provided for @schoolSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Find your name'**
  String get schoolSearchTitle;

  /// No description provided for @schoolSearchPrompt.
  ///
  /// In en, this message translates to:
  /// **'Then select your name.'**
  String get schoolSearchPrompt;

  /// No description provided for @schoolNameHint.
  ///
  /// In en, this message translates to:
  /// **'Your first name'**
  String get schoolNameHint;

  /// No description provided for @schoolSearchButton.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get schoolSearchButton;

  /// No description provided for @schoolConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Is this you?'**
  String get schoolConfirmTitle;

  /// No description provided for @schoolConfirmPrompt.
  ///
  /// In en, this message translates to:
  /// **'Select your name below.'**
  String get schoolConfirmPrompt;

  /// No description provided for @schoolConfirmYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, this is me'**
  String get schoolConfirmYes;

  /// No description provided for @schoolConfirmNo.
  ///
  /// In en, this message translates to:
  /// **'Not me'**
  String get schoolConfirmNo;

  /// No description provided for @schoolBackToClass.
  ///
  /// In en, this message translates to:
  /// **'Back to classes'**
  String get schoolBackToClass;

  /// No description provided for @schoolAlreadyInClass.
  ///
  /// In en, this message translates to:
  /// **'This student is already signed in to another class. Please ask your teacher for help.'**
  String get schoolAlreadyInClass;

  /// No description provided for @schoolSearchWholeSchool.
  ///
  /// In en, this message translates to:
  /// **'Not in this class? Search the whole school'**
  String get schoolSearchWholeSchool;

  /// No description provided for @schoolNoMatchAnywhere.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t find that name anywhere at this school.'**
  String get schoolNoMatchAnywhere;

  /// No description provided for @schoolConfirmPromptWide.
  ///
  /// In en, this message translates to:
  /// **'We found this at your school, not in your class yet.'**
  String get schoolConfirmPromptWide;

  /// No description provided for @schoolSwitchSchool.
  ///
  /// In en, this message translates to:
  /// **'Wrong school? Use a different code'**
  String get schoolSwitchSchool;

  /// No description provided for @schoolDivisionLabel.
  ///
  /// In en, this message translates to:
  /// **'Division {division}'**
  String schoolDivisionLabel(String division);

  /// No description provided for @schoolAskTeacher.
  ///
  /// In en, this message translates to:
  /// **'Ask your teacher for help'**
  String get schoolAskTeacher;

  /// No description provided for @schoolNoMatchTitle.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t find you'**
  String get schoolNoMatchTitle;

  /// No description provided for @schoolNoMatchBody.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t find your name anywhere at this school. Please ask your teacher for help.'**
  String get schoolNoMatchBody;

  /// No description provided for @schoolTryAnotherName.
  ///
  /// In en, this message translates to:
  /// **'Try another name'**
  String get schoolTryAnotherName;

  /// No description provided for @schoolThisIsMe.
  ///
  /// In en, this message translates to:
  /// **'This is me'**
  String get schoolThisIsMe;

  /// No description provided for @schoolJoinAsNewStudent.
  ///
  /// In en, this message translates to:
  /// **'Not you? New to this class? Join {className} as a new student'**
  String schoolJoinAsNewStudent(String className);

  /// No description provided for @schoolLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Namaste! I\'m TAP Buddy'**
  String get schoolLanguageTitle;

  /// No description provided for @schoolLanguagePrompt.
  ///
  /// In en, this message translates to:
  /// **'Choose your language to start'**
  String get schoolLanguagePrompt;

  /// No description provided for @schoolStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get schoolStart;

  /// No description provided for @schoolHearAgain.
  ///
  /// In en, this message translates to:
  /// **'Hear again'**
  String get schoolHearAgain;

  /// No description provided for @schoolTeacherSignIn.
  ///
  /// In en, this message translates to:
  /// **'Teacher? Sign in'**
  String get schoolTeacherSignIn;

  /// No description provided for @schoolRateLimitedTitle.
  ///
  /// In en, this message translates to:
  /// **'Let\'s take a short break'**
  String get schoolRateLimitedTitle;

  /// No description provided for @schoolRateLimitedBody.
  ///
  /// In en, this message translates to:
  /// **'Too many tries on this computer.'**
  String get schoolRateLimitedBody;

  /// No description provided for @schoolRateLimitedBody2.
  ///
  /// In en, this message translates to:
  /// **'Not sure of the code? Ask your teacher.'**
  String get schoolRateLimitedBody2;

  /// No description provided for @schoolRateLimitedReady.
  ///
  /// In en, this message translates to:
  /// **'You can try again now'**
  String get schoolRateLimitedReady;

  /// No description provided for @schoolClassCodeNotFound.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t find that code. Check with your teacher.'**
  String get schoolClassCodeNotFound;

  /// No description provided for @schoolTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get schoolTryAgain;

  /// No description provided for @schoolTryAgainIn.
  ///
  /// In en, this message translates to:
  /// **'Try again in {clock}'**
  String schoolTryAgainIn(String clock);

  /// No description provided for @schoolTryAgainInLabel.
  ///
  /// In en, this message translates to:
  /// **'Try again in'**
  String get schoolTryAgainInLabel;

  /// No description provided for @schoolTypeAtLeastTwoLetters.
  ///
  /// In en, this message translates to:
  /// **'Type at least 2 letters'**
  String get schoolTypeAtLeastTwoLetters;

  /// No description provided for @schoolNoOneCalled.
  ///
  /// In en, this message translates to:
  /// **'No one called \"{query}\" in {className}.'**
  String schoolNoOneCalled(String query, String className);

  /// No description provided for @schoolDidYouMean.
  ///
  /// In en, this message translates to:
  /// **'Did you mean one of these?'**
  String get schoolDidYouMean;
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
      <String>['en', 'hi', 'kn', 'mr', 'pa'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
    case 'kn':
      return AppLocalizationsKn();
    case 'mr':
      return AppLocalizationsMr();
    case 'pa':
      return AppLocalizationsPa();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
