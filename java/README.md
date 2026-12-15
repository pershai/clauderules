# Java/Spring Boot Standards

Claude Code standards and patterns for Java/Spring Boot development.

## Overview

This directory contains language-specific Claude Code configuration for Java/Spring Boot projects. It provides architectural standards, design patterns, testing practices, and role-based AI skills that enable consistent development practices across teams.

## Prerequisites

- Java 21+
- Maven 3.9+
- Git
- Claude Code CLI

## Structure

```
java/
├── README.md                          # This file
└── rename_this_folder_to_dot_claude/ # Configuration files (copied to .claude/ in target project)
    ├── CLAUDE.md                      # Main entry point
    ├── behavioral_patterns.md         # AI interaction patterns
    ├── coding_standards.md            # Code style and conventions
    ├── workflow.md                    # Change management process
    ├── context.template.md            # Project context template
    ├── CHANGELOG.md                   # Version history
    ├── rules/                         # Path-scoped rules, auto-loaded by Claude Code
    ├── standards/                     # Reference standards, read on demand
    ├── skills/                        # Role-based AI personas
    ├── scripts/                       # Utility scripts, Claude Code hooks, git hooks installer
    ├── githooks/                      # Git hooks: pre-commit / pre-push checks
    └── templates/                     # Document and config templates; ci/ for GitHub Actions
```

## Quick Start

### One-Command Setup

**Windows (PowerShell):**

> **First time only:** If "running scripts is disabled":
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

### Standard Setup (Recommended for Teams)

**Clone once:**
```bash
# Linux/macOS
git clone https://github.com/pershai/clauderules.git ~/clauderules

# Windows
git clone https://github.com/pershai/clauderules.git ~\clauderules
```

**Setup any project:**
```bash
# Linux/macOS
~/clauderules/setup.sh java /path/to/project

# Windows
~\clauderules\setup.ps1 -Language java -TargetProject "C:\path\to\project"
```

The setup script:
1. Copies configuration files to `.claude/` in the target project
2. Creates `context.md` from template and `settings.json` (Claude Code hooks) when the project has none
3. On update, replaces only the template's files (backup first) and keeps the project's: `context.md`, `settings*.json`, `githooks.env`, `rules/project/`, `skills/project-*/`, `agents/project-*.md`

## What's Included

### Core Configuration Files
- **CLAUDE.md** - Entry point with quick commands
- **behavioral_patterns.md** - AI interaction guidelines
- **coding_standards.md** - Code style and conventions
- **workflow.md** - Change management and commit standards
- **context.template.md** - Project context template

### Rules (rules/) — loaded automatically
Claude Code loads every file in `.claude/rules/`; the `paths:` frontmatter limits each one to matching files.
- **java21_spring4.md** - Modern Java and Spring Boot features — `*.java`, `application*.yml`
- **testing.md** - JUnit 5, Mockito, Testcontainers strategies — `src/test/**`, `*Test.java`, `*IT.java`
- **maven.md** - Build configuration, plugins, dependency management — `pom.xml`
- **api_docs.md**, **rest_controllers.md** - SpringDoc OpenAPI, controller patterns — `*Controller.java`, `openapi*.yaml`
- **jpa_patterns.md**, **dto_patterns.md**, **mapper_patterns.md** - entities and repositories, DTOs, MapStruct
- **docker.md** - Container best practices — `Dockerfile*`, `compose*.yaml`
- **qa_workflow.md**, **qa_best_practices.md**, **bug_reporting.md** - QA artefacts (test plans, reports, bug reports)
- **critical_invariants.md** - money and external writes, timeouts, ownership/IDOR, row counts — `*.java` (overrides examples elsewhere)
- **investigation_discipline.md** - always loaded (no `paths:`)

