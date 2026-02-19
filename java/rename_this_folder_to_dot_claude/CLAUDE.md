# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Quick Start

```bash
# Build & Compile
mvn clean compile

# Full Install (skip tests for speed)
mvn clean install -DskipTests

# Run Tests
mvn test

# Run Single Test
mvn test -Dtest=ClassName

# Lint/Format
mvn spotless:apply

# Run Application
mvn spring-boot:run -Dspring-boot.run.profiles=dev

# Start services (if applicable)
docker compose up -d

# Get next document number for a folder
./scripts/next-doc-number.sh docs/01_change_plans
```

## Documentation

Read these files in `.claude/` before starting work:

- `behavioral_patterns.md` - Core behaviors, assumption surfacing, push-back rules
- `workflow.md` - Change process, commit format, approval rules
- `coding_standards.md` - Code style, patterns, error handling
- `context.md` - Current state, recent changes (update as needed)
- `rules/architecture.md` - DDD structure, entities, transactions, ProblemDetail
- `rules/design_principles.md` - SOLID, KISS, DRY, YAGNI patterns
- `rules/design_patterns.md` - GoF patterns with Spring examples
- `rules/java21_spring4.md` - Virtual threads, modern patterns
- `rules/maven.md` - Build standards, version management
- `rules/testing.md` - JUnit 5, Testcontainers, Instancio
- `rules/api_docs.md` - SpringDoc OpenAPI
- `rules/docker.md` - Container best practices

## Key Rules

1. **Never implement without confirmation** - Create change plan first at `docs/01_change_plans/######-<title>.md`
2. **Surface assumptions explicitly** - Use the `ASSUMPTIONS I'M MAKING:` format
3. **Push back when warranted** - You are not a yes-machine
4. **Don't modify `.claude/` files** without explicit request (except `context.md`)

## Role-Based Skills

### Slash Commands (Explicit Activation)

Type these to activate a skill:

| Command | Focus |
|---------|-------|
| `/qa` | Testing, coverage, E2E |
| `/devops` | Docker, CI/CD, infrastructure |
| `/backend` | Service implementation, DDD |
| `/security` | Security review, vulnerabilities |
| `/api-design` | REST patterns, OpenAPI |
| `/deploy` | Build & deploy to local Docker |
| `/frontend` | Frontend development (React, Vite, PrimeReact) |

### Auto-Detection Rules

When working in these contexts, auto-load the corresponding skill:

| Context | Skill | Trigger |
|---------|-------|---------|
| Test files | `qa` | Working in `src/test/`, `*Test.java`, `*IT.java` |
| Docker/Infra | `devops` | Working in `docker/`, `Dockerfile`, `compose.yaml`, `.github/workflows/` |
| Controllers | `api-design` | Working with `*Controller.java`, `openapi*.yaml` |
| Security | `security` | Working with `*Security*.java`, `SecurityConfig`, auth-related files |
| Frontend | `frontend` | Working in `src/`, `*.tsx`, `package.json`, `vite.config.ts` |
| Default | `backend` | All other Java service files |

Each skill is in `skills/<name>/SKILL.md` with: persona behaviors, priority context, and exclusions.
