<#
  Sync this skill's text files to its GitHub repository without git (uses the GitHub CLI's REST API).
  Usage: powershell -ExecutionPolicy Bypass -File publish.ps1 [-Repo owner/kompaniya-video] [-Message "..."]
  Media files are never uploaded.
#>
param([string]$Repo = '', [string]$Message = 'Update skill')
$ErrorActionPreference = 'Continue'
$sk = Split-Path $PSScriptRoot -Parent
$gh = (Get-Command gh -ErrorAction SilentlyContinue).Source
if (-not $gh) { $gh = (Get-ChildItem "$env:LOCALAPPDATA\Programs\gh" -Recurse -Filter gh.exe -ErrorAction SilentlyContinue | Select-Object -First 1).FullName }
if (-not $gh) { throw 'GitHub CLI (gh) topilmadi.' }
if (-not $Repo) { $Repo = (& $gh api user --jq .login).Trim() + '/kompaniya-video' }
$skip = '.mp4', '.wav', '.mp3', '.m4a', '.jpg', '.jpeg', '.png', '.webp', '.zip'
$tmp = Join-Path $env:TEMP 'kv_publish.json'
foreach ($f in Get-ChildItem $sk -Recurse -File | Where-Object { $_.Extension -notin $skip }) {
  $rel = $f.FullName.Substring($sk.Length + 1).Replace('\', '/')
  $local = [Convert]::ToBase64String([IO.File]::ReadAllBytes($f.FullName))
  $remote = & $gh api "repos/$Repo/contents/$rel" 2>$null | ConvertFrom-Json
  if ($remote -and ($remote.content -replace '\s', '') -eq $local) { "  bir xil: $rel"; continue }
  $body = @{ message = "$Message ($rel)"; content = $local }
  if ($remote.sha) { $body.sha = $remote.sha }
  [IO.File]::WriteAllText($tmp, ($body | ConvertTo-Json))
  $r = & $gh api -X PUT "repos/$Repo/contents/$rel" --input $tmp --jq .content.path 2>&1
  "  yuklandi: $r"
}
Remove-Item $tmp -ErrorAction SilentlyContinue
"https://github.com/$Repo"
