# Microservice Quality Standard

Quality standard for assessing and improving the team's Java/Spring Boot microservices.
Based on lessons learned from upgrading user-service (Spring Boot 4, Java 21, AWS Cognito).

---

## 0. Audit Workflow (mandatory before scoring)

Service audits are stored in `{service}/docs/04_quality_audits/YYYY-MM-DD_audit.md`.

**Before any new audit, you MUST:**

1. **Read the latest audit** in `{service}/docs/04_quality_audits/` (by filename date).
   If the folder is empty — this is the first audit, proceed from scratch.
2. **Cross-check the "What's Done" section** of the previous audit — do NOT list anything from there as a gap in the new report without verifying. If it says "PII masking integrated in 11 files" — first run grep, do not blindly claim "no PII masking".
3. **Cross-check the "What's Left" section** — for each item, verify the current code state and mark:
   - ✅ fixed (move to "What's Done")
   - ⏳ in progress / partial
   - ❌ still actual
4. **Produce the new audit** based on the current code state, not general impressions.
5. **Save the new file** at `{service}/docs/04_quality_audits/YYYY-MM-DD_audit.md` with a link to the previous audit and the following sections:
   - Final score + detailed table for the 7 directions
   - What's Left (with priorities)
   - What's Done (explicit list — for the next auditor)
   - Change History (table: date → score → key change)
6. **Compare to previous**: in the conclusions, state which scores changed and why (fixes, regressions, re-evaluation).

**Why:** without cross-checking the previous audit, it's easy to record as gaps things the team has already done (real incident — `LogMaskingUtil`, `AdminLoginAttemptService`, and `internalUser` resilience config were all missed because they weren't verified by file).

---

## 1. Scoring Rubric

Score each aspect from 1 to 10. The average across the 7 directions is the overall score.

### 1.1 Architecture (weight: high)

| Score | Criteria |
|------|----------|
| 1-3 | God-classes, business logic in controllers, no layer separation |
| 4-6 | Layers exist but are violated (controller → repository directly, entities in API responses) |
| 7-8 | Clean controller/service/repository separation, DTO mapping, SRP in services |
| 9-10 | + Event-driven where appropriate, facades for complex flows, infrastructure logic moved out of controllers into services |

**Verify:**
- Controller does NOT contain business logic (HTTP concerns only)
- Controller does NOT contain infrastructure logic (cookie, headers → separate service)
- JPA entities are NOT returned in API responses (always DTO)
- A service over 300 lines is a decomposition candidate
- External SDK exceptions do NOT leak into the API layer (wrapped in business exceptions)
- Dependency direction: config/security do NOT depend on controller

### 1.2 Error Handling (weight: high)

| Score | Criteria |
|------|----------|
| 1-3 | No global handler, 500 with stack trace in response |
| 4-6 | GlobalExceptionHandler exists, but custom error format, SDK exceptions leak |
| 7-8 | ProblemDetail (RFC 7807), all exceptions wrapped, errorCode for frontend |
| 9-10 | + Structured validation errors, documented error codes, CircuitBreaker → 503 |

**Mandatory:**
- `@RestControllerAdvice` with ProblemDetail (RFC 7807)
- `errorCode` field in every error response (for the frontend)
- No SDK / infrastructure exception should reach the API layer
- Validation errors — return the offending fields, not just "Bad Request"
- `CallNotPermittedException` → HTTP 503 with a clear message

### 1.3 Data Access (weight: medium)

| Score | Criteria |
|------|----------|
| 1-3 | `FetchType.EAGER`, no indexes, `ddl-auto: update` |
| 4-6 | `FetchType.LAZY`, but N+1 issues, no `readOnly` transactions |
| 7-8 | `@EntityGraph` where needed, `readOnly = true`, migrations via Liquibase/Flyway |
| 9-10 | + Optimized batch operations, correct equals/hashCode contract on all entities |

**Verify:**
- All `@OneToMany` / `@ManyToMany` are `FetchType.LAZY`
- Methods that touch lazy collections use `@EntityGraph`
- Read-only operations use `@Transactional(readOnly = true)`
- `ddl-auto: none` or `validate` (NOT `update`!)
- Migrations via Liquibase or Flyway
- **equals/hashCode contract**: if equals is by `id`, then hashCode must be `getClass().hashCode()` (NOT `Objects.hash(field)`)

### 1.4 Resilience (weight: high)

| Score | Criteria |
|------|----------|
| 1-3 | No retry, no timeout, external calls without protection |
| 4-6 | Timeouts on HTTP clients, but no circuit breaker |
| 7-8 | Resilience4j circuit breaker + timeout on every external call; retry only where a repeat is safe |
| 9-10 | + timeout budget within the caller's deadline, unknown outcome on writes handled (pending + status check / reconciliation), compensation logic, rate limiting |

