param(
  [string]$SkillsRoot = (Join-Path $HOME '.dsh\skills'),
  [string]$ModelsFile = (Join-Path $HOME '.dsh\pstack-models.md'),
  [string]$AgentsFile = (Join-Path $HOME '.dsh\AGENTS.md')
)
$ErrorActionPreference = 'Stop'
$base = (Resolve-Path $SkillsRoot).Path
$fail = 0
function Check($cond, $msg) { if ($cond) { "PASS  $msg" } else { "FAIL  $msg"; $script:fail++ } }
$nl = [string][char]10

# ---------- A. model routing record ----------
if (Test-Path $ModelsFile) {
  $lines = Get-Content $ModelsFile -Encoding UTF8
  Check (($lines | Where-Object { $_.Trim() -eq '# defaults: 3' }).Count -ge 1) "record carries '# defaults: 3'"
  Check (($lines | Where-Object { $_.Trim() -match '^# budget: ' }).Count -eq 1) "record carries one '# budget' line"
  $requiredRoles = @('feature, refactoring','bug-fix','perf-issue','hillclimb','judgment and prose','arena runners','arena cross-judge pool','swarm workers','interrogate reviewers')
  $roles = @{}
  foreach ($l in $lines) {
    if ($l -match '^\s*#' -or $l.Trim() -eq '') { continue }
    if ($l -notmatch '^(?<role>[^:]+):\s*(?<val>.+)$') { continue }
    $roles[$Matches.role.Trim()] = $Matches.val.Trim()
  }
  $missing = @($requiredRoles | Where-Object { -not $roles.ContainsKey($_) })
  Check ($missing.Count -eq 0) "all 9 pstack roles are present$(if ($missing.Count) { ': missing ' + ($missing -join ', ') })"
  $bad = @()
  foreach ($k in $roles.Keys) {
    foreach ($v in ($roles[$k] -split ',')) {
      $v = $v.Trim()
      if ($v -eq 'inherit-parent' -or $v -eq 'auto') { continue }
      if ($v -notmatch '^[^/@]+/[^@]+@[a-z]+$') { $bad += ($k + ' -> ' + $v) }
    }
  }
  Check ($bad.Count -eq 0) 'every role value has the form <provider>/<model>@<reasoning effort> (or inherit-parent/auto)'
  $bad | ForEach-Object { "note  $_" }
} else { Write-Host "SKIP  model record not found: $ModelsFile" }

# ---------- B. auto-load pointer ----------
if (Test-Path $AgentsFile) {
  $agt = Get-Content $AgentsFile -Raw -Encoding UTF8
  Check ($agt -match '<!-- pstack:begin -->' -and $agt -match '<!-- pstack:end -->' -and $agt -match 'pstack-models\.md') 'AGENTS.md carries the delimited pointer to the model record'
} else { Write-Host "SKIP  AGENTS.md not found: $AgentsFile" }

# ---------- C. skill tree integrity ----------
$skills = @(Get-ChildItem -Directory $base)
$broken = @(); $bom = @()
foreach ($s in $skills) {
  $f = Join-Path $s.FullName 'SKILL.md'
  if (-not (Test-Path $f)) { $broken += $s.Name; continue }
  $raw = [System.IO.File]::ReadAllBytes($f)
  if ($raw.Length -ge 3 -and $raw[0] -eq 0xEF -and $raw[1] -eq 0xBB -and $raw[2] -eq 0xBF) { $bom += $s.Name }
  $head = (Get-Content $f -TotalCount 8 -Encoding UTF8) -join $nl
  if (-not ($head -match 'name:' -and $head -match 'description:')) { $broken += $s.Name }
}
Check ($broken.Count -eq 0) "all $($skills.Count) skills keep valid name/description frontmatter"
Check ($bom.Count -eq 0) 'no SKILL.md gained a UTF-8 BOM'
$broken | ForEach-Object { "note  $_" }
$bom | ForEach-Object { "note  $_" }

# ---------- D. localization coverage ----------
$mds = @(Get-ChildItem -Recurse -File -Filter *.md $base)
$noDsh = @()
foreach ($f in $mds) {
  $t = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8)
  if ($t -match 'Cursor' -and $t -notmatch 'DSH') { $noDsh += $f.FullName.Replace($base + '\', '') }
}
Check ($noDsh.Count -eq 0) 'every file that names Cursor also names DSH'
$noDsh | ForEach-Object { "note  $_" }

$hard = @('cursor-agent','api2\.cursor\.sh','\.cursorrules','Cmd\+Shift\+I','update_state','\.mdc','alwaysApply')
foreach ($p in $hard) {
  $hits = @($mds | Select-String -Pattern $p -ErrorAction SilentlyContinue)
  $unmarked = @()
  foreach ($h in $hits) {
    $t = [System.IO.File]::ReadAllText($h.Path, [System.Text.Encoding]::UTF8)
    $marker = $t.IndexOf('Cursor-only reference')
    $lines = $t -split $nl
    $pos = 0
    for ($i = 0; $i -lt ($h.LineNumber - 1); $i++) { $pos += $lines[$i].Length + 1 }
    $lineOK = ($h.Line -match 'DSH' -or $h.Line -match 'Cursor-only' -or ($p -in @('\.mdc','alwaysApply') -and $h.Line -match 'Cursor'))
    if (-not $lineOK -and $marker -ge 0 -and $pos -gt $marker) { $lineOK = $true }
    if (-not $lineOK -and $pos -gt 0) { $ctx = $t.Substring([Math]::Max(0, $pos - 900), [Math]::Min(900, $pos)); if ($ctx -match 'In Cursor') { $lineOK = $true } }
    if (-not $lineOK) { $unmarked += $h }
  }
  Check ($unmarked.Count -eq 0) "/$p/ appears only where DSH already answered it ($($hits.Count) hits, $($unmarked.Count) unmarked)"
  $unmarked | ForEach-Object { "note  $($_.Path.Replace($base + '\', '')):$($_.LineNumber) $($_.Line.Trim())" }
}

# ---------- E. DSH instruction coverage per file ----------
$must = @{
  'poteto-mode/SKILL.md' = @('subagent','ask_user_question','session.v4.jsonl.zstd','schedule_create','create_worktree')
  'setup-pstack/SKILL.md' = @('~/.dsh/pstack-models.md','list_subagent_models','ask_user_question')
  'arena/SKILL.md' = @('~/.dsh/pstack-models.md')
  'swarm/SKILL.md' = @('~/.dsh/pstack-models.md')
  'interrogate/SKILL.md' = @('DSH')
  'recall/SKILL.md' = @('~/.dsh/sessions')
  'reflect/SKILL.md' = @('~/.dsh/sessions')
  'show-me-your-work/SKILL.md' = @('~/.dsh/sessions')
}
foreach ($f in $must.Keys) {
  $path = Join-Path $base $f
  if (-not (Test-Path $path)) { Check $false "$f exists"; continue }
  $t = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)
  $miss = @($must[$f] | Where-Object { -not $t.Contains($_) })
  Check ($miss.Count -eq 0) "$f carries its DSH mapping$(if ($miss.Count) { ' (missing: ' + ($miss -join ', ') + ')' })"
}

""
if ($fail -eq 0) { 'RESULT: PASS' } else { "RESULT: FAIL ($fail checks)"; exit 1 }
