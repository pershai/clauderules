# Setup Claude Rules (multi-language capable)
#
# Usage:
#   .\setup.ps1 -Languages java -TargetProject "C:\path\to\project"
#   .\setup.ps1 -Languages "java,golang" -TargetProject "C:\path\to\project"
#   .\setup.ps1 -Languages go -TargetProject "."     # alias 'go' -> 'golang' ('node' -> 'nodejs', 'net' -> 'dotnet')
#   .\setup.ps1 -Languages java -TargetProject "C:\path\to\project" -Yes   # update without asking
#
# Install and update replace the template's files in <project>\.claude\ and
# never touch the project's own:
#   context.md, settings.json, settings.local.json, githooks.env,
#   rules\project\, skills\project-*\, agents\project-*.md,
#   and any top-level entry of .claude\ the template does not ship
#   (agent-memory\, commands\, worktrees\, ...).
# The replaced template files are copied to a backup folder first (path printed),
# and files that are not in the new .claude\ are listed.
#
# Not installed into projects: the packs' README.md, CHANGELOG.md and docs\.
# They describe the template, not the project.
#
# Multi-language merge: first language = primary; rest overlay with prefix on conflicts
# (the full description is in setup.sh). Templates go file by file, in templates\ and
# its folders; a folder the primary lacks comes whole (Node's service-boilerplate\).
# Scripts the primary lacks are added (Node's init-service.sh), and so are
# folders of scripts (.NET's scripts\hooks\). The secondary's workflow.md and
# behavioral_patterns.md come in beside the primary's (workflow_dotnet.md) when
# its files name a section only its copy has.

param(
    [Parameter(Mandatory=$true)]
    [string]$Languages,

    [string]$TargetProject = ".",

    [switch]$Yes
)

$ErrorActionPreference = "Stop"

# Windows PowerShell 5.1 `Set-Content -Encoding UTF8` prepends a BOM. A BOM
# before the `---` of YAML frontmatter (rules' paths:, skills' and agents'
# name:) can stop it from being recognised, so rewritten files are saved without one.
function Write-Utf8NoBom([string]$Path, [string]$Content) {
    [System.IO.File]::WriteAllText($Path, $Content, (New-Object System.Text.UTF8Encoding($false)))
}

# Add-Utf8NoBom <file> <text>: append text and a line break in the line endings
# the file already has (Add-Content -Encoding UTF8 writes CRLF into an LF file)
function Add-Utf8NoBom([string]$Path, [string]$Text) {
    $old = [System.IO.File]::ReadAllText($Path)
    $eol = "`n"
    if ($old.Contains("`r`n")) { $eol = "`r`n" }
    $add = ($Text -replace "`r`n", "`n") -replace "`n", $eol
    Write-Utf8NoBom $Path ($old + $add + $eol)
}

# Set-FrontmatterName <file> <pattern> <replacement>: the replacement, applied
# to the YAML frontmatter only (line 1 to the closing ---); the body can hold
# examples with a `name:` line of their own. Case-sensitive, like sed.
function Set-FrontmatterName([string]$File, [string]$Pattern, [string]$Replacement) {
    $text = [System.IO.File]::ReadAllText($File)
    $m = [regex]::Match($text, '\A---[^\n]*\n[\s\S]*?^---', 'Multiline')
    if (-not $m.Success) { return }
    $front = $m.Value -creplace $Pattern, $Replacement
    Write-Utf8NoBom $File ($front + $text.Substring($m.Length))
}

# Test-SameText <file> <file>: the same content, line endings aside (same_text
# in setup.sh: the bytes without CR). Packs can be checked out with different
# ones: dotnet\.gitattributes keeps .NET's files LF in a Windows clone whose
# other packs are CRLF, and a shared rule is still one
function Test-SameText([string]$A, [string]$B) {
    if ((Get-FileHash -LiteralPath $A).Hash -eq (Get-FileHash -LiteralPath $B).Hash) { return $true }
    $latin1 = [System.Text.Encoding]::GetEncoding(28591)
    $ta = $latin1.GetString([System.IO.File]::ReadAllBytes($A)).Replace("`r", "")
    $tb = $latin1.GetString([System.IO.File]::ReadAllBytes($B)).Replace("`r", "")
    return [string]::Equals($ta, $tb, [System.StringComparison]::Ordinal)
}

# Add-SecondaryFiles <path>: a file copied from the secondary pack, or a folder
# whose *.md files all are. Phase 2f rewrites references in every one of them.
function Add-SecondaryFiles([string]$Path) {
    if (Test-Path -LiteralPath $Path -PathType Container) {
        Get-ChildItem -LiteralPath $Path -Filter "*.md" -Recurse -File | ForEach-Object { $SecFiles.Add($_.FullName) }
    } elseif ($Path -like "*.md") {
        $SecFiles.Add($Path)
    }
}

