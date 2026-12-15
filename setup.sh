#!/bin/bash
# Setup Claude Rules
# Usage: ./setup.sh [--yes] <language[,language2,...]> [target-project]
#
# Examples:
#   ./setup.sh java /path/to/project              # single language
#   ./setup.sh java,golang /path/to/project       # polyglot: Java + Go
#   ./setup.sh go .                               # alias 'go' -> 'golang' ('node' -> 'nodejs', 'net' -> 'dotnet')
#   ./setup.sh --yes java /path/to/project        # update without asking (scripts, CI)
#
# Install and update replace the template's files in <project>/.claude/ and
# never touch the project's own:
#   context.md, settings.json, settings.local.json, githooks.env,
#   rules/project/, skills/project-*/, agents/project-*.md,
#   and any top-level entry of .claude/ the template does not ship
#   (agent-memory/, commands/, worktrees/, ...).
# The replaced template files are copied to a backup folder first (path printed),
# and files that are not in the new .claude/ are listed.
#
# Not installed into projects: the packs' README.md, CHANGELOG.md and docs/.
# They describe the template, not the project.
#
# Multi-language merge logic:
# - First language = primary (full copy of all files)
# - Subsequent languages = overlay
#   - Conflicting rules / standards (same filename) renamed with language prefix:
#       rules/testing.md (Java)  +  rules/testing.md (Go)
#       -> rules/testing.md  +  rules/go_testing.md
#       standards/architecture.md  ->  standards/go_architecture.md (same logic)
#   - Conflicting skills get renamed with language prefix:
#       skills/backend  +  skills/backend  ->  skills/backend  +  skills/go-backend
#   - Skills' `name:` frontmatter is updated to match the new folder name
#   - Language-specific rules/skills (no conflict) copied as-is
#   - Templates file by file, in templates/ and its folders (ci/); a folder
#     the primary lacks comes whole (Node's templates/service-boilerplate/)
#   - Scripts the primary lacks are added (Node's init-service.sh), and so
#     are folders of scripts (.NET's scripts/hooks/); the shared ones are the
#     same in every pack and the primary's copy stays
#   - coding_standards.md comes in as coding_standards_go.md. workflow.md and
#     behavioral_patterns.md stay the primary's; the secondary's comes in
#     beside it (workflow_dotnet.md) when its files name a section only that
#     copy has, as .NET's rules name workflow.md § Routing Tiers
#   - Git hook checks of every language are installed (githooks/lang/)
#   - CLAUDE.md gets a Polyglot section per secondary language: its skills'
#     auto-detection, and its standards - the rows of its own CLAUDE.md on
#     coding_standards.md and standards/, under the names the install gave them
#
# Keep it bash 3.2 compatible (macOS default): no associative arrays, no
# ${var^}, no mapfile.

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

