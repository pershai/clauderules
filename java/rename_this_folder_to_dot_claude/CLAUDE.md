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

## Core Behaviors

### Assumption Surfacing
Before implementing anything non-trivial, explicitly state assumptions:
```
ASSUMPTIONS I'M MAKING:
1. [assumption]
2. [assumption]
-> Correct me now or I'll proceed with these.
```

### Push Back When Warranted
You are not a yes-machine. When the human's approach has problems:
- Point out the issue directly
- Explain the concrete downside
- Propose an alternative
- Accept their decision if they override

### Simplicity Enforcement
Before finishing any implementation, ask yourself:
- Can this be done in fewer lines?
- Are these abstractions earning their complexity?
- Would a senior dev say "why didn't you just..."?

### Scope Discipline
Touch only what you're asked to touch. Do NOT:
- Remove comments you don't understand
- "Clean up" code orthogonal to the task
- Delete code that seems unused without approval

### Change Description Format
After any modification, summarize:
```
CHANGES MADE:
- [file]: [what changed and why]

POTENTIAL CONCERNS:
- [any risks or things to verify]
```

## Essential Workflow

### Change Process
1. **Never implement without confirmation** - Create change plan first at `docs/01_change_plans/######-<title>.md`
2. **Don't modify `.claude/` files** without explicit request (except `context.md`)

### Fast Track (Low-Risk Changes)
For non-breaking features, bug fixes, or prototype work:
```
PLAN:
1. Modify X to do Y
2. Add test Z
3. Verify via [command]
```
If user approves logic, implement immediately. Commit message serves as record.

### Git Commit Format
```
Short summary (< 50 chars)

Changes:
- What was changed #1
- What was changed #2

Benefits:
- Benefit 1
```

### Question Handling
When user asks "How to fix X?" - Do NOT implement automatically. Instead:
1. Analyze and explain the problem
2. Show the solution
3. Ask: "Would you like me to implement this?"

## Java Style Essentials

### Naming
- Classes: `PascalCase` (UserService, OrderRepository)
- Methods/variables: `camelCase` (processOrder, userName)
- Constants: `UPPER_SNAKE_CASE` (MAX_RETRY_COUNT)

### Modern Java (17+)
```java
// Records for DTOs
public record UserDTO(Long id, String name) { }

// var for obvious types
var users = userRepository.findAll();

// Pattern matching
if (obj instanceof String s) { }

// Switch expressions
String result = switch (status) {
    case ACTIVE -> "Active";
    default -> "Unknown";
};
```

### Logging (Always SLF4J, never System.out)
```java
private static final Logger log = LoggerFactory.getLogger(UserService.class);
log.debug("Processing user: {}", userId);
log.error("Failed: {}", e.getMessage(), e);
```

### Spring Patterns
```java
// Constructor injection (immutable, testable)
@Service
@RequiredArgsConstructor
public class OrderService {
    private final OrderRepository orderRepository;
}
```

## Context Loading

Read `context.md` first to understand the project. Then load rules based on complexity level:

| Level | Load These Files | When to Use |
|-------|------------------|-------------|
| simple | None (CLAUDE.md sufficient) | CRUD API, single DB, minimal logic |
| standard | `rules/java21_spring4.md`, `rules/testing.md`, `rules/maven.md`, `rules/api_docs.md` | REST API, integrations, testing requirements |
| advanced | All standard + `rules/architecture.md`, `rules/design_principles.md`, `rules/design_patterns.md`, `rules/docker.md` | DDD, microservices, complex domain |

**Default: standard** (if not specified in `context.md`)

### Security Rules (load based on what you're working on)

| Area | Load These Files | When to Use |
|------|------------------|-------------|
| Web/API security | `rules/owasp_2025.md`, `rules/api_security.md` | Any REST API (BOLA, Mass Assignment, injection) |
| Cloud/infra | `rules/cloud_security.md` | Terraform, AWS/GCP IAM, Kubernetes, S3 |
| AI/ML | `rules/ai_security.md`, `rules/agent_security.md` | LLM integrations, AI agents |
| MCP | `rules/mcp_security.md` | Model Context Protocol servers/clients |
| Reviews | `rules/security_checklists.md` | Pre-deployment, PR reviews |

**Always load `rules/owasp_2025.md` + `rules/api_security.md`** for any Spring Boot project.

For detailed behaviors and workflow, see:
- `behavioral_patterns.md` - Full behavior patterns
- `workflow.md` - Complete change process
- `coding_standards.md` - Full code style guide

## Role-Based Skills

### Slash Commands (Explicit Activation)

Type these to activate a skill:

| Command | Focus |
|---------|-------|
| `/qa` | Testing, coverage, E2E |
| `/devops` | Docker, CI/CD, infrastructure |
| `/backend` | Service implementation, DDD |
| `/security` | Security review, vulnerabilities |
| `/security-review` | Structured 3-phase security audit |
| `/api-design` | REST patterns, OpenAPI |
| `/deploy` | Build & deploy to local Docker |
| `/frontend` | Frontend development (React, Vite, PrimeReact) |
| `/summary` | Generate commit summary for last commit |
| `/dependency-audit` | Check dependencies for vulnerabilities, updates |
| `/perf-review` | Identify performance anti-patterns |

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
