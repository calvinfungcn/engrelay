[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][ValidateSet('Install', 'Adopt', 'Uninstall', 'Status', 'CheckVersion', 'Upgrade', 'SetMode')][string]$Action,
    [Parameter(Mandatory = $true)][string]$ProjectRoot,
    [ValidateSet('none', 'agents', 'codex', 'claude', 'cursor', 'opencode', 'antigravity', 'gemini', 'iflow', 'qwen')]
    [string]$SkillTarget = 'none',
    [ValidateSet('v2', 'full', 'lite')][string]$WorkflowProfile,
    [ValidateSet('optional', 'default', 'disabled')][string]$WorkflowMode = 'optional',
    [string[]]$StopHookTarget = @('none'),
    [switch]$Preview
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
# ValidateSet accepts case-insensitive input. Persist canonical machine values so
# every successful constructor is also readable by the strict v2 reader.
if ($WorkflowProfile) { $WorkflowProfile = $WorkflowProfile.ToLowerInvariant() }
$WorkflowMode = $WorkflowMode.ToLowerInvariant()
$SkillTarget = $SkillTarget.ToLowerInvariant()
$script:resolvedStopHookTargets = @()
$packageRoot = [IO.Path]::GetFullPath((Split-Path -Parent $PSScriptRoot))
$ProjectRoot = [IO.Path]::GetFullPath($ProjectRoot).TrimEnd('\', '/')
$stateRoot = Join-Path $ProjectRoot '.ai-collaboration-install'
$manifestPath = Join-Path $stateRoot 'manifest.json'
$snapshotPath = Join-Path $packageRoot 'snapshot.json'
$begin = '<!-- ai-collaboration:begin -->'
$end = '<!-- ai-collaboration:end -->'
$utf8 = New-Object Text.UTF8Encoding($false, $true)
$sourceCloudTags = @{}
$script:resolvedProfile = 'v2'
$targets = @{
    agents = '.agents'; codex = '.codex'; claude = '.claude'; cursor = '.cursor'
    opencode = '.opencode'; antigravity = '.agent'; gemini = '.gemini'; iflow = '.iflow'; qwen = '.qwen'
}

function Get-Hash([byte[]]$Bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($sha.ComputeHash($Bytes))).Replace('-', '').ToLowerInvariant() }
    finally { $sha.Dispose() }
}
function Get-NormalizedTextHash([string]$Path) {
    $info = Read-FileInfo $Path
    return Get-Hash ($utf8.GetBytes(($info.Text -replace "`r`n", "`n")))
}
function Test-CatalogueHash([string]$Path, [string]$Expected) {
    return (Get-Hash ([IO.File]::ReadAllBytes($Path))) -eq $Expected -or (Get-NormalizedTextHash $Path) -eq $Expected
}

function Read-Text([string]$Path) {
    return (Read-FileInfo $Path).Text
}

function Read-FileInfo([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -ge 2 -and (($bytes[0] -eq 255 -and $bytes[1] -eq 254) -or
        ($bytes[0] -eq 254 -and $bytes[1] -eq 255))) {
        throw "UTF-16 is unsupported; preserve the file and convert only with owner approval: $Path"
    }
    $bom = $bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191
    $text = if ($bom) { $utf8.GetString($bytes, 3, $bytes.Length - 3) } else { $utf8.GetString($bytes) }
    return [pscustomobject]@{ Bytes = $bytes; Text = $text; Bom = $bom }
}

function Encode-Text([string]$Text, [bool]$Bom) {
    if ($Bom) {
        $content = $utf8.GetBytes($Text)
        $result = New-Object byte[] ($content.Length + 3)
        $result[0] = 239; $result[1] = 187; $result[2] = 191
        [Array]::Copy($content, 0, $result, 3, $content.Length)
        return $result
    }
    return $utf8.GetBytes($Text)
}

