<#
  Voice Uzbek text with Microsoft's free neural voice (edge-tts), tuned to match the channel's narration.
  Usage: powershell -ExecutionPolicy Bypass -File tts.ps1 -Text "..." -Out part.wav [-Voice uz-UZ-SardorNeural] [-Rate -3%] [-Pitch -7Hz]
     or: -TextFile ssenariy_1.txt
  Defaults were measured against the user's own narration (median pitch 115 Hz, ~1.9 words/s):
  Sardor at -3% / -7Hz lands at ~117 Hz and the same pace.
  Output: mono 24 kHz WAV with leading/trailing silence trimmed. Prints the duration in seconds.
  Needs the embedded Python with edge-tts in %LOCALAPPDATA%\Programs\python-embed (see SKILL.md, Setup).
  The text is sent to Microsoft's online speech service.
#>
param(
  [string]$Text = '', [string]$TextFile = '', [Parameter(Mandatory = $true)][string]$Out,
  [string]$Voice = 'uz-UZ-SardorNeural', [string]$Rate = '-3%', [string]$Pitch = '-7Hz'
)
$ErrorActionPreference = 'Stop'
$py = "$env:LOCALAPPDATA\Programs\python-embed\python.exe"
if (-not (Test-Path $py)) { throw 'Python (python-embed) topilmadi - SKILL.md dagi Setup bo''limiga qarang.' }
$ff = (Get-ChildItem "$env:LOCALAPPDATA\Programs\ffmpeg" -Recurse -Filter ffmpeg.exe -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
if (-not $ff) { $ff = (Get-Command ffmpeg).Source }
$ffprobe = Join-Path (Split-Path $ff) 'ffprobe.exe'
$tmp = Join-Path $env:TEMP ("kv_tts_" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force $tmp | Out-Null
if ($TextFile) { $Text = [IO.File]::ReadAllText($TextFile) }
if (-not $Text.Trim()) { throw 'Matn bo''sh' }
[IO.File]::WriteAllText("$tmp\t.txt", $Text, (New-Object Text.UTF8Encoding $false))
$ErrorActionPreference = 'Continue'
& $py -m edge_tts --voice $Voice "--rate=$Rate" "--pitch=$Pitch" --file "$tmp\t.txt" --write-media "$tmp\t.mp3" 2>&1 | Out-Null
if (-not (Test-Path "$tmp\t.mp3")) { throw 'edge-tts ovoz yaratmadi (internetni tekshiring)' }
& $ff -v error -y -i "$tmp\t.mp3" -af "silenceremove=start_periods=1:start_threshold=-50dB,areverse,silenceremove=start_periods=1:start_threshold=-50dB,areverse" -ac 1 -ar 24000 $Out
$d = [double]::Parse((& $ffprobe -v error -show_entries format=duration -of csv=p=0 $Out).Trim(), [Globalization.CultureInfo]::InvariantCulture)
Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
"{0}  ({1:N2} s)" -f $Out, $d
