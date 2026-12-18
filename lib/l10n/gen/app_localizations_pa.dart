// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Panjabi Punjabi (`pa`).
class AppLocalizationsPa extends AppLocalizations {
  AppLocalizationsPa([String locale = 'pa']) : super(locale);

  @override
  String get openLinkTitle => 'Open your TAP link';

  @override
  String get openLinkBody =>
      'Go to the WhatsApp message from TAP and tap the link in it. You will come back here and be ready to learn.';

  @override
  String get navHome => 'Home';

  @override
  String get navGallery => 'Gallery';

  @override
  String get navMe => 'Profile';

  @override
  String get linkOpening => 'Opening your link...';

  @override
  String get linkNotWorkingTitle => 'This link is not working';

  @override
  String get linkNotWorkingMessage => 'Please ask for a new link on WhatsApp.';

  @override
  String get buttonOk => 'OK';

  @override
  String get buttonTryAgain => 'Try again';

  @override
  String get errorCourseNotReadyTitle => 'This course is not ready';

  @override
  String get errorCourseNotReadyMessage =>
      'We could not open your course. Please tell your teacher.';

  @override
  String get errorSessionEndedTitle => 'Please open your link again';

  @override
  String get errorSessionEndedMessage =>
      'Your session has ended. Open the link that TAP sent you on WhatsApp to carry on.';

  @override
  String get errorWaitTitle => 'Please wait a little';

  @override
  String get errorWaitMessage =>
      'Too many tries. Wait a minute, then try again.';

  @override
  String get errorNoCourseTitle => 'No course yet';

  @override
  String get errorNoCourseMessage =>
      'You are not in a course yet. Ask your teacher, then try again.';

  @override
  String get errorNoInternetTitle => 'No internet';

  @override
  String get errorNoInternetMessage =>
      'Check your internet connection, then try again.';

  @override
  String get errorGenericTitle => 'Something went wrong';

  @override
  String get errorGenericMessage => 'We could not load this. Please try again.';

  @override
  String get errorNotFoundTitle => 'We could not find you';

  @override
  String get errorNotFoundMessage =>
      'This phone number is not signed up for TAP yet. Please ask your teacher.';

  @override
  String get homeTitle => 'Home';

  @override
  String get homeCourseNotReady =>
      'Your course is not ready yet. Please tell your teacher.';

  @override
  String homeCongrats(String name) {
    return 'Congrats $name!';
  }

  @override
  String get homeActivityComplete => 'Activity\ncomplete 🥳';

  @override
  String get homeDoneForWeek => 'Done for the\nweek 🥳';

  @override
  String get homeKeepWinning => 'Keep winning';

  @override
  String get homePoints => 'Points';

  @override
  String get homeReadyForNext => 'Ready to continue with your next activity?';

  @override
  String get homeSeeYouNextWeek =>
      'See you next week champ with a new activity video!';

  @override
  String get homeLetsGo => 'Let\'s go 🎉';

  @override
  String get homePendingQuiz => 'Pending: Quiz';

  @override
  String get homeStartQuiz => 'Start Quiz';

  @override
  String get homeStartActivity => 'Start Activity';

  @override
  String get homeFeedbackReady => 'Feedback ready';

  @override
  String get homePendingFeedback => 'Pending: Feedback';

  @override
  String get homeFeedbackReadyText =>
      'Hi champ, I saw your work! Click below to read what I think';

  @override
  String get homeFeedbackWaitingText =>
      'I am looking at your work. Please wait, and come back later to read my thoughts.\n\nRemember: You will only get points if you share correct work.';

  @override
  String get homeSeeFeedback => 'Read Now';

  @override
  String get homeCheckAgain => 'Check again';

  @override
  String get homeToDoSend => 'Pending: Submission';

  @override
  String get homeSendProject => 'Send your work';

  @override
  String get meSubtitle => 'Here’s how you’re doing this year';

  @override
  String meClass(String grade) {
    return 'Class $grade';
  }

  @override
  String get meTotalPoints => 'Total points earned';

