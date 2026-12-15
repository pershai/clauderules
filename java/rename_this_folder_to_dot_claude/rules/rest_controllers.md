---
paths:
  - "**/*Controller.java"
  - "**/*ControllerAdvice.java"
  - "**/*ExceptionHandler.java"
  - "**/controller/**/*.java"
---

# REST Controller Patterns (Spring Boot)

Rules for designing Spring REST controllers. Pairs with `rules/dto_patterns.md` (request/response shapes), `rules/mapper_patterns.md` (entity↔DTO mapping), and `rules/api_docs.md` (OpenAPI/SpringDoc).

A controller is HTTP plumbing. Keep business logic OUT of it.

---

## 1. Standard CRUD Controller Skeleton

```java
@RestController
@RequestMapping("/api/v1/owners")
@RequiredArgsConstructor
@Validated
public class OwnerController {

    private final OwnerService service;

    @GetMapping
    public PagedModel<OwnerSummaryDto> list(
        @PageableDefault(size = 20) Pageable pageable,
        @RequestParam(required = false) String city) {
        return new PagedModel<>(service.search(city, pageable));
    }

    @GetMapping("/{id}")
    public OwnerDetailDto get(@PathVariable Long id) {
        return service.findById(id);
    }

    @PostMapping
    public ResponseEntity<OwnerDetailDto> create(@Valid @RequestBody CreateOwnerRequest request) {
        OwnerDetailDto created = service.create(request);
        URI location = ServletUriComponentsBuilder
            .fromCurrentRequest()
            .path("/{id}")
            .buildAndExpand(created.id())
            .toUri();
        return ResponseEntity.created(location).body(created);   // 201 + Location header
    }

    @PutMapping("/{id}")
    public OwnerDetailDto update(
        @PathVariable Long id,
        @Valid @RequestBody UpdateOwnerRequest request) {
        return service.update(id, request);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@PathVariable Long id) {
        service.delete(id);
    }
}
```

### Rules from this skeleton

| Element | Why |
|---|---|
| `@RestController` | Combines `@Controller` + `@ResponseBody` |
| `@RequestMapping("/api/v1/owners")` | Versioned base path; plural resource name |
| `@RequiredArgsConstructor` | Constructor injection of `final` fields (no field injection) |
| `@Validated` on class | Enables method-level validation for path/request params |
| `@Valid` on `@RequestBody` | Triggers Bean Validation on the DTO |
| `@PageableDefault` | Page size has a default to prevent huge fetches |
| `ResponseEntity.created(uri).body(dto)` on POST | `201 Created` + `Location` header pointing to new resource (REST canonical) |
| `@ResponseStatus(NO_CONTENT)` on DELETE | `204` — no body for successful delete |
| Controller returns DTOs, not entities | Layer separation (see `rules/dto_patterns.md` §12) |
| `ServletUriComponentsBuilder.fromCurrentRequest()` for Location | Builds URI relative to current request — survives reverse-proxy / context-path changes |

---

## 2. Versioning Strategy

### URL-versioned (default)

```
/api/v1/owners
/api/v2/owners
```

Pros: explicit, easy to grep, simple routing.

### Header-versioned (advanced)

```
Accept: application/vnd.example.v2+json
```

Pros: URL stays clean.
Cons: harder to curl/test; needs custom handler.

**Default: URL versioning** for most projects.

### When to bump version (breaking change)

| Change | Breaking? |
|---|---|
| Add optional field to request | No |
| Add field to response | No (consumers ignore unknown) |
| Remove field from response | Yes |
| Rename field | Yes |
| Change field type | Yes |
| Add new endpoint | No |
| Remove endpoint | Yes |
| Change validation to stricter | Yes |
| Change validation to looser | No |

---

## 3. HTTP Method & Status Code Cheatsheet

| Method | Idempotent | Status (success) | Use for |
|---|---|---|---|
| `GET /resource` | Yes | `200 OK` | List |
| `GET /resource/{id}` | Yes | `200 OK` / `404` | Single read |
| `POST /resource` | No | `201 Created` | Create (return new entity) |
| `POST /resource/{id}/action` | No | `200 OK` / `202 Accepted` | Custom action (non-CRUD) |
| `PUT /resource/{id}` | Yes | `200 OK` / `204` | Full replace |
| `PATCH /resource/{id}` | No | `200 OK` / `204` | Partial update |
| `DELETE /resource/{id}` | Yes | `204 No Content` | Delete |

