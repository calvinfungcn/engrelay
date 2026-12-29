[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$PackageRoot)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$hostExe = (Get-Process -Id $PID).Path
$utf8 = New-Object Text.UTF8Encoding($false, $true)
$fixture = Join-Path ([IO.Path]::GetTempPath()) ('engrelay-p1-test-' + [guid]::NewGuid().ToString('N'))
$checks = New-Object 'Collections.Generic.List[string]'

function Assert([bool]$Cond, [string]$Msg) {
    if (-not $Cond) { throw "ASSERT FAILED: $Msg" }
    $checks.Add($Msg)
}

function Write-File([string]$Base, [string]$Rel, [string]$Text) {
    $p = Join-Path $Base $Rel
    $dir = Split-Path -Parent $p
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [IO.File]::WriteAllText($p, $Text, $utf8)
}

function Invoke-RelayCtl([string]$ScriptPath, [string[]]$ArgsList) {
    $prev = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $out = @(& $hostExe -NoProfile -ExecutionPolicy Bypass -File $ScriptPath @ArgsList 2>&1 | ForEach-Object { [string]$_ }) -join "`n"
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $prev }
    $parsed = $null
    try { $parsed = $out | ConvertFrom-Json } catch {}
    return [pscustomobject]@{ code = $code; raw = $out; json = $parsed }
}

function Invoke-StopHook([string]$ScriptPath, [string]$HostFormat, [string]$ProjectRoot, [string]$StdinJson, [switch]$Explain) {
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $hostExe
    $argStr = "-NoProfile -ExecutionPolicy Bypass -File `"$ScriptPath`" -HostFormat $HostFormat -ProjectRoot `"$ProjectRoot`""
    if ($Explain) { $argStr += ' -Explain' }
    $psi.Arguments = $argStr
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = $utf8
    $psi.StandardErrorEncoding = $utf8
    $proc = [Diagnostics.Process]::Start($psi)
    $proc.StandardInput.Write($StdinJson)
    $proc.StandardInput.Close()
    $stdout = $proc.StandardOutput.ReadToEnd()
    $stderr = $proc.StandardError.ReadToEnd()
    $proc.WaitForExit()
    $parsed = $null
    try { if (-not [string]::IsNullOrWhiteSpace($stdout)) { $parsed = $stdout | ConvertFrom-Json } } catch {}
    return [pscustomobject]@{ code = $proc.ExitCode; stdout = $stdout; stderr = $stderr; json = $parsed }
}

