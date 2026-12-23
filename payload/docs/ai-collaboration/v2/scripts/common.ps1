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