### Status codes for errors

| Code | When |
|---|---|
| `400 Bad Request` | Validation failure, malformed JSON |
| `401 Unauthorized` | Not authenticated |
| `403 Forbidden` | Authenticated but no permission |
| `404 Not Found` | Resource doesn't exist |
| `409 Conflict` | State conflict (duplicate, version mismatch) |
| `410 Gone` | Permanently removed |
| `422 Unprocessable Entity` | Validation failure (alternative to 400) |
| `429 Too Many Requests` | Rate limited |
| `500 Internal Server Error` | Unexpected error |
| `503 Service Unavailable` | Circuit breaker open / downstream down |

---

## 4. Error Format — RFC 7807 ProblemDetail

Spring Boot 3+ has built-in `ProblemDetail` support. Use `@RestControllerAdvice`:

```java
@RestControllerAdvice
public class GlobalExceptionHandler {

    @ExceptionHandler(OwnerNotFoundException.class)
    public ProblemDetail handleNotFound(OwnerNotFoundException ex) {
        ProblemDetail problem = ProblemDetail.forStatusAndDetail(
            HttpStatus.NOT_FOUND, ex.getMessage());
        problem.setType(URI.create("urn:problem-type:owner-not-found"));
        problem.setTitle("Owner not found");
        problem.setProperty("errorCode", "OWNER_NOT_FOUND");
        problem.setProperty("traceId", MDC.get("traceId"));    // for support correlation
        return problem;
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ProblemDetail handleValidation(MethodArgumentNotValidException ex) {
        ProblemDetail problem = ProblemDetail.forStatus(HttpStatus.BAD_REQUEST);
        problem.setTitle("Validation failed");
        problem.setProperty("errorCode", "VALIDATION_FAILED");
        Map<String, String> errors = ex.getFieldErrors().stream()
            .collect(Collectors.toMap(
                FieldError::getField,
                FieldError::getDefaultMessage,
                (a, b) -> a));
        problem.setProperty("fieldErrors", errors);
        return problem;
    }

    @ExceptionHandler(CallNotPermittedException.class)
    public ProblemDetail handleCircuitBreaker(CallNotPermittedException ex) {
        ProblemDetail problem = ProblemDetail.forStatus(HttpStatus.SERVICE_UNAVAILABLE);
        problem.setTitle("Service temporarily unavailable");
        problem.setProperty("errorCode", "CIRCUIT_OPEN");
        return problem;
    }
}
```

### Required properties

| Property | Why |
|---|---|
| `status` | HTTP code |
| `title` | Short, human-readable |
| `detail` | Detailed message |
| `type` (URI) | Problem type identifier — opaque by default, see caveat below |
| `instance` (URI) | Per-request URL |
| **`errorCode`** | Stable string for frontend to switch on (REQUIRED — title/detail are not stable) |
| **`traceId`** | From MDC; lets frontend / support correlate the error with backend logs |

**`type` is an identifier, not a promise of a link.** Default to a URN (`urn:problem-type:<slug>`,
as above) — a URN can never be mistaken for a real address, so nobody is tempted to swap in your
production domain. If a project genuinely wants a dereferenceable `https://` URL (some teams publish
per-error-type docs pages for API consumers), that's a deliberate choice to make explicitly — verify
the URL actually resolves to something before shipping it, and never carry an example domain
(`api.example.com` or otherwise) into production code unchanged. A `type` that points nowhere is a
broken contract the moment a client tries to follow it.

### Trace ID propagation

Micrometer Tracing (`micrometer-tracing-bridge-otel` per `standards/microservice_quality_standard.md` §1.5) automatically puts `traceId` and `spanId` in MDC for every request. Read it in the handler:

```java
problem.setProperty("traceId", MDC.get("traceId"));
problem.setProperty("spanId", MDC.get("spanId"));   // optional
```

Frontend stores the `traceId` from error responses and includes it in support tickets. Backend logs are searchable by trace_id → instant correlation.

### Handler base class to deduplicate trace_id setting

