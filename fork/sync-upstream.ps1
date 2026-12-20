<#
.SYNOPSIS
  Keeps this fork's main branch on top of upstream Rubylight (RamazanKara/Rubylight).

.DESCRIPTION
  Fetches upstream main and its tags, rebases the fork's own commits (origin/main minus
  upstream/main) onto upstream main, runs the web checks (the whole web test suite), and
  force-pushes main (with lease) to origin. Upstream's tags are pushed too, but only while the
  fork's "Rubylight Windows" workflow is turned off: it is the one workflow a tag starts, and a
  release tag would start upstream's release jobs in the fork. When the
  rebase conflicts or the checks fail it pushes nothing and opens (or comments on) one issue in
  the fork, which needs issues turned on for it.

  Run from any clone with remotes "origin" (the fork) and "upstream". Needs git, gh (signed
  in) and npm. Register a daily run with -Register.
#>
param(
  [switch]$Register,
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$fork = 'workhardbekind/Rubylight'
$log = Join-Path $repo '.git\fork-sync.log'  # inside .git, so it never dirties the clone
$issueTitle = 'Upstream sync needs attention'
$tagWorkflow = 'rust-windows.yml'  # the only upstream workflow that a tag push starts

# The scheduled task's PATH can lack gh; fall back to where its installer puts it.
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
  $ghDir = Join-Path $env:ProgramFiles 'GitHub CLI'
  if (Test-Path (Join-Path $ghDir 'gh.exe')) { $env:Path = "$env:Path;$ghDir" }
}

function Write-Log([string]$text) {
  $line = '{0:yyyy-MM-dd HH:mm:ss} {1}' -f (Get-Date), $text
  Add-Content -Path $log -Value $line
  Write-Output $line
}

if ($Register) {
  $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`""
  $trigger = New-ScheduledTaskTrigger -Daily -At 5am
  $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 1)
  Register-ScheduledTask -TaskName 'Rubylight fork upstream sync' -Action $action -Trigger $trigger -Settings $settings -Force | Out-Null
  Write-Output 'Registered "Rubylight fork upstream sync" (daily, 5 AM, catches up after a missed run).'
  return
}

function Invoke-Git {
  $out = & git -C $repo @args 2>&1
  if ($LASTEXITCODE -ne 0) { throw "git $($args -join ' ') failed: $out" }
  $out
}

# Upstream's tags go to the fork only while its tag-triggered workflow is off (see .DESCRIPTION).
function Push-Tags {
  $state = gh api "repos/$fork/actions/workflows/$tagWorkflow" --jq '.state' 2>$null
  if ($LASTEXITCODE -ne 0 -or -not $state -or $state -eq 'active') {
    Write-Log "tags not pushed: the fork's $tagWorkflow workflow is '$state' (turn it off to push tags)"
    return
  }
  if ($DryRun) { Write-Log 'dry run: tags not pushed'; return }
  Invoke-Git push --quiet origin --tags | Out-Null
}

function Report-Problem([string]$why) {
  Write-Log "problem: $why"
  if ($DryRun) { return }
  $body = "The daily sync could not move ``main`` onto upstream ``$upstreamHead``.`n`n$why`n`nRebase the fork's commits by hand (``git rebase upstream/main``), fix them, and push; the next run carries on."
  # The title is matched here and the text goes through a file: Windows PowerShell mangles quotes
  # inside an argument to gh.
  $issues = gh issue list -R $fork --state open --limit 100 --json number,title 2>$null | ConvertFrom-Json
  $open = @($issues) | Where-Object { $_.title -eq $issueTitle } | Select-Object -First 1
  $bodyFile = Join-Path $repo '.git\fork-sync-issue.md'
  [IO.File]::WriteAllText($bodyFile, $body, (New-Object Text.UTF8Encoding($false)))
  if ($open) { gh issue comment $open.number -R $fork --body-file $bodyFile | Out-Null }
  else { gh issue create -R $fork --title $issueTitle --body-file $bodyFile | Out-Null }
}

try {
  if ((Invoke-Git status --porcelain) -ne $null) { throw "the clone at $repo has uncommitted changes; skipping" }
  Invoke-Git fetch --quiet upstream main --tags | Out-Null
  Invoke-Git fetch --quiet origin main | Out-Null
  $upstreamHead = (Invoke-Git rev-parse --short upstream/main).Trim()
  & git -C $repo merge-base --is-ancestor upstream/main origin/main
  if ($LASTEXITCODE -eq 0) { Write-Log "up to date with upstream $upstreamHead"; Push-Tags; return }

  $ours = @(Invoke-Git rev-list --reverse upstream/main..origin/main)
  Write-Log "upstream moved to $upstreamHead; replaying $($ours.Count) fork commit(s)"
  Invoke-Git checkout --quiet -B main origin/main | Out-Null
  # git reports a conflict on stderr; with 'Stop' that would throw and leave the rebase half done,
  # so let only the exit code decide.
  $ErrorActionPreference = 'Continue'
  & git -C $repo rebase --quiet upstream/main 2>&1 | Out-Null
  $rebased = $LASTEXITCODE
  $ErrorActionPreference = 'Stop'
  if ($rebased -ne 0) {
    $conflicts = (& git -C $repo diff --name-only --diff-filter=U) -join ', '
    $ErrorActionPreference = 'Continue'
    & git -C $repo rebase --abort 2>&1 | Out-Null
    $ErrorActionPreference = 'Stop'
    Invoke-Git checkout --quiet -B main origin/main | Out-Null
    Report-Problem "The rebase conflicted in: $conflicts"
    return
  }

  # The fork's changes live in the web console; check them before publishing.
  Push-Location (Join-Path $repo 'rust\web')
  try {
    $checks = @(
      @{ name = 'npm ci'; run = { npm ci --no-audit --no-fund --loglevel=error } },
      @{ name = 'svelte-check'; run = { npm run check } },
      @{ name = 'web tests'; retry = $true; run = { node --test "*.test.mjs" } }
    )
    foreach ($check in $checks) {
      # npm and node write notices to stderr; with 'Stop' PowerShell would throw on them, so
      # only the exit code decides.
      $ErrorActionPreference = 'Continue'
      $out = & $check.run 2>&1 | Out-String
      # Upstream's suite has timing-dependent tests; a second run tells a flake from a break.
      if ($LASTEXITCODE -ne 0 -and $check.retry) {
        Write-Log "$($check.name) failed once; running them again"
        $out = & $check.run 2>&1 | Out-String
      }
      $ErrorActionPreference = 'Stop'
      if ($LASTEXITCODE -ne 0) {
        Invoke-Git checkout --quiet -B main origin/main | Out-Null
        $tail = ($out -split "`n" | Select-Object -Last 40) -join "`n"
        Report-Problem "$($check.name) failed after the rebase:`n`n``````n$tail`n``````"
        return
      }
    }
  } finally { Pop-Location }

  if ($DryRun) { Write-Log 'dry run: rebased and checked, not pushed'; return }
  Invoke-Git push --quiet --force-with-lease=main:origin/main origin main | Out-Null
  Push-Tags
  Write-Log "pushed main on top of upstream $upstreamHead"

  # Say so once upstream ships its own fix, so the fork's copy can be dropped.
  $upstreamFix = & git -C $repo grep -l MediaStreamTrackProcessor upstream/main -- rust/web/src 2>$null
  if ($upstreamFix) { Write-Log "note: upstream now uses MediaStreamTrackProcessor ($($upstreamFix -join ', ')); check whether the fork's canvas mirror is still needed" }
} catch {
  Write-Log "error: $($_.Exception.Message)"
  exit 1
}
