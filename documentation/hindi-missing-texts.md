# Texts with no Hindi yet

These texts show in English when the app language is Hindi. The copy sheet ("Updated Copy_10 Dec") has no Hindi for them, so the product team needs to translate them. The same list is in `hindi-missing-texts.xlsx` (same columns as the product team copy sheet, with the Hindi column empty). Last checked: 17 Dec 2026.

`{name}`, `{n}`, `{points}` and similar are filled in by the app. Keep them in the Hindi text. `\n` is a new line.

Count: 137 (and 6 more that the app does not use, see below)

| Screen | Key | English | File |
|---|---|---|---|
| SL · Open your link | `openLinkTitle` | Open your TAP link | `features/auth/presentation/open_link_screen.dart` |
| SL · Open your link | `openLinkBody` | Go to the WhatsApp message from TAP and tap the link in it. You will come back here and be ready to learn. | `features/auth/presentation/open_link_screen.dart` |
| SL · Opening the link | `linkOpening` | Opening your link... | `features/auth/presentation/link_sign_in_screen.dart` |
| SL · Opening the link | `linkNotWorkingTitle` | This link is not working | `features/auth/presentation/link_sign_in_screen.dart` |
| SL · Opening the link | `linkNotWorkingMessage` | Please ask for a new link on WhatsApp. | `features/auth/presentation/link_sign_in_screen.dart` |
| Error messages (shared, all screens) | `buttonOk` | OK | `shared/errors/friendly_error.dart` |
| Error messages (shared, all screens) | `errorCourseNotReadyTitle` | This course is not ready | `shared/errors/friendly_error.dart` |
| Error messages (shared, all screens) | `errorCourseNotReadyMessage` | We could not open your course. Please tell your teacher. | `shared/errors/friendly_error.dart` |
| Error messages (shared, all screens) | `errorSessionEndedTitle` | Please open your link again | `shared/errors/friendly_error.dart` |
| Error messages (shared, all screens) | `errorSessionEndedMessage` | Your session has ended. Open the link that TAP sent you on WhatsApp to carry on. | `shared/errors/friendly_error.dart` |
| Error messages (shared, all screens) | `errorWaitTitle` | Please wait a little | `shared/errors/friendly_error.dart` |
| Error messages (shared, all screens) | `errorWaitMessage` | Too many tries. Wait a minute, then try again. | `shared/errors/friendly_error.dart` |
| Error messages (shared, all screens) | `errorNoCourseTitle` | No course yet | `shared/errors/friendly_error.dart` |
| Error messages (shared, all screens) | `errorNoCourseMessage` | You are not in a course yet. Ask your teacher, then try again. | `shared/errors/friendly_error.dart` |
| Error messages (shared, all screens) | `errorNoInternetTitle` | No internet | `shared/errors/friendly_error.dart` |
| Error messages (shared, all screens) | `errorNoInternetMessage` | Check your internet connection, then try again. | `shared/errors/friendly_error.dart` |
| Error messages (shared, all screens) | `errorGenericTitle` | Something went wrong | `shared/errors/friendly_error.dart` |
| Error messages (shared, all screens) | `errorGenericMessage` | We could not load this. Please try again. | `shared/errors/friendly_error.dart` |
| Error messages (shared, all screens) | `errorNotFoundTitle` | We could not find you | `shared/errors/friendly_error.dart` |
| Error messages (shared, all screens) | `errorNotFoundMessage` | This phone number is not signed up for TAP yet. Please ask your teacher. | `shared/errors/friendly_error.dart` |
| M-F2-01 · Home | `homeCourseNotReady` | Your course is not ready yet. Please tell your teacher. | `features/home/presentation/home_screen.dart` |
| M-F2 · Home — activity complete | `homeCongrats` | Congrats {name}! | `features/home/presentation/widgets/completed_card.dart` |
| M-F2 · Home — activity complete | `homeActivityComplete` | Activity\ncomplete 🥳 | `features/home/presentation/widgets/completed_card.dart` |
| M-F2 · Home — activity complete | `homeDoneForWeek` | Done for the\nweek 🥳 | `features/home/presentation/widgets/completed_card.dart` |
| M-F2 · Home — activity complete | `homeKeepWinning` | Keep winning | `features/home/presentation/widgets/completed_card.dart` |
| M-F2 · Home — activity complete | `homePoints` | Points | `features/home/presentation/widgets/completed_card.dart` |
| M-F2 · Home — activity complete | `homeReadyForNext` | Ready to continue with your next activity? | `features/home/presentation/widgets/completed_card.dart` |
| M-F2 · Home — activity complete | `homeSeeYouNextWeek` | See you next week champ with a new activity video! | `features/home/presentation/widgets/completed_card.dart` |
| M-C · Class — after the activity / M-F2 · Home — activity complete | `homeLetsGo` | Let's go 🎉 | `features/classroom/presentation/widgets/class_reveal_widgets.dart, features/home/presentation/widgets/completed_card.dart` |
| M-F2 · Home — quiz pending | `homeStartQuiz` | Start Quiz | `features/home/presentation/widgets/quiz_pending_card.dart` |
| M-ME-01 · Me — project journey | `meNoProjects` | No projects yet. Finish an activity to see it here. | `features/me/presentation/project_journey.dart` |
| M-ME-01 · Me — project pop-up buttons | `switchProfileFailed` | Could not switch profile. Please try again. | `features/me/presentation/me_screen.dart` |
| M-ME-01 · Me — project pop-up (status) | `projectNotStarted` | Not started | `features/me/project_text.dart` |
| M-ME-01 · Me — project pop-up (status) | `projectNotSentDetail` | You have not sent this project yet. | `features/me/project_text.dart` |
| M-ME-01 · Me — project pop-up (status) | `projectWaitingDetail` | I'm looking at your work. Please wait. Points will be provided after feedback. | `features/me/project_text.dart` |
| M-ME-01 · Me — project pop-up (status) | `projectValidDetail` | Your project is valid. Well done! | `features/me/project_text.dart` |
| M-ME-01 · Me — project pop-up (status) | `projectNotValidDefault` | This project needs another try. | `features/me/project_text.dart` |
| M-GA · Gallery | `galleryLoadFailed` | We couldn't load the Gallery. Please try again. | `features/gallery/presentation/gallery_view.dart` |
| M-GA · Gallery | `galleryEmpty` | No shared work yet. Be the first to share yours! | `features/gallery/presentation/gallery_view.dart` |
| M-GA · Gallery | `galleryLoadMoreFailed` | We couldn't load more. Please try again. | `features/gallery/presentation/gallery_view.dart` |
| M-GA · Gallery | `galleryVideoBy` | Video by {initials} | `features/gallery/presentation/gallery_view.dart` |
| M-GA · Gallery | `galleryWorkBy` | Work by {initials} | `features/gallery/presentation/gallery_view.dart` |
| M-ME-01 · Me — project pop-up / M-GA-03 · Gallery — viewer | `galleryClose` | Close | `features/me/presentation/project_sheet.dart, shared/widgets/gallery_viewer.dart` |
| M-GA-03 · Gallery — viewer | `galleryPrevious` | Previous | `shared/widgets/gallery_viewer.dart` |
| M-GA-03 · Gallery — viewer | `galleryOpenVideo` | Open video | `shared/widgets/gallery_viewer.dart` |
| Subject tag (Home, Gallery) | `subjectArts` | Art | `shared/text/subject_label.dart` |
| Subject tag (Home, Gallery) | `subjectCoding` | Coding | `shared/text/subject_label.dart` |
| Profile select / Switch profile | `profilesNone` | No student profiles found for this account. | `features/auth/presentation/profile_select_screen.dart, shared/widgets/profile_switcher.dart` |
| Profile select / Switch profile | `profilesLoadFailed` | Could not load profiles. Please try again. | `features/auth/presentation/profile_select_screen.dart, shared/widgets/profile_switcher.dart` |
| Profile select | `profileLoadFailed` | Could not load that profile. Please try again. | `features/auth/presentation/profile_select_screen.dart` |
| Profile select / Switch profile | `profileStudent` | Student | `features/auth/presentation/profile_select_screen.dart, shared/widgets/profile_switcher.dart` |
| M-F1 · Welcome | `welcomeThere` | there | `features/welcome/presentation/welcome_screen.dart` |
| Error page | `errorPageTitle` | Something went wrong | `features/error/presentation/error_screen.dart` |
| Error page | `errorPageMessage` | We had trouble loading this page. Please check your internet connection and try again. | `features/error/presentation/error_screen.dart` |
| Error page | `errorPageDesktopMessage` | Looks like you're offline. Click below to try again. | `features/error/presentation/error_screen.dart` |
| Loading (shared) | `loadingDefault` | Loading... | `shared/widgets/loading_view.dart` |
| M-S · Class — submission card | `classFileReadFailed` | Couldn't read that file. Please try again. | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classFileAccessFailed` | Couldn't access that. Please try again. | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classStep` | STEP {n}/{total} | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classWillCheck` | I will check for: {criteria} | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classFileLoadFailed` | We couldn't load that file. Please try picking it again. | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classHintAudio` | Type or transcribe your answer here... | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classShareSubmission` | Share submission | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classSubmit` | Submit | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classSent` | Sent | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classFriendsSent` | Friends sent 👀 | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classKindEmoji` | 👉 Emoji | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classKindAudio` | 🎤 Audio | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classKindTextAudio` | 💬 Text / 🎤 Audio | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classKindVideo` | 🎥 Video | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classKindPhotoVideo` | 📸 Photo / 🎥 Video | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classHowToSubmit` | How to submit | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classCheck` | Check: {criteria} | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classScore` | Score: {score} | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classNoSubmissionPoints` | No submission points were added for this attempt. | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classPointsPill` | +{points} points | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classSubmissionHelp` | Submission Help | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-C · Class — after the activity | `classWantToContinue` | Want to continue? | `features/classroom/presentation/widgets/class_reveal_widgets.dart` |
| M-C · Class — after the activity | `classStartNext` | Start the next activity when you are ready. | `features/classroom/presentation/widgets/class_reveal_widgets.dart` |
| M-C · Class — after the activity | `classLetsGo` | Let's go | `features/classroom/presentation/widgets/class_reveal_widgets.dart` |
| M-C · Class — after the activity | `classMaybeLater` | Maybe later | `features/classroom/presentation/widgets/class_reveal_widgets.dart` |
| M-C · Class — after the activity | `classBackHome` | Back to home | `features/classroom/presentation/widgets/class_reveal_widgets.dart` |
| M-C · Class — after the activity | `classCourseComplete` | Course complete! 🎉 | `features/classroom/presentation/widgets/class_reveal_widgets.dart` |
| M-C · Class — after the activity | `classCourseCompleteBody` | You completed every activity in this course. | `features/classroom/presentation/widgets/class_reveal_widgets.dart` |
| M-C · Class — after the activity | `classWatchAnother` | Watch another video? | `features/classroom/presentation/widgets/class_reveal_widgets.dart` |
| M-C · Class — after the activity | `classYoullEarn` | YOU'LL EARN | `features/classroom/presentation/widgets/class_reveal_widgets.dart` |
| M-C · Class — after the activity | `classDidWell` | You did really well! 🎉 | `features/classroom/presentation/widgets/class_reveal_widgets.dart` |
| M-C · Class — after the activity | `classFinishedForNow` | You've finished your activities for now. Come back soon for the next one! | `features/classroom/presentation/widgets/class_reveal_widgets.dart` |
| M-C · Class — picture pieces | `classPictureSemantics` | Today's picture, {n} of 4 pieces | `features/classroom/presentation/widgets/picture_badge.dart` |
| M-C · Class — quiz | `classQuizQuestion` | Q{n}. {question} | `features/classroom/presentation/widgets/class_quiz_cards.dart` |
| M-C · Class — quiz | `classConfirm` | Confirm | `features/classroom/presentation/widgets/class_quiz_cards.dart` |
| M-C · Class — quiz | `classCorrectPoints` | Correct! +{points} points | `features/classroom/presentation/widgets/class_quiz_cards.dart` |
| M-C · Class — quiz | `classQuizDone` | Quiz done! | `features/classroom/presentation/widgets/class_quiz_cards.dart` |
| M-C · Class — quiz | `classQuizScore` | You got {correct} out of {total} correct. | `features/classroom/presentation/widgets/class_quiz_cards.dart` |
| M-C · Class — chat (TAP Buddy) | `chatSaveVideoFailed` | We could not save that you watched the video. Please check your connection and retry. | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatTryPractice` | That's a good try — let's keep practicing this one. | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatBackHome` | Back to Home | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatValidDefault` | Great work! Your project is valid ✅ | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatReadyShare` | Great quiz! 🎉 Ready to send your work now? | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatFileTooBig` | That file is too big 😅\nPlease choose a smaller photo or a shorter video. | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatSubmitAgain` | Submit Again | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatAlreadySent` | You already sent this work. Let's go on! 💪 | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatSendWorkFailed` | We could not send your work. Please check your connection and retry. | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatSaveSubmissionFailed` | We could not save your completed submission. Please check your connection and retry. | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatQuizComplete` | Quiz complete! | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatTodayPlay` | Today we will build with {unit}!\nWatch a short video, then make your own project. | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatSaveQuizFailed` | We could not save your quiz result. Please check your connection and retry. | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatSaveSubmissionStill` | Still could not save your submission progress. Please check your connection and retry. | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatSaveVideoStill` | We still could not save the video checkpoint. Please check your connection and retry. | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatSaveGeneric` | Something went wrong saving your progress. | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — chat (TAP Buddy) | `chatPraise` | I am SO proud of you {name} 🥹 That's the spirit! [+{points} pts] | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — after the activity | `classPicturePartTitle` | {n} of 4 pieces opened | `features/classroom/presentation/widgets/class_reveal_widgets.dart` |
| M-C · Class — after the activity | `classPicturePartBody` | Finish each step to open the whole picture | `features/classroom/presentation/widgets/class_reveal_widgets.dart` |
| M-C · Class — chat (TAP Buddy) | `chatVideoRepeat` | Points are given only the first time you watch the video 🎬\n\nNow it’s time to do the activity submission 🌟 | `features/classroom/providers/video_reward.dart` |
| Header (all screens) | `headerPoints` | {points, plural, =1{1 Point} other{{points} Points}} | `shared/widgets/app_header.dart` |
| M-S · Class — confirm submission | `classRightVideo` | Video · right kind for this activity | `features/classroom/presentation/widgets/submission_confirm_dialog.dart` |
| M-S · Class — submission card | `classVideoNeeded` | 1 video needed | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classPhotoOrVideoNeeded` | 1 photo or video needed | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-S · Class — submission card | `classNotAVideo` | Oh no champ! 😞 This is not a video. Try another one 🙂 | `features/classroom/presentation/widgets/class_submission_card.dart` |
| M-C · Class — chat (TAP Buddy) | `chatWaitingHi` | Hey {name}! 🥳🎉\nThanks for sending me your work. | `features/classroom/providers/class_chat_controller.dart` |
| M-C · Class — results / offline | `classOfflineTitle` | Hi {name}!\nThe app is not working right now. | `features/classroom/presentation/widgets/class_results_cards.dart` |
| M-S-06 · Ask TAP Buddy (help) | `askTapHello` | Hello {name}!\nHow may I help you? | `shared/ask_tap/ask_tap_sheet.dart` |
| M-S-06 · Ask TAP Buddy (help) | `askTapBusy` | I need a short rest 😅 Please ask me again in a little while. | `shared/ask_tap/ask_tap_sheet.dart` |
| M-S-06 · Ask TAP Buddy (help) | `askTapFailed` | I could not answer right now. Please try again. | `shared/ask_tap/ask_tap_sheet.dart` |
| M-GA · Gallery / M-GA-03 · Gallery — viewer | `galleryNotHereBody` | Share your work to show it to TAP students. | `features/gallery/presentation/gallery_view.dart, shared/widgets/gallery_viewer.dart` |
| M-GA · Gallery | `galleryNotHerePoints` | Share it to earn +{points} points and show it to TAP students. | `features/gallery/presentation/gallery_view.dart` |
| M-GA-03 · Gallery — viewer | `galleryWantToSharePoints` | Share it to earn +{points} points. | `shared/widgets/gallery_viewer.dart` |
| M-GA · Gallery | `galleryYouSuffix` | {name} (You) | `features/gallery/presentation/gallery_view.dart` |
| M-ME-01 · Me — project pop-up buttons | `meStartQuiz` | Start Quiz | `features/me/presentation/me_screen.dart` |
| M-ME-01 · Me — project pop-up buttons | `meCheckFeedback` | Check Feedback | `features/me/presentation/me_screen.dart` |
| M-ME-01 · Me — project pop-up buttons | `meReshareSubmission` | Reshare Submission | `features/me/presentation/me_screen.dart` |
| M-ME-01 · Me — project pop-up | `projectShared` | Shared {date} | `features/me/presentation/project_sheet.dart` |
| M-ME-01 · Me — project pop-up | `projectWarning` | You’ll get points only when you send your work as a photo or video 📷\nI know you’ll do better next time 💪 | `features/me/presentation/project_sheet.dart` |
| M-ME-03 · Me — edit profile | `editProfileSaveFailed` | We could not save your changes. Please try again in a minute. | `features/settings/presentation/edit_profile_screen.dart` |
| M-ME-01 · Me — project pop-up (status) | `projectWrongSubmission` | Wrong submission | `features/me/project_text.dart` |
| M-GA · Gallery / M-F2 · Home — quiz pending / M-F2 · Home — send project / start_activity_card / submission_pending_card | `homePointsPill` | +{points} points | `features/gallery/presentation/gallery_view.dart, features/home/presentation/widgets/quiz_pending_card.dart, features/home/presentation/widgets/send_project_card.dart, features/home/presentation/widgets/start_activity_card.dart, features/home/presentation/widgets/submission_pending_card.dart` |
| M-S · Class — add your work | `classVideoOption` | Video | `features/classroom/presentation/widgets/media_source_sheet.dart` |

## In the arb file but not used in the app

No screen shows these. Do not translate them. They can be deleted from the arb files.

| Key | English |
|---|---|
| `homeCheckAgain` | Check again |
| `classPictureUnlocked` | Congratulations !!🎉 You have unlocked today's picture |
| `classPictureLocked` | Finish each step to open today's secret picture! ✨ |
| `chatSendCorrected` | {reason}\n\nNo worries, just send it again! |
| `chatSendCorrectedOnly` | Hi {name} 👋\nI couldn’t check your work 🥺 The photo was a bit blurry, or it wasn’t from today’s activity.\n\nNo worries, just send it again! |
| `classYourPoints` | Your points |

## Not in this list

- The quiz answer options are English in 13 of 14 Hindi course files. This is a content gap in the course files, not an app text.
- "देखो" (the Watch step label) was added by the developer. The sheet has no Hindi for it. Please confirm.
- "{n} of 4 pieces opened" and "Finish each step to open the whole picture" (the picture sheet) are in the list above.
