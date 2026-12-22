[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('codex', 'agy', 'grok')]
    [string]$HostFormat,
    [string]$ProjectRoot = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false) } catch {}
try { [Console]::InputEncoding = New-Object Text.UTF8Encoding($false) } catch {}
$utf8Strict = New-Object Text.UTF8Encoding($false, $true)
$hostMode = $HostFormat.ToLowerInvariant()

function Emit-Allow {
    if ($hostMode -ceq 'agy') {
        [Console]::Out.WriteLine('{}')
        [Console]::Out.Flush()
    }
    exit 0
}

function Emit-Block([string]$Reason) {
    $decision = if ($hostMode -ceq 'agy') { 'continue' } else { 'block' }
    $payload = [ordered]@{
        decision = $decision
        reason = $Reason
    }
    $json = $payload | ConvertTo-Json -Compress
    [Console]::Out.WriteLine($json)
    [Console]::Out.Flush()
    exit 0
}

function Get-Prop([object]$Obj, [string]$Name, [object]$Default = $null) {
    if ($null -eq $Obj) { return $Default }
    if ($Obj -is [Collections.IDictionary]) {
        if ($Obj.Contains($Name)) { return $Obj[$Name] }
        return $Default
    }
    $prop = $Obj.PSObject.Properties[$Name]
    if ($null -eq $prop) { return $Default }
    return $prop.Value
}

function Test-Truthy([object]$Value) {
    if ($null -eq $Value) { return $false }
    if ($Value -is [bool]) { return $Value }
    if ($Value -is [string]) {
        $trimmed = $Value.Trim().ToLowerInvariant()
        return $trimmed -in @('true', '1', 'yes')
    }
    if ($Value -is [int] -or $Value -is [long]) { return $Value -ne 0 }
    return $false
}