  @override
  String get mePointsHelp =>
      'Earn points by completing TAP Activities every week!';

  @override
  String get meProjectsTitle => 'Projects this year';

  @override
  String meProjectsOfTotal(int total) {
    return '/ $total done';
  }

  @override
  String get meNoProjects =>
      'No projects yet. Finish an activity to see it here.';

  @override
  String get meSettings => 'Settings';

  @override
  String get switchProfileFailed =>
      'Could not switch profile. Please try again.';

  @override
  String get projectNotStarted => 'Not started';

  @override
  String get projectFeedbackPending => 'Waiting for TAP Buddy’s reply';

  @override
  String get projectFeedbackGiven => 'Feedback given';

  @override
  String get projectWrongFormat => 'Not a photo or video';

  @override
  String get projectNotSentDetail => 'You have not sent this project yet.';

  @override
  String get projectWaitingDetail =>
      'I\'m looking at your work. Please wait. Points will be provided after feedback.';

  @override
  String get projectValidDetail => 'Your project is valid. Well done!';

  @override
  String get projectNotValidDefault => 'This project needs another try.';

  @override
  String get galleryThisActivity => 'THIS WEEK\'S ACTIVITY';

  @override
  String get galleryYourSubmission => 'Your work';

  @override
  String get galleryFromStudents => 'From TAP students like you';

  @override
  String get galleryLoadFailed =>
      'We couldn\'t load the Gallery. Please try again.';

  @override
  String get galleryEmpty => 'No shared work yet. Be the first to share yours!';

  @override
  String get galleryLoadMoreFailed =>
      'We couldn\'t load more. Please try again.';

  @override
  String get galleryLoadMore => 'Load more';

  @override
  String get galleryShareWork => 'Share your work';

  @override
  String get galleryYouShared => 'You\'ve shared';

  @override
  String galleryVideoBy(String initials) {
    return 'Video by $initials';
  }

  @override
  String galleryWorkBy(String initials) {
    return 'Work by $initials';
  }

  @override
  String get galleryClose => 'Close';

  @override
  String get galleryPrevious => 'Previous';

  @override
  String get galleryNext => 'Next';

  @override
  String galleryPosition(int n, int total) {
    return '$n/$total';
  }

  @override
  String get gallerySwipe => 'Swipe to see more';

  @override
  String get galleryWantToShare => 'Want to share your work too?';

  @override
  String get galleryWantToTry => 'Want to try making this yourself?';

  @override
  String get galleryOpenVideo => 'Open video';

  @override
  String profileNotYou(String name) {
    return 'Not $name? Switch to your profile';
  }

  @override
  String get profileSwitch => 'Switch Profile';

  @override
  String get profileSwitchButton => 'Switch profile';

  @override
  String get profileSheetSwitch => 'Select';

  @override
  String get subjectScience => 'Science';

  @override
  String get subjectArts => 'Art';

  @override
  String get subjectCoding => 'Coding';

  @override
  String get subjectFinLit => 'Financial Literacy';

  @override
  String get profileSheetSelected => 'Selected';

  @override
  String get profilePickPrompt => 'Who is learning with me today?';

  @override
  String get profilesNone => 'No student profiles found for this account.';

  @override
  String get profilesLoadFailed => 'Could not load profiles. Please try again.';

  @override
  String get profileLoadFailed =>
      'Could not load that profile. Please try again.';

  @override
  String get profileStudent => 'Student';

  @override
  String get profileSelected => 'Selected ✓';

  @override
  String get profileSelect => 'Select';

  @override
  String get welcomeThere => 'there';

  @override
  String get buttonContinue => 'Continue';

  @override
  String get splashWelcome => 'Welcome to TAP!';

  @override
  String get splashBroughtBy => 'Brought to you by MCD Delhi';

  @override
  String get splashGovt => 'Govt. of Delhi x TAP Initiative';

  @override
  String get errorPageTitle => 'Something went wrong';

  @override
  String get errorPageMessage =>
      'We had trouble loading this page. Please check your internet connection and try again.';

