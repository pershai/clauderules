# CLAUDE.md

Router file. Load rules on demand — this file is not the rulebook.

## Quick Start

```bash
# Build & compile
mvn clean compile

# Full install (skip tests for speed)
mvn clean install -DskipTests

# Tests
mvn test
mvn test -Dtest=ClassName

# Lint / format
mvn spotless:apply

# Run application
mvn spring-boot:run -Dspring-boot.run.profiles=dev

# Local services
docker compose up -d

# Next document number for a docs/ folder
./scripts/next-doc-number.sh docs/01_change_plans
```

## Where to Look (Progressive Disclosure)

Load referenced files only when the task needs them. Avoid pulling everything up-front.

| File | Load when |
|---|---|
| `context.md` | Always read first — this project's stack, complexity, quality targets |
| `behavioral_patterns.md` | Task involves planning, ambiguous requirements, judgment calls |
| `workflow.md` | Creating documents under `docs/`, committing, or asked "how do we do X here" |
| `coding_standards.md` | Writing or reviewing Java code |
| `standards/<topic>.md` | Complexity tier or task calls for it (below) |
| `rules/<topic>.md` | Not by hand — Claude Code loads them itself (below) |

## Context Loading

**`rules/` — automatic.** Claude Code loads `.claude/rules/*.md` itself. The `paths:` frontmatter of each rule limits it to matching files (e.g. `rules/jpa_patterns.md` → `*Entity.java`, `*Repository.java`, `db/migration/**`). `rules/investigation_discipline.md` has no `paths:` and is always loaded. `rules/critical_invariants.md` arrives with the first source file (money and external writes, ownership, row counts) and overrides any example elsewhere. Don't re-read a rule that is already in context.

**`standards/` — on demand.** Never auto-loaded. Read `context.md`, take the tier stated there (default **standard**) and read what it lists before starting; read the others when the task matches.

| Tier | Read up front |
|---|---|
| simple | — (CRUD API, single DB, minimal logic) |
| standard | — (path-scoped rules cover it) |
| advanced | `standards/architecture.md`, `standards/design_principles.md`, `standards/design_patterns.md`, `standards/microservice_quality_standard.md` |

| Standard | Read when |
|---|---|
| `standards/architecture.md` | New module, layer or service boundary; transactions, caching, resilience |
| `standards/design_principles.md` | Designing abstractions, larger refactors |
| `standards/design_patterns.md` | Choosing or reviewing a GoF pattern |
| `standards/microservice_quality_standard.md` | `/audit`, production-readiness questions |
| `standards/java_security.md` | `/security`, security review; Spring Security / auth config; deserialization, XML, SpEL, crypto, secrets |
| `standards/subagents_guide.md` | Delegating batch work; deciding skill vs. subagent |

Adding a rule: give it `paths:` unless it must apply to every session — an always-on rule costs context in every conversation. A rule of this project (a lesson from review, QA or production) goes in `rules/project/`, its own skills in `skills/project-<name>/`, its own agents in `agents/project-<name>.md`: setup keeps those on update and replaces the template's files.

## Slash Commands

| Command | Focus |
|---|---|
| `/backend` | Service implementation, DDD |
| `/qa` | Testing, coverage, E2E |
| `/devops` | Docker, CI/CD, infrastructure |
| `/security` | Security review, vulnerabilities |
| `/api-design` | REST patterns, OpenAPI |
| `/deploy` | Build & deploy to local Docker |
| `/frontend` | Frontend development (React, Vite, PrimeReact) |
| `/summary` | Generate commit summary |
| `/dependency-audit` | Dependency vulnerabilities and updates |
| `/perf-review` | Performance anti-patterns |
| `/diagnose` | Root-cause a bug, a failing or flaky test: a command that goes red on it first, then the fix with a regression test |
| `/change-review` | A finished change against its change plan, the rules and the tests — three fresh-context reviewers, before the completion report |
| `/grill` | Settle every decision of a large or vague request in rounds of questions before the change plan; facts come from the code |
| `/handoff` | Write the state, evidence, next steps and dead ends to a temp file, so a fresh session can continue the work |
| `/audit` | Quality audit against `standards/microservice_quality_standard.md` |
| `/qa-verify` | Adversarial fact-check of a QA artefact (test-report / bug-report / test-plan) against evidence — runs `scripts/verify-report.py` + fresh-context verifier subagents |
| `/qa-plan-review` | Adversarial coverage review of a test plan BEFORE execution — runs `scripts/verify-plan.py` + fresh-context blind gap-finder + dimensions walker + failure-history agent |

## Auto-Detection

Load the skill when working in these contexts (matching rules arrive on their own via `paths:`):

| Context | Skill |
|---|---|
| `src/test/`, `*Test.java`, `*IT.java` | `qa` |
| `docker/`, `Dockerfile`, `compose.yaml`, `.github/workflows/` | `devops` |
| `*Controller.java`, `openapi*.yaml` | `api-design` |
| `*Security*.java`, `SecurityConfig`, auth files | `security` |
| `src/`, `*.tsx`, `package.json`, `vite.config.ts` | `frontend` |
| `@Entity`, `*Repository.java` | `backend` |
| `*Dto.java`, `*Request.java`, `*Response.java` | `backend` |
| `*Mapper.java`, MapStruct | `backend` |
| Other Java service files | `backend` |

## Subagents

For isolated batch work — read `standards/subagents_guide.md` before picking one.

| Agent | Model | Use for |
|---|---|---|
| `code-reviewer` | Haiku | Fast style + obvious bug review (read-only) |
| `security-auditor` | Sonnet | OWASP-aligned security audit (read-only) |
| `test-writer` | Sonnet | Generate JUnit 5 tests for existing code |
| `migration-architect` | Opus | Java / Spring version upgrade planning |
| `jpa-reviewer` | Sonnet | Focused JPA/Hibernate review (N+1, equals/hashCode, cascades) |

## Not This File's Job

- Restating behavior rules → `behavioral_patterns.md`
- Restating change / commit / doc process → `workflow.md`
- Restating Java code style → `coding_standards.md`
- Full skill instructions → each skill's `SKILL.md`
- Full subagent contract → `standards/subagents_guide.md`
