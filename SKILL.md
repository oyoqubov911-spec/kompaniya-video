---
name: kompaniya-video
description: Makes a ~4-minute Uzbek YouTube explainer video about one company or brand for the "Brendlar tarixi" channel — researched facts, Uzbek narration script, hook, Ken Burns zoom on images, animated charts and number cards, generated background music, and a like/subscribe/comment ending that asks viewers which company is next. Use it whenever the user names a company or brand and wants a video, script ("ssenariy"), or "vidyo" about it (e.g. "/kompaniya-video NVIDIA", "Nokia haqida video qil", "keyingi video Binance", "yangi kompaniya videosi"), even if they don't say "skill" or give any details.
---

# Kompaniya video ("Brendlar tarixi")

The user publishes one video a week on the YouTube channel **"Brendlar tarixi"** (Brand history). Each video tells the story of one company in Uzbek (Latin script), ~3:40–4:10 long, in a fixed visual style: dark tech look, glowing titles, animated charts over photos, and a poll at the end where viewers vote for the next company.

Talk to the user in **Uzbek**, in plain words — they are not a programmer. Keep technical words (JSON, ffmpeg) out of your messages unless they ask.

The work has two phases:

1. **Ssenariy** — research the company, write the narration and the image list.
2. **Montaj** — voice it, build `video.json` and render with `scripts/engine.ps1`.

**Voice: the user records it.** They tried Microsoft's Sardor voice (`scripts/tts.ps1`) and said it did not sound good, so the user voices every spoken part in their own TTS tool. Your job is to hand them `ovoz_uchun_matnlar.md` in the working folder — see `examples/ovoz_uchun_matnlar.md` for the exact format that worked:
- one section per audio file (`1_hook`, one per body paragraph, `fakt_*` if there is a fact block, `3_yakun`), each with the **maximum length in seconds** (the slot it must fit), a one-line tone note, and the text;
- a style prompt for their TTS tool, in Uzbek and English (documentary narrator, calm but intriguing, clear numbers);
- what to send back and that a part up to ~8% too long is fine (you can speed it up with `atempo`).
Plan slots first, write texts to fit them (~1.9 words per second), and only then hand over. Use `tts.ps1` only if the user explicitly asks for an automatic voice, e.g. for a quick draft.

**The user often cannot upload pictures or videos.** Don't block on them: a video must be buildable from the narration audio alone. Shots without a photo use dark `color:` backgrounds with charts and cards (they look intentional, like the ASML chart shots). Whatever the user does send — photos, a Canva cut, their own intro/outro — is a bonus that replaces some of those shots.

## Gemini as a partner

A Gemini tool (`mcp__gemini__ask_gemini`) may be connected. It returns **text only** (its TTS and image models give back nothing through this tool — tested), so use it for:
- a second opinion on facts: send the list of numbers and claims, ask which are wrong or outdated; keep only what both of you can back with a source;
- polishing the Uzbek narration: ask it to make the text sound natural when read aloud in Uzbek Latin, without changing facts or length by more than ~5%;
- 3 alternative hooks and titles; pick the strongest.
The user's key is on the **free tier: Pro models have a quota of 0** (429 RESOURCE_EXHAUSTED), so use `gemini-flash-latest`; it handled Uzbek editing well. If Flash also hits its quota, carry on without Gemini. Gemini's answer is input for you to check, not something to paste blindly. If the tool is missing, do the same work yourself.

## Working folder

