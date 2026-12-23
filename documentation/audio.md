# Audio (speaker icon)

The speaker icon plays a voice clip of a TAP Buddy message. Fixed messages are made ahead of time by `scripts/make_audio.py`. This page says which texts get audio and how names are spoken.

## Where the files are

The clips are bundled in the app: `assets/audio/<lang>/<hash>.mp3`, and `assets/audio/index.json` lists them (key, language, hash, source text, spoken text). The 48 kHz master WAVs stay in `build/audio/master` (git ignores it). If a master exists, the script makes the MP3 again without calling the API.

Make or update clips: `GNANI_API_KEY=... python3 scripts/make_audio.py make --lang hi,en`. For a new language, add a voice to `VOICES` in the script and the folder to `pubspec.yaml`. A test checks the folder is listed.

`test/core/audio_assets_test.dart` fails when a clip is missing, or when the text in the `.arb` file changed and the audio was not made again (R-54). Old clips of changed texts stay in `assets/audio`. Delete the ones that `index.json` no longer lists.

## In the app

`SpeakerButton` (`lib/shared/widgets/speaker_button.dart`) shows the icon top right of a bubble. It shows only when `index.json` has a clip for the text key in the app language (R-55). The chat controller gives a message its key with `_say(..., audio: 'chatKey')`. One clip plays at a time. A tap on another icon stops the first. A tap on the playing icon stops it, and a tap after that plays it again. Leaving the screen stops the sound.

The "Pro tip" card (`chatProTip`) has the icon too (bundled clip). The video reward card is read by the Worker.

## Cleaning the text for the voice

`speak_text()` in `scripts/make_audio.py` and `speakText()` in `lib/domain/audio/speak_text.dart` do the same cleaning (no emojis, no `*bold*`, one line, a stop mark at each line end). Both pass `scripts/speak_text_cases.json`. Change one, change the other. The app sends the cleaned text, with every placeholder filled, to the audio API for the dynamic messages.

## Which texts

`scripts/audio_texts.json` lists the app text keys (`lib/l10n/app_<lang>.arb`). The list comes from the speaker icons in the mobile Figma frames (M-C03, C05, C19, C20, C24, C25, C25A, C26, C29, S-01, S-06 to S-09). It must be re-checked if Figma changes.

## The name is spoken as "Champ"

A message with only `{name}` is made as fixed audio. The voice says **"Champ"** (Hindi: **चैंप**) where the text has the child's name. The text on screen still shows the real name.

**To change the word** (for example to "friend"):
1. Edit `name_word` in `scripts/audio_texts.json`.
2. Run `python3 scripts/make_audio.py make` again, then upload `build/audio/mp3` to R2.

Every file name has a hash of the spoken text. A new word gives new hashes, so old clips are not used. Nothing in the app code needs to change.

## Texts with other placeholders

`{points}`, `{unit}`, `{correct}` and `{total}` are skipped by the script (`with_placeholders_later` in the same file). The Worker will fill them in. The Worker must build the spoken text the same way as `speak_text()` in `scripts/make_audio.py`, or the hashes will not match.

## Rules

- A language with no text of its own for a key gets no audio and no speaker icon (R-55).
- Not covered: the activity title on the task card (from the course files), the AI helper replies and the feedback text. They are dynamic.
- The API key is read from `GNANI_API_KEY` in the shell. Never write it in a file.

## Voice for texts with numbers or names (from the Worker)

Texts that change per child (quiz start and end, wrong submission with points) have no bundled clip. The speaker icon asks the Worker when the child taps:

`POST /tts/speak` with the student token, body `{"text": "<cleaned text>", "language": "hi-IN" | "en-IN"}`. The reply is an MP3.

- The app cleans the text with `speakText` first (same rules as the script).
- The app keeps the answer in memory, so the same text is fetched once per visit.
- Mark a bubble with `speak: true` in `_say(...)`. Hindi and English only.
- Not done: the video reward card, the Ask TAP replies, and the backend feedback bubble.
- The start page (Figma C01, M-C01) has a pill under TAP Buddy (`HearAgainButton`): "Play audio" first, "Hear again" after the first tap. The Worker reads the start text. The Hindi for "Hear again" (`classHearAgainAfter`, "फिर से सुनो 🔊") is ours and needs product review: the copy sheet has Hindi only for "Play audio". The "Speaking" label and the pulse are not built.