function Assert-NoReparse([string]$Path, [string]$Root) {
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

function Read-Utf8Text([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    $hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191
    if ($hasBom) { return $utf8Strict.GetString($bytes, 3, $bytes.Length - 3) }
    return $utf8Strict.GetString($bytes)
}

function Parse-TimestampUtc([object]$Value) {
    if ($null -eq $Value) { return $null }
    if ($Value -is [datetime]) {
        $dt = [datetime]$Value
        if ($dt.Kind -eq [DateTimeKind]::Unspecified) {
            return [datetime]::SpecifyKind($dt, [DateTimeKind]::Utc)
        }
        return $dt.ToUniversalTime()
    }
    if ($Value -is [DateTimeOffset]) {
        return ([DateTimeOffset]$Value).UtcDateTime
    }
    if ($Value -is [double] -or $Value -is [int] -or $Value -is [long] -or $Value -is [decimal]) {
        $num = [double]$Value
        if ($num -gt 1000000000000) { return [DateTimeOffset]::FromUnixTimeMilliseconds([int64]$num).UtcDateTime }
        if ($num -gt 1000000000) { return [DateTimeOffset]::FromUnixTimeSeconds([int64]$num).UtcDateTime }
        return $null
    }
    $text = [string]$Value
    if ([string]::IsNullOrWhiteSpace($text)) { return $null }
    $text = $text.Trim()
    # Require explicit time-of-day (HH:MM) so date-only stamps like 2026-12-21 are never treated as midnight UTC.
    if ($text -notmatch '\d{4}-\d{2}-\d{2}[T\s]+\d{2}:\d{2}') { return $null }
    $dto = [DateTimeOffset]::MinValue
    $styles = [Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal
    if ([DateTimeOffset]::TryParse($text, [Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$dto)) {
        return $dto.UtcDateTime
    }
    return $null
}

function Extract-TextFromField([object]$Value) {
    if ($null -eq $Value) { return '' }
    if ($Value -is [string]) { return $Value }
    if ($Value -is [System.Array] -or $Value -is [Collections.IList]) {
        $parts = New-Object 'Collections.Generic.List[string]'
        foreach ($item in $Value) {
            if ($item -is [string]) {
                $parts.Add($item)
            } else {
                $itemType = [string](Get-Prop $item 'type' '')
                if ($itemType -in @('', 'text', 'input_text', 'output_text')) {
                    $t = Get-Prop $item 'text' $null
                    if ($null -eq $t) { $t = Get-Prop $item 'content' $null }
                    if ($t -is [string] -and -not [string]::IsNullOrEmpty($t)) { $parts.Add($t) }
                }
            }
        }
        return ($parts -join "`n")
    }
    $nested = Get-Prop $Value 'text' $null
    if ($nested -is [string]) { return $nested }
    $nestedContent = Get-Prop $Value 'content' $null
    if ($null -ne $nestedContent) { return (Extract-TextFromField $nestedContent) }
    return ''
}

function Resolve-ProjectRoot([object]$Payload) {
    if (-not [string]::IsNullOrWhiteSpace($ProjectRoot)) {
        $candidate = [IO.Path]::GetFullPath($ProjectRoot).TrimEnd('\', '/')
        if (Test-Path -LiteralPath $candidate -PathType Container) { return $candidate }
    }
    if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
        $scriptFull = [IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\', '/')
        $normalized = $scriptFull.Replace('\', '/')
        if ($normalized -match '/docs/engrelay/scripts$' -and $normalized -notmatch '/payload/docs/ai-collaboration/v2/scripts$') {
            $parent = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $scriptFull))
            if (-not [string]::IsNullOrWhiteSpace($parent) -and (Test-Path -LiteralPath $parent -PathType Container)) {
                return [IO.Path]::GetFullPath($parent).TrimEnd('\', '/')
            }
        }
    }
    foreach ($key in @('workspaceRoot', 'workspace_root', 'project_root', 'projectRoot', 'cwd')) {
        $val = [string](Get-Prop $Payload $key '')
        if (-not [string]::IsNullOrWhiteSpace($val) -and (Test-Path -LiteralPath $val -PathType Container)) {
            $resolved = [IO.Path]::GetFullPath($val).TrimEnd('\', '/')
            if ($hostMode -ceq 'agy' -and (Split-Path -Leaf $resolved) -ceq '.agents') {
                $parent = Split-Path -Parent $resolved
                if (-not [string]::IsNullOrWhiteSpace($parent) -and (Test-Path -LiteralPath $parent -PathType Container)) {
                    return $parent
                }
            }
            return $resolved
        }
    }
    foreach ($envKey in @('GROK_PROJECT_DIR', 'GROK_CWD')) {
        $envVal = [Environment]::GetEnvironmentVariable($envKey)
        if (-not [string]::IsNullOrWhiteSpace($envVal) -and (Test-Path -LiteralPath $envVal -PathType Container)) {
            return [IO.Path]::GetFullPath($envVal).TrimEnd('\', '/')
        }
    }
    return [IO.Path]::GetFullPath((Get-Location).Path).TrimEnd('\', '/')
}

function Read-CurrentPointer([string]$Root) {
    $currentPath = Join-Path $Root '.ai\relay\CURRENT'
    if (-not (Assert-NoReparse $currentPath $Root)) { return $null }
    if (-not (Test-Path -LiteralPath $currentPath -PathType Leaf)) { return $null }
    try {
        $text = ((Read-Utf8Text $currentPath) -replace "`r`n", "`n" -replace "`r", "`n").Trim()
        if ([string]::IsNullOrWhiteSpace($text) -or $text.Contains("`n") -or $text.Contains('..') -or
            $text -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') {
            return $null
        }
        return $text
    } catch {
        return $null
    }
}

function Normalize-Scope([string]$RawScope) {
    if ([string]::IsNullOrWhiteSpace($RawScope)) { return '' }
    return ([regex]::Replace($RawScope.Trim(), '\s+', ' '))
}

function Test-ValidChangeId([string]$Id) {
    if ([string]::IsNullOrWhiteSpace($Id)) { return $false }
    if ($Id.Contains('..')) { return $false }
    return ($Id -match '^[A-Za-z0-9][A-Za-z0-9._-]*$')
}

function Parse-CommandSpec([string]$ModeToken, [string]$RestText, [string]$Root) {
    $mode = $ModeToken.ToLowerInvariant()
    $rest = if ($null -eq $RestText) { '' } else { $RestText.Trim() }
    # Trim to first line so trailing multiline user notes do not leak into target/scope.
    $firstLine = ($rest -split "\r?\n", 2)[0].Trim()
    # Strip surrounding markdown code ticks if present.
    $firstLine = $firstLine.Trim('`', '"', "'").Trim()
    $current = $null

    if ($mode -ceq 'do') {
        # Match: do <change-id> <WP-XX> [trailing notes]
        $mTwo = [regex]::Match($firstLine, '^([A-Za-z0-9][A-Za-z0-9._-]*)\s+(WP-\d+)(?=\s|$|[,.;:!?)])', 'IgnoreCase')
        if ($mTwo.Success -and (Test-ValidChangeId $mTwo.Groups[1].Value)) {
            $cid = $mTwo.Groups[1].Value
            $wp = $mTwo.Groups[2].Value.ToUpperInvariant()
            return [pscustomobject]@{ mode = 'do'; changeId = $cid; targetOrScope = $wp }
        }
        # Match: do <WP-XX> [trailing notes]
        $mOne = [regex]::Match($firstLine, '^(WP-\d+)(?=\s|$|[,.;:!?)])', 'IgnoreCase')
        if ($mOne.Success) {
            $current = Read-CurrentPointer $Root
            if (-not $current) { return $null }
            return [pscustomobject]@{ mode = 'do'; changeId = $current; targetOrScope = $mOne.Groups[1].Value.ToUpperInvariant() }
        }
        return $null
    }

    if ($mode -ceq 'finish') {
        # Match: finish scope: <selector>
        $mScopeOnly = [regex]::Match($firstLine, '^scope:\s*(.+)$', 'IgnoreCase')
        if ($mScopeOnly.Success) {
            $current = Read-CurrentPointer $Root
            if (-not $current) { return $null }
            $scope = Normalize-Scope $mScopeOnly.Groups[1].Value
            return [pscustomobject]@{ mode = 'finish'; changeId = $current; targetOrScope = $scope }
        }
        # Match: finish <change-id> scope: <selector>
        $mIdScope = [regex]::Match($firstLine, '^([A-Za-z0-9][A-Za-z0-9._-]*)\s+scope:\s*(.+)$', 'IgnoreCase')
        if ($mIdScope.Success -and (Test-ValidChangeId $mIdScope.Groups[1].Value)) {
            $scope = Normalize-Scope $mIdScope.Groups[2].Value
            return [pscustomobject]@{ mode = 'finish'; changeId = $mIdScope.Groups[1].Value; targetOrScope = $scope }
        }
        # Match: finish <change-id> [trailing notes]
        $mId = [regex]::Match($firstLine, '^([A-Za-z0-9][A-Za-z0-9._-]*)(?=\s|$|[,.;:!?)])')
        if ($mId.Success -and (Test-ValidChangeId $mId.Groups[1].Value)) {
            return [pscustomobject]@{ mode = 'finish'; changeId = $mId.Groups[1].Value; targetOrScope = '' }
        }
        # Match: bare finish (rely on CURRENT)
        if ([string]::IsNullOrWhiteSpace($firstLine) -or $firstLine -match '^[^\w]') {
            $current = Read-CurrentPointer $Root
            if (-not $current) { return $null }
            return [pscustomobject]@{ mode = 'finish'; changeId = $current; targetOrScope = '' }
        }
        return $null
    }
    return $null
}

function Parse-ExplicitUserCommand([string]$UserText, [string]$Root) {
    if ([string]::IsNullOrWhiteSpace($UserText)) { return $null }
    $norm = ($UserText -replace "`r`n", "`n" -replace "`r", "`n")
    # Restrict activation to an actual leading invocation (rejecting questions, quotes, and fenced examples).
    $m = [regex]::Match($norm, '^\s*[\$/]engrelay[ \t]+([A-Za-z]+)(?:[ \t]+([^\n]*))?(?:\n|$)', 'IgnoreCase')
    if (-not $m.Success) { return $null }
    $mode = $m.Groups[1].Value.ToLowerInvariant()
    if ($mode -notin @('do', 'finish')) { return $null }
    $rest = if ($m.Groups.Count -ge 3) { $m.Groups[2].Value } else { '' }
    return (Parse-CommandSpec $mode $rest $Root)
}

function Read-TranscriptEvents([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path) -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return $null
    }
    $text = Read-Utf8Text $Path
    if ([string]::IsNullOrWhiteSpace($text)) { return $null }
    $trimmed = $text.Trim()
    if ($trimmed.StartsWith('[')) {
        try {
            $arr = $trimmed | ConvertFrom-Json
            return @($arr)
        } catch {
            return $null
        }
    }
    if ($trimmed.StartsWith('{')) {
        $lines = @($trimmed -split "\r?\n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
        if ($lines.Count -eq 1) {
            try {
                $obj = $lines[0] | ConvertFrom-Json
                foreach ($containerKey in @('events', 'messages', 'steps')) {
                    $list = Get-Prop $obj $containerKey $null
                    if ($null -ne $list) { return @($list) }
                }
                return @($obj)
            } catch {
                return $null
            }
        }
        $events = New-Object 'Collections.Generic.List[object]'
        foreach ($line in $lines) {
            try {
                $ev = $line | ConvertFrom-Json
                $events.Add($ev)
            } catch {
                return $null
            }
        }
        return $events.ToArray()
    }
    return $null
}

function Test-IsUserEvent([object]$Ev) {
    if ($null -eq $Ev) { return $false }
    $t = [string](Get-Prop $Ev 'type' '')
    if ($t -ceq 'USER_INPUT' -or $t -ceq 'user' -or $t -ceq 'user_message') { return $true }
    $role = [string](Get-Prop $Ev 'role' '')
    if ($role -ceq 'user') { return $true }
    $payload = Get-Prop $Ev 'payload' $null
    if ($null -ne $payload) {
        $pt = [string](Get-Prop $payload 'type' '')
        $pr = [string](Get-Prop $payload 'role' '')
        if ($pt -ceq 'user_message' -or $pt -ceq 'USER_INPUT' -or $pr -ceq 'user') { return $true }
    }
    return $false
}

function Test-IsAssistantEvent([object]$Ev) {
    if ($null -eq $Ev) { return $false }
    $t = [string](Get-Prop $Ev 'type' '')
    if ($t -ceq 'PLANNER_RESPONSE' -or $t -ceq 'assistant' -or $t -ceq 'assistant_message') { return $true }
    $role = [string](Get-Prop $Ev 'role' '')
    if ($role -ceq 'assistant') { return $true }
    $payload = Get-Prop $Ev 'payload' $null
    if ($null -ne $payload) {
        $pt = [string](Get-Prop $payload 'type' '')
        $pr = [string](Get-Prop $payload 'role' '')
        if ($pt -ceq 'agent_message' -or $pt -ceq 'PLANNER_RESPONSE' -or $pr -ceq 'assistant') { return $true }
    }
    return $false
}

function Get-EventText([object]$Ev) {
    foreach ($key in @('content', 'text', 'message')) {
        $val = Get-Prop $Ev $key $null
        if ($null -ne $val) {
            $txt = Extract-TextFromField $val
            if (-not [string]::IsNullOrEmpty($txt)) { return $txt }
        }
    }
    $payload = Get-Prop $Ev 'payload' $null
    if ($null -ne $payload) {
        foreach ($key in @('content', 'text', 'message')) {
            $val = Get-Prop $payload $key $null
            if ($null -ne $val) {
                $txt = Extract-TextFromField $val
                if (-not [string]::IsNullOrEmpty($txt)) { return $txt }
            }
        }
    }
    return ''
}

function Get-EventTimestampUtc([object]$Ev) {
    foreach ($key in @('timestamp', 'created_at', 'createdAt', 'time', 'turn_started_at', 'turnStartTime')) {
        $ts = Parse-TimestampUtc (Get-Prop $Ev $key $null)
        if ($null -ne $ts) { return $ts }
    }
    $payload = Get-Prop $Ev 'payload' $null
    if ($null -ne $payload) {
        foreach ($key in @('timestamp', 'created_at', 'createdAt', 'time', 'turn_started_at', 'turnStartTime')) {
            $ts = Parse-TimestampUtc (Get-Prop $payload $key $null)
            if ($null -ne $ts) { return $ts }
        }
    }
    return $null
}

function Get-EventTurnId([object]$Ev) {
    foreach ($key in @('turn_id', 'turnId')) {
        $v = [string](Get-Prop $Ev $key '')
        if (-not [string]::IsNullOrWhiteSpace($v)) { return $v.Trim() }
    }
    $payload = Get-Prop $Ev 'payload' $null
    if ($null -ne $payload) {
        foreach ($key in @('turn_id', 'turnId')) {
            $v = [string](Get-Prop $payload $key '')
            if (-not [string]::IsNullOrWhiteSpace($v)) { return $v.Trim() }
        }
    }
    return ''
}

function Test-PathMatchesTarget([string]$Candidate, [string]$TargetFull, [string]$TargetRel) {
    if ([string]::IsNullOrWhiteSpace($Candidate)) { return $false }
    $norm = $Candidate.Trim().Replace('\', '/')
    $targetRelNorm = $TargetRel.Replace('\', '/')
    $targetFullNorm = [IO.Path]::GetFullPath($TargetFull).Replace('\', '/')
    if ($norm -ieq $targetFullNorm) { return $true }
    if ($norm -ieq $targetRelNorm) { return $true }
    if ($norm.EndsWith('/' + $targetRelNorm, [StringComparison]::OrdinalIgnoreCase)) { return $true }
    if ($norm.StartsWith('./')) {
        if ($norm.Substring(2) -ieq $targetRelNorm) { return $true }
    }
    return $false
}

function Test-TextTouchesCheckpoint([string]$Text) {
    if ([string]::IsNullOrEmpty($Text)) { return $false }
    if ($Text -match '(?m)^#{2,3}\s+Checkpoint\b') { return $true }
    if ($Text -match '(?im)^\s*-\s*\*\*(At|Trigger|Done|Remaining|Traps\s*/\s*Next|turn_id)\*\*\s*:') { return $true }
    if ($Text -match '(?im)^\s*turn_id\s*:') { return $true }
    return $false
}

function Get-UnifiedAddedText([string]$DiffText, [string]$TargetRel) {
    $norm = ($DiffText -replace "`r`n", "`n" -replace "`r", "`n")
    $lines = $norm -split "`n"
    $inTarget = $false
    $sawFileHeader = $false
    $added = New-Object 'Collections.Generic.List[string]'
    foreach ($line in $lines) {
        if ($line -match '^\*\*\*\s+(?:Update|Add)\s+File:\s*(.+)$') {
            $sawFileHeader = $true
            $filePath = $Matches[1].Trim().Replace('\', '/')
            $inTarget = $filePath -ieq $TargetRel -or $filePath.EndsWith('/' + $TargetRel, [StringComparison]::OrdinalIgnoreCase)
            continue
        }
        if ($line -match '^\*\*\*\s+(?:End Patch|Delete File|Move to:)') {
            $inTarget = $false
            continue
        }
        if ($line -match '^\+\+\+\s+(?:b/)?(.+)$') {
            $sawFileHeader = $true
            $filePath = $Matches[1].Trim().Replace('\', '/')
            $inTarget = $filePath -ieq $TargetRel -or $filePath.EndsWith('/' + $TargetRel, [StringComparison]::OrdinalIgnoreCase)
            continue
        }
        if ((-not $sawFileHeader) -or $inTarget) {
            if ($line.StartsWith('+') -and -not $line.StartsWith('+++')) {
                $added.Add($line.Substring(1))
            }
        }
    }
    return ($added -join "`n")
}

function Evaluate-WriteEvent([object]$ToolName, [object]$ArgsObj, [string]$TargetFull, [string]$TargetRel) {
    # Returns: 'none' (not targeting file), 'checkpoint_write', 'non_checkpoint_write', 'opaque'
    if ($null -eq $ArgsObj) { return 'none' }
    if ($ArgsObj -is [string]) {
        $rawStr = $ArgsObj.Trim()
        if ($rawStr.StartsWith('{')) {
            try { $ArgsObj = $rawStr | ConvertFrom-Json } catch {
                if ($rawStr.Replace('\', '/').IndexOf($TargetRel, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
                    return 'opaque'
                }
                return 'none'
            }
        } else {
            if ($rawStr.Replace('\', '/').IndexOf($TargetRel, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
                $added = Get-UnifiedAddedText $rawStr $TargetRel
                if ($added.Length -gt 0 -and $rawStr -notmatch '(?i)\[truncated\]|\.\.\.truncated\.\.\.') {
                    if (Test-TextTouchesCheckpoint $added) { return 'checkpoint_write' }
                    return 'non_checkpoint_write'
                }
                return 'opaque'
            }
            return 'none'
        }
    }
    $name = if ($null -eq $ToolName) { '' } else { ([string]$ToolName).ToLowerInvariant() }
    if ($name -match '^(read|view|get|cat|head|tail|stat|list|find|search|grep|rg|inspect|open|check)') {
        return 'none'
    }
    $truncated = Test-Truthy (Get-Prop $ArgsObj 'truncated' $false)
    $pathCandidate = ''
    foreach ($pk in @('path', 'Path', 'file_path', 'filePath', 'target_file', 'TargetFile', 'file')) {
        $pv = [string](Get-Prop $ArgsObj $pk '')
        if (-not [string]::IsNullOrWhiteSpace($pv)) { $pathCandidate = $pv; break }
    }
    if (-not [string]::IsNullOrWhiteSpace($pathCandidate)) {
        if (-not (Test-PathMatchesTarget $pathCandidate $TargetFull $TargetRel)) { return 'none' }
        if ($truncated) { return 'opaque' }
        # Check targeted edit pairs first (non-full-file edits)
        $hasEditPair = $false
        $editText = New-Object 'Collections.Generic.List[string]'
        $replacement = Get-Prop $ArgsObj 'Replacement' $null
        if ($null -eq $replacement) { $replacement = Get-Prop $ArgsObj 'new_text' $null }
        if ($null -eq $replacement) { $replacement = Get-Prop $ArgsObj 'new_string' $null }
        if ($null -eq $replacement) { $replacement = Get-Prop $ArgsObj 'newString' $null }
        if ($null -ne $replacement) {
            $hasEditPair = $true
            $editText.Add([string]$replacement)
        }
        $edits = Get-Prop $ArgsObj 'Edits' $null
        if ($null -eq $edits) { $edits = Get-Prop $ArgsObj 'edits' $null }
        if ($null -ne $edits) {
            foreach ($ed in @($edits)) {
                $r = Get-Prop $ed 'Replacement' $null
                if ($null -eq $r) { $r = Get-Prop $ed 'new_text' $null }
                if ($null -eq $r) { $r = Get-Prop $ed 'new_string' $null }
                if ($null -eq $r) { $r = Get-Prop $ed 'newString' $null }
                if ($null -ne $r) {
                    $hasEditPair = $true
                    $editText.Add([string]$r)
                }
            }
        }
        if ($hasEditPair) {
            $joined = $editText -join "`n"
            if ($joined -match '(?i)\[truncated\]|\.\.\.truncated\.\.\.') { return 'opaque' }
            if (Test-TextTouchesCheckpoint $joined) { return 'checkpoint_write' }
            return 'non_checkpoint_write'
        }
        # Check unified patch / diff field
        $patchVal = Get-Prop $ArgsObj 'patch' $null
        if ($null -eq $patchVal) { $patchVal = Get-Prop $ArgsObj 'diff' $null }
        if ($patchVal -is [string]) {
            if ($patchVal -match '(?i)\[truncated\]|\.\.\.truncated\.\.\.') { return 'opaque' }
            $added = Get-UnifiedAddedText $patchVal $TargetRel
            if ($added.Length -gt 0) {
                if (Test-TextTouchesCheckpoint $added) { return 'checkpoint_write' }
                return 'non_checkpoint_write'
            }
            return 'opaque'
        }
        # Full content write (e.g. write_file)
        $contentVal = Get-Prop $ArgsObj 'Content' $null
        if ($null -eq $contentVal) { $contentVal = Get-Prop $ArgsObj 'content' $null }
        if ($null -eq $contentVal) { $contentVal = Get-Prop $ArgsObj 'contents' $null }
        if ($null -eq $contentVal) { $contentVal = Get-Prop $ArgsObj 'text' $null }
        if ($contentVal -is [string]) {
            if ($contentVal -match '(?i)\[truncated\]|\.\.\.truncated\.\.\.') { return 'opaque' }
            $isAppend = Test-Truthy (Get-Prop $ArgsObj 'Append' (Get-Prop $ArgsObj 'append' $false))
            if (Test-TextTouchesCheckpoint $contentVal) {
                if ($isAppend) { return 'checkpoint_write' }
                # Full overwrite containing Checkpoint could preserve an old Checkpoint while editing another line.
                return 'opaque'
            }
            return 'non_checkpoint_write'
        }
        return 'opaque'
    }
    # Check patch / diff without explicit path field (e.g. apply_patch)
    $rawPatch = Get-Prop $ArgsObj 'patch' $null
    if ($null -eq $rawPatch) { $rawPatch = Get-Prop $ArgsObj 'input' $null }
    if ($null -eq $rawPatch) { $rawPatch = Get-Prop $ArgsObj 'diff' $null }
    if ($rawPatch -is [string] -and $rawPatch.Replace('\', '/').IndexOf($TargetRel, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
        if ($truncated -or $rawPatch -match '(?i)\[truncated\]|\.\.\.truncated\.\.\.') { return 'opaque' }
        $added = Get-UnifiedAddedText $rawPatch $TargetRel
        if ($added.Length -gt 0) {
            if (Test-TextTouchesCheckpoint $added) { return 'checkpoint_write' }
            return 'non_checkpoint_write'
        }
        return 'opaque'
    }
    # Shell / command events mentioning target file cannot be safely diff-inspected.
    foreach ($ck in @('CommandLine', 'command', 'cmd')) {
        $cv = [string](Get-Prop $ArgsObj $ck '')
        if (-not [string]::IsNullOrWhiteSpace($cv) -and $cv.Replace('\', '/').IndexOf($TargetRel, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
            if ($name -match 'read|get|view|cat|type' -and $cv -notmatch '(?i)Set-Content|Out-File|Add-Content|WriteAllText|WriteAllBytes|>>|>') {
                return 'none'
            }
            return 'opaque'
        }
    }
    return 'none'
}

function Get-TurnWriteInspection([object[]]$TurnEvents, [string]$TargetFull, [string]$TargetRel) {
    # Returns: 'checkpoint_write', 'non_checkpoint_only', 'opaque', or 'none'
    $sawWrite = $false
    $sawOpaque = $false
    foreach ($ev in @($TurnEvents)) {
        if ($null -eq $ev) { continue }
        $candidates = New-Object 'Collections.Generic.List[object]'
        $t = [string](Get-Prop $ev 'type' '')
        if ($t -in @('tool_call', 'function_call', 'TOOL_CALL', 'custom_tool_call', 'tool_use')) {
            $candidates.Add($ev)
        }
        $payload = Get-Prop $ev 'payload' $null
        if ($null -ne $payload) {
            $pt = [string](Get-Prop $payload 'type' '')
            if ($pt -in @('tool_call', 'function_call', 'TOOL_CALL', 'custom_tool_call', 'tool_use')) {
                $candidates.Add($payload)
            }
            $pc = Get-Prop $payload 'content' $null
            if ($pc -is [System.Array] -or $pc -is [Collections.IList]) {
                foreach ($b in $pc) {
                    $bt = [string](Get-Prop $b 'type' '')
                    if ($bt -in @('tool_use', 'function_call', 'tool_call')) { $candidates.Add($b) }
                }
            }
        }
        foreach ($tk in @('tool_calls', 'toolCalls')) {
            $arr = Get-Prop $ev $tk $null
            if ($null -ne $arr) {
                foreach ($tc in @($arr)) { $candidates.Add($tc) }
            }
        }
        $contentArr = Get-Prop $ev 'content' $null
        if ($contentArr -is [System.Array] -or $contentArr -is [Collections.IList]) {
            foreach ($b in $contentArr) {
                $bt = [string](Get-Prop $b 'type' '')
                if ($bt -in @('tool_use', 'function_call', 'tool_call')) { $candidates.Add($b) }
            }
        }
        foreach ($call in $candidates) {
            $fnObj = Get-Prop $call 'function' $null
            $toolName = Get-Prop $call 'name' $null
            if ($null -eq $toolName) { $toolName = Get-Prop $call 'tool_name' $null }
            if ($null -eq $toolName) { $toolName = Get-Prop $call 'toolName' $null }
            if ($null -eq $toolName -and $null -ne $fnObj) { $toolName = Get-Prop $fnObj 'name' $null }
            $argsObj = Get-Prop $call 'arguments' $null
            if ($null -eq $argsObj) { $argsObj = Get-Prop $call 'input' $null }
            if ($null -eq $argsObj) { $argsObj = Get-Prop $call 'args' $null }
            if ($null -eq $argsObj) { $argsObj = Get-Prop $call 'parameters' $null }
            if ($null -eq $argsObj -and $null -ne $fnObj) { $argsObj = Get-Prop $fnObj 'arguments' $null }
            $result = Evaluate-WriteEvent $toolName $argsObj $TargetFull $TargetRel
            if ($result -ceq 'checkpoint_write') { return 'checkpoint_write' }
            if ($result -ceq 'non_checkpoint_write') { $sawWrite = $true }
            if ($result -ceq 'opaque') { $sawWrite = $true; $sawOpaque = $true }
        }
    }
    if (-not $sawWrite) { return 'none' }
    if ($sawOpaque) { return 'opaque' }
    return 'non_checkpoint_only'
}

function Test-ValidCheckpointTrigger([string]$Block) {
    $norm = ($Block -replace "`r`n", "`n" -replace "`r", "`n")
    $mTrig = [regex]::Match($norm, '(?im)^\s*(?:-\s*)?(?:\*\*)?Trigger(?:\*\*)?\s*:\s*(.+)$')
    if (-not $mTrig.Success) { return $false }
    $candidate = $mTrig.Groups[1].Value.Trim()
    # Strip one matched pair of outer backticks or quotes if present.
    if ($candidate.Length -ge 2) {
        $first = $candidate[0]
        $last = $candidate[$candidate.Length - 1]
        if (($first -eq '`' -and $last -eq '`') -or ($first -eq '"' -and $last -eq '"') -or ($first -eq "'" -and $last -eq "'")) {
            $candidate = $candidate.Substring(1, $candidate.Length - 2).Trim()
        }
    }
    if ([string]::IsNullOrWhiteSpace($candidate)) { return $false }

    # Closed structured trigger allowlist:
    # 1) user_pause[: <optional non-placeholder note>] or user_pause | <note>
    $mPause = [regex]::Match($candidate, '(?i)^user_pause(?:\s*[:|]\s*(.*))?$')
    if ($mPause.Success) {
        $detail = if ($mPause.Groups.Count -ge 2) { $mPause.Groups[1].Value.Trim() } else { '' }
        if ($detail -match '^<[^>]+>$') { return $false }
        return $true
    }

    # 2) host_hard_limit: <non-empty non-placeholder signal> or host_hard_limit | <signal>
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

function Get-CheckpointInfo([string]$TargetFull, [string]$Mode, [string]$Scope) {
    if (-not (Test-Path -LiteralPath $TargetFull -PathType Leaf)) {
        return [pscustomobject]@{ valid = $false }
    }
    $text = ((Read-Utf8Text $TargetFull) -replace "`r`n", "`n" -replace "`r", "`n")
    $headingMatches = [regex]::Matches($text, '(?m)^#{2,3}\s+Checkpoint\b[^\n]*')
    if ($headingMatches.Count -eq 0) {
        return [pscustomobject]@{ valid = $false }
    }
    $lastHeading = $headingMatches[$headingMatches.Count - 1]
    $startIdx = $lastHeading.Index
    $afterHeading = $startIdx + $lastHeading.Length
    $nextHeading = [regex]::Match($text.Substring($afterHeading), '(?m)^#{1,3}\s+')
    $block = if ($nextHeading.Success) {
        $text.Substring($startIdx, ($afterHeading + $nextHeading.Index) - $startIdx)
    } else {
        $text.Substring($startIdx)
    }
    if (-not (Test-ValidCheckpointTrigger $block)) {
        return [pscustomobject]@{ valid = $false }
    }
    if ($Mode -ceq 'finish' -and -not [string]::IsNullOrWhiteSpace($Scope)) {
        $mScope = [regex]::Match($block, '(?im)^\s*(?:-\s*)?(?:\*\*)?Scope(?:\*\*)?\s*:\s*(.+)$')
        if ($mScope.Success) {
            $ckptScope = Normalize-Scope ($mScope.Groups[1].Value.Trim().Trim('`', '"', "'"))
            if (-not [string]::IsNullOrWhiteSpace($ckptScope) -and $ckptScope -cne $Scope) {
                return [pscustomobject]@{ valid = $false }
            }
        }
    }
    $ckptTurnId = ''
    $mTurn = [regex]::Match($block, '(?im)^\s*(?:-\s*)?(?:\*\*)?(?:turn_id|turnId)(?:\*\*)?\s*:\s*`?([^\s`]+)`?')
    if ($mTurn.Success) {
        $cand = $mTurn.Groups[1].Value.Trim()
        if ($cand -notmatch '^<.*>$') { $ckptTurnId = $cand }
    }
    $ckptTimeUtc = $null
    $tsMatches = [regex]::Matches($block, '\d{4}-\d{2}-\d{2}[T\s]+\d{2}:\d{2}(?::\d{2}(?:\.\d+)?)?(?:Z|[+-]\d{2}:?\d{2})?')
    if ($tsMatches.Count -gt 0) {
        $ckptTimeUtc = Parse-TimestampUtc $tsMatches[$tsMatches.Count - 1].Value
    }
    $mtimeUtc = $null
    try { $mtimeUtc = (Get-Item -LiteralPath $TargetFull -Force).LastWriteTimeUtc } catch { $mtimeUtc = $null }
    return [pscustomobject]@{
        valid = $true
        turnId = $ckptTurnId
        timeUtc = $ckptTimeUtc
        mtimeUtc = $mtimeUtc
    }
}

function Test-FreshCheckpoint([object]$Spec, [string]$Root, [string]$CurrentTurnId, [object]$TurnStartUtc, [object[]]$TurnEvents) {
    $targetRel = if ($Spec.mode -ceq 'do') {
        '.ai/relay/' + $Spec.changeId + '/' + $Spec.targetOrScope.ToLowerInvariant() + '.md'
    } else {
        '.ai/relay/' + $Spec.changeId + '/finish.md'
    }
    $targetFull = Join-Path $Root ($targetRel.Replace('/', '\'))
    if (-not (Assert-NoReparse $targetFull $Root)) { return $false }
    $info = Get-CheckpointInfo $targetFull $Spec.mode $Spec.targetOrScope
    if (-not $info.valid) { return $false }

    # Tier 1a: Verified turn_id identity (strictly overrides unrelated edits and mtime)
    if (-not [string]::IsNullOrWhiteSpace($CurrentTurnId) -and -not [string]::IsNullOrWhiteSpace($info.turnId)) {
        return ($info.turnId -ceq $CurrentTurnId)
    }
    # Tier 1b: Verified checkpoint timestamp vs turn start (strictly overrides unrelated edits and mtime)
    if ($null -ne $TurnStartUtc -and $null -ne $info.timeUtc) {
        return ($info.timeUtc -ge $TurnStartUtc)
    }
    # Tier 2: Inspectable current-turn transcript writes targeting this exact file
    $writeStatus = Get-TurnWriteInspection $TurnEvents $targetFull $targetRel
    if ($writeStatus -ceq 'checkpoint_write') { return $true }
    if ($writeStatus -ceq 'non_checkpoint_only') { return $false }
    # Tier 3: File LastWriteTimeUtc fallback when Tiers 1 and 2 did not decide
    if ($null -ne $TurnStartUtc -and $null -ne $info.mtimeUtc) {
        return ($info.mtimeUtc -ge $TurnStartUtc)
    }
    # Tier 4: Unverifiable freshness strictly fails open
    return $true
}

function Test-ReplyAllowsExit([string]$AssistantText, [object]$UserSpec, [string]$Root) {
    if ([string]::IsNullOrWhiteSpace($AssistantText)) { return $true }
    $norm = ($AssistantText -replace "`r`n", "`n" -replace "`r", "`n")
    # Explicit BLOCKED / NEEDS_CONTEXT exit status
    if ($norm -match '(?im)^\s*(?:-\s*)?(?:\*\*)?(?:Exit\s+status|Status)(?:\*\*)?\s*:\s*`?(?:BLOCKED|NEEDS_CONTEXT)`?\b') {
        return $true
    }
    if ($norm -match '(?im)^\s*(?:BLOCKED|NEEDS_CONTEXT)\s*:') {
        return $true
    }
    # Extract the LAST Command: line (plain or markdown bold)
    $cmdMatches = [regex]::Matches($norm, '(?im)^\s*(?:-\s*)?(?:\*\*)?Command(?:\*\*)?\s*:\s*([^\n]+)$')
    if ($cmdMatches.Count -eq 0) {
        return $false
    }
    $rawCmd = $cmdMatches[$cmdMatches.Count - 1].Groups[1].Value.Trim()
    $cleanCmd = $rawCmd.Trim('`', '"', "'").Trim()
    $cleanCmd = [regex]::Replace($cleanCmd, '^[\$/]engrelay\s+', '', 'IgnoreCase').Trim()
    if ([string]::IsNullOrWhiteSpace($cleanCmd)) { return $false }
    if ($cleanCmd -match '^(?:Wait|none|review|plan|fix|triage)(?:\s|:|$)') {
        return $true
    }
    $mDoFinish = [regex]::Match($cleanCmd, '^(do|finish)(?:\s+(.*))?$', 'IgnoreCase')
    if (-not $mDoFinish.Success) {
        # Unrecognized non-loop exit directive: fail open.
        return $true
    }
    $cmdMode = $mDoFinish.Groups[1].Value.ToLowerInvariant()
    $cmdRest = if ($mDoFinish.Groups.Count -ge 3) { $mDoFinish.Groups[2].Value } else { '' }
    $cmdSpec = Parse-CommandSpec $cmdMode $cmdRest $Root
    if ($null -eq $cmdSpec) {
        # Cannot resolve change-id uniquely: fail open.
        return $true
    }
    if ($cmdSpec.mode -ceq $UserSpec.mode -and
        $cmdSpec.changeId -ceq $UserSpec.changeId -and
        $cmdSpec.targetOrScope -ceq $UserSpec.targetOrScope) {
        return $false
    }
    return $true
}

try {
    $rawInput = [Console]::In.ReadToEnd()
    if ([string]::IsNullOrWhiteSpace($rawInput)) { Emit-Allow }
    $payload = $null
    try { $payload = $rawInput | ConvertFrom-Json } catch { Emit-Allow }
    if ($null -eq $payload -or $payload -is [System.Array] -or $payload -is [string] -or $payload -is [ValueType]) {
        Emit-Allow
    }

    # Host-specific second-pass guards and termination filters
    if ($hostMode -ceq 'agy') {
        if ((Test-Truthy (Get-Prop $payload 'continuationActive' $false)) -or
            (Test-Truthy (Get-Prop $payload 'continuation_active' $false))) {
            Emit-Allow
        }
        $termReason = [string](Get-Prop $payload 'terminationReason' '')
        if ($termReason -cne 'NO_TOOL_CALL') {
            Emit-Allow
        }
    } elseif ($hostMode -ceq 'codex') {
        if ((Test-Truthy (Get-Prop $payload 'stop_hook_active' $false)) -or
            (Test-Truthy (Get-Prop $payload 'stopHookActive' $false))) {
            Emit-Allow
        }
    } elseif ($hostMode -ceq 'grok') {
        if ((Test-Truthy (Get-Prop $payload 'stop_hook_active' $false)) -or
            (Test-Truthy (Get-Prop $payload 'stopHookActive' $false)) -or
            (Test-Truthy ([Environment]::GetEnvironmentVariable('GROK_STOP_HOOK_ACTIVE')))) {
            Emit-Allow
        }
    }

    $root = Resolve-ProjectRoot $payload
    $userText = ''
    $assistantText = ''
    $currentTurnId = ''
    $turnStartUtc = $null
    $turnEvents = @()

    if ($hostMode -ceq 'agy') {
        $userText = [string](Get-Prop $payload 'lastUserInput' '')
        $currentTurnId = [string](Get-Prop $payload 'turnId' (Get-Prop $payload 'turn_id' ''))
        $turnStartUtc = Parse-TimestampUtc (Get-Prop $payload 'turnStartTime' (Get-Prop $payload 'turn_started_at' $null))
        $transcriptPath = [string](Get-Prop $payload 'transcriptPath' (Get-Prop $payload 'transcript_path' ''))
        if ([string]::IsNullOrWhiteSpace($transcriptPath)) { Emit-Allow }
        $events = Read-TranscriptEvents $transcriptPath
        if ($null -eq $events -or $events.Count -eq 0) { Emit-Allow }
        $lastUserIdx = -1
        for ($i = $events.Count - 1; $i -ge 0; $i--) {
            if ([string](Get-Prop $events[$i] 'type' '') -ceq 'USER_INPUT') {
                $lastUserIdx = $i
                break
            }
        }
        if ($lastUserIdx -lt 0) { Emit-Allow }
        if ([string]::IsNullOrWhiteSpace($userText)) { $userText = Get-EventText $events[$lastUserIdx] }
        if ([string]::IsNullOrWhiteSpace($currentTurnId)) { $currentTurnId = Get-EventTurnId $events[$lastUserIdx] }
        if ($null -eq $turnStartUtc) { $turnStartUtc = Get-EventTimestampUtc $events[$lastUserIdx] }
        for ($j = $events.Count - 1; $j -gt $lastUserIdx; $j--) {
            if ([string](Get-Prop $events[$j] 'type' '') -ceq 'PLANNER_RESPONSE') {
                $assistantText = Get-EventText $events[$j]
                if (-not [string]::IsNullOrWhiteSpace($assistantText)) { break }
            }
        }
        if ([string]::IsNullOrWhiteSpace($assistantText)) {
            $assistantText = [string](Get-Prop $payload 'last_assistant_message' (Get-Prop $payload 'lastAssistantMessage' ''))
        }
        if ($lastUserIdx + 1 -le $events.Count - 1) {
            $turnEvents = @($events[($lastUserIdx + 1)..($events.Count - 1)])
        }
    } else {
        $assistantText = [string](Get-Prop $payload 'last_assistant_message' (Get-Prop $payload 'lastAssistantMessage' ''))
        if ([string]::IsNullOrWhiteSpace($assistantText) -and $hostMode -ceq 'grok') {
            $assistantText = [string]([Environment]::GetEnvironmentVariable('GROK_LAST_ASSISTANT_MESSAGE'))
        }
        $userText = [string](Get-Prop $payload 'user_prompt' (Get-Prop $payload 'prompt' (Get-Prop $payload 'last_user_message' '')))
        if ([string]::IsNullOrWhiteSpace($userText) -and $hostMode -ceq 'grok') {
            $userText = [string]([Environment]::GetEnvironmentVariable('GROK_USER_PROMPT'))
        }
        $currentTurnId = [string](Get-Prop $payload 'turn_id' (Get-Prop $payload 'turnId' ''))
        if ([string]::IsNullOrWhiteSpace($currentTurnId) -and $hostMode -ceq 'grok') {
            $currentTurnId = [string]([Environment]::GetEnvironmentVariable('GROK_TURN_ID'))
        }
        foreach ($tk in @('turn_started_at', 'turn_start_time', 'turnStartTime', 'timestamp')) {
            $turnStartUtc = Parse-TimestampUtc (Get-Prop $payload $tk $null)
            if ($null -ne $turnStartUtc) { break }
        }
        $transcriptPath = [string](Get-Prop $payload 'transcript_path' (Get-Prop $payload 'transcriptPath' ''))
        if ([string]::IsNullOrWhiteSpace($transcriptPath) -and $hostMode -ceq 'grok') {
            $transcriptPath = [string]([Environment]::GetEnvironmentVariable('GROK_TRANSCRIPT_PATH'))
        }
        if (-not [string]::IsNullOrWhiteSpace($transcriptPath)) {
            $events = Read-TranscriptEvents $transcriptPath
            # A supplied transcript path that is missing, unreadable, empty, or corrupt MUST fail open.
            if ($null -eq $events -or $events.Count -eq 0) {
                Emit-Allow
            }
            $lastUserIdx = -1
            for ($i = $events.Count - 1; $i -ge 0; $i--) {
                if (Test-IsUserEvent $events[$i]) {
                    $lastUserIdx = $i
                    break
                }
            }
            if ($lastUserIdx -ge 0) {
                if ([string]::IsNullOrWhiteSpace($userText)) { $userText = Get-EventText $events[$lastUserIdx] }
                if ([string]::IsNullOrWhiteSpace($currentTurnId)) { $currentTurnId = Get-EventTurnId $events[$lastUserIdx] }
                if ($null -eq $turnStartUtc) { $turnStartUtc = Get-EventTimestampUtc $events[$lastUserIdx] }
                if ([string]::IsNullOrWhiteSpace($assistantText)) {
                    for ($j = $events.Count - 1; $j -gt $lastUserIdx; $j--) {
                        if (Test-IsAssistantEvent $events[$j]) {
                            $assistantText = Get-EventText $events[$j]
                            if (-not [string]::IsNullOrWhiteSpace($assistantText)) { break }
                        }
                    }
                }
                if ($lastUserIdx + 1 -le $events.Count - 1) {
                    $turnEvents = @($events[($lastUserIdx + 1)..($events.Count - 1)])
                }
            }
        }
    }

    if ([string]::IsNullOrWhiteSpace($userText) -or [string]::IsNullOrWhiteSpace($assistantText)) {
        Emit-Allow
    }

    $userSpec = Parse-ExplicitUserCommand $userText $root
    if ($null -eq $userSpec) {
        Emit-Allow
    }

    if (Test-ReplyAllowsExit $assistantText $userSpec $root) {
        Emit-Allow
    }

    if (Test-FreshCheckpoint $userSpec $root $currentTurnId $turnStartUtc $turnEvents) {
        Emit-Allow
    }

    $reason = "EngRelay v2 stop-hook: this explicit $($userSpec.mode) turn for $($userSpec.changeId) ended without a valid non-looping Next Step Command or a fresh target-bound Checkpoint (Trigger: user_pause or Trigger: host_hard_limit: <signal>). Continue local implementation and tests now, hand off cleanly (review/none/different target or scope), or surface any unrecoverable tool/policy error verbatim with Command: Wait and 1-3 numbered options."
    Emit-Block $reason
} catch {
    Emit-Allow
}