try {
    New-Item -ItemType Directory -Path $fixture -Force | Out-Null
    $proj = Join-Path $fixture 'demo-proj'
    New-Item -ItemType Directory -Path $proj -Force | Out-Null

    # 1. Install v2 from PackageRoot and verify relay-ctl.ps1 deployed & doctor passes
    & $hostExe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PackageRoot 'scripts/manage.ps1') -Action Install -ProjectRoot $proj | Out-Null
    Assert ($LASTEXITCODE -eq 0) 'v2 Install succeeds'
    $relayCtl = Join-Path $proj 'docs/engrelay/scripts/relay-ctl.ps1'
    $stopHook = Join-Path $proj 'docs/engrelay/scripts/stop-hook.ps1'
    Assert (Test-Path -LiteralPath $relayCtl -PathType Leaf) 'relay-ctl.ps1 deployed into project'
    $docOut = (& $hostExe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $proj 'docs/engrelay/scripts/doctor.ps1') -WorkspaceRoot $proj -PackageRoot $PackageRoot 2>&1) -join "`n"
    Assert ($LASTEXITCODE -eq 0 -and $docOut.Contains('coreBytes=')) 'doctor.ps1 passes with relay-ctl.ps1 and byte budget'

    # 2. relay-ctl resolve: explicit, CURRENT, fallback_unique, ambiguous, unknown, corrupt CURRENT, reparse point
    $tplBoard = [IO.File]::ReadAllText((Join-Path $proj 'docs/engrelay/templates/board.md'), $utf8)
    Write-File $proj '.ai/relay/chg-a/board.md' $tplBoard
    $r1 = Invoke-RelayCtl $relayCtl @('-Action','resolve','-WorkspaceRoot',$proj,'-Mode','wp')
    Assert ($r1.code -eq 0 -and $r1.json.changeId -ceq 'chg-a' -and $r1.json.source -ceq 'fallback_unique') 'resolve selects unique board fallback'

    Write-File $proj '.ai/relay/CURRENT' "chg-a`n"
    $r2 = Invoke-RelayCtl $relayCtl @('-Action','resolve','-WorkspaceRoot',$proj,'-Mode','wp')
    Assert ($r2.code -eq 0 -and $r2.json.source -ceq 'current' -and $r2.json.changeId -ceq 'chg-a') 'resolve reads valid CURRENT'

    # Corrupt CURRENT must fail closed instead of falling back
    Write-File $proj '.ai/relay/CURRENT' "../escape`n"
    $rCorrupt = Invoke-RelayCtl $relayCtl @('-Action','resolve','-WorkspaceRoot',$proj,'-Mode','wp')
    Assert ($rCorrupt.code -eq 1 -and $rCorrupt.json.status -ceq 'invalid_current') 'resolve fails closed on traversal CURRENT'

    Write-File $proj '.ai/relay/CURRENT' "chg-a`nchg-b`n"
    $rMulti = Invoke-RelayCtl $relayCtl @('-Action','resolve','-WorkspaceRoot',$proj,'-Mode','wp')
    Assert ($rMulti.code -eq 1 -and $rMulti.json.status -ceq 'invalid_current') 'resolve fails closed on multiline CURRENT'

    # A non-file or malformed UTF-8 CURRENT must not select the unique board.
    $currentPath = Join-Path $proj '.ai/relay/CURRENT'
    Remove-Item -LiteralPath $currentPath
    $null = New-Item -ItemType Directory -Path $currentPath
    $sentinel = Join-Path $currentPath 'sentinel'
    [IO.File]::WriteAllText($sentinel, 'untouched', $utf8)
    $beforeBoard = (Get-FileHash -LiteralPath (Join-Path $proj '.ai/relay/chg-a/board.md') -Algorithm SHA256).Hash
    $rDirectory = Invoke-RelayCtl $relayCtl @('-Action','resolve','-WorkspaceRoot',$proj,'-Mode','wp')
    Assert ($rDirectory.code -eq 1 -and $rDirectory.json.status -ceq 'invalid_current' -and
        (Test-Path -LiteralPath $currentPath -PathType Container) -and
        ([IO.File]::ReadAllText($sentinel, $utf8) -ceq 'untouched') -and
        (Get-FileHash -LiteralPath (Join-Path $proj '.ai/relay/chg-a/board.md') -Algorithm SHA256).Hash -ceq $beforeBoard) 'resolve rejects non-file CURRENT without writes'
    [IO.File]::Delete($sentinel)
    [IO.Directory]::Delete($currentPath)

    [IO.File]::WriteAllBytes($currentPath, [byte[]](0xC3, 0x28))
    $invalidHash = (Get-FileHash -LiteralPath $currentPath -Algorithm SHA256).Hash
    $rUtf8 = Invoke-RelayCtl $relayCtl @('-Action','resolve','-WorkspaceRoot',$proj,'-Mode','wp')
    Assert ($rUtf8.code -eq 1 -and $rUtf8.json.status -ceq 'invalid_current' -and
        (Get-FileHash -LiteralPath $currentPath -Algorithm SHA256).Hash -ceq $invalidHash) 'resolve rejects malformed UTF-8 CURRENT without writes'

    Write-File $proj '.ai/relay/CURRENT' "stale-change`n"
    $rStale = Invoke-RelayCtl $relayCtl @('-Action','resolve','-WorkspaceRoot',$proj,'-Mode','wp')
    Assert ($rStale.code -eq 0 -and $rStale.json.source -ceq 'fallback_unique' -and $rStale.json.changeId -ceq 'chg-a') 'resolve keeps unique fallback for a stale valid CURRENT'

    Write-File $proj '.ai/relay/chg-b/board.md' $tplBoard
    Remove-Item -LiteralPath (Join-Path $proj '.ai/relay/CURRENT')
    $r3 = Invoke-RelayCtl $relayCtl @('-Action','resolve','-WorkspaceRoot',$proj,'-Mode','wp')
    Assert ($r3.code -eq 1 -and $r3.json.status -ceq 'ambiguous_or_missing' -and @($r3.json.candidates).Count -eq 2) 'resolve fails closed on 2 boards without CURRENT'

    $r4 = Invoke-RelayCtl $relayCtl @('-Action','resolve','-WorkspaceRoot',$proj,'-Mode','wp','-ChangeId','WP-01')
    Assert ($r4.code -eq 1 -and $r4.json.status -ceq 'unknown_id') 'resolve treats bare WP-01 as unknown change-id (Fail-Closed)'

    # Reparse point / junction in candidate scan must fail closed
    $jTarget = Join-Path $fixture 'outside-relay'
    New-Item -ItemType Directory -Path $jTarget -Force | Out-Null
    Write-File $jTarget 'board.md' $tplBoard
    $jLink = Join-Path $proj '.ai/relay/chg-junction'
    $null = New-Item -ItemType Junction -Path $jLink -Target $jTarget
    try {
        $rJunc = Invoke-RelayCtl $relayCtl @('-Action','resolve','-WorkspaceRoot',$proj,'-Mode','wp')
        Assert ($rJunc.code -eq 1 -and $rJunc.json.error -like '*Reparse point*') 'resolve rejects junction in .ai/relay scan'
    } finally {
        if (Test-Path -LiteralPath $jLink) { [IO.Directory]::Delete($jLink) }
    }

    # 3. relay-ctl sync-board: updates Status, Mermaid node, Progress %, chronological Progress Ledger, backtick-quoted pipe
    $zhDone = ([string][char]0x5df2) + ([string][char]0x5b8c) + ([string][char]0x6210)
    $s1 = Invoke-RelayCtl $relayCtl @('-Action','sync-board','-WorkspaceRoot',$proj,'-ChangeId','chg-a','-WpId','WP-01','-Status','done','-LedgerNote','First: WP-01 PASS (25%)')
    Assert ($s1.code -eq 0 -and $s1.json.progressPercent -eq 25 -and $s1.json.weightSum -eq 100 -and $s1.json.mermaidUpdated -eq $true -and $s1.json.progressUpdated -eq $true) 'sync-board computes 25% progress for WP-01 done'
    $boardText = [IO.File]::ReadAllText((Join-Path $proj '.ai/relay/chg-a/board.md'), $utf8)
    Assert ($boardText.Contains($zhDone + ' `25%`')) 'board.md top Progress updated to 25%'
    Assert ($boardText.Contains('WP01["WP-01 [x] ')) 'board.md Mermaid node synced to [x]'
    Assert ($boardText.Contains('First: WP-01 PASS (25%)') -and -not $boardText.Contains('(none yet)')) 'board.md Progress Ledger updated'

    $s2 = Invoke-RelayCtl $relayCtl @('-Action','sync-board','-WorkspaceRoot',$proj,'-ChangeId','chg-a','-WpId','WP-01','-Status','in_progress','-LedgerNote','Second: WP-01 reopened')
    Assert ($s2.code -eq 0 -and $s2.json.progressPercent -eq 0) 'sync-board deducts weight back to 0% on reopen'
    $boardText2 = [IO.File]::ReadAllText((Join-Path $proj '.ai/relay/chg-a/board.md'), $utf8)
    Assert ($boardText2.Contains('WP01["WP-01 [~] ')) 'board.md Mermaid node synced to [~]'
    Assert ($boardText2.IndexOf('First: WP-01 PASS (25%)') -lt $boardText2.IndexOf('Second: WP-01 reopened')) 'board.md Progress Ledger appends chronologically'

    $sMixedCase = Invoke-RelayCtl $relayCtl @('-Action','sync-board','-WorkspaceRoot',$proj,'-ChangeId','chg-a','-WpId','WP-01','-Status','Done')
    $boardMixedCase = [IO.File]::ReadAllText((Join-Path $proj '.ai/relay/chg-a/board.md'), $utf8)
    Assert ($sMixedCase.code -eq 0 -and $sMixedCase.json.progressPercent -eq 25 -and
        $boardMixedCase.Contains($zhDone + ' `25%`') -and
        $boardMixedCase.Contains('WP01["WP-01 [x] ') -and
        $boardMixedCase.Contains('`[x] done`')) 'sync-board normalizes Done consistently across table, node and progress'

    # Backtick-quoted pipe inside table cell must not shift Weight/Status columns
    $pipeBoard = $tplBoard.Replace('`H`', '`M|H`')
    Write-File $proj '.ai/relay/chg-pipe/board.md' $pipeBoard
    $sPipe = Invoke-RelayCtl $relayCtl @('-Action','sync-board','-WorkspaceRoot',$proj,'-ChangeId','chg-pipe','-WpId','WP-01','-Status','done')
    Assert ($sPipe.code -eq 0 -and $sPipe.json.progressPercent -eq 25) 'sync-board handles backtick-quoted pipe in cell'

    # 4. relay-ctl validate-card: valid 5-line, valid Wait+options, invalid Wait/non-Wait/Command
    $goodCard = "Primary: Run independent review`nCommand: review chg-a WP-01`nAxes: H / C3 / M`nGate: Independent review + post-repair verification`nAlternate: none"
    $vc1 = Invoke-RelayCtl $relayCtl @('-Action','validate-card','-CardText',$goodCard)
    Assert ($vc1.code -eq 0 -and $vc1.json.ok -and $vc1.json.isWait -eq $false) 'validate-card accepts valid 5-line card'

    $goodWait = "1. Reply (a) to authorize bounded fix`n2. Reply (b) to defer`nPrimary: Wait for owner`nCommand: Wait`nAxes: Risk H; Difficulty C3; Size M`nGate: Unauthorized product block`nAlternate: none"
    $vcWaitOk = Invoke-RelayCtl $relayCtl @('-Action','validate-card','-CardText',$goodWait)
    Assert ($vcWaitOk.code -eq 0 -and $vcWaitOk.json.ok -and $vcWaitOk.json.isWait -eq $true -and $vcWaitOk.json.options -eq 2) 'validate-card accepts Wait card with 1-3 numbered options'

    $badWaitNoOpts = "Primary: Wait for owner`nCommand: Wait`nAxes: Risk H`nGate: blocker`nAlternate: none"
    $vcWaitNoOpts = Invoke-RelayCtl $relayCtl @('-Action','validate-card','-CardText',$badWaitNoOpts)
    Assert ($vcWaitNoOpts.code -eq 1 -and -not $vcWaitNoOpts.json.ok) 'validate-card rejects Wait card without options'

    $badNonWaitOpts = "1. Option one`nPrimary: Run review`nCommand: review chg-a WP-01`nAxes: Risk H`nGate: review`nAlternate: none"
    $vcNonWaitOpts = Invoke-RelayCtl $relayCtl @('-Action','validate-card','-CardText',$badNonWaitOpts)
    Assert ($vcNonWaitOpts.code -eq 1 -and -not $vcNonWaitOpts.json.ok) 'validate-card rejects non-Wait card with numbered options'

    $badCmd = "Primary: Do something`nCommand: explode chg-a`nAxes: Risk S`nGate: none`nAlternate: none"
    $vcBadCmd = Invoke-RelayCtl $relayCtl @('-Action','validate-card','-CardText',$badCmd)
    Assert ($vcBadCmd.code -eq 1 -and -not $vcBadCmd.json.ok) 'validate-card rejects unsupported Command syntax'

    $badCard = "Primary: Only two lines`nCommand: Wait"
    $vc2 = Invoke-RelayCtl $relayCtl @('-Action','validate-card','-CardText',$badCard)
    Assert ($vc2.code -eq 1 -and -not $vc2.json.ok) 'validate-card rejects short card'

    # 5. relay-ctl checkpoint + stop-hook.ps1 -Explain integration (Codex / Agy / Grok)
    $cpBad = Invoke-RelayCtl $relayCtl @('-Action','checkpoint','-WorkspaceRoot',$proj,'-ChangeId','chg-a','-WpId','WP-01','-Trigger','quota_feels_low')
    Assert ($cpBad.code -eq 1) 'checkpoint rejects non-allowlist trigger'

    # Unknown change-id must fail closed with zero writes
    $cpUnknown = Invoke-RelayCtl $relayCtl @('-Action','checkpoint','-WorkspaceRoot',$proj,'-ChangeId','nonexistent-typo','-Trigger','user_pause')
    Assert ($cpUnknown.code -eq 1 -and -not (Test-Path -LiteralPath (Join-Path $proj '.ai/relay/nonexistent-typo'))) 'checkpoint rejects unknown change-id with zero writes'

    # >15 actual serialized lines must fail closed with zero writes
    $bigDone = (1..20 | ForEach-Object { "line $_" }) -join "`n"
    $cpBig = Invoke-RelayCtl $relayCtl @('-Action','checkpoint','-WorkspaceRoot',$proj,'-ChangeId','chg-a','-WpId','WP-01','-Trigger','user_pause','-Done',$bigDone)
    Assert ($cpBig.code -eq 1 -and -not (Test-Path -LiteralPath (Join-Path $proj '.ai/relay/chg-a/wp-01.md'))) 'checkpoint rejects >15 actual serialized lines with zero writes'

    # 5a. Codex premature self-loop WITHOUT checkpoint -> blocked
    $codexPayload = (@{
        user_prompt = '$engrelay do chg-a WP-01'
        last_assistant_message = "Still investigating.`nCommand: do chg-a WP-01"
        turn_id = 'turn-101'
        turn_started_at = '2026-12-22T08:00:00Z'
    } | ConvertTo-Json -Compress)
    $h1 = Invoke-StopHook $stopHook 'codex' $proj $codexPayload -Explain
    Assert ($h1.code -eq 0 -and $h1.json.decision -ceq 'block' -and $h1.json.checkpointFresh -eq $false) 'stop-hook -Explain blocks premature Codex loop'

    # 5b. Write valid checkpoint via relay-ctl -> Codex now allowed!
    $cpOk = Invoke-RelayCtl $relayCtl @('-Action','checkpoint','-WorkspaceRoot',$proj,'-ChangeId','chg-a','-WpId','WP-01','-Trigger','user_pause: switching platform','-TurnId','turn-101','-Done','added schema','-Remaining','write tests','-NextStep','do chg-a WP-01')
    Assert ($cpOk.code -eq 0 -and $cpOk.json.lines -le 15) 'checkpoint writes <=15-line structured block'
    $h2 = Invoke-StopHook $stopHook 'codex' $proj $codexPayload -Explain
    Assert ($h2.code -eq 0 -and $h2.json.decision -ceq 'allow' -and $h2.json.checkpointFresh -eq $true -and $h2.json.stage -ceq 'fresh_checkpoint') 'stop-hook -Explain allows Codex exit after relay-ctl checkpoint'

    # 5c. Grok non-looping review handoff -> allowed
    $grokPayload = (@{
        user_prompt = '/engrelay finish chg-a'
        last_assistant_message = "Done local work.`nCommand: review change chg-a"
        turn_id = 'turn-202'
    } | ConvertTo-Json -Compress)
    $h3 = Invoke-StopHook $stopHook 'grok' $proj $grokPayload -Explain
    Assert ($h3.code -eq 0 -and $h3.json.decision -ceq 'allow' -and $h3.json.replyAllowsExit -eq $true) 'stop-hook -Explain allows Grok review handoff'

    # 5d. Agy premature loop -> decision 'continue'
    $agyTranscript = Join-Path $fixture 'agy-transcript.json'
    $agyEvents = @(
        @{ type = 'USER_INPUT'; text = '/engrelay finish chg-a'; turn_id = 'agy-1'; timestamp = '2026-12-22T09:00:00Z' },
        @{ type = 'PLANNER_RESPONSE'; text = "Not done yet.`nCommand: finish chg-a" }
    )
    [IO.File]::WriteAllText($agyTranscript, ($agyEvents | ConvertTo-Json -Depth 4 -Compress), $utf8)
    $agyPayload = (@{
        terminationReason = 'NO_TOOL_CALL'
        transcriptPath = $agyTranscript
        turnId = 'agy-1'
        turnStartTime = '2026-12-22T09:00:00Z'
    } | ConvertTo-Json -Compress)
    $h4 = Invoke-StopHook $stopHook 'agy' $proj $agyPayload -Explain
    Assert ($h4.code -eq 0 -and $h4.json.decision -ceq 'continue') 'stop-hook -Explain returns continue for premature Agy loop'

    # 6. Missing common.ps1 still fails open cleanly for Codex and Agy
    $hookCopyDir = Join-Path $fixture 'hook-missing-common'
    New-Item -ItemType Directory -Path $hookCopyDir -Force | Out-Null
    $isolatedHook = Join-Path $hookCopyDir 'stop-hook.ps1'
    Copy-Item -LiteralPath $stopHook -Destination $isolatedHook
    $hMissCodex = Invoke-StopHook $isolatedHook 'codex' $proj $codexPayload
    Assert ($hMissCodex.code -eq 0 -and [string]::IsNullOrWhiteSpace($hMissCodex.stdout)) 'stop-hook fails open for Codex when common.ps1 missing'
    $hMissAgy = Invoke-StopHook $isolatedHook 'agy' $proj $agyPayload
    Assert ($hMissAgy.code -eq 0 -and $hMissAgy.stdout.Trim() -ceq '{}') 'stop-hook outputs {} for Agy when common.ps1 missing'
    $hMissExplain = Invoke-StopHook $isolatedHook 'codex' $proj $codexPayload -Explain
    Assert ($hMissExplain.code -eq 0 -and $hMissExplain.json.decision -ceq 'allow' -and $hMissExplain.json.stage -ceq 'common_load_failed') 'stop-hook -Explain reports common_load_failed when common.ps1 missing'

    # 7. relay-ctl check-exit: synthetic H/L last-WP scenario + shared card validation + stale probes + priority order
    $ceProj = Join-Path $fixture 'demo-check-exit'
    New-Item -ItemType Directory -Path $ceProj -Force | Out-Null
    $ceBoard = @'
