# Claude Standards for Java Projects

Standardized Claude Code configuration for Java/Spring Boot projects. Shared across teams via **git subtree**.

## Quick Start

### Add to Your Project (One Command)

```bash
# In your project root
git subtree add --prefix=.claude git@github.com:your-org/claude-standards.git main --squash

# Initialize your project's context.md
mv .claude/context.template.md .claude/context.md
git add .claude/context.md && git commit -m "Initialize project context"
```

Or use the setup script:

```bash
curl -sL https://raw.githubusercontent.com/your-org/claude-standards/main/setup-claude.sh | bash
```

### Update Standards

```bash
git subtree pull --prefix=.claude git@github.com:your-org/claude-standards.git main --squash
```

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

| File | Content |
|------|---------|
| `rules/architecture.md` | DDD structure, entities, transactions |
| `rules/design_principles.md` | SOLID, KISS, DRY, YAGNI |
| `rules/design_patterns.md` | GoF patterns with Spring examples |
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
│   ├── rules/                    # Detailed standards
│   └── scripts/                  # Helper tools
├── docs/
│   ├── 00_adr/                   # Architecture decisions
│   ├── 01_change_plans/          # Change documentation
│   ├── 02_implementation_logs/   # Implementation notes
│   └── 03_testing_guides/        # Test documentation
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

## Team Commands

| Action | Command |
|--------|---------|
| Add to project | `git subtree add --prefix=.claude <repo> main --squash` |
| Update standards | `git subtree pull --prefix=.claude <repo> main --squash` |
| Check version | `git log --oneline .claude/ -1` |

## Contributing

1. Fork this repo
2. Make changes
3. Submit PR
4. After merge, team updates via `git subtree pull`

See [CHANGELOG.md](CHANGELOG.md) for version history.

## License

MIT