**Mandatory for every external call (HTTP, SDK, queue):**
- `@CircuitBreaker` — prevents cascading failures
- Timeout — never wait forever (client connect/read timeouts; `@TimeLimiter` only for `CompletionStage`)
- A clear business exception on failure. A fallback only for reads (stale/default data), never one that reports a failed write as success

**`@Retry` only where a repeat is safe:** idempotent calls (GET/PUT/DELETE) or writes carrying an idempotency key. Retry transient errors only (I/O, 5xx), never 4xx. Use exponential backoff. A retried non-idempotent POST/PATCH is a finding, not a plus. A timeout on a write is an unknown outcome: mark it pending and resolve it by status check, don't treat it as a failure (`standards/architecture.md` § Resilience).

**Note:** `@CircuitBreaker` on a public method protects all private calls inside it — Spring AOP only proxies public methods.

### 1.5 Observability (weight: high)

| Score | Criteria |
|------|----------|
| 1-3 | Only `log.info()`, plain text, no actuator |
| 4-6 | Actuator health, logging exists but plain text in prod |
| 7-8 | Structured logging (JSON) in prod, actuator health + metrics, PII masking |
| 9-10 | + Business metrics (Counter/Timer), distributed tracing (traceId/spanId), alerting |

**Mandatory:**
- `management.endpoints.web.exposure.include: health, info, metrics`
- Structured logging (ECS/Logstash JSON) for the prod profile
- PII masking in logs (email, phone, tokens)
- Business metrics: Counter for key operations, Timer for latency
- **Distributed tracing**: `micrometer-tracing-bridge-otel` — traceId/spanId in MDC and logs automatically
- Sampling: 1.0 in dev, 0.1 in prod (configured via `management.tracing.sampling.probability`)

### 1.6 Testing (weight: high)

| Score | Criteria |
|------|----------|
| 1-3 | No tests or <30% coverage |
| 4-6 | Unit tests exist but no integration tests, <60% coverage |
| 7-8 | Unit + Integration (Testcontainers), >75% line coverage |
| 9-10 | + E2E flow tests, branch coverage >70%, JaCoCo gate, Instancio, Spotless |

**Mandatory:**
- JUnit 5 + AssertJ + Mockito
- Integration tests with Testcontainers (NOT H2!)
- JaCoCo coverage gate: ≥78% line, ≥70% branch
- At least 1 E2E flow test (happy path through all layers)
- **Spotless** with Google Java Format — single code style, enforced in CI
- **Instancio** for test data generation — less boilerplate, randomized data uncovers hidden bugs

**Instancio best practices:**
- Create `Model<Entity>` for frequently used fixtures (ACTIVE_ADMIN, VERIFIED_USER)
- For fields with `@Email` — use `.generate(field(...), gen -> gen.net().email())`
- Do NOT replace AWS SDK builders with Instancio — those are builder-only and Instancio cannot construct them

### 1.7 Security (weight: high)

| Score | Criteria |
|------|----------|
| 1-3 | No authentication, secrets in code |
| 4-6 | JWT/OAuth2 exists, but no rate limiting, no brute-force protection |
| 7-8 | JWT + rate limiting + input validation + CORS |
| 9-10 | + MFA, token blacklist, account locking, HttpOnly cookies for tokens, secrets in env/vault |

**Verify:**
- Secrets via env variables / Secrets Manager (NOT in code/configs)
- Rate limiting on auth endpoints
- CORS correctly configured
- Input validation (`@Valid`, `@NotBlank`, `@Email`, custom validators)
- No SQL injection (parameterized JPA queries)
- **Refresh token in HttpOnly cookie** (NOT in JSON body) — XSS protection
- Cookie: `Secure=true` in prod, `SameSite` configurable (Strict/Lax for same-origin, None for cross-origin)
- `@Valid` is NOT duplicated on both interface and implementation (causes `ConstraintDeclarationException`)

---

## 2. Mandatory Checklist (must-have for every service)

### Architecture
- [ ] Controller → Service → Repository (strict layers)
- [ ] DTO mapping (MapStruct or manual), entities not in API
- [ ] Services ≤300 lines, otherwise decompose
- [ ] Infrastructure logic (cookie, headers) lives in dedicated services, not in controllers
- [ ] Config/Security do NOT depend on Controller (dependency direction)

### Error Handling
- [ ] `@RestControllerAdvice` + ProblemDetail (RFC 7807)
- [ ] `errorCode` property on every error response
- [ ] SDK exceptions wrapped into business exceptions at the service layer
- [ ] `CallNotPermittedException` → HTTP 503