# EngRelay v2 - demo-case

## Progress
Progress: 75%

| WP | Milestone | Depends on | Risk | Difficulty | Workload | Weight | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| WP-01 | Persistence | none | H | C3 | M | 30% | `[x] done` |
| WP-02 | Worker | WP-01 | H | C4 | L | 45% | `[x] done` |
| WP-03 | Entrypoint | WP-02 | H | C4 | L | 25% | `[ ] todo` |

## WP-03 - Entrypoint
- **Shape**: 3.1, 3.2, 4.2
'@
    $ceTasks = @'
# Tasks
- [x] 1.1 Persistence done
- [x] 2.1 Worker done
- [ ] 3.1 Implement handler entrypoint
- [ ] 3.2 Add post-commit enqueue hook
- [ ] 4.2 Run Release build
'@
    Write-File $ceProj '.ai/relay/demo-case/board.md' $ceBoard
    Write-File $ceProj 'openspec/changes/demo-case/tasks.md' $ceTasks

    # 7a. Partial local tests green (4.2 pass) but entrypoint (3.1) missing -> continue_local
    $probePartial = Join-Path $fixture 'probe-partial.json'
    Write-File $fixture 'probe-partial.json' (@{
        checks = @(
            @{ taskId = '4.2'; status = 'pass'; evidenceRef = 'build.log'; inputDigest = 'aaa'; expectedInputDigest = 'aaa' },
            @{ taskId = '3.1'; status = 'fail'; evidenceRef = 'missing handler'; inputDigest = 'aaa'; expectedInputDigest = 'aaa' }
        )
    } | ConvertTo-Json -Depth 4)
    $renameCard = "Primary: Switch to finish`nCommand: finish demo-case`nAxes: H / C4 / L`nGate: local work left`nAlternate: none"
    $ce1 = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-case','-WpId','WP-03','-ProbeResultsPath',$probePartial,'-CardText',$renameCard)
    Assert ($ce1.code -eq 0 -and $ce1.json.decision -ceq 'continue_local' -and ($ce1.json.remainingTaskIds -contains '3.1') -and $ce1.json.sameScopeLoop -eq $true -and $ce1.json.cardValid -eq $true) 'check-exit returns continue_local and flags sole-WP do->finish rename loop'

    # 7b. Stale probe digest stays continue_local (never falsely passes)
    $probeStale = Join-Path $fixture 'probe-stale.json'
    Write-File $fixture 'probe-stale.json' (@{
        checks = @(
            @{ taskId = '3.1'; status = 'pass'; inputDigest = 'old'; expectedInputDigest = 'new' },
            @{ taskId = '3.2'; status = 'pass'; inputDigest = 'new'; expectedInputDigest = 'new' },
            @{ taskId = '4.2'; status = 'pass'; inputDigest = 'new'; expectedInputDigest = 'new' }
        )
    } | ConvertTo-Json -Depth 4)
    $ceStale = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-case','-WpId','WP-03','-ProbeResultsPath',$probeStale)
    Assert ($ceStale.code -eq 0 -and $ceStale.json.decision -ceq 'continue_local' -and $ceStale.json.firstGap -like '*stale*') 'check-exit rejects stale probe digest as continue_local'

    # 7c. All local probes fresh & passing + UserRequestedRestartWait -> allow_wait_restart
    $probePass = Join-Path $fixture 'probe-pass.json'
    Write-File $fixture 'probe-pass.json' (@{
        checks = @(
            @{ taskId = '3.1'; status = 'pass'; inputDigest = 'new'; expectedInputDigest = 'new' },
            @{ taskId = '3.2'; status = 'pass'; inputDigest = 'new'; expectedInputDigest = 'new' },
            @{ taskId = '4.2'; status = 'pass'; inputDigest = 'new'; expectedInputDigest = 'new' }
        )
    } | ConvertTo-Json -Depth 4)
    $ceRestart = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-case','-WpId','WP-03','-ProbeResultsPath',$probePass,'-UserRequestedRestartWait')
    Assert ($ceRestart.code -eq 0 -and $ceRestart.json.decision -ceq 'allow_wait_restart' -and $ceRestart.json.recommendedAction -ceq 'wait') 'check-exit allows restart Wait once local probes pass'

    # 7d. All local probes passing without restart Wait on Risk H -> allow_review_handoff
    $ceRev = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-case','-WpId','WP-03','-ProbeResultsPath',$probePass)
    Assert ($ceRev.code -eq 0 -and $ceRev.json.decision -ceq 'allow_review_handoff' -and $ceRev.json.recommendedAction -ceq 'review') 'check-exit routes satisfied Risk H WP to review'

    # 7e. Explicit UserPaused wins over remaining local gaps
    $cePause = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-case','-WpId','WP-03','-ProbeResultsPath',$probePartial,'-UserPaused')
    Assert ($cePause.code -eq 0 -and $cePause.json.decision -ceq 'allow_checkpoint' -and $cePause.json.reason -ceq 'user_pause') 'check-exit prioritizes UserPaused over local gaps'

    # 7f. LocalBlocker -> allow_wait_blocked, and optionless Wait card reported invalid identically to validate-card
    $optlessWait = "Primary: Wait`nCommand: Wait`nAxes: H`nGate: blocked`nAlternate: none"
    $ceBlk = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-case','-WpId','WP-03','-LocalBlocker','permission denied','-CardText',$optlessWait)
    Assert ($ceBlk.code -eq 0 -and $ceBlk.json.decision -ceq 'allow_wait_blocked' -and $ceBlk.json.cardValid -eq $false) 'check-exit flags optionless Wait card identically to validate-card'

    # 7g. Risk S empty-gate WP satisfied -> allow_close
    Write-File $ceProj '.ai/relay/demo-s/board.md' $ceBoard.Replace('| H | C4 | L | 25% |', '| S | C1 | S | 25% |')
    Write-File $ceProj 'openspec/changes/demo-s/tasks.md' "- [x] 3.1 Done`n- [x] 3.2 Done`n- [x] 4.2 Done`n"
    $ceClose = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-s','-WpId','WP-03')
    Assert ($ceClose.code -eq 0 -and $ceClose.json.decision -ceq 'allow_close' -and $ceClose.json.recommendedAction -ceq 'close') 'check-exit routes satisfied Risk S WP to close'

    # 7h. No board / no tasks / no probes -> unknown (never fabricates pass)
    $ceUnk = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','no-such-change')
    Assert ($ceUnk.code -eq 0 -and $ceUnk.json.decision -ceq 'unknown') 'check-exit returns unknown when evidence missing'

    # 7i. No-board finish with checked tasks -> allow_review_handoff (Risk H floor)
    Write-File $ceProj 'openspec/changes/noboard/tasks.md' "- [x] 1.1 All local done`n"
    $ceNb = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','noboard')
    Assert ($ceNb.code -eq 0 -and $ceNb.json.decision -ceq 'allow_review_handoff') 'check-exit applies Risk H floor for no-board finish'

    # 7j. Board-only [ ] todo WP (0 task IDs, no tasks.md, no probes) -> unknown (both H and S)
    $bOnlyH = "# Board`n| WP | Milestone | Weight | Risk | Status |`n| --- | --- | --- | --- | --- |`n| WP-03 | Entrypoint | 100% | H | ``[ ] todo`` |`n`n### WP-03: Entrypoint`n- **Shape**: backend`n"
    Write-File $ceProj '.ai/relay/demo-empty-h/board.md' $bOnlyH
    $ceEmptyH = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-empty-h','-WpId','WP-03')
    Assert ($ceEmptyH.code -eq 0 -and $ceEmptyH.json.decision -ceq 'unknown' -and $ceEmptyH.json.reason -ceq 'insufficient_evidence') 'check-exit returns unknown for board-only H WP with zero task IDs'
    Write-File $ceProj '.ai/relay/demo-empty-s/board.md' ($bOnlyH.Replace('| H |', '| S |'))
    $ceEmptyS = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-empty-s','-WpId','WP-03')
    Assert ($ceEmptyS.code -eq 0 -and $ceEmptyS.json.decision -ceq 'unknown' -and $ceEmptyS.json.reason -ceq 'insufficient_evidence') 'check-exit returns unknown for board-only S WP with zero task IDs'

    # 7k. Probe status=pass without inputDigest/expectedInputDigest stays continue_local
    $probeNoDig = Join-Path $fixture 'probe-nodigest.json'
    Write-File $fixture 'probe-nodigest.json' (@{
        checks = @(
            @{ taskId = '3.1'; status = 'pass' },
            @{ taskId = '3.2'; status = 'pass'; inputDigest = 'new'; expectedInputDigest = 'new' },
            @{ taskId = '4.2'; status = 'pass'; inputDigest = 'new'; expectedInputDigest = 'new' }
        )
    } | ConvertTo-Json -Depth 4)
    $ceNoDig = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-case','-WpId','WP-03','-ProbeResultsPath',$probeNoDig)
    Assert ($ceNoDig.code -eq 0 -and $ceNoDig.json.decision -ceq 'continue_local' -and $ceNoDig.json.firstGap -like '*missing*digest*') 'check-exit rejects pass probe missing digests'

    # 7l. Risk S WP with explicit review requirement -> allow_review_handoff (not allow_close)
    $zhRev = ([string][char]0x5ba1) + ([string][char]0x67e5) + ([string][char]0x8981) + ([string][char]0x6c42)
    $bExpRev = "# Board`n| WP | OpenSpec | Risk | Weight | $zhRev | Status |`n| --- | --- | --- | --- | --- | --- |`n| WP-01 | 1.1 | S | 100% | independent review | ``[~] in_progress`` |`n"
    Write-File $ceProj '.ai/relay/demo-exprev/board.md' $bExpRev
    Write-File $ceProj 'openspec/changes/demo-exprev/tasks.md' "- [x] 1.1 Done`n"
    $ceExpRev = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-exprev','-WpId','WP-01')
    Assert ($ceExpRev.code -eq 0 -and $ceExpRev.json.decision -ceq 'allow_review_handoff' -and $ceExpRev.json.reason -ceq 'local_satisfied_explicit_review') 'check-exit honors explicit review requirement on Risk S WP'

    # 7m. finish (no -WpId) with 2 unfinished H WPs aggregates highest risk (allow_review_handoff, never allow_close)
    $bMultiH = "# Board`n| WP | OpenSpec | Risk | Weight | Status |`n| --- | --- | --- | --- | --- |`n| WP-01 | 1.1 | H | 50% | ``[ ] todo`` |`n| WP-02 | 2.1 | H | 50% | ``[ ] todo`` |`n"
    Write-File $ceProj '.ai/relay/demo-multih/board.md' $bMultiH
    Write-File $ceProj 'openspec/changes/demo-multih/tasks.md' "- [x] 1.1 Done`n- [x] 2.1 Done`n"
    $ceMultiH = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-multih')
    Assert ($ceMultiH.code -eq 0 -and $ceMultiH.json.decision -ceq 'allow_review_handoff' -and $ceMultiH.json.reason -ceq 'local_satisfied_risk_h') 'check-exit aggregates highest H risk for multi-WP finish'

    # 7n. -ProbeResultsPath through a junction/reparse point fails closed
    $pJuncTarget = Join-Path $fixture 'probe-outside'
    New-Item -ItemType Directory -Path $pJuncTarget -Force | Out-Null
    Write-File $pJuncTarget 'probe.json' '{"checks":[{"taskId":"1.1","status":"pass","inputDigest":"a","expectedInputDigest":"a"}]}'
    $pJuncLink = Join-Path $fixture 'probe-junction'
    $null = New-Item -ItemType Junction -Path $pJuncLink -Target $pJuncTarget
    try {
        $ceJunc = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-case','-WpId','WP-03','-ProbeResultsPath',(Join-Path $pJuncLink 'probe.json'))
        Assert ($ceJunc.code -eq 1 -and $ceJunc.json.error -like '*Reparse point*') 'check-exit rejects junction in ProbeResultsPath'
    } finally {
        if (Test-Path -LiteralPath $pJuncLink) { [IO.Directory]::Delete($pJuncLink) }
    }

    # 7o. B1-1: Risk S mapped task lacking tasks.md evidence and probe -> unknown / insufficient_evidence for both -WpId and finish
    $bMapOnlyS = "# Board`n| WP | OpenSpec | Risk | Weight | Status |`n| --- | --- | --- | --- | --- |`n| WP-01 | 1.1 | S | 100% | ``[ ] todo`` |`n"
    Write-File $ceProj '.ai/relay/demo-map-only-s/board.md' $bMapOnlyS
    $ceMapOnlyS = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-map-only-s','-WpId','WP-01')
    Assert ($ceMapOnlyS.code -eq 0 -and $ceMapOnlyS.json.decision -ceq 'unknown' -and $ceMapOnlyS.json.reason -ceq 'insufficient_evidence' -and ($ceMapOnlyS.json.remainingTaskIds -contains '1.1')) 'check-exit returns unknown for mapped task lacking tasks.md evidence and probe'
    $ceMapOnlyFin = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-map-only-s')
    Assert ($ceMapOnlyFin.code -eq 0 -and $ceMapOnlyFin.json.decision -ceq 'unknown' -and $ceMapOnlyFin.json.reason -ceq 'insufficient_evidence' -and ($ceMapOnlyFin.json.remainingTaskIds -contains '1.1')) 'check-exit finish returns unknown with mapped task 1.1 when tasks.md is absent'

    $bMapMissingTasks = "# Board`n| WP | OpenSpec | Risk | Weight | Status |`n| --- | --- | --- | --- | --- |`n| WP-01 | 2.1 | S | 50% | ``[x] done`` |`n| WP-03 | 1.1 | S | 50% | ``[ ] todo`` |`n"
    Write-File $ceProj '.ai/relay/demo-map-missing-tasks/board.md' $bMapMissingTasks
    Write-File $ceProj 'openspec/changes/demo-map-missing-tasks/tasks.md' "- [x] 2.1 Done`n"
    $ceMapMissWp = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-map-missing-tasks','-WpId','WP-03')
    Assert ($ceMapMissWp.code -eq 0 -and $ceMapMissWp.json.decision -ceq 'unknown' -and $ceMapMissWp.json.reason -ceq 'insufficient_evidence' -and ($ceMapMissWp.json.remainingTaskIds -contains '1.1')) 'check-exit WP-03 returns unknown when tasks.md omits mapped task 1.1'
    $ceMapMissFin = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-map-missing-tasks')
    Assert ($ceMapMissFin.code -eq 0 -and $ceMapMissFin.json.decision -ceq 'unknown' -and $ceMapMissFin.json.reason -ceq 'insufficient_evidence' -and ($ceMapMissFin.json.remainingTaskIds -contains '1.1')) 'check-exit finish returns unknown when tasks.md omits unfinished WP mapped task 1.1'

    # 7p. B1-2: Exact empty-gate values vs non-empty strings that must require explicit review
    $zhNone = [string][char]0x65e0
    $zhSelfClose = $zhNone + [string][char]0xff08 + [string][char]0x81ea + [string][char]0x6d4b + [string][char]0x5173 + [string][char]0x95ed + [string][char]0xff09
    $zhNeedSec = $zhNone + [string][char]0xff08 + [string][char]0x9700 + [string][char]0x5b89 + [string][char]0x5168 + [string][char]0x590d + [string][char]0x6838 + [string][char]0xff09
    $bRevAllow = "# Board`n| WP | OpenSpec | Risk | Weight | $zhRev | Status |`n| --- | --- | --- | --- | --- | --- |`n| WP-01 | 1.1 | S | 100% | $zhSelfClose | ``[~] in_progress`` |`n"
    Write-File $ceProj '.ai/relay/demo-rev-selfclose/board.md' $bRevAllow
    Write-File $ceProj 'openspec/changes/demo-rev-selfclose/tasks.md' "- [x] 1.1 Done`n"
    $ceRevSelf = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-rev-selfclose','-WpId','WP-01')
    Assert ($ceRevSelf.code -eq 0 -and $ceRevSelf.json.decision -ceq 'allow_close' -and $ceRevSelf.json.reason -ceq 'local_satisfied_empty_gate') 'check-exit treats exact zh self-close empty gate as allow_close'

    $zhNote = $zhNone + '(' + [string][char]0x5907 + [string][char]0x6ce8 + ')'
    $nonEmptyGates = @(
        @{ slug = 'na-slash'; val = 'n/a' },
        @{ slug = 'na'; val = 'na' },
        @{ slug = 'selfonly'; val = 'self-check only' },
        @{ slug = 'emptygate'; val = 'empty gate' },
        @{ slug = 'zhsec'; val = $zhNeedSec },
        @{ slug = 'zhnote'; val = $zhNote }
    )
    foreach ($ng in $nonEmptyGates) {
        $cid = 'demo-rev-' + $ng.slug
        $bNg = "# Board`n| WP | OpenSpec | Risk | Weight | $zhRev | Status |`n| --- | --- | --- | --- | --- | --- |`n| WP-01 | 1.1 | S | 100% | $($ng.val) | ``[~] in_progress`` |`n"
        Write-File $ceProj ('.ai/relay/' + $cid + '/board.md') $bNg
        Write-File $ceProj ('openspec/changes/' + $cid + '/tasks.md') "- [x] 1.1 Done`n"
        $ceNg = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId',$cid,'-WpId','WP-01')
        Assert ($ceNg.code -eq 0 -and $ceNg.json.decision -ceq 'allow_review_handoff' -and $ceNg.json.reason -ceq 'local_satisfied_explicit_review') ("check-exit treats non-empty review cell '$($ng.slug)' as explicit review")
    }

    # 7q. Mixed risk aggregation: M+S -> M, H+M -> H
    $bMixMS = "# Board`n| WP | OpenSpec | Risk | Weight | Status |`n| --- | --- | --- | --- | --- |`n| WP-01 | 1.1 | M | 50% | ``[ ] todo`` |`n| WP-02 | 2.1 | S | 50% | ``[ ] todo`` |`n"
    Write-File $ceProj '.ai/relay/demo-mix-ms/board.md' $bMixMS
    Write-File $ceProj 'openspec/changes/demo-mix-ms/tasks.md' "- [x] 1.1 Done`n- [x] 2.1 Done`n"
    $ceMixMS = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-mix-ms')
    Assert ($ceMixMS.code -eq 0 -and $ceMixMS.json.decision -ceq 'allow_review_handoff' -and $ceMixMS.json.reason -ceq 'local_satisfied_risk_m') 'check-exit aggregates mixed M+S finish as risk_m'

    $bMixHM = "# Board`n| WP | OpenSpec | Risk | Weight | Status |`n| --- | --- | --- | --- | --- |`n| WP-01 | 1.1 | H | 50% | ``[ ] todo`` |`n| WP-02 | 2.1 | M | 50% | ``[ ] todo`` |`n"
    Write-File $ceProj '.ai/relay/demo-mix-hm/board.md' $bMixHM
    Write-File $ceProj 'openspec/changes/demo-mix-hm/tasks.md' "- [x] 1.1 Done`n- [x] 2.1 Done`n"
    $ceMixHM = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-mix-hm')
    Assert ($ceMixHM.code -eq 0 -and $ceMixHM.json.decision -ceq 'allow_review_handoff' -and $ceMixHM.json.reason -ceq 'local_satisfied_risk_h') 'check-exit aggregates mixed H+M finish as risk_h'

    # 7r. Probe status=pass missing only expectedInputDigest or only inputDigest stays continue_local
    $probeNoExp = Join-Path $fixture 'probe-no-exp.json'
    Write-File $fixture 'probe-no-exp.json' (@{
        checks = @(
            @{ taskId = '3.1'; status = 'pass'; inputDigest = 'new' },
            @{ taskId = '3.2'; status = 'pass'; inputDigest = 'new'; expectedInputDigest = 'new' },
            @{ taskId = '4.2'; status = 'pass'; inputDigest = 'new'; expectedInputDigest = 'new' }
        )
    } | ConvertTo-Json -Depth 4)
    $ceNoExp = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-case','-WpId','WP-03','-ProbeResultsPath',$probeNoExp)
    Assert ($ceNoExp.code -eq 0 -and $ceNoExp.json.decision -ceq 'continue_local' -and $ceNoExp.json.firstGap -like '*missing*digest*') 'check-exit rejects pass probe missing only expectedInputDigest'

    $probeNoIn = Join-Path $fixture 'probe-no-in.json'
    Write-File $fixture 'probe-no-in.json' (@{
        checks = @(
            @{ taskId = '3.1'; status = 'pass'; expectedInputDigest = 'new' },
            @{ taskId = '3.2'; status = 'pass'; inputDigest = 'new'; expectedInputDigest = 'new' },
            @{ taskId = '4.2'; status = 'pass'; inputDigest = 'new'; expectedInputDigest = 'new' }
        )
    } | ConvertTo-Json -Depth 4)
    $ceNoIn = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-case','-WpId','WP-03','-ProbeResultsPath',$probeNoIn)
    Assert ($ceNoIn.code -eq 0 -and $ceNoIn.json.decision -ceq 'continue_local' -and $ceNoIn.json.firstGap -like '*missing*digest*') 'check-exit rejects pass probe missing only inputDigest'

    # 7s. B4-2: Duplicate task ID with both [x] and [ ] returns continue_local (deduped), unless a fresh passing probe overrides
    $bConflict = "# Board`n| WP | OpenSpec | Risk | Weight | Status |`n| --- | --- | --- | --- | --- |`n| WP-03 | 1.1 | S | 100% | ``[ ] todo`` |`n"
    Write-File $ceProj '.ai/relay/demo-conflict/board.md' $bConflict
    Write-File $ceProj 'openspec/changes/demo-conflict/tasks.md' "- [x] 1.1 old`n- [ ] 1.1 current`n"
    $ceConfWp = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-conflict','-WpId','WP-03')
    Assert ($ceConfWp.code -eq 0 -and $ceConfWp.json.decision -ceq 'continue_local' -and @($ceConfWp.json.remainingTaskIds).Count -eq 1 -and $ceConfWp.json.remainingTaskIds[0] -ceq '1.1') 'check-exit WP-03 prefers unchecked over checked on conflicting task ID'
    $ceConfFin = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-conflict')
    Assert ($ceConfFin.code -eq 0 -and $ceConfFin.json.decision -ceq 'continue_local' -and @($ceConfFin.json.remainingTaskIds).Count -eq 1 -and $ceConfFin.json.remainingTaskIds[0] -ceq '1.1') 'check-exit finish prefers unchecked over checked on conflicting task ID'
    $probeConfPass = Join-Path $fixture 'probe-conf-pass.json'
    Write-File $fixture 'probe-conf-pass.json' (@{
        checks = @(
            @{ taskId = '1.1'; status = 'pass'; inputDigest = 'new'; expectedInputDigest = 'new' }
        )
    } | ConvertTo-Json -Depth 4)
    $ceConfProbe = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-conflict','-WpId','WP-03','-ProbeResultsPath',$probeConfPass)
    Assert ($ceConfProbe.code -eq 0 -and $ceConfProbe.json.decision -ceq 'allow_close') 'check-exit fresh passing probe still overrides conflicting tasks.md entries'
    $ceConfFinProbe = Invoke-RelayCtl $relayCtl @('-Action','check-exit','-WorkspaceRoot',$ceProj,'-ChangeId','demo-conflict','-ProbeResultsPath',$probeConfPass)
    Assert ($ceConfFinProbe.code -eq 0 -and $ceConfFinProbe.json.decision -ceq 'allow_close') 'check-exit finish fresh passing probe still overrides conflicting tasks.md entries'

    Write-Output "PASS: test-v2-relay-ctl ($($checks.Count) assertions passed)"
    exit 0
} finally {
    if (Test-Path -LiteralPath $fixture) { Remove-Item -LiteralPath $fixture -Recurse -Force }
}
