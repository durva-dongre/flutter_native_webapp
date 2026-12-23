// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get openLinkTitle => 'Open your TAP link';

  @override
  String get openLinkBody =>
      'Go to the WhatsApp message from TAP and tap the link in it. You will come back here and be ready to learn.';

  @override
  String get navHome => 'होम';

  @override
  String get navGallery => 'गैलरी';

  @override
  String get navMe => 'प्रोफ़ाइल';

  @override
  String get linkOpening => 'Opening your link...';

  @override
  String get linkNotWorkingTitle => 'This link is not working';

  @override
  String get linkNotWorkingMessage => 'Please ask for a new link on WhatsApp.';

  @override
  String get buttonOk => 'OK';

  @override
  String get buttonTryAgain => 'फिर से कोशिश करो';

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
  String get homeTitle => 'होम';

  @override
  String get homeCourseNotReady =>
      'तुम्हारा कोर्स अभी तैयार नहीं है। कृपया अपने टीचर को बताओ।';

  @override
  String homeCongrats(String name) {
    return 'बधाई हो $name!';
  }

  @override
  String get homeDoneForWeek => 'इस हफ़्ते का\nकाम पूरा 🥳';

  @override
  String get homeKeepWinning => 'जीतते रहो';

  @override
  String get homePoints => 'पॉइंट्स';

  @override
  String get homeSeeYouNextWeek =>
      'अगले हफ़्ते नए वीडियो के साथ मिलेंगे, चैंप!';

  @override
  String get homePendingQuiz => 'क्विज़ बाकी है';

  @override
  String get homeStartQuiz => 'क्विज़ शुरू करो';

  @override
  String get homeStartActivity => 'एक्टिविटी शुरू करो';

  @override
  String get homeFeedbackReady => 'TAP Buddy ने अपनी राय साझा कर दी';

  @override
  String get homePendingFeedback => 'TAP Buddy की राय बाकी है';

  @override
  String get homeFeedbackReadyText =>
      'नमस्ते चैंपियन, मैंने आपका काम देख लिया! मेरी राय पढ़ने के लिए नीचे क्लिक कीजिए 👇';

  @override
  String get homeFeedbackWaitingText =>
      'मैं आपका काम देख रही हूँ। कृपया थोड़ा इंतज़ार कीजिए और कुछ देर बाद वापस आकर मेरी राय पढ़िए।\n\nयाद रखें: पॉइंट्स सिर्फ़ सही काम भेजने पर ही मिलेंगे।';

  @override
  String get homeSeeFeedback => 'अभी पढ़ें';

  @override
  String get homeCheckAgain => 'Check again';

  @override
  String get homeToDoSend => 'काम भेजना बाकी है';

  @override
  String get homeSendProject => 'अपना काम भेजो';

  @override
  String get meSubtitle => 'देखो, इस साल तुमने कितना सीखा';

  @override
  String meClass(String grade) {
    return 'क्लास $grade';
  }

  @override
  String get meTotalPoints => 'अब तक जीते कुल पॉइंट्स';

  @override
  String get mePointsHelp => 'हर हफ़्ते TAP का काम पूरा करो और पॉइंट्स जीतो!';

  @override
  String get meProjectsTitle => 'इस साल के प्रोजेक्ट्स';

  @override
  String meProjectsOfTotal(int total) {
    return '/ $total पूरे';
  }

  @override
  String get meNoProjects =>
      'No projects yet. Finish an activity to see it here.';

  @override
  String get meSettings => 'सेटिंग्स';

  @override
  String get switchProfileFailed =>
      'Could not switch profile. Please try again.';

  @override
  String get projectNotStarted => 'Not started';

  @override
  String get projectFeedbackPending => 'TAP Buddy की राय बाकी है';

  @override
  String get projectFeedbackGiven => 'TAP Buddy ने अपनी राय साझा कर दी';

  @override
  String get projectWrongFormat => 'फ़ोटो या वीडियो नहीं है';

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
  String get galleryThisActivity => 'इस हफ़्ते की एक्टिविटी';

  @override
  String get galleryYourSubmission => 'तुम्हारा काम';

  @override
  String get galleryFromStudents => 'तुम्हारे जैसे TAP दोस्तों का काम';

  @override
  String get galleryLoadFailed =>
      'We couldn\'t load the Gallery. Please try again.';

  @override
  String get galleryEmpty => 'No shared work yet. Be the first to share yours!';

  @override
  String get galleryLoadMoreFailed =>
      'We couldn\'t load more. Please try again.';

  @override
  String get galleryLoadMore => 'और देखो';

  @override
  String get galleryShareWork => 'अपना काम शेयर करो';

  @override
  String get galleryYouShared => 'तुमने शेयर किया';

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
  String get galleryNext => 'आगे बढ़ो';

  @override
  String galleryPosition(int n, int total) {
    return '$total में से $n';
  }

  @override
  String get gallerySwipe => 'और देखने के लिए स्वाइप करो';

  @override
  String get galleryWantToShare => 'अपना काम भी शेयर करना है?';

  @override
  String get galleryWantToTry => 'खुद ऐसा कुछ बनाकर देखना है?';

  @override
  String get galleryOpenVideo => 'Open video';

  @override
  String profileNotYou(String name) {
    return 'तुम $name नहीं हो? अपनी प्रोफ़ाइल चुनो';
  }

  @override
  String get profileSwitch => 'प्रोफ़ाइल बदलो';

  @override
  String get profileSwitchButton => 'प्रोफ़ाइल बदलो';

  @override
  String get profileSheetSwitch => 'चुनो';

  @override
  String get subjectScience => 'विज्ञान';

  @override
  String get subjectArts => 'Art';

  @override
  String get subjectCoding => 'Coding';

  @override
  String get subjectFinLit => 'वित्तीय साक्षरता';

  @override
  String get profileSheetSelected => 'चुना गया';

  @override
  String get profilePickPrompt => 'आज मेरे साथ कौन सीखेगा?';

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
  String get profileSelected => 'चुना गया';

  @override
  String get profileSelect => 'चुनो';

  @override
  String get welcomeThere => 'there';

  @override
  String get buttonContinue => 'आगे बढ़ो';

  @override
  String get errorPageTitle => 'Something went wrong';

  @override
  String get errorPageMessage =>
      'We had trouble loading this page. Please check your internet connection and try again.';

  @override
  String get errorPageButton => 'फिर से कोशिश करो';

  @override
  String get errorPageDesktopTitle => 'हेलो चैंप!\nअभी ऐप नहीं चल रहा है।';

  @override
  String get errorPageDesktopMessage =>
      'Looks like you\'re offline. Click below to try again.';

  @override
  String get errorPageDesktopButton => 'फिर से कोशिश करो';

  @override
  String headerHi(String name) {
    return 'हेलो $name 👋';
  }

  @override
  String get loadingDefault => 'Loading...';

  @override
  String get buttonRetry => 'फिर से कोशिश करो';

  @override
  String get settingsPersonal => 'तुम्हारी जानकारी';

  @override
  String get settingsFirstName => 'पहला नाम';

  @override
  String get settingsLastName => 'सरनेम';

  @override
  String get settingsLanguage => 'भाषा';

  @override
  String get settingsSibling => 'क्या तुम्हारे भाई या बहन भी TAP पर सीखते हैं?';

  @override
  String get settingsYes => 'हाँ';

  @override
  String get settingsNo => 'नहीं';

  @override
  String get settingsPhone => 'फ़ोन नंबर';

  @override
  String get settingsVerified => 'पक्का हो गया';

  @override
  String get classFileReadFailed =>
      'Couldn\'t read that file. Please try again.';

  @override
  String get classFileAccessFailed =>
      'Couldn\'t access that. Please try again.';

  @override
  String get classTodaysActivity => 'आज का काम 📣 📣 📣';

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
  String get classHintText => 'अपना जवाब यहाँ लिखो…';

  @override
  String get classHintAudio => 'Type or transcribe your answer here...';

  @override
  String get classShareSubmission => 'Share submission';

  @override
  String get classSubmit => 'Submit';

  @override
  String get classSent => 'Sent';

  @override
  String get classDoLater => 'अभी नहीं, बाद में';

  @override
  String get classFriendsSent => 'Friends sent 👀';

  @override
  String get classFriendsSaid => 'देखो दोस्तों ने क्या लिखा 👀';

  @override
  String get classSeeFriends => 'देखो दोस्तों ने क्या बनाया 👀';

  @override
  String get classKindEmoji => '👉 Emoji';

  @override
  String get classKindText => '🔤 टेक्स्ट';

  @override
  String get classKindAudio => '🎤 Audio';

  @override
  String get classKindTextAudio => '💬 Text / 🎤 Audio';

  @override
  String get classKindPhoto => '📸 फ़ोटो';

  @override
  String get classKindVideo => '🎥 वीडियो';

  @override
  String get classKindPhotoVideo => '📸 फ़ोटो / 🎥 वीडियो';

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
    return 'शाबाश $name! 🥳';
  }

  @override
  String classPointsPill(int points) {
    return '+$points पॉइंट्स';
  }

  @override
  String get classSubmissionHelp => 'Submission Help';

  @override
  String get classBackHome => 'Back to home';

  @override
  String get classDidWell => 'You did really well! 🎉';

  @override
  String get classFinishedForNow =>
      'You\'ve finished your activities for now. Come back soon for the next one!';

  @override
  String get classTodaysPicture => 'आज का पज़ल';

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
      'हर स्टेप पूरा करो और पज़ल के सारे टुकड़े पाओ!';

  @override
  String get classPanelPieces1 =>
      'पज़ल का 1 टुकड़ा मिल गया! 🎉\nदूसरा टुकड़ा पाने के लिए अपना काम भेजो';

  @override
  String get classPanelPieces2 => '4 में से 2 टुकड़े मिल गए — आधा पज़ल बन गया!';

  @override
  String get classPanelPieces3 =>
      '4 में से 3 टुकड़े मिल गए। पज़ल बस पूरा होने वाला है!';

  @override
  String get classPanelOneQuiz =>
      'पज़ल का 1 टुकड़ा मिल गया! 🎉\nदूसरा टुकड़ा पाने के लिए क्विज़ पूरा करो';

  @override
  String get classPanelTwoSend =>
      'आधा पज़ल बन गया!\nतीसरा टुकड़ा पाने के लिए अपना काम भेजो।';

  @override
  String get classPanelJustOne =>
      'पज़ल का बस 1 टुकड़ा बाकी है!\nउसे पाने के लिए अपना रिज़ल्ट देखो।';

  @override
  String get classPanelComplete =>
      'शाबाश!!! 🥳\nतुमने पूरा पज़ल बना लिया!\nतुमने बहुत बढ़िया काम किया, चैंपियन! मुझे तुम पर बहुत गर्व है 👏';

  @override
  String classQuizQuestion(int n, String question) {
    return 'सवाल $n. $question';
  }

  @override
  String get classConfirm => 'Confirm';

  @override
  String classCorrectPoints(int points) {
    return 'Correct! +$points points';
  }

  @override
  String get classCorrect => 'सही जवाब!';

  @override
  String classToastPoints(int points) {
    return '+$points पॉइंट्स';
  }

  @override
  String get classNotQuite => 'अरे नहीं चैंप 😭';

  @override
  String classCorrectAnswerIs(String answer) {
    return 'सही उत्तर: $answer';
  }

  @override
  String get classQuizDone => 'Quiz done!';

  @override
  String classQuizScore(int correct, int total) {
    return 'You got $correct out of $total correct.';
  }

  @override
  String get classWatchVideo =>
      '*10 पॉइंट्स* 🪙 जीतने के लिए नीचे दिया गया वीडियो 📹 देखो👇👇👇';

  @override
  String get chatWatchFull =>
      'चैंप, पॉइंट्स 🪙 जीतने के लिए पूरा वीडियो 📹 अंत तक देखना';

  @override
  String classWatchTitle(String title) {
    return 'देखो: $title';
  }

  @override
  String get classTapBuddy => 'TAP Buddy';

  @override
  String get chatSaveVideoFailed =>
      'We could not save that you watched the video. Please check your connection and retry.';

  @override
  String chatVideoReward(String name, int points) {
    return 'वाह $name, कमाल कर दिया! 🤩 वीडियो देखकर तुमने $points पॉइंट्स जीते 🪙 🥳🥳🥳\nअब कुछ बनाने का समय है 🌟';
  }

  @override
  String get chatTryPractice =>
      'That\'s a good try — let\'s keep practicing this one.';

  @override
  String get chatBackHome => 'Back to Home';

  @override
  String get chatValidDefault => 'Great work! Your project is valid ✅';

  @override
  String get chatYesYesYes => 'हाँ हाँ हाँ 😍';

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
      'एक बात याद रखना: फ़ोटो अच्छी रोशनी में खींचो और ध्यान रखो कि तुम्हारा पूरा काम उसमें दिखे 📸।\nमुझे तुम्हारा काम देखने का बहुत मन है! 🤩 चलो, लग जाओ काम पर! 💪';

  @override
  String get chatQuizComplete => 'Quiz complete!';

  @override
  String chatStartQuiz(String unit) {
    return 'चलो, $unit का क्विज़ शुरू करते हैं🚀🚀🚀';
  }

  @override
  String get chatQuizButton => 'क्विज़';

  @override
  String chatTodayPlay(String unit) {
    return 'Today we will build with $unit!\nWatch a short video, then make your own project.';
  }

  @override
  String get chatWatchButton => 'वीडियो देखो';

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
  String get chatLaterEcho => 'अभी नहीं, बाद में 🕒';

  @override
  String chatPraise(String name, int points) {
    return 'I am SO proud of you $name 🥹 That\'s the spirit! [+$points pts]';
  }

  @override
  String get classPictureFullTitle => 'तुमने पूरा पज़ल बना लिया! 🥳';

  @override
  String get classPictureFullBody =>
      'तुमने चारों स्टेप पूरे कर लिए। शाबाश, चैंप!';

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
    return '*अरे $name!!!*💔\nयह इस एक्टिविटी के लिए सही तरह का काम नहीं है 🥺\n\nफ़ोटो या वीडियो भेजोगे तो $points पॉइंट्स मिलेंगे 📷\n\nमुझे पता है, अगली बार और अच्छा होगा 💪';
  }

  @override
  String chatWrongSubmissionNoPoints(String name) {
    return '*अरे $name!!!*💔\nयह इस एक्टिविटी के लिए सही तरह का काम नहीं है 🥺\n\nफ़ोटो या वीडियो भेजोगे तो पॉइंट्स मिलेंगे 📷\n\nमुझे पता है, अगली बार और अच्छा होगा 💪';
  }

  @override
  String get profileWelcome => 'नमस्ते चैंप! मैं हूँ TAP Buddy 😊';

  @override
  String profileClass(String grade) {
    return 'क्लास $grade';
  }

  @override
  String get classStepWatch => 'देखो';

  @override
  String get classStepMake => 'बनाओ';

  @override
  String get classStepMakeLater => 'बनाओ (बाद में)';

  @override
  String get classStepQuiz => 'क्विज़';

  @override
  String get classStepResults => 'रिज़ल्ट';

  @override
  String get classGreatJob => 'तुमने बहुत बढ़िया काम किया, चैंपियन!';

  @override
  String chatSubmissionProud(String name) {
    return '$name, मुझे तुम पर बहुत गर्व है🤩👑';
  }

  @override
  String welcomeHeading(String name, String grade) {
    return '$name, तुम्हें फिर से देखकर अच्छा लगा!\nअब तुम क्लास $grade में हो! चलो, देखते हैं क्या नया है।';
  }

  @override
  String welcomeHeadingNoClass(String name) {
    return '$name, तुम्हें फिर से देखकर अच्छा लगा!\nचलो, देखते हैं क्या नया है।';
  }

  @override
  String headerPoints(int points) {
    String _temp0 = intl.Intl.pluralLogic(
      points,
      locale: localeName,
      other: '$points पॉइंट्स',
      one: '1 पॉइंट',
    );
    return '$_temp0';
  }

  @override
  String chatLaterReply(String name) {
    return 'कोई बात नहीं, $name! चलो, पहले क्विज़ करते हैं 🧠 काम बाद में भेज देना।';
  }

  @override
  String get classAddMyWork => 'अपना काम भेजो 📸';

  @override
  String get classCheckBeforeSending => 'भेजने से पहले अपना काम देखो';

  @override
  String get classSendToBuddy => 'TAP Buddy को भेजो';

  @override
  String get classChangeFile => 'फ़ाइल बदलो';

  @override
  String get classRightPhoto => 'फ़ोटो · इस एक्टिविटी के लिए सही';

  @override
  String get classRightVideo => 'Video · right kind for this activity';

  @override
  String classSendingPercent(int percent) {
    return 'भेजा जा रहा है… $percent%';
  }

  @override
  String get classPhotoNeeded => '1 फ़ोटो चाहिए';

  @override
  String get classVideoNeeded => '1 video needed';

  @override
  String get classPhotoOrVideoNeeded => '1 photo or video needed';

  @override
  String get classNotAPhoto =>
      'ओहो चैंप! 😞 यह तो फ़ोटो नहीं है। कोई दूसरा फ़ोटो चुनो 📸';

  @override
  String get classNotAVideo =>
      'Oh no champ! 😞 This is not a video. Try another one 🙂';

  @override
  String get classNeedHelp => 'मदद चाहिए? 🙋';

  @override
  String chatResultsHi(String name) {
    return 'हेलो $name 👋🤩,\nमैंने तुम्हारा भेजा हुआ काम देख लिया!\nदेखो, मैंने क्या सोचा 👀';
  }

  @override
  String chatResultsAsk(String name) {
    return 'शाबाश $name!\nअब तक तुम्हारे कितने पॉइंट्स हो गए, देखना है?';
  }

  @override
  String chatWaitingHi(String name) {
    return 'अरे $name! 🥳🎉\nअपना काम भेजने के लिए शुक्रिया।';
  }

  @override
  String get chatWaitingStill =>
      'मैं अभी इसे देख रही हूँ और बहुत जल्दी बताऊँगी कि मुझे कैसा लगा! 🌟';

  @override
  String get chatWaitingKeep =>
      'ऐसे ही सीखते रहो, अपना काम भेजते रहो और ज़्यादा इनाम जीतो! 💎\nफिर मिलेंगे ✌️\nबाय-बाय 👋👋';

  @override
  String get classActivityPoints => 'एक्टिविटी पॉइंट्स';

  @override
  String get classYourPoints => 'Your points';

  @override
  String classOfflineTitle(String name) {
    return 'Hi $name!\nThe app is not working right now.';
  }

  @override
  String get classOfflineHint =>
      'लगता है तुम्हारा इंटरनेट बंद है। फिर से कोशिश करने के लिए नीचे वाला बटन दबाओ।';

  @override
  String get headerAskTap => 'TAP से पूछो';

  @override
  String get headerAskTapBuddy => 'TAP Buddy से पूछो';

  @override
  String get askTapTitle => 'TAP Buddy';

  @override
  String get askTapSubtitle => 'तुम्हारी पढ़ाई वाली दीदी';

  @override
  String get askTapToday => 'आज';

  @override
  String askTapHello(String name) {
    return 'हेलो $name!\nबताओ, मैं कैसे मदद करूँ?';
  }

  @override
  String get askTapEmoji => 'इमोजी';

  @override
  String get askTapHint => 'यहाँ लिखो…';

  @override
  String get askTapBusy =>
      'I need a short rest 😅 Please ask me again in a little while.';

  @override
  String get askTapFailed => 'I could not answer right now. Please try again.';

  @override
  String get askTapBack => 'एक्टिविटी पर वापस जाओ';

  @override
  String chatQuizEnd(String name, int correct, int total, int points) {
    return 'आप बहुत होशियार हैं $name!🤩\nआपने *$correct/$total* सवालों के सही जवाब दिए🥳 और कुल मिलाकर *$points पॉइंट्स* कमाए🪙!😱💃\n\nशानदार चैंप!🙂';
  }

  @override
  String chatQuizEndLow(String name, int correct, int total, int points) {
    return 'आपने अपना पूरा प्रयास किया $name!🙂\nआपने *$correct/$total* सवालों के सही जवाब दिए और कुल मिलाकर *$points पॉइंट्स* कमाए🪙!😱💃\n\nमुझे पता है अगली बार आप और बेहतर करेंगे🤩';
  }

  @override
  String get galleryNotHere => 'तुम्हारा काम अभी यहाँ नहीं है';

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
    return '$name (तुम)';
  }

  @override
  String galleryFromStudentsSub(String grade) {
    return 'क्लास $grade · अलग-अलग स्कूलों के TAP दोस्तों से';
  }

  @override
  String meWelcome(String name) {
    return 'नमस्ते, $name 👋';
  }

  @override
  String get meSubtitleNew => 'चलो, TAP का सफ़र शुरू करते हैं';

  @override
  String get meMyLevel => 'लेवल';

  @override
  String get meYourLevel => 'तुम्हारा लेवल';

  @override
  String get meSkillsTitle => 'तुम इनमें और अच्छे हो रहे हो ✨';

  @override
  String get meSkillsNone => 'तुम जिसमें अच्छे हो, वह यहाँ दिखेगा';

  @override
  String get meSkill1 => '💡 नई चीज़ें बनाना';

  @override
  String get meSkill2 => '🧩 मुश्किल सवाल हल करना';

  @override
  String get meSkill3 => '🗣️ अपने आइडिया बताना';

  @override
  String get meSkill4 => '⏰ समय पर काम करना';

  @override
  String meLevelPoints(String label) {
    return '$label पॉइंट्स';
  }

  @override
  String meLevelProgress(int points, int total) {
    return '$total में से $points पॉइंट्स';
  }

  @override
  String meMorePoints(int n, String name) {
    return '$name बनने के लिए $n पॉइंट्स और चाहिए';
  }

  @override
  String get meFirstActivity =>
      'पॉइंट्स जीतने के लिए अपनी पहली एक्टिविटी पूरी करो';

  @override
  String get mePointsHelpTitle => 'पॉइंट्स क्या हैं?';

  @override
  String get meStartActivity => 'एक्टिविटी शुरू करो';

  @override
  String get meShareSubmission => 'अपना काम भेजो';

  @override
  String get meStartQuiz => 'क्विज़ शुरू करो';

  @override
  String get meCheckFeedback => 'Check Feedback';

  @override
  String get meReshareSubmission => 'Reshare Submission';

  @override
  String get meProjectsHint =>
      'अपना काम और TAP Buddy की राय देखने के लिए किसी प्रोजेक्ट पर टैप करो 👆';

  @override
  String get meYouAreHere => 'तुम यहाँ हो';

  @override
  String get meJourneyStart => '🚩 इस साल की शुरुआत';

  @override
  String get meUpNext => 'अब आगे';

  @override
  String get meUnlocksSoon => 'जल्द खुलेगा';

  @override
  String meProjectN(int n) {
    return 'प्रोजेक्ट $n';
  }

  @override
  String get projectSeeMyWork => 'अपना काम देखो';

  @override
  String projectShared(String date) {
    return '$date को शेयर किया';
  }

  @override
  String get projectThinks => 'TAP Buddy क्या सोचती है';

  @override
  String get projectThinksWaiting =>
      'मैं अभी भी तुम्हारा काम देख रही हूँ। बहुत जल्दी बताऊँगी कि मुझे कैसा लगा!';

  @override
  String get projectWarning =>
      'You’ll get points only when you send your work as a photo or video 📷\nI know you’ll do better next time 💪';

  @override
  String get projectSendAgain => 'फिर से भेजो';

  @override
  String get settingsSheetSubtitle => 'इन्हें बदलने से पहले किसी बड़े से पूछो';

  @override
  String get settingsAppLanguage => 'ऐप की भाषा';

  @override
  String get settingsLangOther => 'दूसरी';

  @override
  String get settingsReadAloud => 'मैसेज पढ़कर सुनाओ';

  @override
  String get settingsReadAloudHint => 'Buddy हर मैसेज पढ़कर सुनाती है';

  @override
  String get settingsTheme => 'थीम';

  @override
  String get settingsThemeDefault => 'डिफ़ॉल्ट';

  @override
  String get settingsThemeLight => 'लाइट';

  @override
  String get settingsThemeDark => 'डार्क';

  @override
  String get settingsAccount => 'तुम्हारा अकाउंट';

  @override
  String settingsAccountBody(String name) {
    return 'हेलो $name! कुछ समय के लिए ब्रेक लेना है या अपना अकाउंट हमेशा के लिए हटाना है? किसी बड़े से पूछकर ही यहाँ से करो।';
  }

  @override
  String get settingsDeactivate => 'अकाउंट बंद करो';

  @override
  String get settingsDelete => 'अकाउंट हटाओ';

  @override
  String get editProfile => 'अपनी जानकारी बदलो';

  @override
  String get editProfileSubtitle => 'अपनी जानकारी बदलो';

  @override
  String get editUpdate => 'सेव करो और आगे बढ़ो';

  @override
  String get editProfileSaveFailed =>
      'We could not save your changes. Please try again in a minute.';

  @override
  String meHalfway(int n, String year) {
    return 'आधा रास्ता पूरा! TAP एक्टिविटीज़ पूरी करने के लिए बस $n प्रोजेक्ट और भेजो 💪';
  }

  @override
  String get meJourneyStarts =>
      'तुम्हारा सफ़र यहाँ से शुरू होता है! अगला प्रोजेक्ट खोलने के लिए एक प्रोजेक्ट पूरा करो 🚀';

  @override
  String get mePointsAfterFeedback => 'TAP Buddy की राय के बाद पॉइंट्स';

  @override
  String meProjectPoints(int n) {
    return '+$n पॉइंट्स';
  }

  @override
  String meVoiceNote(String time) {
    return 'वॉइस नोट · $time';
  }

  @override
  String get projectWrongSubmission => 'Wrong submission';

  @override
  String get projectSheetWaiting =>
      'TAP Buddy अभी भी तुम्हारा काम देख रही है। थोड़ी देर बाद फिर से देखो!';

  @override
  String projectWarningPoints(int points) {
    return 'फ़ोटो या वीडियो भेजोगे तो $points पॉइंट्स मिलेंगे 📷\nमुझे पता है, अगली बार और अच्छा होगा 💪';
  }

  @override
  String galleryEndsIn(int days, int hours) {
    return '$days दिन $hours घंटे में खत्म';
  }

  @override
  String homePointsPill(int points) {
    return '+$points पॉइंट्स';
  }

  @override
  String get classHearAgain => 'ऑडियो सुनो 🔊';

  @override
  String get classHearAgainAfter => 'फिर से सुनो 🔊';

  @override
  String get classSpeaking => 'बोल रही है...';

  @override
  String get chatReadyAddWork => 'तैयार हो? अपना काम यहाँ भेजो 👇';

  @override
  String chatGreatQuizPoints(int points) {
    return 'क्विज़ बहुत बढ़िया रहा! 🎉 अब अपना काम भेजने के लिए तैयार हो? तुम्हें +$points पॉइंट्स मिलेंगे 🪙';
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
  String get chatIMadeThis => 'मैंने यह बनाया';

  @override
  String get schoolFieldRequired => 'This field is required.';

  @override
  String get schoolEntryTitle => 'Sign in through your school';

  @override
  String get schoolEntryPrompt => 'Enter your school code.';

  @override
  String get schoolIdHint => 'School code';

  @override
  String get schoolClassTitle => 'अपना क्लास कोड डालो';

  @override
  String get schoolClassPrompt => 'अपने टीचर से 6 नंबर वाला कोड माँगो।';

  @override
  String get schoolClassNext => 'आगे बढ़ो';

  @override
  String get schoolClassForgotCode => 'कोड याद नहीं?';

  @override
  String get schoolClassConfirmPrompt => 'क्या यह तुम्हारी क्लास है?';

  @override
  String get schoolClassConfirmCheck => 'देखो, क्लास और टीचर का नाम सही है ना?';

  @override
  String get schoolClassConfirmYes => 'हाँ, यही मेरी क्लास है';

  @override
  String get schoolSearchTitle => 'तुम्हारा नाम क्या है?';

  @override
  String get schoolSearchPrompt => 'फिर लिस्ट में से अपना नाम चुनो।';

  @override
  String get schoolNameHint => 'Your first name';

  @override
  String get schoolSearchButton => 'Search';

  @override
  String get schoolConfirmTitle => 'क्या यह तुम हो?';

  @override
  String get schoolConfirmPrompt => 'आगे बढ़ने के लिए \'हाँ\' दबाओ।';

  @override
  String get schoolConfirmYes => 'हाँ, मैं ही हूँ!';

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
  String get schoolThisIsMe => 'मैं ही हूँ!';

  @override
  String schoolJoinAsNewStudent(String className) {
    return '$className में अपना नाम जोड़ो';
  }

  @override
  String get schoolLanguageTitle => 'नमस्ते! मैं हूँ TAP Buddy';

  @override
  String get schoolLanguagePrompt => 'शुरू करने के लिए अपनी भाषा चुनो';

  @override
  String get schoolStart => 'शुरू करो';

  @override
  String get schoolHearAgain => 'ऑडियो सुनो 🔊';

  @override
  String get schoolTeacherSignIn => 'टीचर हैं? साइन इन करें';

  @override
  String get schoolRateLimitedTitle => 'चलो, थोड़ा आराम करते हैं';

  @override
  String get schoolRateLimitedBody =>
      'अरे, इस कंप्यूटर पर बहुत बार कोशिश हो गई!';

  @override
  String get schoolRateLimitedBody2 => 'कोड पता नहीं? अपने टीचर से पूछो।';

  @override
  String get schoolRateLimitedReady => 'You can try again now';

  @override
  String get schoolClassCodeNotFound => 'यह कोड नहीं चला। अपने टीचर से पूछो।';

  @override
  String get schoolTryAgain => 'फिर से कोशिश करो';

  @override
  String schoolTryAgainIn(String clock) {
    return '$clock में फिर से कोशिश करो';
  }

  @override
  String get schoolTryAgainInLabel => 'इतनी देर बाद फिर से कोशिश करो:';

  @override
  String get schoolTypeAtLeastTwoLetters =>
      'नीचे अपने नाम के कम से कम 2 अक्षर लिखो।';

  @override
  String schoolNoOneCalled(String query, String className) {
    return '$className में \"$query\" नाम का कोई नहीं है।';
  }

  @override
  String get schoolDidYouMean => 'क्या इनमें से कोई नाम तुम्हारा है?';

  @override
  String get audioPlay => 'सुनो';

  @override
  String get audioStop => 'रोको';

  @override
  String get classDragYourWork => 'अपना काम यहाँ खींचकर लाओ';

  @override
  String get classOr => 'या';

  @override
  String get classDropHere => 'यहाँ छोड़ो 📥';

  @override
  String get classMakeAndSend => 'चैंप, अपना प्रोजेक्ट बनाओ और यहाँ भेजो 👇';
}