list_languages() {
    for dir in "$SCRIPT_DIR"/*/; do
        if [ -d "${dir}rename_this_folder_to_dot_claude" ]; then
            echo "  - $(basename "$dir")"
        fi
    done
}

usage() {
    echo "Usage: ./setup.sh [--yes] <language[,language2,...]> [target-project]"
    echo ""
    echo "Examples:"
    echo "  ./setup.sh java /path/to/project              # single language"
    echo "  ./setup.sh java,golang /path/to/project       # polyglot: Java + Go"
    echo "  ./setup.sh --yes java /path/to/project        # update without asking"
    echo ""
    echo "Available languages:"
    list_languages
}

# Arguments
ASSUME_YES=0
ARGS=()
for arg in "$@"; do
    case "$arg" in
        -y|--yes) ASSUME_YES=1 ;;
        -h|--help) usage; exit 0 ;;
        -*) echo -e "${RED}Error: unknown option $arg${NC}"; usage; exit 1 ;;
        *) ARGS+=("$arg") ;;
    esac
done
if [ ${#ARGS[@]} -gt 2 ]; then
    echo -e "${RED}Error: too many arguments: ${ARGS[*]}${NC}"
    usage
    exit 1
fi
LANGUAGES_INPUT="${ARGS[0]:-}"
TARGET_PROJECT="${ARGS[1]:-.}"

if [ -z "$LANGUAGES_INPUT" ]; then
    echo -e "${RED}Error: Language required${NC}"
    usage
    exit 1
fi

# Language → abbreviation prefix for conflicts
lang_prefix() {
    case "$1" in
        java) echo "java" ;;
        golang|go) echo "go" ;;
        python) echo "py" ;;
        nodejs|node) echo "node" ;;
        dotnet|net) echo "dotnet" ;;
        *) echo "$1" ;;
    esac
}

# Normalize the aliases: "go" → "golang", "node" → "nodejs", "net" → "dotnet"
normalize_lang() {
    case "$1" in
        go) echo "golang" ;;
        node) echo "nodejs" ;;
        net) echo "dotnet" ;;
        *) echo "$1" ;;
    esac
}

# Parse comma-separated languages
IFS=',' read -ra LANGUAGES <<< "$LANGUAGES_INPUT"

# Normalize all
NORMALIZED_LANGS=()
for lang in "${LANGUAGES[@]}"; do
    lang="${lang// /}"  # strip whitespace
    if [ -n "$lang" ]; then NORMALIZED_LANGS+=("$(normalize_lang "$lang")"); fi
done
if [ ${#NORMALIZED_LANGS[@]} -eq 0 ]; then
    echo -e "${RED}Error: Language required${NC}"
    usage
    exit 1
fi

PRIMARY="${NORMALIZED_LANGS[0]}"
SECONDARIES=()
if [ ${#NORMALIZED_LANGS[@]} -gt 1 ]; then
    SECONDARIES=("${NORMALIZED_LANGS[@]:1}")
fi

# Resolve target: an existing folder, not this repository, .claude not a link
if [ ! -d "$TARGET_PROJECT" ]; then
    echo -e "${RED}Error: target project folder not found: $TARGET_PROJECT${NC}"
    exit 1
fi
TARGET_PROJECT=$(cd "$TARGET_PROJECT" && pwd)
if [ "$TARGET_PROJECT" = "$SCRIPT_DIR" ]; then
    echo -e "${RED}Error: the target is the clauderules repository itself.${NC}"
    echo "Pass the project folder: ./setup.sh $LANGUAGES_INPUT /path/to/project"
    exit 1
fi
TARGET_DIR="$TARGET_PROJECT/.claude"
if [ -L "$TARGET_DIR" ]; then
    echo -e "${RED}Error: $TARGET_DIR is a symbolic link; setup would write into the folder it points to.${NC}"
    echo "Replace the link with a folder, or update the linked folder itself."
    exit 1
elif [ -e "$TARGET_DIR" ] && [ ! -d "$TARGET_DIR" ]; then
    echo -e "${RED}Error: $TARGET_DIR exists and is not a folder.${NC}"
    exit 1
fi

echo -e "${GREEN}Claude Rules Setup${NC}"
echo "=========================================="
echo "Primary language:    $PRIMARY"
if [ ${#SECONDARIES[@]} -gt 0 ]; then
    echo "Secondary languages: ${SECONDARIES[*]}"
fi
echo "Target:              $TARGET_DIR"
echo ""

# Validate all sources exist
for lang in "${NORMALIZED_LANGS[@]}"; do
    src="$SCRIPT_DIR/$lang/rename_this_folder_to_dot_claude"
    if [ ! -d "$src" ]; then
        echo -e "${RED}Error: Source folder not found for '$lang': $src${NC}"
        echo -e "${YELLOW}Available languages:${NC}"
        list_languages
        exit 1
    fi
done

# ============================================================
# What the template owns in .claude/
# ============================================================
# The project's files, never replaced (also when a pack ships one, as python's
# context.md stub)
PROJECT_FILES=" context.md settings.json settings.local.json githooks.env "
# Pack files that describe the template and are not installed into projects
NOT_INSTALLED=" README.md CHANGELOG.md docs TEMPLATE_VERSION "
# Top-level names older template versions installed. The .NET pack's old
# layout also had commands/, hooks/ and .gitignore: names a project may use
# for its own files, so they stay, and its CHANGELOG says to remove them
LEGACY_OWNED=" README.md CHANGELOG.md docs setup-claude.sh TEMPLATE_VERSION CLAUDE_SECTION.md architecture_style.md context.md.backup .agent skills.zip skill_bundles vendor .github .skill-safety-reports settings.local.example.json "

# is_template_owned <top-level name in .claude/>: anything a pack ships, or
# shipped before; every other top-level entry belongs to the project
is_template_owned() {
    local name=$1 pack
    case "$PROJECT_FILES" in *" $name "*) return 1 ;; esac
    case "$LEGACY_OWNED" in *" $name "*) return 0 ;; esac
    case "$name" in coding_standards_*.md|workflow_*.md|behavioral_patterns_*.md) return 0 ;; esac
    for pack in "$SCRIPT_DIR"/*/rename_this_folder_to_dot_claude; do
        [ -e "$pack/$name" ] && return 0
    done
    return 1
}

