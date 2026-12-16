<#
  pstack -> DSH localization patcher.
  One literal rewrite per rule, all of them in rules.json, applied to a skills tree.
  A rule is skipped when its replacement is already present, so the patcher is idempotent:
  it can run on a pristine checkout or on an already patched tree with the same result.
  Line endings are normalized to LF before matching, so CRLF and LF checkouts patch alike.
#>
param(
  [string]$SkillsRoot = (Join-Path $HOME '.dsh\skills'),
  [string]$RulesFile  = (Join-Path $PSScriptRoot 'rules.json')
)
$ErrorActionPreference = 'Stop'
$enc = New-Object System.Text.UTF8Encoding($false)
$rules = Get-Content $RulesFile -Raw -Encoding UTF8 | ConvertFrom-Json
$mdFiles = Get-ChildItem -Recurse -File -Filter *.md $SkillsRoot
$applied = 0; $skipped = 0; $failed = @()
foreach ($r in $rules) {
  $targets = if ($r.file -eq '*') { $mdFiles } else { @(Get-Item (Join-Path $SkillsRoot $r.file) -ErrorAction SilentlyContinue) }
  if (-not $targets -or @($targets).Count -eq 0) { $failed += ("missing target: " + $r.file); continue }
  $hit = $false
  foreach ($f in @($targets)) {
    $text = [System.IO.File]::ReadAllText($f.FullName, $enc).Replace([string][char]13 + [char]10, [string][char]10)
    if ($text.Contains($r.new)) { continue }
    if ($text.Contains($r.old)) {
      [System.IO.File]::WriteAllText($f.FullName, $text.Replace($r.old, $r.new), $enc)
      $hit = $true; $applied++
    }
  }
  if (-not $hit) { $skipped++ }
}
'applied=' + $applied + ' skipped=' + $skipped
if ($failed.Count) { 'FAILED:'; $failed | ForEach-Object { '  ' + $_ }; exit 1 }