Keep everything for one video in `%USERPROFILE%\Documents\Brendlar tarixi\<Kompaniya>\` (create it). The user drops audio and images there; the final mp4 also goes there. Scratch files (overlays, shots) go to `%LOCALAPPDATA%\Temp\kv\<slug>` — the engine does that by itself. Short scratch paths matter: Windows tools break on very long paths.

`history.md` next to this file lists companies already made. Read it before suggesting poll candidates, and add the new company when the video is done.

## Phase 1 — Ssenariy

**1. Research.** Use web search (several queries in one turn) for: founding year, founders, city/country; the core product and why it matters; 2–3 turning points (crisis, big bet, scandal, comeback); 3–6 hard numbers (latest annual/quarterly revenue, market share, users, price of flagship product, employees); politics or competition if relevant; what's next. Prefer the company's investor-relations pages, annual reports and major outlets. Write `sources.md` in the working folder: each number with its source link and date.
Numbers drive the charts and the channel's credibility, so a number you could not confirm should be dropped or worded loosely ("milliardlab dollar") rather than guessed. If the user hands you their own text, keep it, but check its numbers and tell them which ones you could not confirm.

**2. Narration** (`ssenariy.md`). Uzbek Latin, spoken style, short sentences, numbers written the way they are read ("380 million dollar"). The TTS reads about **1.9–2 words per second**, so a ~4-minute video needs **~430–470 words in total**. Structure:

| Part | Length | Content |
|---|---|---|
| `1_hook` | ~30 words / 15 s | A surprising claim that makes the viewer stay: what in *their* life depends on this company, or one shocking number. End with the company name. |
| `2_asosiy` | ~330–380 words, 6–8 paragraphs | Origin → product (explain it simply) → turning points → dominance/numbers → problems/politics → future → one closing sentence. Each paragraph carries at least one concrete number or date, so there is something to animate. |
| `3_yakun` | ~60 words / 30 s | Like + subscribe to "Brendlar tarixi" + bell; "Keyingi videoda qaysi kompaniya haqida gapiray: A, B yoki C?"; ask them to write the number or name in the comments; thanks. |

Poll candidates: three well-known brands not in `history.md`, from different worlds (e.g. a phone maker, a fintech/crypto company, a chip or AI company), each with a 3–4 word teaser. Use the user's choices if they gave some.

Before voicing, send the three texts to Gemini Flash for an Uzbek read-aloud polish (numbers as words, facts unchanged, ±5% length) and review its version.

**3. Image list.** For each paragraph, 1–2 image ideas (factory, product, founders, HQ building, logo wall, map). Tell the user the file names to use (`01_...jpg` in paragraph order) and the copyright rule: no images with stock watermarks (shutterstock, alamy, depositphotos…) and no thumbnails from other YouTube channels — those can get the channel a copyright strike. Press-kit photos from the company's newsroom, Wikimedia Commons, or their own AI-generated images are safe. Charts and number cards you draw yourself, so they need no images.

No avatar or cartoon character: the user tried one and did not like it. Every shot is a photo or a dark/neon background with graphics on top. Ask for 2–3 abstract tech backgrounds (neon lines, circuit patterns) as well — they carry the hook, the fact cards and the ending.

Hand over: path to `ssenariy.md`, the word count, expected length, and what to send back.

## Phase 2 — Montaj

**4. Inspect inputs.** Durations: `ffprobe -v error -show_entries format=duration -of csv=p=0 <file>`. Look at every image (build a contact sheet with ffmpeg `xstack`/`tile` and view it): drop watermarked, unrelated or other-channel images and tell the user which ones and why. Extract zips with `[IO.Compression.ZipFile]` into a short path (Expand-Archive fails on long names).

**Videos from the user** (e.g. a Canva edit): find cuts with `ffmpeg -i v.mp4 -vf "scale=320:-1,select='gt(scene,0.25)',showinfo" -f null -` and view one frame per segment at ≥640 px wide — faint watermarks only show at that size. Usable segments become `clip` shots (see `references/spec.md`); their own intro and outro cards go first and last with `plain: 1` and `audio: 1`. If the video carries the same narration, find its offset by matching its pause pattern against the WAV's (the ASML Canva cut was the WAV shifted by exactly +10.0 s).
**Watermarks:** footage with a "Canva" (unlicensed Pro element), alamy, shutterstock or similar mark is left out — never crop, blur or cover the mark, because that removes a licence notice and puts the channel at risk. Tell the user which parts were skipped and that a licensed re-export (e.g. Canva Pro) would make them usable.

**5. Timing.** Find paragraph boundaries in the narration with
`ffmpeg -i main.wav -af silencedetect=noise=-35dB:d=0.45 -f null -`
The longest pauses are usually paragraph breaks; check them against cumulative word counts (~0.52 s per word). Where no pause shows, estimate from word count. Write the boundary table down before building shots.

**6. Write `video.json`** in the working folder. Read `references/spec.md` for the format and every element type, and copy the structure of `examples/asml.json` (a finished, approved video). Guidelines that made the ASML video work:

- Timeline: hook (the most striking photo with stacked `label` lines, then 1–2 punchy text shots, then the big glowing company name) → narration body → ending (`cta` on a neon background, `poll`, thanks with fade-out). No avatar (`bg: "AV"`) — the user rejected it.
- Each paragraph gets 1–3 shots of 5–10 s; change the picture at least every ~8 s, because a static frame is where viewers drop off.
- **No repeats.** The user noticed the first ASML cut used the same 3–4 photos over and over. Give every shot its own background: each photo at most twice (and never in neighbouring shots), each clip once, and fill the rest with `color:` backgrounds under charts. Count the uses before rendering.
- Prefer moving footage (`clip`) over stills where you have it; a clip shorter than its shot is slowed down automatically — keep that under ~2.5× or it looks frozen.
- **One like/subscribe moment only.** If the user's own outro already says "Obuna bo'ling va layk bosing", drop the `cta` shot and keep just the `poll` before the outro — the user noticed it twice in the ASML cut and asked for one. The `3_yakun` text then skips "obuna bo'ling".
- Avoid long voice-less stretches at the start and end: if the hook/CTA has no narration, keep it short (hook ≈ 12 s, CTA + poll ≈ 20 s) and let the user's own intro/outro (with their sound) frame the video.
- Every number in the narration gets a visual: `counter` for one big number, `vbars`/`hbars` to compare, `donut` for a share, `growth` for a target, `timeline` for dates, `flow` for cause → effect, `hub` for "who depends on it". Show only numbers that are in the narration and `sources.md`.
- `flash: 1` + `zoom: "punch"` on section starts (adds a whoosh too); `in`/`out` alternate elsewhere.
- Elements appear 0.3–1 s after the shot starts and roughly when the narrator says them.
- Place narration with `audio.narration[].at`; music gets quieter automatically under the voice.
- If the voiced audio is shorter than 3:40, insert a music-only block of 4–5 fact cards (≈8 s each) at a natural break — that is what the ASML video did with "Mashina ichida nima bo'lyapti?".

**7. Render.**
```powershell
$E = "$env:USERPROFILE\.claude\skills\kompaniya-video\scripts\engine.ps1"
powershell -NoProfile -ExecutionPolicy Bypass -File $E -Spec video.json -Step overlays   # ~15 s
```
View the `preview.jpg` it prints (final state of every shot). Look for text running off cards or into neighbours, overlaps, and empty shots; fix sizes in the spec and repeat. Text never wraps — long lines must get a smaller `size`.
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File $E -Spec video.json -Step render     # 5–8 min, run in background
powershell -NoProfile -ExecutionPolicy Bypass -File $E -Spec video.json -Step check
```
View `check.jpg` (one frame per shot from the finished file) and confirm duration ≥ 3:40 and audio levels are printed. To fix a few shots: `-Step overlays -Only p3b,p4a`, then `-Step render -Only p3b,p4a` (re-renders those and re-joins all).