```java
@RestControllerAdvice
public class GlobalExceptionHandler {

    private ProblemDetail build(HttpStatus status, String title, String errorCode, String detail) {
        ProblemDetail problem = ProblemDetail.forStatusAndDetail(status, detail);
        problem.setTitle(title);
        problem.setProperty("errorCode", errorCode);
        problem.setProperty("traceId", MDC.get("traceId"));
        return problem;
    }

    @ExceptionHandler(OwnerNotFoundException.class)
    public ProblemDetail handleNotFound(OwnerNotFoundException ex) {
        return build(HttpStatus.NOT_FOUND, "Owner not found", "OWNER_NOT_FOUND", ex.getMessage());
    }

    @ExceptionHandler(ObjectOptimisticLockingFailureException.class)
    public ProblemDetail handleConcurrent(ObjectOptimisticLockingFailureException ex) {
        return build(HttpStatus.CONFLICT, "Concurrent modification", "CONCURRENT_MODIFICATION",
            "This resource was updated by another user. Reload and try again.");
    }
    // ... etc.
}
```

### Errors are not cached

A CDN or reverse proxy may keep an error response and serve it after the cause is fixed: a cached 404 or 503 keeps answering after the resource exists or the dependency is back. Every error response carries `Cache-Control: no-store`. Spring Security already sends `no-cache, no-store, max-age=0, must-revalidate` on responses that have no cache headers of their own. Without Spring Security, or with its cache headers turned off, the handler sets it:

```java
@ExceptionHandler(OwnerNotFoundException.class)
public ResponseEntity<ProblemDetail> handleNotFound(OwnerNotFoundException ex) {
    return ResponseEntity.status(HttpStatus.NOT_FOUND)
        .cacheControl(CacheControl.noStore())
        .body(build(HttpStatus.NOT_FOUND, "Owner not found", "OWNER_NOT_FOUND", ex.getMessage()));
}
```

Cache headers that allow caching (`CacheControl.maxAge(...)`) go on a success only. The same holds for an application cache: `@Cacheable` keeps a real result, never a fallback or an empty value returned in place of a failure. A method that throws is not cached, so let the failure throw.

See `standards/microservice_quality_standard.md` §1.2 for full Error Handling rubric.

---

## 5. Pagination (Boot 3.2+)

### Use `PagedModel<T>`

Spring Boot 3.2+ introduces `org.springframework.data.web.PagedModel` — a stable, HAL-friendly wrapper:

```java
@GetMapping
public PagedModel<OwnerSummaryDto> list(@PageableDefault(size = 20) Pageable pageable) {
    Page<OwnerSummaryDto> page = service.findAll(pageable);
    return new PagedModel<>(page);
}
```

Response shape:
```json
{
  "content": [...],
  "page": {
    "size": 20,
    "number": 0,
    "totalElements": 142,
    "totalPages": 8
  }
}
```

### Why NOT return `Page<T>` directly

Spring's default `Page<T>` serialization is **unstable across versions** — fields renamed in Boot 3.x. Don't expose it as your public API.

### `@PageableDefault`

Always set sensible defaults:
```java
@PageableDefault(size = 20, sort = "createdAt", direction = Sort.Direction.DESC)
```

Without defaults, consumers can request `?size=10000` and you'll OOM.

### Cap maximum page size

In `application.yml`:
```yaml
spring:
  data:
    web:
      pageable:
        max-page-size: 100
        default-page-size: 20
        one-indexed-parameters: false   # ?page=0 (default)
```

---

## 6. Validation

### Bean Validation on request body

```java
@PostMapping
public OwnerDetailDto create(@Valid @RequestBody CreateOwnerRequest req) {
    return service.create(req);
}
```

`@Valid` triggers Bean Validation. Failures → `MethodArgumentNotValidException` → handled by `@RestControllerAdvice` (§4).

### Validation on path / query params

```java
@RestController
@Validated     // ← required at class level for method param validation
public class OwnerController {

    @GetMapping("/{id}")
    public OwnerDetailDto get(@PathVariable @Min(1) Long id) {
        return service.findById(id);
    }

    @GetMapping
    public PagedModel<OwnerSummaryDto> search(
        @RequestParam @Size(max = 100) String city,
        @RequestParam @Min(0) int page) {
        return service.search(city, page);
    }
}
```

Forgetting `@Validated` on the class → path/query validation silently skipped.

### See `rules/dto_patterns.md` §4 for DTO validation conventions

---

## 7. Jackson Configuration (version-gated)

### Spring Boot 3.x — Jackson 2 (`com.fasterxml.jackson.*`)

