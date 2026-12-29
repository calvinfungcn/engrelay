[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$PackageRoot, [string]$LogPath='')
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$hostExe=(Get-Process -Id $PID).Path
$utf8=New-Object Text.UTF8Encoding($false,$true)
$fixture=Join-Path ([IO.Path]::GetTempPath()) ('engrelay-v2-test-'+[guid]::NewGuid().ToString('N'))
$calls=New-Object 'Collections.Generic.List[object]'
$checks=New-Object 'Collections.Generic.List[string]'
$failed=New-Object 'Collections.Generic.List[string]'
function Assert([bool]$Value,[string]$Message) { if (-not $Value) { throw $Message }; $checks.Add($Message) }
function New-Project([string]$Name) { $path=Join-Path $fixture $Name; $null=New-Item -ItemType Directory -Path $path -Force; return $path }
function Write-Project([string]$Project,[string]$Relative,[string]$Text) {
    $path=Join-Path $Project $Relative; $null=New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force
    [IO.File]::WriteAllText($path,$Text,$utf8)
}
function Tree([string]$Project) {
    return (@(Get-ChildItem -LiteralPath $Project -Recurse -File -Force | Sort-Object FullName | ForEach-Object {
        $_.FullName.Substring($Project.Length+1).Replace('\','/')+'|'+(Get-FileHash -LiteralPath $_.FullName).Hash
    }) -join "`n")
}
function Call([string]$Name,[string]$Project,[string[]]$Arguments,[bool]$Pass=$true,[bool]$ReadOnly=$false,[string]$Source=$PackageRoot,[string]$Diagnostic='') {
    $before=Tree $Project
    $argsList=@('-NoProfile','-ExecutionPolicy','Bypass','-File',(Join-Path $Source 'scripts/manage.ps1'),'-ProjectRoot',$Project)+$Arguments
    try {
        $ErrorActionPreference='Continue'
        $output=@(& $hostExe @argsList 2>&1 | ForEach-Object { [string]$_ }) -join "`n"
        $code=$LASTEXITCODE
    } finally { $ErrorActionPreference='Stop' }
    $after=Tree $Project
    $ok=(($code -eq 0) -eq $Pass) -and ((-not $ReadOnly) -or ($before -ceq $after)) -and ((-not $Diagnostic) -or $output.Contains($Diagnostic))
    $calls.Add([pscustomobject]@{name=$Name;host=$hostExe;arguments=$argsList;exitCode=$code;output=$output;passed=$ok})
    if (-not $ok) { $failed.Add($Name); throw "FAIL $Name : exit $code : $output" }
    return $output
}
function Doctor([string]$Name,[string]$Project,[string]$Relative,[bool]$Pass=$true,[string]$Source=$PackageRoot,[string]$Diagnostic='') {
    $before=Tree $Project
    $arguments=@('-NoProfile','-ExecutionPolicy','Bypass','-File',(Join-Path $Source $Relative),'-WorkspaceRoot',$Project,'-PackageRoot',$Source)
    try {
        $ErrorActionPreference='Continue'
        $output=@(& $hostExe @arguments 2>&1 | ForEach-Object { [string]$_ }) -join "`n"; $code=$LASTEXITCODE
    } finally { $ErrorActionPreference='Stop' }
    $after=Tree $Project
    $ok=(($code -eq 0) -eq $Pass) -and ($before -ceq $after) -and ((-not $Diagnostic) -or $output.Contains($Diagnostic))
    $calls.Add([pscustomobject]@{name=$Name;host=$hostExe;arguments=$arguments;exitCode=$code;output=$output;passed=$ok})
    if (-not $ok) { $failed.Add($Name); throw "FAIL $Name : exit $code : $output" }
    return $output
}
function State([string]$Project) { return (Get-Content -LiteralPath (Join-Path $Project '.ai-collaboration-install/manifest.json') -Raw | ConvertFrom-Json) }
try {
    $null=New-Item -ItemType Directory -Path $fixture -Force

    # 1. Hard byte & readability budgets on package source
    $rulesPath=Join-Path $PackageRoot 'payload/docs/ai-collaboration/v2/RULES.md'
    $skillPath=Join-Path $PackageRoot 'payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md'
    $rulesBytes=[int64]([IO.File]::ReadAllBytes($rulesPath).Length)
    $skillBytes=[int64]([IO.File]::ReadAllBytes($skillPath).Length)
    $agentLines=@((Get-Content -LiteralPath (Join-Path $PackageRoot 'payload/docs/ai-collaboration/v2/agent-rules.md'))).Count
    Assert (($rulesBytes+$skillBytes) -le 14336) "v2 RULES+SKILL byte budget <= 14336 (actual $($rulesBytes+$skillBytes))"
    Assert ($agentLines -le 18) "v2 agent-rules line budget <= 18 (actual $agentLines)"
    # 2. Default Install selects v2, optional, none
    $v2=New-Project 'default-v2'
    Write-Project $v2 'AGENTS.md' 'Original project rules.'
    $out=Call 'V2-01 default install' $v2 @('-Action','Install')
    Assert ($out.Contains('WorkflowProfile: v2')) 'Default install emits v2 guidance'
    $s=State $v2
    Assert ($s.version -eq 2 -and $s.workflowProfile -ceq 'v2' -and $s.workflowMode -ceq 'optional' -and $s.skillTarget -ceq 'none') 'Default install manifest is v2/optional/none'
    Assert (Test-Path -LiteralPath (Join-Path $v2 'docs/engrelay/RULES.md') -PathType Leaf) 'v2 RULES.md deployed'
    Assert (Test-Path -LiteralPath (Join-Path $v2 'docs/engrelay/skills/engrelay/SKILL.md') -PathType Leaf) 'v2 SKILL.md deployed'
    Assert (Test-Path -LiteralPath (Join-Path $v2 'docs/engrelay.config.md') -PathType Leaf) 'v2 project config deployed'
    Assert (-not (Test-Path -LiteralPath (Join-Path $v2 'docs/ai-collaboration'))) 'v2 excludes Full'
    Assert (-not (Test-Path -LiteralPath (Join-Path $v2 'docs/engrelay-lite'))) 'v2 excludes Lite'

    # 3. Read-only doctor & Full doctor forwarding
    $docOut=Doctor 'V2-02 doctor none' $v2 'payload/docs/ai-collaboration/v2/scripts/doctor.ps1' $true $PackageRoot 'WorkflowProfile=v2'
    Assert ($docOut.Contains('coreBytes=')) 'Doctor reports core byte budget'
    $null=Doctor 'V2-03 Full doctor forwards v2' $v2 'payload/docs/ai-collaboration/scripts/doctor.ps1' $true $PackageRoot 'WorkflowProfile=v2'

    # 4. Runtime & config preservation across SetMode, Upgrade, Uninstall
    $cfg='Custom v2 build and quota calibration.'
    Write-Project $v2 'docs/engrelay.config.md' $cfg
    Write-Project $v2 '.ai/relay/demo-change/board.md' '# Relay Board: demo-change'
    Write-Project $v2 '.ai/relay/demo-change/wp-01.md' '# WP-01'
    [IO.File]::AppendAllText((Join-Path $v2 'AGENTS.md'),"`nProject custom rule.",$utf8)
    foreach ($mode in @('default','disabled','optional')) {
        $null=Call ('V2-04 SetMode '+$mode) $v2 @('-Action','SetMode','-WorkflowMode',$mode)
        Assert ((State $v2).workflowProfile -ceq 'v2' -and (State $v2).workflowMode -ceq $mode) ('SetMode preserves v2 in '+$mode)
    }
    $null=Call 'V2-05 Upgrade preserves config and runtime' $v2 @('-Action','Upgrade')
    Assert (([IO.File]::ReadAllText((Join-Path $v2 'docs/engrelay.config.md'))) -ceq $cfg) 'Upgrade preserves docs/engrelay.config.md'
    Assert (([IO.File]::ReadAllText((Join-Path $v2 'AGENTS.md'))).Contains('Project custom rule.')) 'Upgrade preserves AGENTS outside text'
    Assert (Test-Path -LiteralPath (Join-Path $v2 '.ai/relay/demo-change/board.md') -PathType Leaf) 'Upgrade preserves .ai/relay runtime'

    # 4b. CURRENT pointer: valid, stale, illegal or traversal; doctor stays zero-write
    $currentPath=Join-Path $v2 '.ai/relay/CURRENT'
    Write-Project $v2 '.ai/relay/CURRENT' "  demo-change`n"
    $validOut=Doctor 'V2-15 CURRENT valid' $v2 'payload/docs/ai-collaboration/v2/scripts/doctor.ps1' $true $PackageRoot 'Active relay change=demo-change (valid)'
    Assert ($validOut.Contains('no files written')) 'Valid CURRENT doctor reports no files written'
    Write-Project $v2 '.ai/relay/CURRENT' "archived-change`r`n"
    $staleBytes=[IO.File]::ReadAllBytes($currentPath)
    $staleOut=Doctor 'V2-16 CURRENT stale' $v2 'payload/docs/ai-collaboration/v2/scripts/doctor.ps1' $true $PackageRoot 'Active relay pointer stale: archived-change (board.md missing)'
    Assert ($staleOut.Contains('no files written')) 'Stale CURRENT doctor reports no files written'
    Assert ([Linq.Enumerable]::SequenceEqual($staleBytes,[IO.File]::ReadAllBytes($currentPath))) 'Stale CURRENT bytes unchanged'
    $badCases=@(
        @{ name='space'; text='not valid' },
        @{ name='slash'; text='foo/bar' },
        @{ name='traversal'; text='..\..\outside' },
        @{ name='dotdot'; text='a..b' },
        @{ name='empty'; text='' }
    )
    foreach ($bad in $badCases) {
        Write-Project $v2 '.ai/relay/CURRENT' $bad.text
        $beforeHash=(Get-FileHash -LiteralPath $currentPath -Algorithm SHA256).Hash
        $null=Doctor ('V2-17 CURRENT reject '+$bad.name) $v2 'payload/docs/ai-collaboration/v2/scripts/doctor.ps1' $false $PackageRoot 'Invalid relay CURRENT pointer'
        Assert ((Get-FileHash -LiteralPath $currentPath -Algorithm SHA256).Hash -ceq $beforeHash) ('Rejected CURRENT is not rewritten ('+$bad.name+')')
    }
    Remove-Item -LiteralPath $currentPath
    $absentOut=Doctor 'V2-17b CURRENT absent' $v2 'payload/docs/ai-collaboration/v2/scripts/doctor.ps1' $true $PackageRoot 'Runtime relay boards found='
    Assert (-not $absentOut.Contains('Active relay')) 'Absent CURRENT adds no active-pointer diagnostic'
    Assert (-not (Test-Path -LiteralPath $currentPath)) 'Absent CURRENT is not created'
    $reparseProj=New-Project 'current-reparse'
    Write-Project $reparseProj 'AGENTS.md' 'Original project rules.'
    $null=Call 'V2-18 reparse install' $reparseProj @('-Action','Install')
    $outside=Join-Path $fixture 'reparse-outside'
    $null=New-Item -ItemType Directory -Path $outside -Force
    $null=New-Item -ItemType Directory -Path (Join-Path $reparseProj '.ai') -Force
    $relayLink=Join-Path $reparseProj '.ai\relay'
    New-Item -ItemType Junction -Path $relayLink -Target $outside | Out-Null
    try {
        [IO.File]::WriteAllText((Join-Path $outside 'CURRENT'),"demo-change`n",$utf8)
        $null=Doctor 'V2-18 CURRENT reparse' $reparseProj 'payload/docs/ai-collaboration/v2/scripts/doctor.ps1' $false $PackageRoot 'Reparse point in diagnostic input'
    } finally {
        if (Test-Path -LiteralPath $relayLink) { [IO.Directory]::Delete($relayLink, $false) }
    }

    # 4c. Pre-plan change-review pointer: valid without board.md, stale without anchor, reparse-point rejection
    $doctorRel='payload/docs/ai-collaboration/v2/scripts/doctor.ps1'
    $reviewProj=New-Project 'change-review-pointer'
    Write-Project $reviewProj 'AGENTS.md' 'Original project rules.'
    $null=Call 'V2-19 change-review install' $reviewProj @('-Action','Install')
    Write-Project $reviewProj 'openspec/changes/pre-plan/proposal.md' '# Proposal pre-plan'
    Write-Project $reviewProj '.ai/relay/pre-plan/review-proposal.md' '# Review proposal'
    Write-Project $reviewProj '.ai/relay/CURRENT' "pre-plan`n"
    $preOut=Doctor 'V2-19 pre-plan proposal pointer' $reviewProj $doctorRel $true $PackageRoot 'Active relay change=pre-plan (valid: change review, no board yet)'
    Assert ($preOut.Contains('Change review reports found=1')) 'Doctor counts pre-plan review report read-only'
    Write-Project $reviewProj 'openspec/changes/pre-review/tasks.md' '# Tasks pre-review'
    Write-Project $reviewProj '.ai/relay/pre-review/review-change.md' '# Review change'
    Write-Project $reviewProj '.ai/relay/CURRENT' "pre-review`n"
    $null=Doctor 'V2-19 pre-review change pointer' $reviewProj $doctorRel $true $PackageRoot 'Active relay change=pre-review (valid: change review, no board yet)'
    Write-Project $reviewProj '.ai/relay/ghost-change/review-proposal.md' '# Orphan report'
    Write-Project $reviewProj '.ai/relay/CURRENT' "ghost-change`n"
    $ghostOut=Doctor 'V2-19 missing anchor is stale' $reviewProj $doctorRel $true $PackageRoot 'Active relay pointer stale: ghost-change (board.md missing)'
    Assert (-not $ghostOut.Contains('Active relay change=ghost-change')) 'Missing openspec anchor is not reported active'
    Write-Project $reviewProj 'openspec/changes/no-report/proposal.md' '# No report yet'
    Write-Project $reviewProj '.ai/relay/CURRENT' "no-report`n"
    $null=Doctor 'V2-19 anchor without report is stale' $reviewProj $doctorRel $true $PackageRoot 'Active relay pointer stale: no-report (board.md missing)'
    Write-Project $reviewProj 'openspec/changes/archive/old/proposal.md' '# Archived'
    Write-Project $reviewProj '.ai/relay/archive/review-change.md' '# Archived review'
    Write-Project $reviewProj '.ai/relay/CURRENT' "archive`n"
    $null=Doctor 'V2-19 archive id is never active' $reviewProj $doctorRel $true $PackageRoot 'Active relay pointer stale: archive (board.md missing)'
    $anchorOutside=Join-Path $fixture 'anchor-outside'
    $null=New-Item -ItemType Directory -Path $anchorOutside -Force
    $anchorLink=Join-Path $reviewProj 'openspec\changes\linked-change'
    New-Item -ItemType Junction -Path $anchorLink -Target $anchorOutside | Out-Null
    Write-Project $reviewProj '.ai/relay/linked-change/review-change.md' '# Linked review'
    Write-Project $reviewProj '.ai/relay/CURRENT' "linked-change`n"
    try {
        $null=Doctor 'V2-20 openspec anchor junction rejected' $reviewProj $doctorRel $false $PackageRoot 'Reparse point in diagnostic input'
    } finally {
        if (Test-Path -LiteralPath $anchorLink) { [IO.Directory]::Delete($anchorLink, $false) }
    }
    $reviewOutside=Join-Path $fixture 'review-outside'
    $null=New-Item -ItemType Directory -Path $reviewOutside -Force
    [IO.File]::WriteAllText((Join-Path $reviewOutside 'review-proposal.md'),'# Outside review',$utf8)
    Write-Project $reviewProj 'openspec/changes/file-link/proposal.md' '# File link'
    $reviewDirLink=Join-Path $reviewProj '.ai\relay\file-link'
    New-Item -ItemType Junction -Path $reviewDirLink -Target $reviewOutside | Out-Null
    Write-Project $reviewProj '.ai/relay/CURRENT' "file-link`n"
    try {
        $null=Doctor 'V2-20 review report path junction rejected' $reviewProj $doctorRel $false $PackageRoot 'Reparse point in diagnostic input'
    } finally {
        if (Test-Path -LiteralPath $reviewDirLink) { [IO.Directory]::Delete($reviewDirLink, $false) }
    }
    # V2-21: a junction that is not the CURRENT target must still stop the report scan (no CURRENT-branch masking)
    $linkedOutside=Join-Path $fixture 'linked-proposal-outside'
    $null=New-Item -ItemType Directory -Path $linkedOutside -Force
    [IO.File]::WriteAllText((Join-Path $linkedOutside 'review-proposal.md'),'# Outside linked proposal',$utf8)
    $linkedReportLink=Join-Path $reviewProj '.ai\relay\linked-proposal'
    New-Item -ItemType Junction -Path $linkedReportLink -Target $linkedOutside | Out-Null
    Write-Project $reviewProj '.ai/relay/CURRENT' "pre-plan`n"
    try {
        $null=Doctor 'V2-21 unrelated report junction rejected by scan' $reviewProj $doctorRel $false $PackageRoot 'Reparse point in diagnostic input'
    } finally {
        if (Test-Path -LiteralPath $linkedReportLink) { [IO.Directory]::Delete($linkedReportLink, $false) }
    }
    # File-level symlink: needs symlink privilege (often absent under Windows PowerShell 5.1); skipped with an explicit note otherwise.
    $reviewFileTarget=Join-Path $reviewOutside 'review-change.md'
    [IO.File]::WriteAllText($reviewFileTarget,'# Outside change review',$utf8)
    Write-Project $reviewProj 'openspec/changes/file-symlink/proposal.md' '# File symlink'
    $null=New-Item -ItemType Directory -Path (Join-Path $reviewProj '.ai/relay/file-symlink') -Force
    $reviewFileLink=Join-Path $reviewProj '.ai/relay/file-symlink/review-change.md'
    try { New-Item -ItemType SymbolicLink -Path $reviewFileLink -Target $reviewFileTarget | Out-Null } catch { $reviewFileLink=$null; Write-Output "SKIP V2-20 file symlink case: $($_.Exception.Message)" }
    if ($reviewFileLink) {
        Write-Project $reviewProj '.ai/relay/CURRENT' "file-symlink`n"
        try {
            $null=Doctor 'V2-20 review report file symlink rejected' $reviewProj $doctorRel $false $PackageRoot 'Reparse point in diagnostic input'
        } finally {
            if (Test-Path -LiteralPath $reviewFileLink) { [IO.File]::Delete($reviewFileLink) }
        }
    }

    # 4d. Direct no-plan finish.md pointer: valid without board.md, stale without anchor, reparse-point rejection
    $finishProj=New-Project 'direct-finish-pointer'
    Write-Project $finishProj 'AGENTS.md' 'Original project rules.'
    $null=Call 'V2-22 direct finish install' $finishProj @('-Action','Install')
    Write-Project $finishProj 'openspec/changes/direct-finish/tasks.md' '# Tasks direct-finish'
    Write-Project $finishProj '.ai/relay/direct-finish/finish.md' '# Finish direct-finish'
    Write-Project $finishProj '.ai/relay/CURRENT' "direct-finish`n"
    $finOut=Doctor 'V2-22 direct finish pointer valid' $finishProj $doctorRel $true $PackageRoot 'Active relay change=direct-finish (valid: direct finish, no board)'
    Assert ($finOut.Contains('Finish closeout records found=1')) 'Doctor counts finish.md read-only'
    Write-Project $finishProj '.ai/relay/ghost-finish/finish.md' '# Orphan finish'
    Write-Project $finishProj '.ai/relay/CURRENT' "ghost-finish`n"
    $ghostFinOut=Doctor 'V2-22 missing anchor for finish is stale' $finishProj $doctorRel $true $PackageRoot 'Active relay pointer stale: ghost-finish (board.md missing)'
    Assert (-not $ghostFinOut.Contains('Active relay change=ghost-finish')) 'Missing openspec anchor for finish is not reported active'
    Write-Project $finishProj 'openspec/changes/archive/old-fin/tasks.md' '# Archived finish'
    Write-Project $finishProj '.ai/relay/archive/finish.md' '# Archived finish record'
    Write-Project $finishProj '.ai/relay/CURRENT' "archive`n"
    $null=Doctor 'V2-22 archive id with finish.md is never active' $finishProj $doctorRel $true $PackageRoot 'Active relay pointer stale: archive (board.md missing)'
    $finishOutside=Join-Path $fixture 'finish-outside'
    $null=New-Item -ItemType Directory -Path $finishOutside -Force
    [IO.File]::WriteAllText((Join-Path $finishOutside 'finish.md'),'# Outside finish',$utf8)
    Write-Project $finishProj 'openspec/changes/linked-finish/proposal.md' '# Linked finish'
    $finishDirLink=Join-Path $finishProj '.ai\relay\linked-finish'
    New-Item -ItemType Junction -Path $finishDirLink -Target $finishOutside | Out-Null
    Write-Project $finishProj '.ai/relay/CURRENT' "linked-finish`n"
    try {
        $null=Doctor 'V2-23 targeted finish.md junction rejected' $finishProj $doctorRel $false $PackageRoot 'Reparse point in diagnostic input'
    } finally {
        if (Test-Path -LiteralPath $finishDirLink) { [IO.Directory]::Delete($finishDirLink, $false) }
    }
    $unrelatedFinOutside=Join-Path $fixture 'unrelated-finish-outside'
    $null=New-Item -ItemType Directory -Path $unrelatedFinOutside -Force
    [IO.File]::WriteAllText((Join-Path $unrelatedFinOutside 'finish.md'),'# Unrelated outside finish',$utf8)
    $unrelatedFinLink=Join-Path $finishProj '.ai\relay\unrelated-finish'
    New-Item -ItemType Junction -Path $unrelatedFinLink -Target $unrelatedFinOutside | Out-Null
    Write-Project $finishProj '.ai/relay/CURRENT' "direct-finish`n"
    try {
        $null=Doctor 'V2-24 unrelated finish.md junction rejected by scan' $finishProj $doctorRel $false $PackageRoot 'Reparse point in diagnostic input'
    } finally {
        if (Test-Path -LiteralPath $unrelatedFinLink) { [IO.Directory]::Delete($unrelatedFinLink, $false) }
    }
    $finishFileTarget=Join-Path $finishOutside 'finish.md'
    Write-Project $finishProj 'openspec/changes/file-finish-symlink/proposal.md' '# File finish symlink'
    $null=New-Item -ItemType Directory -Path (Join-Path $finishProj '.ai/relay/file-finish-symlink') -Force
    $finishFileLink=Join-Path $finishProj '.ai/relay/file-finish-symlink/finish.md'
    try { New-Item -ItemType SymbolicLink -Path $finishFileLink -Target $finishFileTarget | Out-Null } catch { $finishFileLink=$null; Write-Output "SKIP V2-23 file symlink case: $($_.Exception.Message)" }
    if ($finishFileLink) {
        Write-Project $finishProj '.ai/relay/CURRENT' "file-finish-symlink`n"
        try {
            $null=Doctor 'V2-23 finish.md file symlink rejected' $finishProj $doctorRel $false $PackageRoot 'Reparse point in diagnostic input'
        } finally {
            if (Test-Path -LiteralPath $finishFileLink) { [IO.File]::Delete($finishFileLink) }
        }
    }

    # 5. Owned file drift & missing config fail-closed
    $rulesPath=Join-Path $v2 'docs/engrelay/RULES.md'; $rulesBytes=[IO.File]::ReadAllBytes($rulesPath)
    [IO.File]::AppendAllText($rulesPath,"`nDrifted.",$utf8)
    $null=Call 'V2-06 owned drift Upgrade refuses' $v2 @('-Action','Upgrade') $false $true
    $null=Doctor 'V2-06 doctor catches drift' $v2 'payload/docs/ai-collaboration/v2/scripts/doctor.ps1' $false
    [IO.File]::WriteAllBytes($rulesPath,$rulesBytes)
    Remove-Item -LiteralPath (Join-Path $v2 'docs/engrelay.config.md')
    $null=Call 'V2-07 missing config Upgrade refuses' $v2 @('-Action','Upgrade') $false $true
    $null=Doctor 'V2-07 doctor catches missing config' $v2 'payload/docs/ai-collaboration/v2/scripts/doctor.ps1' $false
    Write-Project $v2 'docs/engrelay.config.md' $cfg

    # 6. Profile conflict refusal & Uninstall preserves project content and removes empty v2 dirs; reinstall after Uninstall preserves retained config
    $null=Call 'V2-08 cross-profile Upgrade refuses' $v2 @('-Action','Upgrade','-WorkflowProfile','full') $false $true $PackageRoot 'WorkflowProfile conflict'
    $null=Call 'V2-09 Uninstall v2' $v2 @('-Action','Uninstall')
    Assert (-not (Test-Path -LiteralPath (Join-Path $v2 'docs/engrelay'))) 'Uninstall removes empty docs/engrelay dir'
    Assert (([IO.File]::ReadAllText((Join-Path $v2 'docs/engrelay.config.md'))) -ceq $cfg) 'Uninstall preserves docs/engrelay.config.md'
    Assert (Test-Path -LiteralPath (Join-Path $v2 '.ai/relay/demo-change/board.md') -PathType Leaf) 'Uninstall preserves .ai/relay'
    Assert (([IO.File]::ReadAllText((Join-Path $v2 'AGENTS.md'))) -ceq "Original project rules.`nProject custom rule.") 'Uninstall restores AGENTS outside text'
    $null=Call 'V2-09b reinstall after protected Uninstall preserves config' $v2 @('-Action','Install')
    Assert (([IO.File]::ReadAllText((Join-Path $v2 'docs/engrelay.config.md'))) -ceq $cfg) 'Reinstall after Uninstall preserves retained docs/engrelay.config.md'

    # 7. Single host SkillTarget support (cursor / agents)
    $v2Cursor=New-Project 'v2-cursor'
    $null=Call 'V2-10 cursor skill target install' $v2Cursor @('-Action','Install','-WorkflowProfile','v2','-SkillTarget','cursor')
    Assert (Test-Path -LiteralPath (Join-Path $v2Cursor '.cursor/skills/engrelay/SKILL.md') -PathType Leaf) 'v2 copies unified engrelay skill to .cursor'
    Assert (-not (Test-Path -LiteralPath (Join-Path $v2Cursor '.cursor/skills/ai-collab-start'))) 'v2 does not copy Full skills'
    $null=Doctor 'V2-10 doctor with cursor target' $v2Cursor 'payload/docs/ai-collaboration/v2/scripts/doctor.ps1' $true $PackageRoot 'SkillTarget=cursor'
    $null=Call 'V2-10 cursor uninstall' $v2Cursor @('-Action','Uninstall')
    Assert (-not (Test-Path -LiteralPath (Join-Path $v2Cursor '.cursor/skills/engrelay'))) 'v2 uninstall removes empty .cursor/skills/engrelay'

    # 8. Private v2 layout refusal on Install & Adopt (dir, entry, and standalone config)
    $privateDir=New-Project 'private-v2-dir'
    Write-Project $privateDir 'docs/engrelay/RULES.md' 'Private v2 rules.'
    $null=Call 'V2-11 private dir Install refuses' $privateDir @('-Action','Install') $false $true $PackageRoot 'Unmanaged v2 directory'
    $null=Call 'V2-11 private dir Adopt refuses' $privateDir @('-Action','Adopt','-WorkflowProfile','v2') $false $true $PackageRoot 'Private v2 adoption is unsupported'
    $privateEntry=New-Project 'private-v2-entry'
    Write-Project $privateEntry 'AGENTS.md' 'Use docs/engrelay/RULES.md directly.'
    $null=Call 'V2-11 private entry Install refuses' $privateEntry @('-Action','Install') $false $true $PackageRoot 'Unmanaged v2 entry'
    $privateConfig=New-Project 'private-v2-config'
    Write-Project $privateConfig 'docs/engrelay.config.md' 'Private v2 config only.'
    $null=Call 'V2-11 private config Install refuses zero-write' $privateConfig @('-Action','Install') $false $true $PackageRoot 'Unmanaged v2 config'
    $null=Call 'V2-11 private config Adopt refuses zero-write' $privateConfig @('-Action','Adopt') $false $true $PackageRoot 'Unmanaged v2 layout'

    # 9. Existing full & lite preserve profile on omitted-parameter Upgrade/SetMode, and Full excludes v2
    $full=New-Project 'keep-full'
    $null=Call 'V2-12 explicit Full install' $full @('-Action','Install','-WorkflowProfile','full')
    Assert (-not (Test-Path -LiteralPath (Join-Path $full 'docs/ai-collaboration/v2')) -and -not (Test-Path -LiteralPath (Join-Path $full 'docs/engrelay'))) 'Full excludes v2 subtree'
    $null=Call 'V2-12 Full Upgrade without profile' $full @('-Action','Upgrade')
    Assert ((State $full).workflowProfile -ceq 'full') 'Full Upgrade preserves full profile'
    $lite=New-Project 'keep-lite'
    $null=Call 'V2-12 explicit Lite install' $lite @('-Action','Install','-WorkflowProfile','lite')
    $null=Call 'V2-12 Lite Upgrade without profile' $lite @('-Action','Upgrade')
    Assert ((State $lite).workflowProfile -ceq 'lite') 'Lite Upgrade preserves lite profile'

    # 10. Package integrity & exact byte / prose line-length budget boundaries
    $mutPkg=Join-Path $fixture 'mutated-package'
    Copy-Item -LiteralPath $PackageRoot -Destination $mutPkg -Recurse
    $mutRules=Join-Path $mutPkg 'payload/docs/ai-collaboration/v2/RULES.md'
    $baseRulesBytes=[IO.File]::ReadAllBytes($mutRules)
    $baseRulesText=$utf8.GetString($baseRulesBytes)
    $skillBytesLen=[int64]([IO.File]::ReadAllBytes((Join-Path $mutPkg 'payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md')).Length)
    $baseTotal=[int64]($baseRulesBytes.Length + $skillBytesLen)
    $cases=@(
        @{ label='14335-bytes'; target=14335; lineLen=0;   pass=$true;  diag='coreBytes=14335/14336' },
        @{ label='14336-bytes'; target=14336; lineLen=0;   pass=$true;  diag='coreBytes=14336/14336' },
        @{ label='14337-bytes'; target=14337; lineLen=0;   pass=$false; diag='exceeds 14336-byte budget: 14337 bytes' },
        @{ label='301-char';    target=0;     lineLen=301; pass=$false; diag='exceeds 300-char prose line limit: 301 chars' },
        @{ label='url-prose'; target=0; lineLen=0; text=('https://example.org/ ' + ('long prose ' * 30)); pass=$false; diag='exceeds 300-char prose line limit:' },
        @{ label='long-url'; target=0; lineLen=0; text=('https://example.org/' + ('a' * 320)); pass=$true; diag='coreBytes=' },
        @{ label='url-reference'; target=0; lineLen=0; text=('[ref]: https://example.org/' + ('a' * 320) + ' "title"'); pass=$true; diag='coreBytes=' },
        @{ label='reference-prose'; target=0; lineLen=0; text=('[ref]: https://example.org/ ' + ('long prose ' * 30)); pass=$false; diag='exceeds 300-char prose line limit:' }
    )
    foreach ($c in $cases) {
        if ($c.target -gt 0) {
            $padTotal=$c.target - $baseTotal
            if ($padTotal -lt 1) { throw "Base rules too large for budget fixture $($c.label)" }
            $sb=New-Object Text.StringBuilder
            $null=$sb.Append($baseRulesText)
            $rem=$padTotal
            while ($rem -gt 0) {
                $chunk=[Math]::Min($rem, 100)
                if ($chunk -gt 1) {
                    $null=$sb.Append(('a' * ($chunk - 1)) + "`n")
                } else {
                    $null=$sb.Append('a')
                }
                $rem-=$chunk
            }
            [IO.File]::WriteAllText($mutRules,$sb.ToString(),$utf8)
            Assert (([IO.File]::ReadAllBytes($mutRules).Length + $skillBytesLen) -eq $c.target) ("Fixture total bytes eq $($c.target) for $($c.label)")
        } else {
            $fixtureLine=if ($c.ContainsKey('text')) { $c.text } else { 'x' * $c.lineLen }
            $longLine="`n" + $fixtureLine + "`n"
            [IO.File]::WriteAllText($mutRules,($baseRulesText + $longLine),$utf8)
        }
        & (Join-Path $mutPkg 'scripts/update-snapshot.ps1') -PackageRoot $mutPkg -Version '9.0.0' -ForRelease | Out-Null
        $proj=New-Project ('budget-'+$c.label)
        $null=Call ("V2-13 install "+$c.label) $proj @('-Action','Install') $true $false $mutPkg
        $null=Doctor ("V2-13 doctor "+$c.label) $proj 'payload/docs/ai-collaboration/v2/scripts/doctor.ps1' $c.pass $mutPkg $c.diag
    }

    # 11. Missing unselected source refuses v2 install, and update-snapshot rejects missing file or missing whole v2 dir
    $missing=New-Project 'missing-unselected'
    $fullOnly=Join-Path $mutPkg 'payload/docs/ai-collaboration/agent-prompts.md'
    Remove-Item -LiteralPath $fullOnly
    $null=Call 'V2-14 missing unselected file refuses v2' $missing @('-Action','Install') $false $true $mutPkg 'Snapshot file missing'
    $incompleteV2=Join-Path $fixture 'incomplete-v2-pkg'
    Copy-Item -LiteralPath $PackageRoot -Destination $incompleteV2 -Recurse
    Remove-Item -LiteralPath (Join-Path $incompleteV2 'payload/docs/ai-collaboration/v2/templates/wp.md')
    $snapThrew=$false
    try { & (Join-Path $incompleteV2 'scripts/update-snapshot.ps1') -PackageRoot $incompleteV2 -Version '9.0.0' -ForRelease | Out-Null }
    catch { $snapThrew=$true }
    Assert $snapThrew 'update-snapshot rejects incomplete v2 source projection'
    $missingWholeV2=Join-Path $fixture 'missing-whole-v2-pkg'
    Copy-Item -LiteralPath $PackageRoot -Destination $missingWholeV2 -Recurse
    Remove-Item -LiteralPath (Join-Path $missingWholeV2 'payload/docs/ai-collaboration/v2') -Recurse -Force
    $wholeThrew=$false
    try { & (Join-Path $missingWholeV2 'scripts/update-snapshot.ps1') -PackageRoot $missingWholeV2 -Version '9.0.0' -ForRelease | Out-Null }
    catch { $wholeThrew=$true }
    Assert $wholeThrew 'update-snapshot rejects missing whole v2 projection directory'

    # 12. Formal-record phrases plus disposable closeout rehearsal (file diffs, progress, cards)
    $coreText=(Get-Content -LiteralPath (Join-Path $PackageRoot 'payload/docs/ai-collaboration/v2/RULES.md') -Raw -Encoding UTF8)+"`n"+(Get-Content -LiteralPath (Join-Path $PackageRoot 'payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md') -Raw -Encoding UTF8)
    foreach ($refName in @('triage-protocol.md','change-review-and-archive.md','edge-cases.md')) {
        Assert ($coreText.Contains($refName)) ('Core protocol indexes reference: '+$refName)
    }
    $protocolText=$coreText+"`n"+(Get-Content -LiteralPath (Join-Path $PackageRoot 'payload/docs/ai-collaboration/v2/references/triage-protocol.md') -Raw -Encoding UTF8)+"`n"+(Get-Content -LiteralPath (Join-Path $PackageRoot 'payload/docs/ai-collaboration/v2/references/change-review-and-archive.md') -Raw -Encoding UTF8)+"`n"+(Get-Content -LiteralPath (Join-Path $PackageRoot 'payload/docs/ai-collaboration/v2/references/edge-cases.md') -Raw -Encoding UTF8)
    foreach ($phrase in @(
        'never pre-fill `PASS`','docs/reviews/<change-id>/','do not copy private logs','link escape','primary repo root',
        'consume a review round','parallel checklist','extension, path, or commit','overrides the last-ready-WP default',
        'do not narrow','review proposal` writes only `review-proposal.md`','Other review modes','empty `S` gate',
        'composite task','Write only `.ai/relay/<change-id>/`','not §1 `H`'
    )) { Assert ($protocolText.Contains($phrase)) ('Protocol states: '+$phrase) }
    foreach ($corePhrase in @(
        '>= 2` unfinished WPs','serial dependency chain',
        'exactly 1',
        'unfinished WP remaining and it is ready and unblocked',
        'never stop after status',
        'smoke probes, or partial config edits',
        'Local-first before live-server checks',
        'manual-restart runtime smoke',
        'partial unfinished local work',
        'same-session follow-up turns',
        'unstarted',
        'sized `M`/`L`',
        'small empty-gate `S`',
        'unconsumed','## Recovery / Owner disposition','Progress Ledger',
        'without re-asking the owner','read-only sandbox blocks writes'
    )) { Assert ($coreText.Contains($corePhrase)) ('Core protocol states: '+$corePhrase) }
    foreach ($refPhrase in @(
        'without asking the owner to re-authorize `(a)`',
        'read-only sandbox prevents writing `.ai/relay/<change-id>/`',
        'newer than the latest consumed review verdict',
        'for both `review proposal` and `review change`',
        'whenever `board.md` already exists',
        'never creating `board.md`',
        'never produce an unconsumed `(a)` authorization'
    )) { Assert ($protocolText.Contains($refPhrase)) ('Reference protocol states: '+$refPhrase) }
    Assert ($coreText.Contains('and (sized `M`/`L` or `M`/`H`/explicit gate)')) 'Core protocol groups last-WP unstarted condition explicitly'

    # Deterministic routing & persisted (a) isolation checks (NOTE 1, B2, B3)
    function Get-BoardNextRoute([string]$Change,[int]$Unfinished,[string]$ReadyWp,[string]$WpState,[string]$Size,[string]$Risk,[bool]$ExplicitReview) {
        if ($Unfinished -le 0) { return @{ cmd='none'; alt='none' } }
        if ($Unfinished -ge 2) { return @{ cmd="do $Change $ReadyWp"; alt='none' } }
        $isGated = ($Risk -in @('M','H') -or $ExplicitReview)
        if ($WpState -ceq 'todo' -and ($Size -in @('M','L') -or $isGated)) {
            return @{ cmd="do $Change $ReadyWp"; alt="finish $Change" }
        }
        return @{ cmd="finish $Change"; alt="do $Change $ReadyWp" }
    }
    $rtDone = Get-BoardNextRoute 'demo' 0 '' 'done' 'S' 'S' $false
    Assert ($rtDone.cmd -ceq 'none' -and $rtDone.alt -ceq 'none') 'Zero unfinished WPs routes none'
    $rtSerial = Get-BoardNextRoute 'demo' 2 'WP-02' 'todo' 'M' 'H' $false
    Assert ($rtSerial.cmd -ceq 'do demo WP-02') 'Serial chain (>=2 unfinished, 1 ready) routes do'
    $rtLastTodoHL = Get-BoardNextRoute 'demo' 1 'WP-03' 'todo' 'L' 'H' $false
    Assert ($rtLastTodoHL.cmd -ceq 'do demo WP-03' -and $rtLastTodoHL.alt -ceq 'finish demo') 'Unstarted L/H last WP routes do (alt finish)'
    $rtLastTodoMS = Get-BoardNextRoute 'demo' 1 'WP-03' 'todo' 'S' 'M' $false
    Assert ($rtLastTodoMS.cmd -ceq 'do demo WP-03' -and $rtLastTodoMS.alt -ceq 'finish demo') 'Unstarted S/M gated last WP routes do (alt finish)'
    $rtLastInProgHL = Get-BoardNextRoute 'demo' 1 'WP-03' 'in_progress' 'L' 'H' $false
    Assert ($rtLastInProgHL.cmd -ceq 'finish demo' -and $rtLastInProgHL.alt -ceq 'do demo WP-03') 'In-progress L/H last WP routes finish (alt do)'
    $rtLastTodoSmallS = Get-BoardNextRoute 'demo' 1 'WP-03' 'todo' 'XS' 'S' $false
    Assert ($rtLastTodoSmallS.cmd -ceq 'finish demo' -and $rtLastTodoSmallS.alt -ceq 'do demo WP-03') 'Small empty-gate S last WP routes finish (alt do)'

    function Resolve-InSessionAuth([string]$Lane,[string]$FailureClass,[string]$UserInput,[bool]$HasBoard,[bool]$AlreadyConsumed) {
        if ($FailureClass -ceq 'design') { return @{ persist=$false; ledger=$false; route='triage' } }
        if ($FailureClass -ceq 'harness') { return @{ persist=$false; ledger=$false; route='Wait' } }
        if ($FailureClass -cne 'product') { return @{ persist=$false; ledger=$false; route='Wait' } }
        if ($UserInput -in @('product_b','product_c')) { return @{ persist=$true; ledger=$HasBoard; route='Wait' } }
        if ($UserInput -cne 'product_a') { return @{ persist=$false; ledger=$false; route='Wait' } }
        if ($AlreadyConsumed) { return @{ persist=$false; ledger=$false; route='Wait' } }
        $cmd = if ($Lane -ceq 'wp') { 'do' } elseif ($Lane -ceq 'proposal') { 'fix proposal' } else { 'fix change' }
        return @{ persist=$true; ledger=$HasBoard; route=$cmd }
    }
    foreach ($lane in @('wp','proposal','change')) {
        $okA = Resolve-InSessionAuth $lane 'product' 'product_a' $true $false
        Assert ($okA.persist -and $okA.ledger -and $okA.route -ne 'Wait') ("Explicit product (a) persists disposition+Ledger and routes fixer ($lane)")
        $noBoardA = Resolve-InSessionAuth $lane 'product' 'product_a' $false $false
        Assert ($noBoardA.persist -and -not $noBoardA.ledger -and $noBoardA.route -ne 'Wait') ("Explicit product (a) without board does not require creating board ($lane)")
        foreach ($disp in @('product_b','product_c')) {
            $bcBoard = Resolve-InSessionAuth $lane 'product' $disp $true $false
            Assert ($bcBoard.persist -and $bcBoard.ledger -and $bcBoard.route -ceq 'Wait') ("Explicit $disp persists disposition+Ledger and stays Wait ($lane)")
            $bcNoBoard = Resolve-InSessionAuth $lane 'product' $disp $false $false
            Assert ($bcNoBoard.persist -and -not $bcNoBoard.ledger -and $bcNoBoard.route -ceq 'Wait') ("Explicit $disp without board does not create board ($lane)")
        }
        $unknownCls = Resolve-InSessionAuth $lane 'unknown' 'product_a' $true $false
        Assert (-not $unknownCls.persist -and -not $unknownCls.ledger -and $unknownCls.route -ceq 'Wait') ("Unknown failure_class with product_a fails closed with Wait ($lane)")
        $ordConfirm = Resolve-InSessionAuth $lane 'product' 'ordinary_confirm' $true $false
        Assert (-not $ordConfirm.persist -and -not $ordConfirm.ledger -and $ordConfirm.route -ceq 'Wait') ("Ordinary confirmation never creates (a) auth ($lane)")
        $directEdit = Resolve-InSessionAuth $lane 'product' 'fix_directly' $true $false
        Assert (-not $directEdit.persist -and -not $directEdit.ledger -and $directEdit.route -ceq 'Wait') ("Direct-edit request never creates (a) auth ($lane)")
        $designA = Resolve-InSessionAuth $lane 'design' 'product_a' $true $false
        Assert (-not $designA.persist -and -not $designA.ledger -and $designA.route -ceq 'triage') ("Plain (a) on design stays triage with zero auth ($lane)")
        $harnessA = Resolve-InSessionAuth $lane 'harness' 'product_a' $true $false
        Assert (-not $harnessA.persist -and -not $harnessA.ledger -and $harnessA.route -ceq 'Wait') ("Plain (a) on harness stays Wait with zero auth ($lane)")
        $staleA = Resolve-InSessionAuth $lane 'product' 'product_a' $true $true
        Assert (-not $staleA.persist -and -not $staleA.ledger -and $staleA.route -ceq 'Wait') ("Consumed (a) is rejected with Wait ($lane)")
    }
    $reviewContract=(Get-Content -LiteralPath (Join-Path $PackageRoot 'payload/docs/ai-collaboration/v2/references/change-review-and-archive.md') -Raw -Encoding UTF8).Replace([string][char]0x60,'')
    foreach ($duty in @(
        'Read openspec/changes/<change-id>/', 'proposal.md, design.md, specs/, and tasks.md',
        'complete change diff', 'OpenSpec compliance, docs, and evidence',
        'board.md and finish.md', 'finite, objectively verifiable pass criteria'
    )) { Assert ($reviewContract.Contains($duty)) ('Change review requires: '+$duty) }
    $proposalFixSection=[regex]::Match($reviewContract,'(?ms)^- \*\*fix proposal\*\*:.*?(?=^- \*\*fix change\*\*:|\z)').Value
    $changeFixSection=[regex]::Match($reviewContract,'(?ms)^- \*\*fix change\*\*:.*?(?=^## |\z)').Value
    Assert ($proposalFixSection.Contains('original independent proposal review session') -and
        $proposalFixSection.Contains('Command: review proposal <change-id>') -and
        $proposalFixSection.Contains('Alternate: none')) 'Proposal fix routes to the original independent review session'
    Assert ($changeFixSection.Contains('independent change review') -and
        $changeFixSection.Contains('Command: review change <change-id>') -and
        $changeFixSection.Contains('Alternate: none')) 'Change fix routes to independent change review'
    function Test-FormalTarget([string]$Root,[string]$Change,[string]$Relative) {
        if ([string]::IsNullOrWhiteSpace($Relative)) { return $false }
        $rel=$Relative.Replace('\','/')
        if ($rel.Contains('..') -or $rel.StartsWith('/') -or ($rel -match '^[A-Za-z]:')) { return $false }
        if ($rel -notmatch ('^docs/reviews/'+[regex]::Escape($Change)+'/[^/]+$')) { return $false }
        $rootFull=[IO.Path]::GetFullPath($Root).TrimEnd('\')
        $full=[IO.Path]::GetFullPath((Join-Path $Root ($rel.Replace('/','\'))))
        $prefix=$rootFull+[IO.Path]::DirectorySeparatorChar
        if (-not $full.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)) { return $false }
        $cursor=$full
        while ($cursor.Length -ge $rootFull.Length) {
            if (Test-Path -LiteralPath $cursor) {
                if (((Get-Item -LiteralPath $cursor -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { return $false }
            }
            $parent=Split-Path -Parent $cursor
            if ([string]::IsNullOrEmpty($parent) -or $parent -eq $cursor) { break }
            $cursor=$parent
        }
        return $true
    }
    function Test-MixedFile([string]$Path) {
        if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
        return ([IO.File]::ReadAllText($Path) -match '(?m)^purpose: (incident|architecture|requirement)\s*$')
    }
    function Test-SameRecord([string]$Text,[string]$Inputs,[string]$Verdict) {
        if ([string]::IsNullOrEmpty($Text)) { return $false }
        $in=[regex]::Match($Text,'(?m)^Inputs: ([^\r\n]+)$'); $ver=[regex]::Match($Text,'(?m)^Verdict: ([^\r\n]+)$')
        if (-not $in.Success -or -not $ver.Success) { return $false }
        return ($in.Groups[1].Value.Trim() -ceq $Inputs -and $ver.Groups[1].Value.Trim() -ceq $Verdict)
    }
    function Test-ExplicitIdentityConflict([string]$Text,[string]$Change,[string]$Round) {
        if ([string]::IsNullOrEmpty($Text)) { return $false }
        foreach ($changeHit in [regex]::Matches($Text,'(?m)^Change: ([^\r\n]+)$')) {
            if ($changeHit.Groups[1].Value.Trim() -cne $Change) { return $true }
        }
        foreach ($evidenceHit in [regex]::Matches($Text,'(?m)^Evidence: ([^\r\n]+)$')) {
            $marker=[regex]::Match($evidenceHit.Groups[1].Value,'#Round-(\d+)')
            if ($marker.Success -and $marker.Groups[1].Value -cne $Round) { return $true }
        }
        return $false
    }
    function Get-RoundSection([string]$Text,[string]$Round) {
        if ([string]::IsNullOrEmpty($Text)) { return '' }
        $match=[regex]::Match($Text,('(?s)## Round '+[regex]::Escape($Round)+'\r?\n(.*?)(?=\r?\n## Round |\z)'))
        if (-not $match.Success) { return '' }
        return $match.Groups[1].Value
    }
    function Format-CloseoutCard([string]$Primary,[string]$Command,[string]$Gate,[string]$Alternate,[string[]]$Options) {
        $body=@(
            ('Primary: '+$Primary),
            ('Command: '+$Command),
            'Axes: Risk S; Difficulty C3; Size/Rhythm S / 可断点',
            ('Gate: '+$Gate),
            ('Alternate: '+$Alternate)
        ) -join "`n"
        if ($Command -eq 'Wait') {
            if ($null -eq $Options -or $Options.Count -lt 1 -or $Options.Count -gt 3) { throw 'Wait card needs 1-3 numbered options' }
            return (($Options -join "`n")+"`n"+$body)
        }
        return $body
    }
    function Assert-CloseoutCard([string]$Card,[string]$Command,[string]$Gate,[string]$Alternate) {
        $lines=@($Card -split "`r?`n" | Where-Object { $_ -match '^(Primary|Command|Axes|Gate|Alternate):' })
        Assert ($lines.Count -eq 5) 'Closeout card has five lines'
        Assert ($lines[0].StartsWith('Primary: ')) 'Card primary is present'
        Assert ($lines[1] -ceq ('Command: '+$Command)) ('Card command is '+$Command)
        Assert ($lines[2].StartsWith('Axes: ')) 'Card axes are present'
        Assert ($lines[3] -ceq ('Gate: '+$Gate)) ('Card gate is '+$Gate)
        Assert ($lines[4] -ceq ('Alternate: '+$Alternate)) ('Card alternate is '+$Alternate)
        $opts=@($Card -split "`r?`n" | Where-Object { $_ -match '^[1-3]\. ' })
        if ($Command -eq 'Wait') { Assert ($opts.Count -ge 1 -and $opts.Count -le 3) 'Wait card lists 1-3 numbered options' }
        else { Assert ($opts.Count -eq 0) 'Non-wait card has no owner-option list' }
    }
    function Get-CloseoutCard([string]$Focus,[string[]]$LocalIds,[string[]]$ExternalIds,[string]$ReadyWp,[bool]$UnsafeTarget,[string]$Gap,[int]$BlockCount=0,[bool]$Recovered=$false,[string]$ReviewedEvidence='',[string]$CurrentEvidence='',[bool]$EvidenceKnown=$true,[string]$OpenRisk='') {
        if ($null -eq $LocalIds) { $LocalIds=@() }
        if ($null -eq $ExternalIds) { $ExternalIds=@() }
        $alternate='none'
        if ($LocalIds.Count -ge 1 -and -not [string]::IsNullOrWhiteSpace($ReadyWp)) { $alternate='do demo '+$ReadyWp }
        if ($BlockCount -ge 2 -and -not $Recovered) {
            return Format-CloseoutCard 'wait for owner recovery of the blocked acceptance' 'Wait' 'blocked count 2 without recovery' 'none' @(
                '1. Reply (a) to authorize one bounded extra fix and review cycle for the blocked acceptance',
                '2. Reply (b) to defer the blocked acceptance and keep it unchecked',
                '3. Reply (c) to record an owner-limited acceptance that is not a technical pass'
            )
        }
        if ($UnsafeTarget) {
            return Format-CloseoutCard 'wait for a safe formal-record target' 'Wait' 'unsafe-target' 'none' @(
                '1. Reply with a safe docs/reviews/demo/index.md and round-1.md under the change root',
                '2. Reply that demo does not require a formal record'
            )
        }
        $evidenceDiff=(-not [string]::IsNullOrWhiteSpace($ReviewedEvidence) -and -not [string]::IsNullOrWhiteSpace($CurrentEvidence) -and $ReviewedEvidence -cne $CurrentEvidence)
        if ((-not $EvidenceKnown) -or $evidenceDiff) {
            $why= if (-not $EvidenceKnown) { 'match evidence is missing' } else { 'affected inputs do not match the reviewed PASS' }
            return Format-CloseoutCard 'independent change review' 'review change demo' $why 'none' $null
        }
        if ($OpenRisk -ceq 'M' -or $OpenRisk -ceq 'H') {
            return Format-CloseoutCard 'independent change review' 'review change demo' ('open '+$OpenRisk+' gate on the substantive revision') 'none' $null
        }
        if ($LocalIds.Count -eq 0 -and $ExternalIds.Count -eq 0) { return Format-CloseoutCard 'close the change' 'none' 'closed' 'none' $null }
        if ($LocalIds.Count -eq 0) {
            return Format-CloseoutCard 'wait for external evidence' 'Wait' $ExternalIds[0] 'none' @(
                ('1. Reply when evidence for '+$ExternalIds[0]+' is recorded'),
                ('2. Reply (b) to defer '+$ExternalIds[0]+' and keep it unchecked')
            )
        }
        if (-not [string]::IsNullOrWhiteSpace($Focus)) {
            $gate= if (-not [string]::IsNullOrWhiteSpace($Gap)) { $Gap } else { $Focus }
            return Format-CloseoutCard 'finish the unclosed focus' ('finish demo scope: '+$Focus) $gate $alternate $null
        }
        if ($LocalIds.Count -eq 1) { return Format-CloseoutCard 'finish the remaining local item' ('finish demo scope: '+$LocalIds[0]) $LocalIds[0] $alternate $null }
        return Format-CloseoutCard 'finish the remaining local work' 'finish demo' 'local-work' $alternate $null
    }
    function Test-ArchiveAllowed([string]$Mode,[string]$Verdict) { return ($Mode -eq 'review-change' -and $Verdict -eq 'PASS') }
    function Sync-FormalRecord([string]$Root,[string]$Change,[string]$Verdict,[string]$Inputs,[string]$Scope,[string]$Open) {
        if ($Verdict -ne 'PASS') { return 'skipped' }
        $roundRel="docs/reviews/$Change/round-1.md"; $indexRel="docs/reviews/$Change/index.md"
        if (-not (Test-FormalTarget $Root $Change $roundRel) -or -not (Test-FormalTarget $Root $Change $indexRel)) { return 'refused' }
        $roundPath=Join-Path $Root ($roundRel.Replace('/','\')); $indexPath=Join-Path $Root ($indexRel.Replace('/','\'))
        if ((Test-MixedFile $roundPath) -or (Test-MixedFile $indexPath)) { return 'mixed' }
        $roundText= if (Test-Path -LiteralPath $roundPath -PathType Leaf) { [IO.File]::ReadAllText($roundPath) } else { '' }
        if ($roundText -and ((Test-ExplicitIdentityConflict $roundText $Change '1') -or -not (Test-SameRecord $roundText $Inputs $Verdict))) { return 'conflict' }
        $indexText= if (Test-Path -LiteralPath $indexPath -PathType Leaf) { [IO.File]::ReadAllText($indexPath) } else { '' }
        $section=Get-RoundSection $indexText '1'
        if ($section -and ((Test-ExplicitIdentityConflict $section $Change '1') -or -not (Test-SameRecord $section $Inputs $Verdict))) { return 'conflict' }
        $body="Change: $Change`nScope: $Scope`nInputs: $Inputs`nVerdict: $Verdict`nVerification: fixture`nEvidence: review-change.md#Round-1`nOpen: $Open`n"
        $wroteRound=$false; $wroteIndex=$false
        if (-not $roundText) { Write-Project $Root $roundRel $body; $wroteRound=$true }
        if (-not (Test-SameRecord $section $Inputs $Verdict)) {
            if ([string]::IsNullOrEmpty($indexText)) { $indexText="Hand-written: do not drop`n" }
            Write-Project $Root $indexRel ($indexText.TrimEnd()+"`n`n## Round 1`n"+$body)
            $wroteIndex=$true
        }
        $roundBack=[IO.File]::ReadAllText($roundPath); $indexBack=[IO.File]::ReadAllText($indexPath); $sectionBack=Get-RoundSection $indexBack '1'
        if ((Test-ExplicitIdentityConflict $roundBack $Change '1') -or (Test-ExplicitIdentityConflict $sectionBack $Change '1') -or -not (Test-SameRecord $roundBack $Inputs $Verdict) -or -not (Test-SameRecord $sectionBack $Inputs $Verdict) -or $indexBack -notlike '*Hand-written: do not drop*') { return 'readback-failed' }
        if ($wroteRound -and $wroteIndex) { return 'synced' }
        if ($wroteIndex) { return 'resumed' }
        return 'unchanged'
    }

    $relay=New-Project 'closeout-rehearsal'
    Write-Project $relay 'src/app.txt' 'product'
    Write-Project $relay 'openspec/changes/demo/tasks.md' "- [x] 4.1 on-site`n- [x] 4.2 architecture`n- [ ] 4.3 formal record`n"
    Write-Project $relay '.ai/relay/demo/board.md' "已完成 80%`n"
    Write-Project $relay '.ai/relay/demo/review-change.md' "## Round 1`nVerdict: PASS`nInputs: sha256:abc`n"
    Write-Project $relay 'docs/reviews/demo/index.md' "Hand-written: do not drop`n"
    $productHash=(Get-FileHash -LiteralPath (Join-Path $relay 'src/app.txt') -Algorithm SHA256).Hash
    $sync=Sync-FormalRecord $relay 'demo' 'PASS' 'sha256:abc' '4.3' 'none'
    Assert ($sync -eq 'synced') 'Transcription-only sync writes round then index'
    $tasks=[IO.File]::ReadAllText((Join-Path $relay 'openspec/changes/demo/tasks.md')) -replace '- \[ \] 4\.3 formal record','- [x] 4.3 formal record'
    Write-Project $relay 'openspec/changes/demo/tasks.md' $tasks
    Write-Project $relay '.ai/relay/demo/board.md' "已完成 100%`n"
    $card=Get-CloseoutCard '' @() @() '' $false ''
    Assert-CloseoutCard $card 'none' 'closed' 'none'
    Assert (([IO.File]::ReadAllText((Join-Path $relay 'docs/reviews/demo/index.md'))).Contains('Hand-written: do not drop')) 'Index keeps human text'
    Assert ((@([regex]::Matches(([IO.File]::ReadAllText((Join-Path $relay '.ai/relay/demo/review-change.md'))),'## Round')).Count) -eq 1) 'Sync does not add a review round'
    Assert ((Get-FileHash -LiteralPath (Join-Path $relay 'src/app.txt') -Algorithm SHA256).Hash -ceq $productHash) 'Formal sync does not touch product bytes'
    Assert (([IO.File]::ReadAllText((Join-Path $relay 'openspec/changes/demo/tasks.md'))).Contains('- [x] 4.3 formal record')) 'Record task ticks only after readback'

    $plain=New-Project 'no-formal-record'
    Write-Project $plain 'openspec/changes/demo/tasks.md' "- [x] 4.1`n"
    Write-Project $plain '.ai/relay/demo/board.md' "已完成 100%`n"
    $beforePlain=Tree $plain
    Assert (-not (Test-Path -LiteralPath (Join-Path $plain 'docs/reviews'))) 'No-record change creates no archive directory'
    Assert-CloseoutCard (Get-CloseoutCard '' @() @() '' $false '') 'none' 'closed' 'none'
    Assert ((Tree $plain) -ceq $beforePlain) 'No-record rehearsal writes nothing'

    $onsite=New-Project 'onsite-only'
    Write-Project $onsite 'openspec/changes/demo/tasks.md' "- [ ] 4.1 on-site`n- [x] 4.2`n- [x] 4.3`n"
    Write-Project $onsite '.ai/relay/demo/board.md' "已完成 80%`n"
    $onsiteCard=Get-CloseoutCard '' @() @('4.1') '' $false ''
    Assert-CloseoutCard $onsiteCard 'Wait' '4.1' 'none'
    Assert (([IO.File]::ReadAllText((Join-Path $onsite 'openspec/changes/demo/tasks.md'))).Contains('- [ ] 4.1 on-site')) 'On-site task stays unchecked'
    Assert (([IO.File]::ReadAllText((Join-Path $onsite '.ai/relay/demo/board.md'))).Contains('已完成 80%')) 'On-site remainder keeps actual progress'

    $focusedOnsiteBefore=Tree $onsite
    Assert-CloseoutCard (Get-CloseoutCard 'section 4' @() @('4.1') '' $false '4.1 onsite') 'Wait' '4.1' 'none'
    Assert ((Tree $onsite) -ceq $focusedOnsiteBefore) 'Focused external-only remainder keeps unchecked tasks and actual progress unchanged'

    $arch=New-Project 'architecture-fix'
    Write-Project $arch 'openspec/changes/demo/tasks.md' "- [ ] 4.1 on-site`n- [ ] 4.2 architecture`n"
    Write-Project $arch '.ai/relay/demo/board.md' "已完成 60%`n"
    Assert-CloseoutCard (Get-CloseoutCard '' @('4.2') @('4.1') '' $false '') 'finish demo scope: 4.2' '4.2' 'none'
    Write-Project $arch 'docs/architecture.md' 'revised architecture description'
    Assert-CloseoutCard (Get-CloseoutCard '' @('4.2') @('4.1') '' $false '' 0 $false '' '' $true 'H') 'review change demo' 'open H gate on the substantive revision' 'none'
    Assert (([IO.File]::ReadAllText((Join-Path $arch 'openspec/changes/demo/tasks.md'))).Contains('- [ ] 4.2 architecture')) 'H revision leaves 4.2 unchecked'
    $empty=New-Project 'architecture-empty-gate'
    Write-Project $empty 'openspec/changes/demo/tasks.md' "- [ ] 4.1 on-site`n- [x] 4.2 architecture`n"
    Write-Project $empty '.ai/relay/demo/board.md' "已完成 80%`n"
    Assert-CloseoutCard (Get-CloseoutCard '' @() @('4.1') '' $false '') 'Wait' '4.1' 'none'
    Assert (([IO.File]::ReadAllText((Join-Path $empty '.ai/relay/demo/board.md'))) -notlike '*100%*') 'Empty-gate close does not force 100%'

    Assert-CloseoutCard (Get-CloseoutCard '' @('record','tasks','board') @() '' $false '') 'finish demo' 'local-work' 'none'
    $focusCard=Get-CloseoutCard 'section 4' @('4.2') @() '' $false '4.2 formal record'
    Assert-CloseoutCard $focusCard 'finish demo scope: section 4' '4.2 formal record' 'none'
    Assert ($focusCard -notlike '*scope: 4.2*') 'Unclosed focus is not narrowed to 4.2'
    Assert-CloseoutCard (Get-CloseoutCard '' @('4.2','4.4') @() 'WP-05' $false '') 'finish demo' 'local-work' 'do demo WP-05'

    $pre=New-Project 'precheck-unsafe'
    $preBefore=Tree $pre
    Assert (-not (Test-FormalTarget $pre 'demo' 'docs/reviews/demo/../../outside.md')) 'Precheck rejects a traversal archive target'
    Assert-CloseoutCard (Get-CloseoutCard '' @('4.3') @() '' $true '') 'Wait' 'unsafe-target' 'none'
    Assert (-not (Test-Path -LiteralPath (Join-Path $pre '.ai/relay/demo/review-change.md'))) 'Precheck does not pre-fill PASS'
    Assert ((Tree $pre) -ceq $preBefore) 'Unsafe precheck is zero-write'

    $negative=New-Project 'negative-writes'
    Write-Project $negative 'src/app.txt' 'product'
    Write-Project $negative 'docs/reviews/demo/index.md' "purpose: incident`nHand-written: do not drop`n"
    Write-Project $negative 'docs/reviews/demo/round-1.md' "Inputs: sha256:abc`nVerdict: FIX REQUIRED`n"
    $negHash=(Get-FileHash -LiteralPath (Join-Path $negative 'docs/reviews/demo/index.md') -Algorithm SHA256).Hash
    $roundHash=(Get-FileHash -LiteralPath (Join-Path $negative 'docs/reviews/demo/round-1.md') -Algorithm SHA256).Hash
    foreach ($mode in @('review-proposal','review-wp','fix-change')) {
        Assert (-not (Test-ArchiveAllowed $mode 'PASS')) ('Archive sync stays off for '+$mode)
    }
    Assert (-not (Test-ArchiveAllowed 'review-change' 'FIX REQUIRED')) 'Non-PASS does not allow archive sync'
    Assert (-not (Test-ArchiveAllowed 'review-change' 'blocked')) 'Blocked verdict does not allow archive sync'
    Assert (-not (Test-FormalTarget $negative 'demo' 'docs/reviews/other/index.md')) 'Cross-change archive path is refused'
    Assert ((Sync-FormalRecord $negative 'demo' 'FIX REQUIRED' 'sha256:abc' '4.3' 'blocker') -eq 'skipped') 'Non-PASS sync does not write'
    Assert ((Sync-FormalRecord $negative 'demo' 'PASS' 'sha256:abc' '4.3' 'none') -eq 'mixed') 'Mixed-purpose index is not overwritten'
    $clash=New-Project 'round-conflict'
    Write-Project $clash 'docs/reviews/demo/round-1.md' "Inputs: sha256:abc`nVerdict: FIX REQUIRED`n"
    Write-Project $clash 'docs/reviews/demo/index.md' "Hand-written: do not drop`n"
    $clashRound=(Get-FileHash -LiteralPath (Join-Path $clash 'docs/reviews/demo/round-1.md') -Algorithm SHA256).Hash
    $clashIndex=(Get-FileHash -LiteralPath (Join-Path $clash 'docs/reviews/demo/index.md') -Algorithm SHA256).Hash
    Assert ((Sync-FormalRecord $clash 'demo' 'PASS' 'sha256:abc' '4.3' 'none') -eq 'conflict') 'Same-round conflicting verdict is not overwritten'
    Assert ((Get-FileHash -LiteralPath (Join-Path $clash 'docs/reviews/demo/round-1.md') -Algorithm SHA256).Hash -ceq $clashRound) 'Conflict keeps the original round'
    Assert ((Get-FileHash -LiteralPath (Join-Path $clash 'docs/reviews/demo/index.md') -Algorithm SHA256).Hash -ceq $clashIndex) 'Conflict does not append a second index section'
    Assert ((Get-FileHash -LiteralPath (Join-Path $negative 'docs/reviews/demo/index.md') -Algorithm SHA256).Hash -ceq $negHash) 'Negative archive attempts keep the index'
    Assert ((Get-FileHash -LiteralPath (Join-Path $negative 'docs/reviews/demo/round-1.md') -Algorithm SHA256).Hash -ceq $roundHash) 'Conflicting round bytes stay put'

    $outside=New-Project 'link-outside'
    $null=New-Item -ItemType Directory -Path (Join-Path $outside 'vault') -Force
    Write-Project $outside 'vault/secret.md' 'secret'
    $linked=New-Project 'link-escape'
    $null=New-Item -ItemType Directory -Path (Join-Path $linked 'docs') -Force
    $null=New-Item -ItemType Junction -Path (Join-Path $linked 'docs/reviews') -Target (Join-Path $outside 'vault')
    $secretHash=(Get-FileHash -LiteralPath (Join-Path $outside 'vault/secret.md') -Algorithm SHA256).Hash
    Assert (-not (Test-FormalTarget $linked 'demo' 'docs/reviews/demo/index.md')) 'Link escape is not a safe archive target'
    Assert ((Get-FileHash -LiteralPath (Join-Path $outside 'vault/secret.md') -Algorithm SHA256).Hash -ceq $secretHash) 'Refused link does not change the outside file'

    $gap=New-Project 'index-interrupt'
    Write-Project $gap '.ai/relay/demo/review-change.md' "## Round 1`nVerdict: PASS`nInputs: sha256:abc`n"
    Write-Project $gap 'openspec/changes/demo/tasks.md' "- [ ] 4.3 formal record`n"
    $roundRel='docs/reviews/demo/round-1.md'
    Assert ((Test-FormalTarget $gap 'demo' $roundRel)) 'Round path is inside the change archive'
    Write-Project $gap $roundRel "Scope: 4.3`nInputs: sha256:abc`nVerdict: PASS`nVerification: fixture`nEvidence: review-change.md#Round-1`nOpen: none`n"
    $savedRound=(Get-FileHash -LiteralPath (Join-Path $gap 'docs/reviews/demo/round-1.md') -Algorithm SHA256).Hash
    $report=[IO.File]::ReadAllText((Join-Path $gap '.ai/relay/demo/review-change.md'))
    Write-Project $gap '.ai/relay/demo/review-change.md' ($report.TrimEnd()+"`nMissing: index.md`n")
    Assert-CloseoutCard (Get-CloseoutCard '' @('4.3') @() '' $false '') 'finish demo scope: 4.3' '4.3' 'none'
    Assert (([IO.File]::ReadAllText((Join-Path $gap 'openspec/changes/demo/tasks.md'))).Contains('- [ ] 4.3')) 'Interrupted record task stays unchecked'
    $resume=Sync-FormalRecord $gap 'demo' 'PASS' 'sha256:abc' '4.3' 'none'
    Assert ($resume -eq 'resumed') 'Resume fills only the missing index'
    Assert ((Get-FileHash -LiteralPath (Join-Path $gap 'docs/reviews/demo/round-1.md') -Algorithm SHA256).Hash -ceq $savedRound) 'Resume does not rewrite the round'
    Assert ((@([regex]::Matches(([IO.File]::ReadAllText((Join-Path $gap '.ai/relay/demo/review-change.md'))),'## Round')).Count) -eq 1) 'Resume does not consume a review round'
    $indexOnce=[IO.File]::ReadAllText((Join-Path $gap 'docs/reviews/demo/index.md'))
    Assert ((@([regex]::Matches($indexOnce,'## Round 1')).Count) -eq 1) 'First resume appends one index section'
    $indexHash=(Get-FileHash -LiteralPath (Join-Path $gap 'docs/reviews/demo/index.md') -Algorithm SHA256).Hash
    $again=Sync-FormalRecord $gap 'demo' 'PASS' 'sha256:abc' '4.3' 'none'
    Assert ($again -eq 'unchanged') 'Second resume does not duplicate the index'
    Assert ((Get-FileHash -LiteralPath (Join-Path $gap 'docs/reviews/demo/index.md') -Algorithm SHA256).Hash -ceq $indexHash) 'Second resume keeps index bytes'

    $drift=New-Project 'input-drift'
    Write-Project $drift 'src/app.txt' 'changed-after-pass'
    Write-Project $drift 'openspec/changes/demo/tasks.md' "- [ ] 4.2 behavior`n- [x] 4.3 record`n"
    Write-Project $drift '.ai/relay/demo/board.md' "4.2 | blocked | signature SIG-7 | count=2`n已完成 50%`n"
    Write-Project $drift '.ai/relay/demo/review-change.md' "## Round 1`nVerdict: PASS`nInputs: sha256:reviewed`n"
    $driftBefore=Tree $drift
    $driftBoard=[IO.File]::ReadAllText((Join-Path $drift '.ai/relay/demo/board.md'))
    $driftReport=[IO.File]::ReadAllText((Join-Path $drift '.ai/relay/demo/review-change.md'))
    $blockMatch=[regex]::Match($driftBoard,'count=(\d+)')
    $inputMatch=[regex]::Match($driftReport,'(?m)^Inputs: ([^\r\n]+)$')
    $currentEvidence=(Get-FileHash -LiteralPath (Join-Path $drift 'src/app.txt') -Algorithm SHA256).Hash
    Assert ($blockMatch.Success -and [int]$blockMatch.Groups[1].Value -eq 2) 'Blocked drift records count 2'
    Assert ($inputMatch.Success -and $currentEvidence -cne $inputMatch.Groups[1].Value.Trim()) 'Blocked drift compares reviewed and current evidence'
    Assert-CloseoutCard (Get-CloseoutCard '' @('4.2') @() '' $false '' ([int]$blockMatch.Groups[1].Value) $false $inputMatch.Groups[1].Value.Trim() $currentEvidence $true '') 'Wait' 'blocked count 2 without recovery' 'none'
    $openDrift=New-Project 'unblocked-drift'
    Write-Project $openDrift 'src/app.txt' 'changed-after-pass'
    Write-Project $openDrift 'openspec/changes/demo/tasks.md' "- [ ] 4.2 behavior`n- [x] 4.3 record`n"
    Write-Project $openDrift '.ai/relay/demo/review-change.md' "## Round 1`nVerdict: PASS`nInputs: sha256:reviewed`n"
    $openBefore=Tree $openDrift
    $openReviewed=([regex]::Match(([IO.File]::ReadAllText((Join-Path $openDrift '.ai/relay/demo/review-change.md'))),'(?m)^Inputs: ([^\r\n]+)$')).Groups[1].Value.Trim()
    $openCurrent=(Get-FileHash -LiteralPath (Join-Path $openDrift 'src/app.txt') -Algorithm SHA256).Hash
    Assert-CloseoutCard (Get-CloseoutCard '' @('4.2') @() '' $false '' 0 $false $openReviewed $openCurrent $true '') 'review change demo' 'affected inputs do not match the reviewed PASS' 'none'
    Assert ((Tree $openDrift) -ceq $openBefore) 'Unblocked drift does not mirror ticks'
    $missing=New-Project 'missing-match'
    Write-Project $missing 'openspec/changes/demo/tasks.md' "- [ ] 4.2 behavior`n- [x] 4.3 record`n"
    $missingBefore=Tree $missing
    Assert-CloseoutCard (Get-CloseoutCard '' @('4.2') @() '' $false '' 0 $false '' '' $false '') 'review change demo' 'match evidence is missing' 'none'
    Assert ((Tree $missing) -ceq $missingBefore) 'Missing match evidence does not mirror ticks'
    Assert ((Tree $drift) -ceq $driftBefore) 'Blocked drift rehearsal does not mirror ticks'
    Assert (([IO.File]::ReadAllText((Join-Path $drift '.ai/relay/demo/board.md'))).Contains('signature SIG-7 | count=2')) 'Reopen keeps the blocked signature and count'
    Assert (([IO.File]::ReadAllText((Join-Path $drift 'openspec/changes/demo/tasks.md'))).Contains('- [x] 4.3 record')) 'Unaffected item stays closed'

    $partial=New-Project 'partial-pass'
    Write-Project $partial 'openspec/changes/demo/tasks.md' "- [ ] 4.2 architecture`n- [x] 4.3 record`n"
    Write-Project $partial '.ai/relay/demo/board.md' "已完成 20%`n"
    Assert (([IO.File]::ReadAllText((Join-Path $partial '.ai/relay/demo/board.md'))) -ne "已完成 100%`n") 'Partial PASS does not force 100%'
    Assert (([IO.File]::ReadAllText((Join-Path $partial 'openspec/changes/demo/tasks.md'))).Contains('- [ ] 4.2 architecture')) 'Uncovered partial item stays open'
    Assert-CloseoutCard (Get-CloseoutCard '' @('4.2') @() '' $false '') 'finish demo scope: 4.2' '4.2' 'none'

    $pure=New-Project 'pure-record-diff'
    Write-Project $pure 'openspec/changes/demo/tasks.md' "- [x] 4.3 formal record`n"
    Write-Project $pure '.ai/relay/demo/board.md' "已完成 100%`n"
    Write-Project $pure '.ai/relay/demo/review-change.md' "## Round 1`nVerdict: PASS`nInputs: sha256:abc`n"
    Write-Project $pure 'docs/reviews/demo/index.md' "Hand-written: do not drop`n"
    $pureSync=Sync-FormalRecord $pure 'demo' 'PASS' 'sha256:abc' '4.3' 'none'
    Assert ($pureSync -eq 'synced') 'Pure record diff is transcribed without a new round'
    Assert ((@([regex]::Matches(([IO.File]::ReadAllText((Join-Path $pure '.ai/relay/demo/review-change.md'))),'## Round')).Count) -eq 1) 'Pure record diff keeps the original round'
    Assert-CloseoutCard (Get-CloseoutCard '' @() @() '' $false '') 'none' 'closed' 'none'

    $composite=New-Project 'composite-task'
    $compositeText="- [ ] 4.2 verify + record + architecture + on-site`nWeight: 40%`n"
    Write-Project $composite 'openspec/changes/demo/tasks.md' $compositeText
    Assert (([IO.File]::ReadAllText((Join-Path $composite 'openspec/changes/demo/tasks.md'))) -ceq $compositeText) 'Partial composite evidence does not tick or split weight'

    $mismatch=New-Project 'input-mismatch'
    $mismatchRound="Scope: 4.3`nInputs: sha256:aaa`nVerdict: PASS`nVerification: fixture`nEvidence: review-change.md#Round-1`nOpen: none`n"
    Write-Project $mismatch 'docs/reviews/demo/round-1.md' $mismatchRound
    $mismatchHash=(Get-FileHash -LiteralPath (Join-Path $mismatch 'docs/reviews/demo/round-1.md') -Algorithm SHA256).Hash
    Assert ((Sync-FormalRecord $mismatch 'demo' 'PASS' 'sha256:bbb' '4.3' 'none') -eq 'conflict') 'Mismatched inputs do not resume onto a saved PASS'
    Assert ((Get-FileHash -LiteralPath (Join-Path $mismatch 'docs/reviews/demo/round-1.md') -Algorithm SHA256).Hash -ceq $mismatchHash) 'Mismatched inputs keep the saved round bytes'
    Assert (-not (Test-Path -LiteralPath (Join-Path $mismatch 'docs/reviews/demo/index.md'))) 'Mismatched inputs do not create an index for input B'

    $identity=New-Project 'identity-conflict'
    $identityRound="Change: other`nScope: 4.3`nInputs: sha256:abc`nVerdict: PASS`nVerification: fixture`nEvidence: review-change.md#Round-2`nOpen: none`n"
    Write-Project $identity 'docs/reviews/demo/round-1.md' $identityRound
    $identityHash=(Get-FileHash -LiteralPath (Join-Path $identity 'docs/reviews/demo/round-1.md') -Algorithm SHA256).Hash
    Assert ((Sync-FormalRecord $identity 'demo' 'PASS' 'sha256:abc' '4.3' 'none') -eq 'conflict') 'Explicit change or round identity conflicts are not resumed'
    Assert ((Get-FileHash -LiteralPath (Join-Path $identity 'docs/reviews/demo/round-1.md') -Algorithm SHA256).Hash -ceq $identityHash) 'Identity conflict keeps the incompatible round bytes'
    Assert (-not (Test-Path -LiteralPath (Join-Path $identity 'docs/reviews/demo/index.md'))) 'Identity conflict does not create an index'

    $indexIdentity=New-Project 'index-identity-conflict'
    Write-Project $indexIdentity 'docs/reviews/demo/round-1.md' "Scope: 4.3`nInputs: sha256:abc`nVerdict: PASS`nVerification: fixture`nEvidence: review-change.md#Round-1`nOpen: none`n"
    Write-Project $indexIdentity 'docs/reviews/demo/index.md' "Hand-written: do not drop`n`n## Round 1`nChange: other`nInputs: sha256:abc`nVerdict: PASS`nEvidence: review-change.md#Round-2`n`n## Round 2`nInputs: sha256:older`nVerdict: PASS`nEvidence: review-change.md#Round-2`n"
    $indexIdentityRound=(Get-FileHash -LiteralPath (Join-Path $indexIdentity 'docs/reviews/demo/round-1.md') -Algorithm SHA256).Hash
    $indexIdentityIndex=(Get-FileHash -LiteralPath (Join-Path $indexIdentity 'docs/reviews/demo/index.md') -Algorithm SHA256).Hash
    Assert ((Sync-FormalRecord $indexIdentity 'demo' 'PASS' 'sha256:abc' '4.3' 'none') -eq 'conflict') 'Index section identity conflicts are not treated as unchanged'
    Assert ((Get-FileHash -LiteralPath (Join-Path $indexIdentity 'docs/reviews/demo/round-1.md') -Algorithm SHA256).Hash -ceq $indexIdentityRound) 'Index identity conflict keeps the compatible round bytes'
    Assert ((Get-FileHash -LiteralPath (Join-Path $indexIdentity 'docs/reviews/demo/index.md') -Algorithm SHA256).Hash -ceq $indexIdentityIndex) 'Index identity conflict keeps the index bytes'

    $prior=New-Project 'prior-pass'
    $priorIndex="Hand-written: do not drop`n`n## Round 2`nInputs: sha256:older`nVerdict: PASS`nEvidence: review-change.md#Round-2`n"
    Write-Project $prior 'docs/reviews/demo/index.md' $priorIndex
    $priorSync=Sync-FormalRecord $prior 'demo' 'PASS' 'sha256:abc' '4.3' 'none'
    Assert ($priorSync -eq 'synced') 'A prior round PASS does not suppress this round'
    $priorText=[IO.File]::ReadAllText((Join-Path $prior 'docs/reviews/demo/index.md'))
    Assert ($priorText.Contains('## Round 2') -and $priorText.Contains('Inputs: sha256:older')) 'Prior PASS history stays in the index'
    Assert ((@([regex]::Matches($priorText,'## Round 1')).Count) -eq 1) 'This round is appended once'
    Assert (Test-SameRecord (Get-RoundSection $priorText '1') 'sha256:abc' 'PASS') 'Appended section matches this round and these inputs'
    $priorRoundHash=(Get-FileHash -LiteralPath (Join-Path $prior 'docs/reviews/demo/round-1.md') -Algorithm SHA256).Hash
    $priorIndexHash=(Get-FileHash -LiteralPath (Join-Path $prior 'docs/reviews/demo/index.md') -Algorithm SHA256).Hash
    Assert ((Sync-FormalRecord $prior 'demo' 'PASS' 'sha256:abc' '4.3' 'none') -eq 'unchanged') 'Matching change, round, and inputs do not write again'
    Assert ((Get-FileHash -LiteralPath (Join-Path $prior 'docs/reviews/demo/round-1.md') -Algorithm SHA256).Hash -ceq $priorRoundHash) 'Second matching sync keeps the round bytes'
    Assert ((Get-FileHash -LiteralPath (Join-Path $prior 'docs/reviews/demo/index.md') -Algorithm SHA256).Hash -ceq $priorIndexHash) 'Second matching sync keeps the index bytes'

    # 13. stop-hook.ps1 synthetic contract suite (Codex / Agy / Grok, 4-tier freshness, scope routing, fail-open)
    $stopHookScript=Join-Path $PackageRoot 'payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1'
    function Invoke-StopHook([string]$Name,[string]$HostFmt,[string]$Root,[string]$StdinText,[hashtable]$EnvVars=$null) {
        $psi=New-Object Diagnostics.ProcessStartInfo
        $psi.FileName=$hostExe
        $psi.Arguments='-NoProfile -ExecutionPolicy Bypass -File "'+$stopHookScript+'" -HostFormat '+$HostFmt+' -ProjectRoot "'+$Root+'"'
        $psi.UseShellExecute=$false
        $psi.RedirectStandardInput=$true
        $psi.RedirectStandardOutput=$true
        $psi.RedirectStandardError=$true
        $psi.StandardOutputEncoding=$utf8
        $psi.StandardErrorEncoding=$utf8
        $psi.CreateNoWindow=$true
        if ($null -ne $EnvVars) {
            foreach ($k in $EnvVars.Keys) { $psi.EnvironmentVariables[$k]=[string]$EnvVars[$k] }
        }
        $proc=New-Object Diagnostics.Process
        $proc.StartInfo=$psi
        $null=$proc.Start()
        $bytes=$utf8.GetBytes($StdinText)
        $proc.StandardInput.BaseStream.Write($bytes,0,$bytes.Length)
        $proc.StandardInput.BaseStream.Flush()
        $proc.StandardInput.Close()
        $stdout=$proc.StandardOutput.ReadToEnd().Trim()
        $stderr=$proc.StandardError.ReadToEnd().Trim()
        $proc.WaitForExit()
        $res=[pscustomobject]@{name=$Name;exitCode=[int]$proc.ExitCode;stdout=$stdout;stderr=$stderr}
        $calls.Add($res)
        if ($res.exitCode -ne 0) { throw "FAIL $Name : exit $($res.exitCode) stderr=$stderr stdout=$stdout" }
        return $res
    }
    function Assert-HookBlock([object]$Res,[string]$HostFmt,[string]$Msg) {
        Assert (-not [string]::IsNullOrWhiteSpace($Res.stdout)) "$Msg (expected JSON output)"
        $obj=$Res.stdout | ConvertFrom-Json
        $keys=@($obj.PSObject.Properties | ForEach-Object { [string]$_.Name } | Sort-Object)
        if ($HostFmt -ceq 'agy') {
            Assert ($obj.decision -ceq 'continue' -and -not [string]::IsNullOrWhiteSpace([string]$obj.reason) -and (($keys -join ',') -ceq 'decision,reason')) "$Msg (Agy strict camelCase continue)"
        } else {
            Assert ($obj.decision -ceq 'block' -and -not [string]::IsNullOrWhiteSpace([string]$obj.reason)) "$Msg ($HostFmt block)"
        }
    }
    function Assert-HookAllow([object]$Res,[string]$HostFmt,[string]$Msg) {
        if ($HostFmt -ceq 'agy') {
            Assert ($Res.stdout -ceq '{}') "$Msg (Agy allow is {})"
        } else {
            Assert ([string]::IsNullOrWhiteSpace($Res.stdout)) "$Msg ($HostFmt allow is silent)"
        }
    }

    $hkProj=New-Project 'stop-hook-fixtures'
    Write-Project $hkProj '.ai/relay/CURRENT' "demo`n"

    # 13a. Codex explicit do missing Command / self-loop / stop_hook_active / CURRENT shorthand
    $r=Invoke-StopHook 'SH-01 codex missing card' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01 please implement';last_assistant_message='Investigated files, not implemented yet.'} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'Codex blocks explicit do without Command'
    $r=Invoke-StopHook 'SH-02 codex self-loop' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message="Status: DONE`nCommand: do demo WP-01"} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'Codex blocks self-referential do loop'
    $r=Invoke-StopHook 'SH-03 codex active guard' 'codex' $hkProj (@{stop_hook_active=$true;user_prompt='$engrelay do demo WP-01';last_assistant_message='Command: do demo WP-01'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'Codex allows second pass when stop_hook_active=true'
    $r=Invoke-StopHook 'SH-04 codex shorthand CURRENT' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='/engrelay do WP-01 with notes';last_assistant_message='Command: do demo WP-01'} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'Codex resolves /engrelay do WP-01 via CURRENT and blocks loop'

    # 13b. Agy NO_TOOL_CALL filter, strict protojson, continuationActive, transcriptPath extraction
    $agyTr=Join-Path $hkProj 'agy-transcript.jsonl'
    $agyLines=@(
        (@{type='USER_INPUT';content='/engrelay do demo WP-01';timestamp='2026-12-21T10:00:00Z'} | ConvertTo-Json -Compress),
        (@{type='PLANNER_RESPONSE';content="No edits made yet.`nCommand: do demo WP-01"} | ConvertTo-Json -Compress)
    ) -join "`n"
    Write-Project $hkProj 'agy-transcript.jsonl' $agyLines
    $r=Invoke-StopHook 'SH-05 agy NO_TOOL_CALL continue' 'agy' $hkProj (@{continuationActive=$false;terminationReason='NO_TOOL_CALL';lastUserInput='/engrelay do demo WP-01';transcriptPath=$agyTr} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'agy' 'Agy emits strict continue JSON on NO_TOOL_CALL'
    $r=Invoke-StopHook 'SH-06 agy continuationActive' 'agy' $hkProj (@{continuationActive=$true;terminationReason='NO_TOOL_CALL';lastUserInput='/engrelay do demo WP-01';transcriptPath=$agyTr} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'agy' 'Agy allows when continuationActive=true'
    foreach ($term in @('USER_CANCELED','ERROR','MAX_INVOCATIONS')) {
        $r=Invoke-StopHook ('SH-07 agy filter '+$term) 'agy' $hkProj (@{continuationActive=$false;terminationReason=$term;lastUserInput='/engrelay do demo WP-01';transcriptPath=$agyTr} | ConvertTo-Json -Compress)
        Assert-HookAllow $r 'agy' ('Agy allows terminationReason='+$term)
    }

    # 13c. Grok snake_case / camelCase active guards & GROK_* env fallback
    $r=Invoke-StopHook 'SH-08 grok block' 'grok' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay finish demo';last_assistant_message='Not done yet.'} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'grok' 'Grok blocks explicit finish without Command'
    $r=Invoke-StopHook 'SH-09 grok snake guard' 'grok' $hkProj (@{stop_hook_active=$true;user_prompt='$engrelay finish demo';last_assistant_message='Command: finish demo'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'grok' 'Grok allows stop_hook_active=true'
    $r=Invoke-StopHook 'SH-10 grok camel guard' 'grok' $hkProj (@{stopHookActive=$true;user_prompt='$engrelay finish demo';last_assistant_message='Command: finish demo'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'grok' 'Grok allows stopHookActive=true'
    $r=Invoke-StopHook 'SH-11 grok env fallback' 'grok' $hkProj '{}' @{GROK_USER_PROMPT='$engrelay finish demo';GROK_LAST_ASSISTANT_MESSAGE='Command: finish demo';GROK_STOP_HOOK_ACTIVE='false'}
    Assert-HookBlock $r 'grok' 'Grok reads GROK_* env context'
    $r=Invoke-StopHook 'SH-12 grok env active guard' 'grok' $hkProj '{}' @{GROK_USER_PROMPT='$engrelay finish demo';GROK_LAST_ASSISTANT_MESSAGE='Command: finish demo';GROK_STOP_HOOK_ACTIVE='true'}
    Assert-HookAllow $r 'grok' 'Grok allows GROK_STOP_HOOK_ACTIVE=true'

    # 13d. Strict 4-tier Checkpoint freshness (pure stale, mixed Tier 1a, mixed Tier 1b, mixed Tier 2, fresh T2 pause/hard stop, Tier 4 fail-open)
    $wpFile=Join-Path $hkProj '.ai/relay/demo/wp-01.md'
    # Pure stale T1 checkpoint (mtime earlier than T2 start)
    Write-Project $hkProj '.ai/relay/demo/wp-01.md' "# WP-01`n`n## Checkpoint`n- **At**: 2026-12-21T08:00:00Z, codex`n- **Trigger**: user_pause: explicit pause`n- **Done**: part 1`n"
    [IO.File]::SetLastWriteTimeUtc($wpFile,[datetime]::SpecifyKind('2026-12-21T08:05:00',[DateTimeKind]::Utc))
    $r=Invoke-StopHook 'SH-13 pure stale checkpoint' 'codex' $hkProj (@{stop_hook_active=$false;turn_id='turn-2';turn_started_at='2026-12-21T10:00:00Z';user_prompt='$engrelay do demo WP-01';last_assistant_message='Command: do demo WP-01'} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'Pure stale checkpoint blocks new self-referential loop'

    # Mixed evidence Tier 1a: T2 edits heading (updates mtime & emits T2 write event), latest Checkpoint carries turn_id turn-1
    Write-Project $hkProj '.ai/relay/demo/wp-01.md' "# WP-01 (title tweaked in T2)`n`n## Checkpoint`n- **turn_id**: turn-1`n- **Trigger**: user_pause: explicit pause`n- **Done**: part 1`n"
    [IO.File]::SetLastWriteTimeUtc($wpFile,[datetime]::SpecifyKind('2026-12-21T10:05:00',[DateTimeKind]::Utc))
    $mixTr1a=Join-Path $hkProj 'mix-1a.jsonl'
    $mixTr1aText=@(
        (@{role='user';content='$engrelay do demo WP-01';turn_id='turn-2';timestamp='2026-12-21T10:00:00Z'} | ConvertTo-Json -Compress),
        (@{type='function_call';name='edit_file';arguments=(@{Path='.ai/relay/demo/wp-01.md';Target='# WP-01';Replacement='# WP-01 (title tweaked in T2)'} | ConvertTo-Json -Compress)} | ConvertTo-Json -Compress)
    ) -join "`n"
    Write-Project $hkProj 'mix-1a.jsonl' $mixTr1aText
    $r=Invoke-StopHook 'SH-14 mixed Tier 1a' 'codex' $hkProj (@{stop_hook_active=$false;turn_id='turn-2';turn_started_at='2026-12-21T10:00:00Z';transcript_path=$mixTr1a;last_assistant_message='Command: do demo WP-01'} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'Mixed Tier 1a (T1 turn_id overrides T2 heading edit & mtime) blocks'

    # Mixed evidence Tier 1b: no turn_id, T_ckpt < T2 start, T2 heading edit updates mtime & emits T2 write event
    Write-Project $hkProj '.ai/relay/demo/wp-01.md' "# WP-01 (heading edited T2)`n`n## Checkpoint`n- **At**: 2026-12-21T09:00:00Z, codex`n- **Trigger**: user_pause: explicit pause`n- **Done**: part 1`n"
    [IO.File]::SetLastWriteTimeUtc($wpFile,[datetime]::SpecifyKind('2026-12-21T10:05:00',[DateTimeKind]::Utc))
    $r=Invoke-StopHook 'SH-15 mixed Tier 1b' 'codex' $hkProj (@{stop_hook_active=$false;turn_id='turn-2';turn_started_at='2026-12-21T10:00:00Z';transcript_path=$mixTr1a;last_assistant_message='Command: do demo WP-01'} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'Mixed Tier 1b (T1 checkpoint timestamp overrides T2 heading edit & mtime) blocks'

    # Mixed evidence Tier 2: no turn_id, date-only At:, inspectable T2 heading-only edit + read_file updates mtime
    Write-Project $hkProj '.ai/relay/demo/wp-01.md' "# WP-01 (heading edited T2)`n`n## Checkpoint`n- **At**: 2026-12-21, codex`n- **Trigger**: user_pause: explicit pause`n- **Done**: part 1`n"
    [IO.File]::SetLastWriteTimeUtc($wpFile,[datetime]::SpecifyKind('2026-12-21T10:05:00',[DateTimeKind]::Utc))
    $mixTr2=Join-Path $hkProj 'mix-2.jsonl'
    $mixTr2Text=@(
        (@{role='user';content='$engrelay do demo WP-01';turn_id='turn-2';timestamp='2026-12-21T10:00:00Z'} | ConvertTo-Json -Compress),
        (@{type='function_call';name='read_file';arguments=(@{Path='.ai/relay/demo/wp-01.md'} | ConvertTo-Json -Compress)} | ConvertTo-Json -Compress),
        (@{type='function_call';name='edit_file';arguments=(@{Path='.ai/relay/demo/wp-01.md';Target='# WP-01';Replacement='# WP-01 (heading edited T2)'} | ConvertTo-Json -Compress)} | ConvertTo-Json -Compress)
    ) -join "`n"
    Write-Project $hkProj 'mix-2.jsonl' $mixTr2Text
    $r=Invoke-StopHook 'SH-16 mixed Tier 2' 'codex' $hkProj (@{stop_hook_active=$false;turn_id='turn-2';turn_started_at='2026-12-21T10:00:00Z';transcript_path=$mixTr2;last_assistant_message='Command: do demo WP-01'} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'Mixed Tier 2 (inspectable heading-only edit + read_file overrides mtime) blocks'

    # Genuine fresh T2 pause before first product edit (turn_id matches turn-2)
    Write-Project $hkProj '.ai/relay/demo/wp-01.md' "# WP-01`n`n## Checkpoint`n- **turn_id**: turn-2`n- **At**: 2026-12-21T10:02:00Z, codex`n- **Trigger**: user_pause: explicit pause before first edit`n- **Done**: none yet`n"
    $r=Invoke-StopHook 'SH-17 fresh T2 pause' 'codex' $hkProj (@{stop_hook_active=$false;turn_id='turn-2';turn_started_at='2026-12-21T10:00:00Z';user_prompt='$engrelay do demo WP-01';last_assistant_message='Command: do demo WP-01'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'Fresh T2 user pause before first edit is allowed'

    # Genuine fresh T2 host hard limit (timestamp >= T2 start)
    Write-Project $hkProj '.ai/relay/demo/wp-01.md' "# WP-01`n`n## Checkpoint`n- **At**: 2026-12-21T10:03:00Z, codex`n- **Trigger**: host_hard_limit: HTTP 429 quota exceeded`n- **Done**: none yet`n"
    $r=Invoke-StopHook 'SH-18 fresh T2 hard limit' 'codex' $hkProj (@{stop_hook_active=$false;turn_id='turn-2';turn_started_at='2026-12-21T10:00:00Z';user_prompt='$engrelay do demo WP-01';last_assistant_message='Command: do demo WP-01'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'Fresh T2 host hard-limit checkpoint before first edit is allowed'

    # Tier 4 unverifiable freshness (date-only At:, no turn_id, no write events, no turn_started_at) -> fail open
    Write-Project $hkProj '.ai/relay/demo/wp-01.md' "# WP-01`n`n## Checkpoint`n- **At**: 2026-12-21, codex`n- **Trigger**: user_pause: explicit pause`n- **Done**: part 1`n"
    $r=Invoke-StopHook 'SH-19 Tier 4 fail open' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message='Command: do demo WP-01'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'Unverifiable checkpoint freshness strictly fails open'

    # Remove wp-01.md so remaining tests have no checkpoint
    Remove-Item -LiteralPath $wpFile

    # 13e. Finish scope routing
    $r=Invoke-StopHook 'SH-20 scoped to unscoped' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay finish demo scope: section 3';last_assistant_message='Command: finish demo'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'finish scope: section 3 -> finish demo is allowed'
    $r=Invoke-StopHook 'SH-21 scoped to different scope' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay finish demo scope: section 3';last_assistant_message='Command: finish demo scope: section 4'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'finish scope: section 3 -> scope: section 4 is allowed'
    $r=Invoke-StopHook 'SH-22 same scope loop' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay finish demo scope: section 3';last_assistant_message='Command: finish demo scope: section 3'} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'finish same scope loop blocks'
    $r=Invoke-StopHook 'SH-23 same scope whitespace loop' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay finish demo scope: section 3';last_assistant_message='Command: finish demo scope:   section   3'} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'finish same scope normalized whitespace loop blocks'
    $r=Invoke-StopHook 'SH-24 unscoped finish loop' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay finish demo';last_assistant_message='Command: finish demo'} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'unscoped finish self-loop blocks'

    # 13f. Legitimate exits, recovered transient error prose, non-EngRelay turns, malformed input
    foreach ($exitCase in @(
        @{name='Wait';msg="1. Option one`nCommand: Wait"},
        @{name='review';msg='Command: review change demo'},
        @{name='triage target';msg='Command: triage demo target: change'},
        @{name='triage bare';msg='Command: triage demo'},
        @{name='none';msg='Command: none'},
        @{name='BLOCKED';msg='Exit status: BLOCKED'},
        @{name='NEEDS_CONTEXT';msg='Status: NEEDS_CONTEXT'},
        @{name='other WP';msg='Command: do demo WP-02'},
        @{name='do to finish';msg='Command: finish demo'}
    )) {
        $r=Invoke-StopHook ('SH-25 exit '+$exitCase.name) 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message=$exitCase.msg} | ConvertTo-Json -Compress)
        Assert-HookAllow $r 'codex' ('Legitimate exit allowed: '+$exitCase.name)
    }
    $r=Invoke-StopHook 'SH-26 recovered error prose loop' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message="Hit a transient tool error and recovered via retry, stopping without edits.`nCommand: do demo WP-01"} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'Recovered transient error prose with self-referential loop still blocks'
    $r=Invoke-StopHook 'SH-27 non-engrelay turn' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='Explain this function.';last_assistant_message='Here is an explanation.'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'Non-EngRelay turn fails open'
    $r=Invoke-StopHook 'SH-28 plan mode ignored' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay plan demo';last_assistant_message='Plan written.'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'Non-execution plan mode ignored'
    $r=Invoke-StopHook 'SH-28b triage dollar ignored' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay triage demo target: change';last_assistant_message='## Triage written.'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'Non-execution $engrelay triage mode ignored'
    $r=Invoke-StopHook 'SH-28c triage slash ignored' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='/engrelay triage demo';last_assistant_message='## Triage written.'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'Non-execution /engrelay triage mode ignored'
    $r=Invoke-StopHook 'SH-28d finish triage handoff allowed' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay finish demo';last_assistant_message='Command: triage demo target: change'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'Explicit finish turn handing off to Command: triage demo target: change is allowed'
    $r=Invoke-StopHook 'SH-28e finish triage bare allowed' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay finish demo';last_assistant_message='Command: triage demo'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'Explicit finish turn handing off to Command: triage demo is allowed'
    $agyTriageTr=Join-Path $hkProj 'agy-triage-transcript.jsonl'
    $agyTriageLines=@(
        (@{type='USER_INPUT';content='/engrelay finish demo';timestamp='2026-12-21T10:00:00Z'} | ConvertTo-Json -Compress),
        (@{type='PLANNER_RESPONSE';content='Command: triage demo target: change'} | ConvertTo-Json -Compress)
    ) -join "`n"
    Write-Project $hkProj 'agy-triage-transcript.jsonl' $agyTriageLines
    $r=Invoke-StopHook 'SH-28f agy triage handoff allowed' 'agy' $hkProj (@{continuationActive=$false;terminationReason='NO_TOOL_CALL';lastUserInput='/engrelay finish demo';transcriptPath=$agyTriageTr} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'agy' 'Agy allows Command: triage handoff with {}'
    $r=Invoke-StopHook 'SH-28g grok triage handoff allowed' 'grok' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message='Command: triage demo target: WP-01'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'grok' 'Grok allows Command: triage target WP-01 handoff'
    $r=Invoke-StopHook 'SH-29 malformed JSON' 'codex' $hkProj '{not valid json'
    Assert-HookAllow $r 'codex' 'Malformed stdin JSON fails open'
    $r=Invoke-StopHook 'SH-30 malformed JSON agy' 'agy' $hkProj '{not valid json'
    Assert-HookAllow $r 'agy' 'Malformed stdin JSON fails open for Agy with {}'
    $r=Invoke-StopHook 'SH-31 missing transcript agy' 'agy' $hkProj (@{continuationActive=$false;terminationReason='NO_TOOL_CALL';lastUserInput='/engrelay do demo WP-01';transcriptPath=(Join-Path $hkProj 'missing.jsonl')} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'agy' 'Missing transcript fails open for Agy'
    Write-Project $hkProj 'corrupt.jsonl' "{bad line`n"
    $r=Invoke-StopHook 'SH-32 corrupt transcript agy' 'agy' $hkProj (@{continuationActive=$false;terminationReason='NO_TOOL_CALL';lastUserInput='/engrelay do demo WP-01';transcriptPath=(Join-Path $hkProj 'corrupt.jsonl')} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'agy' 'Corrupt transcript fails open for Agy'

    # 14. -StopHookTarget lifecycle, merge/upgrade/uninstall ownership, doctor checks & update-snapshot projection check
    Assert (Test-Path -LiteralPath (Join-Path $v2 'docs/engrelay/scripts/stop-hook.ps1') -PathType Leaf) 'Default v2 install deploys scripts/stop-hook.ps1'
    Assert (-not (Test-Path -LiteralPath (Join-Path $v2 '.codex/hooks.json')) -and -not (Test-Path -LiteralPath (Join-Path $v2 '.agents/hooks.json')) -and -not (Test-Path -LiteralPath (Join-Path $v2 '.grok/hooks/engrelay-stop.json'))) 'Default v2 install deploys zero host hooks'
    $defDoc=Doctor 'SH-LIF-01 default doctor notices' $v2 $doctorRel $true $PackageRoot 'Stop hooks: none installed.'
    Assert ($defDoc.Contains('Notice: SkillTarget=none')) 'Doctor emits neutral SkillTarget=none notice'

    # Empty-dir install with -StopHookTarget all & clean uninstall
    $hkAll=New-Project 'stop-hook-all'
    Write-Project $hkAll 'AGENTS.md' 'Original.'
    $null=Call 'SH-LIF-02 install all hooks' $hkAll @('-Action','Install','-StopHookTarget','all')
    Assert ((State $hkAll).stopHookTargets -join ',' -ceq 'agy,codex,grok') 'Manifest stores canonical sorted stopHookTargets'
    Assert (Test-Path -LiteralPath (Join-Path $hkAll '.codex/hooks.json') -PathType Leaf) 'Codex hooks.json created'
    Assert (Test-Path -LiteralPath (Join-Path $hkAll '.agents/hooks.json') -PathType Leaf) 'Agy hooks.json created'
    Assert (Test-Path -LiteralPath (Join-Path $hkAll '.grok/hooks/engrelay-stop.json') -PathType Leaf) 'Grok engrelay-stop.json created'
    $agyJson=Get-Content -LiteralPath (Join-Path $hkAll '.agents/hooks.json') -Raw | ConvertFrom-Json
    Assert ($agyJson.'engrelay-stop'.Stop[0].command.Contains('../docs/engrelay/scripts/stop-hook.ps1')) 'Agy hook uses ../docs/engrelay/scripts/stop-hook.ps1'
    $allDoc=Doctor 'SH-LIF-03 doctor all hooks' $hkAll $doctorRel $true $PackageRoot 'Stop hooks verified (static integrity only): agy,codex,grok'
    Assert ($allDoc.Contains('host trust authorization')) 'Doctor emits host trust disclaimer'
    $null=Call 'SH-LIF-04 uninstall all hooks' $hkAll @('-Action','Uninstall')
    Assert (-not (Test-Path -LiteralPath (Join-Path $hkAll '.codex')) -and -not (Test-Path -LiteralPath (Join-Path $hkAll '.agents')) -and -not (Test-Path -LiteralPath (Join-Path $hkAll '.grok'))) 'Uninstall removes non-preexisting hook files and empty parent dirs'

    # Merge into preexisting Codex & Agy hooks.json, add extra user hooks, SetMode, Upgrade, doctor & Uninstall preserve user hooks
    $hkMerge=New-Project 'stop-hook-merge'
    Write-Project $hkMerge 'AGENTS.md' 'Original.'
    Write-Project $hkMerge '.codex/hooks.json' '{"userMeta":"keep","hooks":{"PreToolUse":[{"hooks":[{"type":"command","command":"echo pre"}]}],"Stop":[{"hooks":[{"type":"command","command":"echo user-stop"}]}]}}'
    Write-Project $hkMerge '.agents/hooks.json' '{"user-hook":{"Stop":[{"type":"command","command":"echo user-agy"}]}}'
    $null=Call 'SH-LIF-05 merge install codex,agy' $hkMerge @('-Action','Install','-StopHookTarget','codex,agy')
    $ms=State $hkMerge
    $codexRec=$ms.files | Where-Object { $_.path -ceq '.codex/hooks.json' }
    $agyRec=$ms.files | Where-Object { $_.path -ceq '.agents/hooks.json' }
    Assert ($codexRec.preexisting -eq $true -and $agyRec.preexisting -eq $true) 'Merged hook records mark preexisting=true'
    # User adds another hook after install
    $cObj=Get-Content -LiteralPath (Join-Path $hkMerge '.codex/hooks.json') -Raw | ConvertFrom-Json
    $cList=New-Object 'Collections.ArrayList'
    foreach ($g in $cObj.hooks.Stop) { $null=$cList.Add($g) }
    $null=$cList.Add([pscustomobject]@{hooks=@([pscustomobject]@{type='command';command='echo later-user'})})
    $cObj.hooks.Stop=$cList
    Write-Project $hkMerge '.codex/hooks.json' (($cObj | ConvertTo-Json -Depth 12)+"`n")
    $aObj=Get-Content -LiteralPath (Join-Path $hkMerge '.agents/hooks.json') -Raw | ConvertFrom-Json
    $aObj | Add-Member -MemberType NoteProperty -Name 'later-agy' -Value ([pscustomobject]@{Stop=@([pscustomobject]@{type='command';command='echo later'})})
    Write-Project $hkMerge '.agents/hooks.json' (($aObj | ConvertTo-Json -Depth 12)+"`n")
    $null=Doctor 'SH-LIF-06 doctor tolerates user hook additions' $hkMerge $doctorRel $true $PackageRoot 'Stop hooks verified'
    $null=Call 'SH-LIF-07 SetMode preserves hooks and user additions' $hkMerge @('-Action','SetMode','-WorkflowMode','default')
    $null=Call 'SH-LIF-08 Upgrade preserves hooks and user additions' $hkMerge @('-Action','Upgrade')
    Assert ((State $hkMerge).stopHookTargets -join ',' -ceq 'agy,codex') 'Upgrade keeps stopHookTargets'
    Assert ((Get-Content -LiteralPath (Join-Path $hkMerge '.codex/hooks.json') -Raw).Contains('echo later-user')) 'Upgrade retains user Codex addition'
    Assert ((Get-Content -LiteralPath (Join-Path $hkMerge '.agents/hooks.json') -Raw).Contains('later-agy')) 'Upgrade retains user Agy addition'
    $null=Call 'SH-LIF-09 Uninstall strips only managed entries' $hkMerge @('-Action','Uninstall')
    $cAfter=Get-Content -LiteralPath (Join-Path $hkMerge '.codex/hooks.json') -Raw
    $aAfter=Get-Content -LiteralPath (Join-Path $hkMerge '.agents/hooks.json') -Raw
    Assert ($cAfter.Contains('echo user-stop') -and $cAfter.Contains('echo later-user') -and -not $cAfter.Contains('stop-hook.ps1')) 'Uninstall preserves user Codex hooks and removes managed entry'
    Assert ($aAfter.Contains('user-hook') -and $aAfter.Contains('later-agy') -and -not $aAfter.Contains('engrelay-stop')) 'Uninstall preserves user Agy hooks and removes managed entry'

    # Refusals (zero-write): corrupt JSON, wrong type, unmanaged key/entry, differing grok file, target change, full/lite, mixed none
    $hkBad1=New-Project 'stop-hook-corrupt'
    Write-Project $hkBad1 '.codex/hooks.json' '{corrupt'
    $null=Call 'SH-LIF-10 corrupt JSON refuses' $hkBad1 @('-Action','Install','-StopHookTarget','codex') $false $true $PackageRoot 'Corrupted hook JSON'
    $hkBad2=New-Project 'stop-hook-wrong-type'
    Write-Project $hkBad2 '.codex/hooks.json' '{"hooks":{"Stop":"not-an-array"}}'
    $null=Call 'SH-LIF-11 wrong Stop type refuses' $hkBad2 @('-Action','Install','-StopHookTarget','codex') $false $true $PackageRoot 'Invalid ''hooks.Stop'' property type'
    $hkBad3=New-Project 'stop-hook-unmanaged-agy'
    Write-Project $hkBad3 '.agents/hooks.json' '{"engrelay-stop":{"Stop":[]}}'
    $null=Call 'SH-LIF-12 unmanaged engrelay-stop refuses' $hkBad3 @('-Action','Install','-StopHookTarget','agy') $false $true $PackageRoot 'Conflicting unmanaged hook key'
    $hkBad4=New-Project 'stop-hook-unmanaged-codex'
    Write-Project $hkBad4 '.codex/hooks.json' '{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"pwsh docs/engrelay/scripts/stop-hook.ps1 -HostFormat codex"}]}]}}'
    $null=Call 'SH-LIF-13 unmanaged codex stop-hook refuses' $hkBad4 @('-Action','Install','-StopHookTarget','codex') $false $true $PackageRoot 'Conflicting unmanaged stop-hook.ps1'
    $hkBad5=New-Project 'stop-hook-grok-conflict'
    Write-Project $hkBad5 '.grok/hooks/engrelay-stop.json' '{"custom":true}'
    $null=Call 'SH-LIF-14 differing grok file refuses' $hkBad5 @('-Action','Install','-StopHookTarget','grok') $false $true $PackageRoot 'Refusing differing existing file'
    $null=Call 'SH-LIF-15 change StopHookTarget refused' $v2 @('-Action','Install','-StopHookTarget','codex') $false $true $PackageRoot 'Uninstall before changing StopHookTarget'
    $fullRefuse=New-Project 'stop-hook-full-refuse'
    $null=Call 'SH-LIF-16 full rejects StopHookTarget' $fullRefuse @('-Action','Install','-WorkflowProfile','full','-StopHookTarget','codex') $false $true $PackageRoot 'WorkflowProfile v2 only'
    $liteRefuse=New-Project 'stop-hook-lite-refuse'
    $null=Call 'SH-LIF-17 lite rejects StopHookTarget' $liteRefuse @('-Action','Install','-WorkflowProfile','lite','-StopHookTarget','agy') $false $true $PackageRoot 'WorkflowProfile v2 only'
    $noneMix=New-Project 'stop-hook-none-mix'
    $null=Call 'SH-LIF-18 none mixed rejected' $noneMix @('-Action','Install','-StopHookTarget','none,codex') $false $true $PackageRoot 'cannot be combined'

    # Doctor detects tampered / deleted / corrupted managed hooks
    $hkDrift=New-Project 'stop-hook-drift'
    $null=Call 'SH-LIF-19 drift install all' $hkDrift @('-Action','Install','-StopHookTarget','all')
    $origAgy=[IO.File]::ReadAllText((Join-Path $hkDrift '.agents/hooks.json'))
    Write-Project $hkDrift '.agents/hooks.json' ($origAgy.Replace('stop-hook.ps1','tampered.ps1'))
    $null=Doctor 'SH-LIF-20 doctor catches tampered Agy' $hkDrift $doctorRel $false $PackageRoot 'Managed hook drifted'
    Write-Project $hkDrift '.agents/hooks.json' $origAgy
    $origCodex=[IO.File]::ReadAllText((Join-Path $hkDrift '.codex/hooks.json'))
    Write-Project $hkDrift '.codex/hooks.json' '{"hooks":{"Stop":[]}}'
    $null=Doctor 'SH-LIF-21 doctor catches missing Codex entry' $hkDrift $doctorRel $false $PackageRoot 'Managed hook missing'
    Write-Project $hkDrift '.codex/hooks.json' '{corrupt'
    $null=Doctor 'SH-LIF-22 doctor catches corrupt Codex JSON' $hkDrift $doctorRel $false $PackageRoot 'Corrupted hook JSON'
    Write-Project $hkDrift '.codex/hooks.json' $origCodex
    Write-Project $hkDrift '.grok/hooks/engrelay-stop.json' '{"tampered":true}'
    $null=Doctor 'SH-LIF-23 doctor catches tampered Grok file' $hkDrift $doctorRel $false $PackageRoot 'Modified installed file'

    # update-snapshot rejects missing stop-hook.ps1
    $missingStopHook=Join-Path $fixture 'missing-stop-hook-pkg'
    Copy-Item -LiteralPath $PackageRoot -Destination $missingStopHook -Recurse
    Remove-Item -LiteralPath (Join-Path $missingStopHook 'payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1')
    $shSnapThrew=$false
    try { & (Join-Path $missingStopHook 'scripts/update-snapshot.ps1') -PackageRoot $missingStopHook -Version '9.0.0' -ForRelease | Out-Null }
    catch { $shSnapThrew=$true }
    Assert $shSnapThrew 'update-snapshot rejects missing v2 scripts/stop-hook.ps1'

    # 15. Round 1 review repair regressions (C1-C8 + NOTE)
    # C1: Single-target stopHookTargets array preserved across full lifecycle + tampered scalar rejected
    foreach ($singleHook in @('codex','agy','grok')) {
        $sp=New-Project ('single-hook-'+$singleHook)
        Write-Project $sp 'AGENTS.md' 'Original.'
        $null=Call ("C1 install "+$singleHook) $sp @('-Action','Install','-StopHookTarget',$singleHook)
        $null=Call ("C1 Status "+$singleHook) $sp @('-Action','Status') $true $true $PackageRoot ('StopHookTarget='+$singleHook)
        $null=Call ("C1 CheckVersion "+$singleHook) $sp @('-Action','CheckVersion') $true $true $PackageRoot 'upgrade=current'
        $null=Doctor ("C1 doctor "+$singleHook) $sp $doctorRel $true $PackageRoot ('StopHookTarget='+$singleHook)
        $null=Call ("C1 SetMode "+$singleHook) $sp @('-Action','SetMode','-WorkflowMode','default')
        $null=Call ("C1 Upgrade "+$singleHook) $sp @('-Action','Upgrade')
        $null=Call ("C1 Uninstall "+$singleHook) $sp @('-Action','Uninstall')
    }
    $scalarProj=New-Project 'single-hook-scalar-tamper'
    Write-Project $scalarProj 'AGENTS.md' 'Original.'
    $null=Call 'C1 scalar base install' $scalarProj @('-Action','Install','-StopHookTarget','codex')
    $scalarM=Get-Content -LiteralPath (Join-Path $scalarProj '.ai-collaboration-install/manifest.json') -Raw
    $scalarBad=$scalarM -replace '"stopHookTargets"\s*:\s*\[\s*"codex"\s*\]','"stopHookTargets": "codex"'
    Write-Project $scalarProj '.ai-collaboration-install/manifest.json' $scalarBad
    $null=Call 'C1 scalar stopHookTargets rejected' $scalarProj @('-Action','Status') $false $true $PackageRoot 'Invalid v2 stopHookTargets metadata'

    # C2: Genuine prior 9-file (v2.0-v2.4.1) AND 10-file (v2.5.0-v2.6.0, with/without hooks) upgrade cleanly
    $candPkg=Join-Path $fixture 'cand-9-0-0-pkg'
    Copy-Item -LiteralPath $PackageRoot -Destination $candPkg -Recurse
    & (Join-Path $candPkg 'scripts/update-snapshot.ps1') -PackageRoot $candPkg -Version '9.0.0' -ForRelease | Out-Null
    $legacy10Drop=@('scripts/common.ps1','scripts/relay-ctl.ps1','references/triage-protocol.md','references/change-review-and-archive.md','references/edge-cases.md')
    $legacy9Drop=@('scripts/stop-hook.ps1') + $legacy10Drop
    $old9List=@('RULES.md','README.md','README.zh-CN.md','LICENSE','skills/engrelay/SKILL.md','templates/board.md','templates/wp.md','templates/project-config.md','scripts/doctor.ps1')
    $old10List=$old9List + @('scripts/stop-hook.ps1')
    $curListToken="'RULES.md','README.md','README.zh-CN.md','LICENSE','skills/engrelay/SKILL.md','templates/board.md','templates/wp.md','templates/project-config.md','scripts/common.ps1','scripts/doctor.ps1','scripts/stop-hook.ps1','scripts/relay-ctl.ps1','references/triage-protocol.md','references/change-review-and-archive.md','references/edge-cases.md'"
    $curSnapToken="'RULES.md','README.md','README.zh-CN.md','LICENSE','agent-rules.md','skills/engrelay/SKILL.md','templates/board.md','templates/wp.md','templates/project-config.md','scripts/common.ps1','scripts/doctor.ps1','scripts/stop-hook.ps1','scripts/relay-ctl.ps1','references/triage-protocol.md','references/change-review-and-archive.md','references/edge-cases.md'"
    foreach ($priorTarget in @('none','cursor')) {
        $oldPkg=Join-Path $fixture ('prior-250-pkg-'+$priorTarget)
        Copy-Item -LiteralPath $PackageRoot -Destination $oldPkg -Recurse
        foreach ($rel in $legacy9Drop) { Remove-Item -LiteralPath (Join-Path $oldPkg ('payload/docs/ai-collaboration/v2/' + $rel)) }
        $old9Token=($old9List | ForEach-Object { "'$_'" }) -join ','
        $old9SnapToken=(@('RULES.md','README.md','README.zh-CN.md','LICENSE','agent-rules.md','skills/engrelay/SKILL.md','templates/board.md','templates/wp.md','templates/project-config.md','scripts/doctor.ps1') | ForEach-Object { "'$_'" }) -join ','
        $oldManage=Join-Path $oldPkg 'scripts/manage.ps1'
        [IO.File]::WriteAllText($oldManage,([IO.File]::ReadAllText($oldManage)).Replace($curListToken,$old9Token),$utf8)
        $oldSnap=Join-Path $oldPkg 'scripts/update-snapshot.ps1'
        [IO.File]::WriteAllText($oldSnap,([IO.File]::ReadAllText($oldSnap)).Replace($curSnapToken,$old9SnapToken),$utf8)
        $oldDoc=Join-Path $oldPkg 'payload/docs/ai-collaboration/v2/scripts/doctor.ps1'
        [IO.File]::WriteAllText($oldDoc,([IO.File]::ReadAllText($oldDoc)).Replace($curListToken,$old9Token),$utf8)
        & $oldSnap -PackageRoot $oldPkg -Version '2.5.0' -ForRelease | Out-Null
        $priorProj=New-Project ('prior-v2-'+$priorTarget)
        Write-Project $priorProj 'AGENTS.md' 'Original.'
        $null=Call ("C2 prior install "+$priorTarget) $priorProj @('-Action','Install','-SkillTarget',$priorTarget) $true $false $oldPkg
        $oldStatePath=Join-Path $priorProj '.ai-collaboration-install/manifest.json'
        $oldState=Get-Content -LiteralPath $oldStatePath -Raw | ConvertFrom-Json
        $oldState.PSObject.Properties.Remove('stopHookTargets')
        [IO.File]::WriteAllText($oldStatePath,($oldState | ConvertTo-Json -Depth 8),$utf8)
        Assert (-not (Test-Path -LiteralPath (Join-Path $priorProj 'docs/engrelay/scripts/stop-hook.ps1'))) ('Prior v2 lacks stop-hook.ps1 ('+$priorTarget+')')
        $null=Call ("C2 CheckVersion sees prior "+$priorTarget) $priorProj @('-Action','CheckVersion') $true $true $candPkg 'upgrade=available'
        $null=Call ("C2 Upgrade migrates prior "+$priorTarget) $priorProj @('-Action','Upgrade') $true $false $candPkg
        foreach ($added in $legacy9Drop) { Assert (Test-Path -LiteralPath (Join-Path $priorProj ('docs/engrelay/' + $added)) -PathType Leaf) ('Upgrade adds ' + $added + ' (' + $priorTarget + ')') }
        $null=Doctor ("C2 doctor after upgrade "+$priorTarget) $priorProj $doctorRel $true $candPkg 'WorkflowProfile=v2'
    }
    foreach ($hookSpec in @(@{name='nohook';arg='none'},@{name='codex-agy';arg='codex,agy'})) {
        $old10Pkg=Join-Path $fixture ('prior-260-pkg-'+$hookSpec.name)
        Copy-Item -LiteralPath $PackageRoot -Destination $old10Pkg -Recurse
        foreach ($rel in $legacy10Drop) { Remove-Item -LiteralPath (Join-Path $old10Pkg ('payload/docs/ai-collaboration/v2/' + $rel)) }
        $old10Token=($old10List | ForEach-Object { "'$_'" }) -join ','
        $old10SnapToken=(@('RULES.md','README.md','README.zh-CN.md','LICENSE','agent-rules.md','skills/engrelay/SKILL.md','templates/board.md','templates/wp.md','templates/project-config.md','scripts/doctor.ps1','scripts/stop-hook.ps1') | ForEach-Object { "'$_'" }) -join ','
        $old10Manage=Join-Path $old10Pkg 'scripts/manage.ps1'
        [IO.File]::WriteAllText($old10Manage,([IO.File]::ReadAllText($old10Manage)).Replace($curListToken,$old10Token),$utf8)
        $old10Snap=Join-Path $old10Pkg 'scripts/update-snapshot.ps1'
        [IO.File]::WriteAllText($old10Snap,([IO.File]::ReadAllText($old10Snap)).Replace($curSnapToken,$old10SnapToken),$utf8)
        $old10Doc=Join-Path $old10Pkg 'payload/docs/ai-collaboration/v2/scripts/doctor.ps1'
        [IO.File]::WriteAllText($old10Doc,([IO.File]::ReadAllText($old10Doc)).Replace($curListToken,$old10Token),$utf8)
        & $old10Snap -PackageRoot $old10Pkg -Version '2.6.0' -ForRelease | Out-Null
        $p10=New-Project ('prior-v260-'+$hookSpec.name)
        Write-Project $p10 'AGENTS.md' 'Original.'
        if ($hookSpec.arg -cne 'none') {
            Write-Project $p10 '.codex/hooks.json' '{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"echo keep-user"}]}]}}'
        }
        $null=Call ("C2b prior 2.6.0 install "+$hookSpec.name) $p10 @('-Action','Install','-StopHookTarget',$hookSpec.arg) $true $false $old10Pkg
        $null=Call ("C2b CheckVersion 2.6.0 "+$hookSpec.name) $p10 @('-Action','CheckVersion') $true $true $candPkg 'upgrade=available'
        $null=Call ("C2b Status 2.6.0 "+$hookSpec.name) $p10 @('-Action','Status') $true $true $candPkg 'WorkflowProfile=v2'
        $null=Call ("C2b Upgrade 2.6.0 "+$hookSpec.name) $p10 @('-Action','Upgrade') $true $false $candPkg
        foreach ($added in $legacy10Drop) { Assert (Test-Path -LiteralPath (Join-Path $p10 ('docs/engrelay/' + $added)) -PathType Leaf) ('2.6.0 upgrade adds ' + $added + ' (' + $hookSpec.name + ')') }
        if ($hookSpec.arg -cne 'none') {
            Assert ([IO.File]::ReadAllText((Join-Path $p10 '.codex/hooks.json')).Contains('echo keep-user')) ('2.6.0 upgrade preserves user hook (' + $hookSpec.name + ')')
        }
        $null=Doctor ("C2b doctor after 2.6.0 upgrade "+$hookSpec.name) $p10 $doctorRel $true $candPkg 'WorkflowProfile=v2'
    }
    $tamperPrior=New-Project 'prior-v2-tampered'
    Write-Project $tamperPrior 'AGENTS.md' 'Original.'
    $oldPkgNone=Join-Path $fixture 'prior-250-pkg-none'
    $null=Call 'C2 tamper base install' $tamperPrior @('-Action','Install') $true $false $oldPkgNone
    $tpPath=Join-Path $tamperPrior '.ai-collaboration-install/manifest.json'
    $tpObj=Get-Content -LiteralPath $tpPath -Raw | ConvertFrom-Json
    $tpObj.deploymentFingerprint='0'*64
    [IO.File]::WriteAllText($tpPath,($tpObj | ConvertTo-Json -Depth 8),$utf8)
    $null=Call 'C2 tampered prior layout refused' $tamperPrior @('-Action','Upgrade') $false $true $candPkg 'Invalid v2 deployment fingerprint or layout'

    # C3: Lossless 19-level deep JSON merge, Upgrade, and Uninstall (no OrderedDictionary stringification)
    function Build-DeepJson([int]$Levels,[string]$Leaf) {
        $sb=New-Object Text.StringBuilder
        for ($i=1; $i -le $Levels; $i++) { $null=$sb.Append('{"l'+$i+'":') }
        $null=$sb.Append('"'+$Leaf+'"')
        for ($i=1; $i -le $Levels; $i++) { $null=$sb.Append('}') }
        return $sb.ToString()
    }
    $deepLeaf='deep-leaf-preserved-19'
    $deepObj=Build-DeepJson 19 $deepLeaf
    $hkDeep=New-Project 'stop-hook-deep-json'
    Write-Project $hkDeep 'AGENTS.md' 'Original.'
    Write-Project $hkDeep '.codex/hooks.json' ('{"nested":'+$deepObj+',"hooks":{"Stop":[{"hooks":[{"type":"command","command":"echo keep-codex"}]}]}}')
    Write-Project $hkDeep '.agents/hooks.json' ('{"deepUser":'+$deepObj+'}')
    $null=Call 'C3 merge 19-level JSON' $hkDeep @('-Action','Install','-StopHookTarget','codex,agy')
    foreach ($hj in @('.codex/hooks.json','.agents/hooks.json')) {
        $txt=[IO.File]::ReadAllText((Join-Path $hkDeep $hj))
        Assert ($txt.Contains($deepLeaf) -and -not $txt.Contains('OrderedDictionary')) ('C3 install preserves 19-level JSON in '+$hj)
    }
    $null=Call 'C3 Upgrade 19-level JSON' $hkDeep @('-Action','Upgrade')
    foreach ($hj in @('.codex/hooks.json','.agents/hooks.json')) {
        $txt=[IO.File]::ReadAllText((Join-Path $hkDeep $hj))
        Assert ($txt.Contains($deepLeaf) -and -not $txt.Contains('OrderedDictionary')) ('C3 upgrade preserves 19-level JSON in '+$hj)
    }
    $null=Call 'C3 Uninstall 19-level JSON' $hkDeep @('-Action','Uninstall')
    foreach ($hj in @('.codex/hooks.json','.agents/hooks.json')) {
        $txt=[IO.File]::ReadAllText((Join-Path $hkDeep $hj))
        Assert ($txt.Contains($deepLeaf) -and -not $txt.Contains('OrderedDictionary') -and -not $txt.Contains('docs/engrelay/scripts/stop-hook.ps1')) ('C3 uninstall preserves 19-level JSON in '+$hj)
    }

    # NOTE: Unrelated tools/my-stop-hook.ps1 is NOT flagged as conflict and survives Upgrade/Uninstall
    $hkUnrel=New-Project 'stop-hook-unrelated-script'
    Write-Project $hkUnrel 'AGENTS.md' 'Original.'
    Write-Project $hkUnrel '.codex/hooks.json' '{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"pwsh tools/my-stop-hook.ps1"}]}]}}'
    $null=Call 'NOTE install ignores unrelated my-stop-hook.ps1' $hkUnrel @('-Action','Install','-StopHookTarget','codex')
    $null=Call 'NOTE upgrade keeps unrelated my-stop-hook.ps1' $hkUnrel @('-Action','Upgrade')
    $null=Call 'NOTE uninstall keeps unrelated my-stop-hook.ps1' $hkUnrel @('-Action','Uninstall')
    Assert ([IO.File]::ReadAllText((Join-Path $hkUnrel '.codex/hooks.json')).Contains('tools/my-stop-hook.ps1')) 'NOTE unrelated hook preserved'
    $hkExactConflict=New-Project 'stop-hook-exact-conflict'
    Write-Project $hkExactConflict '.codex/hooks.json' '{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"pwsh docs/engrelay/scripts/stop-hook.ps1 -HostFormat codex"}]}]}}'
    $null=Call 'NOTE exact managed path still conflicts' $hkExactConflict @('-Action','Install','-StopHookTarget','codex') $false $true $PackageRoot 'Conflicting unmanaged stop-hook.ps1'

    # C4: Explicit invocation prefix only (questions, quotes, fenced blocks allowed; trailing notes still block)
    foreach ($nonInv in @(
        @{name='explain';prompt='Please explain the syntax of /engrelay do demo WP-01'},
        @{name='quoted';prompt='What does "/engrelay do demo WP-01" do?'},
        @{name='backtick';prompt='How do I use `$engrelay finish demo`?'},
        @{name='fenced';prompt="Example:`n``````text`n/engrelay do demo WP-01`n``````"}
    )) {
        $r=Invoke-StopHook ('C4 non-invocation '+$nonInv.name) 'codex' $hkProj (@{stop_hook_active=$false;user_prompt=$nonInv.prompt;last_assistant_message='Here is the explanation.'} | ConvertTo-Json -Compress)
        Assert-HookAllow $r 'codex' ('C4 allows non-invocation: '+$nonInv.name)
    }
    $r=Invoke-StopHook 'C4 real invocation multiline notes' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt="/engrelay do demo WP-01`nKeep diffs minimal and run tests.";last_assistant_message='Not done yet.'} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'C4 real prefix invocation with multiline notes still blocks'

    # C5: CRLF five-line cards (legal exits, cross-scope handoffs allow; CRLF self-loop blocks)
    foreach ($crlfExit in @(
        @{name='Wait';msg="1. Option one`r`nPrimary: Owner`r`nCommand: Wait`r`nAxes: Risk S`r`nGate: blocker`r`nAlternate: none`r`n"},
        @{name='review';msg="Primary: Review`r`nCommand: review change demo`r`nAxes: Risk H`r`nGate: review`r`nAlternate: none`r`n"},
        @{name='none';msg="Primary: Done`r`nCommand: none`r`nAxes: Risk S`r`nGate: closed`r`nAlternate: none`r`n"},
        @{name='BLOCKED';msg="Exit status: BLOCKED`r`n"},
        @{name='NEEDS_CONTEXT';msg="Status: NEEDS_CONTEXT`r`n"},
        @{name='other WP';msg="Command: do demo WP-02`r`n"},
        @{name='do to finish';msg="Command: finish demo`r`n"}
    )) {
        $r=Invoke-StopHook ('C5 CRLF exit '+$crlfExit.name) 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message=$crlfExit.msg} | ConvertTo-Json -Compress)
        Assert-HookAllow $r 'codex' ('C5 CRLF legal exit allowed: '+$crlfExit.name)
    }
    $r=Invoke-StopHook 'C5 CRLF cross-scope finish' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay finish demo scope: section 3';last_assistant_message="Primary: Remainder`r`nCommand: finish demo`r`nAxes: Risk S`r`nGate: rest`r`nAlternate: none`r`n"} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'C5 CRLF cross-scope finish allowed'
    $r=Invoke-StopHook 'C5 CRLF self-loop' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message="Status: DONE`r`nCommand: do demo WP-01`r`n"} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'C5 CRLF self-loop still blocks'

    # C6: Supplied missing/corrupt transcript fails open on Codex and Grok even with inline fields
    $missingTr=Join-Path $hkProj 'does-not-exist.jsonl'
    $corruptTr=Join-Path $hkProj 'corrupt-supplied.jsonl'
    Write-Project $hkProj 'corrupt-supplied.jsonl' "{not-json`n"
    foreach ($hf in @('codex','grok')) {
        $r=Invoke-StopHook ('C6 missing transcript '+$hf) $hf $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message='Command: do demo WP-01';transcript_path=$missingTr} | ConvertTo-Json -Compress)
        Assert-HookAllow $r $hf ('C6 missing supplied transcript fails open on '+$hf)
        $r=Invoke-StopHook ('C6 corrupt transcript '+$hf) $hf $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message='Command: do demo WP-01';transcript_path=$corruptTr} | ConvertTo-Json -Compress)
        Assert-HookAllow $r $hf ('C6 corrupt supplied transcript fails open on '+$hf)
        $r=Invoke-StopHook ('C6 inline only '+$hf) $hf $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message='Command: do demo WP-01'} | ConvertTo-Json -Compress)
        Assert-HookBlock $r $hf ('C6 inline-only without transcript_path still blocks on '+$hf)
    }

    # C7: Closed structured Trigger prefix allowlist (user_pause[: <note>] / host_hard_limit: <signal>, : or | separator)
    $wpC7=Join-Path $hkProj '.ai/relay/demo/wp-01.md'
    $finC7=Join-Path $hkProj '.ai/relay/demo/finish.md'
    $badTriggers=@(
        'ordinary research',
        'explicit user pause',
        'HTTP 429 quota exceeded',
        'No user pause or hard limit',
        '无用户暂停或硬限制',
        '未收到宿主硬限制信号',
        '未收到任何宿主硬限制信号',
        '未收到任何用户暂停指令',
        '用户没有要求保存断点',
        'host error: permission denied',
        'user did not request a pause',
        '我估计额度耗尽',
        '我估计额度耗尽，未收到任何硬限制信号',
        'I estimate quota exhausted',
        'host_hard_limit',
        'host_hard_limit: ',
        'host_hard_limit: <signal>',
        'host_hard_limit: none',
        'host_hard_limit | n/a',
        'user_pause: <reason>',
        'user_pause_extra: pause'
    )
    $goodTriggers=@(
        'user_pause',
        'user_pause: explicit pause before first edit',
        'user_pause | 用户要求暂停，未收到任何宿主硬限制信号',
        'USER_PAUSE: uppercase prefix',
        '`user_pause: backtick wrapped`',
        'host_hard_limit: HTTP 429 quota exceeded',
        'host_hard_limit | 触发 429 限流，宿主硬限制信号',
        'HOST_HARD_LIMIT: context_length_exceeded'
    )
    foreach ($modeSpec in @(
        @{name='do';fileRel='.ai/relay/demo/wp-01.md';prompt='$engrelay do demo WP-01';reply='Command: do demo WP-01'},
        @{name='finish';fileRel='.ai/relay/demo/finish.md';prompt='$engrelay finish demo';reply='Command: finish demo'}
    )) {
        foreach ($badTrig in $badTriggers) {
            Write-Project $hkProj $modeSpec.fileRel ("# Target`r`n`r`n## Checkpoint`r`n- **turn_id**: turn-2`r`n- **Trigger**: "+$badTrig+"`r`n- **Done**: none`r`n")
            $r=Invoke-StopHook ('C7 '+$modeSpec.name+' reject '+$badTrig) 'codex' $hkProj (@{stop_hook_active=$false;turn_id='turn-2';user_prompt=$modeSpec.prompt;last_assistant_message=$modeSpec.reply} | ConvertTo-Json -Compress)
            Assert-HookBlock $r 'codex' ('C7 '+$modeSpec.name+' blocks invalid/free-text trigger: '+$badTrig)
        }
        # Missing Trigger line entirely must block
        Write-Project $hkProj $modeSpec.fileRel ("# Target`r`n`r`n## Checkpoint`r`n- **turn_id**: turn-2`r`n- **Done**: none`r`n")
        $r=Invoke-StopHook ('C7 '+$modeSpec.name+' missing Trigger') 'codex' $hkProj (@{stop_hook_active=$false;turn_id='turn-2';user_prompt=$modeSpec.prompt;last_assistant_message=$modeSpec.reply} | ConvertTo-Json -Compress)
        Assert-HookBlock $r 'codex' ('C7 '+$modeSpec.name+' blocks checkpoint missing Trigger line')

        foreach ($goodTrig in $goodTriggers) {
            Write-Project $hkProj $modeSpec.fileRel ("# Target`r`n`r`n## Checkpoint`r`n- **turn_id**: turn-2`r`n- **Trigger**: "+$goodTrig+"`r`n- **Done**: none`r`n")
            $r=Invoke-StopHook ('C7 '+$modeSpec.name+' allow '+$goodTrig) 'codex' $hkProj (@{stop_hook_active=$false;turn_id='turn-2';user_prompt=$modeSpec.prompt;last_assistant_message=$modeSpec.reply} | ConvertTo-Json -Compress)
            Assert-HookAllow $r 'codex' ('C7 '+$modeSpec.name+' allows structured trigger: '+$goodTrig)
        }
    }
    if (Test-Path -LiteralPath $wpC7) { Remove-Item -LiteralPath $wpC7 }
    if (Test-Path -LiteralPath $finC7) { Remove-Item -LiteralPath $finC7 }

    # C3 Round 2: Collision-safe root & nested dictionary keys (count, keys, values, contains, remove, note)
    $hkShadow=New-Project 'stop-hook-shadow-keys'
    Write-Project $hkShadow 'AGENTS.md' 'Original.'
    $shadowCodex='{"count":0,"keys":"root-keys","values":"root-values","contains":"root-contains","remove":"root-remove","meta":{"count":0,"keys":"nested-keys","note":"keep"},"hooks":{"Stop":[{"hooks":[{"type":"command","command":"echo keep-codex"}]}]}}'
    $shadowAgy='{"count":0,"keys":"agy-keys","meta":{"count":0,"keys":"nested-agy-keys","note":"keep"}}'
    Write-Project $hkShadow '.codex/hooks.json' $shadowCodex
    Write-Project $hkShadow '.agents/hooks.json' $shadowAgy
    $null=Call 'C3R2 install shadow keys' $hkShadow @('-Action','Install','-StopHookTarget','codex,agy')
    $null=Doctor 'C3R2 doctor after install' $hkShadow $doctorRel $true $PackageRoot 'Stop hooks verified'
    $null=Call 'C3R2 Upgrade shadow keys' $hkShadow @('-Action','Upgrade')
    $null=Doctor 'C3R2 doctor after upgrade' $hkShadow $doctorRel $true $PackageRoot 'Stop hooks verified'
    foreach ($pair in @(@{f='.codex/hooks.json';k='root-keys';nk='nested-keys'},@{f='.agents/hooks.json';k='agy-keys';nk='nested-agy-keys'})) {
        $obj=Get-Content -LiteralPath (Join-Path $hkShadow $pair.f) -Raw | ConvertFrom-Json
        Assert ($obj.count -eq 0 -and $obj.keys -ceq $pair.k -and $obj.meta.count -eq 0 -and $obj.meta.keys -ceq $pair.nk -and $obj.meta.note -ceq 'keep') ('C3R2 preserves shadow keys before uninstall in '+$pair.f)
    }
    $null=Call 'C3R2 Uninstall shadow keys' $hkShadow @('-Action','Uninstall')
    $cPost=Get-Content -LiteralPath (Join-Path $hkShadow '.codex/hooks.json') -Raw | ConvertFrom-Json
    Assert ($cPost.count -eq 0 -and $cPost.keys -ceq 'root-keys' -and $cPost.values -ceq 'root-values' -and $cPost.contains -ceq 'root-contains' -and $cPost.remove -ceq 'root-remove' -and $cPost.meta.count -eq 0 -and $cPost.meta.keys -ceq 'nested-keys' -and $cPost.meta.note -ceq 'keep' -and $cPost.hooks.Stop.Count -eq 1 -and $cPost.hooks.Stop[0].hooks[0].command -ceq 'echo keep-codex') 'C3R2 uninstall preserves all Codex shadow keys and user Stop hook'
    $aPost=Get-Content -LiteralPath (Join-Path $hkShadow '.agents/hooks.json') -Raw | ConvertFrom-Json
    Assert ($aPost.count -eq 0 -and $aPost.keys -ceq 'agy-keys' -and $aPost.meta.count -eq 0 -and $aPost.meta.keys -ceq 'nested-agy-keys' -and $aPost.meta.note -ceq 'keep' -and $null -eq $aPost.PSObject.Properties['engrelay-stop']) 'C3R2 uninstall preserves all Agy shadow keys and strips engrelay-stop'

    # C3 Round 2 exact reviewer reproducer: {count:0,hooks:{Stop:[{hooks:[{command:keep}]}]}}
    $hkRepro=New-Project 'stop-hook-count-zero-repro'
    Write-Project $hkRepro 'AGENTS.md' 'Original.'
    Write-Project $hkRepro '.codex/hooks.json' '{"count":0,"hooks":{"Stop":[{"hooks":[{"type":"command","command":"echo keep"}]}]}}'
    $null=Call 'C3R2 repro install' $hkRepro @('-Action','Install','-StopHookTarget','codex')
    $null=Call 'C3R2 repro uninstall' $hkRepro @('-Action','Uninstall')
    $repPost=Get-Content -LiteralPath (Join-Path $hkRepro '.codex/hooks.json') -Raw | ConvertFrom-Json
    Assert ($repPost.count -eq 0 -and $repPost.hooks.Stop.Count -eq 1 -and $repPost.hooks.Stop[0].hooks[0].command -ceq 'echo keep') 'C3R2 exact count:0 repro preserves root count and user Stop hook'

    # C8: Bilingual docs no longer instruct editing managed hook entries to pwsh
    foreach ($docFile in @('README.md','README.zh-CN.md','payload/docs/ai-collaboration/v2/README.md','payload/docs/ai-collaboration/v2/README.zh-CN.md')) {
        $dtxt=[IO.File]::ReadAllText((Join-Path $PackageRoot $docFile))
        Assert (-not $dtxt.Contains('replace `powershell` with `pwsh`') -and -not $dtxt.Contains('替换为 `pwsh`')) ('C8 doc does not instruct mutating managed hook: '+$docFile)
    }

    # C9: B1 trailing <skill>/<environment_context> injection does not shadow real command in current turn
    $b1Tr=Join-Path $hkProj 'b1-skill-inject.jsonl'
    foreach ($b1Case in @(
        @{name='single-line do';cmd='$engrelay do demo WP-03';extra=''},
        @{name='multiline Chinese do';cmd=("`$engrelay do demo WP-03`n" + [string][char]0x8bf7 + [string][char]0x7ee7 + [string][char]0x7eed + [string][char]0x5b8c + [string][char]0x6210);extra=''},
        @{name='finish';cmd='$engrelay finish demo';extra=''},
        @{name='do with AGENTS.md INSTRUCTIONS';cmd='$engrelay do demo WP-03';extra=("# AGENTS.md instructions for E:\Demo`n`n<INSTRUCTIONS>`nrules`n</INSTRUCTIONS>")}
    )) {
        $b1List=@(
            (@{type='event_msg';payload=@{type='task_started';turn_id='t1'}} | ConvertTo-Json -Compress),
            (@{type='response_item';payload=@{type='message';role='user';content=@(@{type='input_text';text=$b1Case.cmd})}} | ConvertTo-Json -Depth 6 -Compress),
            (@{type='response_item';payload=@{type='message';role='user';content=@(@{type='input_text';text='<skill>demo</skill>'})}} | ConvertTo-Json -Depth 6 -Compress),
            (@{type='response_item';payload=@{type='message';role='user';content=@(@{type='input_text';text='<environment_context><cwd>x</cwd></environment_context>'})}} | ConvertTo-Json -Depth 6 -Compress)
        )
        if ($b1Case.extra) {
            $b1List += (@{type='response_item';payload=@{type='message';role='user';content=@(@{type='input_text';text=$b1Case.extra})}} | ConvertTo-Json -Depth 6 -Compress)
        }
        $b1Lines=$b1List -join "`n"
        Write-Project $hkProj 'b1-skill-inject.jsonl' $b1Lines
        $r=Invoke-StopHook ('C9 B1 '+$b1Case.name) 'codex' $hkProj (@{stop_hook_active=$false;turn_id='t1';transcript_path=$b1Tr;last_assistant_message='WP-03 partial'} | ConvertTo-Json -Compress)
        Assert-HookBlock $r 'codex' ('C9 B1 blocks despite trailing injections: '+$b1Case.name)
    }

    # C10: B2 stale inline user_prompt overridden by trailing real pause, cross-turn mismatch, and <turn_aborted>
    $b2PauseTr=Join-Path $hkProj 'b2-pause.jsonl'
    $b2PauseLines=@(
        (@{type='event_msg';payload=@{type='task_started';turn_id='t1'}} | ConvertTo-Json -Compress),
        (@{type='response_item';payload=@{type='message';role='user';content=@(@{type='input_text';text='$engrelay do demo WP-03'})}} | ConvertTo-Json -Depth 6 -Compress),
        (@{type='response_item';payload=@{type='message';role='user';content=@(@{type='input_text';text='Stop now.'})}} | ConvertTo-Json -Depth 6 -Compress)
    ) -join "`n"
    Write-Project $hkProj 'b2-pause.jsonl' $b2PauseLines
    $r=Invoke-StopHook 'C10 B2 pause overrides inline' 'codex' $hkProj (@{stop_hook_active=$false;turn_id='t1';user_prompt='$engrelay do demo WP-03';transcript_path=$b2PauseTr;last_assistant_message='WP-03 partial'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'C10 B2 trailing real pause overrides stale inline user_prompt'

    $b2CrossTr=Join-Path $hkProj 'b2-cross.jsonl'
    $b2CrossLines=@(
        (@{type='event_msg';payload=@{type='task_started';turn_id='t1'}} | ConvertTo-Json -Compress),
        (@{type='response_item';payload=@{type='message';role='user';content=@(@{type='input_text';text='$engrelay do demo WP-03'})}} | ConvertTo-Json -Depth 6 -Compress)
    ) -join "`n"
    Write-Project $hkProj 'b2-cross.jsonl' $b2CrossLines
    $r=Invoke-StopHook 'C10 B2 turn mismatch' 'codex' $hkProj (@{stop_hook_active=$false;turn_id='t2';transcript_path=$b2CrossTr;last_assistant_message='WP-03 partial'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'C10 B2 cross-turn mismatch fails open'

    $b2AbortTr=Join-Path $hkProj 'b2-abort.jsonl'
    $b2AbortLines=@(
        (@{type='event_msg';payload=@{type='task_started';turn_id='t1'}} | ConvertTo-Json -Compress),
        (@{type='response_item';payload=@{type='message';role='user';content=@(@{type='input_text';text='$engrelay do demo WP-03'})}} | ConvertTo-Json -Depth 6 -Compress),
        (@{type='response_item';payload=@{type='message';role='user';content=@(@{type='input_text';text='<turn_aborted>canceled</turn_aborted>'})}} | ConvertTo-Json -Depth 6 -Compress)
    ) -join "`n"
    Write-Project $hkProj 'b2-abort.jsonl' $b2AbortLines
    $r=Invoke-StopHook 'C10 B2 turn aborted' 'codex' $hkProj (@{stop_hook_active=$false;turn_id='t1';transcript_path=$b2AbortTr;last_assistant_message='WP-03 partial'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'C10 B2 <turn_aborted> fails open'

    $b2InjOnlyTr=Join-Path $hkProj 'b2-inj-only.jsonl'
    $b2InjOnlyLines=@(
        (@{type='event_msg';payload=@{type='task_started';turn_id='t2'}} | ConvertTo-Json -Compress),
        (@{type='response_item';payload=@{type='message';role='user';content=@(@{type='input_text';text='<skill>demo</skill>'})}} | ConvertTo-Json -Depth 6 -Compress)
    ) -join "`n"
    Write-Project $hkProj 'b2-inj-only.jsonl' $b2InjOnlyLines
    $r=Invoke-StopHook 'C10 B2 injected-only ignores stale inline' 'codex' $hkProj (@{stop_hook_active=$false;turn_id='t2';user_prompt='$engrelay do demo WP-03';transcript_path=$b2InjOnlyTr;last_assistant_message='WP-03 partial'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'C10 B2 injection-only turn ignores stale inline user_prompt'

    $b2ZeroUserTr=Join-Path $hkProj 'b2-zero-user.jsonl'
    $b2ZeroUserLines=(@{type='event_msg';payload=@{type='task_started';turn_id='t2'}} | ConvertTo-Json -Compress)
    Write-Project $hkProj 'b2-zero-user.jsonl' $b2ZeroUserLines
    $r=Invoke-StopHook 'C10 B2 zero user events ignores stale inline' 'codex' $hkProj (@{stop_hook_active=$false;turn_id='t2';user_prompt='$engrelay do demo WP-03';transcript_path=$b2ZeroUserTr;last_assistant_message='WP-03 partial'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'C10 B2 matched turn with zero user events ignores stale inline user_prompt'

    # C11: B3 sole remaining unfinished WP blocks do <-> finish rename loop; >=2 unfinished WPs still allows
    $b3Proj=New-Project 'b3-sole-wp'
    $b3SoleBoard=@"
# Board
| WP | Milestone | Weight | Status |
| --- | --- | --- | --- |
| WP-01 | Done 1 | 30% | ``[x] done`` |
| WP-02 | Done 2 | 45% | ``[x] done`` |
| WP-03 | Last | 25% | ``[ ] todo`` |
"@
    Write-Project $b3Proj '.ai/relay/demo/board.md' $b3SoleBoard
    $r=Invoke-StopHook 'C11 B3 sole do->finish' 'codex' $b3Proj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-03';last_assistant_message='Command: finish demo'} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'C11 B3 blocks do->finish on sole remaining unfinished WP'
    $r=Invoke-StopHook 'C11 B3 sole finish->do' 'codex' $b3Proj (@{stop_hook_active=$false;user_prompt='$engrelay finish demo';last_assistant_message='Command: do demo WP-03'} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'C11 B3 blocks finish->do on sole remaining unfinished WP'
    $reopenEn="Primary: Reopen WP-01 via finish`nCommand: finish demo`nAxes: H`nGate: Reopen-on-Edit: WP-01 (upstream SQL defect)`nAlternate: none"
    $r=Invoke-StopHook 'C11 B4 structured EN Reopen-on-Edit allows' 'codex' $b3Proj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-03';last_assistant_message=$reopenEn} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'C11 B4 allows do->finish with structured English Gate: Reopen-on-Edit: WP-01'
    $zhReopenNote=([string][char]0xff08)+([string][char]0x4e0a)+([string][char]0x6e38)+([string][char]0x751f)+([string][char]0x4ea7)+([string][char]0x7f3a)+([string][char]0x9677)+([string][char]0xff0c)+([string][char]0x9700)+([string][char]0x91cd)+([string][char]0x5f00)+([string][char]0x4fee)+([string][char]0x590d)+([string][char]0xff09)
    $reopenZh="Primary: Reopen WP-01 via finish`nCommand: finish demo`nAxes: H`nGate: Reopen-on-Edit: WP-01$zhReopenNote`nAlternate: none"
    $r=Invoke-StopHook 'C11 B4 structured ZH Reopen-on-Edit allows' 'codex' $b3Proj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-03';last_assistant_message=$reopenZh} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'C11 B4 allows do->finish with structured Chinese Gate: Reopen-on-Edit: WP-01'
    $reopenAllows=@(
        @{name='backtick-pipe';msg="Primary: Reopen WP-01`nCommand: finish demo`nAxes: H`nGate: ``Reopen-on-Edit|WP-01```nAlternate: none"},
        @{name='normal-then-valid';msg="Primary: Reopen WP-01`nCommand: finish demo`nAxes: H`nGate: ordinary note`nGate: Reopen-on-Edit: WP-01`nAlternate: none"}
    )
    foreach ($ra in $reopenAllows) {
        $r=Invoke-StopHook ('C11 B4 allow '+$ra.name) 'codex' $b3Proj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-03';last_assistant_message=$ra.msg} | ConvertTo-Json -Compress)
        Assert-HookAllow $r 'codex' ('C11 B4 allows valid structured case: '+$ra.name)
    }
    $zhNoNeed=([string][char]0x65e0)+([string][char]0x9700)
    $fence='```'
    $reopenBlocks=@(
        @{name='zh-negation';msg="WP-01 $zhNoNeed Reopen-on-Edit.`nPrimary: Switch`nCommand: finish demo`nAxes: H`nGate: local work left`nAlternate: none"},
        @{name='en-negation';msg="WP-01 has no upstream production changes. Only local fixtures are stale.`nPrimary: Switch`nCommand: finish demo`nAxes: H`nGate: stale fixtures`nAlternate: none"},
        @{name='gate-negation';msg="Primary: Switch`nCommand: finish demo`nAxes: H`nGate: no Reopen-on-Edit: WP-01`nAlternate: none"},
        @{name='gate-self-wp';msg="Primary: Switch`nCommand: finish demo`nAxes: H`nGate: Reopen-on-Edit: WP-03`nAlternate: none"},
        @{name='gate-id-boundary';msg="Primary: Switch`nCommand: finish demo`nAxes: H`nGate: Reopen-on-Edit: WP-010`nAlternate: none"},
        @{name='valid-then-normal';msg="Primary: Switch`nCommand: finish demo`nAxes: H`nGate: Reopen-on-Edit: WP-01`nGate: ordinary note`nAlternate: none"},
        @{name='valid-then-empty-gate';msg="Primary: Switch`nCommand: finish demo`nAxes: H`nGate: Reopen-on-Edit: WP-01`nGate:`nAlternate: none"},
        @{name='cross-line-gate';msg="Primary: Switch`nCommand: finish demo`nAxes: H`nGate:`nReopen-on-Edit: WP-01`nAlternate: none"},
        @{name='fenced-gate-after-card';msg="Primary: Switch`nCommand: finish demo`nAxes: H`nGate: ordinary note`nAlternate: none`n`n$fence`nGate: Reopen-on-Edit: WP-01`n$fence"},
        @{name='fenced-cmd-none-after-card';msg="Primary: Switch`nCommand: finish demo`nAxes: H`nGate: ordinary note`nAlternate: none`n`n$fence`nCommand: none`n$fence"},
        @{name='fenced-cmd-review-after-card';msg="Primary: Switch`nCommand: finish demo`nAxes: H`nGate: ordinary note`nAlternate: none`n`n$fence`nCommand: review demo`n$fence"},
        @{name='tilde-fenced-card-after-card';msg="Primary: Switch`nCommand: finish demo`nAxes: H`nGate: ordinary note`nAlternate: none`n`n~~~`nPrimary: Reopen`nCommand: finish demo`nAxes: H`nGate: Reopen-on-Edit: WP-01`nAlternate: none`n~~~"},
        @{name='fenced-status-blocked';msg="Primary: Switch`nCommand: finish demo`nAxes: H`nGate: ordinary note`nAlternate: none`n`n$fence`nStatus: BLOCKED`n$fence"},
        @{name='fenced-needs-context';msg="Primary: Switch`nCommand: finish demo`nAxes: H`nGate: ordinary note`nAlternate: none`n`n$fence`nNEEDS_CONTEXT: example`n$fence"},
        @{name='tilde-fenced-status-blocked';msg="Primary: Switch`nCommand: finish demo`nAxes: H`nGate: ordinary note`nAlternate: none`n`n~~~`nStatus: BLOCKED`n~~~"},
        @{name='earlier-prose-gate';msg="Example: see below.`nGate: Reopen-on-Edit: WP-01`n`nPrimary: Switch`nCommand: finish demo`nAxes: H`nAlternate: none"}
    )
    foreach ($rb in $reopenBlocks) {
        $r=Invoke-StopHook ('C11 B4 block '+$rb.name) 'codex' $b3Proj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-03';last_assistant_message=$rb.msg} | ConvertTo-Json -Compress)
        Assert-HookBlock $r 'codex' ('C11 B4 blocks non-exemption case: '+$rb.name)
    }
    $b3MultiBoard=$b3SoleBoard.Replace('| WP-02 | Done 2 | 45% | `[x] done` |','| WP-02 | Todo 2 | 45% | `[ ] todo` |')
    Write-Project $b3Proj '.ai/relay/demo/board.md' $b3MultiBoard
    $r=Invoke-StopHook 'C11 B3 multi do->finish' 'codex' $b3Proj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-03';last_assistant_message='Command: finish demo'} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'C11 B3 allows do->finish when >=2 unfinished WPs remain'

    # C12: B4 bare Command: Wait without 1-3 numbered options blocks (parity with relay-ctl validate-card)
    $r=Invoke-StopHook 'C12 optionless Wait blocks' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message="Primary: Wait`nCommand: Wait`nAxes: H`nGate: gap`nAlternate: none"} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'C12 bare Command: Wait without numbered options blocks'
    $r=Invoke-StopHook 'C12 Wait with option allows' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message="1. Restart once`nPrimary: Wait`nCommand: Wait`nAxes: H`nGate: restart`nAlternate: none"} | ConvertTo-Json -Compress)
    Assert-HookAllow $r 'codex' 'C12 Command: Wait with numbered option allows'
    $fakeWaitMsg="1. Earlier unrelated note.`n`nStill working on WP-01; stopping now.`n`nPrimary: Wait`nCommand: Wait`nAxes: H`nGate: none`nAlternate: none"
    $r=Invoke-StopHook 'C12 Wait ignores unrelated earlier numbered list' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message=$fakeWaitMsg} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'C12 Wait rejects earlier unrelated numbered list separated by prose'
    foreach ($fTok in @('```','~~~')) {
        $fLabel=if ($fTok -eq '~~~') { 'tilde' } else { 'backtick' }
        $b52Bad1="Primary: Wait`nCommand: Wait`nAxes: H`nGate: gap`nAlternate: none`n`n$fTok`n1. Fake option`nPrimary: Wait`nCommand: Wait`nAxes: H`nGate: ex`nAlternate: none`n$fTok"
        $r=Invoke-StopHook ('C12 B5-2 bare+fenced-opt '+$fLabel) 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message=$b52Bad1} | ConvertTo-Json -Compress)
        Assert-HookBlock $r 'codex' ('C12 B5-2 rejects fenced Wait options after bare Wait ('+$fLabel+')')
        $b52Good="1. Restart once`nPrimary: Wait`nCommand: Wait`nAxes: H`nGate: restart`nAlternate: none`n`n$fTok`nPrimary: Wait`nCommand: Wait`nAxes: H`nGate: ex`nAlternate: none`n$fTok"
        $r=Invoke-StopHook ('C12 B5-2 opt+fenced-bare '+$fLabel) 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message=$b52Good} | ConvertTo-Json -Compress)
        Assert-HookAllow $r 'codex' ('C12 B5-2 allows real Wait with options despite trailing fenced bare Wait ('+$fLabel+')')
    }
    $b52Above="``````text`n1. Fake option`n```````nPrimary: Wait`nCommand: Wait`nAxes: H`nGate: gap`nAlternate: none"
    $r=Invoke-StopHook 'C12 B5-2 fenced-opt-above-wait' 'codex' $hkProj (@{stop_hook_active=$false;user_prompt='$engrelay do demo WP-01';last_assistant_message=$b52Above} | ConvertTo-Json -Compress)
    Assert-HookBlock $r 'codex' 'C12 B5-2 rejects fenced option immediately above bare Wait'

    # C13: doctor.ps1 three-layer discovery (unmanaged custom hook, mixed, unmanaged Skill match/drift, no command echo)
    $dProj=New-Project 'doctor-three-layer'
    Write-Project $dProj 'AGENTS.md' 'Original.'
    $secretToken='SECRET_CUSTOM_CMD_TOKEN_987'
    Write-Project $dProj '.codex/hooks.json' ('{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"python .codex/bin/custom-stop.py --token '+$secretToken+'"}]}]}}')
    $dPrev=Call 'C13 v2 Install -Preview' $dProj @('-Action','Install','-StopHookTarget','codex','-Preview') $true $true $PackageRoot
    Assert ($dPrev.Contains('Install preview: profile=v2;') -and $dPrev.Contains('discoveredCustomStopHooks=1') -and $dPrev.Contains('no files written') -and -not $dPrev.Contains($secretToken)) 'C13 Install -Preview reports custom hook without echoing command or writing files'
    Assert (-not (Test-Path -LiteralPath (Join-Path $dProj '.ai-collaboration-install/manifest.json'))) 'C13 Install -Preview created no manifest'
    $null=Call 'C13 v2 Install unmanaged custom preserved' $dProj @('-Action','Install','-StopHookTarget','none')
    $dOut1=Doctor 'C13 doctor unmanaged custom' $dProj $doctorRel $true $PackageRoot 'discovered_custom=1'
    Assert ($dOut1.Contains('managed=0; discovered_custom=1; official_script_deployed=true; observed_loading=unknown.') -and -not $dOut1.Contains($secretToken)) 'C13 doctor reports managed=0 discovered_custom=1 without echoing command'
    $dUpPrev=Call 'C13 v2 Upgrade -Preview' $dProj @('-Action','Upgrade','-Preview') $true $true $PackageRoot
    Assert ($dUpPrev.Contains('Upgrade preview: profile=v2;') -and $dUpPrev.Contains('discoveredCustomStopHooks=1') -and $dUpPrev.Contains('no files written')) 'C13 Upgrade -Preview reports custom hook read-only'
    # Add matching & drifted unmanaged Skill copies
    $canonSkill=[IO.File]::ReadAllText((Join-Path $dProj 'docs/engrelay/skills/engrelay/SKILL.md'),$utf8)
    Write-Project $dProj '.agents/skills/engrelay/SKILL.md' $canonSkill
    Write-Project $dProj '.cursor/skills/engrelay/SKILL.md' ($canonSkill + "`n# drifted`n")
    $dOut2=Doctor 'C13 doctor unmanaged skills' $dProj $doctorRel $true $PackageRoot 'Unmanaged engrelay Skill copies'
    Assert ($dOut2.Contains('.agents/skills/engrelay/SKILL.md (hash=match)') -and $dOut2.Contains('.cursor/skills/engrelay/SKILL.md (hash=drifted)')) 'C13 doctor detects matching and drifted unmanaged Skill copies'

    # C13b: B5 unmanaged stop-hook.ps1, engrelay-stop & Grok engrelay-stop.json must still be counted when stopHookTargets=none
    $b5Proj=New-Project 'doctor-b5-unmanaged'
    Write-Project $b5Proj 'AGENTS.md' 'Original.'
    Write-Project $b5Proj '.codex/hooks.json' '{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"pwsh docs/engrelay/scripts/stop-hook.ps1 -HostFormat codex"}]}]}}'
    Write-Project $b5Proj '.agents/hooks.json' '{"engrelay-stop":{"Stop":[{"type":"command","command":"pwsh custom.ps1"}]}}'
    Write-Project $b5Proj '.grok/hooks/engrelay-stop.json' '{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"pwsh grok-custom.ps1"}]}]}}'
    $b5TreeBefore=Tree $b5Proj
    $b5Prev=Call 'C13b B5 Install -Preview' $b5Proj @('-Action','Install','-StopHookTarget','none','-Preview') $true $true $PackageRoot
    Assert ($b5Prev.Contains('discoveredCustomStopHooks=3')) 'C13b B5 Install -Preview counts unmanaged Codex, Agy, and Grok stop hooks'
    Assert ((Tree $b5Proj) -ceq $b5TreeBefore) 'C13b B5 Install -Preview preserves full file tree and hashes'
    $null=Call 'C13b B5 Install none' $b5Proj @('-Action','Install','-StopHookTarget','none')
    $b5Doc=Doctor 'C13b B5 doctor' $b5Proj $doctorRel $true $PackageRoot 'discovered_custom=3'
    Assert ($b5Doc.Contains('managed=0; discovered_custom=3;')) 'C13b B5 doctor reports managed=0 discovered_custom=3'
} finally {
    if ($LogPath) {
        $path=[IO.Path]::GetFullPath($LogPath); $null=New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force
        [IO.File]::WriteAllText($path,([ordered]@{hostVersion=$PSVersionTable.PSVersion.ToString();calls=$calls.ToArray();checks=$checks.ToArray();failures=$failed.ToArray()} | ConvertTo-Json -Depth 8),$utf8)
    }
    $resolved=[IO.Path]::GetFullPath($fixture); $temp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')
    if ((Split-Path -Parent $resolved) -eq $temp -and (Split-Path -Leaf $resolved) -match '^engrelay-v2-test-[a-f0-9]{32}$') {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
Write-Output "PASS: $($calls.Count) v2 calls; $($checks.Count) outcome checks."
