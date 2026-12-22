# UI gaps: Figma "Student App Direction" vs the app

Source: the design has six screens (Screen 1 Who is learning, Screen 2 Home, Screen 3 Event, Screen 4 Class, Screen 5 Gallery, Screen 6 Me). The **45 separate frames** are PNG files in `/home/rjs/Documents/TAP/Requirements/student-app-direction-export/`. The first six large exports are in `/home/rjs/dev/tap/app_design_v1/Student App Direction/`.

**Names:** "Screen 1" to "Screen 6" are the screens of the design. "F-1" to "F-8" are the frames that must be corrected (in the requirements). They are different lists.

**Updated 2026-11-05** to follow `v1-requirements.md`. **The requirements always win.** Where the design and the requirements differ, we follow the requirements. The Figma frames that must be corrected are listed in section 3 of the requirements, "Figma frames that need correcting" ("F-1" to "F-8"). The R-numbers below point to the requirements. The task numbers (D1, D2 and so on) are in `v1-task-breakdown.md`.

How this was made: I looked at the exported images and skimmed the app code.
I did not run the app. I could not read the Figma file itself (no edit access),
so colors, fonts and spacing below are read from images. They are close, not exact.
Check them in Figma before you build.

## Decisions that change the design

- **3 tabs, no Class tab** (R-1, R-2). The bottom nav has Home, Gallery and Me. The mockups for Screen 2, Screen 3 and Screen 5 still show 4 tabs (F-3). Screen 4 "Class" is the **activity flow** (Watch, Make, Quiz, Results). The student opens it from Home.
- **The v1 test release is mid-November** for 30 to 100 kids. The flow is hardcoded and linear (R-61).
- **No deadline in v1** (R-72). Remove the countdown and the "time left" pills (F-8).
- **No theme switch in v1** (R-73, F-4). The app stays light.
- **No weekly limit in v1** (R-39). **Streaks are paused** (section 2 of the requirements), and **gems are not in the design**.
- **Points follow R-75**, not the numbers in the frames (F-5): video +10, work shared +25, each correct quiz answer +1, correct work +10 after valid feedback.
- **Events and the announcement banner are later (v1.1)** (R-5, R-86). Home keeps an empty place for a banner (R-94).
- **Edit profile is later** (R-74). Voice notes are later (R-10, R-65). Text submissions are later (R-63).
- **Messages never play by themselves** (R-17). The speaker icon plays a pre-recorded audio clip. There is **no text-to-speech**.

## Summary

| Figma screen | App today | In v1? | Gap |
|---|---|---|---|
| Bottom nav | 4 tabs (Home, Class, Passport, Profile) | Yes (R-1) | Change to 3 tabs: Home, Gallery, Me (task D1) |
| Screen 1 Who is learning | `profile_select_screen.dart` | Yes (R-3) | Small to medium (D1, D2) |
| Screen 2 Home | `home_screen.dart` | Yes (R-4) | Medium (D7) |
| Screen 3 Event | None | **No, v1.1** (R-5, R-86) | Not built in v1 |
| Screen 4 Class / activity flow | `class_screen.dart` | Yes (R-61 to R-70) | Medium to large (D3 to D6) |
| Screen 5 Gallery | None (Passport is different) | The tab: yes. The content: P2 (D9) | New |
| Screen 6 Me | `passport_screen.dart` + `settings_screen.dart` | Yes, without Edit profile (R-7) | Large (D8) |

## Shared pieces

- **Bottom nav** (`lib/shared/widgets/app_nav.dart`):
  - Go from 4 items to 3: Home, Gallery, Me.
  - Remove the Class route as a tab. Keep it as a pushed route from Home.
  - Rename Passport to Gallery and Profile to Me.
  - The active tab is a filled purple block with white text. The app already does this.
  - Inactive icons in the design are dark grey rounded squares. The app already does this too.
  - Check the new item widths.
  - The Gallery tab always exists, also when the Gallery has no content yet. Then it shows the curriculum's example works (R-1, R-58).