**8. Deliver.** Tell the user the mp4 path, length and size, and give, in Uzbek, ready to paste:
- 3 title options (curiosity + company name, ≤ 70 characters),
- a description (3–4 sentences + timestamps of the main sections + the poll question),
- 10–15 tags,
- a pinned comment repeating the poll.

Then add the company to `history.md` and sync the skill to GitHub so the history (and any engine fix made this week) is saved:
`powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.claude\skills\kompaniya-video\scripts\publish.ps1" -Message "<Kompaniya> videosi"`
It needs a GitHub CLI login (`gh auth status`); if it is missing, the user logs in themselves in a terminal tab with `gh auth login --web` (they type the one-time code into github.com/login/device in the browser, not into the terminal).

## Setup (first run on a new computer)

Needs Windows PowerShell 5.1 (built in), ffmpeg, and for the voice an embedded Python with edge-tts. The full Python installer fails on this PC (long-path error 0x80070003), so use the embeddable zip: download `python-3.12.8-embed-amd64.zip` (python.org) and `get-pip.py` (bootstrap.pypa.io) with `curl.exe -C - --retry 10`, extract to `%LOCALAPPDATA%\Programs\python-embed`, check `python.exe` is signed by the Python Software Foundation, uncomment `import site` in `python312._pth`, run `get-pip.py`, then `python -m pip install edge-tts numpy` (numpy only for `scripts/voice_stats.py`, which measures a voice's pitch and pace if the voice ever needs re-tuning). If ffmpeg is missing, ask the user, then download the "essentials" zip from the official gyan.dev build mirror on GitHub (`https://github.com/GyanD/codexffmpeg/releases`), extract to `%LOCALAPPDATA%\Programs\ffmpeg` — the engine finds it there.

## Known pitfalls

- PowerShell variable names ignore case: `$S` and `$s` are the same variable. Don't name a loop variable like a script-level one.
- Pass ffmpeg filter graphs through `-filter_complex_script <file>`; inline graphs get mangled by PowerShell quoting.
- Write numbers into filter strings with invariant culture (`ToString($IC)`): this PC's locale uses a comma decimal separator.
- `Remove-Item` on temp folders may be blocked by the sandbox; overwrite files instead of deleting.
- The PC has 8 GB RAM. Feeding still images with `-loop 1` made ffmpeg queue frames until it ran out of memory; the engine now loops them inside the filter graph (`loop=-1:size=1`), which keeps a shot under ~0.5 GB. Keep it that way if you edit the engine.
- The user tidies Downloads/Telegram between sessions (files moved to Music, videos to the Recycle Bin). Copy every input (audio, video, images) into the working folder as soon as it arrives, and point `video.json` at those copies.
- Internet here can be ~1 Mbit/s: big downloads time out. Use `curl.exe -C - --retry 10` (resumable) and check the installer's signature before running it.
