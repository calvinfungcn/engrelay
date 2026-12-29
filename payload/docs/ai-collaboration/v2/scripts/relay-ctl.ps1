[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('resolve', 'sync-board', 'checkpoint', 'validate-card', 'check-exit')]
    [string]$Action,
    [string]$WorkspaceRoot = (Get-Location).Path,
    [ValidateSet('wp', 'proposal', 'change', 'finish', 'triage')]
    [string]$Mode = 'finish',
    [string]$ChangeId = '',
    [string]$WpId = '',
    [ValidateSet('', 'todo', 'in_progress', 'done', 'blocked')]
    [string]$Status = '',
    [string]$LedgerNote = '',
    [string]$Trigger = '',
    [string]$Done = '',
    [string]$Remaining = '',
    [string]$NextStep = '',
    [string]$Scope = '',
    [string]$TurnId = '',
    [string]$CardText = '',
    [switch]$UserPaused,
    [string]$HardLimitSignal = '',
    [string]$LocalBlocker = '',
    [switch]$UserRequestedRestartWait,
    [string]$ProbeResultsPath = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false) } catch {}
$utf8 = $script:EngRelayUtf8Strict
$root = [IO.Path]::GetFullPath($WorkspaceRoot).TrimEnd('\', '/')

function Emit-Json([hashtable]$Obj, [int]$ExitCode = 0) {
    $json = ([pscustomobject]$Obj) | ConvertTo-Json -Depth 6 -Compress
    [Console]::Out.WriteLine($json)
    [Console]::Out.Flush()
    exit $ExitCode
}

function Test-ValidChangeId([string]$Id) { return (Test-EngRelayChangeId $Id) }
function Safe-Path([string]$Base, [string]$Relative) { return (Resolve-EngRelaySafePath $Base $Relative 'Unsafe relative path') }
function Read-Utf8([string]$Path) { return (Read-EngRelayUtf8 $Path) }

function Write-Utf8([string]$Path, [string]$Text) {
    $parent = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    [IO.File]::WriteAllBytes($Path, $utf8.GetBytes($Text))
}

function Assert-NoLineBreak([string]$Value, [string]$FieldName) {
    if ($null -ne $Value -and ($Value.Contains("`r") -or $Value.Contains("`n"))) {
        throw "$FieldName must not contain CR/LF line breaks"
    }
}

function Test-AnchorExists([string]$Id, [string]$AnchorMode) {
    if (-not (Test-ValidChangeId $Id) -or $Id -ieq 'archive') { return $false }
    $board = Safe-Path $root ('.ai/relay/' + $Id + '/board.md')
    $openSpecDir = Safe-Path $root ('openspec/changes/' + $Id)
    $hasBoard = Test-Path -LiteralPath $board -PathType Leaf
    $hasOpenSpec = Test-Path -LiteralPath $openSpecDir -PathType Container
    if ($AnchorMode -ceq 'wp') { return $hasBoard }
    if ($AnchorMode -ceq 'proposal') { return $hasOpenSpec }
    return ($hasBoard -or $hasOpenSpec)
}

function Get-AnchorCandidates([string]$AnchorMode) {
    $set = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    if ($AnchorMode -ne 'proposal') {
        $relayDir = Safe-Path $root '.ai/relay'
        if (Test-Path -LiteralPath $relayDir -PathType Container) {
            foreach ($dir in @(Get-ChildItem -LiteralPath $relayDir -Directory)) {
                $id = $dir.Name
                $safeDir = Safe-Path $root ('.ai/relay/' + $id)
                if ((Test-ValidChangeId $id)) {
                    $safeBoard = Safe-Path $root ('.ai/relay/' + $id + '/board.md')
                    if ((Test-Path -LiteralPath $safeBoard -PathType Leaf) -and (Test-Path -LiteralPath $safeDir -PathType Container)) {
                        $null = $set.Add($id)
                    }
                }
            }
        }
    }
    if ($AnchorMode -ne 'wp') {
        $changesDir = Safe-Path $root 'openspec/changes'
        if (Test-Path -LiteralPath $changesDir -PathType Container) {
            foreach ($dir in @(Get-ChildItem -LiteralPath $changesDir -Directory)) {
                $id = $dir.Name
                $null = Safe-Path $root ('openspec/changes/' + $id)
                if ($id -ine 'archive' -and (Test-ValidChangeId $id)) {
                    $null = $set.Add($id)
                }
            }
        }
    }
    $arr = New-Object 'string[]' $set.Count
    $set.CopyTo($arr)
    [Array]::Sort($arr, [StringComparer]::Ordinal)
    return $arr
}

function Test-ValidCheckpointTrigger([string]$Value) {
    return (Test-EngRelayCheckpointTriggerValue $Value)
}

function Split-MarkdownTableRow([string]$Line) { return (Split-EngRelayMarkdownTableRow $Line) }

function Test-ValidCardCommand([string]$RawCommand) {
    $res = Test-EngRelayCardCommand $RawCommand
    return @{ ok = [bool]$res.ok; isWait = [bool]$res.isWait; error = [string]$res.error }
}

try {
    if (-not (Test-Path -LiteralPath $root -PathType Container)) {
        Emit-Json @{ ok = $false; action = $Action; error = "WorkspaceRoot does not exist: $root" } 1
    }

    if ($Action -ceq 'resolve') {
        if (-not [string]::IsNullOrWhiteSpace($ChangeId)) {
            $id = $ChangeId.Trim()
            if (-not (Test-ValidChangeId $id)) {
                Emit-Json @{ ok = $false; action = 'resolve'; status = 'invalid_id'; changeId = $id; error = 'Invalid change-id format' } 1
            }
            if (-not (Test-AnchorExists $id $Mode)) {
                $cands = @(Get-AnchorCandidates $Mode)
                Emit-Json @{ ok = $false; action = 'resolve'; status = 'unknown_id'; changeId = $id; candidates = $cands; error = "No active anchor for $id (mode=$Mode)" } 1
            }
            Emit-Json @{ ok = $true; action = 'resolve'; source = 'explicit'; changeId = $id; mode = $Mode } 0
        }

        $currentPath = Safe-Path $root '.ai/relay/CURRENT'
        if (Test-Path -LiteralPath $currentPath) {
            if (-not (Test-Path -LiteralPath $currentPath -PathType Leaf)) {
                Emit-Json @{ ok = $false; action = 'resolve'; status = 'invalid_current'; mode = $Mode; error = "Corrupt or invalid .ai/relay/CURRENT pointer" } 1
            }
            try {
                $rawCur = ((Read-Utf8 $currentPath) -replace "`r`n", "`n" -replace "`r", "`n").Trim()
            } catch {
                Emit-Json @{ ok = $false; action = 'resolve'; status = 'invalid_current'; mode = $Mode; error = "Corrupt or unreadable .ai/relay/CURRENT pointer" } 1
            }
            if ([string]::IsNullOrWhiteSpace($rawCur) -or $rawCur.Contains("`n") -or -not (Test-ValidChangeId $rawCur)) {
                Emit-Json @{ ok = $false; action = 'resolve'; status = 'invalid_current'; mode = $Mode; error = "Corrupt or invalid .ai/relay/CURRENT pointer" } 1
            }
            if (Test-AnchorExists $rawCur $Mode) {
                Emit-Json @{ ok = $true; action = 'resolve'; source = 'current'; changeId = $rawCur; mode = $Mode } 0
            }
        }

        $candidates = @(Get-AnchorCandidates $Mode)
        if ($candidates.Count -eq 1) {
            Emit-Json @{ ok = $true; action = 'resolve'; source = 'fallback_unique'; changeId = $candidates[0]; mode = $Mode } 0
        }
        Emit-Json @{ ok = $false; action = 'resolve'; status = 'ambiguous_or_missing'; candidates = $candidates; mode = $Mode; error = "Cannot uniquely resolve change-id (candidates=$($candidates.Count))" } 1
    }

    if ($Action -ceq 'sync-board') {
        if (-not (Test-ValidChangeId $ChangeId)) { throw 'Valid -ChangeId is required for sync-board' }
        if ($WpId -notmatch '^WP-\d+$') { throw 'Valid -WpId (e.g. WP-01) is required for sync-board' }
        if ([string]::IsNullOrWhiteSpace($Status)) { throw '-Status (todo|in_progress|done|blocked) is required for sync-board' }
        Assert-NoLineBreak $LedgerNote 'LedgerNote'

        $wpNorm = $WpId.ToUpperInvariant()
        $statusNorm = $Status.ToLowerInvariant()
        $statusMap = @{
            todo        = @{ cell = '`[ ] todo`';        tag = '[ ]' }
            in_progress = @{ cell = '`[~] in_progress`'; tag = '[~]' }
            done        = @{ cell = '`[x] done`';        tag = '[x]' }
            blocked     = @{ cell = '`[~] blocked`';     tag = '[~]' }
        }
        $targetCell = $statusMap[$statusNorm].cell
        $targetTag = $statusMap[$statusNorm].tag

        $boardPath = Safe-Path $root ('.ai/relay/' + $ChangeId + '/board.md')
        if (-not (Test-Path -LiteralPath $boardPath -PathType Leaf)) { throw "board.md not found: $boardPath" }

        $raw = (Read-Utf8 $boardPath) -replace "`r`n", "`n" -replace "`r", "`n"
        $lines = [string[]]($raw -split "`n")
        $foundWp = $false
        $weightSum = 0
        $doneWeight = 0
        $mermaidId = $wpNorm.Replace('-', '')
        $weightCol = -1
        $statusCol = -1
        $zhWeight = ([string][char]0x5360) + ([string][char]0x6bd4)
        $zhStatus = ([string][char]0x72b6) + ([string][char]0x6001)

        for ($i = 0; $i -lt $lines.Count; $i++) {
            $line = $lines[$i]
            if ($weightCol -lt 0 -and $line -match '^\|\s*WP\s*\|') {
                $hCols = Split-MarkdownTableRow $line
                for ($c = 0; $c -lt $hCols.Count; $c++) {
                    $hdr = $hCols[$c].Trim()
                    if ($hdr -match '^(?i)Weight$' -or $hdr -ceq $zhWeight) { $weightCol = $c }
                    if ($hdr -match '^(?i)Status$' -or $hdr -ceq $zhStatus) { $statusCol = $c }
                }
                continue
            }
            if ($line -match '^\|\s*(WP-\d+)\s*\|') {
                $rowWp = $Matches[1].ToUpperInvariant()
                $cols = Split-MarkdownTableRow $line
                $wIdx = if ($weightCol -ge 0) { $weightCol } else { 7 }
                $sIdx = if ($statusCol -ge 0) { $statusCol } else { 10 }
                if ($cols.Count -le [Math]::Max($wIdx, $sIdx)) { throw "Malformed WP table row for $rowWp" }
                $weightRaw = $cols[$wIdx].Trim().Trim('`')
                if ($weightRaw -notmatch '^(\d+)%$') { throw "Invalid integer Weight '$weightRaw' for $rowWp" }
                $w = [int]$Matches[1]
                $weightSum += $w
                if ($rowWp -ceq $wpNorm) {
                    $cols[$sIdx] = ' ' + $targetCell + ' '
                    $lines[$i] = ($cols -join '|')
                    $foundWp = $true
                    if ($statusNorm -ceq 'done') { $doneWeight += $w }
                } else {
                    if ($cols[$sIdx] -match '\[x\]\s*done') { $doneWeight += $w }
                }
            }
        }
        if (-not $foundWp) { throw "WP row not found in board.md: $wpNorm" }
        if ($weightSum -ne 100) { throw "Board WP weights must sum to 100% (actual $weightSum%)" }

        $inMermaid = $false
        $mermaidUpdated = $false
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -match '^\s*```mermaid\b') { $inMermaid = $true; continue }
            if ($inMermaid -and $lines[$i] -match '^\s*```\s*$') { $inMermaid = $false; continue }
            if ($inMermaid -and $lines[$i] -match ("\b" + [regex]::Escape($mermaidId) + '\["' + [regex]::Escape($wpNorm) + '\s+\[[ x~]\]')) {
                $lines[$i] = [regex]::Replace(
                    $lines[$i],
                    ('(' + [regex]::Escape($mermaidId) + '\["' + [regex]::Escape($wpNorm) + '\s+)\[[ x~]\]'),
                    ('${1}' + $targetTag)
                )
                $mermaidUpdated = $true
            }
        }

        $zhDone = ([string][char]0x5df2) + ([string][char]0x5b8c) + ([string][char]0x6210)
        $progressUpdated = $false
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -match ($zhDone + '\s*`?\d+%`?')) {
                $lines[$i] = [regex]::Replace($lines[$i], ($zhDone + '\s*`?\d+%`?'), ($zhDone + ' `' + $doneWeight + '%`'))
                $progressUpdated = $true
                break
            }
            if ($lines[$i] -match '(?i)Progress\s*:\s*`?\d+%`?') {
                $lines[$i] = [regex]::Replace($lines[$i], '(?i)Progress\s*:\s*`?\d+%`?', ('Progress: `' + $doneWeight + '%`'))
                $progressUpdated = $true
                break
            }
        }

        if (-not [string]::IsNullOrWhiteSpace($LedgerNote)) {
            $outList = New-Object 'Collections.Generic.List[string]'
            $ledgerIdx = -1
            for ($i = 0; $i -lt $lines.Count; $i++) {
                if ($lines[$i] -match 'Progress Ledger') { $ledgerIdx = $i; break }
            }
            if ($ledgerIdx -ge 0) {
                $insertAt = $ledgerIdx + 1
                $replacedNone = $false
                while ($insertAt -lt $lines.Count -and $lines[$insertAt] -match '^\s{2,}-\s+') {
                    if ($lines[$insertAt] -match '^\s{2,}-\s*`?\(none yet\)`?\s*$') {
                        $lines[$insertAt] = '  - ' + $LedgerNote.Trim()
                        $replacedNone = $true
                        break
                    }
                    $insertAt++
                }
                for ($i = 0; $i -lt $lines.Count; $i++) {
                    if (-not $replacedNone -and $i -eq $insertAt) {
                        $outList.Add('  - ' + $LedgerNote.Trim())
                    }
                    $outList.Add($lines[$i])
                }
                if (-not $replacedNone -and $insertAt -eq $lines.Count) {
                    $outList.Add('  - ' + $LedgerNote.Trim())
                }
                $lines = $outList.ToArray()
            }
        }

        $updated = ($lines -join "`n")
        if (-not $updated.EndsWith("`n")) { $updated += "`n" }
        Write-Utf8 $boardPath $updated
        Emit-Json @{
            ok = $true
            action = 'sync-board'
            changeId = $ChangeId
            wpId = $wpNorm
            status = $Status
            progressPercent = $doneWeight
            weightSum = $weightSum
            mermaidUpdated = $mermaidUpdated
            progressUpdated = $progressUpdated
        } 0
    }

    if ($Action -ceq 'checkpoint') {
        if (-not (Test-ValidChangeId $ChangeId)) { throw 'Valid -ChangeId is required for checkpoint' }
        Assert-NoLineBreak $Trigger 'Trigger'
        Assert-NoLineBreak $TurnId 'TurnId'
        Assert-NoLineBreak $Scope 'Scope'
        if (-not (Test-ValidCheckpointTrigger $Trigger)) {
            throw "Invalid -Trigger '$Trigger'; must be 'user_pause' or 'host_hard_limit: <non-empty signal>'"
        }
        $anchorMode = if (-not [string]::IsNullOrWhiteSpace($WpId)) { 'wp' } else { 'finish' }
        if (-not (Test-AnchorExists $ChangeId $anchorMode)) {
            throw "No active anchor for change-id '$ChangeId' (mode=$anchorMode)"
        }
        $targetRel = if (-not [string]::IsNullOrWhiteSpace($WpId)) {
            if ($WpId -notmatch '^WP-\d+$') { throw "Invalid -WpId: $WpId" }
            '.ai/relay/' + $ChangeId + '/' + $WpId.ToLowerInvariant() + '.md'
        } else {
            '.ai/relay/' + $ChangeId + '/finish.md'
        }
        $targetPath = Safe-Path $root $targetRel
        $stamp = [DateTimeOffset]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ', [Globalization.CultureInfo]::InvariantCulture)
        $blockLines = New-Object 'Collections.Generic.List[string]'
        $blockLines.Add('## Checkpoint')
        $blockLines.Add("- **At**: $stamp")
        $blockLines.Add("- **Trigger**: $($Trigger.Trim())")
        if (-not [string]::IsNullOrWhiteSpace($TurnId)) { $blockLines.Add("- **turn_id**: $($TurnId.Trim())") }
        if (-not [string]::IsNullOrWhiteSpace($Scope)) { $blockLines.Add("- **Scope**: $($Scope.Trim())") }
        $blockLines.Add("- **Done**: $(if ([string]::IsNullOrWhiteSpace($Done)) { 'none' } else { $Done.Trim() })")
        $blockLines.Add("- **Remaining**: $(if ([string]::IsNullOrWhiteSpace($Remaining)) { 'see board/OpenSpec' } else { $Remaining.Trim() })")
        $blockLines.Add("- **Traps / Next**: $(if ([string]::IsNullOrWhiteSpace($NextStep)) { 'resume current target' } else { $NextStep.Trim() })")

        $serializedBlock = (($blockLines -join "`n") -replace "`r`n", "`n" -replace "`r", "`n")
        $actualLines = @($serializedBlock -split "`n").Count
        if ($actualLines -gt 15) { throw "Checkpoint exceeds 15-line cap ($actualLines lines)" }

        $existing = if (Test-Path -LiteralPath $targetPath -PathType Leaf) {
            ((Read-Utf8 $targetPath) -replace "`r`n", "`n" -replace "`r", "`n").TrimEnd("`n") + "`n`n"
        } else { '' }
        Write-Utf8 $targetPath ($existing + $serializedBlock + "`n")
        Emit-Json @{
            ok = $true
            action = 'checkpoint'
            changeId = $ChangeId
            target = $targetRel
            trigger = $Trigger.Trim()
            atUtc = $stamp
            lines = $actualLines
        } 0
    }

    if ($Action -ceq 'validate-card') {
        $text = $CardText
        if ([string]::IsNullOrWhiteSpace($text)) {
            $text = [Console]::In.ReadToEnd()
        }
        $parsed = Parse-EngRelayCard $text
        if (-not $parsed.ok) {
            Emit-Json @{ ok = $false; action = 'validate-card'; errors = @($parsed.errors) } 1
        }
        Emit-Json @{ ok = $true; action = 'validate-card'; lines = 5; options = [int]$parsed.optionsCount; isWait = [bool]$parsed.isWait } 0
    }

    if ($Action -ceq 'check-exit') {
        if (-not (Test-ValidChangeId $ChangeId)) { throw 'Valid -ChangeId is required for check-exit' }
        if (-not [string]::IsNullOrWhiteSpace($WpId) -and $WpId -notmatch '^WP-\d+$') {
            throw "Invalid -WpId: $WpId"
        }
        $assessment = Get-EngRelayExitAssessment `
            -Root $root `
            -ChangeId $ChangeId `
            -WpId $WpId `
            -UserPaused ([bool]$UserPaused) `
            -HardLimitSignal $HardLimitSignal `
            -LocalBlocker $LocalBlocker `
            -UserRequestedRestartWait ([bool]$UserRequestedRestartWait) `
            -ProbeResultsPath $ProbeResultsPath `
            -CardText $CardText
        $json = $assessment | ConvertTo-Json -Depth 6 -Compress
        [Console]::Out.WriteLine($json)
        [Console]::Out.Flush()
        exit 0
    }
} catch {
    Emit-Json @{ ok = $false; action = $Action; error = $_.Exception.Message } 1
}