  @override
  String get errorPageButton => 'Try Again';

  @override
  String get errorPageDesktopTitle =>
      'Hi Champ!\nThe app is not working right now.';

  @override
  String get errorPageDesktopMessage =>
      'Looks like you\'re offline. Click below to try again.';

  @override
  String get errorPageDesktopButton => 'Try again';

  @override
  String headerHi(String name) {
    return 'Hi $name 👋';
  }

  @override
  String get loadingDefault => 'Loading...';

  @override
  String get buttonRetry => 'Try again';

  @override
  String get settingsPersonal => 'Your details';

  @override
  String get settingsFirstName => 'First name';

  @override
  String get settingsLastName => 'Last name';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsSibling => 'Is a brother or sister also using TAP?';

  @override
  String get settingsYes => 'Yes';

  @override
  String get settingsNo => 'No';

  @override
  String get settingsPhone => 'Phone number';

  @override
  String get settingsVerified => 'Verified';

  @override
  String get classFileReadFailed =>
      'Couldn\'t read that file. Please try again.';

  @override
  String get classFileAccessFailed =>
      'Couldn\'t access that. Please try again.';

  @override
  String get classTodaysActivity => 'TODAY\'S ACTIVITY 🏎️🏎️';

  @override
  String classStep(int n, int total) {
    return 'STEP $n/$total';
  }

  @override
  String classWillCheck(String criteria) {
    return 'I will check for: $criteria';
  }

  @override
  String get classFileLoadFailed =>
      'We couldn\'t load that file. Please try picking it again.';

  @override
  String get classHintText => 'Type your answer here...';

  @override
  String get classHintAudio => 'Type or transcribe your answer here...';

  @override
  String get classShareSubmission => 'Share submission';

  @override
  String get classSubmit => 'Submit';

  @override
  String get classSent => 'Sent';

  @override
  String get classDoLater => 'I\'ll do it later';

  @override
  String get classFriendsSent => 'Friends sent 👀';

  @override
  String get classFriendsSaid => 'See what your friends wrote 👀';

  @override
  String get classSeeFriends => 'See what your friends made 👀';

  @override
  String get classKindEmoji => '👉 Emoji';

  @override
  String get classKindText => '💬 Text';

  @override
  String get classKindAudio => '🎤 Audio';

  @override
  String get classKindTextAudio => '💬 Text / 🎤 Audio';

  @override
  String get classKindPhoto => '📸 Photo';

  @override
  String get classKindVideo => '🎥 Video';

  @override
  String get classKindPhotoVideo => '📸 Photo / 🎥 Video';

  @override
  String get classHowToSubmit => 'How to submit';

  @override
  String classCheck(String criteria) {
    return 'Check: $criteria';
  }

  @override
  String classScore(String score) {
    return 'Score: $score';
  }

  @override
  String get classNoSubmissionPoints =>
      'No submission points were added for this attempt.';

  @override
  String classCongratsName(String name) {
    return 'Congratulations $name! 🥳';
  }

  @override
  String classPointsPill(int points) {
    return '+$points points';
  }

  @override
  String get classSubmissionHelp => 'Submission Help';

  @override
  String get classWantToContinue => 'Want to continue?';

  @override
  String get classStartNext => 'Start the next activity when you are ready.';

  @override
  String get classLetsGo => 'Let\'s go';

  @override
  String get classMaybeLater => 'Maybe later';

  @override
  String get classBackHome => 'Back to home';

  @override
  String get classCourseComplete => 'Course complete! 🎉';

  @override
  String get classCourseCompleteBody =>
      'You completed every activity in this course.';

  @override
  String get classWatchAnother => 'Watch another video?';

  @override
  String get classYoullEarn => 'YOU\'LL EARN';

  @override
  String get classDidWell => 'You did really well! 🎉';

  @override
  String get classFinishedForNow =>
      'You\'ve finished your activities for now. Come back soon for the next one!';

  @override
  String get classTodaysPicture => 'Today’s puzzle';