### Standards (standards/) — read on demand
Not auto-loaded; `CLAUDE.md` tells Claude when to read them (complexity tier or task).
- **architecture.md** - DDD, layered architecture, transactions, caching
- **design_principles.md** - SOLID, KISS, DRY, YAGNI
- **design_patterns.md** - 23 GoF patterns with Spring Boot examples
- **microservice_quality_standard.md** - `/audit` rubric
- **subagents_guide.md** - when to delegate to a subagent
- **java_security.md** - dangerous APIs, Spring Security, mass assignment, XXE, crypto; read by `/security` and `security-auditor`

### AI Skills (skills/)
Role-based personas that auto-activate:
- **backend/** - Service layer, DDD, Spring patterns
- **frontend/** - React 19, Vite, PrimeReact
- **qa/** - Testing strategies, coverage, fixtures
- **devops/** - Docker, CI/CD, deployment
- **security/** - Vulnerability analysis, OWASP
- **api-design/** - REST conventions, OpenAPI
- **deploy/** - Build and deployment workflows

### Utilities
- Document numbering scripts
- Setup automation
- Workflow helpers

## Tech Stack Coverage

- **Java** 21+ (virtual threads, records, sealed classes)
- **Spring Boot** 3.4+ (RestClient, observability)
- **Maven** 3.9+ (Enforcer, Spotless, JaCoCo)
- **Testing** JUnit 5, Mockito, AssertJ, Testcontainers, Instancio
- **API Docs** SpringDoc OpenAPI 3.0
- **Database** JPA/Hibernate, transaction management
- **Containers** Docker multi-stage builds, health checks
- **Frontend** React 19, Vite, PrimeReact, TanStack Query

## After Setup

1. **Configure context** - Edit `.claude/context.md` with project-specific information
2. **Set complexity level** - Choose `simple`, `standard`, or `advanced` in context.md
3. **Activate the git hooks** - Once per clone: `bash .claude/scripts/install-git-hooks.sh`
4. **Set up CI** - Copy `.claude/templates/ci/github-actions.example.yml` to `.github/workflows/ci.yml`; in a branch ruleset for `main`, require a pull request and the `Build and test` check (the file's header has the steps)
5. **Start Claude Code** - Run: `claude` in project directory
6. **Verify standards** - Ask Claude: "What rules do you follow in this project?"

Skills will auto-activate based on file context. For example, editing `*Test.java` activates the QA skill.

## Project Complexity Levels

Rules in `rules/` load by file path regardless of level. The **Level** in `.claude/context.md` decides which `standards/` Claude reads before starting work:

| Level | Standards read up front | Best For |
|-------|-------------------------|----------|
| **simple** | none | Simple CRUD, scripts, minimal logic |
| **standard** | none — path-scoped rules cover it | REST APIs, integrations |
| **advanced** | architecture, design_principles, design_patterns, microservice_quality_standard | DDD, microservices |

**Default: standard.** At any level Claude still reads a standard when the task calls for it (e.g. `/audit` reads the quality standard).

## Workflow Example

1. Request: "Add user authentication with JWT"
2. Claude creates change plan → `docs/01_change_plans/000001-jwt-auth.md`
3. Review and approve plan
4. Claude implements following DDD and Spring Boot patterns
5. Claude writes tests and creates implementation log
6. Commit with standard format including co-authorship attribution

See [rename_this_folder_to_dot_claude/README.md](rename_this_folder_to_dot_claude/README.md) for detailed documentation.

## Updating

To update an existing project with the latest standards:

```bash
# Update the clauderules repository
cd /path/to/clauderules
git pull

# Re-run setup (the project's files are kept, see step 3 above)
./setup.sh java /path/to/target-project
```

## Documentation

- **Main Repository:** [github.com/pershai/clauderules](https://github.com/pershai/clauderules)
- **Detailed Documentation:** [rename_this_folder_to_dot_claude/README.md](rename_this_folder_to_dot_claude/README.md)
- **Version History:** [rename_this_folder_to_dot_claude/CHANGELOG.md](rename_this_folder_to_dot_claude/CHANGELOG.md)

## License

MIT
