[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$WorkspaceRoot,[string]$PackageRoot='',[Alias('Host')][string]$HostTarget='')
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
$utf8=$script:EngRelayUtf8Strict
$root=[IO.Path]::GetFullPath($WorkspaceRoot).TrimEnd('\','/')
$targets=@{agents='.agents';codex='.codex';claude='.claude';cursor='.cursor';opencode='.opencode';antigravity='.agent';gemini='.gemini';iflow='.iflow';qwen='.qwen'}
function Safe-Path([string]$Base,[string]$Relative) {
    try { return (Resolve-EngRelaySafePath $Base $Relative 'Unsafe diagnostic path') }
    catch {
        if ($_.Exception.Message -like 'Reparse point*') { throw 'Reparse point in diagnostic input; not followed' }
        if ($_.Exception.Message -like '*escaped root*') { throw 'Diagnostic path escaped root' }
        throw 'Unsafe diagnostic path'
    }
}
function Read-Text([string]$Path) { return (Read-EngRelayUtf8 $Path) }
function Get-HashBytes([byte[]]$Bytes) { return (Get-EngRelaySha256 $Bytes) }
function ConvertTo-CanonicalJson([object]$Value) {
    if ($null -eq $Value) { return 'null' }
    if ($Value -is [bool]) { return $(if ($Value) { 'true' } else { 'false' }) }
    if ($Value -is [string]) { return ([string](ConvertTo-Json -InputObject $Value -Compress)) }
    if ($Value -is [int] -or $Value -is [long] -or $Value -is [double] -or $Value -is [decimal] -or $Value -is [single] -or $Value -is [int16] -or $Value -is [byte]) {
        return [Convert]::ToString($Value,[Globalization.CultureInfo]::InvariantCulture)
    }
    if ($Value -is [System.Array] -or $Value -is [Collections.IList]) {
        $items=New-Object 'Collections.Generic.List[string]'
        foreach ($el in $Value) { $items.Add((ConvertTo-CanonicalJson $el)) }
        return '['+($items -join ',')+']'
    }
    if ($Value -is [Collections.IDictionary]) {
        $enum=[Collections.IDictionary].GetMethod('GetEnumerator').Invoke($Value,$null)
        $byKey=@{}; $keyList=New-Object 'Collections.Generic.List[string]'
        while ($enum.MoveNext()) { $ek=[string]$enum.Key; $byKey[$ek]=$enum.Value; $keyList.Add($ek) }
        $keys=[string[]]$keyList.ToArray(); [Array]::Sort($keys,[StringComparer]::Ordinal)
        $itemProp=[Collections.IDictionary].GetProperty('Item')
        $pairs=New-Object 'Collections.Generic.List[string]'
        foreach ($k in $keys) {
            $ev=$itemProp.GetValue($byKey,@([object]$k))
            $pairs.Add(([string](ConvertTo-Json -InputObject $k -Compress))+':'+(ConvertTo-CanonicalJson $ev))
        }
        return '{'+($pairs -join ',')+'}'
    }
    if ($Value -is [pscustomobject]) {
        $props=[string[]]@($Value.PSObject.Properties | ForEach-Object { [string]$_.Name }); [Array]::Sort($props,[StringComparer]::Ordinal)
        $pairs=New-Object 'Collections.Generic.List[string]'
        foreach ($p in $props) { $pairs.Add(([string](ConvertTo-Json -InputObject $p -Compress))+':'+(ConvertTo-CanonicalJson $Value.PSObject.Properties[$p].Value)) }
        return '{'+($pairs -join ',')+'}'
    }
    return ([string](ConvertTo-Json -InputObject ([string]$Value) -Compress))
}
function Test-IsJsonObject([object]$Value) { return ($null -ne $Value -and -not ($Value -is [string]) -and -not ($Value -is [System.Array] -or $Value -is [Collections.IList]) -and ($Value -is [Collections.IDictionary] -or $Value -is [pscustomobject])) }
function Test-IsJsonArray([object]$Value) { return ($null -ne $Value -and -not ($Value -is [string]) -and ($Value -is [System.Array] -or $Value -is [Collections.IList])) }
function Test-HookJsonRecord([string]$Path,[object]$Record) {
    $raw=Read-Text $Path
    if ([string]::IsNullOrWhiteSpace($raw)) { throw "Corrupted hook JSON (empty file): $($Record.path)" }
    try { $doc=$raw | ConvertFrom-Json } catch { throw "Corrupted hook JSON: $($Record.path)" }
    if (-not (Test-IsJsonObject $doc)) { throw "Hook JSON root must be an object: $($Record.path)" }
    $fmt=[string]$Record.hookFormat
    $key=[string]$Record.managedKey
    $expectedHash=[string]$Record.managedEntryHash
    if ($fmt -ceq 'agy') {
        $entryProp=$doc.PSObject.Properties[$key]
        if ($null -eq $entryProp -or $null -eq $entryProp.Value) { throw "Managed hook missing: $($Record.path)" }
        $actualHash=Get-HashBytes ($utf8.GetBytes((ConvertTo-CanonicalJson $entryProp.Value)))
        if ($actualHash -cne $expectedHash) { throw "Managed hook drifted: $($Record.path)" }
        return
    }
    if ($fmt -ceq 'codex') {
        $hooksProp=$doc.PSObject.Properties['hooks']
        if ($null -eq $hooksProp -or -not (Test-IsJsonObject $hooksProp.Value)) { throw "Managed hook drifted (missing hooks object): $($Record.path)" }
        $hooksObj=$hooksProp.Value
        $stopProp=$hooksObj.PSObject.Properties['Stop']
        if ($null -eq $stopProp -or -not (Test-IsJsonArray $stopProp.Value)) { throw "Managed hook drifted (missing hooks.Stop array): $($Record.path)" }
        $found=0
        foreach ($group in @($stopProp.Value)) {
            if (-not (Test-IsJsonObject $group)) { continue }
            $innerProp=$group.PSObject.Properties['hooks']
            if ($null -eq $innerProp -or -not (Test-IsJsonArray $innerProp.Value) -or @($innerProp.Value).Count -ne 1) { continue }
            $innerArr=@($innerProp.Value)
            $cmdProp=$innerArr[0].PSObject.Properties['command']
            $cmd=if ($null -ne $cmdProp) { [string]$cmdProp.Value } else { '' }
            if ($cmd -ceq $key) {
                $actualHash=Get-HashBytes ($utf8.GetBytes((ConvertTo-CanonicalJson $group)))
                if ($actualHash -cne $expectedHash) { throw "Managed hook drifted: $($Record.path)" }
                $found++
            }
        }
        if ($found -ne 1) { throw "Managed hook missing or duplicated ($found): $($Record.path)" }
        return
    }
    throw "Unsupported hook format: $fmt"
}
function Get-MaxProseLineLength([string]$Path) {
    $text=(Read-Text $Path) -replace "`r`n","`n" -replace "`r","`n"
    $inFence=$false; $maxLen=0
    foreach ($line in ($text -split "`n")) {
        if ($line -match '^\s*```') { $inFence=-not $inFence; continue }
        if ($inFence) { continue }
        if ($line -match '^\s*\|') { continue }
        if ($line -match '^\s*(?:-\s*)?https?://\S+\s*$') { continue }
        if ($line -match '^\s*\[[^\]]+\]:\s*https?://\S+(?:\s+(?:"[^"]*"|''[^'']*''|\([^)]*\)))?\s*$') { continue }
        if ($line.Length -gt $maxLen) { $maxLen=$line.Length }
    }
    return $maxLen
}
try {
    $manifest=Safe-Path $root '.ai-collaboration-install/manifest.json'
    if (-not (Test-Path -LiteralPath $root -PathType Container)) { throw 'WorkspaceRoot must exist' }
    if (-not (Test-Path -LiteralPath $manifest -PathType Leaf)) {
        Write-Output 'EngRelay v2 doctor: not installed; host loading=unknown; no files written.'; exit 0
    }
    $state=(Read-Text $manifest) | ConvertFrom-Json
    if ($state.version -ne 2 -or $state.workflowProfile -cne 'v2' -or $state.projectRoot -ne $root -or
        ($state.skillTarget -cne 'none' -and -not $targets.ContainsKey([string]$state.skillTarget)) -or
        $state.workflowMode -cnotin @('optional','default','disabled')) {
        throw 'Invalid or mismatched v2 manifest; retain state and use the matching manager'
    }
    if ($state.phase -eq 'inactive') { Write-Output 'WorkflowProfile=v2; inactive; host loading=unknown; no files written.'; exit 0 }
    if ($state.phase -cne 'installed') { throw "Interrupted installation phase=$($state.phase); retain manifest backups and upgrade-files recovery material" }
    $expected=@{'AGENTS.md'='agents';'.gitignore'='gitignore';'docs/engrelay.config.md'='project-document'}
    foreach ($file in @('RULES.md','README.md','README.zh-CN.md','LICENSE','skills/engrelay/SKILL.md','templates/board.md','templates/wp.md','templates/project-config.md','scripts/common.ps1','scripts/doctor.ps1','scripts/stop-hook.ps1','scripts/relay-ctl.ps1','references/triage-protocol.md','references/change-review-and-archive.md','references/edge-cases.md')) {
        $expected['docs/engrelay/'+$file]='file'
    }
    if ($state.skillTarget -cne 'none') {
        $expected[$targets[[string]$state.skillTarget]+'/skills/engrelay/SKILL.md']='file'
    }
    $stopHookTargets=@()
    $rawHooksProp=$state.PSObject.Properties['stopHookTargets']
    if ($null -ne $rawHooksProp -and $null -ne $rawHooksProp.Value) {
        if ($rawHooksProp.Value -is [string] -or -not (Test-IsJsonArray $rawHooksProp.Value)) { throw 'Invalid v2 stopHookTargets metadata' }
        $seenHooks=@{}
        foreach ($h in @($rawHooksProp.Value)) {
            $hs=[string]$h
            if ($hs -cnotin @('agy','codex','grok') -or $seenHooks.ContainsKey($hs)) { throw 'Invalid v2 stopHookTargets entry' }
            $seenHooks[$hs]=$true
            $stopHookTargets+=$hs
        }
    }
    foreach ($h in $stopHookTargets) {
        if ($h -ceq 'codex') { $expected['.codex/hooks.json']='hook-json' }
        elseif ($h -ceq 'agy') { $expected['.agents/hooks.json']='hook-json' }
        elseif ($h -ceq 'grok') { $expected['.grok/hooks/engrelay-stop.json']='file' }
    }
    $seen=@{}
    foreach ($record in $state.files) {
        if (-not $expected.ContainsKey([string]$record.path) -or $seen.ContainsKey([string]$record.path) -or $record.kind -cne $expected[$record.path] -or $record.preexisting -isnot [bool] -or $record.hash -cnotmatch '^[a-f0-9]{64}$') {
            throw 'Invalid v2 ownership record'
        }
        $seen[$record.path]=$true; $path=Safe-Path $root $record.path
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Installed file missing: $($record.path); project configuration must be restored deliberately, not auto-created" }
        if ($record.kind -eq 'project-document') { continue }
        if ($record.preexisting) {
            $backup=[Convert]::FromBase64String($record.backup)
            $sha=[Security.Cryptography.SHA256]::Create()
            try { $hash=([BitConverter]::ToString($sha.ComputeHash($backup))).Replace('-','').ToLowerInvariant() } finally { $sha.Dispose() }
            if ($hash -cne $record.beforeHash) { throw 'Corrupt original backup' }
        }
        if ($record.kind -eq 'hook-json') {
            $fmtProp=$record.PSObject.Properties['hookFormat']; $keyProp=$record.PSObject.Properties['managedKey']; $hashProp=$record.PSObject.Properties['managedEntryHash']
            if ($null -eq $fmtProp -or $null -eq $keyProp -or $null -eq $hashProp -or
                [string]$fmtProp.Value -cnotin @('codex','agy') -or [string]::IsNullOrWhiteSpace([string]$keyProp.Value) -or
                [string]$hashProp.Value -cnotmatch '^[a-f0-9]{64}$') {
                throw "Invalid hook-json ownership record: $($record.path)"
            }
            Test-HookJsonRecord $path $record
        } elseif ($record.kind -eq 'file') {
            if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $record.hash) { throw "Modified installed file: $($record.path)" }
        } else {
            $text=Read-Text $path
            if ([string]::IsNullOrEmpty($record.insertion) -or -not $text.Contains($record.insertion) -or
                [regex]::Matches($text,'<!-- ai-collaboration:begin -->').Count -ne 1 -or [regex]::Matches($text,'<!-- ai-collaboration:end -->').Count -ne 1) {
                throw "Managed block drifted: $($record.path)"
            }
            if ($record.kind -eq 'agents' -and ($record.insertion -notmatch '(?m)^- WorkflowProfile: v2\r?$' -or $record.insertion -notmatch ('(?m)^- WorkflowMode: '+$state.workflowMode+'\r?$'))) {
                throw 'Activation declaration conflicts with manifest'
            }
        }
    }
    if ($seen.Count -ne $expected.Count) { throw 'Incomplete v2 ownership set' }
    $rulesPath=Safe-Path $root 'docs/engrelay/RULES.md'
    $skillPath=Safe-Path $root 'docs/engrelay/skills/engrelay/SKILL.md'
    $totalBytes=[int64]([IO.File]::ReadAllBytes($rulesPath).Length + [IO.File]::ReadAllBytes($skillPath).Length)
    $maxLine=[Math]::Max((Get-MaxProseLineLength $rulesPath),(Get-MaxProseLineLength $skillPath))
    if ($totalBytes -gt 14336) { throw "Core v2 protocol exceeds 14336-byte budget: $totalBytes bytes" }
    if ($maxLine -gt 300) { throw "Core v2 protocol exceeds 300-char prose line limit: $maxLine chars" }
    if ($PackageRoot) {
        $package=[IO.Path]::GetFullPath($PackageRoot).TrimEnd('\','/')
        $manager=Safe-Path $package 'scripts/manage.ps1'
        & $manager -Action CheckVersion -ProjectRoot $root
        Write-Output 'Source/manifest checked by the supplied package manager.'
    } else { Write-Output 'Source integrity and deployment fingerprint=unknown; no PackageRoot supplied.' }
    $relayRoot=Safe-Path $root '.ai/relay'
    if (Test-Path -LiteralPath $relayRoot -PathType Container) {
        foreach ($entry in @(Get-ChildItem -LiteralPath $relayRoot -Recurse -Force)) {
            if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { $null=Safe-Path $root ($entry.FullName.Substring($root.Length+1).Replace('\','/')) }
        }
        $boards=@(Get-ChildItem -LiteralPath $relayRoot -Filter 'board.md' -Recurse -File)
        foreach ($b in $boards) { $null=Safe-Path $root ($b.FullName.Substring($root.Length+1).Replace('\','/')) }
        Write-Output "Runtime relay boards found=$($boards.Count); read-only inspected."
        $reviews=@(Get-ChildItem -LiteralPath $relayRoot -Filter 'review-*.md' -Recurse -File)
        foreach ($r in $reviews) { $null=Safe-Path $root ($r.FullName.Substring($root.Length+1).Replace('\','/')) }
        Write-Output "Change review reports found=$($reviews.Count); read-only inspected."
        $finishes=@(Get-ChildItem -LiteralPath $relayRoot -Filter 'finish.md' -Recurse -File)
        foreach ($f in $finishes) { $null=Safe-Path $root ($f.FullName.Substring($root.Length+1).Replace('\','/')) }
        Write-Output "Finish closeout records found=$($finishes.Count); read-only inspected."
        $currentFull=Join-Path $relayRoot 'CURRENT'
        if (Test-Path -LiteralPath $currentFull) {
            $null=Safe-Path $root '.ai/relay/CURRENT'
            $id=((Read-Text $currentFull) -replace "`r`n","`n" -replace "`r","`n").Trim()
            if ($id.Contains("`n") -or $id -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$' -or $id.Contains('..')) { throw 'Invalid relay CURRENT pointer' }
            $board=Safe-Path $root ('.ai/relay/'+$id+'/board.md')
            if (-not $board.StartsWith($relayRoot+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid relay CURRENT pointer' }
            $changeDir=Safe-Path $root ('openspec/changes/'+$id)
            $reviewProposal=Safe-Path $root ('.ai/relay/'+$id+'/review-proposal.md')
            $reviewChange=Safe-Path $root ('.ai/relay/'+$id+'/review-change.md')
            $finishFile=Safe-Path $root ('.ai/relay/'+$id+'/finish.md')
            if (Test-Path -LiteralPath $board -PathType Leaf) { Write-Output "Active relay change=$id (valid)" }
            elseif ($id -ne 'archive' -and (Test-Path -LiteralPath $changeDir -PathType Container) -and
                ((Test-Path -LiteralPath $reviewProposal -PathType Leaf) -or (Test-Path -LiteralPath $reviewChange -PathType Leaf))) {
                Write-Output "Active relay change=$id (valid: change review, no board yet)"
            }
            elseif ($id -ne 'archive' -and (Test-Path -LiteralPath $changeDir -PathType Container) -and
                (Test-Path -LiteralPath $finishFile -PathType Leaf)) {
                Write-Output "Active relay change=$id (valid: direct finish, no board)"
            }
            else { Write-Output "Active relay pointer stale: $id (board.md missing)" }
        }
    } else { Write-Output 'No live v2 relay board; installation does not create one.' }
    $hookLabel=if ($stopHookTargets.Count -gt 0) { $stopHookTargets -join ',' } else { 'none' }
    if ($stopHookTargets.Count -gt 0) {
        Write-Output "Stop hooks verified (static integrity only): $hookLabel; host trust authorization (Codex TUI, Grok --trust / /hooks-trust, Agy runtime) and live loading must be confirmed in a real host session."
    } else {
        Write-Output 'Stop hooks: none installed.'
    }
    # Three-layer read-only hook & Skill discovery (managed / discovered / observed=unknown).
    # Never execute discovered commands or print raw command lines, usernames, or secrets.
    $officialStopPath = Safe-Path $root 'docs/engrelay/scripts/stop-hook.ps1'
    $officialStopDeployed = (Test-Path -LiteralPath $officialStopPath -PathType Leaf)
    $scopeHost = if ($HostTarget) { $HostTarget.Trim().ToLowerInvariant() } else { '' }
    $scanHosts = if ($scopeHost -in @('codex','agy','grok')) { @($scopeHost) } else { @('codex','agy','grok') }
    $customHookCount = 0
    $customHookPaths = New-Object 'Collections.Generic.List[string]'
    $managedStopRegex = '(?i)(?:^|[\s"''])(?:\.\.?[/\\])?docs[/\\]engrelay[/\\]scripts[/\\]stop-hook\.ps1(?:$|[\s"''])'
    foreach ($sh in $scanHosts) {
        if ($sh -ceq 'codex' -or $sh -ceq 'agy') {
            $relHook = if ($sh -ceq 'codex') { '.codex/hooks.json' } else { '.agents/hooks.json' }
            $fullHook = Safe-Path $root $relHook
            if (-not (Test-Path -LiteralPath $fullHook -PathType Leaf)) { continue }
            $rawHook = ''
            try { $rawHook = Read-Text $fullHook } catch { $customHookPaths.Add("$relHook (unreadable)"); continue }
            $parsedHook = $null
            try { $parsedHook = $rawHook | ConvertFrom-Json } catch { $customHookPaths.Add("$relHook (invalid-json)"); continue }
            $foundCustom = 0
            if ($sh -ceq 'codex' -and (Test-IsJsonObject $parsedHook)) {
                $hp = $parsedHook.PSObject.Properties['hooks']
                if ($null -ne $hp -and (Test-IsJsonObject $hp.Value)) {
                    $sp = $hp.Value.PSObject.Properties['Stop']
                    if ($null -ne $sp -and (Test-IsJsonArray $sp.Value)) {
                        foreach ($grp in @($sp.Value)) {
                            if (-not (Test-IsJsonObject $grp)) { continue }
                            $inner = $grp.PSObject.Properties['hooks']
                            if ($null -eq $inner -or -not (Test-IsJsonArray $inner.Value)) { continue }
                            foreach ($entry in @($inner.Value)) {
                                if (-not (Test-IsJsonObject $entry)) { continue }
                                $cp = $entry.PSObject.Properties['command']
                                $cmdVal = if ($null -ne $cp) { [string]$cp.Value } else { '' }
                                $isManaged = ($stopHookTargets -contains 'codex') -and ($cmdVal -match $managedStopRegex)
                                if ($cmdVal -and -not $isManaged) { $foundCustom++ }
                            }
                        }
                    }
                }
            } elseif ($sh -ceq 'agy' -and (Test-IsJsonObject $parsedHook)) {
                foreach ($prop in $parsedHook.PSObject.Properties) {
                    if ([string]$prop.Name -ceq 'engrelay-stop' -and ($stopHookTargets -contains 'agy')) { continue }
                    if (Test-IsJsonObject $prop.Value) {
                        $sp = $prop.Value.PSObject.Properties['Stop']
                        if ($null -ne $sp -and (Test-IsJsonArray $sp.Value)) {
                            foreach ($entry in @($sp.Value)) {
                                if (-not (Test-IsJsonObject $entry)) { continue }
                                $cp = $entry.PSObject.Properties['command']
                                $cmdVal = if ($null -ne $cp) { [string]$cp.Value } else { '' }
                                $isManaged = ($stopHookTargets -contains 'agy') -and ($cmdVal -match $managedStopRegex)
                                if ($cmdVal -and -not $isManaged) { $foundCustom++ }
                            }
                        }
                    }
                }
            }
            if ($foundCustom -gt 0) {
                $customHookCount += $foundCustom
                $customHookPaths.Add("$relHook ($foundCustom)")
            }
        } elseif ($sh -ceq 'grok') {
            $grokDir = Safe-Path $root '.grok/hooks'
            if (-not (Test-Path -LiteralPath $grokDir -PathType Container)) { continue }
            foreach ($gf in @(Get-ChildItem -LiteralPath $grokDir -Filter '*.json' -File)) {
                $relGf = '.grok/hooks/' + $gf.Name
                $null = Safe-Path $root $relGf
                if ($gf.Name -ceq 'engrelay-stop.json' -and ($stopHookTargets -contains 'grok')) { continue }
                $rawGf = ''
                try { $rawGf = Read-Text $gf.FullName } catch { $customHookPaths.Add("$relGf (unreadable)"); continue }
                $parsedGf = $null
                try { $parsedGf = $rawGf | ConvertFrom-Json } catch { $customHookPaths.Add("$relGf (invalid-json)"); continue }
                $foundGf = 0
                if (Test-IsJsonObject $parsedGf) {
                    $hp = $parsedGf.PSObject.Properties['hooks']
                    if ($null -ne $hp -and (Test-IsJsonObject $hp.Value)) {
                        $sp = $hp.Value.PSObject.Properties['Stop']
                        if ($null -ne $sp -and (Test-IsJsonArray $sp.Value)) {
                            foreach ($grp in @($sp.Value)) {
                                if (-not (Test-IsJsonObject $grp)) { continue }
                                $inner = $grp.PSObject.Properties['hooks']
                                if ($null -eq $inner -or -not (Test-IsJsonArray $inner.Value)) { continue }
                                foreach ($entry in @($inner.Value)) {
                                    if (-not (Test-IsJsonObject $entry)) { continue }
                                    $cp = $entry.PSObject.Properties['command']
                                    $cmdVal = if ($null -ne $cp) { [string]$cp.Value } else { '' }
                                    $isManaged = ($stopHookTargets -contains 'grok') -and ($cmdVal -match $managedStopRegex)
                                    if ($cmdVal -and -not $isManaged) { $foundGf++ }
                                }
                            }
                        }
                    }
                }
                if ($foundGf -gt 0) {
                    $customHookCount += $foundGf
                    $customHookPaths.Add("$relGf ($foundGf)")
                }
            }
        }
    }
    $officialLabel = if ($officialStopDeployed) { 'true' } else { 'false' }
    Write-Output "Stop hooks layers: managed=$($stopHookTargets.Count); discovered_custom=$customHookCount; official_script_deployed=$officialLabel; observed_loading=unknown."
    if ($customHookPaths.Count -gt 0) {
        Write-Output ("Notice: Unmanaged custom Stop hooks discovered at: " + ($customHookPaths -join ', ') + "; doctor does not execute or print custom command lines, and updates to official scripts do not modify custom hooks.")
    }
    # Discover unmanaged Skill copies matching docs/engrelay/skills/engrelay/SKILL.md.
    $canonicalSkillHash = (Get-FileHash -LiteralPath $skillPath -Algorithm SHA256).Hash
    $managedSkillRel = if ($state.skillTarget -cne 'none') { $targets[[string]$state.skillTarget] + '/skills/engrelay/SKILL.md' } else { '' }
    $unmanagedSkills = New-Object 'Collections.Generic.List[string]'
    foreach ($tk in ($targets.Keys | Sort-Object)) {
        $relSk = $targets[$tk] + '/skills/engrelay/SKILL.md'
        if ($relSk -ceq $managedSkillRel) { continue }
        $fullSk = Safe-Path $root $relSk
        if (Test-Path -LiteralPath $fullSk -PathType Leaf) {
            $skHash = (Get-FileHash -LiteralPath $fullSk -Algorithm SHA256).Hash
            $matchLabel = if ($skHash -eq $canonicalSkillHash) { 'hash=match' } else { 'hash=drifted' }
            $unmanagedSkills.Add("$relSk ($matchLabel)")
        }
    }
    if ($unmanagedSkills.Count -gt 0) {
        Write-Output ("Notice: Unmanaged engrelay Skill copies discovered at: " + ($unmanagedSkills -join ', ') + ".")
    }
    if ($state.skillTarget -ceq 'none') {
        Write-Output 'Notice: SkillTarget=none; no host skill discovery copy is deployed (read docs/engrelay/skills/engrelay/SKILL.md explicitly or install with -SkillTarget).'
    }
    try {
        if ($env:OS -eq 'Windows_NT' -or $PSVersionTable.PSVersion.Major -le 5) {
            $execPolicy=''
            if (Get-Command Get-ExecutionPolicy -ErrorAction SilentlyContinue) {
                $execPolicy=[string](Get-ExecutionPolicy)
                $persistentPolicy=''
                try {
                    $scopes=@(Get-ExecutionPolicy -List)
                    foreach ($scopeName in @('MachinePolicy','UserPolicy','CurrentUser','LocalMachine')) {
                        $row=$scopes | Where-Object { [string]$_.Scope -ceq $scopeName } | Select-Object -First 1
                        if ($null -ne $row -and [string]$row.ExecutionPolicy -cne 'Undefined') {
                            $persistentPolicy=[string]$row.ExecutionPolicy
                            break
                        }
                    }
                    if ([string]::IsNullOrEmpty($persistentPolicy) -and $PSVersionTable.PSVersion.Major -le 5) {
                        $persistentPolicy='Restricted'
                    }
                } catch {}
                $reportPolicy=if ($execPolicy -in @('Restricted','AllSigned')) { $execPolicy } elseif ($persistentPolicy -in @('Restricted','AllSigned')) { $persistentPolicy } else { '' }
                if ($reportPolicy) {
                    Write-Output "Notice: PowerShell ExecutionPolicy is $reportPolicy; local helper scripts (such as apply_patch.ps1) may be blocked unless invoked with an approved policy. doctor.ps1 does not modify ExecutionPolicy."
                }
            }
        }
    } catch {}
    Write-Output "WorkflowProfile=v2; packageVersion=$($state.packageVersion); WorkflowMode=$($state.workflowMode); SkillTarget=$($state.skillTarget); StopHookTarget=$hookLabel; coreBytes=$totalBytes/14336; coreMaxLine=$maxLine/300; host loading=unknown; no files written."
    exit 0
} catch { Write-Output ('ERROR: '+$_.Exception.Message); exit 1 }