  @override
  String get classPictureUnlocked =>
      'Congratulations !!🎉 You have unlocked today\'s picture';

  @override
  String get classPictureLocked =>
      'Finish each step to open today\'s secret picture! ✨';

  @override
  String classPictureSemantics(int n) {
    return 'Today\'s picture, $n of 4 pieces';
  }

  @override
  String get classPanelPieces0 =>
      'Finish each step to collect all the puzzle pieces!';

  @override
  String get classPanelPieces1 =>
      '1 piece open! 🎉\nSend your work to open piece 2';

  @override
  String get classPanelPieces2 => '2 of 4 pieces collected — halfway!';

  @override
  String get classPanelPieces3 => '3 of 4 pieces uncovered. Almost there!';

  @override
  String get classPanelOneQuiz =>
      '1 piece unlocked! 🎉\nComplete the quiz to unlock piece 2';

  @override
  String get classPanelTwoSend =>
      'Halfway there! 2 pieces open\nAdd your work to open piece 3.';

  @override
  String get classPanelJustOne =>
      'Just 1 piece left!\nSee your results to unlock it.';

  @override
  String get classPanelComplete =>
      'Congratulations!!! 🥳\nYou completed the puzzle!\nYou did a great job, champion! I am so proud of you 👏';

  @override
  String classQuizQuestion(int n, String question) {
    return 'Q$n. $question';
  }

  @override
  String get classConfirm => 'Confirm';

  @override
  String classCorrectPoints(int points) {
    return 'Correct! +$points points';
  }

  @override
  String get classCorrect => 'Correct Answer!';

  @override
  String classToastPoints(int points) {
    return '+$points points';
  }

  @override
  String get classNotQuite => 'Oh no champ 😭';

  @override
  String classCorrectAnswerIs(String answer) {
    return 'Correct answer: $answer';
  }

  @override
  String get classQuizDone => 'Quiz done!';

  @override
  String classQuizScore(int correct, int total) {
    return 'You got $correct out of $total correct.';
  }

  @override
  String get classWatchVideo =>
      'Watch the video 📹 below to earn *10 points* 🪙👇👇👇';

  @override
  String get chatWatchFull =>
      'Champ watch the full video till end to win points 🪙';

  @override
  String classWatchTitle(String title) {
    return 'Watch: $title';
  }

  @override
  String get classTapBuddy => 'TAP Buddy';

  @override
  String get chatSaveVideoFailed =>
      'We could not save that you watched the video. Please check your connection and retry.';

  @override
  String chatVideoReward(String name, int points) {
    return 'Wow! That’s amazing $name 🤩, you just earned $points points🪙 for watching the video 🥳🥳🥳\n\nNow it’s time to make your project 🌟';
  }

  @override
  String get chatTryPractice =>
      'That\'s a good try — let\'s keep practicing this one.';

  @override
  String get chatBackHome => 'Back to Home';

  @override
  String get chatValidDefault => 'Great work! Your project is valid ✅';

  @override
  String get chatYesYesYes => 'Yes Yes Yes 😍';

  @override
  String chatSendCorrected(String reason) {
    return '$reason\n\nNo worries, just send it again!';
  }

  @override
  String get chatReadyShare => 'Great quiz! 🎉 Ready to send your work now?';

  @override
  String get chatFileTooBig =>
      'That file is too big 😅\nPlease choose a smaller photo or a shorter video.';

  @override
  String get chatSubmitAgain => 'Submit Again';

  @override
  String get chatAlreadySent => 'You already sent this work. Let\'s go on! 💪';

  @override
  String get chatSendWorkFailed =>
      'We could not send your work. Please check your connection and retry.';

  @override
  String get chatSaveSubmissionFailed =>
      'We could not save your completed submission. Please check your connection and retry.';

  @override
  String get chatProTip =>
      'Pro tip: Take the photo in good lighting and make sure your whole work is in it 📸.\n\nI can’t wait to see what you made! 🤩 You can do this! 💪';

  @override
  String get chatQuizComplete => 'Quiz complete!';

