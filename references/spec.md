# video.json format

Canvas is 1920×1080, 30 fps. All coordinates are pixels on that canvas; `y`/`h` describe a text box whose text is vertically centred in it. Times (`t0`, `t1`, `at`) are seconds. Colours are `#RRGGBB`.

## Top level

| Field | Meaning |
|---|---|
| `company` | Company name; also used for the scratch folder and default output name. |
| `channel` | Channel name shown as a badge in the top-right corner of every shot ("Brendlar tarixi"). |
| `images` | Folder with background images. Shot `bg` values are file names inside it. |
| `avatar` | Optional path to a video clip used by `bg: "AV"` (loops). Not used on this channel. |
| `output` | Final mp4 path. Default: `Downloads\<company>_video.mp4`. |
| `work` | Optional scratch folder. Default: `%LOCALAPPDATA%\Temp\kv\<slug>`. |
| `ffmpeg` | Optional path to ffmpeg.exe. |
| `audio.narration[]` | `{file, from, to, at}`: plays `file` from `from` to `to` seconds (omit `to` = to the end), starting at video time `at`. Use several entries to split one file around a music-only block. |
| `audio.musicUnderVoice` / `audio.musicSolo` | Music volume while narration plays (default 0.28) and elsewhere (0.8). |
| `shots[]` | The timeline, in order, back to back. |

## Shot

| Field | Meaning |
|---|---|
| `name` | Unique short id (used for files and `-Only`). |
| `t0`, `t1` | Start and end in the final video. Next shot's `t0` = this `t1`. Last `t1` = video length. |
| `bg` | Image file name (from `images`) or `"color:#0A1428"`. (`"AV"` = the optional `avatar` clip; not used on this channel.) |
| `zoom` | `in`, `out`, `slow` (gentle in, for long shots and clips), `punch` (fast zoom-out hit, then slow in), `none`. |
| `flash` | `1` = white flash at the start + whoosh sound. Use on section starts. |
| `fadeout` | `1` = fade to black over the last second (last shot). |
| `clip` | With `bg: "clip"`: `{file, from, to, crop, audio, volume}` — a piece of a video file (seconds `from`–`to`). If it is shorter than the shot it is slowed down to fit. `crop: "w:h:x:y"` (source pixels) cuts away letterbox/white frames. `audio: 1` plays the clip's own sound and mutes the music for that shot. |
| `plain` | `1` = show the background as it is: no darkening, no shade, no channel badge. Use for the user's own intro/outro cards. Usually with `zoom: "none"` and no elements. |
| `elements[]` | Overlays; each has `type` and `at` (seconds after the shot start; default 0.3). Static overlays fade in and slide up; animated ones run for 1.5 s and then hold. |

## Simple elements (also usable as `items` inside `group`)

- `text` — `{text, size=60, color=#FFFFFF, y, h=size*1.5, x=0, w=1920, align=C|L|R, black=false, style=Bold}`. `black: true` uses Arial Black (headline look). Text never wraps; reduce `size` for long lines (≈ 0.55×size px per character for Segoe UI Bold, ≈ 0.75×size for Arial Black).
- `glow` — big glowing headline `{text, size=140, color=#FFFFFF, glow=#29B6FF, y, h}`.
- `label` — left-aligned headline on a dark pill `{text, size=92, color, x=110, y}`. Good for hook lines stacked at y 560/700/840.
- `band` — dark full-width strip with a blue top line `{y, h, alpha=160}`; put it behind text over busy photos.
- `panel` — rounded card `{x, y, w, h, accent, alpha=190, fill=#06101F}`.
- `stat` — card with a big glowing value and a caption `{x, y=280, w=720, h=440, value, size=140, caption, accent, captionColor}`. Two side by side: `x` 160 and 1040.
- `arrow` — `{x1, y1, x2, y2, color}`.
- `group` — `{items: [...]}` draws several simple elements as one overlay that appears together.

## Animated / layout elements

- `counter` — number counting up: `{label, value, prefix, suffix, decimals=0, y=330, size=170, color=#FFD400, glow=#FF8A00}`.
- `hbars` — horizontal comparison (2–3 rows): `{title, items:[{label, value, display, color}], caption}`; caption appears at the end.
- `vbars` — vertical bars (2–4): `{title, items:[{label, value, display, color}], badge:{text:"+55%", sub}}`.
- `donut` — share ring: `{title, percent, color, lines:[{text, size, color, black}]}` (lines appear on the right).
- `growth` — rising arrow to a target: `{title, value:"$71 mlrd", caption, start:"Bugun"}`. Shows only the target, so it never implies data points you don't have.
- `timeline` — line with 2–4 dated cards: `{title, sub, nodes:[{head:"1984", l1, l2, l3, color, at}]}`; time each node to when the narrator says it.
- `flow` — 2–3 boxes with arrows: `{title, boxes:[{title, sub, color, at}], stamp:{text, at, color}, footer:{text, at}}`.
- `hub` — centre circle with arrows to 2–4 boxes: `{center, centerSize=72, targets:[{name, color, at}], footer:{text, at}}`.
- `poll` — next-video vote: `{title, options:[{name, sub, color, textColor, size=70}], footer, footerAt, note, noteAt}`.
- `cta` — like/subscribe buttons that switch to "subscribed": `{title, like, subscribe, subscribed, likeAt, subAt, doneAt}`.

## Layout tips

- Keep the top-right ~420×110 px free: the channel badge sits there.
- Over a busy photo keep text in the lower third (y ≥ 550) or behind a `band`, so the picture still reads.
- A text over a photo needs a `band` or `panel` behind it.
- Palette used so far: blue `#29B6FF`, light blue `#8FE3FF`, yellow `#FFD400`, orange `#FF8A00`, green `#3BE38A`, red `#FF3B3B`, grey text `#B8C4D6`.
