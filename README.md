# clauderules

Centralized, version-controlled standards for AI-assisted development with [Claude Code](https://claude.ai/code). Provides consistent coding standards, architectural rules, behavioral patterns, and role-based skills across all your projects.

## Why This Exists

When using Claude Code across multiple projects, you need consistent standards. Without them, each project gets different advice, different patterns, and different quality levels. **clauderules** solves this by providing a single source of truth that you distribute to every project.

**What you get:**
- Consistent code style and architecture across all projects
- Role-based AI personas (backend, QA, security, devops, etc.) that auto-activate based on context
- Behavioral guardrails: assumption surfacing, push-back on bad ideas, scope discipline
- Structured workflows for change management and documentation
- One-command setup, easy updates via git subtree

## Repository Structure

```
clauderules/
├── README.md              # You are here
├── setup.sh               # Linux/macOS setup script
├── setup.ps1              # Windows PowerShell setup script
├── java/                  # Java/Spring Boot standards
│   ├── README.md          # Java-specific setup guide
│   └── rename_this_folder_to_dot_claude/
│       ├── CLAUDE.md                  # Entry point for Claude Code
│       ├── behavioral_patterns.md     # AI behavior rules
│       ├── coding_standards.md        # Code style guide
│       ├── workflow.md                # Change process & commit format
│       ├── context.template.md        # Project context template
│       ├── setup-claude.sh            # One-command setup script
│       ├── CHANGELOG.md               # Version history
│       ├── README.md                  # Detailed documentation
│       ├── rules/                     # Architectural & technical standards
│       │   ├── architecture.md        # DDD, layering, transactions
│       │   ├── design_principles.md   # SOLID, KISS, DRY, YAGNI
│       │   ├── design_patterns.md     # GoF patterns with examples
│       │   ├── java21_spring4.md      # Modern Java & Spring Boot
│       │   ├── maven.md               # Build standards
│       │   ├── testing.md             # JUnit 5, Testcontainers
│       │   ├── api_docs.md            # OpenAPI/SpringDoc
│       │   └── docker.md              # Container best practices
│       ├── skills/                    # Role-based AI personas
│       │   ├── backend/SKILL.md       # Service implementation, DDD
│       │   ├── frontend/SKILL.md      # React 19, Vite, PrimeReact
│       │   ├── qa/SKILL.md            # Testing & coverage
│       │   ├── devops/SKILL.md        # Docker, CI/CD
│       │   ├── security/SKILL.md      # Vulnerability assessment
│       │   ├── api-design/SKILL.md    # REST patterns, OpenAPI
│       │   └── deploy/SKILL.md        # Build & deploy automation
│       ├── .agent/workflows/          # Workflow definitions
│       ├── scripts/                   # Helper tools
│       └── docs/                      # Documentation templates & examples
├── <python>/              # Python standards (planned)
├── <typescript>/          # TypeScript standards (planned)
└── <other-languages>/     # Future language support
```

Each language folder is self-contained and follows the same pattern: a `rename_this_folder_to_dot_claude/` directory that gets copied (or subtree'd) into your project as `.claude/`.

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

**3. Customize your context:**

Edit `.claude/context.md` in your project to describe your specific project state, tech versions, current focus, and known issues.

**4. Start working:**

Open Claude Code in your project directory. It will automatically load the standards and activate relevant skills based on the files you're editing.

### Alternative: Git Subtree (for version tracking)

```bash
git subtree add --prefix=.claude https://github.com/pershai/clauderules.git main --squash
mv .claude/java/rename_this_folder_to_dot_claude/* .claude/
```

## Updating Standards

**With setup script (recommended):**
```bash
cd ~/clauderules
git pull

# Re-run setup - your context.md is automatically preserved
./setup.sh java /path/to/my-project
```

**With git subtree:**
```bash
git subtree pull --prefix=.claude https://github.com/pershai/clauderules.git main --squash
```

Your `context.md` stays untouched since it's backed up and restored automatically.

## Core Concepts

### Behavioral Patterns

Every language configuration includes behavioral rules that govern how Claude interacts with you:

| Pattern | Purpose |
|---------|---------|
| **Assumption Surfacing** | State assumptions explicitly before implementing |
| **Push-Back** | Challenge bad ideas instead of being sycophantic |
| **Scope Discipline** | Only touch what you're asked to touch |
| **Change Plans** | Document changes before implementing them |
| **Confusion Management** | Stop and clarify when requirements are unclear |
| **Simplicity Enforcement** | Prefer simple solutions over clever ones |

### Role-Based Skills

Skills are specialized personas that Claude adopts based on context. They load automatically when editing relevant files, or can be activated manually with slash commands.

Example (Java):

| Command | Auto-triggers on | Focus |
|---------|------------------|-------|
| `/backend` | Other Java files | Service implementation, DDD |
| `/qa` | `*Test.java`, `*IT.java` | Testing, coverage |
| `/devops` | `Dockerfile`, `compose.yaml` | Docker, CI/CD |
| `/security` | `*Security*.java` | Vulnerabilities, auth |
| `/api-design` | `*Controller.java` | REST patterns, OpenAPI |
| `/frontend` | `*.tsx`, `package.json` | UI development |
| `/deploy` | Manual activation | Build & deploy |

### Structured Workflow

All language configurations share a common workflow:

1. **Understand** - Read the relevant rules and context
2. **Plan** - Create a change plan (for non-trivial changes)
3. **Confirm** - Wait for explicit approval before implementing
4. **Implement** - Follow the plan, test incrementally
5. **Document** - Log what was done

### Documentation Structure

Projects using clauderules follow a numbered documentation system:

```
docs/
├── 00_adr/                    # Architecture Decision Records
├── 01_change_plans/           # Planned changes
├── 02_implementation_logs/    # What was actually done
└── 03_testing_guides/         # Test documentation
```

All documents use `######-<title>.md` format with auto-incrementing numbers.

## What's Inside (Java Example)

The Java configuration includes 8 detailed rule documents:

| Rule | Covers |
|------|--------|
| **Architecture** | DDD, layered architecture, entity standards, transactions, pagination, caching, resilience |
| **Design Principles** | SOLID, KISS, DRY, YAGNI, Composition over Inheritance, Fail Fast, Law of Demeter |
| **Design Patterns** | All 23 GoF patterns with Spring Boot examples and decision tables |
| **Java 21 & Spring Boot** | Virtual threads, sealed classes, records, RestClient, observability, graceful shutdown |
| **Maven** | Version management, BOM imports, Enforcer plugin, Spotless, JaCoCo (80% coverage minimum) |
| **Testing** | JUnit 5, Mockito, AssertJ, Testcontainers, Instancio, parameterized tests |
| **API Docs** | SpringDoc OpenAPI, `@Operation`/`@Schema` annotations, RFC 7807 errors |
| **Docker** | Multi-stage builds, non-root users, compose setup, health checks, JVM tuning |

## Adding a New Language

To contribute standards for a new language/framework:

1. Create a new folder at the root (e.g., `python/`, `typescript/`)
2. Inside it, create `rename_this_folder_to_dot_claude/` with at minimum:
   - `CLAUDE.md` - Entry point with quick commands and key rules
   - `behavioral_patterns.md` - AI behavior rules (can reuse/adapt from Java)
   - `coding_standards.md` - Language-specific code style
   - `workflow.md` - Change process (can reuse/adapt from Java)
   - `context.template.md` - Project context template
   - `rules/` - Detailed standards for the ecosystem
   - `skills/` - Role-based personas relevant to the stack
3. Add a `README.md` to the language folder with setup instructions
4. Update this root README's [Supported Languages](#supported-languages) table

## Contributing

1. Fork this repository
2. Create a feature branch
3. Make your changes
4. Submit a pull request
5. After merge, teams update their projects via `git subtree pull`

See each language folder's `CHANGELOG.md` for version history.

## License

MIT