  @override
  String chatStartQuiz(String unit) {
    return 'Let’s start the $unit Quiz🚀🚀🚀';
  }

  @override
  String get chatQuizButton => 'Quiz';

  @override
  String chatTodayPlay(String unit) {
    return 'Today we will build with $unit!\nWatch a short video, then make your own project.';
  }

  @override
  String get chatWatchButton => 'Watch video';

  @override
  String get chatSaveQuizFailed =>
      'We could not save your quiz result. Please check your connection and retry.';

  @override
  String get chatSaveSubmissionStill =>
      'Still could not save your submission progress. Please check your connection and retry.';

  @override
  String get chatSaveVideoStill =>
      'We still could not save the video checkpoint. Please check your connection and retry.';

  @override
  String get chatSaveGeneric => 'Something went wrong saving your progress.';

  @override
  String get chatLaterEcho => 'I\'ll do it later 🕒';

  @override
  String chatPraise(String name, int points) {
    return 'I am SO proud of you $name 🥹 That\'s the spirit! [+$points pts]';
  }

  @override
  String get classPictureFullTitle => 'You completed the whole puzzle! 🥳';

  @override
  String get classPictureFullBody =>
      'You finished all 4 steps. Great job, champ!';

  @override
  String classPicturePartTitle(int n) {
    return '$n of 4 pieces opened';
  }

  @override
  String get classPicturePartBody =>
      'Finish each step to open the whole picture';

  @override
  String get chatVideoRepeat =>
      'Points are given only the first time you watch the video 🎬\n\nNow it’s time to do the activity submission 🌟';

  @override
  String chatSendCorrectedOnly(String name) {
    return 'Hi $name 👋\nI couldn’t check your work 🥺 The photo was a bit blurry, or it wasn’t from today’s activity.\n\nNo worries, just send it again!';
  }

  @override
  String chatWrongSubmission(String name, int points) {
    return '*Oh no $name!!!*💔\nYou did not submit the work correctly🥺\n\nYou will get $points points only if you submit your work as photo/video📷\n\nI know you will do better next time 💪';
  }

  @override
  String chatWrongSubmissionNoPoints(String name) {
    return '*Oh no $name!!!*💔\nYou did not submit the work correctly🥺\n\nYou will get points only if you submit your work as photo/video📷\n\nI know you will do better next time 💪';
  }

  @override
  String get profileWelcome => 'Hi Champ! I am TAP Buddy 😊';

  @override
  String profileClass(String grade) {
    return 'Class $grade';
  }

  @override
  String get classStepWatch => 'Watch';

  @override
  String get classStepMake => 'Make';

  @override
  String get classStepMakeLater => 'Make (later)';

  @override
  String get classStepQuiz => 'Quiz';

  @override
  String get classStepResults => 'Result';

  @override
  String get classGreatJob => 'You did a great job, champion!';

  @override
  String chatSubmissionProud(String name) {
    return 'I am so proud of you $name🤩👑';
  }

  @override
  String welcomeHeading(String name, String grade) {
    return 'Welcome back, $name!\nYou\'re now in Class $grade! Let\'s see what\'s new.';
  }

  @override
  String welcomeHeadingNoClass(String name) {
    return 'Welcome back, $name!\nLet\'s see what\'s new.';
  }

  @override
  String headerPoints(int points) {
    String _temp0 = intl.Intl.pluralLogic(
      points,
      locale: localeName,
      other: '$points Points',
      one: '1 Point',
    );
    return '$_temp0';
  }

  @override
  String chatLaterReply(String name) {
    return 'No problem, $name! Let\'s do the quiz first 🧠 You can send your work after.';
  }

  @override
  String get classAddMyWork => 'Add your work 📷';

  @override
  String get classCheckBeforeSending => 'Check your work before sending';

  @override
  String get classSendToBuddy => 'Send to TAP Buddy';

  @override
  String get classChangeFile => 'Change file';

  @override
  String get classRightPhoto => 'Photo · right kind for this activity';

  @override
  String get classRightVideo => 'Video · right kind for this activity';

