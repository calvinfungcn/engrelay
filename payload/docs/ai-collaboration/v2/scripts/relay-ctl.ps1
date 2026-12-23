[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('resolve', 'sync-board', 'checkpoint', 'validate-card')]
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
    [string]$CardText = ''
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

function Split-MarkdownTableRow([string]$Line) {
    $cells = New-Object 'Collections.Generic.List[string]'
    $sb = New-Object Text.StringBuilder
    $inTicks = $false
    $tickLen = 0
    $i = 0
    $len = $Line.Length
    while ($i -lt $len) {
        $ch = $Line[$i]
        if ($ch -eq '\' -and -not $inTicks -and ($i + 1) -lt $len -and $Line[$i + 1] -eq '|') {
            $null = $sb.Append('\|')
            $i += 2
            continue
        }
        if ($ch -eq '`') {
            $run = 0
            while (($i + $run) -lt $len -and $Line[$i + $run] -eq '`') { $run++ }
            if (-not $inTicks) {
                $inTicks = $true
                $tickLen = $run
            } elseif ($run -eq $tickLen) {
                $inTicks = $false
                $tickLen = 0
            }
            $null = $sb.Append($Line.Substring($i, $run))
            $i += $run
            continue
        }
        if ($ch -eq '|' -and -not $inTicks) {
            $cells.Add($sb.ToString())
            $null = $sb.Clear()
            $i++
            continue
        }
        $null = $sb.Append($ch)
        $i++
    }
    $cells.Add($sb.ToString())
    return $cells.ToArray()
}

function Test-ValidCardCommand([string]$RawCommand) {
    $cmd = $RawCommand.Trim()
    if ($cmd.Length -ge 2 -and $cmd[0] -eq '`' -and $cmd[$cmd.Length - 1] -eq '`') {
        $cmd = $cmd.Substring(1, $cmd.Length - 2).Trim()
    }
    if ([string]::IsNullOrWhiteSpace($cmd)) { return @{ ok = $false; isWait = $false; error = 'Command is empty' } }
    if ($cmd -ceq 'none') { return @{ ok = $true; isWait = $false; error = '' } }
    if ($cmd -match '^Wait(?:\s*:.*)?$') { return @{ ok = $true; isWait = $true; error = '' } }
    $m = [regex]::Match($cmd, '^(plan|finish)\s+(\S+)(?:\s+scope:\s+(.+))?$')
    if ($m.Success) {
        if ($m.Groups[1].Value -ceq 'plan' -and -not [string]::IsNullOrEmpty($m.Groups[3].Value)) {
            return @{ ok = $false; isWait = $false; error = 'plan command does not accept scope:' }
        }
        if (-not (Test-ValidChangeId $m.Groups[2].Value)) {
            return @{ ok = $false; isWait = $false; error = "Invalid change-id in Command: $($m.Groups[2].Value)" }
        }
        return @{ ok = $true; isWait = $false; error = '' }
    }
    $mWp = [regex]::Match($cmd, '^(do|review)\s+(\S+)\s+(WP-\d+)$')
    if ($mWp.Success) {
        if (-not (Test-ValidChangeId $mWp.Groups[2].Value)) {
            return @{ ok = $false; isWait = $false; error = "Invalid change-id in Command: $($mWp.Groups[2].Value)" }
        }
        return @{ ok = $true; isWait = $false; error = '' }
    }
    $mChg = [regex]::Match($cmd, '^(review|fix)\s+(proposal|change)\s+(\S+)$')
    if ($mChg.Success) {
        if (-not (Test-ValidChangeId $mChg.Groups[3].Value)) {
            return @{ ok = $false; isWait = $false; error = "Invalid change-id in Command: $($mChg.Groups[3].Value)" }
        }
        return @{ ok = $true; isWait = $false; error = '' }
    }
    $mTriage = [regex]::Match($cmd, '^triage\s+(\S+)(?:\s+target:\s+(proposal|change|WP-\d+))?$')
    if ($mTriage.Success) {
        if (-not (Test-ValidChangeId $mTriage.Groups[1].Value)) {
            return @{ ok = $false; isWait = $false; error = "Invalid change-id in Command: $($mTriage.Groups[1].Value)" }
        }
        return @{ ok = $true; isWait = $false; error = '' }
    }
    return @{ ok = $false; isWait = $false; error = "Unsupported Command syntax: $cmd" }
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
        $norm = ($text -replace "`r`n", "`n" -replace "`r", "`n").Trim()
        $allLines = @($norm -split "`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' -and $_ -notmatch '^#{1,3}\s+Next\s+Step' })
        $options = New-Object 'Collections.Generic.List[string]'
        $cardLines = New-Object 'Collections.Generic.List[string]'
        $seenBody = $false
        foreach ($ln in $allLines) {
            if (-not $seenBody -and $ln -match '^[1-3]\.\s+\S+') {
                $options.Add($ln)
            } else {
                $seenBody = $true
                $cardLines.Add($ln)
            }
        }
        $required = @('Primary', 'Command', 'Axes', 'Gate', 'Alternate')
        $errors = New-Object 'Collections.Generic.List[string]'
        $cmdIsWait = $false
        if ($cardLines.Count -ne 5) {
            $errors.Add("Expected exactly 5 body lines, got $($cardLines.Count)")
        } else {
            for ($i = 0; $i -lt 5; $i++) {
                $key = $required[$i]
                $m = [regex]::Match($cardLines[$i], ('^(?:-\s*)?(?:\*\*)?' + $key + '(?:\*\*)?\s*:\s*(.+)$'))
                if (-not $m.Success -or [string]::IsNullOrWhiteSpace($m.Groups[1].Value)) {
                    $errors.Add("Line $($i + 1) must be '${key}: <non-empty value>'")
                } elseif ($key -ceq 'Command') {
                    $cmdCheck = Test-ValidCardCommand $m.Groups[1].Value
                    $cmdIsWait = [bool]$cmdCheck.isWait
                    if (-not $cmdCheck.ok) { $errors.Add($cmdCheck.error) }
                }
            }
            if ($cmdIsWait) {
                if ($options.Count -lt 1 -or $options.Count -gt 3) {
                    $errors.Add("Command: Wait requires 1-3 numbered options before the card (got $($options.Count))")
                }
            } elseif ($options.Count -gt 0) {
                $errors.Add("Non-Wait card must not carry leading numbered options (got $($options.Count))")
            }
        }
        if ($errors.Count -gt 0) {
            Emit-Json @{ ok = $false; action = 'validate-card'; errors = @($errors) } 1
        }
        Emit-Json @{ ok = $true; action = 'validate-card'; lines = 5; options = $options.Count; isWait = $cmdIsWait } 0
    }
} catch {
    Emit-Json @{ ok = $false; action = $Action; error = $_.Exception.Message } 1
}
