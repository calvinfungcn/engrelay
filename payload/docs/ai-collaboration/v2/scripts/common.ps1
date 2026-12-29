# EngRelay v2 shared PowerShell helpers (PS 5.1 / PS 7, zero external dependencies).
# Dot-sourced by doctor.ps1, stop-hook.ps1, and relay-ctl.ps1.

$script:EngRelayUtf8Strict = New-Object Text.UTF8Encoding($false, $true)

function Test-EngRelayChangeId([string]$Id) {
    if ([string]::IsNullOrWhiteSpace($Id)) { return $false }
    if ($Id.Contains('..')) { return $false }
    return ($Id -match '^[A-Za-z0-9][A-Za-z0-9._-]*$')
}

function Read-EngRelayUtf8([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    $hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191
    if ($hasBom) { return $script:EngRelayUtf8Strict.GetString($bytes, 3, $bytes.Length - 3) }
    return $script:EngRelayUtf8Strict.GetString($bytes)
}

function Get-EngRelaySha256([byte[]]$Bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($sha.ComputeHash($Bytes))).Replace('-', '').ToLowerInvariant() }
    finally { $sha.Dispose() }
}

function Test-EngRelayNoReparse([string]$Path, [string]$Root) {
    $full = [IO.Path]::GetFullPath($Path).TrimEnd('\', '/')
    $rootFull = [IO.Path]::GetFullPath($Root).TrimEnd('\', '/')
    if ($full -cne $rootFull -and -not $full.StartsWith($rootFull + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        return $false
    }
    $cursor = $full
    while (-not [string]::IsNullOrEmpty($cursor)) {
        if (Test-Path -LiteralPath $cursor) {
            try {
                if (((Get-Item -LiteralPath $cursor -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                    return $false
                }
            } catch {
                return $false
            }
        }
        $parent = Split-Path -Parent $cursor
        if ([string]::IsNullOrEmpty($parent) -or $parent -ceq $cursor) { break }
        $cursor = $parent
    }
    return $true
}

function Resolve-EngRelaySafePath([string]$Base, [string]$Relative, [string]$ErrorPrefix = 'Unsafe path') {
    if ([string]::IsNullOrWhiteSpace($Base)) { throw "${ErrorPrefix}: empty base path" }
    $baseFull = [IO.Path]::GetFullPath($Base).TrimEnd('\', '/')
    if ([string]::IsNullOrWhiteSpace($Relative) -or $Relative -match '[:\\]' -or
        $Relative.StartsWith('/') -or $Relative -match '(^|/)\.\.?(/|$)') {
        throw "${ErrorPrefix}: $Relative"
    }
    $full = [IO.Path]::GetFullPath((Join-Path $baseFull $Relative))
    if (-not $full.StartsWith($baseFull + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        throw "${ErrorPrefix} escaped root: $Relative"
    }
    $cursor = $full
    while ($cursor) {
        if ((Test-Path -LiteralPath $cursor) -and
            ((Get-Item -LiteralPath $cursor -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Reparse point not allowed: $cursor"
        }
        $parent = Split-Path -Parent $cursor
        if ([string]::IsNullOrEmpty($parent) -or $parent -eq $cursor) { break }
        $cursor = $parent
    }
    return $full
}

function Test-EngRelayCheckpointTriggerValue([string]$RawTrigger) {
    if ([string]::IsNullOrWhiteSpace($RawTrigger)) { return $false }
    $candidate = $RawTrigger.Trim()
    if ($candidate.Length -ge 2) {
        $first = $candidate[0]
        $last = $candidate[$candidate.Length - 1]
        if (($first -eq '`' -and $last -eq '`') -or ($first -eq '"' -and $last -eq '"') -or ($first -eq "'" -and $last -eq "'")) {
            $candidate = $candidate.Substring(1, $candidate.Length - 2).Trim()
        }
    }
    if ([string]::IsNullOrWhiteSpace($candidate)) { return $false }

    $mPause = [regex]::Match($candidate, '(?i)^user_pause(?:\s*[:|]\s*(.*))?$')
    if ($mPause.Success) {
        $detail = if ($mPause.Groups.Count -ge 2) { $mPause.Groups[1].Value.Trim() } else { '' }
        if ($detail -match '^<[^>]+>$') { return $false }
        return $true
    }

    $mLimit = [regex]::Match($candidate, '(?i)^host_hard_limit\s*[:|]\s*(.+)$')
    if ($mLimit.Success) {
        $signal = $mLimit.Groups[1].Value.Trim()
        if ($signal.Length -ge 2) {
            $sFirst = $signal[0]
            $sLast = $signal[$signal.Length - 1]
            if (($sFirst -eq '`' -and $sLast -eq '`') -or ($sFirst -eq '"' -and $sLast -eq '"') -or ($sFirst -eq "'" -and $sLast -eq "'")) {
                $signal = $signal.Substring(1, $signal.Length - 2).Trim()
            }
        }
        if ([string]::IsNullOrWhiteSpace($signal)) { return $false }
        if ($signal -match '^<[^>]+>$') { return $false }
        if ($signal.ToLowerInvariant() -in @('none', 'n/a', 'na', 'tbd', 'todo', '-', 'null', 'empty')) { return $false }
        return $true
    }

    return $false
}

function Get-EngRelayProp([object]$Obj, [string]$Name, [object]$Default = $null) {
    if ($null -eq $Obj) { return $Default }
    if ($Obj -is [Collections.IDictionary]) {
        if ($Obj.Contains($Name)) { return $Obj[$Name] }
        return $Default
    }
    $prop = $Obj.PSObject.Properties[$Name]
    if ($null -eq $prop) { return $Default }
    return $prop.Value
}

function Split-EngRelayMarkdownTableRow([string]$Line) {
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

function Test-EngRelayCardCommand([string]$RawCommand) {
    $cmd = if ($null -eq $RawCommand) { '' } else { $RawCommand.Trim() }
    if ($cmd.Length -ge 2) {
        $first = $cmd[0]
        $last = $cmd[$cmd.Length - 1]
        if (($first -eq '`' -and $last -eq '`') -or ($first -eq '"' -and $last -eq '"') -or ($first -eq "'" -and $last -eq "'")) {
            $cmd = $cmd.Substring(1, $cmd.Length - 2).Trim()
        }
    }
    $cmd = [regex]::Replace($cmd, '^[\$/]engrelay\s+', '', 'IgnoreCase').Trim()
    if ([string]::IsNullOrWhiteSpace($cmd)) {
        return [pscustomobject]@{ ok = $false; isWait = $false; error = 'Command is empty'; cleanCommand = '' }
    }
    if ($cmd -ceq 'none') {
        return [pscustomobject]@{ ok = $true; isWait = $false; error = ''; cleanCommand = $cmd }
    }
    if ($cmd -match '^Wait(?:\s*:.*)?$') {
        return [pscustomobject]@{ ok = $true; isWait = $true; error = ''; cleanCommand = $cmd }
    }
    $m = [regex]::Match($cmd, '^(plan|finish)\s+(\S+)(?:\s+scope:\s+(.+))?$')
    if ($m.Success) {
        if ($m.Groups[1].Value -ceq 'plan' -and -not [string]::IsNullOrEmpty($m.Groups[3].Value)) {
            return [pscustomobject]@{ ok = $false; isWait = $false; error = 'plan command does not accept scope:'; cleanCommand = $cmd }
        }
        if (-not (Test-EngRelayChangeId $m.Groups[2].Value)) {
            return [pscustomobject]@{ ok = $false; isWait = $false; error = "Invalid change-id in Command: $($m.Groups[2].Value)"; cleanCommand = $cmd }
        }
        return [pscustomobject]@{ ok = $true; isWait = $false; error = ''; cleanCommand = $cmd }
    }
    $mWp = [regex]::Match($cmd, '^(do|review)\s+(\S+)\s+(WP-\d+)$')
    if ($mWp.Success) {
        if (-not (Test-EngRelayChangeId $mWp.Groups[2].Value)) {
            return [pscustomobject]@{ ok = $false; isWait = $false; error = "Invalid change-id in Command: $($mWp.Groups[2].Value)"; cleanCommand = $cmd }
        }
        return [pscustomobject]@{ ok = $true; isWait = $false; error = ''; cleanCommand = $cmd }
    }
    $mChg = [regex]::Match($cmd, '^(review|fix)\s+(proposal|change)\s+(\S+)$')
    if ($mChg.Success) {
        if (-not (Test-EngRelayChangeId $mChg.Groups[3].Value)) {
            return [pscustomobject]@{ ok = $false; isWait = $false; error = "Invalid change-id in Command: $($mChg.Groups[3].Value)"; cleanCommand = $cmd }
        }
        return [pscustomobject]@{ ok = $true; isWait = $false; error = ''; cleanCommand = $cmd }
    }
    $mTriage = [regex]::Match($cmd, '^triage\s+(\S+)(?:\s+target:\s+(proposal|change|WP-\d+))?$')
    if ($mTriage.Success) {
        if (-not (Test-EngRelayChangeId $mTriage.Groups[1].Value)) {
            return [pscustomobject]@{ ok = $false; isWait = $false; error = "Invalid change-id in Command: $($mTriage.Groups[1].Value)"; cleanCommand = $cmd }
        }
        return [pscustomobject]@{ ok = $true; isWait = $false; error = ''; cleanCommand = $cmd }
    }
    return [pscustomobject]@{ ok = $false; isWait = $false; error = "Unsupported Command syntax: $cmd"; cleanCommand = $cmd }
}

function Parse-EngRelayCard([string]$Text) {
    $norm = if ($null -eq $Text) { '' } else { ($Text -replace "`r`n", "`n" -replace "`r", "`n").Trim() }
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
    $fields = [ordered]@{}
    $cmdIsWait = $false
    $cmdText = ''
    if ($cardLines.Count -ne 5) {
        $errors.Add("Expected exactly 5 body lines, got $($cardLines.Count)")
    } else {
        for ($i = 0; $i -lt 5; $i++) {
            $key = $required[$i]
            $m = [regex]::Match($cardLines[$i], ('^(?:-\s*)?(?:\*\*)?' + $key + '(?:\*\*)?\s*:\s*(.+)$'))
            if (-not $m.Success -or [string]::IsNullOrWhiteSpace($m.Groups[1].Value)) {
                $errors.Add("Line $($i + 1) must be '${key}: <non-empty value>'")
            } else {
                $val = $m.Groups[1].Value.Trim()
                $fields[$key] = $val
                if ($key -ceq 'Command') {
                    $cmdCheck = Test-EngRelayCardCommand $val
                    $cmdIsWait = [bool]$cmdCheck.isWait
                    $cmdText = [string]$cmdCheck.cleanCommand
                    if (-not $cmdCheck.ok) { $errors.Add([string]$cmdCheck.error) }
                }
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
    return [pscustomobject]@{
        ok = ($errors.Count -eq 0)
        hasCard = ($cardLines.Count -eq 5 -and $errors.Count -eq 0)
        isWait = $cmdIsWait
        commandText = $cmdText
        optionsCount = $options.Count
        fields = [pscustomobject]$fields
        errors = @($errors.ToArray())
    }
}

function Test-EngRelayReplyWaitHasOptions([string]$AssistantText, [object]$CardMeta = $null) {
    if ($null -eq $CardMeta) {
        $CardMeta = Get-EngRelayFinalCardCommandAndGate $AssistantText
    }
    if ($null -eq $CardMeta -or -not $CardMeta.hasCommand -or $CardMeta.commandIndex -le 0) { return $false }
    $cleanCmd = ([string]$CardMeta.commandRaw).Trim('`', '"', "'").Trim()
    $cleanCmd = [regex]::Replace($cleanCmd, '^[\$/]engrelay[ \t]+', '', 'IgnoreCase').Trim()
    if ($cleanCmd -notmatch '^Wait(?:\s|:|$)') { return $false }
    $lines = [string[]]$CardMeta.lines
    $fenced = [bool[]]$CardMeta.fenced
    $cmdIdx = [int]$CardMeta.commandIndex
    $anchorIdx = $cmdIdx
    if ($cmdIdx -ge 1 -and (-not $fenced[$cmdIdx - 1]) -and $lines[$cmdIdx - 1] -match '(?i)^[ \t]*(?:-[ \t]*)?(?:\*\*)?Primary(?:\*\*)?[ \t]*:') {
        $anchorIdx = $cmdIdx - 1
    }
    $optCount = 0
    $seenOption = $false
    for ($j = $anchorIdx - 1; $j -ge 0; $j--) {
        if ($fenced[$j]) { break }
        $t = $lines[$j].Trim()
        if ($t -eq '' -or $t -match '^#{1,3}[ \t]+Next[ \t]+Step') {
            if ($seenOption -and $t -eq '') { break }
            continue
        }
        if ($t -match '^[1-3]\.[ \t]+\S+') {
            $optCount++
            $seenOption = $true
            continue
        }
        break
    }
    return ($optCount -ge 1 -and $optCount -le 3)
}

function Test-EngRelayInjectedContextEvent([object]$Ev, [string]$Text) {
    $trimmed = if ($null -eq $Text) { '' } else { $Text.Trim() }
    if ($trimmed -match '(?is)^<turn_aborted\b[\s\S]*</turn_aborted>$') {
        return [pscustomobject]@{ isInjected = $true; isAbort = $true; kind = 'turn_aborted' }
    }
    if ([string]::IsNullOrEmpty($trimmed)) {
        return [pscustomobject]@{ isInjected = $false; isAbort = $false; kind = '' }
    }
    $evType = [string](Get-EngRelayProp $Ev 'type' '')
    $payload = Get-EngRelayProp $Ev 'payload' $null
    $payloadType = [string](Get-EngRelayProp $payload 'type' '')
    $payloadRole = [string](Get-EngRelayProp $payload 'role' '')
    $topRole = [string](Get-EngRelayProp $Ev 'role' '')
    # Trusted explicit user-message events are never classified as host injections.
    if ($evType -ceq 'USER_INPUT' -or $payloadType -ceq 'user_message' -or $payloadType -ceq 'USER_INPUT') {
        return [pscustomobject]@{ isInjected = $false; isAbort = $false; kind = '' }
    }
    # Host-injected context envelopes carried inside response_item/message(role=user).
    $isResponseUserMsg = ($evType -ceq 'response_item' -and $payloadRole -ceq 'user') -or ($evType -ceq 'user' -and $topRole -ceq 'user')
    if ($isResponseUserMsg -or ($evType -ceq 'response_item' -and $payloadType -ceq 'message' -and $payloadRole -ceq 'user')) {
        if ($trimmed -match '(?is)^<(skill|environment_context|INSTRUCTIONS|user_instructions|permissions\s+instructions|collaboration_mode|AGENTS\.md)\b[\s\S]*</(?:skill|environment_context|INSTRUCTIONS|user_instructions|permissions\s+instructions|collaboration_mode|AGENTS\.md)>$') {
            return [pscustomobject]@{ isInjected = $true; isAbort = $false; kind = $Matches[1].ToLowerInvariant() }
        }
        if ($trimmed -match '(?is)^#\s+AGENTS\.md\s+instructions\b[\s\S]*<INSTRUCTIONS>[\s\S]*</INSTRUCTIONS>$') {
            return [pscustomobject]@{ isInjected = $true; isAbort = $false; kind = 'agents_instructions' }
        }
    }
    return [pscustomobject]@{ isInjected = $false; isAbort = $false; kind = '' }
}

function Get-EngRelayTurnMarkerId([object]$Ev) {
    foreach ($key in @('turn_id', 'turnId')) {
        $v = [string](Get-EngRelayProp $Ev $key '')
        if (-not [string]::IsNullOrWhiteSpace($v)) { return $v.Trim() }
    }
    $payload = Get-EngRelayProp $Ev 'payload' $null
    if ($null -ne $payload) {
        foreach ($key in @('turn_id', 'turnId')) {
            $v = [string](Get-EngRelayProp $payload $key '')
            if (-not [string]::IsNullOrWhiteSpace($v)) { return $v.Trim() }
        }
    }
    return ''
}

function Test-EngRelayIsTaskStartedEvent([object]$Ev) {
    if ($null -eq $Ev) { return $false }
    $t = [string](Get-EngRelayProp $Ev 'type' '')
    $payload = Get-EngRelayProp $Ev 'payload' $null
    $pt = [string](Get-EngRelayProp $payload 'type' '')
    return (($t -ceq 'event_msg' -and $pt -ceq 'task_started') -or $t -ceq 'task_started')
}

function Resolve-EngRelayTurnContext {
    param(
        [object[]]$Events,
        [string]$PayloadTurnId = '',
        [string]$InlineUserText = '',
        [string]$InlineAssistantText = '',
        [scriptblock]$GetText,
        [scriptblock]$GetTimestampUtc,
        [scriptblock]$IsUserEvent,
        [scriptblock]$IsAssistantEvent
    )
    $all = @($Events)
    $hasTurnMarkers = $false
    $segments = New-Object 'Collections.Generic.List[object]'
    $currentSeg = $null
    $curMarkerId = ''

    for ($idx = 0; $idx -lt $all.Count; $idx++) {
        $ev = $all[$idx]
        $isStart = Test-EngRelayIsTaskStartedEvent $ev
        $evTurnId = Get-EngRelayTurnMarkerId $ev
        if ($isStart -or -not [string]::IsNullOrWhiteSpace($evTurnId)) {
            $hasTurnMarkers = $true
        }
        if ($isStart) {
            $curMarkerId = $evTurnId
            $currentSeg = [pscustomobject]@{ turnId = $curMarkerId; events = (New-Object 'Collections.Generic.List[object]') }
            $segments.Add($currentSeg)
            $currentSeg.events.Add($ev)
            continue
        }
        if (-not [string]::IsNullOrWhiteSpace($evTurnId) -and $null -ne $currentSeg -and
            -not [string]::IsNullOrWhiteSpace($currentSeg.turnId) -and $evTurnId -cne $currentSeg.turnId) {
            $curMarkerId = $evTurnId
            $currentSeg = [pscustomobject]@{ turnId = $curMarkerId; events = (New-Object 'Collections.Generic.List[object]') }
            $segments.Add($currentSeg)
        } elseif (-not [string]::IsNullOrWhiteSpace($evTurnId) -and $null -eq $currentSeg) {
            $curMarkerId = $evTurnId
            $currentSeg = [pscustomobject]@{ turnId = $curMarkerId; events = (New-Object 'Collections.Generic.List[object]') }
            $segments.Add($currentSeg)
        } elseif ($null -eq $currentSeg) {
            $currentSeg = [pscustomobject]@{ turnId = ''; events = (New-Object 'Collections.Generic.List[object]') }
            $segments.Add($currentSeg)
        }
        if (-not [string]::IsNullOrWhiteSpace($evTurnId) -and [string]::IsNullOrWhiteSpace($currentSeg.turnId)) {
            $currentSeg.turnId = $evTurnId
        }
        $currentSeg.events.Add($ev)
    }

    $activeEvents = $all
    $resolvedTurnId = if ($null -eq $PayloadTurnId) { '' } else { $PayloadTurnId.Trim() }
    $matchedTurnSegment = $false
    if ($hasTurnMarkers -and $segments.Count -gt 0) {
        if (-not [string]::IsNullOrWhiteSpace($resolvedTurnId)) {
            $matched = $null
            for ($s = $segments.Count - 1; $s -ge 0; $s--) {
                if ($segments[$s].turnId -ceq $resolvedTurnId) {
                    $matched = $segments[$s]
                    break
                }
            }
            if ($null -eq $matched) {
                return [pscustomobject]@{
                    status = 'turn_mismatch'
                    userText = ''
                    userSource = 'none'
                    assistantText = $InlineAssistantText
                    turnId = $resolvedTurnId
                    turnStartUtc = $null
                    turnEvents = @()
                    injectedSkipped = 0
                }
            }
            $activeEvents = @($matched.events.ToArray())
            $matchedTurnSegment = $true
        } else {
            $lastSeg = $segments[$segments.Count - 1]
            $activeEvents = @($lastSeg.events.ToArray())
            $matchedTurnSegment = $true
            if (-not [string]::IsNullOrWhiteSpace($lastSeg.turnId)) {
                $resolvedTurnId = $lastSeg.turnId
            }
        }
    }

    $injectedSkipped = 0
    $realUserIndices = New-Object 'Collections.Generic.List[int]'
    $turnStartUtc = $null
    for ($i = 0; $i -lt $activeEvents.Count; $i++) {
        $ev = $activeEvents[$i]
        $evTxt = [string](& $GetText $ev)
        $inj = Test-EngRelayInjectedContextEvent $ev $evTxt
        if ($inj.isAbort) {
            return [pscustomobject]@{
                status = 'turn_aborted'
                userText = ''
                userSource = 'none'
                assistantText = $InlineAssistantText
                turnId = $resolvedTurnId
                turnStartUtc = $turnStartUtc
                turnEvents = @()
                injectedSkipped = $injectedSkipped
            }
        }
        if ((Test-EngRelayIsTaskStartedEvent $ev) -and $null -eq $turnStartUtc) {
            $turnStartUtc = & $GetTimestampUtc $ev
        }
        if (& $IsUserEvent $ev) {
            if ($inj.isInjected) {
                $injectedSkipped++
                continue
            }
            $realUserIndices.Add($i)
        }
    }

    $selectedUserText = $InlineUserText
    $userSource = if (-not [string]::IsNullOrWhiteSpace($InlineUserText)) { 'inline' } else { 'none' }
    $selectedAssistantText = $InlineAssistantText
    $turnEvents = @()

    if ($realUserIndices.Count -gt 0) {
        $lastRealIdx = $realUserIndices[$realUserIndices.Count - 1]
        $transcriptUserText = [string](& $GetText $activeEvents[$lastRealIdx])
        # Transcript latest real user event overrides stale inline user_prompt within the current turn (B2 fix).
        if (-not [string]::IsNullOrWhiteSpace($transcriptUserText)) {
            if ([string]::IsNullOrWhiteSpace($InlineUserText)) {
                $selectedUserText = $transcriptUserText
                $userSource = 'transcript_current_turn'
            } elseif ($transcriptUserText.Trim() -cne $InlineUserText.Trim()) {
                $selectedUserText = $transcriptUserText
                $userSource = 'transcript_override'
            } else {
                $selectedUserText = $InlineUserText
                $userSource = 'inline_and_transcript'
            }
        }
        if ([string]::IsNullOrWhiteSpace($resolvedTurnId)) {
            $resolvedTurnId = Get-EngRelayTurnMarkerId $activeEvents[$lastRealIdx]
        }
        if ($null -eq $turnStartUtc) {
            $turnStartUtc = & $GetTimestampUtc $activeEvents[$lastRealIdx]
        }
        if ([string]::IsNullOrWhiteSpace($selectedAssistantText)) {
            for ($j = $activeEvents.Count - 1; $j -gt $lastRealIdx; $j--) {
                if (& $IsAssistantEvent $activeEvents[$j]) {
                    $candidate = [string](& $GetText $activeEvents[$j])
                    if (-not [string]::IsNullOrWhiteSpace($candidate)) {
                        $selectedAssistantText = $candidate
                        break
                    }
                }
            }
        }
        if ($lastRealIdx + 1 -le $activeEvents.Count - 1) {
            $turnEvents = @($activeEvents[($lastRealIdx + 1)..($activeEvents.Count - 1)])
        }
    } elseif ($injectedSkipped -gt 0) {
        return [pscustomobject]@{
            status = 'only_injected_user_events'
            userText = ''
            userSource = 'none'
            assistantText = $InlineAssistantText
            turnId = $resolvedTurnId
            turnStartUtc = $turnStartUtc
            turnEvents = @()
            injectedSkipped = $injectedSkipped
        }
    } elseif ($matchedTurnSegment -and -not [string]::IsNullOrWhiteSpace($PayloadTurnId)) {
        return [pscustomobject]@{
            status = 'no_turn_user_input'
            userText = ''
            userSource = 'none'
            assistantText = $InlineAssistantText
            turnId = $resolvedTurnId
            turnStartUtc = $turnStartUtc
            turnEvents = @()
            injectedSkipped = $injectedSkipped
        }
    }

    return [pscustomobject]@{
        status = 'ok'
        userText = $selectedUserText
        userSource = $userSource
        assistantText = $selectedAssistantText
        turnId = $resolvedTurnId
        turnStartUtc = $turnStartUtc
        turnEvents = @($turnEvents)
        injectedSkipped = $injectedSkipped
    }
}

function Expand-EngRelayTaskIds([string]$RawText) {
    $ids = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    if ([string]::IsNullOrWhiteSpace($RawText)) { return @() }
    # Expand ranges like 1.1-1.4 or 1.1..1.4 (ASCII hyphen or en/em dash)
    foreach ($rm in [regex]::Matches($RawText, '\b(\d+)\.(\d+)\s*[-\u2013\u2014]\s*(?:\1\.)?(\d+)\b')) {
        $major = $rm.Groups[1].Value
        $start = [int]$rm.Groups[2].Value
        $end = [int]$rm.Groups[3].Value
        if ($end -ge $start -and ($end - $start) -le 50) {
            for ($n = $start; $n -le $end; $n++) { $null = $ids.Add("$major.$n") }
        }
    }
    foreach ($sm in [regex]::Matches($RawText, '\b(\d+\.\d+[A-Za-z]?)\b')) {
        $null = $ids.Add($sm.Groups[1].Value)
    }
    $arr = New-Object 'string[]' $ids.Count
    $ids.CopyTo($arr)
    [Array]::Sort($arr, [StringComparer]::Ordinal)
    return $arr
}

function Get-EngRelayBoardSummary([string]$Root, [string]$ChangeId) {
    $empty = [pscustomobject]@{
        exists = $false
        wps = @()
        unfinishedWps = @()
        soleUnfinishedWp = $null
        doneWeight = 0
        weightSum = 0
    }
    if (-not (Test-EngRelayChangeId $ChangeId)) { return $empty }
    try { $boardPath = Resolve-EngRelaySafePath $Root ('.ai/relay/' + $ChangeId + '/board.md') 'Unsafe board path' }
    catch { return $empty }
    if (-not (Test-Path -LiteralPath $boardPath -PathType Leaf)) { return $empty }
    $raw = (Read-EngRelayUtf8 $boardPath) -replace "`r`n", "`n" -replace "`r", "`n"
    $lines = [string[]]($raw -split "`n")
    $zhWeight = ([string][char]0x5360) + ([string][char]0x6bd4)
    $zhStatus = ([string][char]0x72b6) + ([string][char]0x6001)
    $zhRisk = ([string][char]0x98ce) + ([string][char]0x9669)
    $zhReview = ([string][char]0x5ba1) + ([string][char]0x67e5) + ([string][char]0x8981) + ([string][char]0x6c42)
    $zhNone = [string][char]0x65e0
    $zhNoneSelfClose = $zhNone + [string][char]0xff08 + [string][char]0x81ea + [string][char]0x6d4b + [string][char]0x5173 + [string][char]0x95ed + [string][char]0xff09
    $weightCol = -1; $statusCol = -1; $riskCol = -1; $openSpecCol = -1; $reviewCol = -1
    $wps = New-Object 'Collections.Generic.List[object]'
    $wpMap = @{}
    $weightSum = 0; $doneWeight = 0

    foreach ($line in $lines) {
        if ($weightCol -lt 0 -and $line -match '^\|\s*WP\s*\|') {
            $hCols = Split-EngRelayMarkdownTableRow $line
            for ($c = 0; $c -lt $hCols.Count; $c++) {
                $hdr = $hCols[$c].Trim()
                if ($hdr -match '^(?i)Weight$' -or $hdr -ceq $zhWeight) { $weightCol = $c }
                if ($hdr -match '^(?i)Status$' -or $hdr -ceq $zhStatus) { $statusCol = $c }
                if ($hdr -match '^(?i)Risk$' -or $hdr -ceq $zhRisk) { $riskCol = $c }
                if ($hdr -match '^(?i)OpenSpec$') { $openSpecCol = $c }
                if ($hdr -match '^(?i)(?:Review(?:\s+Gate|\s+Requirement)?|Gate)$' -or $hdr -ceq $zhReview) { $reviewCol = $c }
            }
            continue
        }
        if ($line -match '^\|\s*(WP-\d+)\s*\|') {
            $wpId = $Matches[1].ToUpperInvariant()
            $cols = Split-EngRelayMarkdownTableRow $line
            $w = 0
            if ($weightCol -ge 0 -and $cols.Count -gt $weightCol) {
                $wRaw = $cols[$weightCol].Trim().Trim('`')
                if ($wRaw -match '^(\d+)%$') { $w = [int]$Matches[1] }
            }
            $weightSum += $w
            $stRaw = if ($statusCol -ge 0 -and $cols.Count -gt $statusCol) { $cols[$statusCol].Trim() } else { '' }
            $status = if ($stRaw -match '\[x\]\s*done') { 'done' }
                elseif ($stRaw -match '\[~\]\s*blocked') { 'blocked' }
                elseif ($stRaw -match '\[~\]\s*in_progress') { 'in_progress' }
                else { 'todo' }
            if ($status -ceq 'done') { $doneWeight += $w }
            $risk = if ($riskCol -ge 0 -and $cols.Count -gt $riskCol) { $cols[$riskCol].Trim().Trim('`').ToUpperInvariant() } else { 'S' }
            if ($risk -cnotin @('S', 'M', 'H')) { $risk = 'H' }
            $explicitReview = $false
            if ($reviewCol -ge 0 -and $cols.Count -gt $reviewCol) {
                $revCell = $cols[$reviewCol].Trim().Trim('`').Trim()
                $revLow = $revCell.ToLowerInvariant()
                $isEmptyRev = ([string]::IsNullOrWhiteSpace($revCell) -or
                    $revLow -in @('-', 'none') -or
                    $revCell -ceq $zhNone -or
                    $revCell -ceq $zhNoneSelfClose)
                $explicitReview = (-not $isEmptyRev)
            }
            $mapped = @()
            if ($openSpecCol -ge 0 -and $cols.Count -gt $openSpecCol) {
                $mapped = @(Expand-EngRelayTaskIds $cols[$openSpecCol])
            }
            $wpObj = [pscustomobject]@{
                wpId = $wpId
                risk = $risk
                explicitReview = [bool]$explicitReview
                status = $status
                weight = $w
                mappedTaskIds = @($mapped)
            }
            $wps.Add($wpObj)
            $wpMap[$wpId] = $wpObj
        }
    }

    # Also parse per-WP Shape: lines for boards that map OpenSpec tasks in WP sections.
    $activeWp = ''
    foreach ($line in $lines) {
        if ($line -match '^#{2,3}\s+(WP-\d+)\b') {
            $activeWp = $Matches[1].ToUpperInvariant()
            continue
        }
        if ($activeWp -and $wpMap.ContainsKey($activeWp) -and $line -match '^\s*-\s*\*\*Shape\*\*\s*:\s*(.+)$') {
            $shapeIds = @(Expand-EngRelayTaskIds $Matches[1])
            if ($shapeIds.Count -gt 0) {
                $merged = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
                foreach ($id in @($wpMap[$activeWp].mappedTaskIds)) { $null = $merged.Add([string]$id) }
                foreach ($id in $shapeIds) { $null = $merged.Add([string]$id) }
                $arr = New-Object 'string[]' $merged.Count
                $merged.CopyTo($arr)
                [Array]::Sort($arr, [StringComparer]::Ordinal)
                $wpMap[$activeWp].mappedTaskIds = $arr
            }
        }
    }

    $unfinished = @($wps | Where-Object { $_.status -cne 'done' })
    $sole = if ($unfinished.Count -eq 1) { $unfinished[0] } else { $null }
    return [pscustomobject]@{
        exists = $true
        wps = @($wps.ToArray())
        unfinishedWps = @($unfinished)
        soleUnfinishedWp = $sole
        doneWeight = $doneWeight
        weightSum = $weightSum
    }
}

function Get-EngRelayOpenSpecTasks([string]$Root, [string]$ChangeId) {
    $empty = [pscustomobject]@{ exists = $false; uncheckedIds = @(); checkedIds = @(); allIds = @() }
    if (-not (Test-EngRelayChangeId $ChangeId)) { return $empty }
    try { $tasksPath = Resolve-EngRelaySafePath $Root ('openspec/changes/' + $ChangeId + '/tasks.md') 'Unsafe tasks path' }
    catch { return $empty }
    if (-not (Test-Path -LiteralPath $tasksPath -PathType Leaf)) { return $empty }
    $raw = (Read-EngRelayUtf8 $tasksPath) -replace "`r`n", "`n" -replace "`r", "`n"
    $unchecked = New-Object 'Collections.Generic.List[string]'
    $checked = New-Object 'Collections.Generic.List[string]'
    $all = New-Object 'Collections.Generic.List[string]'
    foreach ($line in ($raw -split "`n")) {
        $m = [regex]::Match($line, '^\s*-\s*\[([ xX~-])\]\s+(\d+\.\d+[A-Za-z]?)\b')
        if ($m.Success) {
            $id = $m.Groups[2].Value
            $mark = $m.Groups[1].Value
            $all.Add($id)
            if ($mark -ieq 'x') { $checked.Add($id) } else { $unchecked.Add($id) }
        }
    }
    return [pscustomobject]@{
        exists = $true
        uncheckedIds = @($unchecked.ToArray())
        checkedIds = @($checked.ToArray())
        allIds = @($all.ToArray())
    }
}

function Get-EngRelayFinalCardCommandAndGate([string]$AssistantText) {
    $empty = [pscustomobject]@{
        lines = @()
        fenced = @()
        hasExplicitBlockStatus = $false
        hasCommand = $false
        commandRaw = ''
        commandIndex = -1
        gateValue = ''
    }
    if ([string]::IsNullOrWhiteSpace($AssistantText)) { return $empty }
    $norm = $AssistantText -replace "`r`n", "`n" -replace "`r", "`n"
    $lines = [string[]]($norm -split "`n")
    $fenced = New-Object 'bool[]' $lines.Count
    $fenceChar = ''
    $fenceLen = 0
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($fenceChar -eq '') {
            if ($lines[$i] -match '^[ \t]*(`{3,}[^`]*|~{3,}.*)$') {
                $mOpen = [regex]::Match($lines[$i], '^[ \t]*(`{3,}|~{3,})')
                $fenceChar = [string]$mOpen.Groups[1].Value[0]
                $fenceLen = $mOpen.Groups[1].Value.Length
                $fenced[$i] = $true
                continue
            }
            $fenced[$i] = $false
        } else {
            $fenced[$i] = $true
            if ($lines[$i] -match ('^[ \t]*' + [regex]::Escape($fenceChar) + '{' + $fenceLen + ',}[ \t]*$')) {
                $fenceChar = ''
                $fenceLen = 0
            }
        }
    }
    $hasBlockOrContext = $false
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($fenced[$i]) { continue }
        $ln = $lines[$i]
        if ($ln -match '(?i)^[ \t]*(?:-[ \t]*)?(?:\*\*)?(?:Exit[ \t]+status|Status)(?:\*\*)?[ \t]*:[ \t]*`?(?:BLOCKED|NEEDS_CONTEXT)`?\b' -or
            $ln -match '(?i)^[ \t]*(?:BLOCKED|NEEDS_CONTEXT)[ \t]*:') {
            $hasBlockOrContext = $true
            break
        }
    }
    $cmdIdx = -1
    $cmdRaw = ''
    for ($i = $lines.Count - 1; $i -ge 0; $i--) {
        if ($fenced[$i]) { continue }
        $mCmd = [regex]::Match($lines[$i], '(?i)^[ \t]*(?:-[ \t]*)?(?:\*\*)?Command(?:\*\*)?[ \t]*:[ \t]*(.*)$')
        if ($mCmd.Success) {
            $cmdIdx = $i
            $cmdRaw = $mCmd.Groups[1].Value.Trim()
            break
        }
    }
    if ($cmdIdx -lt 0) {
        return [pscustomobject]@{
            lines = $lines
            fenced = $fenced
            hasExplicitBlockStatus = $hasBlockOrContext
            hasCommand = $false
            commandRaw = ''
            commandIndex = -1
            gateValue = ''
        }
    }
    $gateVal = ''
    for ($j = $cmdIdx + 1; $j -lt $lines.Count; $j++) {
        if ($fenced[$j]) { break }
        $ln = $lines[$j]
        $mGate = [regex]::Match($ln, '(?i)^[ \t]*(?:-[ \t]*)?(?:\*\*)?Gate(?:\*\*)?[ \t]*:[ \t]*(.*)$')
        if ($mGate.Success) {
            $gateVal = $mGate.Groups[1].Value.Trim()
            continue
        }
        if ($ln -match '(?i)^[ \t]*(?:-[ \t]*)?(?:\*\*)?Axes(?:\*\*)?[ \t]*:') { continue }
        if ($ln -match '(?i)^[ \t]*(?:-[ \t]*)?(?:\*\*)?Alternate(?:\*\*)?[ \t]*:') { break }
        break
    }
    return [pscustomobject]@{
        lines = $lines
        fenced = $fenced
        hasExplicitBlockStatus = $hasBlockOrContext
        hasCommand = $true
        commandRaw = $cmdRaw
        commandIndex = $cmdIdx
        gateValue = $gateVal
    }
}

function Get-EngRelayFinalCardGate([string]$AssistantText) {
    return (Get-EngRelayFinalCardCommandAndGate $AssistantText).gateValue
}

function Test-EngRelaySameSoleScopeLoop([object]$UserSpec, [object]$CmdSpec, [string]$Root, [string]$AssistantText = '') {
    if ($null -eq $UserSpec -or $null -eq $CmdSpec) { return $false }
    if ($CmdSpec.changeId -cne $UserSpec.changeId) { return $false }
    if ($CmdSpec.mode -ceq $UserSpec.mode -and $CmdSpec.targetOrScope -ceq $UserSpec.targetOrScope) {
        return $true
    }
    # Refined B3: only treat do <id> <WP-XX> <-> unscoped finish <id> as a rename loop
    # when board.md proves <WP-XX> is the sole remaining unfinished (todo/in_progress) WP.
    $isDoToFinish = ($UserSpec.mode -ceq 'do' -and $CmdSpec.mode -ceq 'finish' -and [string]::IsNullOrEmpty($CmdSpec.targetOrScope))
    $isFinishToDo = ($UserSpec.mode -ceq 'finish' -and [string]::IsNullOrEmpty($UserSpec.targetOrScope) -and $CmdSpec.mode -ceq 'do')
    if ($isDoToFinish -or $isFinishToDo) {
        $wpId = if ($isDoToFinish) { $UserSpec.targetOrScope } else { $CmdSpec.targetOrScope }
        if ($wpId -notmatch '^WP-\d+$') { return $false }
        $board = Get-EngRelayBoardSummary $Root $UserSpec.changeId
        if ($board.exists -and $null -ne $board.soleUnfinishedWp -and
            $board.soleUnfinishedWp.wpId -ceq $wpId -and
            $board.soleUnfinishedWp.status -in @('todo', 'in_progress')) {
            if ($isDoToFinish -and -not [string]::IsNullOrWhiteSpace($AssistantText)) {
                $gateVal = Get-EngRelayFinalCardGate $AssistantText
                if (-not [string]::IsNullOrWhiteSpace($gateVal)) {
                    $mReopen = [regex]::Match($gateVal, '(?i)^`?Reopen-on-Edit[ \t]*[:|][ \t]*(WP-\d+)(?!\w)')
                    if ($mReopen.Success) {
                        $reopenWp = $mReopen.Groups[1].Value.ToUpperInvariant()
                        $isDoneUpstream = @($board.wps | Where-Object { $_.status -ceq 'done' -and $_.wpId -cne $wpId -and $_.wpId -ceq $reopenWp }).Count -gt 0
                        if ($isDoneUpstream) { return $false }
                    }
                }
            }
            return $true
        }
    }
    return $false
}

function Get-EngRelayExitAssessment {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$ChangeId,
        [string]$WpId = '',
        [bool]$UserPaused = $false,
        [string]$HardLimitSignal = '',
        [string]$LocalBlocker = '',
        [bool]$UserRequestedRestartWait = $false,
        [string]$ProbeResultsPath = '',
        [string]$CardText = ''
    )
    $board = Get-EngRelayBoardSummary $Root $ChangeId
    $tasks = Get-EngRelayOpenSpecTasks $Root $ChangeId
    $wpNorm = if ([string]::IsNullOrWhiteSpace($WpId)) { '' } else { $WpId.Trim().ToUpperInvariant() }
    $wpEntry = $null
    if ($board.exists -and $wpNorm) {
        $wpEntry = @($board.wps | Where-Object { $_.wpId -ceq $wpNorm }) | Select-Object -First 1
    } elseif ($board.exists -and $null -ne $board.soleUnfinishedWp) {
        $wpEntry = $board.soleUnfinishedWp
    }

    $cardInfo = $null
    $sameScopeLoop = $false
    if (-not [string]::IsNullOrWhiteSpace($CardText)) {
        $cardInfo = Parse-EngRelayCard $CardText
        if ($cardInfo.hasCard) {
            $userMode = if ($wpNorm) { 'do' } else { 'finish' }
            $userSpec = [pscustomobject]@{ mode = $userMode; changeId = $ChangeId; targetOrScope = $wpNorm }
            $cmdText = [string]$cardInfo.commandText
            $mCmd = [regex]::Match($cmdText, '^(do|finish)(?:\s+([A-Za-z0-9][A-Za-z0-9._-]*))?(?:\s+(WP-\d+)|\s+scope:\s+(.+))?$', 'IgnoreCase')
            if ($mCmd.Success) {
                $cMode = $mCmd.Groups[1].Value.ToLowerInvariant()
                $cId = if ($mCmd.Groups[2].Success) { $mCmd.Groups[2].Value } else { $ChangeId }
                $cTarget = if ($mCmd.Groups[3].Success) { $mCmd.Groups[3].Value.ToUpperInvariant() }
                    elseif ($mCmd.Groups[4].Success) { [regex]::Replace($mCmd.Groups[4].Value.Trim(), '\s+', ' ') }
                    else { '' }
                $cmdSpec = [pscustomobject]@{ mode = $cMode; changeId = $cId; targetOrScope = $cTarget }
                $sameScopeLoop = Test-EngRelaySameSoleScopeLoop $userSpec $cmdSpec $Root $CardText
            }
        }
    }

    $evidenceSources = New-Object 'Collections.Generic.List[string]'
    if ($board.exists) { $evidenceSources.Add(".ai/relay/$ChangeId/board.md") }
    if ($tasks.exists) { $evidenceSources.Add("openspec/changes/$ChangeId/tasks.md") }

    # Priority 1: Explicit user pause or verifiable hard-limit signal.
    if ($UserPaused -or (-not [string]::IsNullOrWhiteSpace($HardLimitSignal) -and (Test-EngRelayCheckpointTriggerValue "host_hard_limit: $HardLimitSignal"))) {
        $reason = if ($UserPaused) { 'user_pause' } else { 'host_hard_limit' }
        return [pscustomobject]@{
            ok = $true; action = 'check-exit'; changeId = $ChangeId; wpId = $wpNorm
            decision = 'allow_checkpoint'; recommendedAction = 'checkpoint'; reason = $reason
            remainingTaskIds = @(); firstGap = ''; evidenceSources = @($evidenceSources.ToArray())
            cardValid = if ($null -ne $cardInfo) { [bool]$cardInfo.ok } else { $null }
            cardErrors = if ($null -ne $cardInfo) { @($cardInfo.errors) } else { @() }
            sameScopeLoop = $sameScopeLoop
        }
    }

    # Priority 2: Real local blocker (requires Wait with 1-3 options).
    if (-not [string]::IsNullOrWhiteSpace($LocalBlocker)) {
        return [pscustomobject]@{
            ok = $true; action = 'check-exit'; changeId = $ChangeId; wpId = $wpNorm
            decision = 'allow_wait_blocked'; recommendedAction = 'wait'; reason = 'local_blocker'
            remainingTaskIds = @(); firstGap = $LocalBlocker.Trim(); evidenceSources = @($evidenceSources.ToArray())
            cardValid = if ($null -ne $cardInfo) { [bool]$cardInfo.ok } else { $null }
            cardErrors = if ($null -ne $cardInfo) { @($cardInfo.errors) } else { @() }
            sameScopeLoop = $sameScopeLoop
        }
    }

    # Load optional probe results JSON.
    $probeByTask = @{}
    $probeGaps = New-Object 'Collections.Generic.List[string]'
    $hasProbes = $false
    if (-not [string]::IsNullOrWhiteSpace($ProbeResultsPath)) {
        $probeFull = [IO.Path]::GetFullPath($ProbeResultsPath)
        $cursor = $probeFull
        while (-not [string]::IsNullOrEmpty($cursor)) {
            if ((Test-Path -LiteralPath $cursor) -and
                ((Get-Item -LiteralPath $cursor -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                throw "Reparse point not allowed: $cursor"
            }
            $parent = Split-Path -Parent $cursor
            if ([string]::IsNullOrEmpty($parent) -or $parent -ceq $cursor) { break }
            $cursor = $parent
        }
        if (-not (Test-Path -LiteralPath $probeFull -PathType Leaf)) {
            throw "Probe results file not found: $ProbeResultsPath"
        }
        $probeDoc = (Read-EngRelayUtf8 $probeFull) | ConvertFrom-Json
        $checksProp = Get-EngRelayProp $probeDoc 'checks' $null
        if ($null -eq $checksProp) { throw 'Probe results JSON must contain a checks array' }
        $hasProbes = $true
        $evidenceSources.Add((Split-Path -Leaf $probeFull))
        foreach ($chk in @($checksProp)) {
            $tid = [string](Get-EngRelayProp $chk 'taskId' '')
            if ([string]::IsNullOrWhiteSpace($tid)) { continue }
            $probeByTask[$tid] = $chk
        }
    }

    if (-not $board.exists -and -not $tasks.exists -and -not $hasProbes) {
        return [pscustomobject]@{
            ok = $true; action = 'check-exit'; changeId = $ChangeId; wpId = $wpNorm
            decision = 'unknown'; recommendedAction = 'inspect'; reason = 'insufficient_evidence'
            remainingTaskIds = @(); firstGap = 'No board.md, tasks.md, or probe results found'
            evidenceSources = @()
            cardValid = if ($null -ne $cardInfo) { [bool]$cardInfo.ok } else { $null }
            cardErrors = if ($null -ne $cardInfo) { @($cardInfo.errors) } else { @() }
            sameScopeLoop = $sameScopeLoop
        }
    }

    # Evaluate candidate task IDs (WP mapped tasks if WP provided; otherwise merge unfinished WP mapped tasks + all tasks.md entries + probes).
    $candidateIds = New-Object 'Collections.Generic.List[string]'
    if ($wpNorm) {
        if ($null -ne $wpEntry -and @($wpEntry.mappedTaskIds).Count -gt 0) {
            foreach ($id in @($wpEntry.mappedTaskIds)) {
                if (-not $candidateIds.Contains([string]$id)) { $candidateIds.Add([string]$id) }
            }
        } elseif ($tasks.exists) {
            foreach ($id in @($tasks.allIds)) {
                if (-not $candidateIds.Contains([string]$id)) { $candidateIds.Add([string]$id) }
            }
        }
    } else {
        if ($board.exists) {
            foreach ($w in @($board.unfinishedWps)) {
                foreach ($id in @($w.mappedTaskIds)) {
                    if (-not $candidateIds.Contains([string]$id)) { $candidateIds.Add([string]$id) }
                }
            }
        }
        if ($tasks.exists) {
            foreach ($id in @($tasks.allIds)) {
                if (-not $candidateIds.Contains([string]$id)) { $candidateIds.Add([string]$id) }
            }
        }
    }
    foreach ($tid in @($probeByTask.Keys | Sort-Object)) {
        if (-not $candidateIds.Contains([string]$tid)) { $candidateIds.Add([string]$tid) }
    }

    if ($candidateIds.Count -eq 0) {
        return [pscustomobject]@{
            ok = $true; action = 'check-exit'; changeId = $ChangeId; wpId = $wpNorm
            decision = 'unknown'; recommendedAction = 'inspect'; reason = 'insufficient_evidence'
            remainingTaskIds = @(); firstGap = 'No mapped task IDs, tasks.md entries, or probe results found'
            evidenceSources = @($evidenceSources.ToArray())
            cardValid = if ($null -ne $cardInfo) { [bool]$cardInfo.ok } else { $null }
            cardErrors = if ($null -ne $cardInfo) { @($cardInfo.errors) } else { @() }
            sameScopeLoop = $sameScopeLoop
        }
    }

    $remaining = New-Object 'Collections.Generic.List[string]'
    $unverified = New-Object 'Collections.Generic.List[string]'
    $firstGap = ''
    $firstUnverifiedGap = ''
    foreach ($tid in $candidateIds) {
        $probe = if ($probeByTask.ContainsKey($tid)) { $probeByTask[$tid] } else { $null }
        if ($null -ne $probe) {
            $st = ([string](Get-EngRelayProp $probe 'status' 'unknown')).ToLowerInvariant()
            $inDig = [string](Get-EngRelayProp $probe 'inputDigest' '')
            $expDig = [string](Get-EngRelayProp $probe 'expectedInputDigest' '')
            if ($st -cne 'pass') {
                $remaining.Add($tid)
                if (-not $firstGap) {
                    $evRef = [string](Get-EngRelayProp $probe 'evidenceRef' '')
                    $firstGap = if ($evRef) { "task $tid probe status=$st ($evRef)" } else { "task $tid probe status=$st" }
                }
                continue
            }
            if ([string]::IsNullOrWhiteSpace($inDig) -or [string]::IsNullOrWhiteSpace($expDig)) {
                $remaining.Add($tid)
                if (-not $firstGap) { $firstGap = "task $tid probe missing inputDigest or expectedInputDigest" }
                continue
            }
            if ($inDig -cne $expDig) {
                $remaining.Add($tid)
                if (-not $firstGap) { $firstGap = "task $tid probe evidence is stale (inputDigest mismatch)" }
                continue
            }
            # Probe passed with non-empty matching digest: do not mark as remaining local gap.
            continue
        }
        if ($tasks.exists -and $tasks.uncheckedIds -contains $tid) {
            $remaining.Add($tid)
            if (-not $firstGap) { $firstGap = "task $tid unchecked in tasks.md with no passing probe" }
        } elseif ($tasks.exists -and $tasks.checkedIds -contains $tid) {
            continue
        } else {
            $unverified.Add($tid)
            if (-not $firstUnverifiedGap) { $firstUnverifiedGap = "task $tid has no tasks.md evidence or probe result" }
        }
    }

    # Priority 3: Local executable work still remains.
    if ($remaining.Count -gt 0) {
        return [pscustomobject]@{
            ok = $true; action = 'check-exit'; changeId = $ChangeId; wpId = $wpNorm
            decision = 'continue_local'; recommendedAction = 'continue_local'; reason = 'remaining_local_acceptance'
            remainingTaskIds = @($remaining.ToArray()); firstGap = $firstGap
            evidenceSources = @($evidenceSources.ToArray())
            cardValid = if ($null -ne $cardInfo) { [bool]$cardInfo.ok } else { $null }
            cardErrors = if ($null -ne $cardInfo) { @($cardInfo.errors) } else { @() }
            sameScopeLoop = $sameScopeLoop
        }
    }

    # Mapped tasks lacking both tasks.md evidence and passing probe cannot be treated as closed.
    if ($unverified.Count -gt 0) {
        return [pscustomobject]@{
            ok = $true; action = 'check-exit'; changeId = $ChangeId; wpId = $wpNorm
            decision = 'unknown'; recommendedAction = 'inspect'; reason = 'insufficient_evidence'
            remainingTaskIds = @($unverified.ToArray()); firstGap = $firstUnverifiedGap
            evidenceSources = @($evidenceSources.ToArray())
            cardValid = if ($null -ne $cardInfo) { [bool]$cardInfo.ok } else { $null }
            cardErrors = if ($null -ne $cardInfo) { @($cardInfo.errors) } else { @() }
            sameScopeLoop = $sameScopeLoop
        }
    }

    # Priority 4: Local work complete and user requested a restart wait before final smoke.
    if ($UserRequestedRestartWait) {
        return [pscustomobject]@{
            ok = $true; action = 'check-exit'; changeId = $ChangeId; wpId = $wpNorm
            decision = 'allow_wait_restart'; recommendedAction = 'wait'; reason = 'user_requested_restart_wait'
            remainingTaskIds = @(); firstGap = ''; evidenceSources = @($evidenceSources.ToArray())
            cardValid = if ($null -ne $cardInfo) { [bool]$cardInfo.ok } else { $null }
            cardErrors = if ($null -ne $cardInfo) { @($cardInfo.errors) } else { @() }
            sameScopeLoop = $sameScopeLoop
        }
    }

    # Priority 5: Local acceptance satisfied; route by Risk gate & explicit review (no-board finish defaults to H floor).
    $effectiveRisk = 'H'
    $hasExplicitReview = $false
    if ($null -ne $wpEntry) {
        $effectiveRisk = [string]$wpEntry.risk
        $hasExplicitReview = [bool]$wpEntry.explicitReview
    } elseif ($board.exists) {
        $scopeWps = if (@($board.unfinishedWps).Count -gt 0) { @($board.unfinishedWps) } else { @($board.wps) }
        if ($scopeWps.Count -eq 0) {
            $effectiveRisk = 'H'
        } elseif (@($scopeWps | Where-Object { $_.risk -ceq 'H' }).Count -gt 0) {
            $effectiveRisk = 'H'
        } elseif (@($scopeWps | Where-Object { $_.risk -ceq 'M' }).Count -gt 0) {
            $effectiveRisk = 'M'
        } else {
            $effectiveRisk = 'S'
        }
        $hasExplicitReview = (@($scopeWps | Where-Object { $_.explicitReview }).Count -gt 0)
    } else {
        $effectiveRisk = 'H'
        $hasExplicitReview = $false
    }
    if ($effectiveRisk -in @('M', 'H') -or $hasExplicitReview) {
        $revReason = if ($effectiveRisk -in @('M', 'H')) { "local_satisfied_risk_$($effectiveRisk.ToLowerInvariant())" } else { 'local_satisfied_explicit_review' }
        return [pscustomobject]@{
            ok = $true; action = 'check-exit'; changeId = $ChangeId; wpId = $wpNorm
            decision = 'allow_review_handoff'; recommendedAction = 'review'; reason = $revReason
            remainingTaskIds = @(); firstGap = ''; evidenceSources = @($evidenceSources.ToArray())
            cardValid = if ($null -ne $cardInfo) { [bool]$cardInfo.ok } else { $null }
            cardErrors = if ($null -ne $cardInfo) { @($cardInfo.errors) } else { @() }
            sameScopeLoop = $sameScopeLoop
        }
    }
    return [pscustomobject]@{
        ok = $true; action = 'check-exit'; changeId = $ChangeId; wpId = $wpNorm
        decision = 'allow_close'; recommendedAction = 'close'; reason = 'local_satisfied_empty_gate'
        remainingTaskIds = @(); firstGap = ''; evidenceSources = @($evidenceSources.ToArray())
        cardValid = if ($null -ne $cardInfo) { [bool]$cardInfo.ok } else { $null }
        cardErrors = if ($null -ne $cardInfo) { @($cardInfo.errors) } else { @() }
        sameScopeLoop = $sameScopeLoop
    }
}
