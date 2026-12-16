param(
  [string]$SkillsRoot = (Join-Path $HOME '.dsh\skills')
)
$ErrorActionPreference='Stop'
$base = $SkillsRoot
$rules = Get-Content (Join-Path $PSScriptRoot 'rules.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$enc = New-Object System.Text.UTF8Encoding($false)
$md = Get-ChildItem -Recurse -File -Filter *.md $base
$total = 0; $bad = @()
foreach ($r in $rules) {
  $total++
  $targets = if ($r.file -eq '*') { $md } else { @(Get-Item (Join-Path $base $r.file) -ErrorAction SilentlyContinue) }
  $found = $false
  foreach ($f in @($targets)) {
    $text = [System.IO.File]::ReadAllText($f.FullName, $enc).Replace([string][char]13 + [char]10, [string][char]10)
    if ($text.Contains($r.new)) { $found = $true; break }
  }
  if (-not $found) { $bad += ($r.file + ' :: ' + $r.new.Substring(0,[Math]::Min(80,$r.new.Length))) }
}
'rules: ' + $total
if ($bad.Count -eq 0) { 'POSTCONDITION: PASS every rule is reflected in the installed tree' }
else { 'POSTCONDITION: FAIL ' + $bad.Count; $bad | ForEach-Object { '  ' + $_ }; exit 1 }