  @override
  String classSendingPercent(int percent) {
    return 'Sending… $percent%';
  }

  @override
  String get classPhotoNeeded => '1 photo needed';

  @override
  String get classVideoNeeded => '1 video needed';

  @override
  String get classPhotoOrVideoNeeded => '1 photo or video needed';

  @override
  String get classNotAPhoto =>
      'Oh no champ! 😞 This is not a photo. Try another one 🙂';

  @override
  String get classNotAVideo =>
      'Oh no champ! 😞 This is not a video. Try another one 🙂';

  @override
  String get classNeedHelp => 'Need help? 🙋';

  @override
  String chatResultsHi(String name) {
    return 'Hi $name 👋🤩,\nI looked at the work you sent me!\nHere is what I think 👀';
  }

  @override
  String chatResultsAsk(String name) {
    return 'Great job $name!\nDo you want to know the total points you collected so far?';
  }

  @override
  String chatWaitingHi(String name) {
    return 'Hey $name! 🥳🎉\nThanks for sending me your work.';
  }

  @override
  String get chatWaitingStill =>
      'I am still checking it and will share my thoughts with you real soon! 🌟';

  @override
  String get chatWaitingKeep =>
      'Keep completing the activities and share your work to win more! 💎\n\nI will meet you again ✌️\n\nByeeee 👋👋';

  @override
  String get classActivityPoints => 'Activity Points';

  @override
  String get classYourPoints => 'Your points';

  @override
  String classOfflineTitle(String name) {
    return 'Hi $name!\nThe app is not working right now.';
  }

  @override
  String get classOfflineHint =>
      'Looks like your internet is off. Tap the button below to try again.';

  @override
  String get headerAskTap => 'Ask TAP';

  @override
  String get headerAskTapBuddy => 'Ask TAP Buddy';

  @override
  String get askTapTitle => 'TAP Buddy';

  @override
  String get askTapSubtitle => 'Your learning didi';

  @override
  String get askTapToday => 'Today';

  @override
  String askTapHello(String name) {
    return 'Hello $name!\nHow may I help you?';
  }

  @override
  String get askTapHint => 'Type here...';

  @override
  String get askTapBusy =>
      'I need a short rest 😅 Please ask me again in a little while.';

  @override
  String get askTapFailed => 'I could not answer right now. Please try again.';

  @override
  String get askTapBack => 'Back to activity';

  @override
  String chatQuizEnd(String name, int correct, int total, int points) {
    return 'You are very smart $name!🤩\nYou answered *$correct/$total* questions correctly🥳 and earned *$points points* 🪙 in total!😱💃\n\nAmazing champ!🙂';
  }

  @override
  String chatQuizEndLow(String name, int correct, int total, int points) {
    return 'You gave your best $name!🙂\nYou answered *$correct/$total* questions correctly and earned *$points points* 🪙 in total!😱💃\n\nI know you will do better next time 🤩';
  }

  @override
  String get galleryNotHere => 'Your work isn\'t here yet';

  @override
  String get galleryNotHereBody =>
      'Share your work to show it to TAP students.';

  @override
  String galleryNotHerePoints(int points) {
    return 'Share it to earn +$points points and show it to TAP students.';
  }

  @override
  String galleryWantToSharePoints(int points) {
    return 'Share it to earn +$points points.';
  }

  @override
  String galleryYouSuffix(String name) {
    return '$name (You)';
  }

  @override
  String galleryFromStudentsSub(String grade) {
    return 'Class $grade · Shared from schools across TAP';
  }

  @override
  String meWelcome(String name) {
    return 'Welcome, $name 👋';
  }

  @override
  String get meSubtitleNew => 'Let\'s start your TAP journey';

  @override
  String get meMyLevel => 'Level';

  @override
  String get meYourLevel => 'Your level';

  @override
  String get meSkillsTitle => 'You’re getting better at';

  @override
  String get meSkillsNone => 'Skills you get good at will show up here';

  @override
  String get meSkill1 => '💡 Making new things';

  @override
  String get meSkill2 => '🧩 Solving tricky problems';