- **Header** (`lib/shared/widgets/app_header.dart`):
  - Design: TAP and government logos as two small grey chips (top left).
  - Below that: "Hi Aarav 👋", a points pill ("3 Points"), and an "Ask TAP" pill.
  - The app header is a different layout, with a bigger brand block and dividers.
  - Build one new header for Home, Gallery and Me.
  - The points pill shows the total from the server (R-75). In the Results step, the header points update **after the "Yes" tap**, when the "YOU WON" card shows them, so the reveal is not spoiled (R-68).
- **Back header for the activity flow** (Screen 4):
  - Design: round back button, title or points pill, "Ask TAP" pill.
  - The app has a long bar with dividers and a large back icon.
- **Theme** (`lib/core/theme/app_theme.dart`):
  - The purple (`#5B5BD6`) and the Inter font look the same as the design. The accent color may change to green: not decided (R-8).
  - Missing: a full text style set. Only 2 styles exist today.
  - Missing: shared tokens for the pill shape, the card radius and the light purple chip color.
  - Many screens use raw colors instead. Move them into the theme before building new screens.
  - Fonts are bundled in the app. The page must not download a font. Replace the 7.6 MB loader GIF with a light one (R-43, task D0).
- **Reusable widgets to add**:
  - Pill / chip (points, status)
  - Avatar with initials ("AK")
  - Primary button
  - Soft purple button ("Load more", "Ask TAP")
  - Card with image placeholder
  - Status tags (Feedback pending, Wrong format, You've shared)
  - Speaker icon for chat messages (plays a clip, see "Audio" below)
  - Today's picture badge, 0/4 to 4/4 (R-69, task D16)
- **Offline screen** (R-71): "I am not able to talk to you. Looks like you're offline", with a Retry button. One exception: a quiz that has already started can be finished without a network (R-91).

## Screen 1: Who is learning

Screens: choose a profile, a profile selected, "Welcome Back, Aarav! Are you ready for a New Year?".

- **Design**:
  - Big round buddy picture.
  - Title "Welcome" and the line "Hi Champ, please select who I will talk to".
  - A "Hear again" button.
  - Profile rows with initials, "Class 5 • Science", and a Select button.
  - The picked row gets a purple border and a "Selected ✓" tag.
  - A Continue button appears after you pick one.
  - Then a welcome-back screen with a larger picture.
- **App today**: title "Who's learning today?", a list of profiles, no buddy picture,
  no "Hear again", different wording.
- **In v1** (R-3, R-32, R-34):
  - The student opens the app from the WhatsApp magic link. The link carries the phone.
  - If the phone has one child, the app goes straight in. If it has several, the student picks a name.
  - There is no password and no onboarding in the app. The kids are already registered.
  - The student can switch profile later from Me.
  - No photos of students. The TAP Buddy picture is used (R-60).
- **To do** (tasks D1, D2):
  - Redo the layout and add the picture.
  - "Hear again" plays a **pre-recorded clip** (R-17, R-62). It is not text-to-speech. Hide the button when the message has no clip in the student's language (R-54, R-55).
  - Add the selected state and the Continue button.
  - Add the welcome-back screen.
  - Use the translated fallback for "Champ" when the name is missing (R-25).

## Screen 2: Home

- **Design**:
  - Header (logos, "Hi Aarav 👋", points pill, "Ask TAP").
  - An optional **event banner** at the top (light purple). It shows the event name, a short line, and a "Starts in 3 days" pill.
    Its button is Join or Continue.
  - One big **activity card**: image, title, "+40 points" tag, and a Start Activity button.
    A "Pending: Submission" tag and a time-left tag show up when a submission is waiting.
    In that state the button says "Send Submission".
- **App today**: a stage-based dashboard (`start_activity_card`, `send_project_card`,
  `quiz_pending_card`, `completed_card`, a card deck).
  The idea matches, but the look and layout differ.
- **In v1** (R-4, R-83, R-94):
  - Home shows **one** activity card. The next activity opens only after valid feedback for the one before.
  - The card states are: start, submission pending, send submission.
  - The banner place is **empty in v1**. The app reads banners from one place in the Worker, which returns an empty list. Keep the room above the card.
  - No time-left tag (R-72).
  - The points on the card: **not decided** (open question 3). R-75 gives points for each step, not one total, so "+40" is not right.
- **To do** (task D7):
  - Restyle the cards to the new look.
  - Keep the banner place (empty).
  - Check that every state in the app has a design. The design shows only "start" and "send submission". There is no design for "quiz pending" or "completed". The designer has to add them or confirm that we reuse the existing ones.

## Screen 3: Event (Builder Festival)

**Later (v1.1).** Not built in v1 (R-5, R-86). Events are a new feature in `frappe_tap`. They are standalone, not linked to a course, and only one event is active for a batch at a time.

- **Design**: an event card, a chat with the buddy, a video card, an "I want to take part" button,
  day choices (Today, Tomorrow, Saturday, Sunday), and a reminder message.
  The event card shows a "12,480 students across India are taking part" strip.
- **For v1**: only leave room for it (R-94). Do not build the screen.
- **Still open for v1.1**: is the chat scripted or does it use the buddy API? Is the "students across India" number real data?

## Screen 4: Class (activity flow)

About 30 frames. This is the biggest design.

- **Design**:
  - Four steps at the top: Watch, Make, Quiz, Results.
  - Chat style with the buddy.
  - Video card with a big purple play button.
  - Make step: write, photo, and voice-note modes.
  - Camera and gallery picker as a bottom sheet.
  - A TAP Buddy help panel.
  - Feedback and error states (wrong format, send again).
  - Quiz cards with right and wrong answers.
  - Result screens with big prize pictures ("WOW Champ", "10 points").
  - A floating buddy button at the bottom right.
- **App today**: `class_screen.dart` and the widgets in `classroom/presentation/widgets/`.
  The pieces exist (video, submission, quiz, reveal, checkpoint).
- **In v1:**
  - **The steps, in this order:** Watch, Make, Quiz, Results, with a step bar (R-61).
  - **Watch (R-62, R-90, D3):** the intro with "Hear again", then the video (YouTube, about 10 minutes). The student taps **"I watched it"**. The button turns on after 5 minutes. It gives +10. The app does not check the video. The Figma has no frame for this button (F-7).
  - **Make (R-63, R-64, R-66, D5):** a **photo or a video** only. The student can take or choose it, sees a preview, and sends. The video is limited to 90 seconds (R-9). A refused camera gives a clear message (R-11). A failed upload does not lose the work (R-13). The student can choose **"I'll do it later"**: the app goes on to the Quiz and asks again after it. The text and voice versions are later.
  - **Quiz (R-67, R-91, D4):** text questions only. All questions come together, and the app gives right or wrong at once. The answers are sent when the quiz ends. The server checks them again and its result counts. A started quiz can be finished offline.
  - **Results (R-68, R-16, D6, D13, D17):** feedback messages, each with a speaker icon. Then "Yes" for the total points, and a "YOU WON" card that waits for the tap. If the feedback is not ready, the app shows a waiting screen (F-6) and a "taking longer than expected" state. The Results step also opens from the WhatsApp feedback link. If the work is **not valid**, the student gets 0 points, sees why and must **send again** (R-76).
  - **Today's picture badge** (R-69, D16): 0/4 to 4/4 on every screen. The 4th piece unlocks only after valid feedback. The badge and the Results step wait for the server's result.
  - **Ask TAP** (R-70, D10): a help panel with **prepopulated questions** for the step. No text box and no microphone. This is P2.
  - **Audio** (R-17, D15): the speaker icon on a message plays a clip when the student taps it. The feedback audio uses the same player (R-56).
- **To do**:
  - Compare the app one frame at a time after the shared parts are done.
  - Add the step bar if it is missing.
  - Restyle the chat bubbles and the cards.
  - Skip the voice-recording frames and the text mode (later).
  - Ask the designer for the missing frames: "I watched it" (F-7), the waiting screen label (F-6), the "not valid" state, the quiz states (answers could not be sent, quiz continues) and "taking longer than expected".
  - Use the 45 separate frames in `student-app-direction-export/` for detail. The large export was too small to read.

## Screen 5: Gallery (new tab)

- **Design**:
  - Header, then "THIS WEEK'S ACTIVITY", the activity title, a time-left pill and a points pill.
  - "Your submission": shows your work with a "You've shared" tag.
    If you have not shared, it shows a dashed box and a "Share your work" button.
  - "From TAP students like you": a two-column grid of other learners' work with name and initials. A "Load more" button.
  - Full-screen viewer: "1 of 9", a close button, previous and next arrows, "Swipe to see more".
    It has a "Want to share your work too?" prompt for learners who have not shared.
- **App today**: Passport. It is a different feature, so this is a new screen.
- **In v1** (R-6, R-58, R-59, R-85, R-88, D9):
  - The tab always exists. Without content it shows the curriculum's **example works**, which are not other students' work (R-58).
  - Other students' work is shown only if its feedback says it is **valid**. Only pictures and videos. The order is random. A few items at a time (5 to 10). Each shows **initials only** (R-59, R-85).
  - The Gallery reads **copies in R2**, made after valid feedback. The student's own work stays private in GCS (R-88).
  - No time-left pill (R-72).
  - **Frame mismatches** (frame "M-GA-02 · Gallery — not shared yet"): (a) each card shows a **name** ("Priya S.") next to the initials chip, but R-85 says **initials only**; (b) the caption "Class 4 · same activity · shared from schools across TAP" says the work is filtered by class and activity, but in v1 the order is random and any valid work is shown (R-85); (c) the pill "Ends in 2 days 15 hrs" and the text "Share it before the timer ends to earn +25 points" show a deadline, which v1 does not have (R-72), and the points follow R-75. The designer has to fix these frames.
  - The designer says the Gallery design is still being shaped (R-6).
  - The Gallery content is **P2**: it can follow the first test.
- **To do**: the tab and an empty state with the examples first. Then the grid, the viewer and a provider (task D9). The data side is the risk.
- **Passport content**: Passport is replaced by Me (R-7). Streaks are paused (section 2) and gems are not in the design.

## Screen 6: Me

About 10 frames.

- **Design**:
  - "Not Aarav? Switch to your profile" strip with a Switch profile button.
  - Profile card (name, verified tick, class, school, Edit profile).
  - Buddy level picture and skill chips ("Making new things").
  - Level bar ("Bronze Buddy", "120 / 400 points").
  - Total points card with a "What are points?" hint.
  - A "My projects this year" path map (3 / 6 done).
  - Project detail and feedback screens ("Feedback pending", "Feedback given", "Wrong format").
  - Edit profile form.
  - Settings sheet (app language, read messages aloud, theme: default, light, dark).
  - Switch Profile sheet.
- **App today**: Passport (points only since M0; the gems and streak cards were removed) and Profile/Settings (`settings_screen.dart`,
  `profile_details_view.dart`, `profile_switcher.dart`). They are two separate places.
- **In v1** (R-7, R-73, R-74, R-87, R-95, D8):
  - One Me screen: profile, level, points, "My projects this year", project feedback screens, settings and switch profile.
  - **Edit profile is later** (R-74). Do not build the form or the save call. Show the profile data only.
  - **Level names and thresholds** are server settings (R-41).
  - **"My projects"** reads the submissions, the feedback (valid or not), the points and the course's assignments. There are 6 projects a year (R-87).
  - **Skill chips** ("I'm getting better at") are removed from Me (team decision, 2026-11-18). Skill tags come later with the activity-level tags (R-95).
  - **Settings:** app language and account options. **No theme switch** (R-73, F-4). The messages are not read aloud automatically (R-17). The speaker icons on messages replace "read messages aloud".
  - **No Sign out** in v1 (R-35). "Deactivate" and "Delete account" are later (R-36).
- **To do**:
  - Merge Passport and Profile into one Me screen.
  - Add the levels, the projects path map and the feedback detail screens (new).
  - Check that the Switch Profile sheet matches the design.

## Things the design needs that the app may not have

| Item | Status |
|---|---|
| Text-to-speech | **Not needed.** Messages use pre-recorded clips (R-17). |
| Dark theme | **Not in v1** (R-73). |
| Events | **Later, v1.1** (R-5, R-86). |
| Gallery of other learners' work | **P2.** The tab and the examples come first. |
| Skill chips | Fixed placeholders (R-95). |
| Buddy levels | Server settings (R-41). |
| Voice-note recording | **Later** (R-10, R-65). |
| Edit profile | **Later** (R-74). |
| Audio player for clips | **New, needed** (R-17, R-56, task D15). |
| Today's picture badge | **New, needed** (R-69, task D16). |

## Suggested order

This follows the task list (`v1-task-breakdown.md`, group D).

1. **Clean up and the theme** (D0): remove hard-coded values, streaks and gems, bundle the fonts, text styles, tokens, shared widgets, the new header. Put the **Hindi and English text** (D14) in place here, so new screens use translation files from the start.
2. **App shell and nav** (D1): 3 tabs, with Class as a pushed route, the offline screen.
3. **Login screens** (D2): the magic link, the name picker, switch profile. And **Screen 1** (the welcome-back screen).
4. **Screen 4 the activity flow, one step at a time**: Watch (D3), Make (D5), Quiz (D4), then the **audio player (D15) before Results**, because Results uses the speaker icons (D6 depends on D15), then Results (D6, D17) and the badge (D16). Add the **interaction events** (D18) after the Quiz (D4) and Results (D6) exist, because it logs their steps.
5. **Screen 2 Home** (D7).
6. **Screen 6 Me** (D8).
7. **Feedback link** (D13) if the product team approves it (O-28).
8. After the first test (P2): **Screen 5 Gallery** content (D9) and **Ask TAP** (D10).
9. **Screen 3 Event** is v1.1.

Each step is its own commit on its own branch, so you can review it by itself.

## Open questions

Answered since the first version:
- Text-to-speech: not in scope. Clips are used (R-17).
- Dark theme: not in v1 (R-73).
- Events: v1.1 (R-86).
- Gallery data: the Worker reads copies in R2 (R-85, R-88).
- Passport content: replaced by Me. Streaks are paused (section 2) and gems are not in the design (R-7).

Still open:
1. Can we get edit access to the Figma file? It gives exact colors, sizes and fonts (task A4).
2. The designer has to fix the frames in F-1 to F-8 and add the missing ones:
   - "I watched it" (F-7) and the waiting label (F-6);
   - "quiz pending" and "completed" on Home, and the "not valid" state;
   - **new quiz states:** the answers could not be sent (with Retry), and the student comes back and the quiz continues from the saved answers (R-91);
   - the **Gallery frames**: initials only, no "Class 4 · same activity" caption, no timer;
   - **"taking longer than expected"** when the feedback does not arrive (task D17, decision A13).
3. **What does the Home card show for points, if anything?** The design shows "+40 points". R-75 gives points for each step (video +10, sharing +25, each correct quiz answer +1, valid work +10), not one total for the activity. Neither the requirements nor the docs say which number the card shows. Options: show nothing, show the sum of the steps, or show only the steps that give points at once. The product team has to decide (R-4).
4. Does the accent color change to green (R-8)?
5. The Gallery design is still being shaped (R-6).

## Desktop and mobile alignment, December 2026

Where the app and the Figma differ **on purpose**, or where we need an answer from the product team. Each task adds its rows. Figma file `KNgh2B5HnZT7YMRdLWpp45`, page "App Design_Jan'27 Release".

| Screen | What differs | Why | Who decides |
|---|---|---|---|
| F1 / M-F1 Who is learning | The Figma text is "Hi Champ, please select who I will talk to". The app uses the copy sheet text. | The copy sheet wins over Figma text. | Product team: confirm the sheet text is final. |
| F1 / M-F1 Who is learning | No "Hear again" button. | v1 has no audio (R-10, R-17). | Product team: v1.1 audio. |
| F1 / M-F1 Who is learning | The "Selected" chip uses the Figma check icon. The copy "Selected ✓" has its own tick, so the app removes it. | One tick only. | Product team: use "Selected" in the sheet. |
| F2-01 Home (desktop) | Quiz, send-work and waiting stages show the same TAP Buddy picture as the start stage. | Product team, 14 Dec: only the messages change. | Product team: confirm for "feedback ready". |
| F2-01 Home (desktop) | The bottom bar says "Profile". Figma says "Me". | The app text comes from the copy sheet. | Product team: confirm the label. |
| F2-01 Home (desktop) | The "done" screen keeps its own two-picture layout. | There is no desktop frame for it. | Design team. |
| F2-01 Home (desktop) | The card button label is 18/24 medium. On the sign-in screens it is 20/30 regular. | Each frame was followed as drawn. | Design team: one style? |
| Desktop sign-in and Home | Names and points in the frames ("Aarav", "3 Points", "+40") are samples. The app shows the student's name and the points from `/app/config`. | A sample is not a rule. | None. |
| F4 Class shell (desktop) | The panel line follows the state: pieces uncovered, whether Make was skipped, whether the quiz is done, and whether feedback was shown (TXT-0298 to 0311). The four texts TXT-0305, 0306, 0308 and 0310 are in Figma (S-07, S-08, C24), so they are used. | Found in Figma frames S-07, S-08 and C24. | None. |
| F4 Class shell (desktop) | The panel title says "Today's puzzle" (copy sheet). Figma says "picture". | The copy sheet wins over Figma text. | None. |
| F4 Class shell (desktop) | "Make later": amber dashed dot at 28 and the same chat messages as the phone. Figma S-07 draws it; the faded upload box in S-07 is not copied (the box is hidden after the skip, as on the phone). | Product team, 15 Dec: same behaviour as the phone. | None. |
| F4 Class shell (desktop) | No timer in the top bar, no "Hear again" button, no speaker icons. | R-72 (no deadline) and v1 has no audio. | Product team: v1.1 audio. |
| F4 Class shell (desktop) | The white chat column fills the free height. In Figma it grows with the content. | A column that ends in the middle of the page looks broken in a real browser. | Design team: confirm. |
| F4 Class (desktop) | No frame for: loading, no enrolment, waiting for feedback inside the chat, wrong quiz answer. They use the phone layout inside the 920 column. | Not invented. | Design team: send frames. |
| F4 Class quiz (desktop) | At 3 pieces the panel line is "Just 1 piece left! / See your results to unlock it." before the feedback, and "3 of 4 pieces uncovered. Almost there!" after it (C22, C24). | Both are in Figma. | None. |
| F4 Class quiz (desktop) | No Confirm button and no question picture in C21. The app keeps its Confirm button (phone size, 800 wide) and no picture. | Not invented. | Design team: how does a child send the answer on desktop? |
| F4 Class quiz (desktop) | The "Correct answer" toast shows "+N points" with N from `/app/config` (`quiz.points_per_correct_answer`; the frame has +15 as a sample). It is the rule value. The Worker still confirms the real points once, at the end (R-41, R-91). | The rule is known on the phone; the server decides the total. | Backend developer: points for each answer, if the toast must show the server's number. |
| F4 Class quiz (desktop) | No frame for a wrong answer on desktop. The phone card (300 wide) is used. | Not invented. | Design team: send a frame. |
| F4 Class (desktop) | Speaker (replay) icon on the bubbles is left out. | v1 has no audio. | Product team: v1.1 audio. |
| F4 Class (desktop) | Figma's quiz start (C20) shows a "Let's begin" sticker picture and a "Quiz" button. The app shows the picture in a 440 grey bubble (C25A size) and the "Quiz" button at 360×80. | Done in 3c. | None. |
| F4 Send work (desktop) | Drag and drop (S-01, S-02): "Drag your work here", "or", the "Drop it here 📥" box and the chat highlight. The drop box title is the same text for every activity ("Drag your work here"), where Figma's component has "Drag your screenshot here". | Done. The Figma component has a title per activity format. The copy sheet has one text (TXT-0301). | Product team: a title per format? |
| F4 Send work (desktop) | The task card has no speaker icon. The "TODAY'S ACTIVITY" chip shows the app text (🏎️🏎️); Figma draws 📣📣📣. | No audio. The chip text is the app's text. | Product team: which emoji? |
| F4 Send work (desktop) | The "Upload preview" is a centred 720 dialog (S-03). The phone keeps its full screen. | Figma S-03. | None. |
| F4 Send work (desktop) | S-08 (ask again after the quiz) follows Figma: a bubble, the drop zone and a "Not today" button, all in the chat. Tracker #23 asks for a pop-up; Figma S-08 and S-05 show no pop-up. | Figma is the source. | Product team: is a pop-up wanted? Then send a frame. |
| F4 Results (desktop) | C27 ("YOU WON") has no Continue button in Figma. The app keeps a 440×80 one so the child can go on. | A child must be able to continue. | Design team: how does the child go on? |
| F4 Video (desktop) | The video box is 768×630, not 16:9, so YouTube can show black bars. The "2:00" length badge is left out (no length data). | Figma C03 size; no data. | Backend developer: video length. |
| F5 Gallery (desktop) | No countdown ("Ends in 2 days 15 hrs") in the header. | v1 has no deadline (R-72). | Product team: v1.1. |
| F5 Gallery (desktop) | The section title says "Your work" (copy sheet TXT-0139). Figma says "Your submission". | The copy sheet wins over Figma text. | None. |
| F5 Gallery (desktop) | The share button says "Share your work" (TXT-0153), in the header, the prompt and the overlay. Figma says "Send Submission" on the prompt and the overlay. | The copy sheet wins. | Product team: confirm. |
| F5 Gallery (desktop) | The overlay position is "1/9". Figma says "1 of 9". The sheet cell for it is a date by mistake (TXT-0154). | Kept from the phone. | Product team: fix the sheet cell. |
| F5 Gallery (desktop) | The overlay question is "Want to try making this yourself?" (revised text TXT-0317). Figma shows the older "similar work". | The revised copy wins. | None. |
| F5 Gallery (desktop) | "(You)" is the same colour as the name. Figma colours it purple. | The text comes from one translated string. | Split the string if needed. |
| F5 Gallery (desktop) | The overlay shows one work and moves with the arrows. No swipe. A video shows the play icon and "Open video". | Desktop has a mouse. | None. |
| F5 Gallery (desktop) | Tracker S1 #8 (cards too big, name missing): the cards are 362 x 332 as in Figma; the name shows when the Worker sends it. | Figma GA-01. | Backend developer: the short name for each work. |
| F6 Me (desktop) | The title says "Projects this year" and the greeting "Welcome, Aarav 👋" (copy sheet). Figma ME-01 says "My projects this year" and "Welcome Aarav 👋". | The copy sheet wins over Figma text. | None. |
| F6 Me (desktop) | ME-01 text "Here is how you are doing this year", "My level" and "I'm getting better at" are older. The app uses the sheet: "Here's how you're doing this year", "Level", "You're getting better at". | The copy sheet wins. | None. |
| F6 Me (desktop) | The button says "Switch profile" (sheet). Figma says "Switch Profile". | The copy sheet wins. | None. |
| F6 Me (desktop) | The profile card shows the subject word ("Science"). Figma and the sheet (TXT-0164) show "Science Lab", which is a sample course name. | We only know the subject, not the course name, on Me. | Backend developer: course name on Me? |
| F6 Me (desktop) | The trophy has no "2026–27 complete" line and the flag says "Start" only (no "Start of 2026–27"). | The school year is not known (same as the phone). | Product team / backend developer: the school year. |
| F6 Me (desktop) | The level picture is the whole Bronze picture (220×275). Figma crops it, zoomed. | One picture for every level until the art for the other levels comes. | Design team: the cropped art. |
| F6 Me (desktop) | The journey path uses the Figma ME-02 offsets (80, 110, 60, -50, -110, -40) in a 706 wide map. ME-01 draws other offsets for the same points; the frames are samples. | One list, repeated for a longer year. | None. |
| F6 Me (desktop) | The bottom nav stays on Me (nav only on Home, Gallery, Me). | Product team, 15 Dec. | None. |
| F6 Me pop-up (desktop) | The project details are a centred 720 card on a dark scrim, as in ME-01. Padding follows the "feedback given" frame (40 / 24 / 32); the "pending" frame draws 32 / 24. | One padding for all states. | Design team: confirm. |
| F6 Me pop-up (desktop) | Figma has two red pills, "Wrong format" and "Wrong submission". The app has one state for work that was not right, so both show the same text (the sheet text "Wrong submission"). | The Worker sends one "not valid" state. | Backend developer: a reason code. |
| F6 Me pop-up (desktop) | The "Wrong format" frame shows a voice note (mic icon, "Voice note · 0:18") in the picture box. The app does not know the file type, so it shows the picture box. | No media type on the project list. | Backend developer: media type and length. |
| F6 Me pop-up (desktop) | The points on the byline are the rule value (`/app/config`), not the sample "+40". Pending shows "Points after feedback". | A sample is not a rule. | None. |
| F6 Me (desktop) | The tapped project gets a dashed 96 ring while its pop-up is open (ME-01 "project tapped"). | Figma frame 2189:12993. | None. |
| F6 Me (desktop) | Each journey circle has the flat 6 px shadow (grey for locked, dark purple for the others). | Figma ME-01. The phone is unchanged. | Design team: same on the phone? |
| F6 Settings (desktop) | The drawer is 480 wide from the right edge (ME-04). The cards stay grey and disabled (nothing works yet in v1). The account text follows the sheet ("Hi Champ! Want to take a break…"); Figma says "Hi Champ, If you need to take a break…". Both account buttons use the red text of the Figma desktop frame (the phone keeps amber for Deactivate). | The copy sheet wins. | Design team: one colour? |
| F6 Edit profile (desktop) | The form is the profile card on Me (ME-03): `/profile` on a wide window shows Me with the form in the right column. There is no Back button; the nav "Me" goes back. Field values are dark; Figma draws them grey. The button says "Save and continue" (sheet), Figma "Update & continue"; the title "Your details" (sheet), Figma "Personal Details". | The copy sheet wins; grey text looks like a placeholder. | Design team: value colour. |
| F6 Edit profile | The language field shows its own script in Hindi ("हिंदी"), so no English word stays. Grade and the sibling question are still not saved (no API). | Copy sheet TXT-0228. | Backend developer: fields. |
| F6 Switch profile (desktop) | A 680 card on a dark scrim (ME-05). The selected row has no outline on desktop (Figma). The line under the title is "Who is learning with me today?" (sheet, sign-in). Figma ME-05 says "Hi Champ, please select who I will talk to"; this text is not in the copy sheet. | Text missing from the sheet stays as the app has it. | Product team: add the text to the sheet. |

## Tracker notes, 15 Dec

- #22 (wrong format after the backend feedback): this is a pop-up from the journey widget on the Me page, not the red drop zone in S-05. The red drop zone is the instant check when a file is dropped or picked. #22 belongs to the Me task (F6).
- #19 (left or right aligned photo): raised with the product team. Desktop follows Figma C19 (right) until they answer.
- #13 (bottom nav on the class screen): removed at every size. Only Home, Gallery and Me have the bar; the header back arrow goes to Home (product, 15 Dec).
- Send work (desktop): "I'll do it later" is under "Need help?" and comes 3 seconds after it (product, 15 Dec). Figma S-05 draws them side by side. The 3 seconds apply on the phone too.
- #21 (Need help options): waiting for the product team. No change.

## Done: Me, project details (feedback) on desktop

Built in the F6 task (15 Dec): the details open as a centred 720 card with the title and chip on one line, the date and points on one line, the picture, then the feedback. See the F6 Me pop-up rows above. Hindi leftovers are listed in `documentation/hindi-missing-texts.md`.