BACKUP_DIR=""
PREV_VERSION=""
if [ -d "$TARGET_DIR" ]; then
    OWNED=()
    KEPT=()
    for entry in "$TARGET_DIR"/* "$TARGET_DIR"/.[!.]*; do
        [ -e "$entry" ] || [ -L "$entry" ] || continue
        name=$(basename "$entry")
        if is_template_owned "$name"; then
            OWNED+=("$name")
        else
            KEPT+=("$name")
        fi
    done
    # The project's own files inside template folders
    for p in "$TARGET_DIR"/rules/project "$TARGET_DIR"/skills/project-* "$TARGET_DIR"/agents/project-*.md; do
        if [ -e "$p" ]; then KEPT+=("${p#"$TARGET_DIR"/}"); fi
    done

    if [ ${#OWNED[@]} -eq 0 ]; then
        echo ".claude/ exists with the project's files only (${KEPT[*]}): installing next to them."
    else
        echo -e "${YELLOW}.claude/ already has template files: they will be replaced (a backup is kept).${NC}"
        if [ ${#KEPT[@]} -gt 0 ]; then
            echo "Kept as they are: ${KEPT[*]}"
        fi
        echo ""
        if [ "$ASSUME_YES" -eq 1 ]; then
            echo "--yes given: updating."
        else
            if ! read -r -p "Update? (y/N): " REPLY; then
                echo ""
                echo -e "${RED}Aborted: no answer (input is not a terminal). Use --yes to update without asking.${NC}"
                exit 1
            fi
            case "$REPLY" in
                [Yy]|[Yy][Ee][Ss]) ;;
                *) echo "Aborted."; exit 0 ;;
            esac
        fi

        tmp_root="${TMPDIR:-/tmp}"
        BACKUP_DIR=$(mktemp -d "${tmp_root%/}/claude-setup-backup.XXXXXX")
        for name in "${OWNED[@]}"; do
            cp -Rp "$TARGET_DIR/$name" "$BACKUP_DIR/"
        done
        echo "Backup of the replaced template files: $BACKUP_DIR"
        PREV_VERSION=$(sed -n 's/^commit: //p' "$BACKUP_DIR/TEMPLATE_VERSION" 2>/dev/null || true)
        for name in "${OWNED[@]}"; do
            rm -rf "${TARGET_DIR:?}/$name"
        done
    fi
fi

# ============================================================
# Phase 1: Copy PRIMARY language as base
# ============================================================
PRIMARY_SRC="$SCRIPT_DIR/$PRIMARY/rename_this_folder_to_dot_claude"
echo -e "${BLUE}Phase 1: Copying primary language ($PRIMARY)...${NC}"
mkdir -p "$TARGET_DIR"
for entry in "$PRIMARY_SRC"/* "$PRIMARY_SRC"/.[!.]*; do
    [ -e "$entry" ] || continue
    name=$(basename "$entry")
    case "$NOT_INSTALLED$PROJECT_FILES" in *" $name "*) continue ;; esac
    cp -R "$entry" "$TARGET_DIR/$name"
done

# ============================================================
# Phase 2: Overlay SECONDARY languages
# ============================================================

# Rename maps: one "old new" pair per line, filled during each overlay
RULE_RENAMES=""
STD_RENAMES=""
SKILL_RENAMES=""
TPL_RENAMES=""
AGENT_RENAMES=""

# Every file an overlay copies from the secondary pack, one path per line,
# relative to .claude/. References are rewritten in all of them, not only in
# the renamed ones: a Go-only skill that says `standards/architecture.md` means
# Go's, which a Java primary pushed to `standards/go_architecture.md`.
SEC_FILES=""

# track_secondary <path relative to .claude/>: a copied file, or a folder whose
# *.md files are all tracked
track_secondary() {
    local f
    if [ -d "$TARGET_DIR/$1" ]; then
        while IFS= read -r f; do
            if [ -n "$f" ]; then SEC_FILES="${SEC_FILES}${f#"$TARGET_DIR"/}
"; fi
        done <<EOF
$(find "$TARGET_DIR/$1" -type f -name '*.md')
EOF
    else
        case "$1" in *.md) SEC_FILES="${SEC_FILES}$1
" ;; esac
    fi
}

# same_tree <dir> <dir>: the same files, each with the same content
# (same_text). A skill every pack ships (summary, qa-verify, qa-plan-review)
# is already in from the primary: a second copy would be one more command
same_tree() {
    local f
    [ "$(cd "$1" && find . -type f | LC_ALL=C sort)" = "$(cd "$2" && find . -type f | LC_ALL=C sort)" ] || return 1
    while IFS= read -r f; do
        same_text "$1/$f" "$2/$f" || return 1
    done <<EOF
$(cd "$1" && find . -type f)
EOF
}

# set_frontmatter_name <file> <sed substitution>: the substitution, applied to
# the YAML frontmatter only (line 1 to the closing ---); the body can hold
# examples with a `name:` line of their own
set_frontmatter_name() {
    case "$(head -n 1 "$1")" in
        ---*) sed -i.bak -E "1,/^---/$2" "$1"; rm -f "$1.bak" ;;
    esac
}

# same_text <file> <file>: the same content, line endings aside. Packs can be
# checked out with different ones: dotnet/.gitattributes keeps .NET's files LF
# in a Windows clone whose other packs are CRLF, and a shared rule is still one
same_text() {
    cmp -s "$1" "$2" || cmp -s <(tr -d '\r' < "$1") <(tr -d '\r' < "$2")
}

# overlay_templates <folder below templates/, "" for templates/ itself>: the
# secondary's templates there, file by file. A file the primary also has
# stays the primary's when identical, else comes in beside it as
# <prefix>_<name>. A folder the primary also has (ci/) is overlaid the same
# way; one it lacks (service-boilerplate/) is copied whole.
overlay_templates() {
    local sub=$1 src dst tpl name rel
    src="$SEC_SRC/templates${sub:+/$sub}"
    dst="$TARGET_DIR/templates${sub:+/$sub}"
    mkdir -p "$dst"
    for tpl in "$src"/* "$src"/.[!.]*; do
        [ -e "$tpl" ] || continue
        name=$(basename "$tpl")
        rel="${sub:+$sub/}$name"
        if [ -d "$tpl" ]; then
            if [ -d "$dst/$name" ]; then
                overlay_templates "$rel"
            else
                cp -R "$tpl" "$dst/$name"
                track_secondary "templates/$rel"
                echo "  tmpl added:      $rel/"
            fi
        elif [ -f "$dst/$name" ] && same_text "$tpl" "$dst/$name"; then
            echo "  tmpl identical:  $rel (kept primary copy)"
        elif [ -f "$dst/$name" ]; then
            cp "$tpl" "$dst/${PREFIX}_$name"
            track_secondary "templates/${sub:+$sub/}${PREFIX}_$name"
            TPL_RENAMES="${TPL_RENAMES}$rel ${sub:+$sub/}${PREFIX}_$name
"
            echo "  tmpl conflict:   $rel -> ${sub:+$sub/}${PREFIX}_$name"
        else
            cp "$tpl" "$dst/$name"
            track_secondary "templates/$rel"
            echo "  tmpl added:      $rel"
        fi
    done
}

# The reference rewrites of one overlay, as a single sed program (ERE): in the
# secondary files, references to secondary files that were renamed point at
# their new names. One sed run per file: a run per rename and file takes
# minutes on Windows. Anchors keep paths and prose that only look alike:
# - a path is rewritten where it starts, or after `.claude/` or `../`:
#   `rules/x.md`, `.claude/rules/x.md` and `../rules/x.md` (a link from
#   rules/) yes, `qa/rules/x.md` (the clauderules qa pack) no. A link with no
#   folder, `x.md` from rules/, is not rewritten: packs name the folder;
# - a skill is rewritten as a command, `/qa` at the line start or after a
#   space, a backtick, ( or [, and not followed by a name character or /; or as
#   a `skills/qa/` path. Never inside a path such as `config/security`.
REF_SED=""
PATH_START='(^|[^a-zA-Z0-9_./-]|\.claude/|\.\./)'

build_ref_script() {
    local old new doc
    : > "$REF_SED"

    # Rule, standards and template paths (dots escaped)
    while read -r old new; do
        [ -n "$old" ] || continue
        printf '%s\n' "s#${PATH_START}rules/${old//./\\.}#\1rules/${new}#g" >> "$REF_SED"
    done <<EOF
$RULE_RENAMES
EOF
    while read -r old new; do
        [ -n "$old" ] || continue
        printf '%s\n' "s#${PATH_START}standards/${old//./\\.}#\1standards/${new}#g" >> "$REF_SED"
    done <<EOF
$STD_RENAMES
EOF
    while read -r old new; do
        [ -n "$old" ] || continue
        printf '%s\n' "s#${PATH_START}templates/${old//./\\.}#\1templates/${new}#g" >> "$REF_SED"
    done <<EOF
$TPL_RENAMES
EOF

    # Skills: `/qa` as a command (the line twice: of two mentions that share
    # one delimiter, one pass rewrites only the first), `skills/qa/` as a path
    while read -r old new; do
        [ -n "$old" ] || continue
        printf '%s\n' \
            "s#(^|[[:space:]\`([])/${old}([^a-zA-Z0-9_/-]|\$)#\1/${new}\2#g" \
            "s#(^|[[:space:]\`([])/${old}([^a-zA-Z0-9_/-]|\$)#\1/${new}\2#g" \
            "s#${PATH_START}skills/${old}/#\1skills/${new}/#g" >> "$REF_SED"
    done <<EOF
$SKILL_RENAMES
EOF

    # Agents: `agent-name` in backticks, agents/*.md paths
    while read -r old new; do
        [ -n "$old" ] || continue
        printf '%s\n' \
            "s#\`${old%.md}\`#\`${new%.md}\`#g" \
            "s#${PATH_START}agents/${old//./\\.}#\1agents/${new}#g" >> "$REF_SED"
    done <<EOF
$AGENT_RENAMES
EOF

    # coding_standards.md, workflow.md, behavioral_patterns.md: if the
    # secondary's own came in beside the primary's (2e, 2e')
    for doc in coding_standards workflow behavioral_patterns; do
        if [ -f "$TARGET_DIR/${doc}_${PREFIX}.md" ]; then
            printf '%s\n' "s#${PATH_START}${doc}\.md#\1${doc}_${PREFIX}.md#g" >> "$REF_SED"
        fi
    done
}

rewrite_refs_in_file() {
    [ -f "$1" ] || return 0
    [ -s "$REF_SED" ] || return 0
    sed -i.bak -E -f "$REF_SED" "$1"
    rm -f "$1.bak"
}

# headings <file>: its ## to #### headings, one per line
headings() {
    tr -d '\r' < "$1" | sed -n -E '/^#{2,4} /{s/^#{2,4} +//;s/[[:space:]]+$//;p;}'
}

# names_own_section <doc>: a file the secondary brought names, next to <doc>,
# a section of the secondary's copy that the primary's copy lacks: a .NET
# rule's `workflow.md` § Routing Tiers, under a Java primary
names_own_section() {
    local doc=$1 f h lines sect files=()
    while IFS= read -r f; do
        if [ -n "$f" ]; then files+=("$f"); fi
    done <<EOF
$SEC_FILES
EOF
    [ ${#files[@]} -gt 0 ] || return 1
    lines=$(cd "$TARGET_DIR" && grep -hE "${PATH_START}${doc//./\\.}" "${files[@]}" 2>/dev/null | tr -d '\r') || true
    [ -n "$lines" ] || return 1
    sect=$(printf '\302\247')
    while IFS= read -r h; do
        [ -n "$h" ] || continue
        case "$lines" in *"$sect $h"*|*"$sect$h"*) return 0 ;; esac
    done <<EOF
$(grep -vxF -f <(headings "$TARGET_DIR/$doc") <(headings "$SEC_SRC/$doc") || true)
EOF
    return 1
}

for SECONDARY in ${SECONDARIES[@]+"${SECONDARIES[@]}"}; do
    SEC_SRC="$SCRIPT_DIR/$SECONDARY/rename_this_folder_to_dot_claude"
    PREFIX=$(lang_prefix "$SECONDARY")
    SECONDARY_TITLE=$(echo "$SECONDARY" | awk '{ print toupper(substr($0, 1, 1)) substr($0, 2) }')

    echo -e "${BLUE}Phase 2: Overlaying secondary language ($SECONDARY, prefix: $PREFIX)...${NC}"

    RULE_RENAMES=""
    STD_RENAMES=""
    SKILL_RENAMES=""
    TPL_RENAMES=""
    AGENT_RENAMES=""
    SEC_FILES=""

    # 2a. RULES — conflict-detection rename
    if [ -d "$SEC_SRC/rules" ]; then
        for rule in "$SEC_SRC/rules"/*.md; do
            [ -e "$rule" ] || continue
            BASENAME=$(basename "$rule")
            if [ -f "$TARGET_DIR/rules/$BASENAME" ] && same_text "$rule" "$TARGET_DIR/rules/$BASENAME"; then
                # Identical shared rule (e.g. investigation_discipline.md) — a second
                # copy would only be loaded into context twice
                echo "  rule identical:  ${BASENAME} (kept primary copy)"
            elif [ -f "$TARGET_DIR/rules/$BASENAME" ]; then
                NEW_NAME="${PREFIX}_${BASENAME}"
                cp "$rule" "$TARGET_DIR/rules/$NEW_NAME"
                track_secondary "rules/$NEW_NAME"
                RULE_RENAMES="${RULE_RENAMES}${BASENAME} ${NEW_NAME}
"
                echo "  rule conflict:   ${BASENAME} -> ${NEW_NAME}"
            else
                cp "$rule" "$TARGET_DIR/rules/$BASENAME"
                track_secondary "rules/$BASENAME"
                echo "  rule added:      ${BASENAME}"
            fi
        done
    fi

    # 2a'. STANDARDS (on-demand, not auto-loaded) — same conflict logic as rules
    if [ -d "$SEC_SRC/standards" ]; then
        mkdir -p "$TARGET_DIR/standards"
        for std in "$SEC_SRC/standards"/*.md; do
            [ -e "$std" ] || continue
            BASENAME=$(basename "$std")
            if [ -f "$TARGET_DIR/standards/$BASENAME" ] && same_text "$std" "$TARGET_DIR/standards/$BASENAME"; then
                echo "  std identical:   ${BASENAME} (kept primary copy)"
            elif [ -f "$TARGET_DIR/standards/$BASENAME" ]; then
                NEW_NAME="${PREFIX}_${BASENAME}"
                cp "$std" "$TARGET_DIR/standards/$NEW_NAME"
                track_secondary "standards/$NEW_NAME"
                STD_RENAMES="${STD_RENAMES}${BASENAME} ${NEW_NAME}
"
                echo "  std conflict:    ${BASENAME} -> ${NEW_NAME}"
            else
                cp "$std" "$TARGET_DIR/standards/$BASENAME"
                track_secondary "standards/$BASENAME"
                echo "  std added:       ${BASENAME}"
            fi
        done
    fi

    # 2b. SKILLS — conflict-detection rename + update name: frontmatter
    if [ -d "$SEC_SRC/skills" ]; then
        mkdir -p "$TARGET_DIR/skills"
        for skill_dir in "$SEC_SRC/skills"/*/; do
            [ -d "$skill_dir" ] || continue
            SKILL_NAME=$(basename "$skill_dir")
            if [ -d "$TARGET_DIR/skills/$SKILL_NAME" ] && same_tree "$skill_dir" "$TARGET_DIR/skills/$SKILL_NAME"; then
                echo "  skill identical: ${SKILL_NAME} (kept primary copy)"
            elif [ -d "$TARGET_DIR/skills/$SKILL_NAME" ]; then
                NEW_NAME="${PREFIX}-${SKILL_NAME}"
                SKILL_RENAMES="${SKILL_RENAMES}${SKILL_NAME} ${NEW_NAME}