### Data Access
- [ ] `FetchType.LAZY` on all collections
- [ ] `@EntityGraph` where lazy collections are accessed
- [ ] `@Transactional(readOnly = true)` on read operations
- [ ] Liquibase/Flyway migrations, `ddl-auto: none`
- [ ] equals/hashCode contract: same field on both sides (or `getClass().hashCode()` for id-based equality)

### Resilience
- [ ] `@CircuitBreaker` + timeout on every external call; `@Retry` only on idempotent or idempotency-keyed calls
- [ ] No fallback that turns a failed write into a success; timeout on a write → pending + status check
- [ ] Timeout on async operations (CompletableFuture, HTTP clients)
- [ ] Rate limiting on public endpoints (auth, registration)

### Observability
- [ ] Structured logging (JSON) for prod
- [ ] Actuator: health + metrics endpoints
- [ ] PII masking in logs
- [ ] Business metrics (Counter for operations, Timer for latency)
- [ ] Distributed tracing (micrometer-tracing-bridge-otel)

### Testing
- [ ] Unit tests for services (Mockito)
- [ ] Integration tests with Testcontainers
- [ ] At least 1 E2E flow test
- [ ] JaCoCo gate: ≥78% line, ≥70% branch
- [ ] Spotless with Google Java Format
- [ ] Instancio for test data generation

### Security
- [ ] JWT/OAuth2 authentication
- [ ] Rate limiting on auth endpoints
- [ ] Input validation (@Valid + custom validators)
- [ ] Secrets via env/vault
- [ ] Refresh token in HttpOnly cookie (not in body)
- [ ] Cookie SameSite/Secure configurable

### Code Quality
- [ ] No magic strings (use enums/constants)
- [ ] No `Thread.sleep` for retry (use Resilience4j)
- [ ] No fire-and-forget `CompletableFuture.runAsync` for notifications (use events)
- [ ] `@Valid` only in one place (interface OR implementation, not both)

---

## 3. Developer Level Mapping

| Level | Overall Score | Typical Markers |
|---------|-------------|---------------------|
| **Junior** | 1-4 | God-classes, no tests, secrets in code, no error handling |
| **Middle** | 5-6 | Layers exist but are violated, tests exist but no integration, custom error format |
| **Middle+** | 6-7 | Good structure, tests exist, but no resilience/observability/rate limiting |
| **Senior-** | 7-8 | Everything is in place but some aspects are mid-tier |
| **Senior** | 8-9 | Production-grade: RFC 7807, metrics, structured logging, E2E tests, resilience, tracing |
| **Staff** | 9-10 | + Cross-service architecture, OTLP export, performance testing, IaC, Instancio models |

---

## 4. Fix Priority Order

When a service scores below 7, fix issues in this order:

1. **Error handling** → ProblemDetail, wrap SDK exceptions (fast, high impact)
2. **Resilience** → circuit breaker + timeouts on external calls, retries where a repeat is safe (medium effort, critical for prod)
3. **Testing** → JaCoCo gate + Spotless + at least 1 E2E test (medium effort, prevents regressions)
4. **Observability** → structured logging + metrics + tracing (low effort, high impact in prod)
5. **Data Access** → @EntityGraph, readOnly transactions, equals/hashCode (low effort, improves performance)
6. **Security** → rate limiting, HttpOnly cookies, SameSite config (low effort, improves security)
7. **Test infrastructure** → Instancio models for entities (medium effort, reduces boilerplate)
8. **Architecture** → decompose god-classes, move infra logic out of controllers (high effort, do last)

---

## 5. Lessons Learned (user-service)

Lessons extracted while improving user-service from 8.3 to 8.8:

| Problem | Fix | Lesson |
|----------|---------|------|
| `AdminEntity.hashCode()` by email, equals by id | `getClass().hashCode()` | Always verify the equals/hashCode contract — violation breaks HashSet/HashMap silently |
| `SecurityConfig` depended on `AdminAuthController` | Cookie logic moved to `AdminRefreshTokenCookieService` | Infrastructure logic in a controller is an antipattern; static methods on a controller are a code smell |
| `@Valid` on a parameter in both interface and implementation | Removed from the implementation, kept `@Validated` on the class | Hibernate Validator throws `ConstraintDeclarationException` on duplication |
| No distributed tracing | `micrometer-tracing-bridge-otel` + config | Spring Boot 4 auto-configures everything — adding a single dependency is enough |
| Instancio generated invalid emails | `.generate(field(::getEmail), gen -> gen.net().email())` | For fields with `@Email` validation — always specify the email generator |
| Spotless reformatted 261 files | Add Spotless at the start of a project | The later you add a formatter, the more noise it creates in git blame |
| Circuit breaker "doesn't cover" private methods | Spring AOP only proxies public methods → private calls happen inside | No need for CB on every private method — covering the public entry point is enough |
