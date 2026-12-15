# clauderules

Centralized, version-controlled standards for AI-assisted development with [Claude Code](https://claude.ai/code). Provides consistent coding standards, architectural rules, behavioral patterns, and role-based skills across all your projects.

## Why This Exists

When using Claude Code across multiple projects, you need consistent standards. Without them, each project gets different advice, different patterns, and different quality levels. **clauderules** solves this by providing a single source of truth that you distribute to every project.

**What you get:**
- Consistent code style and architecture across all projects
- Role-based AI personas (backend, QA, security, devops, etc.) that auto-activate based on context
- Behavioral guardrails: assumption surfacing, push-back on bad ideas, scope discipline, evidence before "done"
- Structured workflows for change management and documentation
- Claude Code hooks: a destructive command guard and a QA commit gate
- Git hooks (format check, unit tests) and a CI template
- One-command setup and updates (`setup.sh` / `setup.ps1`)

## Repository Structure

```
clauderules/
├── README.md              # You are here
├── setup.sh               # Linux/macOS setup script
├── setup.ps1              # Windows PowerShell setup script
├── .gitattributes         # LF for shell scripts and git hooks, CRLF for .ps1/.bat
└── java/                  # Java/Spring Boot standards
    ├── README.md          # Java-specific setup guide
    └── rename_this_folder_to_dot_claude/
        ├── CLAUDE.md              # Entry point for Claude Code (a router: says what to read when)
        ├── behavioral_patterns.md # AI behavior rules
        ├── coding_standards.md    # Code style guide
        ├── workflow.md            # Change process & commit format
        ├── context.template.md    # Project context template
        ├── CHANGELOG.md           # Version history (not installed)
        ├── README.md              # Detailed documentation (not installed)
        ├── rules/                 # Path-scoped rules, auto-loaded by Claude Code
        ├── standards/             # Reference standards, read on demand
        ├── skills/                # Role-based AI personas (slash commands)
        ├── agents/                # Subagents for isolated review and batch work
        ├── templates/             # Change plan, QA artefacts, commit summary; ci/ for GitHub Actions
        ├── githooks/              # Git hooks: pre-commit / pre-push checks
        ├── scripts/               # Helper tools, Claude Code hooks, git hooks installer
        └── .gitattributes         # LF for the hooks and scripts in the project's .claude/
```

Each language folder is self-contained. The `rename_this_folder_to_dot_claude/` directory gets copied into your project as `.claude/`.

## Supported Languages

| Language | Status      | Stack | Folder |
|----------|-------------|-------|--------|
| **Java** | Available   | Spring Boot, Maven, JUnit 5, Docker | [`java/`](java/) |
| Go       | In progress | Clean Architecture, goroutines, table-driven tests | - |
| Python   | Planned     | - | - |

Want to contribute standards for a new language? See [Contributing](#contributing).

## Quick Start

### One Command Setup (Recommended)

**Windows PowerShell:**

> **First time only:** If you get "running scripts is disabled" error, run this once as Administrator:
> ```powershell
> Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
> ```

```powershell
git clone https://github.com/pershai/clauderules.git; .\clauderules\setup.ps1 -Language java -TargetProject .; Remove-Item clauderules -Recurse -Force
```

**Linux/macOS:**
```bash
git clone https://github.com/pershai/clauderules.git && ./clauderules/setup.sh java . && rm -rf clauderules
```

### Step by Step Setup

**1. Clone this repo (once per machine):**
```bash
git clone https://github.com/pershai/clauderules.git ~/clauderules
```

**2. Run setup for your project:**

Windows:
```powershell
~\clauderules\setup.ps1 -Language java -TargetProject "C:\path\to\my-project"
```

Linux/macOS:
```bash
~/clauderules/setup.sh java /path/to/my-project
```

Setup copies the pack to `.claude/` (without its `README.md`, `CHANGELOG.md` and `docs/`), creates `context.md` from the template and `settings.json` (the Claude Code hooks below) when the project has none, records the clauderules commit in `.claude/TEMPLATE_VERSION`, and creates the `docs/` folders and `summaries/`.

**3. Customize your context:**

Edit `.claude/context.md` in your project to describe your specific project state, tech versions, complexity level, current focus, and known issues.

**4. Activate the git hooks (once per clone):**
```bash
bash .claude/scripts/install-git-hooks.sh
```

**5. Commit `.claude/` and start working:**

Commit `.claude/` so the whole team gets the same rules and hooks. Open Claude Code in your project directory. It will automatically load the standards and activate relevant skills based on the files you're editing.

### Several Languages

The setup scripts take a comma-separated list for a project that mixes languages (`./setup.sh java,golang .`, PowerShell `-Languages "java,golang"`): the first language is the base, the others are overlaid with a prefix where file names collide. This repository ships only the Java pack for now, so the list has one entry.

## Updating Standards

```bash
cd ~/clauderules
git pull

# Re-run setup: the template's files are replaced, the project's are kept (below)
./setup.sh java /path/to/my-project
# without the confirmation prompt (scripts, CI): ./setup.sh --yes ...   PowerShell: -Yes
```

An update replaces only what the template owns: the files and folders the pack ships. These are the project's and are never touched:

- `context.md`, `settings.json`, `settings.local.json`, `githooks.env`
- `rules/project/` (the project's own rules), `skills/project-*/`, `agents/project-*.md`
- any other top-level entry of `.claude/` the template does not ship, such as `agent-memory/`, `commands/` or `worktrees/`

Before replacing anything, setup copies the template files it replaces to a backup folder in the temp directory and prints its path. Afterwards it lists the files that are not in the new `.claude/`: template files that were dropped or renamed, and files you added in template folders (move those to the `project` names above to keep them). Without a terminal and without `--yes`, setup stops instead of answering for you.

**Upgrading from an older install** (the earlier `setup.sh`, a manual copy or `git subtree add`): run setup once as above. What older versions put into `.claude/` and setup no longer installs (`README.md`, `CHANGELOG.md`, `docs/`, `setup-claude.sh`, `.agent/`) is removed and listed; `rules/architecture.md`, `rules/design_*.md` and `rules/java_security.md` now live in `standards/`. `git subtree pull` no longer applies.

**Which version does a project have?** Setup writes `.claude/TEMPLATE_VERSION` with the clauderules commit, its date and branch, the install date and the languages. On an update it also prints the previous commit. Commit the file with `.claude/`. To see what a project is missing:

```bash
cd ~/clauderules && git fetch
git log --oneline <commit>..origin/main -- java/rename_this_folder_to_dot_claude
```

`uncommitted_changes: yes` means the project was installed from local edits that are not in git. That base cannot be reproduced: commit in clauderules first, then re-run setup.

### Lessons flow back

A defect that reached review, QA or production gets a check or a rule in the same change as its fix (`behavioral_patterns.md` § Review Findings → Rules → Checks). Project rules go to `.claude/rules/project/`, which updates keep. A general class (it would bite any project) also goes back here as a change to the pack. Otherwise every project relearns it on its own.

---

## Core Concepts

### Behavioral Patterns

Behavioral patterns define consistent AI interaction principles that prevent common development issues:

| Pattern | Purpose | How It Works |
|---------|---------|--------------|
| **Assumption Surfacing** | Prevent implicit decisions | Claude explicitly states technical assumptions, constraints, and architectural choices before implementation for user validation |
| **Push-Back** | Constructive challenge of problematic approaches | Claude questions designs that may lead to maintainability, performance, or security issues rather than blindly implementing |
| **Scope Discipline** | Prevent scope creep | Changes strictly limited to requested areas; no "while I'm here" modifications or unrequested improvements |
| **Change Plans** | Documentation before code | Non-trivial changes require written plan with rationale, affected files, and testing approach before implementation begins |
| **Confusion Management** | Clarity over guessing | Development pauses for requirement clarification when ambiguous; no proceeding based on assumptions |
| **Simplicity Enforcement** | Maintainable over clever | Straightforward, readable solutions preferred; complexity only when genuinely required |
| **Evidence Before "Done"** | No unverified success claims | "Tests pass", "fixed" or "done" only after the check ran after the last edit, with its result; what was not run is named. In `rules/investigation_discipline.md`, which every session loads |

### Role-Based Skills

Skills are specialized AI personas that provide domain-specific expertise and context. They load automatically based on the files you work with (editing `*Test.java` loads `/qa`), or explicitly with a slash command.

| Skill | Primary Focus | Use When |
|-------|---------------|----------|
| `/backend` | Service layer, DDD, transactions | Implementing business logic, domain models |
| `/qa` | Testing strategies, coverage, fixtures | Writing tests, improving test quality |
| `/devops` | Containers, CI/CD, deployment | Setting up infrastructure, Docker configs |
| `/security` | Vulnerabilities, auth, authorization | Security reviews, implementing auth |
| `/api-design` | REST patterns, OpenAPI, DTOs | Designing endpoints, API documentation |
| `/deploy` | Build and deploy to local Docker | Running the service locally |
| `/frontend` | React 19, Vite, PrimeReact | UI work in the same repository |
| `/summary` | Commit documentation | Generating commit summaries after changes |
| `/dependency-audit` | Maven CVEs, outdated versions, licenses | Reviewing `pom.xml`, a security review kick-off |
| `/perf-review` | Static performance review: JPA access, memory, concurrency, transactions, ranked by impact | "Why is this slow", GC pressure, p95 regressions |
| `/diagnose` | Root cause first: a command that goes red on the bug, one hypothesis at a time, a regression test | A bug, a failing or flaky test, a regression |
| `/change-review` | The diff against its change plan, the rules and the tests, by three fresh-context reviewers | Before the completion report or the PR |
| `/grill` | Rounds of numbered questions with a recommended answer until every decision of a request is settled; facts come from the code | A large or vague request, before its change plan |
| `/handoff` | State, evidence, next steps and dead ends in a temp file for a fresh session | Before `/clear`, a full context, or handing the work to a colleague |
| `/audit` | Scored quality audit against `standards/microservice_quality_standard.md` | Production-readiness, periodic reviews |
| `/qa-verify` | Adversarial fact-check of a test report, bug report or test plan against evidence | Before a QA artefact is published |
| `/qa-plan-review` | Coverage review of a test plan before execution | Before running a test plan |

**Subagents** (`agents/`) take isolated batch work and return a report: `code-reviewer` (Haiku), `security-auditor`, `test-writer`, `jpa-reviewer` (Sonnet), `migration-architect` (Opus). `standards/subagents_guide.md` says when to use a skill and when a subagent.

### Structured Workflow

1. **Understand Context**
   - Review project context from `.claude/context.md`
   - Rules for the files at hand arrive on their own (`rules/`, by `paths:`); standards are read by complexity tier or task
   - Load the appropriate skill based on file type

2. **Create Change Plan** *(for non-trivial changes)*
   - Document in `docs/01_change_plans/######-name.md` from `templates/change-plan.md`: the goal, "Must be true when done" (each truth with the test or command that proves it) and "Must not happen"
   - Settle open decisions first with `/grill`
   - The plan is checked against the request before approval; wait for explicit user approval

3. **Implement Changes**
   - Follow the approved plan, write tests incrementally, keep scope discipline
   - Review the change against its plan with `/change-review`

4. **Generate Documentation**
   - Create the completion report in `docs/02_implementation_logs/######-name.md`: what was actually done, deviations from the plan with justification, each truth of the plan verified, test results

5. **Commit Changes**
   - Review with `git status` and `git diff`, stage relevant files only, commit in the format of `workflow.md`

6. **Generate Commit Summary** *(optional)*
   - Run `/summary` after committing: creates `summaries/######-<slug>.md` with commit metadata and a summary

### QA Commit Gate (hook)

Text in `CLAUDE.md` and rules is followed most of the time, not always. What must not slip through is enforced by a Claude Code hook instead: before Claude runs `git commit`, `.claude/scripts/pre-commit-verify-hook.sh` lints the staged QA artefacts (test plans, test reports, bug reports, PR / ticket comments) with `verify-report.py` and `verify-plan.py`.

Setup installs it as `.claude/settings.json` if the project has none — commit that file so the whole team gets the gate. An existing `settings.json` is kept as is; setup then prints what to merge from `.claude/scripts/settings.example.json`.

| Situation | Result |
|---|---|
| Not a commit, or no QA artefact staged | passes silently |
| Linter finds ERRORs | commit blocked, linter output shown to Claude |
| Lint could not run (no working Python 3.8+, linter crashed, unreadable file) | commit blocked with a message that the gate did not run — never a silent pass, never reported as lint errors |
| `git commit` / `git push` with `--no-verify`, `commit -n` (also in a group: `-an`, `-nm`) or a `core.hooksPath` override; a mention inside a quoted `-m "..."` message does not count | blocked: the project's git hooks are not Claude's to skip |

- Requires Python 3.8+ (`python3`, `python` or `py -3`; a Microsoft Store alias that only prints an install hint is detected and skipped). `jq` is optional.
- Fails closed only for commits. The hook runs before every Bash command, so `settings.json` deliberately does not use `"onFailure": "block"` — a broken hook would then block every command.
- Known gaps: only commits run through the Bash tool are checked (not an MCP git server), and only files already staged — not what `git commit -a` or an earlier `git add` in the same command line would stage.

### Destructive Command Guard (hook)

Some commands cost a day of work or a database in one call. `.claude/scripts/destructive-command-guard.sh` runs before every command Claude runs through the Bash and PowerShell tools, and stops these before they run:

| Command | Result |
|---|---|
| Damage that cannot be undone: `git push --force` / `-f` / `--force-with-lease` / `+ref`, a remote branch delete, `git reset --hard`, `git clean -f`, `git checkout .` / `git restore .`, `rm -r` of `/`, `~`, `.`, `*` or a drive root, `DROP` / `TRUNCATE` / `DELETE` without `WHERE` through `psql`, `mysql`, `sqlcmd` and other clients, `dropdb`, `flyway clean`, `Format-Volume` | blocked (exit 2); Claude is told to find a reversible way or hand the command to the user |
| Legitimate often enough, costly when wrong: a recursive delete outside build output and temp folders (`target`, `build`, `node_modules`, `/tmp`, ...), `find -delete`, `git branch -D`, `git stash drop`, `docker compose down -v`, `docker ... prune`, `kubectl delete`, `helm uninstall`, `terraform destroy`, cloud CLI deletes, `iex` | Claude Code asks the user to confirm |
| Anything else | passes silently |

- Pure bash: no jq, no Python, no process started. About 90 ms per command in Git Bash on Windows, most of it bash's own start.
- It matches the command text, so it is best effort: a command built at runtime (a variable, a script file, `psql -f file.sql`) is not seen. For a hard stop on a command shape, add a permission deny rule to `settings.json`, e.g. `"deny": ["Bash(git push --force:*)"]`.
- Quoted commit messages (`-m "..."`) are ignored, so a message may mention these commands.
- Installed with `settings.json`, like the QA gate. A project's own `settings.json` is kept, and setup prints that the guard is not wired.

### Git Hooks and CI

The QA gate above only sees Claude's commits. The pack also ships git hooks for everyone who commits, and a CI template:

| Layer | What runs | Can be skipped |
|---|---|---|
| `pre-commit` (`.claude/githooks/`) | staged `.java` files only: Spotless check, when the build configures Spotless | by people with `--no-verify`; Claude is blocked from it |
| `pre-push` | unit tests: Maven/Gradle `test` (the wrapper when the repository has one); `*IT` integration tests stay in CI | same |
| CI (`templates/ci/github-actions.example.yml` → `.github/workflows/ci.yml`) | `mvn verify` with integration tests (Testcontainers) | no, once a branch ruleset requires the check |

Git takes hooks from a repository only when told to, once per clone: `bash .claude/scripts/install-git-hooks.sh` sets the local `core.hooksPath` (`--check`, `--uninstall`; `--force` replaces another hooks path, e.g. husky, whose hooks then still run). Setup prints the step when the hooks are not active, and the SessionStart hook in `settings.json` reminds Claude, who asks before running it. Hooks that were active before (`.git/hooks`, a global `core.hooksPath`) keep running after ours.

- The Java checks are in `githooks/lang/java.sh` and run only when the repository root has `pom.xml`, `build.gradle` or `build.gradle.kts`.
- A check that cannot run (tool missing) blocks with a message saying which tool. It never passes silently.
- `.claude/githooks.env` (the project's, kept on update) replaces the checks: `PRE_COMMIT_CMD='make lint'`, `PRE_PUSH_CMD=''` to switch pre-push off, `PRE_PUSH_BRANCHES='main release/*'` to run it only for those branches. See `githooks/githooks.env.example`.
- `.claude/.gitattributes` keeps the hooks, the scripts and `githooks.env` LF in every checkout, also on Windows with `core.autocrlf=true`: bash on Linux and macOS fails on CRLF. Setup replaces it on update; attributes of the project's own belong in the root `.gitattributes`.
- Commit the hook files with the executable bit, or Linux and macOS clones ignore them. Setup and the installer set the bit; on Windows, run `git update-index --chmod=+x .claude/githooks/pre-commit .claude/githooks/pre-push` once (the installer prints it when needed).
- The hooks are the early warning, CI is the gate. In GitHub: Settings → Rules → Rulesets, a branch ruleset for `main` with "Require a pull request before merging" and "Require status checks to pass" (`Build and test`, the job of the template). On private repositories rulesets need GitHub Pro, Team or Enterprise.

### Documentation Structure

Projects using clauderules follow a numbered documentation system with auto-incrementing identifiers:

```
my-project/
├── docs/
│   ├── 00_adr/                    # Architecture Decision Records
│   │   └── 000001-use-postgresql-for-primary-database.md
│   ├── 01_change_plans/           # Planned changes (written before implementation)
│   │   └── 000001-add-user-authentication.md
│   ├── 02_implementation_logs/    # Completed changes (written after implementation)
│   │   └── 000001-add-user-authentication.md
│   ├── 03_testing_guides/         # Testing strategies
│   ├── 04_quality_audits/         # /audit reports — YYYY-MM-DD_audit.md
│   ├── 05_bug_reports/            # Bug reports (QA workflow)
│   └── 06_test_plans/             # Test plans kept apart from reports (QA workflow)
└── summaries/                     # Commit summaries (generated via /summary)
    └── 000001-add-user-auth.md
```

**Naming Convention**: `######-descriptive-title.md`
- 6-digit zero-padded number (000001, 000002, etc.)
- Lowercase with hyphens separating words
- Auto-incremented via `.claude/scripts/next-doc-number.sh <folder>` (`next-doc-number.bat` on Windows without bash)

| Type | Purpose | When Created | Contents |
|------|---------|--------------|----------|
| **ADR** (00_adr/) | Record architectural decisions | When making architectural choices | Context, decision, consequences, alternatives considered |
| **Change Plans** (01_change_plans/) | Plan before implementing | Before non-trivial changes | Goal, truths that must hold when done, affected files, steps, testing |
| **Implementation Logs** (02_implementation_logs/) | Document what was done | After completing changes | What was implemented, how it differs from plan, lessons learned |
| **Testing Guides** (03_testing_guides/) | Testing strategies | When defining test approaches | Test categories, coverage goals, fixture patterns, running tests |
| **Quality Audits** (04_quality_audits/) | Scored service audits | On `/audit` | Score per direction, what's done, what's left — named `YYYY-MM-DD_audit.md` |
| **Bug Reports** (05_bug_reports/) | Defects found by QA | When a ticket produces a bug | Report, reproduction, evidence in `results/` |
| **Test Plans** (06_test_plans/) | Plans kept apart from reports | Before test execution, if the project separates them | Scope, scenarios, coverage dimensions |
| **Commit Summaries** (summaries/) | Track commits | After committing changes | Commit metadata, summary, impact checklist |

### Rules and Standards

Detailed standards organized by concern area, split by how they reach Claude's context:

- **`rules/`** — Claude Code loads every `.md` here by itself. Each rule carries `paths:` frontmatter, so it enters the context only when Claude works with matching files (`testing.md` for test files, `jpa_patterns.md` for entities and repositories, `docker.md` for Dockerfiles). The one exception is `investigation_discipline.md`, which has no `paths:` and is always loaded.
- **`standards/`** — not auto-loaded. Architecture, design principles and patterns, the quality rubric, Java security, the subagents guide. `CLAUDE.md` tells Claude to read them by complexity tier or when the task calls for them.

A rule without `paths:` is loaded into every session, so new rules should get `paths:` unless they genuinely apply everywhere:

```markdown
---
paths:
  - "**/*Repository.java"
  - "**/db/migration/**"
---

# JPA / Hibernate Patterns
```

## What's Inside (Java)

**Rules** (`rules/`, loaded by file path):

| Rule | Loaded for | Covers |
|------|-----------|--------|
| `java21_spring4.md` | `*.java`, `application*.yml` | Virtual threads, records, sealed classes, RestClient, observability, graceful shutdown |
| `critical_invariants.md` | `*.java` | Retries, timeouts, side effects after commit, ownership (IDOR), row counts; overrides examples elsewhere |
| `testing.md` | `src/test/**`, `*Test.java`, `*IT.java` | JUnit 5, Mockito, AssertJ, Testcontainers, Instancio |
| `maven.md` | `pom.xml` | Version management, BOM imports, Enforcer, Spotless, JaCoCo |
| `api_docs.md`, `rest_controllers.md` | `*Controller.java`, `openapi*.yaml` | SpringDoc OpenAPI, controller patterns, RFC 7807 errors |
| `jpa_patterns.md`, `dto_patterns.md`, `mapper_patterns.md` | entities, repositories, DTOs, mappers | JPA/Hibernate, DTOs, MapStruct |
| `docker.md` | `Dockerfile*`, `compose*.yaml` | Multi-stage builds, non-root users, health checks, JVM tuning |
| `qa_workflow.md`, `qa_best_practices.md`, `bug_reporting.md` | QA artefacts | Test plans, test reports, bug reports |
| `investigation_discipline.md` | always | No guessed data, no unverified causes in reports, fresh evidence before "done" |

**Standards** (`standards/`, read on demand):

| Standard | Covers |
|----------|--------|
| `architecture.md` | DDD, layered architecture, entity standards, transactions, pagination, caching, resilience |
| `design_principles.md` | SOLID, KISS, DRY, YAGNI, Composition over Inheritance, Fail Fast, Law of Demeter |
| `design_patterns.md` | All 23 GoF patterns with Spring Boot examples and decision tables |
| `microservice_quality_standard.md` | The `/audit` rubric |
| `java_security.md` | Deserialization, JNDI, SpEL, Spring Security, mass assignment, JPA injection, XXE, crypto, secrets |
| `subagents_guide.md` | When to delegate to a subagent |

See [`java/README.md`](java/README.md) for details.

## Customization

### Project Context (`context.md`)

The most important customization is your project context file:

```markdown
# Project Context

## Overview
Brief description of what this project does.

## Tech Stack
- Language version (e.g., Java 21)
- Framework versions
- Database, cache, message queue

## Project Complexity
**Level:** standard  <!-- simple | standard | advanced -->

## Current State
- What's working
- Known issues
- Technical debt

## Focus Areas
- Current sprint goals
- Areas needing attention
```

### Project Complexity Levels

Rules in `rules/` load by file path at every level. The **Level** field in `context.md` decides which `standards/` Claude reads before starting work:

| Level | Standards read up front | Use For |
|-------|-------------------------|---------|
| **simple** | none | Scripts, CLI tools, simple CRUD APIs |
| **standard** | none — path-scoped rules cover it | REST APIs, integrations, typical projects |
| **advanced** | architecture, design principles, design patterns, microservice quality standard | DDD, microservices, complex domains |

- At session start only `CLAUDE.md` (~6 KB) and `rules/investigation_discipline.md` (~11 KB) are loaded; the other rules (~165 KB) arrive only with matching files, `rules/critical_invariants.md` (~4.5 KB) with the first source file
- At any level Claude still reads a standard when the task calls for it (e.g. `/audit` reads the quality standard)
- Default is `standard` if not specified

### Project Rules, Skills and Agents

Put what belongs to one project under the `project` names, which updates keep:

- rules: `.claude/rules/project/<topic>.md` (give them `paths:`)
- skills: `.claude/skills/project-<skill-name>/SKILL.md`
- agents: `.claude/agents/project-<name>.md`

Other files in `rules/`, `skills/` and `agents/` belong to the template and are replaced on update (after a backup). To override a template rule in one project, write the override in a `rules/project/` rule or in `context.md`: an edit to a template file, or its deletion, is undone by the next update.

## Adding a New Language

To contribute standards for a new language/framework:

1. Create a new folder at the root (e.g., `python/`, `golang/`)
2. Inside it, create `rename_this_folder_to_dot_claude/` with at minimum:
   - `CLAUDE.md` - Entry point: quick commands and what to read when
   - `behavioral_patterns.md` - AI behavior rules: the part of Java's before `## In Java`, then `## In <Language>` with the 4-Tier examples, versions and secrets of the stack
   - `coding_standards.md` - Language-specific code style
   - `workflow.md` - Change process (can reuse/adapt from Java)
   - `context.template.md` - Project context template
   - `rules/` - File-specific standards, each with `paths:` frontmatter (auto-loaded by Claude Code)
   - `standards/` - Reference standards read on demand (architecture, patterns, rubrics)
   - `skills/` - Role-based personas relevant to the stack
   - The shared files as in Java, unchanged: `githooks/` (plus `githooks/lang/<language>.sh`), `scripts/`, the QA rules, skills and templates, `.gitattributes`
3. Add a `README.md` to the language folder with setup instructions
4. Update this root README's [Supported Languages](#supported-languages) table

## Contributing

1. Fork this repository
2. Create a feature branch
3. Make your changes
4. Submit a pull request
5. After merge, teams update their projects by running setup again ([Updating Standards](#updating-standards))

See each language folder's `CHANGELOG.md` for version history.

## License

MIT
