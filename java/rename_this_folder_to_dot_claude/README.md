# Claude Standards for Java Projects

Standardized Claude Code configuration for Java/Spring Boot projects. Installed into a project's `.claude/` by `setup.sh` / `setup.ps1` from the clauderules root.

## Quick Start

### Add to Your Project

From a clone of clauderules (the setup scripts are in its root):

```bash
./setup.sh java /path/to/your-project
```

```powershell
.\setup.ps1 -Languages java -TargetProject C:\path\to\your-project
```

Setup copies this folder to `.claude/` without `README.md`, `CHANGELOG.md` and `docs/`. It creates `context.md` and `settings.json` (QA commit gate) when the project has none, records the clauderules commit in `.claude/TEMPLATE_VERSION`, and creates the `docs/` folders and `summaries/`. Fill in `context.md` (below), then commit. Several languages (`java,golang`) and the details: the clauderules README.

### Update Standards

`git pull` in clauderules, then run setup again. It replaces the template's files, after copying them to a backup folder, and keeps the project's: `context.md`, `settings*.json`, `githooks.env`, `rules/project/`, `skills/project-*/`, `agents/project-*.md`.

## What's Included

### Skills (Slash Commands)

| Command | Focus |
|---------|-------|
| `/backend` | Service implementation, DDD, Spring patterns |
| `/frontend` | React 19, Vite, TypeScript, PrimeReact |
| `/qa` | Testing, JUnit 5, coverage, E2E |
| `/devops` | Docker, CI/CD, infrastructure |
| `/security` | Security review, vulnerabilities |
| `/api-design` | REST patterns, OpenAPI specs |
| `/deploy` | Build and deploy to local Docker |

### Auto-Detection

Skills load automatically based on what you're editing:

| File Pattern | Skill |
|--------------|-------|
| `*Test.java`, `*IT.java` | qa |
| `Dockerfile`, `compose.yaml` | devops |
| `*Controller.java` | api-design |
| `*Security*.java` | security |
| `*.tsx`, `package.json` | frontend |
| Other Java files | backend |

### Rules & Standards

`rules/` are loaded by Claude Code automatically, each only for files matching its `paths:` frontmatter. `standards/` are never auto-loaded — `CLAUDE.md` says when to read them.

| File | Content |
|------|---------|
| `standards/architecture.md` | DDD structure, entities, transactions |
| `standards/design_principles.md` | SOLID, KISS, DRY, YAGNI |
| `standards/design_patterns.md` | GoF patterns with Spring examples |
| `standards/java_security.md` | Dangerous APIs, Spring Security, mass assignment, XXE, crypto |
| `rules/java21_spring4.md` | Virtual threads, modern patterns |
| `rules/maven.md` | Build standards, version management |
| `rules/testing.md` | JUnit 5, Testcontainers, Instancio |
| `rules/api_docs.md` | SpringDoc OpenAPI |
| `rules/docker.md` | Container best practices |

### Core Behaviors

| Pattern | Purpose |
|---------|---------|
| Assumption Surfacing | State assumptions before implementing |
| Push-Back | Challenge bad ideas, don't be sycophantic |
| Change Plans | Document before implementing |
| Scope Discipline | Touch only what you're asked |

## Project Structure After Setup

```
your-project/
├── .claude/                      # Standards (in YOUR repo)
│   ├── CLAUDE.md                 # Entry point
│   ├── context.md                # YOUR project state (editable)
│   ├── workflow.md               # Change process
│   ├── coding_standards.md       # Code style
│   ├── behavioral_patterns.md    # AI behaviors
│   ├── skills/                   # Role personas
│   ├── rules/                    # Path-scoped rules (auto-loaded)
│   ├── standards/                # Reference standards (on demand)
│   └── scripts/                  # Helper tools
├── docs/
│   ├── 00_adr/                   # Architecture decisions
│   ├── 01_change_plans/          # Change documentation
│   ├── 02_implementation_logs/   # Implementation notes
│   ├── 03_testing_guides/        # Test documentation
│   ├── 04_quality_audits/        # /audit reports (YYYY-MM-DD_audit.md)
│   ├── 05_bug_reports/           # Bug reports
│   └── 06_test_plans/            # Test plans
├── summaries/                    # Commit summaries (/summary)
└── src/
```

## After Setup: Edit context.md

Fill in your project's info:

```markdown
# Current Context

**Last Updated:** 2024-02-13

## Tech Versions
- Java: 21
- Spring Boot: 3.2.x
- Database: PostgreSQL 16

## Current Focus
- Implementing user authentication

## Known Issues
- Rate limiting not yet implemented
```

## Document Numbering

All docs use `######-<title>.md` format. Use the helper script:

```bash
./.claude/scripts/next-doc-number.sh docs/01_change_plans
# Output: 000001
```

On Windows without bash: `.claude\scripts\next-doc-number.bat docs\01_change_plans`.

## Team Commands

| Action | Command |
|--------|---------|
| Add to project | `./setup.sh java <project>` (Windows: `.\setup.ps1 -Languages java -TargetProject <project>`) |
| Update standards | `git pull` in clauderules, then the same command |
| Check version | `.claude/TEMPLATE_VERSION` (clauderules commit, install date) |

## Contributing

1. Fork this repo
2. Make changes
3. Submit PR
4. After merge, teams update by running setup again

See [CHANGELOG.md](CHANGELOG.md) for version history.

## License

MIT