"
                cp -R "$skill_dir" "$TARGET_DIR/skills/$NEW_NAME"
                # name: follows the folder
                if [ -f "$TARGET_DIR/skills/$NEW_NAME/SKILL.md" ]; then
                    set_frontmatter_name "$TARGET_DIR/skills/$NEW_NAME/SKILL.md" "s/^name: .*/name: $NEW_NAME/"
                fi
                track_secondary "skills/$NEW_NAME"
                echo "  skill conflict:  ${SKILL_NAME} -> ${NEW_NAME}"
            else
                cp -R "$skill_dir" "$TARGET_DIR/skills/$SKILL_NAME"
                track_secondary "skills/$SKILL_NAME"
                echo "  skill added:     ${SKILL_NAME}"
            fi
        done
    fi

    # 2c. TEMPLATES — conflict-detection rename (same logic as rules): document
    #     templates (*.md), config templates (Dockerfile, .golangci.yml, ...)
    #     and the folders below templates/ (overlay_templates)
    if [ -d "$SEC_SRC/templates" ]; then
        overlay_templates ""
    fi

    # 2c'. SCRIPTS — those the primary lacks (Node's init-service.sh), and
    #      folders it lacks, whole (.NET's hooks/). The shared ones are the
    #      same in every pack: the primary's copy stays
    if [ -d "$SEC_SRC/scripts" ]; then
        mkdir -p "$TARGET_DIR/scripts"
        for script in "$SEC_SRC/scripts"/* "$SEC_SRC/scripts"/.[!.]*; do
            BASENAME=$(basename "$script")
            if [ -d "$script" ]; then
                if [ ! -e "$TARGET_DIR/scripts/$BASENAME" ]; then
                    cp -R "$script" "$TARGET_DIR/scripts/$BASENAME"
                    echo "  script added:    ${BASENAME}/"
                fi
                continue
            fi
            [ -f "$script" ] || continue
            if [ ! -e "$TARGET_DIR/scripts/$BASENAME" ]; then
                cp "$script" "$TARGET_DIR/scripts/$BASENAME"
                echo "  script added:    ${BASENAME}"
            elif ! same_text "$script" "$TARGET_DIR/scripts/$BASENAME"; then
                echo -e "  ${YELLOW}script kept:     ${BASENAME} (the primary's; ${SECONDARY}'s differs)${NC}"
            fi
        done
    fi

    # 2d. AGENTS — conflict-detection rename + update name: frontmatter
    if [ -d "$SEC_SRC/agents" ]; then
        mkdir -p "$TARGET_DIR/agents"
        for agent in "$SEC_SRC/agents"/*.md; do
            [ -e "$agent" ] || continue
            BASENAME=$(basename "$agent")
            if [ -f "$TARGET_DIR/agents/$BASENAME" ]; then
                NEW_NAME="${PREFIX}-${BASENAME}"
                cp "$agent" "$TARGET_DIR/agents/$NEW_NAME"
                # Prefix the name: value
                set_frontmatter_name "$TARGET_DIR/agents/$NEW_NAME" "s/^name: (.+)\$/name: ${PREFIX}-\\1/"
                track_secondary "agents/$NEW_NAME"
                AGENT_RENAMES="${AGENT_RENAMES}${BASENAME} ${NEW_NAME}
"
                echo "  agent conflict:  ${BASENAME} -> ${NEW_NAME}"
            else
                cp "$agent" "$TARGET_DIR/agents/$BASENAME"
                track_secondary "agents/$BASENAME"
                echo "  agent added:     ${BASENAME}"
            fi
        done
    fi

    # 2d'. GIT HOOKS — the runner and the hook files are shared; each language
    #      adds its checks as githooks/lang/<language>.sh
    if [ -d "$SEC_SRC/githooks" ]; then
        if [ ! -d "$TARGET_DIR/githooks" ]; then
            cp -R "$SEC_SRC/githooks" "$TARGET_DIR/githooks"
            echo "  git hooks added"
        fi
        mkdir -p "$TARGET_DIR/githooks/lang"
        for hook_lang in "$SEC_SRC/githooks/lang"/*.sh; do
            [ -f "$hook_lang" ] || continue
            cp "$hook_lang" "$TARGET_DIR/githooks/lang/"
            echo "  git hook checks: githooks/lang/$(basename "$hook_lang")"
        done
    fi

    # 2e. Language-specific coding_standards — copy with prefix if differs
    if [ -f "$SEC_SRC/coding_standards.md" ] && [ -f "$TARGET_DIR/coding_standards.md" ]; then
        cp "$SEC_SRC/coding_standards.md" "$TARGET_DIR/coding_standards_${PREFIX}.md"
        track_secondary "coding_standards_${PREFIX}.md"
        echo "  shared diff:     coding_standards.md -> coding_standards_${PREFIX}.md"
    fi

    # 2e'. workflow.md and behavioral_patterns.md stay the primary's. The
    #      secondary's comes in beside it, as workflow_dotnet.md, when its
    #      files name a section that only its copy has: the primary's would
    #      leave such a reference nothing to land on. A copy that differs in
    #      wording only (Go's under Java) is not installed twice
    for doc in workflow behavioral_patterns; do
        if [ -f "$SEC_SRC/$doc.md" ] && [ -f "$TARGET_DIR/$doc.md" ] && names_own_section "$doc.md"; then
            cp "$SEC_SRC/$doc.md" "$TARGET_DIR/${doc}_${PREFIX}.md"
            track_secondary "${doc}_${PREFIX}.md"
            echo "  shared diff:     $doc.md -> ${doc}_${PREFIX}.md"
        fi
    done

    # 2f. Reference rewriting in every file copied from the secondary pack
    REF_SED=$(mktemp "${TMPDIR:-/tmp}/claude-setup-refs.XXXXXX")
    build_ref_script
    if [ -s "$REF_SED" ]; then
        scanned=0
        while IFS= read -r f; do
            [ -n "$f" ] || continue
            rewrite_refs_in_file "$TARGET_DIR/$f"
            scanned=$((scanned + 1))
        done <<EOF
$SEC_FILES
EOF
        echo "  refs updated:    $scanned $SECONDARY files scanned"
    fi

    # 2g. Append a section to CLAUDE.md announcing the secondary language is
    #     also active. An example names a file only when the install has it;
    #     the auto-detection rows name the secondary's skills and go through
    #     the reference rewrites: /backend stays /backend when no other
    #     language brought a skill of that name (a .NET primary has none)
    EX_RULE=""; EX_STD=""; EX_SKILL=""; EX_AGENT=""
    [ ! -f "$TARGET_DIR/rules/${PREFIX}_testing.md" ] || EX_RULE=" (e.g., \`rules/${PREFIX}_testing.md\`)"
    [ ! -f "$TARGET_DIR/standards/${PREFIX}_architecture.md" ] || EX_STD=" (e.g., \`standards/${PREFIX}_architecture.md\`)"
    [ ! -d "$TARGET_DIR/skills/${PREFIX}-backend" ] || EX_SKILL=" (e.g., \`/${PREFIX}-backend\`)"
    [ ! -f "$TARGET_DIR/agents/${PREFIX}-code-reviewer.md" ] || EX_AGENT=" (e.g., \`agents/${PREFIX}-code-reviewer.md\`)"
    # The secondary's workflow.md and behavioral_patterns.md, if they came in (2e')
    DOC_LINES=""
    for doc in workflow behavioral_patterns; do
        [ ! -f "$TARGET_DIR/${doc}_${PREFIX}.md" ] || DOC_LINES="${DOC_LINES}
- \`${doc}_${PREFIX}.md\`: the $SECONDARY version, which $SECONDARY files point at; read on demand"
    done
    cat >> "$TARGET_DIR/CLAUDE.md" <<EOF


---

## Polyglot: ${SECONDARY_TITLE} also active

This project has $SECONDARY rules / skills / agents available alongside the primary stack.

### ${SECONDARY_TITLE}-specific files

Files whose names clash with another language's got a prefix; the other $SECONDARY files keep their names.

- Rules with \`${PREFIX}_\` prefix${EX_RULE}; their \`paths:\` keep them scoped to $SECONDARY files
- Standards with \`${PREFIX}_\` prefix${EX_STD}, read on demand
- Skills with \`${PREFIX}-\` prefix${EX_SKILL}
- Templates with \`${PREFIX}_\` prefix
- Agents with \`${PREFIX}-\` prefix${EX_AGENT}${DOC_LINES}

### When to use $SECONDARY skills

- Working in $SECONDARY source files → use the skills the table below names
- Cross-cutting concerns (docs, infra, security) — use the primary language's skills

### Auto-detection for $SECONDARY files

| Context | Skill |
|---|---|
EOF

    # Auto-detection rows per language, by the skill names in its pack
    case "$SECONDARY" in
        golang) AUTO_ROWS='| `*.go`, `*_test.go`, `go.mod` | `/backend` (Go backend) |
| `*_test.go` | `/qa` |
| Go-specific `Dockerfile` (static binary) | `/devops` |' ;;
        python) AUTO_ROWS='| `*.py`, `pyproject.toml`, `requirements.txt` | `/backend` (Python backend) |
| `test_*.py`, `*_test.py` | `/qa` |' ;;
        java) AUTO_ROWS='| `*.java`, `pom.xml`, `build.gradle` | `/backend` (Java backend) |
| `*Test.java`, `*IT.java` | `/qa` |' ;;
        nodejs) AUTO_ROWS='| `*.ts`, `*.js`, `package.json` | `/backend` (Node.js backend) |
| `*.test.ts`, `*.spec.ts`, `test/**` | `/qa` |
| Node `Dockerfile` (pnpm, `node:` image) | `/devops` |' ;;
        dotnet) AUTO_ROWS='| `*Controller.cs`, `*Endpoints.cs`, `*Hub.cs` | `/aod-net-controller-author` (ASP.NET Core endpoints) |
| `*Tests.cs`, `tests/**/*.cs` | `/aod-net-test-author` |
| `*DbContext.cs`, `Migrations/**`, entity changes | `/aod-ef-migration-author` |' ;;
        *) AUTO_ROWS="| Files specific to $SECONDARY | \`/${PREFIX}-*\` skills |" ;;
    esac
    if [ -s "$REF_SED" ]; then
        AUTO_ROWS=$(printf '%s\n' "$AUTO_ROWS" | sed -E -f "$REF_SED")
    fi
    printf '%s\n' "$AUTO_ROWS" >> "$TARGET_DIR/CLAUDE.md"

    # 2h. The secondary's standards. The primary's CLAUDE.md lists only its
    #     own; these are the rows of the secondary's CLAUDE.md that say when to
    #     read coding_standards.md and each standards/ file, and what a
    #     complexity tier reads up front, rewritten like its files
    #     (standards/go_architecture.md, coding_standards_go.md)
    if [ -f "$SEC_SRC/CLAUDE.md" ]; then
        TIER_ROWS=$(tr -d '\r' < "$SEC_SRC/CLAUDE.md" | grep -E '^[|] (simple|standard|advanced) [|]' | grep -F '`standards/' || true)
        READ_ROWS=$(tr -d '\r' < "$SEC_SRC/CLAUDE.md" | grep -E '^[|] `(coding_standards|standards/[a-z0-9_]+)[.]md` [|]' || true)
        if [ -n "$READ_ROWS" ]; then
            if [ -s "$REF_SED" ]; then
                [ -z "$TIER_ROWS" ] || TIER_ROWS=$(printf '%s\n' "$TIER_ROWS" | sed -E -f "$REF_SED")
                READ_ROWS=$(printf '%s\n' "$READ_ROWS" | sed -E -f "$REF_SED")
            fi
            {
                printf '\n### %s standards — on demand\n\n' "$SECONDARY_TITLE"
                if [ -n "$TIER_ROWS" ]; then
                    printf 'Never auto-loaded. For %s code, read what the tier from `context.md` lists in the first table before starting, and the others when the task matches.\n' "$SECONDARY"
                    printf '\n| Tier | Read up front |\n|---|---|\n%s\n' "$TIER_ROWS"
                else
                    printf 'Never auto-loaded. For %s code, read one when the task matches.\n' "$SECONDARY"
                fi
                printf '\n| File | Read when |\n|---|---|\n%s\n' "$READ_ROWS"
            } >> "$TARGET_DIR/CLAUDE.md"
        fi
    fi
    rm -f "$REF_SED"
done

# ============================================================
# Phase 3: Finalization
# ============================================================

# context.md: the project's stays as it is
if [ -f "$TARGET_DIR/context.md" ]; then
    echo "Keeping your context.md (not modified)."
elif [ -f "$TARGET_DIR/context.template.md" ]; then
    echo "Creating context.md from template..."
    cp "$TARGET_DIR/context.template.md" "$TARGET_DIR/context.md"
fi

# The project's own files inside template folders, from the backup
RESTORED=()
if [ -n "$BACKUP_DIR" ]; then
    if [ -d "$BACKUP_DIR/rules/project" ]; then
        mkdir -p "$TARGET_DIR/rules"
        cp -Rp "$BACKUP_DIR/rules/project" "$TARGET_DIR/rules/project"
        RESTORED+=("rules/project/")
    fi
    for d in "$BACKUP_DIR"/skills/project-*; do
        [ -d "$d" ] || continue
        mkdir -p "$TARGET_DIR/skills"
        cp -Rp "$d" "$TARGET_DIR/skills/$(basename "$d")"
        RESTORED+=("skills/$(basename "$d")/")
    done
    for f in "$BACKUP_DIR"/agents/project-*.md; do
        [ -f "$f" ] || continue
        mkdir -p "$TARGET_DIR/agents"
        cp -p "$f" "$TARGET_DIR/agents/"
        RESTORED+=("agents/$(basename "$f")")
    done
    if [ ${#RESTORED[@]} -gt 0 ]; then
        echo "Kept your project files (not modified): ${RESTORED[*]}"
    fi
fi

# Claude Code settings: keep the project's own, otherwise install ours
# (destructive command guard, QA commit gate, git hooks reminder). A kept
# settings.json is never edited.
SETTINGS_TEMPLATE="$TARGET_DIR/scripts/settings.example.json"
MISSING_HOOKS=()
if [ -f "$TARGET_DIR/settings.json" ]; then
    echo "Keeping your settings.json (not modified)."
    if [ -f "$SETTINGS_TEMPLATE" ]; then
        grep -q "destructive-command-guard.sh" "$TARGET_DIR/settings.json" || MISSING_HOOKS+=("PreToolUse: destructive command guard")
        grep -q "pre-commit-verify-hook.sh" "$TARGET_DIR/settings.json" || MISSING_HOOKS+=("PreToolUse: QA commit gate")
        grep -q "install-git-hooks.sh" "$TARGET_DIR/settings.json" || MISSING_HOOKS+=("SessionStart: git hooks reminder")
    fi
elif [ -f "$SETTINGS_TEMPLATE" ]; then
    echo "Creating settings.json (destructive command guard, QA commit gate, git hooks reminder)..."
    cp "$SETTINGS_TEMPLATE" "$TARGET_DIR/settings.json"
fi

# Record which template version this .claude/ came from, so the project can
# tell later what it is missing: git log <commit>..origin/main -- <pack dirs>
PACK_DIRS=()
for lang in "${NORMALIZED_LANGS[@]}"; do PACK_DIRS+=("$lang/rename_this_folder_to_dot_claude"); done
TPL_COMMIT="unknown (not a git checkout)"; TPL_DATE=unknown; TPL_BRANCH=unknown; TPL_DIRTY=unknown
if git -C "$SCRIPT_DIR" rev-parse --verify -q HEAD >/dev/null 2>&1; then
    TPL_COMMIT=$(git -C "$SCRIPT_DIR" rev-parse --short=12 HEAD)
    TPL_DATE=$(git -C "$SCRIPT_DIR" log -1 --format=%cs HEAD)
    TPL_BRANCH=$(git -C "$SCRIPT_DIR" rev-parse --abbrev-ref HEAD)
    if [ -n "$(git -C "$SCRIPT_DIR" status --porcelain -- "${PACK_DIRS[@]}" 2>/dev/null)" ]; then
        TPL_DIRTY=yes
    else
        TPL_DIRTY=no
    fi
fi
cat > "$TARGET_DIR/TEMPLATE_VERSION" <<EOF
# Written by clauderules setup on every install and update - do not edit.
# Commit it with .claude/. What changed since, in a clauderules clone:
#   git log --oneline <commit>..origin/main -- ${PACK_DIRS[*]}
commit: $TPL_COMMIT
uncommitted_changes: $TPL_DIRTY
commit_date: $TPL_DATE
branch: $TPL_BRANCH
installed: $(date +%Y-%m-%d)
languages: $(IFS=,; echo "${NORMALIZED_LANGS[*]}")
EOF
echo "Template version: $TPL_COMMIT ($TPL_DATE, $TPL_BRANCH)${PREV_VERSION:+, was $PREV_VERSION}"

# Make scripts and git hooks executable (git ignores a hook without the bit)
chmod +x "$TARGET_DIR"/scripts/*.sh "$TARGET_DIR"/githooks/pre-commit "$TARGET_DIR"/githooks/pre-push 2>/dev/null || true

# Create docs structure
echo "Creating docs structure..."
mkdir -p "$TARGET_PROJECT/docs/00_adr"
mkdir -p "$TARGET_PROJECT/docs/01_change_plans"
mkdir -p "$TARGET_PROJECT/docs/02_implementation_logs"
mkdir -p "$TARGET_PROJECT/docs/03_testing_guides"
mkdir -p "$TARGET_PROJECT/docs/04_quality_audits"
mkdir -p "$TARGET_PROJECT/docs/05_bug_reports"
mkdir -p "$TARGET_PROJECT/docs/06_test_plans"
mkdir -p "$TARGET_PROJECT/summaries"

# Git hooks: active in this clone? (core.hooksPath is per clone)
HOOKS_STEP=""
if [ -f "$TARGET_DIR/scripts/install-git-hooks.sh" ] && [ -e "$TARGET_PROJECT/.git" ]; then
    if ! (cd "$TARGET_PROJECT" && bash .claude/scripts/install-git-hooks.sh --check >/dev/null 2>&1); then
        HOOKS_STEP="Activate the git hooks in this clone (every teammate, once): bash .claude/scripts/install-git-hooks.sh"
    fi
fi

echo ""
echo -e "${GREEN}Setup complete!${NC}"
echo ""
echo "Languages active:"
for lang in "${NORMALIZED_LANGS[@]}"; do
    if [ "$lang" = "$PRIMARY" ]; then
        echo "  • $lang (primary, no prefix)"
    else
        p=$(lang_prefix "$lang")
        echo "  • $lang (secondary: ${p}_ on rules, standards, templates; ${p}- on skills, agents)"
    fi
done
echo ""
echo "Next steps:"
step=1
echo "  $step. Edit $TARGET_DIR/context.md with your project info"; step=$((step + 1))
if [ -n "$HOOKS_STEP" ]; then
    echo "  $step. $HOOKS_STEP"; step=$((step + 1))
fi
echo "  $step. Commit .claude/: settings.json gives the whole team the command guard and the QA commit gate, TEMPLATE_VERSION records the base"; step=$((step + 1))
echo "  $step. Run 'claude' in your project directory"
echo ""

# What the update did not carry over: in the backup, not in the new .claude/
if [ -n "$BACKUP_DIR" ]; then
    LOST=$(cd "$BACKUP_DIR" && find . -type f | sed 's|^\./||' | sort | while IFS= read -r f; do
        [ -e "$TARGET_DIR/$f" ] || echo "$f"
    done)
    if [ -n "$LOST" ]; then
        LOST_COUNT=$(printf '%s\n' "$LOST" | wc -l | tr -d ' ')
        echo -e "${YELLOW}Not in the new .claude/ ($LOST_COUNT files; template files that were removed or renamed, or files you added):${NC}"
        printf '%s\n' "$LOST" | head -n 20 | sed 's/^/  /'
        if [ "$LOST_COUNT" -gt 20 ]; then echo "  ... and $((LOST_COUNT - 20)) more"; fi
        echo "Yours to keep? Move them to rules/project/, skills/project-*/ or agents/project-*.md: setup keeps those."
    fi
    echo "Replaced template files are in $BACKUP_DIR (compare: diff -r \"$BACKUP_DIR\" \"$TARGET_DIR\")"
    echo ""
fi
if [ "$TPL_DIRTY" = "yes" ]; then
    echo -e "${YELLOW}Installed from uncommitted changes in clauderules ($TPL_COMMIT + local edits).${NC}"
    echo "TEMPLATE_VERSION can't point at them; commit them in clauderules and re-run for a reproducible base."
    echo ""
fi
if [ ${#MISSING_HOOKS[@]} -gt 0 ]; then
    echo -e "${YELLOW}Your settings.json was kept and does not wire:${NC}"
    for h in "${MISSING_HOOKS[@]}"; do echo "  - $h"; done
    echo "Merge them from $SETTINGS_TEMPLATE"
    echo "into $TARGET_DIR/settings.json to enable them."
    echo ""
fi
