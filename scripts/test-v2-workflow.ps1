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

    # 1. Hard line-count budgets on package source
    $rulesLines=@((Get-Content -LiteralPath (Join-Path $PackageRoot 'payload/docs/ai-collaboration/v2/RULES.md'))).Count
    $skillLines=@((Get-Content -LiteralPath (Join-Path $PackageRoot 'payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md'))).Count
    $agentLines=@((Get-Content -LiteralPath (Join-Path $PackageRoot 'payload/docs/ai-collaboration/v2/agent-rules.md'))).Count
    Assert (($rulesLines+$skillLines) -le 150) "v2 RULES+SKILL line budget <= 150 (actual $($rulesLines+$skillLines))"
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
    Assert ($docOut.Contains('coreLines=')) 'Doctor reports core line budget'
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

    # 10. Package integrity & exact 149/150/151 line-count budget boundaries (LF, CRLF, no trailing newline)
    $mutPkg=Join-Path $fixture 'mutated-package'
    Copy-Item -LiteralPath $PackageRoot -Destination $mutPkg -Recurse
    $mutRules=Join-Path $mutPkg 'payload/docs/ai-collaboration/v2/RULES.md'
    $baseRules=@((Get-Content -LiteralPath $mutRules))
    $curSkill=@((Get-Content -LiteralPath (Join-Path $mutPkg 'payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md'))).Count
    $cases=@(
        @{ label='149-lf';   total=149; nl="`n";   trailing=$true;  pass=$true;  diag='coreLines=149/150' },
        @{ label='150-lf';   total=150; nl="`n";   trailing=$true;  pass=$true;  diag='coreLines=150/150' },
        @{ label='150-crlf'; total=150; nl="`r`n"; trailing=$true;  pass=$true;  diag='coreLines=150/150' },
        @{ label='150-nonl'; total=150; nl="`n";   trailing=$false; pass=$true;  diag='coreLines=150/150' },
        @{ label='151-lf';   total=151; nl="`n";   trailing=$true;  pass=$false; diag='exceeds 150-line budget: 151 lines' }
    )
    foreach ($c in $cases) {
        $needRules=$c.total-$curSkill
        $padCount=$needRules-$baseRules.Count
        $lines=@($baseRules)+(1..$padCount | ForEach-Object { "Pad line $_" })
        $content=($lines -join $c.nl)+$(if ($c.trailing) { $c.nl } else { '' })
        [IO.File]::WriteAllText($mutRules,$content,$utf8)
        Assert ((@((Get-Content -LiteralPath $mutRules)).Count + $curSkill) -eq $c.total) ("Fixture logical total lines eq $($c.total) for $($c.label)")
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
    foreach ($phrase in @(
        'never pre-fill `PASS`','docs/reviews/<change-id>/','do not copy private logs','link escape','primary repo root',
        'consume a review round','parallel checklist','extension, path, or commit','overrides the last-ready-WP default',
        'do not narrow','review proposal` writes only `review-proposal.md`','Other review modes','empty `S` gate',
        'composite task','Write only `.ai/relay/<change-id>/`','not §1 `H`'
    )) { Assert ($coreText.Contains($phrase)) ('Core protocol states: '+$phrase) }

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
