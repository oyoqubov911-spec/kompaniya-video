# kompaniya-video

"Brendlar tarixi" YouTube kanali uchun har qanday kompaniya haqida ~4 daqiqalik o'zbekcha video yasaydigan Claude Code skill.

## Nima qiladi

1. Kompaniya haqida internetdan faktlarni yig'adi va manbalarini yozib qo'yadi.
2. O'zbekcha ovoz matnini yozadi: hook, asosiy hikoya, layk/obuna/komment qismi va keyingi video uchun so'rovnoma.
3. Siz ovozni va rasmlarni yuborganingizdan keyin videoni yig'adi. Videoda:
   - zoom effekti bilan rasmlar,
   - animatsion grafiklar va raqamlar,
   - fon musiqasi va sahna almashganda "whoosh" ovozi,
   - burchakda kanal nomi bo'ladi.
4. YouTube uchun sarlavha, tavsif, teglar va qadab qo'yiladigan kommentni tayyorlab beradi.

## Ishlatish

Claude Code'da shunday yozing:

```
/kompaniya-video NVIDIA
```

## Kerakli dasturlar

- Windows 10/11, PowerShell 5.1
- [ffmpeg](https://github.com/GyanD/codexffmpeg/releases) (essentials build)

## Tuzilishi

| Fayl | Vazifasi |
|---|---|
| `SKILL.md` | Claude uchun ish tartibi |
| `scripts/engine.ps1` | Grafiklarni chizib, videoni yig'adigan dvigatel |
| `references/spec.md` | `video.json` formati |
| `examples/asml.json` | Tayyor namuna (ASML videosi) |
| `scripts/tts.ps1` | Sardor o'zbekcha ovozi bilan matnni ovozga aylantiradi |
| `scripts/voice_stats.py` | Ovoz toni va tezligini o'lchaydi |
| `scripts/publish.ps1` | O'zgarishlarni GitHub'ga yuklaydi |
| `history.md` | Tayyorlangan videolar ro'yxati |

Rasmlar va ovoz fayllari bu repozitoriyda saqlanmaydi.