  @override
  String get meSkill3 => '🗣️ Sharing ideas';

  @override
  String get meSkill4 => '⏰ Being on time';

  @override
  String meLevelPoints(String label) {
    return '$label points';
  }

  @override
  String meMorePoints(int n, String name) {
    return 'You need $n more points for $name';
  }

  @override
  String get meFirstActivity =>
      'Finish your first activity to start earning points';

  @override
  String get mePointsHelpTitle => 'What are points?';

  @override
  String get meStartActivity => 'Start Activity';

  @override
  String get meShareSubmission => 'Send your work';

  @override
  String get meStartQuiz => 'Start Quiz';

  @override
  String get meCheckFeedback => 'Check Feedback';

  @override
  String get meReshareSubmission => 'Reshare Submission';

  @override
  String get meProjectsHint =>
      'Tap a project to see your work and TAP Buddy’s reply 👆';

  @override
  String get meYouAreHere => 'You are here';

  @override
  String get meJourneyStart => '🚩 Start of this year';

  @override
  String get meUpNext => 'Up next';

  @override
  String get meUnlocksSoon => 'Unlocks soon';

  @override
  String meProjectN(int n) {
    return 'Project $n';
  }

  @override
  String get projectSeeMyWork => 'See my work';

  @override
  String projectShared(String date) {
    return 'Shared $date';
  }

  @override
  String get projectThinks => 'What TAP Buddy thinks';

  @override
  String get projectThinksWaiting =>
      'I\'m still looking at your work. I\'ll share what I think very soon!';

  @override
  String get projectWarning =>
      'You’ll get points only when you send your work as a photo or video 📷\nI know you’ll do better next time 💪';

  @override
  String get projectSendAgain => 'Send again';

  @override
  String get settingsSheetSubtitle => 'Ask a grown-up before changing these';

  @override
  String get settingsAppLanguage => 'App language';

  @override
  String get settingsLangOther => 'Other';

  @override
  String get settingsReadAloud => 'Read messages aloud';

  @override
  String get settingsReadAloudHint => 'Buddy reads every message out loud';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get settingsThemeDefault => 'Default';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsAccount => 'Your account';

  @override
  String settingsAccountBody(String name) {
    return 'Hi $name! Want to take a break or delete your account forever? Ask a grown-up first, then do it here.';
  }

  @override
  String get settingsDeactivate => 'Deactivate Account';

  @override
  String get settingsDelete => 'Delete Account';

  @override
  String get editProfile => 'Edit profile';

  @override
  String get editProfileSubtitle => 'Update your details';

  @override
  String get editUpdate => 'Save and continue';

  @override
  String get editProfileSaveFailed =>
      'We could not save your changes. Please try again in a minute.';

  @override
  String meHalfway(int n, String year) {
    return 'Halfway there! Finish $n more projects to complete TAP activities 💪';
  }

  @override
  String get meJourneyStarts =>
      'Your journey starts here! Finish a project to unlock the next one 🚀';

  @override
  String get mePointsAfterFeedback => 'Points after TAP Buddy’s reply';

  @override
  String meProjectPoints(int n) {
    return '+$n points';
  }

  @override
  String meVoiceNote(String time) {
    return 'Voice note · $time';
  }

  @override
  String get projectWrongSubmission => 'Wrong submission';

  @override
  String get projectSheetWaiting =>
      'TAP Buddy is still checking your work. Check back soon!';

  @override
  String projectWarningPoints(int points) {
    return 'You’ll get $points points only when you send your work as a photo or video 📷\nI know you’ll do better next time 💪';
  }

  @override
  String galleryEndsIn(int days, int hours) {
    return 'Ends in $days days $hours hrs';
  }

  @override
  String homePointsPill(int points) {
    return '+$points points';
  }

  @override
  String get classHearAgain => 'Play audio';

  @override
  String get classSpeaking => 'Speaking';

  @override
  String get chatReadyAddWork => 'Ready? Add your work here 👇';