function Assert-NoReparse([string]$Path, [switch]$AllowSourceCloud) {
    $cursor = [IO.Path]::GetFullPath($Path)
    while ($cursor) {
        if (Test-Path -LiteralPath $cursor) {
            if ((Get-Item -LiteralPath $cursor -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
                # The owner may keep the read-only package in a Cloud Files sync
                # folder. Do not confuse those tags with redirecting links.
                # Target project/state paths still reject ALL reparse points.
                if (-not $AllowSourceCloud) { throw "Reparse point is not allowed: $cursor" }
                if (-not $sourceCloudTags.ContainsKey($cursor)) {
                    $tagOutput = & fsutil.exe reparsepoint query $cursor 2>&1
                    if ($LASTEXITCODE -ne 0) { throw "Cannot inspect source reparse tag: $cursor" }
                    $tag = [regex]::Match(($tagOutput -join "`n"), '0x[0-9a-fA-F]{8}').Value
                    if ($tag -notmatch '^0x9000[0-9a-f]01a$') { throw "Redirecting or unknown source reparse point: $cursor" }
                    $sourceCloudTags[$cursor] = $tag
                }
            }
        }
        $parent = Split-Path -Parent $cursor
        if ($parent -eq $cursor) { break }
        $cursor = $parent
    }
}

function Resolve-ProjectFile([string]$Relative) {
    if ([string]::IsNullOrWhiteSpace($Relative) -or $Relative -match '[:\\]' -or
        $Relative.StartsWith('/') -or $Relative -match '(^|/)\.\.?(/|$)') {
        throw "Unsafe relative path: $Relative"
    }
    $path = [IO.Path]::GetFullPath((Join-Path $ProjectRoot $Relative))
    if (-not $path.StartsWith($ProjectRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Path escapes project: $Relative"
    }
    Assert-NoReparse $path
    if (Test-Path -LiteralPath $path -PathType Container) { throw "Expected file, found directory: $Relative" }
    return $path
}

function Write-Bytes([string]$Path, [byte[]]$Bytes) {
    Assert-NoReparse $Path
    $parent = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    [IO.File]::WriteAllBytes($Path, $Bytes)
}

function Get-SkillCopyPath([string]$Relative, [string]$SelectedTarget) {
    if ($SelectedTarget -eq 'none') { return $null }
    if ($script:resolvedProfile -eq 'v2') {
        if ($Relative -match '^docs/engrelay/skills/(engrelay)/(.+)$') {
            return $targets[$SelectedTarget] + '/skills/' + $Matches[1] + '/' + $Matches[2]
        }
        return $null
    }
    if ($Relative -match '^docs/ai-collaboration/skills/(ce-code-review|ce-debug|ce-simplify-code|ce-compound|ai-collab-requirements|ai-collab-start|ai-collab-continue)/(.+)$') {
        return $targets[$SelectedTarget] + '/skills/' + $Matches[1] + '/' + $Matches[2]
    }
    return $null
}

function Resolve-StopHookTargets([string[]]$RawTargets) {
    $tokens = New-Object 'Collections.Generic.List[string]'
    foreach ($entry in @($RawTargets)) {
        if ([string]::IsNullOrWhiteSpace($entry)) { throw 'Invalid StopHookTarget value: empty' }
        foreach ($part in ($entry -split ',')) {
            $norm = $part.Trim().ToLowerInvariant()
            if ([string]::IsNullOrWhiteSpace($norm)) { throw "Invalid StopHookTarget value: $entry" }
            if ($norm -notin @('none', 'codex', 'agy', 'grok', 'all')) {
                throw "Invalid StopHookTarget value: $norm (allowed: none, codex, agy, grok, all)"
            }
            $tokens.Add($norm)
        }
    }
    if ($tokens.Count -eq 0) { return @() }
    if ($tokens -contains 'none') {
        if ($tokens.Count -gt 1) { throw "StopHookTarget 'none' cannot be combined with other targets" }
        return @()
    }
    $expanded = New-Object 'Collections.Generic.List[string]'
    foreach ($t in $tokens) {
        if ($t -ceq 'all') {
            foreach ($h in @('agy', 'codex', 'grok')) {
                if (-not $expanded.Contains($h)) { $expanded.Add($h) }
            }
        } elseif (-not $expanded.Contains($t)) {
            $expanded.Add($t)
        }
    }
    $arr = [string[]]$expanded.ToArray()
    [Array]::Sort($arr, [StringComparer]::Ordinal)
    return $arr
}

function ConvertTo-JsonString([string]$Text) {
    $sb = New-Object Text.StringBuilder ($Text.Length + 2)
    $null = $sb.Append('"')
    for ($i = 0; $i -lt $Text.Length; $i++) {
        $ch = $Text[$i]
        switch ([int]$ch) {
            34 { $null = $sb.Append('\"') }
            92 { $null = $sb.Append('\\') }
            8  { $null = $sb.Append('\b') }
            12 { $null = $sb.Append('\f') }
            10 { $null = $sb.Append('\n') }
            13 { $null = $sb.Append('\r') }
            9  { $null = $sb.Append('\t') }
            default {
                if ([int]$ch -lt 32) {
                    $null = $sb.AppendFormat('\u{0:x4}', [int]$ch)
                } else {
                    $null = $sb.Append($ch)
                }
            }
        }
    }
    $null = $sb.Append('"')
    return $sb.ToString()
}

$script:dictCountProp = [Collections.ICollection].GetProperty('Count')
$script:dictEnumMethod = [Collections.IDictionary].GetMethod('GetEnumerator')
$script:dictContainsMethod = [Collections.IDictionary].GetMethod('Contains')
$script:dictRemoveMethod = [Collections.IDictionary].GetMethod('Remove')
$script:dictItemProp = [Collections.IDictionary].GetProperty('Item')

function Get-DictCount([Collections.IDictionary]$Dict) {
    return [int]$script:dictCountProp.GetValue($Dict, $null)
}

function Get-DictEntries([Collections.IDictionary]$Dict) {
    $list = New-Object 'Collections.Generic.List[object]'
    $enum = $script:dictEnumMethod.Invoke($Dict, $null)
    while ($enum.MoveNext()) {
        $list.Add([pscustomobject]@{ Key = [string]$enum.Key; Value = $enum.Value })
    }
    return $list.ToArray()
}

function Test-DictHasKey([Collections.IDictionary]$Dict, [string]$Key) {
    return [bool]$script:dictContainsMethod.Invoke($Dict, @([object]$Key))
}

function Get-DictEntry([Collections.IDictionary]$Dict, [string]$Key) {
    if (-not (Test-DictHasKey $Dict $Key)) {
        return [pscustomobject]@{ Found = $false; Value = $null }
    }
    return [pscustomobject]@{ Found = $true; Value = $script:dictItemProp.GetValue($Dict, @([object]$Key)) }
}

function Set-DictValue([Collections.IDictionary]$Dict, [string]$Key, [object]$Value) {
    $script:dictItemProp.SetValue($Dict, $Value, @([object]$Key))
}

function Remove-DictKey([Collections.IDictionary]$Dict, [string]$Key) {
    $null = $script:dictRemoveMethod.Invoke($Dict, @([object]$Key))
}

function ConvertTo-CanonicalJson([object]$Value, [int]$Depth = 0, [int]$MaxDepth = 96) {
    if ($Depth -gt $MaxDepth) { throw "Hook JSON nesting depth exceeds supported limit ($MaxDepth)" }
    if ($null -eq $Value) { return 'null' }
    if ($Value -is [bool]) { return $(if ($Value) { 'true' } else { 'false' }) }
    if ($Value -is [string]) { return (ConvertTo-JsonString $Value) }
    if ($Value -is [int] -or $Value -is [long] -or $Value -is [double] -or $Value -is [decimal] -or $Value -is [single] -or $Value -is [int16] -or $Value -is [byte]) {
        return [Convert]::ToString($Value, [Globalization.CultureInfo]::InvariantCulture)
    }
    if ($Value -is [System.Array] -or $Value -is [Collections.IList]) {
        $items = New-Object 'Collections.Generic.List[string]'
        foreach ($el in $Value) { $items.Add((ConvertTo-CanonicalJson $el ($Depth + 1) $MaxDepth)) }
        return '[' + ($items -join ',') + ']'
    }
    if ($Value -is [Collections.IDictionary]) {
        $entries = @(Get-DictEntries $Value | Sort-Object -Property @{ Expression = { $_.Key } } -CaseSensitive)
        # Sort strictly by Ordinal string comparison for PS 5.1 / PS 7 parity
        $keys = [string[]]@($entries | ForEach-Object { [string]$_.Key })
        [Array]::Sort($keys, [StringComparer]::Ordinal)
        $byKey = @{}
        foreach ($e in $entries) { Set-DictValue $byKey $e.Key $e.Value }
        $pairs = New-Object 'Collections.Generic.List[string]'
        foreach ($k in $keys) {
            $pairs.Add((ConvertTo-JsonString $k) + ':' + (ConvertTo-CanonicalJson (Get-DictEntry $byKey $k).Value ($Depth + 1) $MaxDepth))
        }
        return '{' + ($pairs -join ',') + '}'
    }
    if ($Value -is [pscustomobject]) {
        $props = [string[]]@($Value.PSObject.Properties | ForEach-Object { [string]$_.Name })
        [Array]::Sort($props, [StringComparer]::Ordinal)
        $pairs = New-Object 'Collections.Generic.List[string]'
        foreach ($p in $props) {
            $pairs.Add((ConvertTo-JsonString $p) + ':' + (ConvertTo-CanonicalJson $Value.PSObject.Properties[$p].Value ($Depth + 1) $MaxDepth))
        }
        return '{' + ($pairs -join ',') + '}'
    }
    throw "Unsupported JSON value type: $($Value.GetType().FullName)"
}

function ConvertTo-PrettyJson([object]$Value, [int]$Indent = 0, [int]$MaxDepth = 96) {
    if ($Indent -gt $MaxDepth) { throw "Hook JSON nesting depth exceeds supported limit ($MaxDepth)" }
    if ($null -eq $Value) { return 'null' }
    if ($Value -is [bool]) { return $(if ($Value) { 'true' } else { 'false' }) }
    if ($Value -is [string]) { return (ConvertTo-JsonString $Value) }
    if ($Value -is [int] -or $Value -is [long] -or $Value -is [double] -or $Value -is [decimal] -or $Value -is [single] -or $Value -is [int16] -or $Value -is [byte]) {
        return [Convert]::ToString($Value, [Globalization.CultureInfo]::InvariantCulture)
    }
    $pad = '  ' * $Indent
    $innerPad = '  ' * ($Indent + 1)
    if ($Value -is [System.Array] -or $Value -is [Collections.IList]) {
        if ($Value.Count -eq 0) { return '[]' }
        $items = New-Object 'Collections.Generic.List[string]'
        foreach ($el in $Value) {
            $items.Add($innerPad + (ConvertTo-PrettyJson $el ($Indent + 1) $MaxDepth))
        }
        return "[`n" + ($items -join ",`n") + "`n$pad]"
    }
    if ($Value -is [Collections.IDictionary]) {
        if ((Get-DictCount $Value) -eq 0) { return '{}' }
        $pairs = New-Object 'Collections.Generic.List[string]'
        foreach ($entry in @(Get-DictEntries $Value)) {
            $pairs.Add($innerPad + (ConvertTo-JsonString $entry.Key) + ': ' + (ConvertTo-PrettyJson $entry.Value ($Indent + 1) $MaxDepth))
        }
        return "{`n" + ($pairs -join ",`n") + "`n$pad}"
    }
    if ($Value -is [pscustomobject]) {
        $props = @($Value.PSObject.Properties)
        if ($props.Count -eq 0) { return '{}' }
        $pairs = New-Object 'Collections.Generic.List[string]'
        foreach ($prop in $props) {
            $pairs.Add($innerPad + (ConvertTo-JsonString ([string]$prop.Name)) + ': ' + (ConvertTo-PrettyJson $prop.Value ($Indent + 1) $MaxDepth))
        }
        return "{`n" + ($pairs -join ",`n") + "`n$pad}"
    }
    throw "Unsupported JSON value type: $($Value.GetType().FullName)"
}

function ConvertTo-MutableJson([object]$Value, [int]$Depth = 0, [int]$MaxDepth = 96) {
    if ($Depth -gt $MaxDepth) { throw "Hook JSON nesting depth exceeds supported limit ($MaxDepth)" }
    if ($null -eq $Value) { return $null }
    if ($Value -is [string] -or $Value -is [bool] -or $Value -is [ValueType]) { return $Value }
    if ($Value -is [System.Array] -or $Value -is [Collections.IList]) {
        $list = New-Object 'Collections.ArrayList'
        foreach ($el in $Value) { $null = $list.Add((ConvertTo-MutableJson $el ($Depth + 1) $MaxDepth)) }
        return ,$list
    }
    if ($Value -is [Collections.IDictionary]) {
        $map = [ordered]@{}
        foreach ($entry in @(Get-DictEntries $Value)) {
            Set-DictValue $map $entry.Key (ConvertTo-MutableJson $entry.Value ($Depth + 1) $MaxDepth)
        }
        return $map
    }
    if ($Value -is [pscustomobject]) {
        $map = [ordered]@{}
        foreach ($prop in $Value.PSObject.Properties) {
            Set-DictValue $map ([string]$prop.Name) (ConvertTo-MutableJson $prop.Value ($Depth + 1) $MaxDepth)
        }
        return $map
    }
    throw "Unsupported JSON value type: $($Value.GetType().FullName)"
}

function Get-StateStopHookTargets([object]$State) {
    if ($null -eq $State) { return @() }
    $prop = $State.PSObject.Properties['stopHookTargets']
    if ($null -eq $prop -or $null -eq $prop.Value) { return @() }
    if ($prop.Value -is [string] -or -not ($prop.Value -is [System.Array] -or $prop.Value -is [Collections.IList])) {
        throw 'Invalid v2 stopHookTargets metadata'
    }
    return @($prop.Value | Where-Object { $null -ne $_ -and -not [string]::IsNullOrWhiteSpace([string]$_) } | ForEach-Object { [string]$_ })
}

function Test-IsJsonObject([object]$Value) {
    return ($null -ne $Value -and -not ($Value -is [string]) -and -not ($Value -is [System.Array] -or $Value -is [Collections.IList]) -and ($Value -is [Collections.IDictionary] -or $Value -is [pscustomobject]))
}

function Test-IsJsonArray([object]$Value) {
    return ($null -ne $Value -and -not ($Value -is [string]) -and ($Value -is [System.Array] -or $Value -is [Collections.IList]))
}

function Read-JsonObject([string]$Path) {
    $info = Read-FileInfo $Path
    if ([string]::IsNullOrWhiteSpace($info.Text)) {
        throw "Corrupted hook JSON (empty file): $Path"
    }
    try {
        $parsed = $info.Text | ConvertFrom-Json
    } catch {
        throw "Corrupted hook JSON ($($_.Exception.Message)): $Path"
    }
    if (-not (Test-IsJsonObject $parsed)) {
        throw "Hook JSON root must be an object: $Path"
    }
    return [pscustomobject]@{ Object = (ConvertTo-MutableJson $parsed); Bom = $info.Bom }
}

function Get-StopHookSpec([string]$HookName) {
    if ($HookName -ceq 'codex') {
        $cmd = 'powershell -NoProfile -ExecutionPolicy Bypass -File docs/engrelay/scripts/stop-hook.ps1 -HostFormat codex'
        $entry = [ordered]@{ hooks = @([ordered]@{ type = 'command'; command = $cmd }) }
        $canonical = ConvertTo-CanonicalJson $entry
        $entryBytes = $utf8.GetBytes($canonical)
        return [pscustomobject]@{
            path = '.codex/hooks.json'
            kind = 'hook-json'
            source = $null
            hookFormat = 'codex'
            managedKey = $cmd
            managedEntry = $entry
            managedEntryHash = (Get-Hash $entryBytes)
            managedEntryBytes = $entryBytes
            contentBytes = $null
        }
    }
    if ($HookName -ceq 'agy') {
        $cmd = 'powershell -NoProfile -ExecutionPolicy Bypass -File ../docs/engrelay/scripts/stop-hook.ps1 -HostFormat agy'
        $entry = [ordered]@{ Stop = @([ordered]@{ type = 'command'; command = $cmd }) }
        $canonical = ConvertTo-CanonicalJson $entry
        $entryBytes = $utf8.GetBytes($canonical)
        return [pscustomobject]@{
            path = '.agents/hooks.json'
            kind = 'hook-json'
            source = $null
            hookFormat = 'agy'
            managedKey = 'engrelay-stop'
            managedEntry = $entry
            managedEntryHash = (Get-Hash $entryBytes)
            managedEntryBytes = $entryBytes
            contentBytes = $null
        }
    }
    if ($HookName -ceq 'grok') {
        $cmd = 'powershell -NoProfile -ExecutionPolicy Bypass -File docs/engrelay/scripts/stop-hook.ps1 -HostFormat grok'
        $doc = [ordered]@{
            hooks = [ordered]@{
                Stop = @(
                    [ordered]@{
                        matcher = ''
                        hooks = @([ordered]@{ type = 'command'; command = $cmd })
                    }
                )
            }
        }
        $jsonText = (($doc | ConvertTo-Json -Depth 8) -replace "`r`n", "`n") + "`n"
        return [pscustomobject]@{
            path = '.grok/hooks/engrelay-stop.json'
            kind = 'file'
            source = $null
            contentBytes = $utf8.GetBytes($jsonText)
        }
    }
    throw "Unsupported StopHookTarget: $HookName"
}

function Get-PlanItemBytes([object]$Item) {
    if ($null -ne $Item.PSObject.Properties['contentBytes'] -and $null -ne $Item.contentBytes) {
        return [byte[]]$Item.contentBytes
    }
    return [IO.File]::ReadAllBytes($Item.source)
}

function Test-GroupContainsStopHook([object]$Group) {
    if (-not (Test-IsJsonObject $Group)) { return $false }
    $hooksEntry = Get-DictEntry $Group 'hooks'
    if (-not $hooksEntry.Found -or -not (Test-IsJsonArray $hooksEntry.Value)) { return $false }
    foreach ($h in $hooksEntry.Value) {
        if (Test-IsJsonObject $h) {
            $cmdEntry = Get-DictEntry $h 'command'
            if ($cmdEntry.Found -and ([string]$cmdEntry.Value -match '(?i)(?:^|[\s"''])(?:\.\.?[/\\])?docs[/\\]engrelay[/\\]scripts[/\\]stop-hook\.ps1(?:$|[\s"''])')) { return $true }
        }
    }
    return $false
}

function Test-GroupMatchesManagedKey([object]$Group, [string]$ManagedKey) {
    if (-not (Test-IsJsonObject $Group)) { return $false }
    $hooksEntry = Get-DictEntry $Group 'hooks'
    if (-not $hooksEntry.Found -or -not (Test-IsJsonArray $hooksEntry.Value) -or $hooksEntry.Value.Count -ne 1) { return $false }
    $h = $hooksEntry.Value[0]
    if (-not (Test-IsJsonObject $h)) { return $false }
    $cmdEntry = Get-DictEntry $h 'command'
    return ($cmdEntry.Found -and ([string]$cmdEntry.Value -ceq $ManagedKey))
}

function Format-HookJsonBytes([object]$Obj, [bool]$Bom) {
    $text = (ConvertTo-PrettyJson $Obj 0 96) + "`n"
    return (Encode-Text $text $Bom)
}

function Merge-HookJson([string]$Path, [object]$Item, [object]$ExistingRecord) {
    $existed = Test-Path -LiteralPath $Path -PathType Leaf
    $bom = $false
    if ($existed) {
        $parsedInfo = Read-JsonObject $Path
        $root = $parsedInfo.Object
        $bom = $parsedInfo.Bom
    } else {
        $root = [ordered]@{}
    }
    if ($Item.hookFormat -ceq 'agy') {
        $key = [string]$Item.managedKey
        $entryObj = Get-DictEntry $root $key
        if ($entryObj.Found) {
            if ($null -eq $ExistingRecord) {
                throw "Conflicting unmanaged hook key '$key' in $($Item.path)"
            }
            $actualHash = Get-Hash ($utf8.GetBytes((ConvertTo-CanonicalJson $entryObj.Value)))
            if ($actualHash -cne [string]$ExistingRecord.managedEntryHash) {
                throw "Managed hook drifted: $($Item.path)"
            }
            Set-DictValue $root $key (ConvertTo-MutableJson $Item.managedEntry)
        } elseif ($null -ne $ExistingRecord) {
            throw "Managed hook missing: $($Item.path)"
        } else {
            Set-DictValue $root $key (ConvertTo-MutableJson $Item.managedEntry)
        }
    } elseif ($Item.hookFormat -ceq 'codex') {
        $hooksEntry = Get-DictEntry $root 'hooks'
        if ($hooksEntry.Found) {
            if (-not (Test-IsJsonObject $hooksEntry.Value)) {
                throw "Invalid 'hooks' property type in $($Item.path)"
            }
            $hooksObj = $hooksEntry.Value
        } else {
            $hooksObj = [ordered]@{}
            Set-DictValue $root 'hooks' $hooksObj
        }
        $stopEntry = Get-DictEntry $hooksObj 'Stop'
        if ($stopEntry.Found) {
            if (-not (Test-IsJsonArray $stopEntry.Value)) {
                throw "Invalid 'hooks.Stop' property type in $($Item.path)"
            }
            $stopArr = $stopEntry.Value
        } else {
            $stopArr = New-Object 'Collections.ArrayList'
            Set-DictValue $hooksObj 'Stop' $stopArr
        }
        $managedIdx = -1
        for ($i = 0; $i -lt $stopArr.Count; $i++) {
            $group = $stopArr[$i]
            if ($null -ne $ExistingRecord -and (Test-GroupMatchesManagedKey $group ([string]$ExistingRecord.managedKey))) {
                if ($managedIdx -ge 0) { throw "Duplicate managed hook entries in $($Item.path)" }
                $actualHash = Get-Hash ($utf8.GetBytes((ConvertTo-CanonicalJson $group)))
                if ($actualHash -cne [string]$ExistingRecord.managedEntryHash) {
                    throw "Managed hook drifted: $($Item.path)"
                }
                $managedIdx = $i
            } elseif (Test-GroupContainsStopHook $group) {
                throw "Conflicting unmanaged stop-hook.ps1 entry in $($Item.path)"
            }
        }
        if ($null -ne $ExistingRecord) {
            if ($managedIdx -lt 0) { throw "Managed hook missing: $($Item.path)" }
            $stopArr[$managedIdx] = ConvertTo-MutableJson $Item.managedEntry
        } else {
            $null = $stopArr.Add((ConvertTo-MutableJson $Item.managedEntry))
        }
    } else {
        throw "Unsupported hook format: $($Item.hookFormat)"
    }
    return [pscustomobject]@{
        Bytes = (Format-HookJsonBytes $root $bom)
        HookFormat = [string]$Item.hookFormat
        ManagedKey = [string]$Item.managedKey
        ManagedEntryHash = [string]$Item.managedEntryHash
    }
}

function Test-HookJsonEntry([string]$Path, [object]$Record) {
    $parsedInfo = Read-JsonObject $Path
    $root = $parsedInfo.Object
    if ([string]$Record.hookFormat -ceq 'agy') {
        $key = [string]$Record.managedKey
        $entryObj = Get-DictEntry $root $key
        if (-not $entryObj.Found) { throw "Managed hook missing: $($Record.path)" }
        $actualHash = Get-Hash ($utf8.GetBytes((ConvertTo-CanonicalJson $entryObj.Value)))
        if ($actualHash -cne [string]$Record.managedEntryHash) {
            throw "Managed hook drifted: $($Record.path)"
        }
        return
    }
    if ([string]$Record.hookFormat -ceq 'codex') {
        $hooksEntry = Get-DictEntry $root 'hooks'
        if (-not $hooksEntry.Found -or -not (Test-IsJsonObject $hooksEntry.Value)) {
            throw "Managed hook drifted (missing hooks object): $($Record.path)"
        }
        $stopEntry = Get-DictEntry $hooksEntry.Value 'Stop'
        if (-not $stopEntry.Found -or -not (Test-IsJsonArray $stopEntry.Value)) {
            throw "Managed hook drifted (missing hooks.Stop array): $($Record.path)"
        }
        $found = 0
        foreach ($group in $stopEntry.Value) {
            if (Test-GroupMatchesManagedKey $group ([string]$Record.managedKey)) {
                $actualHash = Get-Hash ($utf8.GetBytes((ConvertTo-CanonicalJson $group)))
                if ($actualHash -cne [string]$Record.managedEntryHash) {
                    throw "Managed hook drifted: $($Record.path)"
                }
                $found++
            }
        }
        if ($found -ne 1) { throw "Managed hook missing or duplicated ($found): $($Record.path)" }
        return
    }
    throw "Unsupported hook format: $($Record.hookFormat)"
}

function Remove-HookJsonEntry([string]$Path, [object]$Record) {
    $parsedInfo = Read-JsonObject $Path
    $root = $parsedInfo.Object
    if ([string]$Record.hookFormat -ceq 'agy') {
        $key = [string]$Record.managedKey
        $entryObj = Get-DictEntry $root $key
        if (-not $entryObj.Found) { throw "Managed hook missing: $($Record.path)" }
        $actualHash = Get-Hash ($utf8.GetBytes((ConvertTo-CanonicalJson $entryObj.Value)))
        if ($actualHash -cne [string]$Record.managedEntryHash) {
            throw "Managed hook drifted: $($Record.path)"
        }
        Remove-DictKey $root $key
        if ((Get-DictCount $root) -eq 0) { return $null }
        return (Format-HookJsonBytes $root $parsedInfo.Bom)
    }
    if ([string]$Record.hookFormat -ceq 'codex') {
        $hooksEntry = Get-DictEntry $root 'hooks'
        if (-not $hooksEntry.Found -or -not (Test-IsJsonObject $hooksEntry.Value)) {
            throw "Managed hook drifted (missing hooks object): $($Record.path)"
        }
        $hooksObj = $hooksEntry.Value
        $stopEntry = Get-DictEntry $hooksObj 'Stop'
        if (-not $stopEntry.Found -or -not (Test-IsJsonArray $stopEntry.Value)) {
            throw "Managed hook drifted (missing hooks.Stop array): $($Record.path)"
        }
        $stopArr = $stopEntry.Value
        $keep = New-Object 'Collections.ArrayList'
        $removed = 0
        foreach ($group in $stopArr) {
            if (Test-GroupMatchesManagedKey $group ([string]$Record.managedKey)) {
                $actualHash = Get-Hash ($utf8.GetBytes((ConvertTo-CanonicalJson $group)))
                if ($actualHash -cne [string]$Record.managedEntryHash) {
                    throw "Managed hook drifted: $($Record.path)"
                }
                $removed++
            } else {
                $null = $keep.Add($group)
            }
        }
        if ($removed -ne 1) { throw "Managed hook missing or duplicated ($removed): $($Record.path)" }
        if ($keep.Count -eq 0) {
            Remove-DictKey $hooksObj 'Stop'
        } else {
            Set-DictValue $hooksObj 'Stop' $keep
        }
        if ((Get-DictCount $hooksObj) -eq 0) {
            Remove-DictKey $root 'hooks'
        }
        if ((Get-DictCount $root) -eq 0) { return $null }
        return (Format-HookJsonBytes $root $parsedInfo.Bom)
    }
    throw "Unsupported hook format: $($Record.hookFormat)"
}

function Get-BasePlan([ValidateSet('current','v2-legacy-10file','v2-legacy-no-stop-hook')][string]$V2Layout = 'current') {
    $payload = Join-Path $packageRoot 'payload'
    if (-not (Test-Path -LiteralPath $payload -PathType Container)) { throw 'Payload missing' }
    Assert-NoReparse $payload -AllowSourceCloud
    $items = New-Object 'Collections.Generic.List[object]'
    if ($script:resolvedProfile -eq 'v2') {
        $v2Root = Join-Path $payload 'docs/ai-collaboration/v2'
        $files = switch ($V2Layout) {
            'v2-legacy-no-stop-hook' {
                @('RULES.md','README.md','README.zh-CN.md','LICENSE','skills/engrelay/SKILL.md','templates/board.md','templates/wp.md','templates/project-config.md','scripts/doctor.ps1')
            }
            'v2-legacy-10file' {
                @('RULES.md','README.md','README.zh-CN.md','LICENSE','skills/engrelay/SKILL.md','templates/board.md','templates/wp.md','templates/project-config.md','scripts/doctor.ps1','scripts/stop-hook.ps1')
            }
            default {
                @('RULES.md','README.md','README.zh-CN.md','LICENSE','skills/engrelay/SKILL.md','templates/board.md','templates/wp.md','templates/project-config.md','scripts/common.ps1','scripts/doctor.ps1','scripts/stop-hook.ps1','scripts/relay-ctl.ps1','references/triage-protocol.md','references/change-review-and-archive.md','references/edge-cases.md')
            }
        }
        foreach ($relative in $files) {
            $source = Join-Path $v2Root $relative
            Assert-NoReparse $source -AllowSourceCloud
            if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "v2 source missing: $relative" }
            $items.Add([pscustomobject]@{path=('docs/engrelay/' + $relative);kind='file';source=$source})
        }
        $items.Add([pscustomobject]@{path='docs/engrelay.config.md';kind='project-document';source=(Join-Path $v2Root 'templates/project-config.md')})
        $items.Add([pscustomobject]@{path='AGENTS.md';kind='agents';source=(Join-Path $v2Root 'agent-rules.md')})
        $items.Add([pscustomobject]@{path='.gitignore';kind='gitignore';source=$null})
        return $items.ToArray()
    }
    if ($script:resolvedProfile -eq 'lite') {
        $liteRoot = Join-Path $payload 'docs/ai-collaboration/lite'
        $files = @('RULES.md','README.md','README.zh-CN.md','LICENSE','templates/project-config.md','templates/queue.md','templates/task.md','templates/handoff.md','scripts/validate-state.ps1','scripts/doctor.ps1')
        foreach ($relative in $files) {
            $source = Join-Path $liteRoot $relative
            Assert-NoReparse $source -AllowSourceCloud
            if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Lite source missing: $relative" }
            $items.Add([pscustomobject]@{path=('docs/engrelay-lite/' + $relative);kind='file';source=$source})
        }
        $items.Add([pscustomobject]@{path='docs/engrelay-lite.config.md';kind='project-document';source=(Join-Path $liteRoot 'templates/project-config.md')})
        $items.Add([pscustomobject]@{path='AGENTS.md';kind='agents';source=(Join-Path $liteRoot 'agent-rules.md')})
        $items.Add([pscustomobject]@{path='.gitignore';kind='gitignore';source=$null})
        return $items.ToArray()
    }
    foreach ($file in Get-ChildItem -LiteralPath $payload -Recurse -File) {
        Assert-NoReparse $file.FullName -AllowSourceCloud
        $relative = $file.FullName.Substring($payload.Length + 1).Replace('\', '/')
        if ($relative.StartsWith('docs/ai-collaboration/lite/', [StringComparison]::Ordinal) -or
            $relative.StartsWith('docs/ai-collaboration/v2/', [StringComparison]::Ordinal)) { continue }
        if ($relative -notmatch '^docs/ai-collaboration/' -and $relative -notin @(
            'docs/reviews/README.md', 'docs/solutions/README.md', 'docs/solutions/solution.template.md')) {
            throw "Unexpected payload file: $relative"
        }
        $items.Add([pscustomobject]@{ path = $relative; kind = 'file'; source = $file.FullName })
    }
    $rules = Join-Path $packageRoot 'agent-rules.md'
    Assert-NoReparse $rules -AllowSourceCloud
    $items.Add([pscustomobject]@{ path = 'AGENTS.md'; kind = 'agents'; source = $rules })
    $items.Add([pscustomobject]@{ path = '.gitignore'; kind = 'gitignore'; source = $null })
    return $items.ToArray()
}

function Get-Plan([string]$SelectedTarget, [string[]]$StopHooks = @(), [ValidateSet('current','v2-legacy-10file','v2-legacy-no-stop-hook')][string]$V2Layout = 'current') {
    if ($script:resolvedProfile -eq 'lite' -and $SelectedTarget -ne 'none') { throw 'Lite supports SkillTarget none only; use explicit RULES.md reading' }
    if ($SelectedTarget -ne 'none' -and -not $targets.ContainsKey($SelectedTarget)) { throw 'Invalid Skill target' }
    if ($script:resolvedProfile -ne 'v2' -and @($StopHooks).Count -gt 0) { throw 'StopHookTarget is supported for WorkflowProfile v2 only' }
    $items = New-Object 'Collections.Generic.List[object]'
    foreach ($item in @(Get-BasePlan -V2Layout $V2Layout)) {
        $items.Add($item)
        $copyPath = Get-SkillCopyPath ([string]$item.path) $SelectedTarget
        if ($null -ne $copyPath) { $items.Add([pscustomobject]@{ path = $copyPath; kind = 'file'; source = $item.source }) }
    }
    if ($script:resolvedProfile -eq 'v2' -and @($StopHooks).Count -gt 0) {
        foreach ($hookName in @($StopHooks)) {
            $items.Add((Get-StopHookSpec $hookName))
        }
    }
    return $items.ToArray()
}

function Write-InstallDiscoveryGuidance([string]$SelectedTarget) {
    if ($script:resolvedProfile -eq 'lite') {
        Write-Information 'WorkflowProfile: lite; SkillTarget: none; explicitly read docs/engrelay-lite/RULES.md and docs/engrelay-lite.config.md. No dedicated Skill or host discovery copies. Host loading=unknown.' -InformationAction Continue
        return
    }
    if ($script:resolvedProfile -eq 'v2') {
        $rulesFull = [IO.Path]::GetFullPath((Join-Path $ProjectRoot 'docs\engrelay\RULES.md'))
        $skillFull = [IO.Path]::GetFullPath((Join-Path $ProjectRoot 'docs\engrelay\skills\engrelay\SKILL.md'))
        Write-Information 'WorkflowProfile: v2' -InformationAction Continue
        Write-Information ("SkillTarget: " + $SelectedTarget) -InformationAction Continue
        Write-Information ("ProjectRoot: " + $ProjectRoot) -InformationAction Continue
        Write-Information ("Canonical Rules: " + $rulesFull) -InformationAction Continue
        Write-Information ("Canonical Skill: " + $skillFull) -InformationAction Continue
        if ($SelectedTarget -eq 'none') {
            Write-Information 'This install did not deploy package-managed host discovery copies for this target.' -InformationAction Continue
        }
        else {
            $discoveryRelative = ($targets[$SelectedTarget] + '/skills') -replace '/', '\'
            $discoveryFull = [IO.Path]::GetFullPath((Join-Path $ProjectRoot $discoveryRelative))
            Write-Information ("Package-managed discovery copies: " + $discoveryFull) -InformationAction Continue
        }
        $hookLabel = if (@($script:resolvedStopHookTargets).Count -gt 0) { ($script:resolvedStopHookTargets -join ',') } else { 'none' }
        Write-Information ("StopHookTarget: " + $hookLabel) -InformationAction Continue
        if (@($script:resolvedStopHookTargets).Count -gt 0) {
            Write-Information 'Host trust (Codex TUI, Grok --trust / /hooks-trust, Agy runtime) and live hook loading must be confirmed in a real host session.' -InformationAction Continue
        }
        Write-Information 'File placement does not prove host discovery or loading; confirm in an actual host session.' -InformationAction Continue
        return
    }
    $canonicalRelative = 'docs/ai-collaboration/skills/ai-collab-start/SKILL.md'
    $canonicalFull = [IO.Path]::GetFullPath((Join-Path $ProjectRoot ($canonicalRelative -replace '/', '\')))
    Write-Information ("SkillTarget: " + $SelectedTarget) -InformationAction Continue
    Write-Information ("ProjectRoot: " + $ProjectRoot) -InformationAction Continue
    Write-Information ("Canonical Skills: " + $canonicalFull) -InformationAction Continue
    if ($SelectedTarget -eq 'none') {
        Write-Information 'This install did not deploy package-managed host discovery copies for this target.' -InformationAction Continue
    }
    else {
        $discoveryRelative = ($targets[$SelectedTarget] + '/skills') -replace '/', '\'
        $discoveryFull = [IO.Path]::GetFullPath((Join-Path $ProjectRoot $discoveryRelative))
        Write-Information ("Package-managed discovery copies: " + $discoveryFull) -InformationAction Continue
    }
    Write-Information 'File placement does not prove host discovery or loading; confirm in an actual host session.' -InformationAction Continue
}

function Test-SafeRelative([string]$Relative) {
    return (-not [string]::IsNullOrWhiteSpace($Relative)) -and $Relative -notmatch '[:\\]' -and
        -not $Relative.StartsWith('/') -and $Relative -notmatch '(^|/)\.\.?(/|$)'
}

function Get-LegacyCatalogue {
    $path = Join-Path $packageRoot 'payload/docs/ai-collaboration/legacy-adoption.json'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw 'Legacy adoption catalogue missing' }
    try { $catalogue = (Read-FileInfo $path).Text | ConvertFrom-Json } catch { throw 'Invalid legacy adoption catalogue' }
    if ($catalogue.schemaVersion -ne 1 -or @($catalogue.profiles).Count -eq 0) { throw 'Invalid legacy adoption catalogue' }
    foreach ($profile in @($catalogue.profiles)) {
        if ([string]$profile.id -notmatch '^[A-Za-z0-9_.-]+$' -or @($profile.canonical).Count -eq 0) { throw 'Invalid legacy adoption profile' }
        $seen = @{}
        foreach ($item in @($profile.canonical)) {
            if (-not (Test-SafeRelative ([string]$item.path)) -or [string]$item.hash -notmatch '^[a-f0-9]{64}$' -or $seen.ContainsKey([string]$item.path)) { throw 'Invalid legacy adoption path or hash' }
            $seen[[string]$item.path] = $true
        }
        foreach ($item in @($profile.legacyEntries)) {
            if (-not (Test-SafeRelative ([string]$item.path)) -or [string]$item.hash -notmatch '^[a-f0-9]{64}$' -or [string]$item.marker -eq '') { throw 'Invalid legacy entry catalogue' }
        }
        foreach ($item in @($profile.legacyEntryChanges)) {
            if (-not (Test-SafeRelative ([string]$item.path)) -or [string]$item.fragmentHash -notmatch '^[a-f0-9]{64}$' -or [string]$item.marker -eq '') { throw 'Invalid legacy entry change catalogue' }
        }
    }
    return $catalogue
}

function Get-LegacyProfile {
    $catalogue = Get-LegacyCatalogue
    $supplementalOptionalPath = 'docs/solutions/solution.template.md'
    $matches = New-Object 'Collections.Generic.List[object]'
    $diagnostics = New-Object 'Collections.Generic.List[string]'
    foreach ($profile in @($catalogue.profiles)) {
        $matched = $true
        foreach ($item in @($profile.canonical)) {
            $path = Resolve-ProjectFile ([string]$item.path)
            if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
                if ([string]$item.path -eq $supplementalOptionalPath) { continue }
                $matched = $false; $diagnostics.Add("$($profile.id): missing $($item.path)"); break
            }
            if (-not (Test-CatalogueHash $path ([string]$item.hash))) { $matched = $false; $diagnostics.Add("$($profile.id): changed $($item.path)"); break }
        }
        foreach ($item in @($profile.legacyEntries)) {
            $path = Resolve-ProjectFile ([string]$item.path)
            if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { $matched = $false; $diagnostics.Add("$($profile.id): missing $($item.path)"); break }
        }
        if ($matched) { $matches.Add($profile) }
    }
    if ($matches.Count -ne 1) { throw "Legacy adoption requires one complete known profile; matched=$($matches.Count); conflicts=$($diagnostics -join ', ')" }
    return $matches[0]
}

function Get-LegacyEntryReplacement([string]$Path, [string]$Text, [string]$Mode, [string]$ExpectedFragmentHash) {
    $marker = '## Multi-Agent Collaboration Standard'
    $markerMatches = [regex]::Matches($Text, '(?m)^## Multi-Agent Collaboration Standard\s*$')
    if ($markerMatches.Count -ne 1) { throw "Known legacy entry is not unique: $Path" }
    $start = $markerMatches[0].Index
    $lineStart = $Text.LastIndexOf("`n", $start)
    $lineStart = if ($lineStart -lt 0) { 0 } else { $lineStart + 1 }
    $nextMatch = [regex]::Match($Text.Substring($lineStart + $marker.Length), '(?m)^##\s+')
    $endAt = if ($nextMatch.Success) { $lineStart + $marker.Length + $nextMatch.Index } else { $Text.Length }
    $fragment = $Text.Substring($lineStart, $endAt - $lineStart).TrimEnd("`r","`n") -replace "`r`n", "`n"
    if ((Get-Hash ($utf8.GetBytes($fragment))) -ne $ExpectedFragmentHash) { throw "Known legacy entry fragment differs from catalogue: $Path" }
    $prefix = $Text.Substring(0, $lineStart)
    $suffix = $Text.Substring($endAt)
    $insertion = Get-ManagedInsertion 'agents' ($prefix + $suffix) $Mode
    return [pscustomobject]@{ Bytes = Encode-Text ($prefix + $insertion + $suffix) ((Read-FileInfo $Path).Bom); Insertion = $insertion }
}

function Get-LegacyFragmentReplacement([string]$Path, [string]$Text, [object]$Entry) {
    $fragment = [string]$Entry.fragment
    if ([regex]::Matches(($Text -replace "`r`n", "`n"), [regex]::Escape($fragment)).Count -ne 1) { throw "Known legacy host fragment is not unique: $Path" }
    $normalized = $fragment -replace "`r`n", "`n"
    if ((Get-Hash ($utf8.GetBytes($normalized))) -ne [string]$Entry.fragmentHash) { throw "Known legacy host fragment catalogue mismatch: $Path" }
    $index = $Text.IndexOf($fragment, [StringComparison]::Ordinal)
    if ($index -lt 0) { $index = $Text.IndexOf($fragment.Replace("`n", "`r`n"), [StringComparison]::Ordinal) }
    if ($index -lt 0) { throw "Known legacy host fragment is not present: $Path" }
    $length = if ($Text.Substring($index).StartsWith($fragment)) { $fragment.Length } else { $fragment.Replace("`n", "`r`n").Length }
    $prefix = $Text.Substring(0, $index); $suffix = $Text.Substring($index + $length)
    if ($suffix.StartsWith("`r`n")) { $suffix = $suffix.Substring(2) } elseif ($suffix.StartsWith("`n")) { $suffix = $suffix.Substring(1) }
    return [pscustomobject]@{ Bytes = Encode-Text ($prefix + [string]$Entry.replacement + $suffix) ((Read-FileInfo $Path).Bom); BeforeHash = Get-Hash ([IO.File]::ReadAllBytes($Path)); FragmentHash = [string]$Entry.fragmentHash }
}

function Assert-NoRetiredResidualActivation([object]$Profile) {
    if ([string]$Profile.id -ne 'retired-notice-2026-10') { return }
    $paths = @('AGENTS.md','CLAUDE.md','QWEN.md','IFLOW.md','GEMINI.md')
    $oldHandoff = '- Multi-agent handoff: read `docs/ai-collaboration/README.md` only when switching roles, handing work to another agent, or generating `.ai/handoff.md`.'
    foreach ($relative in $paths) {
        $path = Resolve-ProjectFile $relative
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { continue }
        $text = Read-Text $path
        if ($text.Contains($begin) -or $text.Contains($end) -or
            $text -match '(?im)^##\s+Multi-Agent Collaboration Standard\s*$' -or
            $text.Contains($oldHandoff)) {
            throw "Retired profile has residual legacy activation: $relative"
        }
    }
}

# Source-only registry of trusted v1 layouts. Unknown v1 versions are refused;
# nothing here is learned from a manifest or recalculated using new source bytes.
function Get-SupportedLayouts {
    $registryPath = Join-Path $PSScriptRoot 'supported-layouts.json'
    if (-not (Test-Path -LiteralPath $registryPath -PathType Leaf)) { throw 'Supported layout registry missing' }
    try { $registry = (Read-FileInfo $registryPath).Text | ConvertFrom-Json } catch { throw 'Invalid supported layout registry' }
    $entries = @(Get-StateValue $registry 'supportedPreviousLayouts' $null | Where-Object { $null -ne $_ })
    if ((Get-StateValue $registry 'schemaVersion') -ne 1 -or $entries.Count -eq 0) { throw 'Invalid supported layout registry' }
    foreach ($entry in $entries) {
        $fingerprints = @(Get-StateValue $entry 'deploymentFingerprints' | ForEach-Object { [string]$_ })
        if ([string](Get-StateValue $entry 'packageVersion') -notmatch '^\d+\.\d+\.\d+$' -or $fingerprints.Count -eq 0 -or
            @($fingerprints | Where-Object { $_ -notmatch '^[a-f0-9]{64}$' }).Count -gt 0 -or
            $null -eq $entry.PSObject.Properties['additions'] -or $null -eq $entry.PSObject.Properties['retirements']) { throw 'Invalid supported layout registry' }
        $seen = @{}
        foreach ($item in @(Get-StateValue $entry 'paths')) {
            if (-not (Test-SafeRelative ([string]$item.path)) -or [string]$item.kind -notin @('file', 'agents', 'gitignore') -or
                $seen.ContainsKey([string]$item.path)) { throw 'Invalid supported layout registry' }
            $seen[[string]$item.path] = $true
        }
    }
    return $entries
}

function Get-LayoutMap([object[]]$Items) {
    $map = @{}
    foreach ($item in @($Items)) { $map[[string]$item.path] = [string]$item.kind }
    return $map
}

function Test-V2PlanMatch([object]$State, [string]$SelectedTarget, [string[]]$StateHooks, [object[]]$Plan) {
    $expected = @{}; foreach ($item in $Plan) { $expected[$item.path] = $item }
    $entries = @(Get-StateValue $State 'deploymentSet' @())
    $seen = @{}
    foreach ($entry in $entries) {
        $path = [string](Get-StateValue $entry 'path' '')
        if (-not $expected.ContainsKey($path) -or $seen.ContainsKey($path)) { return $false }
        $item = $expected[$path]
        $source = if ($null -eq $item.source) { '-' } else { $item.source.Substring($packageRoot.Length + 1).Replace('\','/') }
        $size = [string](Get-StateValue $entry 'bytes' '')
        if ($path -cne $item.path -or [string](Get-StateValue $entry 'source' '') -cne $source -or [string](Get-StateValue $entry 'kind' '') -cne $item.kind -or
            [string](Get-StateValue $entry 'sha256' '') -cnotmatch '^[a-f0-9]{64}$' -or $size -notmatch '^(0|[1-9][0-9]{0,14})$') { return $false }
        $seen[$path] = $true
    }
    if ($seen.Count -ne $expected.Count) { return $false }
    if ((Get-ProfileFingerprint $State.packageVersion $script:resolvedProfile $SelectedTarget $entries $StateHooks) -cne [string](Get-StateValue $State 'deploymentFingerprint' '')) {
        return $false
    }
    return $true
}

# The layout a manifest claims is verified here, never inferred from the manifest's own records.
# v1 needs the trusted original registry; v2 binds its fixed profile and deployment set.
function Get-InstalledLayout([object]$State) {
    $selectedTarget = [string](Get-StateValue $State 'skillTarget' 'none')
    if ($selectedTarget -ne 'none' -and -not $targets.ContainsKey($selectedTarget)) { throw 'Invalid Skill target' }
    if ($State.version -eq 2) {
        $rawHooksProp = $State.PSObject.Properties['stopHookTargets']
        $stateHooks = @()
        if ($null -ne $rawHooksProp -and $null -ne $rawHooksProp.Value) {
            if ($rawHooksProp.Value -is [string] -or -not ($rawHooksProp.Value -is [System.Array] -or $rawHooksProp.Value -is [Collections.IList])) {
                throw 'Invalid v2 stopHookTargets metadata'
            }
            $seenHooks = @{}
            $hookList = New-Object 'Collections.Generic.List[string]'
            foreach ($h in @($rawHooksProp.Value)) {
                $hs = [string]$h
                if ($hs -cnotin @('agy', 'codex', 'grok') -or $seenHooks.ContainsKey($hs)) {
                    throw 'Invalid v2 stopHookTargets entry'
                }
                $seenHooks[$hs] = $true
                $hookList.Add($hs)
            }
            $stateHooks = $hookList.ToArray()
            if ($script:resolvedProfile -cne 'v2' -and $stateHooks.Count -gt 0) {
                throw 'StopHookTarget is supported for WorkflowProfile v2 only'
            }
        }
        $plan = @(Get-Plan $selectedTarget $stateHooks)
        if (Test-V2PlanMatch $State $selectedTarget $stateHooks $plan) {
            return [pscustomobject]@{Kind='current';Version=$State.packageVersion;Entry=$null;Base=$plan;Map=(Get-LayoutMap $plan)}
        }
        if ($script:resolvedProfile -ceq 'v2') {
            $prior10Plan = @(Get-Plan $selectedTarget $stateHooks -V2Layout 'v2-legacy-10file')
            if (Test-V2PlanMatch $State $selectedTarget $stateHooks $prior10Plan) {
                return [pscustomobject]@{Kind='prior-v2';Version=$State.packageVersion;Entry=$null;Base=$prior10Plan;Map=(Get-LayoutMap $prior10Plan)}
            }
            if ($stateHooks.Count -eq 0) {
                $priorPlan = @(Get-Plan $selectedTarget @() -V2Layout 'v2-legacy-no-stop-hook')
                if (Test-V2PlanMatch $State $selectedTarget @() $priorPlan) {
                    return [pscustomobject]@{Kind='prior-v2';Version=$State.packageVersion;Entry=$null;Base=$priorPlan;Map=(Get-LayoutMap $priorPlan)}
                }
            }
        }
        throw 'Invalid v2 deployment fingerprint or layout'
    }
    $claimed = Get-StateValue $State 'packageVersion'
    if ($null -ne $claimed -and -not [string]::IsNullOrWhiteSpace([string]$claimed)) {
        $entry = @(Get-SupportedLayouts | Where-Object { [string](Get-StateValue $_ 'packageVersion') -eq [string]$claimed }) | Select-Object -First 1
        if ($null -ne $entry) {
            $acceptedFingerprints = @(Get-StateValue $entry 'deploymentFingerprints' | ForEach-Object { [string]$_ })
            if ($acceptedFingerprints -notcontains [string](Get-StateValue $State 'deploymentFingerprint')) {
                throw "Installed packageVersion $claimed does not match its verified layout fingerprint; retain backups and reconcile manually"
            }
            $expanded = New-Object 'Collections.Generic.List[object]'
            foreach ($item in @(Get-StateValue $entry 'paths')) {
                $expanded.Add([pscustomobject]@{ path = [string]$item.path; kind = [string]$item.kind })
                $copyPath = Get-SkillCopyPath ([string]$item.path) $selectedTarget
                if ($null -ne $copyPath) { $expanded.Add([pscustomobject]@{ path = $copyPath; kind = 'file' }) }
            }
            return [pscustomobject]@{ Kind = 'supported'; Version = [string]$claimed; Entry = $entry
                Base = @(Get-StateValue $entry 'paths'); Map = (Get-LayoutMap $expanded.ToArray()) }
        }
    }
    throw 'Unknown v1 installation: a trusted original layout and fingerprint are required; retain the original package and backups'
}

function New-ManifestRecord([string]$Path, [string]$Kind, [string]$Hash, [bool]$Preexisting, [string]$BeforeHash, [string]$Backup, [string]$Insertion) {
    return [pscustomobject]@{ path = $Path; kind = $Kind; hash = $Hash; preexisting = $Preexisting
        beforeHash = $BeforeHash; backup = $Backup; insertion = $Insertion }
}

function Assert-NoFileAncestor([string]$Path) {
    $cursor = Split-Path -Parent $Path
    while ($cursor.Length -gt $ProjectRoot.Length) {
        if (Test-Path -LiteralPath $cursor -PathType Leaf) { throw "Cannot create a managed path below an existing file: $cursor" }
        $cursor = Split-Path -Parent $cursor
    }
}

# Complete read-only preflight for Upgrade and CheckVersion. It validates the registered
# transition, the common files, the added paths and the retired paths before any write.
function Get-UpgradePlan([object]$State) {
    $selectedTarget = [string](Get-StateValue $State 'skillTarget' 'none')
    $stateHooks = @(Get-StateStopHookTargets $State)
    $candidatePlan = @(Get-Plan $selectedTarget $stateHooks)
    $candidateByPath = @{}
    foreach ($item in $candidatePlan) { $candidateByPath[[string]$item.path] = $item }
    $layout = $script:installedLayout
    if ($layout.Kind -eq 'supported') {
        $candidateBase = @(Get-BasePlan)
        $candidateBaseMap = Get-LayoutMap $candidateBase
        $installedBaseMap = Get-LayoutMap $layout.Base
        $addedBase = @($candidateBase | Where-Object { -not $installedBaseMap.ContainsKey([string]$_.path) } | ForEach-Object { [string]$_.path } | Sort-Object)
        $retiredBase = @($layout.Base | Where-Object { -not $candidateBaseMap.ContainsKey([string]$_.path) } | ForEach-Object { [string]$_.path } | Sort-Object)
        $declaredAdded = @(Get-StateValue $layout.Entry 'additions' | ForEach-Object { [string]$_ } | Sort-Object)
        $declaredRetired = @(Get-StateValue $layout.Entry 'retirements' | ForEach-Object { [string]$_ } | Sort-Object)
        if (($addedBase -join "`n") -ne ($declaredAdded -join "`n")) {
            throw "Manifest layout does not match this package: additions from $($layout.Version) are not the registered set"
        }
        if (($retiredBase -join "`n") -ne ($declaredRetired -join "`n")) {
            throw "Manifest layout does not match this package: retirements from $($layout.Version) are not the registered set"
        }
        foreach ($item in @($layout.Base)) {
            $path = [string]$item.path
            if ($candidateBaseMap.ContainsKey($path) -and $candidateBaseMap[$path] -ne [string]$item.kind) {
                throw "Manifest layout does not match this package: kind changed for $path"
            }
        }
    }
    $planned = @{}
    $records = New-Object 'Collections.Generic.List[object]'
    $recovery = New-Object 'Collections.Generic.List[object]'
    $created = New-Object 'Collections.Generic.List[string]'
    $retired = New-Object 'Collections.Generic.List[string]'
    $deletes = New-Object 'Collections.Generic.List[string]'
    $modeValue = Get-StateValue $State 'workflowMode'
    $mode = if ($null -eq $modeValue) { 'default' } else { ([string]$modeValue).ToLowerInvariant() }
    foreach ($record in @($State.files)) {
        $relative = [string]$record.path
        $path = Resolve-ProjectFile $relative
        if ([string]$record.kind -eq 'project-document') {
            if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Project configuration missing: $relative; restore the project-owned content before Upgrade" }
            $records.Add($record)
            continue
        }
        $currentBytes = [IO.File]::ReadAllBytes($path)
        $currentHash = Get-Hash $currentBytes
        $recovery.Add([pscustomobject]@{ path = $relative; hash = $currentHash; bytes = [Convert]::ToBase64String($currentBytes) })
        if (-not $candidateByPath.ContainsKey($relative)) {
            if ([string]$record.kind -ne 'file') { throw "Managed block retirement is not supported: $relative" }
            if ($currentHash -ne [string]$record.hash) { throw "Owned file drifted: $relative" }
            $retired.Add($relative)
            if (-not [bool]$record.preexisting) { $deletes.Add($path) }
            continue
        }
        $item = $candidateByPath[$relative]
        if ([string]$item.kind -ne [string]$record.kind) {
            throw 'Existing installation layout is not supported by this package; use original package for migration'
        }
        if ([string]$record.kind -eq 'file') {
            $source = Get-PlanItemBytes $item
            $sourceHash = Get-Hash $source
            if ([string](Get-StateValue $record 'adoption' '') -eq 'project-document') {
                if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Project document missing: $relative" }
                $keep = New-ManifestRecord $relative 'file' $currentHash $true ([string]$record.beforeHash) ([string]$record.backup) $null
                $keep | Add-Member -MemberType NoteProperty -Name adoption -Value 'project-document'
                $keep | Add-Member -MemberType NoteProperty -Name legacyProfile -Value ([string](Get-StateValue $record 'legacyProfile' ''))
                $records.Add($keep)
                continue
            }
            $adoptedCanonical = [string](Get-StateValue $record 'adoption' '') -eq 'canonical-legacy'
            if ([bool]$record.preexisting -and -not $adoptedCanonical -and $currentHash -ne $sourceHash) { throw "Refusing to overwrite preexisting file: $relative" }
            if ($currentHash -ne [string]$record.hash -and $currentHash -ne $sourceHash) { throw "Owned file drifted: $relative" }
            if ($currentHash -ne $sourceHash) { $planned[$relative] = $source }
            $next = New-ManifestRecord $relative 'file' $sourceHash ([bool]$record.preexisting) ([string]$record.beforeHash) ([string]$record.backup) $null
            foreach ($n in @('adoption','legacyProfile')) { $v = Get-StateValue $record $n $null; if ($null -ne $v) { $next | Add-Member -MemberType NoteProperty -Name $n -Value $v } }
            $records.Add($next)
        }
        elseif ([string]$record.kind -eq 'hook-json') {
            $merged = Merge-HookJson $path $item $record
            $planned[$relative] = $merged.Bytes
            $next = New-ManifestRecord $relative 'hook-json' (Get-Hash $merged.Bytes) ([bool]$record.preexisting) ([string]$record.beforeHash) ([string]$record.backup) $null
            $next | Add-Member -MemberType NoteProperty -Name hookFormat -Value $merged.HookFormat
            $next | Add-Member -MemberType NoteProperty -Name managedKey -Value $merged.ManagedKey
            $next | Add-Member -MemberType NoteProperty -Name managedEntryHash -Value $merged.ManagedEntryHash
            $records.Add($next)
        }
        else {
            $replacement = Get-ManagedReplacement $record $path $mode
            $planned[$relative] = $replacement.Bytes
            $records.Add((New-ManifestRecord $relative ([string]$record.kind) (Get-Hash $replacement.Bytes) ([bool]$record.preexisting) ([string]$record.beforeHash) ([string]$record.backup) $replacement.Insertion))
        }
    }
    foreach ($item in $candidatePlan) {
        $relative = [string]$item.path
        if ($layout.Map.ContainsKey($relative)) { continue }
        if ([string]$item.kind -ne 'file') { throw "Added managed block is not supported: $relative" }
        $path = Resolve-ProjectFile $relative
        Assert-NoFileAncestor $path
        $source = Get-PlanItemBytes $item
        $sourceHash = Get-Hash $source
        if (Test-Path -LiteralPath $path -PathType Leaf) {
            $existing = [IO.File]::ReadAllBytes($path)
            if ((Get-Hash $existing) -ne $sourceHash) { throw "Refusing to overwrite preexisting file: $relative" }
            $records.Add((New-ManifestRecord $relative 'file' $sourceHash $true (Get-Hash $existing) ([Convert]::ToBase64String($existing)) $null))
        }
        else {
            $planned[$relative] = $source
            $created.Add($relative)
            $records.Add((New-ManifestRecord $relative 'file' $sourceHash $false (Get-Hash ([byte[]]@())) '' $null))
        }
    }
    return [pscustomobject]@{ Records = $records.ToArray(); Planned = $planned; Recovery = $recovery.ToArray()
        Created = $created.ToArray(); Retired = $retired.ToArray(); Deletes = $deletes.ToArray() }
}


function Get-Snapshot {
    if (-not (Test-Path -LiteralPath $snapshotPath -PathType Leaf)) { throw 'snapshot.json missing' }
    try { $snapshot = (Read-FileInfo $snapshotPath).Text | ConvertFrom-Json } catch { throw 'Invalid snapshot.json' }
    if ($snapshot.schemaVersion -ne 1 -or [string]::IsNullOrWhiteSpace([string]$snapshot.packageVersion) -or
        [string]$snapshot.packageVersion -notmatch '^\d+\.\d+\.\d+$') { throw 'Invalid package snapshot metadata' }
    return $snapshot
}

function Assert-PackageIntegrity {
    $snapshot = Get-Snapshot
    $listed = @{}
    foreach ($entry in @($snapshot.files)) {
        if ($null -eq $entry -or [string]::IsNullOrWhiteSpace([string]$entry.path) -or
            -not (Test-SafeRelative ([string]$entry.path)) -or $entry.path -eq 'snapshot.json' -or
            [string]$entry.sha256 -notmatch '^[a-fA-F0-9]{64}$' -or [string]$entry.bytes -notmatch '^(0|[1-9][0-9]{0,14})$' -or
            $listed.ContainsKey($entry.path)) { throw 'Invalid snapshot file list' }
        $path = Join-Path $packageRoot ($entry.path.Replace('/', '\'))
        Assert-NoReparse $path -AllowSourceCloud
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Snapshot file missing: $($entry.path)" }
        $bytes = [IO.File]::ReadAllBytes($path)
        if ($bytes.Length -ne [int64]$entry.bytes -or
            (Get-Hash $bytes) -ne ([string]$entry.sha256).ToLowerInvariant()) { throw "Package integrity mismatch: $($entry.path)" }
        $listed[$entry.path] = $true
    }
    $actual = @(Get-ChildItem -LiteralPath $packageRoot -Recurse -File |
        ForEach-Object { $_.FullName.Substring($packageRoot.Length + 1).Replace('\', '/') } |
        Where-Object { $_ -ne 'snapshot.json' -and $_ -notmatch '(^|/)(\.git|\.ai)(/|$)' })
    if (@($actual | Where-Object { -not $listed.ContainsKey($_) }).Count -gt 0 -or
        @($listed.Keys | Where-Object { $_ -notin $actual }).Count -gt 0) { throw 'Package file set differs from snapshot' }
    return $snapshot
}

function Get-LegacyDeploymentFingerprint([object]$Snapshot) {
    # Ordinal path order keeps the fingerprint identical on PowerShell 7 and Windows PowerShell 5.1.
    # Culture-sorted 1.2.0 fingerprints are recorded per host in supported-layouts.json.
    $lines = New-Object 'Collections.Generic.List[string]'
    $lines.Add('packageVersion=' + [string]$Snapshot.packageVersion)
    $selected = @($Snapshot.files | Where-Object { $_.path -eq 'agent-rules.md' -or $_.path -like 'payload/*' })
    $paths = [string[]]@($selected | ForEach-Object { [string]$_.path })
    [Array]::Sort($paths, [StringComparer]::Ordinal)
    foreach ($path in $paths) {
        $entry = @($selected | Where-Object { [string]$_.path -ceq $path })[0]
        $lines.Add(([string]$entry.path) + '|' + ([string]$entry.sha256).ToLowerInvariant() + '|' + [string]$entry.bytes)
    }
    return Get-Hash ($utf8.GetBytes(($lines -join [Environment]::NewLine)))
}

function Get-DeploymentSet([object]$Snapshot, [string]$SelectedTarget, [string[]]$StopHooks = @()) {
    $sourceEntries = @{}; foreach ($entry in $Snapshot.files) { $sourceEntries[[string]$entry.path] = $entry }
    foreach ($item in @(Get-Plan $SelectedTarget $StopHooks)) {
        $source = if ($null -eq $item.source) { '-' } else { $item.source.Substring($packageRoot.Length + 1).Replace('\','/') }
        if ($source -eq '-') {
            if ($item.kind -eq 'file' -and $null -ne $item.PSObject.Properties['contentBytes'] -and $null -ne $item.contentBytes) {
                $hash = Get-Hash ([byte[]]$item.contentBytes)
                $size = [int64]([byte[]]$item.contentBytes).Length
            } elseif ($item.kind -eq 'hook-json') {
                $hash = [string]$item.managedEntryHash
                $size = [int64]([byte[]]$item.managedEntryBytes).Length
            } else {
                $hash = Get-Hash ([byte[]]@()); $size = 0
            }
        }
        else {
            if (-not $sourceEntries.ContainsKey($source)) { throw "Deployment source missing from inventory: $source" }
            $hash = [string]$sourceEntries[$source].sha256; $size = [int64]$sourceEntries[$source].bytes
        }
        [pscustomobject]@{source=$source;path=$item.path;kind=$item.kind;sha256=$hash;bytes=$size}
    }
}

function Get-ProfileFingerprint([string]$Version, [string]$Profile, [string]$SelectedTarget, [object[]]$Entries, [string[]]$StopHooks = @()) {
    $lines = New-Object 'Collections.Generic.List[string]'
    $headers = New-Object 'Collections.Generic.List[string]'
    $headers.Add('deployment-v2')
    $headers.Add('packageVersion=' + $Version)
    $headers.Add('workflowProfile=' + $Profile)
    $headers.Add('skillTarget=' + $SelectedTarget)
    if (@($StopHooks).Count -gt 0) {
        $headers.Add('stopHookTargets=' + ($StopHooks -join ','))
    }
    foreach ($header in $headers) { $lines.Add($header) }
    $paths = [string[]]@($Entries | ForEach-Object { [string]$_.path }); [Array]::Sort($paths,[StringComparer]::Ordinal)
    foreach ($path in $paths) {
        $entry = @($Entries | Where-Object { [string]$_.path -ceq $path })[0]
        $lines.Add($entry.source+'|'+$entry.path+'|'+$entry.kind+'|'+$entry.sha256+'|'+[string]$entry.bytes)
    }
    return Get-Hash ($utf8.GetBytes(($lines -join "`n")))
}

function Get-DeploymentFingerprint([object]$Snapshot) {
    return Get-ProfileFingerprint $Snapshot.packageVersion $script:resolvedProfile $SkillTarget @(Get-DeploymentSet $Snapshot $SkillTarget $script:resolvedStopHookTargets) $script:resolvedStopHookTargets
}

function Get-VersionParts([string]$Version) {
    if ($Version -notmatch '^(\d+)\.(\d+)\.(\d+)$') { return $null }
    return @([int]$Matches[1], [int]$Matches[2], [int]$Matches[3])
}

function Compare-Version([string]$A, [string]$B) {
    $aa = Get-VersionParts $A; $bb = Get-VersionParts $B
    if ($null -eq $aa -or $null -eq $bb) { throw 'Package version is not semantic' }
    foreach ($i in 0..2) {
        if ($aa[$i] -lt $bb[$i]) { return -1 }
        if ($aa[$i] -gt $bb[$i]) { return 1 }
    }
    return 0
}

function Read-State {
    $script:installedLayout = $null
    Assert-NoReparse $manifestPath
    if (-not (Test-Path -LiteralPath $manifestPath)) { return $null }
    $state = (Read-Text $manifestPath) | ConvertFrom-Json
    if ($state.version -notin @(1,2) -or $state.projectRoot -ne $ProjectRoot -or $state.phase -notin @('installed', 'inactive')) {
        throw 'Invalid, moved or interrupted installation manifest; retain backups and reconcile manually'
    }
    if ($state.version -eq 2) {
        $profile = [string](Get-StateValue $state 'workflowProfile' '')
        if ($profile -cnotin @('v2','full','lite') -or [string](Get-StateValue $state 'workflowMode' '') -cnotin @('optional','default','disabled') -or
            [string](Get-StateValue $state 'packageVersion' '') -notmatch '^\d+\.\d+\.\d+$' -or $null -eq (Get-StateValue $state 'skillTarget' $null)) { throw 'Invalid v2 workflow profile or metadata' }
        $script:resolvedProfile = $profile
    }
    else {
        $script:resolvedProfile = 'full'
    }
    $script:installedLayout = Get-InstalledLayout $state
    $allowedLayout = $script:installedLayout.Map
    $seen = @{}
    foreach ($record in @($state.files)) {
        $allowedKind = if ($allowedLayout.ContainsKey([string]$record.path)) { $allowedLayout[[string]$record.path] } else { $null }
        if ($null -eq $allowedKind -or $seen.ContainsKey($record.path) -or
            $record.kind -ne $allowedKind -or $record.hash -notmatch '^[a-f0-9]{64}$' -or
            $record.preexisting -isnot [bool]) { throw 'Manifest file record is not allowed' }
        $seen[$record.path] = $true
        $null = Resolve-ProjectFile $record.path
          if ($record.kind -eq 'project-document') {
              $validProjectDoc = ($script:resolvedProfile -eq 'lite' -and $record.path -ceq 'docs/engrelay-lite.config.md') -or
                  ($script:resolvedProfile -eq 'v2' -and $record.path -ceq 'docs/engrelay.config.md')
              if ($state.version -ne 2 -or -not $validProjectDoc -or
                  $null -ne (Get-StateValue $record 'adoption' $null) -or $null -ne (Get-StateValue $record 'backup' $null) -or
                  $null -ne (Get-StateValue $record 'insertion' $null) -or $null -ne (Get-StateValue $record 'legacyProfile' $null)) { throw 'Invalid project-document ownership record' }
              continue
          }
        if ($record.preexisting) {
            $before = [Convert]::FromBase64String($record.backup)
            if ((Get-Hash $before) -ne $record.beforeHash) { throw 'Corrupt original backup' }
        }
        $adoption = Get-StateValue $record 'adoption' $null
        if ($null -ne $adoption -and [string]$adoption -notin @('canonical-legacy','project-document','legacy-entry')) { throw 'Invalid adoption record' }
        if ($null -ne $adoption -and [string]$record.legacyProfile -notmatch '^[A-Za-z0-9_.-]+$') { throw 'Invalid adoption profile' }
        if ($null -ne $adoption) {
            if (-not [bool]$record.preexisting) { throw 'Adoption record must retain a preexisting file' }
            $catalogue = Get-LegacyCatalogue
            $profile = @($catalogue.profiles | Where-Object { [string]$_.id -eq [string]$record.legacyProfile }) | Select-Object -First 1
            if ($null -eq $profile) { throw 'Adoption profile is not in the trusted catalogue' }
            $knownCount = if ([string]$adoption -eq 'canonical-legacy') { @($profile.canonical | Where-Object { [string]$_.path -eq [string]$record.path }).Count } elseif ([string]$adoption -eq 'legacy-entry') { @($profile.legacyEntries | Where-Object { [string]$_.path -eq [string]$record.path }).Count } else { @($profile.projectDocuments | Where-Object { [string]$_ -eq [string]$record.path }).Count }
            if ([int]$knownCount -ne 1) { throw 'Adoption record path is not allowed by its trusted profile' }
            if ([string]$adoption -eq 'legacy-entry' -and [string]$record.kind -ne 'agents') { throw 'Legacy entry adoption kind is invalid' }
            if ([string]$adoption -in @('canonical-legacy','project-document') -and [string]$record.kind -ne 'file') { throw 'File adoption kind is invalid' }
        }
        if ($record.kind -eq 'hook-json') {
            $hookFormat = [string](Get-StateValue $record 'hookFormat' '')
            $managedKey = [string](Get-StateValue $record 'managedKey' '')
            $managedEntryHash = [string](Get-StateValue $record 'managedEntryHash' '')
            if ($state.version -ne 2 -or $script:resolvedProfile -cne 'v2' -or
                $hookFormat -cnotin @('codex', 'agy') -or [string]::IsNullOrWhiteSpace($managedKey) -or
                $managedEntryHash -cnotmatch '^[a-f0-9]{64}$') {
                throw 'Invalid hook-json ownership record'
            }
            continue
        }
        if ($record.kind -ne 'file') {
            if ([string]::IsNullOrEmpty($record.insertion) -or $record.insertion.IndexOf($begin) -lt 0 -or
                $record.insertion.IndexOf($end) -lt 0) { throw 'Invalid managed block record' }
        }
    }
    $seenLegacyChanges = @{}
    foreach ($change in @(Get-StateValue $state 'legacyEntryChanges' @())) {
        $changePath = [string]$change.path
        if ([string]$change.kind -ne 'legacy-entry' -or $changePath -notmatch '^(QWEN|IFLOW)\.md$' -or $seenLegacyChanges.ContainsKey($changePath) -or [string]$change.legacyProfile -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$' -or [string]$change.hash -notmatch '^[a-f0-9]{64}$' -or [string]$change.fragmentHash -notmatch '^[a-f0-9]{64}$' -or [string]$change.beforeHash -notmatch '^[a-f0-9]{64}$' -or [string]::IsNullOrWhiteSpace([string]$change.backup)) { throw 'Invalid legacy entry change record' }
        $seenLegacyChanges[$changePath] = $true
        $catalogue = Get-LegacyCatalogue; $profile = @($catalogue.profiles | Where-Object { [string]$_.id -eq [string]$change.legacyProfile }) | Select-Object -First 1
        if ($null -eq $profile -or @($profile.legacyEntryChanges | Where-Object { [string]$_.path -eq $changePath -and [string]$_.fragmentHash -eq [string]$change.fragmentHash }).Count -ne 1) { throw 'Legacy entry change is not trusted by catalogue' }
        $before = [Convert]::FromBase64String([string]$change.backup)
        if ((Get-Hash $before) -ne [string]$change.beforeHash) { throw 'Corrupt legacy entry original backup' }
        $resolvedChangePath = Resolve-ProjectFile $changePath
        if (-not (Test-Path -LiteralPath $resolvedChangePath -PathType Leaf)) { throw "Legacy entry change path missing: $changePath" }
    }
    if ($seen.Count -eq 0 -or $seen.Count -ne $allowedLayout.Count) { throw 'Manifest layout does not match this package' }
    return $state
}

function Save-State($State) {
    Write-Bytes $manifestPath ($utf8.GetBytes(($State | ConvertTo-Json -Depth 8)))
}

function Get-StateValue([object]$State, [string]$Name, [object]$Default = $null) {
    $property = $State.PSObject.Properties[$Name]
    if ($null -eq $property) { return $Default }
    return $property.Value
}

function Set-StateValue([object]$State, [string]$Name, [object]$Value) {
    $property = $State.PSObject.Properties[$Name]
    if ($null -eq $property) { $State | Add-Member -MemberType NoteProperty -Name $Name -Value $Value }
    else { $property.Value = $Value }
}

function Assert-Installed($State, [switch]$AllowMissingNew) {
    foreach ($record in @($State.files)) {
        $path = Resolve-ProjectFile $record.path
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
            if ($AllowMissingNew -and $record.kind -eq 'project-document') { continue }
            if ($AllowMissingNew -and -not $record.preexisting -and $record.kind -eq 'file') { continue }
            throw "Installed file missing: $($record.path)"
        }
        if ($record.kind -eq 'project-document') { continue }
        if ($record.kind -eq 'hook-json') {
            Test-HookJsonEntry $path $record
        }
        elseif ($record.kind -eq 'file') {
            if ([string](Get-StateValue $record 'adoption' '') -eq 'project-document') {
                if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Project document missing: $($record.path)" }
                continue
            }
            if ((Get-Hash ([IO.File]::ReadAllBytes($path))) -ne $record.hash) {
                throw "Modified installed file: $($record.path)"
            }
        }
        else {
            $text = Read-Text $path
            if ([regex]::Matches($text, [regex]::Escape($begin)).Count -ne 1 -or
                [regex]::Matches($text, [regex]::Escape($end)).Count -ne 1 -or
                -not $text.Contains($record.insertion)) { throw "Managed block drifted: $($record.path)" }
        }
    }
}

function Get-Newline([string]$Text) {
    if ($Text.Contains([char]13 + [char]10)) { return [char]13 + [char]10 }
    return [char]10
}

function Get-ManagedInsertion([string]$Kind, [string]$Text, [string]$Mode, [string]$ExistingInsertion = '') {
    $newline = Get-Newline $Text
    $prefix = ''
    if ($ExistingInsertion -and ($ExistingInsertion.StartsWith([char]13 + [char]10) -or $ExistingInsertion.StartsWith([char]10))) {
        $prefix = $newline
    } elseif ($Text.Length -gt 0 -and -not $Text.EndsWith([char]10)) {
        $prefix = $newline
    }
    if ($Kind -eq 'agents') {
        $rulesRelative = if ($script:resolvedProfile -eq 'lite') { 'payload/docs/ai-collaboration/lite/agent-rules.md' } elseif ($script:resolvedProfile -eq 'v2') { 'payload/docs/ai-collaboration/v2/agent-rules.md' } else { 'agent-rules.md' }
        $canonical = (Read-FileInfo (Join-Path $packageRoot $rulesRelative)).Text.TrimEnd([char]13, [char]10) -replace '\r?\n', $newline
        $body = '## ai-collaboration Workflow policy' + $newline +
            '- WorkflowMode: ' + $Mode + $newline +
            '- WorkflowProfile: ' + $script:resolvedProfile + $newline +
            '- Package version: ' + [string]((Get-Snapshot).packageVersion) + $newline +
            '- This declaration controls the project default; an explicit task choice takes precedence.' + $newline + $newline + $canonical
    } else {
        $body = '.ai/' + $newline + '.ai-collaboration-install/'
    }
    return $prefix + $begin + $newline + $body + $newline + $end + $newline
}

function Get-ManagedReplacement([object]$Record, [string]$Path, [string]$Mode) {
    $info = Read-FileInfo $Path
    $index = $info.Text.IndexOf([string]$Record.insertion, [StringComparison]::Ordinal)
    if ($index -lt 0) { throw "Managed block drifted: $($Record.path)" }
    $newInsertion = Get-ManagedInsertion $Record.kind $info.Text $Mode ([string]$Record.insertion)
    $text = $info.Text.Substring(0, $index) + $newInsertion +
        $info.Text.Substring($index + $Record.insertion.Length)
    return [pscustomobject]@{ Bytes = (Encode-Text $text $info.Bom); Insertion = $newInsertion }
}

if (-not (Test-Path -LiteralPath $ProjectRoot -PathType Container)) { throw 'ProjectRoot must be an existing directory' }
if ($ProjectRoot -eq [IO.Path]::GetPathRoot($ProjectRoot).TrimEnd('\', '/')) { throw 'A drive root is not a project' }
Assert-NoReparse $ProjectRoot
$separator = [IO.Path]::DirectorySeparatorChar
if ($ProjectRoot -eq $packageRoot -or $ProjectRoot.StartsWith($packageRoot + $separator, [StringComparison]::OrdinalIgnoreCase) -or
    $packageRoot.StartsWith($ProjectRoot + $separator, [StringComparison]::OrdinalIgnoreCase)) { throw 'Project/package overlap is not allowed' }
$state = Read-State
$requestedStopHooks = @(Resolve-StopHookTargets $StopHookTarget)
if ($null -eq $state -and $Action -eq 'Adopt' -and -not $PSBoundParameters.ContainsKey('WorkflowProfile')) { $script:resolvedProfile = 'full' }
if ($null -eq $state -and $PSBoundParameters.ContainsKey('WorkflowProfile')) { $script:resolvedProfile = $WorkflowProfile }
$reinstallInactive = $null -ne $state -and $state.phase -eq 'inactive' -and $Action -eq 'Install'
if ($reinstallInactive -and $PSBoundParameters.ContainsKey('WorkflowProfile')) { $script:resolvedProfile = $WorkflowProfile }
if ($null -ne $state -and -not $reinstallInactive -and $PSBoundParameters.ContainsKey('WorkflowProfile') -and $WorkflowProfile -cne $script:resolvedProfile) { throw 'WorkflowProfile conflict: preserve evidence, coordinate project entries, then use protected Uninstall/Install to switch; tasks are never migrated automatically' }
if ($null -ne $state) {
    $installedTarget = [string](Get-StateValue $state 'skillTarget' 'none')
    if (-not $reinstallInactive -and $PSBoundParameters.ContainsKey('SkillTarget') -and $SkillTarget -cne $installedTarget) { throw 'Uninstall before changing the Skill target' }
    if (-not $reinstallInactive -or -not $PSBoundParameters.ContainsKey('SkillTarget')) { $SkillTarget = $installedTarget }
    $installedStopHooks = @(Get-StateStopHookTargets $state)
    if (-not $reinstallInactive -and $PSBoundParameters.ContainsKey('StopHookTarget') -and (($requestedStopHooks -join ',') -cne ($installedStopHooks -join ','))) {
        throw 'Uninstall before changing StopHookTarget'
    }
    if (-not $reinstallInactive) {
        $script:resolvedStopHookTargets = $installedStopHooks
    } elseif ($PSBoundParameters.ContainsKey('StopHookTarget')) {
        $script:resolvedStopHookTargets = $requestedStopHooks
    } else {
        $script:resolvedStopHookTargets = @()
    }
} else {
    $script:resolvedStopHookTargets = $requestedStopHooks
}
if ($script:resolvedProfile -eq 'lite' -and $SkillTarget -ne 'none') { throw 'Lite supports SkillTarget none only; use explicit RULES.md reading' }
if ($script:resolvedProfile -ne 'v2' -and @($script:resolvedStopHookTargets).Count -gt 0) { throw 'StopHookTarget is supported for WorkflowProfile v2 only' }
if ($Action -eq 'Adopt' -and $script:resolvedProfile -eq 'lite') { throw 'Private Lite adoption is unsupported; preserve its inputs and coordinate entries before a clean install' }
if ($Action -eq 'Adopt' -and $script:resolvedProfile -eq 'v2') { throw 'Private v2 adoption is unsupported; preserve its inputs and coordinate entries before a clean install' }
function Get-DiscoveredCustomStopHooks([string]$Root, [string[]]$ManagedTargets = @()) {
    $managedStopRegex = '(?i)(?:^|[\s"''])(?:\.\.?[/\\])?docs[/\\]engrelay[/\\]scripts[/\\]stop-hook\.ps1(?:$|[\s"''])'
    $found = New-Object 'Collections.Generic.List[string]'
    $total = 0
    foreach ($rel in @('.codex/hooks.json', '.agents/hooks.json')) {
        $full = Resolve-ProjectFile $rel
        if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { continue }
        try {
            $parsed = (Read-JsonObject $full).Object
        } catch {
            $found.Add("$rel (invalid-json)")
            continue
        }
        $cnt = 0
        if ($rel -ceq '.codex/hooks.json') {
            $he = Get-DictEntry $parsed 'hooks'
            if ($he.Found -and (Test-IsJsonObject $he.Value)) {
                $se = Get-DictEntry $he.Value 'Stop'
                if ($se.Found -and (Test-IsJsonArray $se.Value)) {
                    foreach ($grp in @($se.Value)) {
                        if (-not (Test-IsJsonObject $grp)) { continue }
                        $ie = Get-DictEntry $grp 'hooks'
                        if (-not $ie.Found -or -not (Test-IsJsonArray $ie.Value)) { continue }
                        foreach ($entry in @($ie.Value)) {
                            if (-not (Test-IsJsonObject $entry)) { continue }
                            $ce = Get-DictEntry $entry 'command'
                            $cmdVal = if ($ce.Found) { [string]$ce.Value } else { '' }
                            $isManaged = ($ManagedTargets -contains 'codex') -and ($cmdVal -match $managedStopRegex)
                            if ($cmdVal -and -not $isManaged) { $cnt++ }
                        }
                    }
                }
            }
        } else {
            foreach ($de in @(Get-DictEntries $parsed)) {
                if ([string]$de.Key -ceq 'engrelay-stop' -and ($ManagedTargets -contains 'agy')) { continue }
                if (-not (Test-IsJsonObject $de.Value)) { continue }
                $se = Get-DictEntry $de.Value 'Stop'
                if ($se.Found -and (Test-IsJsonArray $se.Value)) {
                    foreach ($entry in @($se.Value)) {
                        if (-not (Test-IsJsonObject $entry)) { continue }
                        $ce = Get-DictEntry $entry 'command'
                        $cmdVal = if ($ce.Found) { [string]$ce.Value } else { '' }
                        $isManaged = ($ManagedTargets -contains 'agy') -and ($cmdVal -match $managedStopRegex)
                        if ($cmdVal -and -not $isManaged) { $cnt++ }
                    }
                }
            }
        }
        if ($cnt -gt 0) { $total += $cnt; $found.Add("$rel ($cnt)") }
    }
    $rootFull = [IO.Path]::GetFullPath($Root).TrimEnd('\', '/')
    $grokDir = [IO.Path]::GetFullPath((Join-Path $rootFull '.grok/hooks'))
    if (-not $grokDir.StartsWith($rootFull + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Path escapes project: .grok/hooks'
    }
    Assert-NoReparse $grokDir
    if (Test-Path -LiteralPath $grokDir -PathType Container) {
        foreach ($gf in @(Get-ChildItem -LiteralPath $grokDir -Filter '*.json' -File)) {
            if ($gf.Name -ceq 'engrelay-stop.json' -and ($ManagedTargets -contains 'grok')) { continue }
            $relGf = '.grok/hooks/' + $gf.Name
            $null = Resolve-ProjectFile $relGf
            try { $parsed = (Read-JsonObject $gf.FullName).Object } catch { $found.Add("$relGf (invalid-json)"); continue }
            $cnt = 0
            $he = Get-DictEntry $parsed 'hooks'
            if ($he.Found -and (Test-IsJsonObject $he.Value)) {
                $se = Get-DictEntry $he.Value 'Stop'
                if ($se.Found -and (Test-IsJsonArray $se.Value)) {
                    foreach ($grp in @($se.Value)) {
                        if (-not (Test-IsJsonObject $grp)) { continue }
                        $ie = Get-DictEntry $grp 'hooks'
                        if (-not $ie.Found -or -not (Test-IsJsonArray $ie.Value)) { continue }
                        foreach ($entry in @($ie.Value)) {
                            if (-not (Test-IsJsonObject $entry)) { continue }
                            $ce = Get-DictEntry $entry 'command'
                            $cmdVal = if ($ce.Found) { [string]$ce.Value } else { '' }
                            $isManaged = ($ManagedTargets -contains 'grok') -and ($cmdVal -match $managedStopRegex)
                            if ($cmdVal -and -not $isManaged) { $cnt++ }
                        }
                    }
                }
            }
            if ($cnt -gt 0) { $total += $cnt; $found.Add("$relGf ($cnt)") }
        }
    }
    return [pscustomobject]@{ Count = $total; Paths = @($found.ToArray()) }
}

if ($Preview -and $Action -ne 'Adopt' -and -not ($script:resolvedProfile -ceq 'v2' -and $Action -in @('Install', 'Upgrade'))) { throw 'Preview is supported only for Adopt or v2 Install/Upgrade; no files written' }

if ($Action -eq 'CheckVersion') {
    $snapshot = Assert-PackageIntegrity
    Write-Output ('WorkflowProfile=' + $script:resolvedProfile)
    $available = [string]$snapshot.packageVersion
    if ($null -eq $state) {
        Write-Output "Available packageVersion=$available; installed=not-installed; upgrade=install"
        return
    }
    if ($state.phase -eq 'inactive') {
        $inactiveVersion = Get-StateValue $state 'packageVersion' 'unknown'
        Write-Output "Available packageVersion=$available; installed=$inactiveVersion; state=inactive; upgrade=install"
        return
    }
    if ($state.phase -eq 'installed') { Assert-Installed $state }
    $installedVersion = Get-StateValue $state 'packageVersion'
    $installed = if ($null -eq $installedVersion -or [string]::IsNullOrWhiteSpace([string]$installedVersion)) { 'unknown' } else { [string]$installedVersion }
    $modeValue = Get-StateValue $state 'workflowMode'
    $mode = if ($null -eq $modeValue) { 'default (legacy)' } else { [string]$modeValue }
    if ($installed -eq 'unknown') {
        try { $null = Get-UpgradePlan $state }
        catch {
            Write-Output "Available packageVersion=$available; installed=unknown; workflowMode=$mode; upgrade=not-possible ($($_.Exception.Message))"
            return
        }
        Write-Output "Available packageVersion=$available; installed=unknown; workflowMode=$mode; upgrade=allowed (same layout only)"
        return
    }
    $cmp = Compare-Version $available $installed
    if ($cmp -lt 0) { throw "Refusing implicit downgrade: installed $installed is newer than package $available" }
    if ($cmp -eq 0 -and ([string](Get-StateValue $state 'deploymentFingerprint') -ne (Get-DeploymentFingerprint $snapshot))) {
        throw 'Same packageVersion has a different deployment fingerprint; use the matching package'
    }
    if ($cmp -gt 0) {
        try { $null = Get-UpgradePlan $state }
        catch {
            Write-Output "Available packageVersion=$available; installed=$installed; workflowMode=$mode; upgrade=not-possible ($($_.Exception.Message))"
            return
        }
    }
    $upgrade = if ($cmp -gt 0) { 'available' } else { 'current' }
    Write-Output "Available packageVersion=$available; installed=$installed; workflowMode=$mode; upgrade=$upgrade"
    return
}

if ($Action -in @('Install', 'Adopt', 'Upgrade', 'SetMode')) {
    $snapshot = Assert-PackageIntegrity
    $packageVersion = [string]$snapshot.packageVersion
    $deploymentFingerprint = Get-DeploymentFingerprint $snapshot
    $snapshotFingerprint = Get-Hash ([IO.File]::ReadAllBytes($snapshotPath))
}

if ($Action -eq 'Status') {
    Write-Output ('WorkflowProfile=' + $script:resolvedProfile)
    if ($null -eq $state) { Write-Output 'Not installed' }
    elseif ($state.phase -eq 'inactive') {
        $inactiveValue = Get-StateValue $state 'packageVersion'
        $inactiveVersion = if ($null -eq $inactiveValue) { 'unknown' } else { [string]$inactiveValue }
        Write-Output "Inactive (packageVersion=$inactiveVersion)"
    }
    else {
        Assert-Installed $state
        $versionValue = Get-StateValue $state 'packageVersion'
        $version = if ($null -eq $versionValue) { 'unknown' } else { [string]$versionValue }
        $modeValue = Get-StateValue $state 'workflowMode'
        $mode = if ($null -eq $modeValue) { 'default (legacy)' } else { [string]$modeValue }
        $hookSuffix = if ($script:resolvedProfile -ceq 'v2') {
            $sh = @(Get-StateStopHookTargets $state)
            '; StopHookTarget=' + $(if ($sh.Count -gt 0) { $sh -join ',' } else { 'none' })
        } else { '' }
        Write-Output "Installed (managed files checked); packageVersion=$version; workflowMode=$mode; Skill target=$([string](Get-StateValue $state 'skillTarget' 'none'))$hookSuffix"
    }
    return
}

if ($Action -eq 'Install') {
    if ($null -ne $state -and $state.phase -eq 'installed') {
        Assert-Installed $state
        if ($PSBoundParameters.ContainsKey('SkillTarget') -and $SkillTarget -ne $state.skillTarget) {
            throw 'Uninstall before changing the Skill target'
        }
        Write-Output 'Already installed (no writes)'
        return
    }
    $records = New-Object 'Collections.Generic.List[object]'
    $plannedBytes = @{}
    if ($null -eq $state -or $script:resolvedProfile -eq 'lite') {
        $liteDirectory = Join-Path $ProjectRoot 'docs/engrelay-lite'
        if (($null -eq $state -or [string](Get-StateValue $state 'workflowProfile' 'full') -ne 'lite') -and (Test-Path -LiteralPath $liteDirectory)) { throw 'Unmanaged Lite directory: preserve inputs and coordinate the old entry before a clean install' }
        $entryPath = Resolve-ProjectFile 'AGENTS.md'
        if ($null -eq $state -and (Test-Path -LiteralPath $entryPath -PathType Leaf) -and (Read-Text $entryPath) -match '(?i)EngRelay-Lite|engrelay-lite/|engrelay-lite\.config|\.ai/engrelay-lite') { throw 'Unmanaged Lite entry: preserve and coordinate project-owned instructions before installing' }
    }
    if ($null -eq $state -or $script:resolvedProfile -eq 'v2') {
        $v2Directory = Join-Path $ProjectRoot 'docs/engrelay'
        if (($null -eq $state -or [string](Get-StateValue $state 'workflowProfile' 'full') -ne 'v2') -and (Test-Path -LiteralPath $v2Directory)) { throw 'Unmanaged v2 directory: preserve inputs and coordinate the old entry before a clean install' }
        $v2Config = Resolve-ProjectFile 'docs/engrelay.config.md'
        if (($null -eq $state -or [string](Get-StateValue $state 'workflowProfile' 'full') -ne 'v2') -and (Test-Path -LiteralPath $v2Config)) { throw 'Unmanaged v2 config: preserve and coordinate docs/engrelay.config.md before a clean install' }
        $entryPath = Resolve-ProjectFile 'AGENTS.md'
        if ($null -eq $state -and (Test-Path -LiteralPath $entryPath -PathType Leaf) -and (Read-Text $entryPath) -match '(?i)docs/engrelay/RULES\.md|docs/engrelay\.config\.md|\.ai/relay/|EngRelay v2') { throw 'Unmanaged v2 entry: preserve and coordinate project-owned instructions before installing' }
    }
    foreach ($item in Get-Plan $SkillTarget $script:resolvedStopHookTargets) {
        $path = Resolve-ProjectFile $item.path
        Assert-NoFileAncestor $path
        $existed = Test-Path -LiteralPath $path -PathType Leaf
        [byte[]]$before = @()
        if ($existed) { $before = [IO.File]::ReadAllBytes($path) }
        $insertion = $null
        if ($item.kind -eq 'project-document') {
            $after = if ($existed) { $before } else { [IO.File]::ReadAllBytes($item.source) }
            if (-not $existed) { $plannedBytes[$item.path] = $after }
            $records.Add([pscustomobject]@{path=$item.path;kind='project-document';hash=(Get-Hash $after);preexisting=[bool]$existed})
            continue
        }
        if ($item.kind -eq 'hook-json') {
            $merged = Merge-HookJson $path $item $null
            $plannedBytes[$item.path] = $merged.Bytes
            $rec = [pscustomobject]@{
                path = $item.path; kind = 'hook-json'; hash = (Get-Hash $merged.Bytes); preexisting = [bool]$existed
                beforeHash = (Get-Hash $before); backup = [Convert]::ToBase64String($before); insertion = $null
                hookFormat = $merged.HookFormat; managedKey = $merged.ManagedKey; managedEntryHash = $merged.ManagedEntryHash
            }
            $records.Add($rec)
            continue
        }
        if ($item.kind -eq 'file') {
            [byte[]]$after = Get-PlanItemBytes $item
            if ($existed -and (Get-Hash $before) -ne (Get-Hash $after)) { throw "Refusing differing existing file: $($item.path)" }
        }
        else {
            $info = if ($existed) { Read-FileInfo $path } else { [pscustomobject]@{ Text = ''; Bom = $false } }
            $text = $info.Text
            if ($text.Contains($begin) -or $text.Contains($end)) { throw "Unmanaged or partial markers: $($item.path)" }
            if ($item.kind -eq 'agents' -and $text -match '(?im)^##\s+Multi-Agent Collaboration Standard\s*$') {
                throw 'Unmanaged legacy rules detected; follow README legacy migration before installing'
            }
            $insertion = Get-ManagedInsertion $item.kind $text $WorkflowMode
            [byte[]]$after = Encode-Text ($text + $insertion) $info.Bom
        }
        $plannedBytes[$item.path] = $after
        $records.Add([pscustomobject]@{
            path = $item.path; kind = $item.kind; hash = (Get-Hash $after); preexisting = [bool]$existed
            beforeHash = (Get-Hash $before); backup = [Convert]::ToBase64String($before); insertion = $insertion
        })
    }
    if ($Preview -and $script:resolvedProfile -ceq 'v2') {
        $custom = Get-DiscoveredCustomStopHooks $ProjectRoot @()
        $hookList = if (@($script:resolvedStopHookTargets).Count -gt 0) { ($script:resolvedStopHookTargets -join ',') } else { 'none' }
        $customDesc = if ($custom.Paths.Count -gt 0) { ($custom.Paths -join ', ') } else { 'none' }
        Write-Output "Install preview: profile=v2; plannedWrites=$($plannedBytes.Keys.Count); tracked=$($records.Count); stopHookTargets=$hookList; discoveredCustomStopHooks=$($custom.Count) [$customDesc]; no files written"
        if ($custom.Count -gt 0 -and @($script:resolvedStopHookTargets).Count -gt 0) {
            Write-Output 'Notice: Existing custom Stop hooks detected; choose one blocking Stop hook entry to avoid duplicate blocks. Custom scripts are preserved and never auto-deleted.'
        }
        return
    }
    # Persist recovery bytes before touching project-owned content. An interrupted
    # run is refused on the next invocation rather than silently claimed complete.
    if ($null -ne $state) {
        $history = Join-Path $stateRoot ('manifest-inactive-' + [guid]::NewGuid().ToString('N') + '.json')
        Write-Bytes $history ([IO.File]::ReadAllBytes($manifestPath))
    }
    $state = [pscustomobject]@{ version = 2; workflowProfile = $script:resolvedProfile; deploymentSet = @(Get-DeploymentSet $snapshot $SkillTarget $script:resolvedStopHookTargets); projectRoot = $ProjectRoot; packageVersion = $packageVersion
        packageSource = $packageRoot; snapshotFingerprint = $snapshotFingerprint
        deploymentFingerprint = $deploymentFingerprint; workflowMode = $WorkflowMode
        skillTarget = $SkillTarget; phase = 'installing'; files = $records.ToArray() }
    if ($script:resolvedProfile -ceq 'v2') {
        $state | Add-Member -MemberType NoteProperty -Name stopHookTargets -Value ([string[]]@($script:resolvedStopHookTargets))
    }
    Save-State $state
    foreach ($record in $state.files) {
        if ($record.kind -eq 'project-document' -and $record.preexisting) { continue }
        if ($record.kind -eq 'file' -and $record.preexisting) { continue }
        Write-Bytes (Resolve-ProjectFile $record.path) $plannedBytes[$record.path]
    }
    $state.phase = 'installed'
    Save-State $state
    Write-Output ('Installed: ' + $state.files.Count + ' tracked files; Skill target ' + $SkillTarget + '; WorkflowMode ' + $WorkflowMode)
    Write-InstallDiscoveryGuidance $SkillTarget
    return
}

if ($Action -eq 'Adopt') {
    if ($null -ne $state) { throw 'Cannot adopt a project with an existing installation manifest; use Upgrade or reconcile the retained state' }
    if ((Test-Path -LiteralPath (Join-Path $ProjectRoot 'docs/engrelay')) -or (Test-Path -LiteralPath (Resolve-ProjectFile 'docs/engrelay.config.md'))) {
        throw 'Unmanaged v2 layout: preserve private v2 inputs and coordinate project-owned entry text before adopting'
    }
    $profile = Get-LegacyProfile
    Assert-NoRetiredResidualActivation $profile
    $canonical = @{}
    foreach ($item in @($profile.canonical)) { $canonical[[string]$item.path] = [string]$item.hash }
    $legacyEntries = @{}
    foreach ($item in @($profile.legacyEntries)) { $legacyEntries[[string]$item.path] = [string]$item.hash }
    $plan = @(Get-Plan $SkillTarget)
    $records = New-Object 'Collections.Generic.List[object]'
    $legacyChanges = New-Object 'Collections.Generic.List[object]'
    $plannedBytes = @{}
    foreach ($item in $plan) {
        $relative = [string]$item.path
        $path = Resolve-ProjectFile $relative
        $existed = Test-Path -LiteralPath $path -PathType Leaf
        [byte[]]$before = @()
        if ($existed) { [byte[]]$before = [IO.File]::ReadAllBytes($path) }
        $adoption = $null
        $insertion = $null
        if ($relative -in @('docs/reviews/README.md','docs/solutions/README.md') -and $existed) {
            $after = $before; $adoption = 'project-document'
        } elseif ($item.kind -eq 'agents' -and $existed) {
            $text = Read-Text $path
            if ($legacyEntries.ContainsKey($relative)) {
                $entry = @($profile.legacyEntries | Where-Object { [string]$_.path -eq $relative })[0]
                $replacement = Get-LegacyEntryReplacement $path $text $WorkflowMode ([string]$entry.fragmentHash)
                $after = $replacement.Bytes; $insertion = $replacement.Insertion; $adoption = 'legacy-entry'
            } else {
                if ($text.Contains($begin) -or $text.Contains($end) -or
                    $text -match '(?im)^##\s+Multi-Agent Collaboration Standard\s*$') {
                    throw "Residual legacy or partial managed markers: $relative"
                }
                $insertion = Get-ManagedInsertion 'agents' $text $WorkflowMode
                [byte[]]$after = Encode-Text ($text + $insertion) (Read-FileInfo $path).Bom
            }
        } elseif ($item.kind -eq 'file' -and $existed) {
            if (-not $canonical.ContainsKey($relative) -or -not (Test-CatalogueHash $path $canonical[$relative])) { throw "Known legacy file does not match catalogue: $relative" }
            [byte[]]$after = [IO.File]::ReadAllBytes($item.source); $adoption = 'canonical-legacy'
        } elseif ($item.kind -eq 'file') {
            [byte[]]$after = [IO.File]::ReadAllBytes($item.source)
        } else {
            $info = if ($existed) { Read-FileInfo $path } else { [pscustomobject]@{ Text = ''; Bom = $false } }
            if ($info.Text.Contains($begin) -or $info.Text.Contains($end)) { throw "Unmanaged or partial markers: $relative" }
            $insertion = Get-ManagedInsertion $item.kind $info.Text $WorkflowMode
            [byte[]]$after = Encode-Text ($info.Text + $insertion) $info.Bom
        }
        $plannedBytes[$relative] = $after
        $records.Add([pscustomobject]@{ path=$relative; kind=[string]$item.kind; hash=(Get-Hash $after); preexisting=[bool]$existed
            beforeHash=(Get-Hash $before); backup=[Convert]::ToBase64String($before); insertion=$insertion; adoption=$adoption; legacyProfile=[string]$profile.id })
    }
    foreach ($entry in @($profile.legacyEntryChanges)) {
        $relative = [string]$entry.path; $path = Resolve-ProjectFile $relative
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Known legacy host entry is missing: $relative" }
        $before = [IO.File]::ReadAllBytes($path)
        $whole = @($profile.legacyEntries | Where-Object { [string]$_.path -eq $relative })[0]
        if ($null -eq $whole) { throw "Known legacy host entry is not registered in catalogue: $relative" }
        $replacement = Get-LegacyFragmentReplacement $path (Read-Text $path) $entry
        $plannedBytes[$relative] = $replacement.Bytes
        $legacyChanges.Add([pscustomobject]@{ path=$relative; kind='legacy-entry'; beforeHash=$replacement.BeforeHash; backup=[Convert]::ToBase64String($before); fragmentHash=$replacement.FragmentHash; hash=(Get-Hash $replacement.Bytes); legacyProfile=[string]$profile.id })
    }
    if ($Preview) {
        Write-Output "Adoption preview: profile=$($profile.id); tracked=$($records.Count); legacyEntryChanges=$($legacyChanges.Count); writes=$(@($plannedBytes.Keys).Count); no files written"
        return
    }
    $state = [pscustomobject]@{ version=2; workflowProfile=$script:resolvedProfile; deploymentSet=@(Get-DeploymentSet $snapshot $SkillTarget); projectRoot=$ProjectRoot; packageVersion=$packageVersion; packageSource=$packageRoot
        snapshotFingerprint=$snapshotFingerprint; deploymentFingerprint=$deploymentFingerprint; workflowMode=$WorkflowMode; skillTarget=$SkillTarget
        phase='adopting'; adoptionProfile=[string]$profile.id; legacyEntryChanges=$legacyChanges.ToArray(); files=$records.ToArray() }
    Save-State $state
    foreach ($record in @($state.files)) {
        if ($record.adoption -eq 'project-document') { continue }
        Write-Bytes (Resolve-ProjectFile $record.path) $plannedBytes[$record.path]
    }
    foreach ($change in @($state.legacyEntryChanges)) { Write-Bytes (Resolve-ProjectFile $change.path) $plannedBytes[$change.path] }
    $state.phase = 'installed'
    Save-State $state
    Write-Output "Adopted legacy profile=$($profile.id); tracked files=$($state.files.Count); WorkflowMode=$WorkflowMode"
    return
}

if ($null -eq $state) { Write-Output 'Not installed by this package; use README legacy migration'; return }
if ($Action -eq 'SetMode') {
    if ($state.phase -eq 'inactive') { throw 'Cannot change mode on an inactive installation; install again' }
    Assert-Installed $state
    $planned = @{}
    foreach ($record in @($state.files)) {
        if ($record.kind -eq 'agents') {
            $path = Resolve-ProjectFile $record.path
            $info = Read-FileInfo $path
            $index = $info.Text.IndexOf([string]$record.insertion, [StringComparison]::Ordinal)
            if ($index -lt 0 -or [string]$record.insertion -notmatch '(?m)^- WorkflowMode: (optional|default|disabled)\r?$') {
                throw 'SetMode requires an installed 1.1.0 managed policy; run Upgrade first'
            }
            $updatedInsertion = [regex]::Replace([string]$record.insertion,
                '(?m)^(- WorkflowMode: )(optional|default|disabled)(\r?)$',
                { param($m) $m.Groups[1].Value + $WorkflowMode + $m.Groups[3].Value })
            $replacement = [pscustomobject]@{
                Bytes = Encode-Text ($info.Text.Substring(0, $index) + $updatedInsertion +
                    $info.Text.Substring($index + $record.insertion.Length)) $info.Bom
                Insertion = $updatedInsertion
            }
            $planned[$record.path] = $replacement
            $record.insertion = $replacement.Insertion
            $record.hash = Get-Hash $replacement.Bytes
        }
    }
    foreach ($record in @($state.files)) {
        if ($planned.ContainsKey($record.path)) { Write-Bytes (Resolve-ProjectFile $record.path) $planned[$record.path].Bytes }
    }
    Set-StateValue $state 'workflowMode' $WorkflowMode
    Save-State $state
    Write-Output "WorkflowMode set to $WorkflowMode; managed block and manifest refreshed"
    return
}
if ($Action -eq 'Upgrade') {
    if ($state.phase -eq 'inactive') { throw 'Cannot upgrade an inactive installation; install again' }
    $oldVersionValue = Get-StateValue $state 'packageVersion'
    $oldVersion = if ($null -eq $oldVersionValue -or [string]::IsNullOrWhiteSpace([string]$oldVersionValue)) { 'unknown' } else { [string]$oldVersionValue }
    if ($oldVersion -ne 'unknown') {
        $cmp = Compare-Version $packageVersion $oldVersion
        if ($cmp -lt 0) { throw "Refusing implicit downgrade: installed $oldVersion is newer than package $packageVersion" }
        if ($cmp -eq 0 -and [string](Get-StateValue $state 'deploymentFingerprint') -ne $deploymentFingerprint) { throw 'Same packageVersion has a different deployment fingerprint; use the matching package' }
    }
    Assert-Installed $state
    # Complete read-only preflight first: no target, metadata or recovery write happens before this succeeds.
    $plan = Get-UpgradePlan $state
    if ($Preview -and $script:resolvedProfile -ceq 'v2') {
        $custom = Get-DiscoveredCustomStopHooks $ProjectRoot @(Get-StateStopHookTargets $state)
        $hookList = if (@($script:resolvedStopHookTargets).Count -gt 0) { ($script:resolvedStopHookTargets -join ',') } else { 'none' }
        $customDesc = if ($custom.Paths.Count -gt 0) { ($custom.Paths -join ', ') } else { 'none' }
        Write-Output "Upgrade preview: profile=v2; plannedWrites=$($plan.Planned.Keys.Count); added=$(@($plan.Created).Count); retired=$(@($plan.Retired).Count); stopHookTargets=$hookList; discoveredCustomStopHooks=$($custom.Count) [$customDesc]; no files written"
        if ($custom.Count -gt 0) {
            Write-Output 'Notice: Custom Stop hooks are retained untouched and are not updated when upgrading official scripts.'
        }
        return
    }
    Write-Bytes (Join-Path $stateRoot ('manifest-upgrade-' + [guid]::NewGuid().ToString('N') + '.json')) ([IO.File]::ReadAllBytes($manifestPath))
    $recovery = [pscustomobject]@{ packageVersion = $packageVersion; files = @($plan.Recovery); created = @($plan.Created); retired = @($plan.Retired) }
    Write-Bytes (Join-Path $stateRoot ('upgrade-files-' + [guid]::NewGuid().ToString('N') + '.json')) ($utf8.GetBytes(($recovery | ConvertTo-Json -Depth 8)))
    $state.phase = 'upgrading'
    if ($state.version -eq 1) { Set-StateValue $state 'legacyDeploymentFingerprint' $state.deploymentFingerprint }
    Save-State $state
    foreach ($relative in $plan.Planned.Keys) { Write-Bytes (Resolve-ProjectFile $relative) $plan.Planned[$relative] }
    foreach ($path in @($plan.Deletes)) { Assert-NoReparse $path; Remove-Item -LiteralPath $path -Force }
    Set-StateValue $state 'packageVersion' $packageVersion
    Set-StateValue $state 'version' 2
    Set-StateValue $state 'workflowProfile' $script:resolvedProfile
    Set-StateValue $state 'deploymentSet' @(Get-DeploymentSet $snapshot $SkillTarget $script:resolvedStopHookTargets)
    if ($script:resolvedProfile -ceq 'v2') {
        Set-StateValue $state 'stopHookTargets' ([string[]]@($script:resolvedStopHookTargets))
    }
    Set-StateValue $state 'packageSource' $packageRoot
    Set-StateValue $state 'snapshotFingerprint' $snapshotFingerprint
    Set-StateValue $state 'deploymentFingerprint' $deploymentFingerprint
    Set-StateValue $state 'workflowMode' ([string](Get-StateValue $state 'workflowMode' 'default')).ToLowerInvariant()
    Set-StateValue $state 'files' @($plan.Records)
    Set-StateValue $state 'phase' 'installed'
    Save-State $state
    Write-Output "Upgraded to packageVersion=$packageVersion; managed files and manifest refreshed; added=$(@($plan.Created).Count); retired=$(@($plan.Retired).Count)"
    return
}
if ($state.phase -eq 'inactive') { Write-Output 'Already inactive (no writes)'; return }
Assert-Installed $state -AllowMissingNew
$state.phase = 'uninstalling'
Save-State $state
foreach ($record in $state.files) {
    $path = Resolve-ProjectFile $record.path
    if ($record.kind -eq 'project-document') { continue }
    if ($record.kind -eq 'hook-json') {
        $remainingBytes = Remove-HookJsonEntry $path $record
        if ($null -eq $remainingBytes) {
            if (-not $record.preexisting -and (Test-Path -LiteralPath $path -PathType Leaf)) {
                Remove-Item -LiteralPath $path -Force
            } elseif ($record.preexisting) {
                Write-Bytes $path ($utf8.GetBytes("{}`n"))
            }
        } else {
            Write-Bytes $path $remainingBytes
        }
        continue
    }
    if ($record.kind -eq 'file') {
        if ([string](Get-StateValue $record 'adoption' '') -eq 'project-document') { continue }
        if ([string](Get-StateValue $record 'adoption' '') -eq 'canonical-legacy') {
            if ((Get-Hash ([IO.File]::ReadAllBytes($path))) -ne [string]$record.hash) { throw "Adopted file drifted: $($record.path)" }
            Write-Bytes $path ([Convert]::FromBase64String([string]$record.backup))
            continue
        }
        if (-not $record.preexisting -and (Test-Path -LiteralPath $path -PathType Leaf)) {
            Remove-Item -LiteralPath $path -Force
        }
    }
    else {
        $info = Read-FileInfo $path
        $text = $info.Text
        $index = $text.IndexOf($record.insertion, [StringComparison]::Ordinal)
        $before = $text.Substring(0, $index)
        $after = $text.Substring($index + $record.insertion.Length)
        $separator = ''
        # The insertion owns its leading newline only while no later suffix needs it.
        # Restore original bytes without a suffix; never restore over outside edits.
        if ($before.Length -gt 0 -and $after.Length -gt 0 -and
            -not $before.EndsWith("`n") -and -not $after.StartsWith("`n") -and
            -not $after.StartsWith("`r`n")) {
            $separator = "`n"
            if ($record.insertion.StartsWith("`r`n")) { $separator = "`r`n" }
        }
        $remainder = $before + $separator + $after
        if (-not $record.preexisting -and $remainder.Length -eq 0) { Remove-Item -LiteralPath $path -Force }
        else { Write-Bytes $path (Encode-Text $remainder $info.Bom) }
    }
}
if ($script:resolvedProfile -in @('lite', 'v2')) {
    # Only consider parents of non-preexisting managed package files. Never recurse
    # into unknown directories or remove a directory containing any entry.
    $profileRootName = if ($script:resolvedProfile -eq 'lite') { 'docs/engrelay-lite' } else { 'docs/engrelay' }
    $profileRoot = Join-Path $ProjectRoot $profileRootName
    $profileDirectories = @{}
    foreach ($record in $state.files) {
        if ($record.preexisting) { continue }
        if ($record.kind -notin @('file', 'hook-json')) { continue }
        $isProfileSubdir = $record.kind -eq 'file' -and $record.path.StartsWith($profileRootName + '/', [StringComparison]::Ordinal)
        $isV2SkillSubdir = $script:resolvedProfile -eq 'v2' -and $record.kind -eq 'file' -and $state.skillTarget -cne 'none' -and
            $record.path -ceq ($targets[[string]$state.skillTarget] + '/skills/engrelay/SKILL.md')
        $isV2HookSubdir = $script:resolvedProfile -eq 'v2' -and ($record.path -in @('.codex/hooks.json', '.agents/hooks.json', '.grok/hooks/engrelay-stop.json'))
        if (-not $isProfileSubdir -and -not $isV2SkillSubdir -and -not $isV2HookSubdir) { continue }
        $stopRoot = if ($isProfileSubdir) {
            $profileRoot
        } elseif ($isV2SkillSubdir) {
            Join-Path $ProjectRoot ($targets[[string]$state.skillTarget] + '/skills/engrelay')
        } elseif ($record.path -ceq '.grok/hooks/engrelay-stop.json') {
            Join-Path $ProjectRoot '.grok'
        } elseif ($record.path -ceq '.codex/hooks.json') {
            Join-Path $ProjectRoot '.codex'
        } else {
            Join-Path $ProjectRoot '.agents'
        }
        $parent = Split-Path -Parent (Resolve-ProjectFile $record.path)
        while ($parent -eq $stopRoot -or $parent.StartsWith($stopRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
            $profileDirectories[$parent] = $true
            $parent = Split-Path -Parent $parent
        }
    }
    foreach ($directory in @($profileDirectories.Keys | Sort-Object Length -Descending)) {
        Assert-NoReparse $directory
        if ((Test-Path -LiteralPath $directory -PathType Container) -and @(Get-ChildItem -LiteralPath $directory -Force).Count -eq 0) {
            Remove-Item -LiteralPath $directory -Force
        }
    }
}
$state.phase = 'inactive'
Save-State $state
Write-Output 'Uninstalled; recovery metadata retained; histories and runtime untouched'