# Test-SameTree <dir> <dir>: the same files, each with the same content
# (Test-SameText; same_tree in setup.sh). A skill every pack ships (summary,
# qa-verify, qa-plan-review) is already in from the primary: a second copy
# would be one more command
function Test-SameTree([string]$A, [string]$B) {
    $lists = foreach ($dir in $A, $B) {
        $root = (Get-Item -LiteralPath $dir).FullName.TrimEnd('\', '/')
        , @(Get-ChildItem -LiteralPath $root -Recurse -File -Force | ForEach-Object { $_.FullName.Substring($root.Length + 1) })
    }
    if ($lists[0].Count -ne $lists[1].Count) { return $false }
    foreach ($f in $lists[0]) {
        if ($lists[1] -cnotcontains $f) { return $false }
        if (-not (Test-SameText (Join-Path $A $f) (Join-Path $B $f))) { return $false }
    }
    return $true
}

# Update-SecondaryRefs <text>: the text with the reference rewrites of the
# overlay ($refRewrites, built in Phase 2f) applied, for Phases 2g and 2h.
# Phase 2f applies them inline: tests/ps/ref-rewrite.ps1 runs that block on its own
function Update-SecondaryRefs([string]$Text) {
    foreach ($r in $refRewrites) { $Text = $Text -creplace $r.Pattern, $r.Replacement }
    return $Text
}

# Get-Headings <file>: its ## to #### headings (headings in setup.sh)
function Get-Headings([string]$Path) {
    $text = [System.IO.File]::ReadAllText($Path).Replace("`r", "")
    return @([regex]::Matches($text, '(?m)^#{2,4} +(.*?)[ \t]*$') | ForEach-Object { $_.Groups[1].Value })
}

# Test-NamesOwnSection <doc>: a file the secondary brought names, next to
# <doc>, a section of the secondary's copy that the primary's copy lacks: a
# .NET rule's `workflow.md` <section sign> Routing Tiers, under a Java primary
# (names_own_section in setup.sh). The anchor is Phase 2f's $pathStart
function Test-NamesOwnSection([string]$Doc) {
    $primaryHeads = Get-Headings (Join-Path $TargetDir $Doc)
    $own = @(Get-Headings (Join-Path $SecSrc $Doc) | Where-Object { $_ -ne '' -and $primaryHeads -cnotcontains $_ })
    if ($own.Count -eq 0) { return $false }
    $names = '(?<=^|[^a-zA-Z0-9_./-]|\.claude/|\.\./)' + [regex]::Escape($Doc)
    $sect = [string][char]0x00A7
    foreach ($file in $SecFiles) {
        if (-not (Test-Path -LiteralPath $file)) { continue }
        foreach ($line in [System.IO.File]::ReadAllText($file).Replace("`r", "").Split("`n")) {
            if ($line -cnotmatch $names) { continue }
            foreach ($h in $own) {
                if ($line.Contains("$sect $h") -or $line.Contains("$sect$h")) { return $true }
            }
        }
    }
    return $false
}

# Add-SecondaryTemplates <folder below templates\, "" for templates\ itself>:
# the secondary's templates there, file by file (overlay_templates in setup.sh).
# A file the primary also has stays the primary's when identical, else comes in
# beside it as <prefix>_<name>. A folder the primary also has (ci\) is overlaid
# the same way; one it lacks (service-boilerplate\) is copied whole. Reads
# $SecSrc, $Prefix and $TplRenamesMap of the overlay loop.
function Add-SecondaryTemplates([string]$Sub) {
    $src = Join-Path $SecSrc "templates"
    $dst = Join-Path $TargetDir "templates"
    $rel = ""
    if ($Sub) {
        $src = Join-Path $src $Sub
        $dst = Join-Path $dst $Sub
        $rel = "$Sub/"
    }
    New-Item -ItemType Directory -Force -Path $dst | Out-Null
    Get-ChildItem -LiteralPath $src -Force | ForEach-Object {
        $name = $_.Name
        $target = Join-Path $dst $name
        if ($_.PSIsContainer) {
            if (Test-Path -LiteralPath $target -PathType Container) {
                Add-SecondaryTemplates "$rel$name"
            } else {
                Copy-Item -LiteralPath $_.FullName $target -Recurse -Force
                Add-SecondaryFiles $target
                Write-Host "  tmpl added:      $rel$name/"
            }
        } elseif ((Test-Path -LiteralPath $target) -and (Test-SameText $_.FullName $target)) {
            Write-Host "  tmpl identical:  $rel$name (kept primary copy)"
        } elseif (Test-Path -LiteralPath $target) {
            $newName = "${Prefix}_$name"
            Copy-Item -LiteralPath $_.FullName (Join-Path $dst $newName) -Force
            Add-SecondaryFiles (Join-Path $dst $newName)
            $TplRenamesMap["$rel$name"] = "$rel$newName"
            Write-Host "  tmpl conflict:   $rel$name -> $rel$newName"
        } else {
            Copy-Item -LiteralPath $_.FullName $target
            Add-SecondaryFiles $target
            Write-Host "  tmpl added:      $rel$name"
        }
    }
}

# Language → abbreviation prefix
$LangPrefix = @{
    "java"                  = "java"
    "golang"                = "go"
    "go"                    = "go"
    "python"                = "py"
    "nodejs"                = "node"
    "node"                  = "node"
    "dotnet"                = "dotnet"
    "net"                   = "dotnet"
}

# Normalize the aliases: "go" -> "golang", "node" -> "nodejs", "net" -> "dotnet"
function Get-NormalizedLang($lang) {
    switch ($lang) {
        "go" { return "golang" }
        "node" { return "nodejs" }
        "net" { return "dotnet" }
        default { return $lang }
    }
}

# Parse comma-separated languages.
$LanguageList = @($Languages.Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$NormalizedLangs = @($LanguageList | ForEach-Object { Get-NormalizedLang $_ })
if ($NormalizedLangs.Count -eq 0) {
    Write-Host "Error: Language required" -ForegroundColor Red
    exit 1
}

$Primary = $NormalizedLangs[0]
$Secondaries = if ($NormalizedLangs.Count -gt 1) { $NormalizedLangs[1..($NormalizedLangs.Count - 1)] } else { @() }

# Script and target directories
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ScriptDirFull = [System.IO.Path]::GetFullPath($ScriptDir).TrimEnd('\', '/')

# Resolve target: an existing folder, not this repository, .claude not a link
if (-not (Test-Path -LiteralPath $TargetProject -PathType Container)) {
    Write-Host "Error: target project folder not found: $TargetProject" -ForegroundColor Red
    exit 1
}
$TargetProject = [System.IO.Path]::GetFullPath((Resolve-Path -LiteralPath $TargetProject).Path).TrimEnd('\', '/')
if ($TargetProject -eq $ScriptDirFull) {
    Write-Host "Error: the target is the clauderules repository itself." -ForegroundColor Red
    Write-Host "Pass the project folder: .\setup.ps1 -Languages $Languages -TargetProject C:\path\to\project"
    exit 1
}
$TargetDir = Join-Path $TargetProject ".claude"
if (Test-Path -LiteralPath $TargetDir) {
    $targetItem = Get-Item -LiteralPath $TargetDir -Force
    if ($targetItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
        Write-Host "Error: $TargetDir is a link (symbolic link or junction); setup would write into the folder it points to." -ForegroundColor Red
        Write-Host "Replace the link with a folder, or update the linked folder itself."
        exit 1
    }
    if (-not $targetItem.PSIsContainer) {
        Write-Host "Error: $TargetDir exists and is not a folder." -ForegroundColor Red
        exit 1
    }
}

Write-Host "Claude Rules Setup" -ForegroundColor Green
Write-Host "=========================================="
Write-Host "Primary language:    $Primary"
if ($Secondaries.Count -gt 0) {
    Write-Host "Secondary languages: $($Secondaries -join ', ')"
}
Write-Host "Target:              $TargetDir"
Write-Host ""

# Validate all source dirs
foreach ($lang in $NormalizedLangs) {
    $src = Join-Path $ScriptDir "$lang\rename_this_folder_to_dot_claude"
    if (-not (Test-Path $src)) {
        Write-Host "Error: Source folder not found for '$lang': $src" -ForegroundColor Red
        Write-Host "Available languages:" -ForegroundColor Yellow
        Get-ChildItem $ScriptDir -Directory | Where-Object { Test-Path (Join-Path $_.FullName "rename_this_folder_to_dot_claude") } | ForEach-Object {
            Write-Host "  - $($_.Name)"
        }
        exit 1
    }
}

# ============================================================
# What the template owns in .claude\
# ============================================================
# The project's files, never replaced (also when a pack ships one, as python's
# context.md stub)
$ProjectFiles = @("context.md", "settings.json", "settings.local.json", "githooks.env")
# Pack files that describe the template and are not installed into projects
$NotInstalled = @("README.md", "CHANGELOG.md", "docs", "TEMPLATE_VERSION")
# Top-level names older template versions installed. The .NET pack's old
# layout also had commands\, hooks\ and .gitignore: names a project may use
# for its own files, so they stay, and its CHANGELOG says to remove them
$LegacyOwned = @("README.md", "CHANGELOG.md", "docs", "setup-claude.sh", "TEMPLATE_VERSION", "CLAUDE_SECTION.md",
                 "architecture_style.md", "context.md.backup", ".agent", "skills.zip", "skill_bundles", "vendor",
                 ".github", ".skill-safety-reports", "settings.local.example.json")
$PackDirs = @(Get-ChildItem $ScriptDir -Directory | ForEach-Object { Join-Path $_.FullName "rename_this_folder_to_dot_claude" } | Where-Object { Test-Path $_ })

# Anything a pack ships, or shipped before; every other top-level entry belongs to the project
function Test-TemplateOwned([string]$name) {
    if ($ProjectFiles -contains $name) { return $false }
    if ($LegacyOwned -contains $name) { return $true }
    if ($name -like "coding_standards_*.md" -or $name -like "workflow_*.md" -or $name -like "behavioral_patterns_*.md") { return $true }
    foreach ($pack in $PackDirs) {
        if (Test-Path -LiteralPath (Join-Path $pack $name)) { return $true }
    }
    return $false
}

$backupDir = $null
$prevVersion = $null
if (Test-Path -LiteralPath $TargetDir) {
    $owned = @()
    $kept = @()
    foreach ($entry in @(Get-ChildItem -LiteralPath $TargetDir -Force)) {
        if (Test-TemplateOwned $entry.Name) { $owned += $entry.Name } else { $kept += $entry.Name }
    }
    # The project's own files inside template folders
    if (Test-Path (Join-Path $TargetDir "rules\project")) { $kept += "rules/project" }
    foreach ($p in @(Get-ChildItem (Join-Path $TargetDir "skills") -Directory -Filter "project-*" -ErrorAction SilentlyContinue)) { $kept += "skills/$($p.Name)" }
    foreach ($p in @(Get-ChildItem (Join-Path $TargetDir "agents") -File -Filter "project-*.md" -ErrorAction SilentlyContinue)) { $kept += "agents/$($p.Name)" }

    if ($owned.Count -eq 0) {
        Write-Host ".claude\ exists with the project's files only ($($kept -join ' ')): installing next to them."
    } else {
        Write-Host ".claude\ already has template files: they will be replaced (a backup is kept)." -ForegroundColor Yellow
        if ($kept.Count -gt 0) {
            Write-Host "Kept as they are: $($kept -join ' ')"
        }
        Write-Host ""
        if ($Yes) {
            Write-Host "-Yes given: updating."
        } else {
            $reply = $null
            try {
                $reply = Read-Host "Update? (y/N)"
            } catch {
                $reply = $null
            }
            if ($null -eq $reply) {
                Write-Host "Aborted: no answer (non-interactive session). Use -Yes to update without asking." -ForegroundColor Red
                exit 1
            }
            if ($reply -notmatch '^(y|yes)$') {
                Write-Host "Aborted."
                exit 0
            }
        }

        $backupDir = Join-Path ([System.IO.Path]::GetTempPath()) ("claude-setup-backup-" + [guid]::NewGuid().ToString("N").Substring(0, 8))
        New-Item -ItemType Directory -Path $backupDir | Out-Null
        foreach ($name in $owned) {
            Copy-Item -LiteralPath (Join-Path $TargetDir $name) -Destination $backupDir -Recurse -Force
        }
        Write-Host "Backup of the replaced template files: $backupDir"
        $versionFile = Join-Path $backupDir "TEMPLATE_VERSION"
        if (Test-Path $versionFile) {
            $m = Select-String -Path $versionFile -Pattern '^commit: (.*)$'
            if ($m) { $prevVersion = $m.Matches[0].Groups[1].Value }
        }
        foreach ($name in $owned) {
            Remove-Item -LiteralPath (Join-Path $TargetDir $name) -Recurse -Force
        }
    }
}

# ============================================================
# Phase 1: copy PRIMARY language as base
# ============================================================
$PrimarySrc = Join-Path $ScriptDir "$Primary\rename_this_folder_to_dot_claude"
Write-Host "Phase 1: Copying primary language ($Primary)..." -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $TargetDir | Out-Null
foreach ($entry in @(Get-ChildItem -LiteralPath $PrimarySrc -Force)) {
    if (($NotInstalled -contains $entry.Name) -or ($ProjectFiles -contains $entry.Name)) { continue }
    Copy-Item -LiteralPath $entry.FullName -Destination (Join-Path $TargetDir $entry.Name) -Recurse -Force
}

# ============================================================
# Phase 2: overlay SECONDARY languages
# ============================================================
foreach ($Secondary in $Secondaries) {
    $SecSrc = Join-Path $ScriptDir "$Secondary\rename_this_folder_to_dot_claude"
    $Prefix = $LangPrefix[$Secondary]
    if (-not $Prefix) { $Prefix = $Secondary }

    Write-Host "Phase 2: Overlaying secondary language ($Secondary, prefix: $Prefix)..." -ForegroundColor Cyan

    # Destination subdirs — resolve up-front so ordering never matters
    $DstRules     = Join-Path $TargetDir "rules"
    $DstStandards = Join-Path $TargetDir "standards"
    $DstSkills    = Join-Path $TargetDir "skills"
    $DstAgents    = Join-Path $TargetDir "agents"

    # Rename maps — populated inline during each copy phase
    $RuleRenamesMap  = @{}
    $StdRenamesMap   = @{}
    $SkillRenamesMap = @{}
    $TplRenamesMap   = @{}
    $AgentRenamesMap = @{}

    # Every file the overlay copies from the secondary pack: references are
    # rewritten in all of them, not only in the renamed ones. A Go-only skill
    # that says `standards/architecture.md` means Go's, which a Java primary
    # pushed to `standards/go_architecture.md`.
    $SecFiles = New-Object System.Collections.Generic.List[string]

    # 2a. RULES
    $SecRules = Join-Path $SecSrc "rules"
    if (Test-Path $SecRules) {
        Get-ChildItem $SecRules -Filter "*.md" | ForEach-Object {
            $baseName = $_.Name
            $dst = Join-Path $DstRules $baseName
            if ((Test-Path $dst) -and (Test-SameText $_.FullName $dst)) {
                # Identical shared rule (e.g. investigation_discipline.md) — a second
                # copy would only be loaded into context twice
                Write-Host "  rule identical:  $baseName (kept primary copy)"
            } elseif (Test-Path $dst) {
                $newName = "${Prefix}_${baseName}"
                Copy-Item $_.FullName (Join-Path $DstRules $newName) -Force
                Add-SecondaryFiles (Join-Path $DstRules $newName)
                $RuleRenamesMap[$baseName] = $newName
                Write-Host "  rule conflict:   $baseName -> $newName"
            } else {
                Copy-Item $_.FullName $dst
                Add-SecondaryFiles $dst
                Write-Host "  rule added:      $baseName"
            }
        }
    }

    # 2a'. STANDARDS (on-demand, not auto-loaded) — same conflict logic as rules
    $SecStandards = Join-Path $SecSrc "standards"
    if (Test-Path $SecStandards) {
        if (-not (Test-Path $DstStandards)) {
            New-Item -ItemType Directory -Path $DstStandards | Out-Null
        }
        Get-ChildItem $SecStandards -Filter "*.md" | ForEach-Object {
            $baseName = $_.Name
            $dst = Join-Path $DstStandards $baseName
            if ((Test-Path $dst) -and (Test-SameText $_.FullName $dst)) {
                Write-Host "  std identical:   $baseName (kept primary copy)"
            } elseif (Test-Path $dst) {
                $newName = "${Prefix}_${baseName}"
                Copy-Item $_.FullName (Join-Path $DstStandards $newName) -Force
                Add-SecondaryFiles (Join-Path $DstStandards $newName)
                $StdRenamesMap[$baseName] = $newName
                Write-Host "  std conflict:    $baseName -> $newName"
            } else {
                Copy-Item $_.FullName $dst
                Add-SecondaryFiles $dst
                Write-Host "  std added:       $baseName"
            }
        }
    }

    # 2b. SKILLS — conflict-detection rename + update name: frontmatter
    $SecSkills = Join-Path $SecSrc "skills"
    if (Test-Path $SecSkills) {
        New-Item -ItemType Directory -Force -Path $DstSkills | Out-Null
        Get-ChildItem $SecSkills -Directory | ForEach-Object {
            $skillName = $_.Name
            $dstSkill = Join-Path $DstSkills $skillName
            if ((Test-Path $dstSkill) -and (Test-SameTree $_.FullName $dstSkill)) {
                Write-Host "  skill identical: $skillName (kept primary copy)"
            } elseif (Test-Path $dstSkill) {
                $newName = "${Prefix}-${skillName}"
                $SkillRenamesMap[$skillName] = $newName
                $newSkillDir = Join-Path $DstSkills $newName
                Copy-Item $_.FullName $newSkillDir -Recurse -Force

                # name: follows the folder
                $skillFile = Join-Path $newSkillDir "SKILL.md"
                if (Test-Path $skillFile) {
                    Set-FrontmatterName $skillFile '(?m)^name: [^\r\n]*' ('name: ' + $newName)
                }
                Add-SecondaryFiles $newSkillDir
                Write-Host "  skill conflict:  $skillName -> $newName"
            } else {
                Copy-Item $_.FullName $dstSkill -Recurse -Force
                Add-SecondaryFiles $dstSkill
                Write-Host "  skill added:     $skillName"
            }
        }
    }

    # 2c. TEMPLATES — same conflict-detection logic as rules: document templates
    #     (*.md), config templates (Dockerfile, .golangci.yml, ...) and the
    #     folders below templates\ (Add-SecondaryTemplates)
    if (Test-Path (Join-Path $SecSrc "templates")) {
        Add-SecondaryTemplates ""
    }

    # 2c'. SCRIPTS — those the primary lacks (Node's init-service.sh), and
    #      folders it lacks, whole (.NET's hooks\). The shared ones are the
    #      same in every pack: the primary's copy stays
    $SecScripts = Join-Path $SecSrc "scripts"
    if (Test-Path $SecScripts) {
        $DstScripts = Join-Path $TargetDir "scripts"
        New-Item -ItemType Directory -Force -Path $DstScripts | Out-Null
        Get-ChildItem $SecScripts -Directory -Force | ForEach-Object {
            $dst = Join-Path $DstScripts $_.Name
            if (-not (Test-Path -LiteralPath $dst)) {
                Copy-Item -LiteralPath $_.FullName $dst -Recurse
                Write-Host "  script added:    $($_.Name)/"
            }
        }
        Get-ChildItem $SecScripts -File -Force | ForEach-Object {
            $dst = Join-Path $DstScripts $_.Name
            if (-not (Test-Path -LiteralPath $dst)) {
                Copy-Item -LiteralPath $_.FullName $dst
                Write-Host "  script added:    $($_.Name)"
            } elseif (-not (Test-SameText $_.FullName $dst)) {
                Write-Host "  script kept:     $($_.Name) (the primary's; ${Secondary}'s differs)" -ForegroundColor Yellow
            }
        }
    }

    # 2d. AGENTS — conflict-detection rename + update name: frontmatter
    $SecAgents = Join-Path $SecSrc "agents"
    if (Test-Path $SecAgents) {
        if (-not (Test-Path $DstAgents)) {
            New-Item -ItemType Directory -Path $DstAgents | Out-Null
        }
        Get-ChildItem $SecAgents -Filter "*.md" | ForEach-Object {
            $baseName = $_.Name
            $dst = Join-Path $DstAgents $baseName
            if (Test-Path $dst) {
                $newName = "${Prefix}-${baseName}"
                $newAgentFile = Join-Path $DstAgents $newName
                Copy-Item $_.FullName $newAgentFile -Force

                # Prefix the name: value
                Set-FrontmatterName $newAgentFile '(?m)^name: ([^\r\n]+)' ('name: ' + $Prefix + '-$1')
                Add-SecondaryFiles $newAgentFile

                $AgentRenamesMap[$baseName] = $newName
                Write-Host "  agent conflict:  $baseName -> $newName"
            } else {
                Copy-Item $_.FullName $dst
                Add-SecondaryFiles $dst
                Write-Host "  agent added:     $baseName"
            }
        }
    }

    # 2d'. GIT HOOKS — the runner and the hook files are shared; each language
    #      adds its checks as githooks\lang\<language>.sh
    $SecHooks = Join-Path $SecSrc "githooks"
    if (Test-Path $SecHooks) {
        $DstHooks = Join-Path $TargetDir "githooks"
        if (-not (Test-Path $DstHooks)) {
            Copy-Item $SecHooks $DstHooks -Recurse -Force
            Write-Host "  git hooks added"
        }
        $DstHookLang = Join-Path $DstHooks "lang"
        New-Item -ItemType Directory -Force -Path $DstHookLang | Out-Null
        Get-ChildItem (Join-Path $SecHooks "lang") -Filter "*.sh" -File -ErrorAction SilentlyContinue | ForEach-Object {
            Copy-Item $_.FullName (Join-Path $DstHookLang $_.Name) -Force
            Write-Host "  git hook checks: githooks/lang/$($_.Name)"
        }
    }

    # 2e. coding_standards.md — copy with prefix if differs
    $secCoding = Join-Path $SecSrc "coding_standards.md"
    $primaryCoding = Join-Path $TargetDir "coding_standards.md"
    if ((Test-Path $secCoding) -and (Test-Path $primaryCoding)) {
        Copy-Item $secCoding (Join-Path $TargetDir "coding_standards_${Prefix}.md") -Force
        Add-SecondaryFiles (Join-Path $TargetDir "coding_standards_${Prefix}.md")
        Write-Host "  shared diff:     coding_standards.md -> coding_standards_${Prefix}.md"
    }

    # 2e'. workflow.md and behavioral_patterns.md stay the primary's. The
    #      secondary's comes in beside it, as workflow_dotnet.md, when its
    #      files name a section that only its copy has: the primary's would
    #      leave such a reference nothing to land on. A copy that differs in
    #      wording only (Go's under Java) is not installed twice
    foreach ($doc in @("workflow", "behavioral_patterns")) {
        $secDoc = Join-Path $SecSrc "$doc.md"
        if ((Test-Path -LiteralPath $secDoc) -and (Test-Path -LiteralPath (Join-Path $TargetDir "$doc.md")) -and (Test-NamesOwnSection "$doc.md")) {
            Copy-Item -LiteralPath $secDoc (Join-Path $TargetDir "${doc}_${Prefix}.md") -Force
            Add-SecondaryFiles (Join-Path $TargetDir "${doc}_${Prefix}.md")
            Write-Host "  shared diff:     $doc.md -> ${doc}_${Prefix}.md"
        }
    }

    # 2f. Reference rewriting in every file copied from the secondary pack:
    #     references to secondary files that were renamed point at their new
    #     names. The anchors of setup.sh (build_ref_script there) keep paths
    #     and prose that only look alike:
    #     - a path is rewritten where it starts, or after `.claude/` or `../`:
    #       `rules/x.md`, `.claude/rules/x.md` and `../rules/x.md` yes,
    #       `qa/rules/x.md` no;
    #     - a skill is rewritten as a command, `/qa` at the line start or after
    #       whitespace, a backtick, ( or [, and not followed by a name character
    #       or /; or as a `skills/qa/` path. Never inside `config/security`.
    #     -creplace: case-sensitive, like sed.
    $pathStart = '(?m)(?<=^|[^a-zA-Z0-9_./-]|\.claude/|\.\./)'
    $cmdStart = '(?m)(?<=^|[ \t\n\v\f\r`(\[])'
    $refRewrites = New-Object System.Collections.Generic.List[object]
    foreach ($old in $RuleRenamesMap.Keys) {
        $refRewrites.Add([pscustomobject]@{ Pattern = $pathStart + 'rules/' + [regex]::Escape($old); Replacement = 'rules/' + $RuleRenamesMap[$old] })
    }
    foreach ($old in $StdRenamesMap.Keys) {
        $refRewrites.Add([pscustomobject]@{ Pattern = $pathStart + 'standards/' + [regex]::Escape($old); Replacement = 'standards/' + $StdRenamesMap[$old] })
    }
    foreach ($old in $TplRenamesMap.Keys) {
        $refRewrites.Add([pscustomobject]@{ Pattern = $pathStart + 'templates/' + [regex]::Escape($old); Replacement = 'templates/' + $TplRenamesMap[$old] })
    }
    foreach ($old in $SkillRenamesMap.Keys) {
        $new = $SkillRenamesMap[$old]
        $refRewrites.Add([pscustomobject]@{ Pattern = $cmdStart + '/' + [regex]::Escape($old) + '(?![a-zA-Z0-9_/-])'; Replacement = '/' + $new })
        $refRewrites.Add([pscustomobject]@{ Pattern = $pathStart + 'skills/' + [regex]::Escape($old) + '/'; Replacement = 'skills/' + $new + '/' })
    }
    foreach ($old in $AgentRenamesMap.Keys) {
        $new = $AgentRenamesMap[$old]
        # `agent-name` in backticks, agents/*.md paths
        $refRewrites.Add([pscustomobject]@{ Pattern = '`' + [regex]::Escape(($old -replace '\.md$', '')) + '`'; Replacement = '`' + ($new -replace '\.md$', '') + '`' })
        $refRewrites.Add([pscustomobject]@{ Pattern = $pathStart + 'agents/' + [regex]::Escape($old); Replacement = 'agents/' + $new })
    }
    # coding_standards.md, workflow.md, behavioral_patterns.md: if the
    # secondary's own came in beside the primary's (2e, 2e')
    foreach ($doc in @("coding_standards", "workflow", "behavioral_patterns")) {
        if (Test-Path (Join-Path $TargetDir "${doc}_${Prefix}.md")) {
            $refRewrites.Add([pscustomobject]@{ Pattern = $pathStart + $doc + '\.md'; Replacement = "${doc}_${Prefix}.md" })
        }
    }

    if ($refRewrites.Count -gt 0) {
        foreach ($file in $SecFiles) {
            if (-not (Test-Path -LiteralPath $file)) { continue }
            $text = [System.IO.File]::ReadAllText($file)
            $updated = $text
            foreach ($r in $refRewrites) { $updated = $updated -creplace $r.Pattern, $r.Replacement }
            if ($updated -cne $text) { Write-Utf8NoBom $file $updated }
        }
        Write-Host "  refs updated:    $($SecFiles.Count) $Secondary files scanned"
    }

    # 2g. Append polyglot section to CLAUDE.md. An example names a file only
    #     when the install has it; the auto-detection rows name the
    #     secondary's skills and go through the reference rewrites: /backend
    #     stays /backend when no other language brought a skill of that name
    #     (a .NET primary has none)
    $secCap = $Secondary.Substring(0,1).ToUpper() + $Secondary.Substring(1)
    $claudeMd = Join-Path $TargetDir "CLAUDE.md"
    # The same characters setup.sh writes; [char] keeps this file ASCII
    $dash = [char]0x2014
    $arrow = [char]0x2192
    $exRule = ''; $exStd = ''; $exSkill = ''; $exAgent = ''
    if (Test-Path -LiteralPath (Join-Path $TargetDir "rules\${Prefix}_testing.md")) { $exRule = " (e.g., ``rules/${Prefix}_testing.md``)" }
    if (Test-Path -LiteralPath (Join-Path $TargetDir "standards\${Prefix}_architecture.md")) { $exStd = " (e.g., ``standards/${Prefix}_architecture.md``)" }
    if (Test-Path -LiteralPath (Join-Path $TargetDir "skills\${Prefix}-backend")) { $exSkill = " (e.g., ``/${Prefix}-backend``)" }
    if (Test-Path -LiteralPath (Join-Path $TargetDir "agents\${Prefix}-code-reviewer.md")) { $exAgent = " (e.g., ``agents/${Prefix}-code-reviewer.md``)" }
    # The secondary's workflow.md and behavioral_patterns.md, if they came in (2e')
    $docLines = ''
    foreach ($doc in @("workflow", "behavioral_patterns")) {
        if (Test-Path -LiteralPath (Join-Path $TargetDir "${doc}_${Prefix}.md")) {
            $docLines += "`n- ``${doc}_${Prefix}.md``: the $Secondary version, which $Secondary files point at; read on demand"
        }
    }

    $polyglotSection = @"


---

## Polyglot: $secCap also active

This project has $Secondary rules / skills / agents available alongside the primary stack.

### ${secCap}-specific files

Files whose names clash with another language's got a prefix; the other $Secondary files keep their names.

- Rules with ``${Prefix}_`` prefix${exRule}; their ``paths:`` keep them scoped to $Secondary files
- Standards with ``${Prefix}_`` prefix${exStd}, read on demand
- Skills with ``${Prefix}-`` prefix${exSkill}
- Templates with ``${Prefix}_`` prefix
- Agents with ``${Prefix}-`` prefix${exAgent}${docLines}

### When to use $Secondary skills

- Working in $Secondary source files $arrow use the skills the table below names
- Cross-cutting concerns (docs, infra, security) $dash use the primary language's skills

### Auto-detection for $Secondary files

| Context | Skill |
|---|---|
"@

    Add-Utf8NoBom $claudeMd $polyglotSection

    # Auto-detection rows per language, by the skill names in its pack
    $autoDetect = switch ($Secondary) {
        "golang" {
@'
| `*.go`, `*_test.go`, `go.mod` | `/backend` (Go backend) |
| `*_test.go` | `/qa` |
| Go-specific `Dockerfile` (static binary) | `/devops` |
'@
        }
        "python" {
@'
| `*.py`, `pyproject.toml`, `requirements.txt` | `/backend` (Python backend) |
| `test_*.py`, `*_test.py` | `/qa` |
'@
        }
        "java" {
@'
| `*.java`, `pom.xml`, `build.gradle` | `/backend` (Java backend) |
| `*Test.java`, `*IT.java` | `/qa` |
'@
        }
        "nodejs" {
@'
| `*.ts`, `*.js`, `package.json` | `/backend` (Node.js backend) |
| `*.test.ts`, `*.spec.ts`, `test/**` | `/qa` |
| Node `Dockerfile` (pnpm, `node:` image) | `/devops` |
'@
        }
        "dotnet" {
@'
| `*Controller.cs`, `*Endpoints.cs`, `*Hub.cs` | `/aod-net-controller-author` (ASP.NET Core endpoints) |
| `*Tests.cs`, `tests/**/*.cs` | `/aod-net-test-author` |
| `*DbContext.cs`, `Migrations/**`, entity changes | `/aod-ef-migration-author` |
'@
        }
        default {
@"
| Files specific to $Secondary | ``/${Prefix}-*`` skills |
"@
        }
    }

    Add-Utf8NoBom $claudeMd (Update-SecondaryRefs ($autoDetect -replace "`r`n", "`n"))

    # 2h. The secondary's standards. The primary's CLAUDE.md lists only its
    #     own; these are the rows of the secondary's CLAUDE.md that say when to
    #     read coding_standards.md and each standards\ file, and what a
    #     complexity tier reads up front, rewritten like its files
    #     (standards/go_architecture.md, coding_standards_go.md). The text is
    #     setup.sh's, character for character.
    $secClaude = Join-Path $SecSrc "CLAUDE.md"
    if (Test-Path $secClaude) {
        $secLines = [System.IO.File]::ReadAllLines($secClaude)
        $tierRows = @($secLines | Where-Object { ($_ -cmatch '^\| (simple|standard|advanced) \|') -and $_.Contains('`standards/') })
        $readRows = @($secLines | Where-Object { $_ -cmatch '^\| `(coding_standards|standards/[a-z0-9_]+)\.md` \|' })
        if ($readRows.Count -gt 0) {
            $std = "`n### $secCap standards $dash on demand`n`n"
            if ($tierRows.Count -gt 0) {
                $std += 'Never auto-loaded. For ' + $Secondary + ' code, read what the tier from `context.md` lists in the first table before starting, and the others when the task matches.' + "`n"
                $std += "`n| Tier | Read up front |`n|---|---|`n" + (Update-SecondaryRefs ($tierRows -join "`n")) + "`n"
            } else {
                $std += 'Never auto-loaded. For ' + $Secondary + ' code, read one when the task matches.' + "`n"
            }
            $std += "`n| File | Read when |`n|---|---|`n" + (Update-SecondaryRefs ($readRows -join "`n"))
            Add-Utf8NoBom $claudeMd $std
        }
    }
}

# ============================================================
# Phase 3: Finalization
# ============================================================

# context.md: the project's stays as it is
$contextFile = Join-Path $TargetDir "context.md"
$templateFile = Join-Path $TargetDir "context.template.md"
if (Test-Path $contextFile) {
    Write-Host "Keeping your context.md (not modified)."
} elseif (Test-Path $templateFile) {
    Write-Host "Creating context.md from template..."
    Copy-Item $templateFile $contextFile
}

# The project's own files inside template folders, from the backup
$restored = @()
if ($backupDir) {
    $bRules = Join-Path $backupDir "rules\project"
    if (Test-Path $bRules) {
        $rulesDir = Join-Path $TargetDir "rules"
        New-Item -ItemType Directory -Force -Path $rulesDir | Out-Null
        Copy-Item $bRules (Join-Path $rulesDir "project") -Recurse -Force
        $restored += "rules/project/"
    }
    foreach ($d in @(Get-ChildItem (Join-Path $backupDir "skills") -Directory -Filter "project-*" -ErrorAction SilentlyContinue)) {
        $skillsDir = Join-Path $TargetDir "skills"
        New-Item -ItemType Directory -Force -Path $skillsDir | Out-Null
        Copy-Item $d.FullName (Join-Path $skillsDir $d.Name) -Recurse -Force
        $restored += "skills/$($d.Name)/"
    }
    foreach ($f in @(Get-ChildItem (Join-Path $backupDir "agents") -File -Filter "project-*.md" -ErrorAction SilentlyContinue)) {
        $agentsDir = Join-Path $TargetDir "agents"
        New-Item -ItemType Directory -Force -Path $agentsDir | Out-Null
        Copy-Item $f.FullName (Join-Path $agentsDir $f.Name) -Force
        $restored += "agents/$($f.Name)"
    }
    if ($restored.Count -gt 0) {
        Write-Host "Kept your project files (not modified): $($restored -join ' ')"
    }
}

# Claude Code settings: keep the project's own, otherwise install ours
# (destructive command guard, QA commit gate, git hooks reminder). A kept
# settings.json is never edited.
$settingsFile = Join-Path $TargetDir "settings.json"
$settingsTemplate = Join-Path $TargetDir "scripts\settings.example.json"
$missingHooks = @()
if (Test-Path $settingsFile) {
    Write-Host "Keeping your settings.json (not modified)."
    if (Test-Path $settingsTemplate) {
        if (-not (Select-String -Path $settingsFile -Pattern "destructive-command-guard.sh" -SimpleMatch -Quiet)) { $missingHooks += "PreToolUse: destructive command guard" }
        if (-not (Select-String -Path $settingsFile -Pattern "pre-commit-verify-hook.sh" -SimpleMatch -Quiet)) { $missingHooks += "PreToolUse: QA commit gate" }
        if (-not (Select-String -Path $settingsFile -Pattern "install-git-hooks.sh" -SimpleMatch -Quiet)) { $missingHooks += "SessionStart: git hooks reminder" }
    }
} elseif (Test-Path $settingsTemplate) {
    Write-Host "Creating settings.json (destructive command guard, QA commit gate, git hooks reminder)..."
    Copy-Item $settingsTemplate $settingsFile
}

# Record which template version this .claude/ came from, so the project can
# tell later what it is missing: git log <commit>..origin/main -- <pack dirs>.
# git is called without stderr redirection: under "Stop", PS 5.1 would turn it into an error
$packDirsRel = @($NormalizedLangs | ForEach-Object { "$_/rename_this_folder_to_dot_claude" })
$hasGit = [bool](Get-Command git -ErrorAction SilentlyContinue)
$tplCommit = "unknown (not a git checkout)"; $tplDate = "unknown"; $tplBranch = "unknown"; $tplDirty = "unknown"
$hasHead = $false
if ($hasGit -and (Test-Path (Join-Path $ScriptDir ".git"))) {
    # --verify -q: prints nothing, and no error, while HEAD has no commit yet
    $hasHead = [bool](& git -C $ScriptDir rev-parse --verify -q HEAD)
}
if ($hasHead) {
    $tplCommit = (& git -C $ScriptDir rev-parse --short=12 HEAD)
    $tplDate = (& git -C $ScriptDir log -1 --format=%cs HEAD)
    $tplBranch = (& git -C $ScriptDir rev-parse --abbrev-ref HEAD)
    $tplStatus = (& git -C $ScriptDir status --porcelain -- $packDirsRel)
    if ($tplStatus) { $tplDirty = "yes" } else { $tplDirty = "no" }
}
$versionText = @(
    "# Written by clauderules setup on every install and update - do not edit.",
    "# Commit it with .claude/. What changed since, in a clauderules clone:",
    "#   git log --oneline <commit>..origin/main -- $($packDirsRel -join ' ')",
    "commit: $tplCommit",
    "uncommitted_changes: $tplDirty",
    "commit_date: $tplDate",
    "branch: $tplBranch",
    "installed: $(Get-Date -Format 'yyyy-MM-dd')",
    "languages: $($NormalizedLangs -join ',')"
) -join "`n"
Write-Utf8NoBom (Join-Path $TargetDir "TEMPLATE_VERSION") ($versionText + "`n")
$wasText = ""
if ($prevVersion) { $wasText = ", was $prevVersion" }
Write-Host "Template version: $tplCommit ($tplDate, $tplBranch)$wasText"

# Create docs structure
Write-Host "Creating docs structure..."
$DocsDir = Join-Path $TargetProject "docs"
@("00_adr", "01_change_plans", "02_implementation_logs", "03_testing_guides", "04_quality_audits", "05_bug_reports", "06_test_plans") | ForEach-Object {
    New-Item -ItemType Directory -Force -Path (Join-Path $DocsDir $_) | Out-Null
}
New-Item -ItemType Directory -Force -Path (Join-Path $TargetProject "summaries") | Out-Null

# Git hooks: active in this clone? (core.hooksPath is per clone)
$hooksStep = $null
if ($hasGit -and (Test-Path (Join-Path $TargetProject ".git")) -and (Test-Path (Join-Path $TargetDir "scripts\install-git-hooks.sh"))) {
    $hooksPath = (& git -C $TargetProject config --local --get core.hooksPath)
    if (@(".claude/githooks", "./.claude/githooks", ".claude/githooks/") -notcontains "$hooksPath") {
        $hooksStep = "Activate the git hooks in this clone (every teammate, once), in Git Bash: bash .claude/scripts/install-git-hooks.sh"
    }
}

Write-Host ""
Write-Host "Setup complete!" -ForegroundColor Green
Write-Host ""
Write-Host "Languages active:"
foreach ($lang in $NormalizedLangs) {
    $pfx = $LangPrefix[$lang]
    if (-not $pfx) { $pfx = $lang }
    if ($lang -eq $Primary) {
        Write-Host "  - $lang (primary, no prefix)"
    } else {
        Write-Host "  - $lang (secondary: ${pfx}_ on rules, standards, templates; ${pfx}- on skills, agents)"
    }
}
Write-Host ""
Write-Host "Next steps:"
$step = 1
Write-Host "  $step. Edit $TargetDir\context.md with your project info"; $step++
if ($hooksStep) {
    Write-Host "  $step. $hooksStep"; $step++
}
Write-Host "  $step. Commit .claude\: settings.json gives the whole team the command guard and the QA commit gate, TEMPLATE_VERSION records the base"; $step++
Write-Host "  $step. Run 'claude' in your project directory"
Write-Host ""

# What the update did not carry over: in the backup, not in the new .claude\
if ($backupDir) {
    $lost = @(Get-ChildItem -LiteralPath $backupDir -Recurse -File -Force | ForEach-Object {
        $rel = $_.FullName.Substring($backupDir.Length).TrimStart('\', '/')
        if (-not (Test-Path -LiteralPath (Join-Path $TargetDir $rel))) { $rel -replace '\\', '/' }
    } | Sort-Object)
    if ($lost.Count -gt 0) {
        Write-Host "Not in the new .claude\ ($($lost.Count) files; template files that were removed or renamed, or files you added):" -ForegroundColor Yellow
        $lost | Select-Object -First 20 | ForEach-Object { Write-Host "  $_" }
        if ($lost.Count -gt 20) { Write-Host "  ... and $($lost.Count - 20) more" }
        Write-Host "Yours to keep? Move them to rules/project/, skills/project-*/ or agents/project-*.md: setup keeps those."
    }
    Write-Host "Replaced template files are in $backupDir (compare: git diff --no-index `"$backupDir`" `"$TargetDir`")"
    Write-Host ""
}
if ($tplDirty -eq "yes") {
    Write-Host "Installed from uncommitted changes in clauderules ($tplCommit + local edits)." -ForegroundColor Yellow
    Write-Host "TEMPLATE_VERSION can't point at them; commit them in clauderules and re-run for a reproducible base."
    Write-Host ""
}
if ($missingHooks.Count -gt 0) {
    Write-Host "Your settings.json was kept and does not wire:" -ForegroundColor Yellow
    foreach ($h in $missingHooks) { Write-Host "  - $h" }
    Write-Host "Merge them from $settingsTemplate"
    Write-Host "into $settingsFile to enable them."
    Write-Host ""
}