```java
@Configuration
public class JacksonConfig {

    @Bean
    public Jackson2ObjectMapperBuilderCustomizer jsonCustomizer() {
        return builder -> builder
            .serializationInclusion(JsonInclude.Include.NON_NULL)
            .featuresToDisable(SerializationFeature.WRITE_DATES_AS_TIMESTAMPS)
            .featuresToEnable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES);
    }
}
```

### Spring Boot 4.x — Jackson 3 (`tools.jackson.*`)

```java
// import tools.jackson.*  — different package!
```

When upgrading Boot, the Jackson package changes. Imports break — fix is mechanical but easy to miss.

### Standard config

| Setting | Why |
|---|---|
| `NON_NULL` | Don't emit `"field": null` (cleaner) |
| Disable `WRITE_DATES_AS_TIMESTAMPS` | ISO-8601 strings, not numeric epochs |
| Enable `FAIL_ON_UNKNOWN_PROPERTIES` (requests to our API) | An unknown field is a 400, not silently dropped. A misspelt `"amout"`, or a field the client believes we honour, would otherwise be processed as if absent. Spring's builder disables it by default, so set it explicitly (above, or `spring.jackson.deserialization.fail-on-unknown-properties: true`) |
| `@JsonIgnoreProperties(ignoreUnknown = true)` on DTOs of responses we *consume* | Tolerant reader for other services. The global setting applies to `RestClient` too, and the provider may add fields |

The 400 arrives as `HttpMessageNotReadableException`. Map it in the `@RestControllerAdvice` to a ProblemDetail that names the field, without echoing the payload.

---

## 8. Controller Patterns: What Belongs Here

### ✅ Belongs in controller

- HTTP-level concerns (path mapping, headers, status codes)
- Request validation (`@Valid`)
- Calling service
- Mapping response to status code
- Authentication / authorization annotations (`@PreAuthorize`)

### ❌ Does NOT belong in controller