  @override
  String chatGreatQuizPoints(int points) {
    return 'Great quiz! 🎉 Ready to send your work now? You\'ll get +$points points';
  }

  @override
  String get classChooseAction => 'Choose an action';

  @override
  String get classCameraOption => 'Camera';

  @override
  String get classVideoOption => 'Video';

  @override
  String get classPhotosOption => 'Photos';

  @override
  String get chatIMadeThis => 'I made this';

  @override
  String get schoolFieldRequired => 'This field is required.';

  @override
  String get schoolEntryTitle => 'Sign in through your school';

  @override
  String get schoolEntryPrompt => 'Enter your school code.';

  @override
  String get schoolIdHint => 'School code';

  @override
  String get schoolClassTitle => 'Enter your class code';

  @override
  String get schoolClassPrompt => 'Your teacher has it. It has 6 characters.';

  @override
  String get schoolClassConfirmPrompt => 'Is this your class?';

  @override
  String get schoolClassConfirmYes => 'Yes, that\'s my class';

  @override
  String get schoolSearchTitle => 'Find your name';

  @override
  String get schoolSearchPrompt => 'Then select your name.';

  @override
  String get schoolNameHint => 'Your first name';

  @override
  String get schoolSearchButton => 'Search';

  @override
  String get schoolConfirmTitle => 'Is this you?';

  @override
  String get schoolConfirmPrompt => 'Select your name below.';

  @override
  String get schoolConfirmYes => 'Yes, this is me';

  @override
  String get schoolConfirmNo => 'Not me';

  @override
  String get schoolBackToClass => 'Back to classes';

  @override
  String get schoolAlreadyInClass =>
      'This student is already signed in to another class. Please ask your teacher for help.';

  @override
  String get schoolSearchWholeSchool =>
      'Not in this class? Search the whole school';

  @override
  String get schoolNoMatchAnywhere =>
      'We couldn\'t find that name anywhere at this school.';

  @override
  String get schoolConfirmPromptWide =>
      'We found this at your school, not in your class yet.';

  @override
  String get schoolSwitchSchool => 'Wrong school? Use a different code';

  @override
  String schoolDivisionLabel(String division) {
    return 'Division $division';
  }

  @override
  String get schoolAskTeacher => 'Ask your teacher for help';

  @override
  String get schoolNoMatchTitle => 'We couldn\'t find you';

  @override
  String get schoolNoMatchBody =>
      'We couldn\'t find your name anywhere at this school. Please ask your teacher for help.';

  @override
  String get schoolTryAnotherName => 'Try another name';

  @override
  String get schoolThisIsMe => 'This is me';

  @override
  String schoolJoinAsNewStudent(String className) {
    return 'Not you? New to this class? Join $className as a new student';
  }

  @override
  String get schoolLanguageTitle => 'Namaste! I\'m TAP Buddy';

  @override
  String get schoolLanguagePrompt => 'Choose your language to start';

  @override
  String get schoolStart => 'Start';

  @override
  String get schoolHearAgain => 'Hear again';

  @override
  String get schoolTeacherSignIn => 'Teacher? Sign in';

  @override
  String get schoolRateLimitedTitle => 'Let\'s take a short break';

  @override
  String get schoolRateLimitedBody => 'Too many tries on this computer.';

  @override
  String get schoolRateLimitedBody2 =>
      'Not sure of the code? Ask your teacher.';

  @override
  String get schoolRateLimitedReady => 'You can try again now';

  @override
  String get schoolClassCodeNotFound =>
      'We couldn\'t find that code. Check with your teacher.';

  @override
  String get schoolTryAgain => 'Try again';

  @override
  String schoolTryAgainIn(String clock) {
    return 'Try again in $clock';
  }

  @override
  String get schoolTryAgainInLabel => 'Try again in';

  @override
  String get schoolTypeAtLeastTwoLetters => 'Type at least 2 letters';

  @override
  String schoolNoOneCalled(String query, String className) {
    return 'No one called \"$query\" in $className.';
  }

  @override
  String get schoolDidYouMean => 'Did you mean one of these?';
}
