#!/usr/bin/env python3
"""Makes the speaker-icon audio (MP3) for fixed app texts. Standard library + ffmpeg.

  GNANI_API_KEY=... python3 scripts/make_audio.py make [--lang hi] [--out build/audio] [--dry-run]
  python3 scripts/make_audio.py selftest

Texts: the keys in scripts/audio_texts.json, read from lib/l10n/app_<lang>.arb.
{name} is spoken as the word "Champ" (manifest "name_word", one per language), so a
message with only {name} is fixed audio. Another placeholder: the key is skipped.
To change the word, edit "name_word" and run again: the hash changes, so new files
are made. See documentation/audio.md.
Output:
  assets/audio/<lang>/<hash>.mp3     mono 24 kHz 64 kbps, bundled in the app
  assets/audio/index.json            key -> lang -> hash, source text, spoken text
  <out>/master/<lang>/<hash>.wav     48 kHz master (default build/audio, git ignores it),
                                     kept so a new MP3 setting needs no new API call
A new language needs its folder in pubspec.yaml (a test checks this).
The hash is sha256 of the spoken text + voice + model + language. A new text gives a
new hash, so an old clip is never played for a new text (R-54). The app has a
Dart copy of speak_text() (lib/domain/audio/speak_text.dart). Both pass the cases in
scripts/speak_text_cases.json. Change one, change the other.
The API key is only read from the environment. It is never printed or saved.
"""
import hashlib, json, os, re, subprocess, sys, urllib.error, urllib.request

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
L10N = os.path.join(ROOT, 'lib', 'l10n')
AUDIO = os.path.join(ROOT, 'assets', 'audio')
MANIFEST = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'audio_texts.json')
API = 'https://api.vachana.ai/api/v1/tts/inference'
MODEL = 'timbre-v3.0'
# app language -> (API language, voice). Add a language only after a listening test.
VOICES = {'hi': ('hi-IN', 'Lakshmi'), 'en': ('en-IN', 'Lakshmi')}
SKIP_OPEN = re.compile(r'\{')
EMOJI = re.compile('[\U0001F000-\U0001FAFF←-⇿⌀-⏿☀-➿⬀-⯿️‍]')
END = ('.', '!', '?', '।', '…', ':', ',')  # a line ending in a comma runs on


def speak_text(text):
    """The text the voice reads: no emojis, no *bold* marks, one line, a stop at each line end."""
    text = EMOJI.sub('', text).replace('*', '')
    lines = [re.sub(r'\s+([,.!?।])', r'\1', re.sub(r'\s+', ' ', l)).strip() for l in text.split('\n')]
    stop = '।' if re.search('[\u0900-\u097F]', text) else '.'  # Hindi full stop
    return ' '.join(l if l.endswith(END) else l + stop for l in lines if l)


def clip_hash(spoken, lang, voice):
    return hashlib.sha256('\n'.join([spoken, voice, MODEL, lang]).encode()).hexdigest()[:16]


def tts(spoken, api_lang, voice, key):
    body = json.dumps({'text': spoken, 'voice': voice, 'model': MODEL, 'language': api_lang,
                       'audio_config': {'sample_rate': 48000, 'encoding': 'linear_pcm', 'container': 'wav'}})
    req = urllib.request.Request(API, body.encode(), {'Content-Type': 'application/json', 'X-API-Key-ID': key,
                                          'User-Agent': 'curl/8.0'})  # Python's own agent can get a 403
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            data = r.read()
    except urllib.error.HTTPError as e:  # show the server's reason, never the key
        raise RuntimeError(f'HTTP {e.code}: ' + e.read()[:300].decode('utf-8', 'replace')) from None
    if data[:4] != b'RIFF':  # an error reply is text, not audio
        raise RuntimeError('not audio: ' + data[:200].decode('utf-8', 'replace'))
    return data


def make(langs, out, dry):
    key = os.environ.get('GNANI_API_KEY', '')
    man = json.load(open(MANIFEST))
    keys = man['keys']
    index_file = os.path.join(AUDIO, 'index.json')
    index = json.load(open(index_file)) if os.path.exists(index_file) else {}  # keep other languages
    made, reused = 0, 0
    for lang in langs:
        if lang not in VOICES:
            sys.exit(f'No voice set for "{lang}". Add it to VOICES after a listening test.')
        api_lang, voice = VOICES[lang]
        arb = json.load(open(os.path.join(L10N, f'app_{lang}.arb')))
        for k in keys:
            text = arb.get(k)
            if text is not None:
                text = text.replace('{name}', man['name_word'][lang])
            if text is None:
                print(f'skip {lang} {k}: no {lang} text (R-55)')
            elif SKIP_OPEN.search(text):
                print(f'skip {lang} {k}: has another placeholder (Worker fills it)')
            else:
                spoken = speak_text(text)
                h = clip_hash(spoken, lang, voice)
                wav = os.path.join(out, 'master', lang, h + '.wav')
                mp3 = os.path.join(AUDIO, lang, h + '.mp3')
                index.setdefault(k, {})[lang] = {'hash': h, 'source': arb[k], 'text': spoken}
                if dry:
                    print(f'{lang} {k}: {spoken}')
                    continue
                os.makedirs(os.path.dirname(wav), exist_ok=True)
                os.makedirs(os.path.dirname(mp3), exist_ok=True)
                if os.path.exists(mp3):
                    reused += 1
                    continue
                if not os.path.exists(wav) or os.path.getsize(wav) == 0:
                    if not key:
                        sys.exit('Set GNANI_API_KEY in your shell first.')
                    data = tts(spoken, api_lang, voice, key)  # call first, so a failure leaves no empty file
                    open(wav, 'wb').write(data)
                subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', wav, '-ac', '1', '-ar', '24000',
                                '-b:a', '64k', mp3], check=True)
                made += 1
                print(f'made {lang} {k} -> {os.path.basename(mp3)} ({os.path.getsize(mp3)} bytes)')
    if not dry:
        json.dump(index, open(index_file, 'w'), ensure_ascii=False, indent=1, sort_keys=True)
        print(f'done: {made} made, {reused} already there')


def selftest():
    assert speak_text('*अरे Ravi!!!*💔\nयह सही नहीं है 🥺') == 'अरे Ravi!!! यह सही नहीं है।'
    assert speak_text('Pro tip 💡 take a photo') == 'Pro tip take a photo.'
    assert speak_text('Done.\n\nNext') == 'Done. Next.'
    assert clip_hash('a', 'hi', 'V') == clip_hash('a', 'hi', 'V') != clip_hash('b', 'hi', 'V')
    assert speak_text('Hi Champ! 👋') == 'Hi Champ!'
    assert speak_text('Hi Champ 👋🤩,\nI looked') == 'Hi Champ, I looked.'
    # The same cases are tested in Dart (test/domain/audio/speak_text_test.dart).
    for c in json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'speak_text_cases.json'))):
        assert speak_text(c['in']) == c['out'], c
    print('selftest ok')


if __name__ == '__main__':
    a = sys.argv[1:]
    if a[:1] == ['selftest']:
        selftest()
    elif a[:1] == ['make']:
        opt = lambda n, d: a[a.index(n) + 1] if n in a else d
        make(opt('--lang', 'hi').split(','), opt('--out', os.path.join(ROOT, 'build', 'audio')), '--dry-run' in a)
    else:
        sys.exit(__doc__)
