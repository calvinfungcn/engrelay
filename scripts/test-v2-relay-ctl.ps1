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

    Write-Output "PASS: test-v2-relay-ctl ($($checks.Count) assertions passed)"
    exit 0
} finally {
    if (Test-Path -LiteralPath $fixture) { Remove-Item -LiteralPath $fixture -Recurse -Force }
}