- Business logic (move to service)
- DB queries (move to repository, called by service)
- DTO ↔ entity mapping (move to mapper, called by service)
- Multi-step transactions (move to service)
- Cookie / token handling beyond standard auth → separate component (see Java's `AdminRefreshTokenCookieService` pattern)
- Long-running async work → fire event or job, return `202 Accepted`

Smell: controller methods > 10 lines, or controllers > 200 lines.

---

## 9. Idempotency

### POST endpoints that create resources

Accept an `Idempotency-Key` header for retry safety. Make it **required** where a duplicate costs money or creates a visible duplicate (payments, orders, transfers):

```java
@PostMapping
public ResponseEntity<OwnerDetailDto> create(
    @RequestHeader("Idempotency-Key") String idempotencyKey,
    @Valid @RequestBody CreateOwnerRequest req) {

    return service.createIdempotent(idempotencyKey, req);   // replays the stored status + body
}
```

Service side: **claim the key atomically before processing.** "Look up, then process" lets two concurrent retries both miss and both run.

1. Claim: `SET idem:{key} IN_PROGRESS NX EX 86400` (Redis) or an insert into a table with a unique key. If the key exists: finished → return the stored response (same status); still in progress → `409 Conflict`.
2. Store a hash of the request body with the key. The same key with a different body → `422`.
3. Process, save the response (status + body) under the key, return it.
4. Failed *before* any side effect → delete the claim so the client can retry. Failed *after* one (e.g. the charge was sent) → keep it. That outcome is resolved by a status check, not by running again.

---

## 10. Rate Limiting

For public endpoints (auth, signup):

```java
@PostMapping("/login")
@RateLimiter(name = "loginEndpoint")    // Resilience4j annotation
public TokenResponse login(@Valid @RequestBody LoginRequest req) {
    return service.login(req);
}
```

Configure in application.yml:
```yaml
resilience4j:
  ratelimiter:
    instances:
      loginEndpoint:
        limit-for-period: 5
        limit-refresh-period: 1m
        timeout-duration: 0
```

When exceeded → `RequestNotPermitted` → translate to `429 Too Many Requests` in `@RestControllerAdvice`.

---

## 11. Security Decoration

```java
@PreAuthorize("hasRole('ADMIN')")
@DeleteMapping("/{id}")
public void delete(@PathVariable Long id) {
    service.delete(id);
}

@PreAuthorize("@ownerSecurity.canUpdate(authentication, #id)")
@PutMapping("/{id}")
public OwnerDetailDto update(@PathVariable Long id, @Valid @RequestBody UpdateOwnerRequest req) {
    return service.update(id, req);
}
```

- Role checks: `@PreAuthorize("hasRole('...')")` — coarse
- Resource-level: custom bean expressions — fine-grained

See `standards/microservice_quality_standard.md` §1.7 for security rubric.

---

## 12. Optimistic Concurrency via ETags (when to use)

`@Version` in JPA (per `rules/jpa_patterns.md` §8) prevents lost updates at the **DB layer**. ETags extend the same guarantee to the **HTTP layer** — the consumer states "I'm updating the version I previously read".

### When ETags ARE worth the complexity

✅ Use ETag + `If-Match` when:
- **Shared-edit** resources (multiple users edit the same record concurrently — wiki, docs, configuration)
- **Multi-step workflows** where the client builds up changes over time
- **Public APIs** with many client implementations (you can't assume they retry correctly)

### When ETags are overkill

❌ Don't bother with HTTP ETags when:
- **Single-owner** resources (user only edits own profile — concurrent edit is rare and benign)
- **Machine-to-machine** internal APIs (you control both sides; `@Version` in DB + 409 response is enough)
- **Append-only** resources (no update semantics)

### Pattern: read with ETag

```java
@GetMapping("/{id}")
public ResponseEntity<OwnerDetailDto> get(@PathVariable Long id) {
    OwnerDetailDto owner = service.findById(id);
    return ResponseEntity.ok()
        .eTag(String.valueOf(owner.version()))         // version from JPA @Version
        .body(owner);
}
```

Response includes:
```
ETag: "3"
```

### Pattern: write with If-Match

```java
@PutMapping("/{id}")
public OwnerDetailDto update(
    @PathVariable Long id,
    @RequestHeader("If-Match") String ifMatch,
    @Valid @RequestBody UpdateOwnerRequest request) {

    Long expectedVersion = Long.parseLong(ifMatch.replace("\"", ""));
    return service.update(id, expectedVersion, request);
}
```

Service-side:
```java
@Transactional
public OwnerDetailDto update(Long id, Long expectedVersion, UpdateOwnerRequest req) {
    Owner owner = repository.findById(id).orElseThrow(...);
    if (!Objects.equals(owner.getVersion(), expectedVersion)) {
        throw new PreconditionFailedException("Version mismatch — reload the resource");
    }
    mapper.updateEntity(req, owner);
    return mapper.toDto(owner);   // Hibernate will bump version on flush
}
```

Or rely on `@Version` to throw `ObjectOptimisticLockingFailureException` and map it to `412 Precondition Failed` (instead of `409 Conflict`) when the request had an `If-Match` header.

### Status codes

| Scenario | Response |
|---|---|
| `If-Match` matches current version | `200 OK` (with updated representation) |
| `If-Match` does NOT match | `412 Precondition Failed` (+ ProblemDetail with current version) |
| Missing `If-Match` on PUT | Either `428 Precondition Required` (strict) OR proceed without optimistic check (lenient) |

### Decision: strict (428) or lenient?

```
Is data integrity critical for ALL writers (including buggy clients)?
    │
    ├── YES → Require If-Match → 428 if missing
    │
    └── NO → Accept writes without If-Match → still use @Version as last line of defense (409 on mismatch)
```

For most APIs, **lenient** is fine — the `@Version` in JPA still catches lost updates at DB level. ETag layer is for clients that opt into stronger guarantees.

### Handler

```java
@ExceptionHandler(PreconditionFailedException.class)
public ProblemDetail handlePreconditionFailed(PreconditionFailedException ex) {
    ProblemDetail problem = ProblemDetail.forStatus(HttpStatus.PRECONDITION_FAILED);
    problem.setTitle("Stale resource version");
    problem.setProperty("errorCode", "STALE_VERSION");
    problem.setProperty("traceId", MDC.get("traceId"));
    return problem;
}
```

### Don't pair ETag with PATCH (usually)

PATCH already implies "partial update" — combining with strict optimistic concurrency is overkill. If you genuinely need both, document carefully.

---

## 13. OpenAPI / SpringDoc Annotations

Document the API for consumers:

```java
@Operation(
    summary = "Get owner by ID",
    description = "Returns full owner details including pets"
)
@ApiResponses({
    @ApiResponse(responseCode = "200", description = "Owner found"),
    @ApiResponse(responseCode = "404", description = "Owner not found",
                 content = @Content(schema = @Schema(implementation = ProblemDetail.class)))
})
@GetMapping("/{id}")
public OwnerDetailDto get(@PathVariable Long id) {
    return service.findById(id);
}
```

See `rules/api_docs.md` for full SpringDoc conventions.

---

## 14. Common Anti-Patterns

| Antipattern | Why bad | Fix |
|---|---|---|
| Returning entity from controller | Lazy load, schema leak | Always DTO |
| `@Autowired` field injection | Hidden dependencies, untestable | Constructor injection (Lombok `@RequiredArgsConstructor`) |
| Business logic in controller | Layer mixing, untestable | Move to service |
| Default `200 OK` on POST create | Should be `201 Created` | `@ResponseStatus(CREATED)` |
| Default `200 OK` on DELETE | Should be `204 No Content` | `@ResponseStatus(NO_CONTENT)` |
| Returning `Page<T>` directly | Unstable serialization | Wrap in `PagedModel<T>` |
| No `@PageableDefault` size cap | Consumer requests `size=10000` → OOM | Always set defaults + max in `application.yml` |
| `@Validated` missing on class | Method param validation silently skipped | Always `@Validated` for path/query validation |
| Custom error format | Each frontend handles differently | RFC 7807 `ProblemDetail` |
| Missing `errorCode` in error response | Frontend can't switch on it programmatically | Always include `errorCode` |
| No `@RestControllerAdvice` | Exceptions leak stack traces | Global handler with ProblemDetail |
| Hardcoded URL paths in tests | Refactor renames break tests | Reference controller class via Spring's MockMvc URI builder |
| Many endpoints in one controller (>10) | God controller | Split by sub-resource |
| Mixing API versions in one controller | Confusing path | Separate `OwnerControllerV1` / `OwnerControllerV2` |
| Long-running synchronous endpoint (>5s) | Client timeouts, retries amplify load | Return `202 Accepted` + polling endpoint OR webhook |
| Forgetting `@Valid` on `@RequestBody` | Bean Validation silently skipped | Always `@Valid` |
| Path parameter as `String` when it's actually `Long` | Loose typing | Use the correct type — Spring parses automatically |
| `@ResponseStatus(CREATED)` + return DTO directly | No `Location` header → REST canon violation | `ResponseEntity.created(uri).body(dto)` |
| No `traceId` in error responses | Can't correlate frontend complaint with backend logs | `problem.setProperty("traceId", MDC.get("traceId"))` |
| ETag layer on every endpoint (cargo cult) | Complexity without benefit | Use ETag for shared-edit / public APIs only; `@Version` alone for internal |

---

## 15. Testing Controllers

```java
@WebMvcTest(OwnerController.class)
class OwnerControllerTest {

    @Autowired MockMvc mockMvc;
    @MockBean OwnerService service;

    @Test
    void get_returns200_whenFound() throws Exception {
        when(service.findById(1L)).thenReturn(new OwnerDetailDto(1L, "Alice", ...));

        mockMvc.perform(get("/api/v1/owners/1"))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.id").value(1))
            .andExpect(jsonPath("$.firstName").value("Alice"));
    }

    @Test
    void create_returns400_whenValidationFails() throws Exception {
        mockMvc.perform(post("/api/v1/owners")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"firstName\":\"\"}"))
            .andExpect(status().isBadRequest())
            .andExpect(jsonPath("$.errorCode").value("VALIDATION_FAILED"));
    }
}
```

- `@WebMvcTest` — slice test, loads only the controller layer
- Mock the service — controllers shouldn't be tested through to DB
- Assert status codes AND response body structure (`jsonPath`)
- Test validation failure paths explicitly

---

## 16. References

- `rules/dto_patterns.md` — request/response DTO design
- `rules/mapper_patterns.md` — DTO ↔ entity mapping
- `rules/jpa_patterns.md` — why never return entities
- `rules/api_docs.md` — SpringDoc / OpenAPI annotations
- `standards/microservice_quality_standard.md` §1.2 — Error Handling rubric
- [Spring REST docs](https://docs.spring.io/spring-framework/reference/web/webmvc.html)
- [RFC 7807 ProblemDetail](https://datatracker.ietf.org/doc/html/rfc7807)
