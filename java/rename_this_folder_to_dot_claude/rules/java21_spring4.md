---
paths:
  - "**/*.java"
  - "**/application*.yml"
  - "**/application*.yaml"
  - "**/application*.properties"
---

# Java 21 & Spring Boot 4+ Standards

## Virtual Threads

Enable in `application.yml`:

```yaml
spring:
  threads:
    virtual:
      enabled: true
```

### Usage Guidelines

| Use Case | Recommendation |
|----------|----------------|
| Standard blocking I/O | Virtual Threads (default) |
| CPU-bound work | Platform threads |
| Complex async orchestration | `CompletableFuture` |
| Streaming data | Reactive (WebFlux) |

```java
// Prefer Virtual Threads over @Async for simple async
ExecutorService executor = Executors.newVirtualThreadPerTaskExecutor();

CompletableFuture<Result> future = CompletableFuture.supplyAsync(
    () -> expensiveOperation(),
    executor
).orTimeout(30, TimeUnit.SECONDS);
```

## Modern Java Features

### Sealed Classes (Domain Hierarchies)

```java
public sealed interface PaymentMethod 
    permits CreditCard, BankTransfer, DigitalWallet {
}

public record CreditCard(String cardNumber, String cvv) implements PaymentMethod {}
public record BankTransfer(String iban) implements PaymentMethod {}
public record DigitalWallet(String walletId) implements PaymentMethod {}
```

### Pattern Matching

```java
// Switch with patterns
public String describe(PaymentMethod method) {
    return switch (method) {
        case CreditCard cc -> "Card ending in " + cc.cardNumber().substring(12);
        case BankTransfer bt -> "Bank transfer to " + bt.iban();
        case DigitalWallet dw -> "Digital wallet: " + dw.walletId();
    };
}

// instanceof with pattern
public void process(Object obj) {
    if (obj instanceof User user && user.isActive()) {
        processActiveUser(user);
    }
}
```

### Records for DTOs

```java
// Request DTOs
public record CreateUserRequest(
    @NotBlank @Email String email,
    @Size(min = 8) String password,
    @NotBlank String name
) {}

// Response DTOs
public record UserResponse(
    Long id,
    String email,
    String name,
    Instant createdAt
) {}

// Configuration Properties
@ConfigurationProperties(prefix = "app.feature")
@Validated
public record FeatureConfig(
    @NotBlank String apiKey,
    @Min(1) @Max(100) int maxRetries,
    @DurationMin(seconds = 1) Duration timeout
) {}
```

## Spring Boot 4+ Specifics

### RestClient (replacing RestTemplate)

```java
@Configuration
public class RestClientConfig {
    
    @Bean
    public RestClient restClient(RestClient.Builder builder) {
        return builder
            .baseUrl("https://api.example.com")
            .defaultHeader(HttpHeaders.CONTENT_TYPE, MediaType.APPLICATION_JSON_VALUE)
            .requestInterceptor((request, body, execution) -> {
                log.debug("Request: {} {}", request.getMethod(), request.getURI());
                return execution.execute(request, body);
            })
            .build();
    }
}
```

### HTTP Interface Clients

```java
public interface UserApiClient {
    
    @GetExchange("/users/{id}")
    UserResponse getUser(@PathVariable Long id);
    
    @PostExchange("/users")
    UserResponse createUser(@RequestBody CreateUserRequest request);
}

@Configuration
public class ApiClientConfig {
    
    @Bean
    public UserApiClient userApiClient(RestClient restClient) {
        return HttpServiceProxyFactory
            .builderFor(RestClientAdapter.create(restClient))
            .build()
            .createClient(UserApiClient.class);
    }
}
```

### Observability

```yaml
management:
  endpoints:
    web:
      exposure:
        include: health,info,metrics,prometheus
  endpoint:
    health:
      show-details: when-authorized
      probes:
        enabled: true
  tracing:
    sampling:
      probability: 1.0  # 100% in dev, lower in prod
```

### Structured Logging (JSON)

```yaml
# application-prod.yml
logging:
  pattern:
    console: '{"timestamp":"%d","level":"%level","logger":"%logger","message":"%msg","traceId":"%X{traceId}","spanId":"%X{spanId}"}%n'
```

## Database Configuration

### Schema Management

```yaml
spring:
  jpa:
    hibernate:
      ddl-auto: validate  # NEVER use 'update' in production
    open-in-view: false   # Disable OSIV anti-pattern
  flyway:
    enabled: true
    locations: classpath:db/migration
```

### HikariCP Tuning

```yaml
spring:
  datasource:
    hikari:
      maximum-pool-size: 10  # (core_count * 2) + spindles
      connection-timeout: 30000
      idle-timeout: 600000
      max-lifetime: 1800000
```

## Security Defaults

```java
@Configuration
@EnableMethodSecurity
public class SecurityConfig {
    
    @Bean
    public SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
        return http
            .csrf(csrf -> csrf.disable())  // Disable for APIs
            .sessionManagement(session -> 
                session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .authorizeHttpRequests(auth -> auth
                .requestMatchers("/actuator/health/**").permitAll()
                .requestMatchers("/api/v1/auth/**").permitAll()
                .anyRequest().authenticated())
            .oauth2ResourceServer(oauth2 -> oauth2.jwt(Customizer.withDefaults()))
            .build();
    }
    
    @Bean
    public PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder(12);  // Strength: 12
    }
}
```

## Graceful Shutdown

```yaml
server:
  shutdown: graceful

spring:
  lifecycle:
    timeout-per-shutdown-phase: 30s
```

## Background Work Must Not Die Silently

A worker that stops at its first exception leaves the service up and healthy-looking while nothing is processed. Catch at the boundary of each run or message, log it with the item's id, count it in a metric, and go on. Spring's `@Scheduled` already does this: it logs the error and keeps the schedule. These do not:

| Where | What happens to an exception | Do |
|---|---|---|
| `ScheduledExecutorService.scheduleAtFixedRate` / `scheduleWithFixedDelay` | All later runs are cancelled, and nothing is logged | `try`/`catch` inside the task |
| `executor.submit(...)`, `CompletableFuture.runAsync(...)` | Kept in the `Future`; lost if nobody calls `get()` / `join()` | Catch inside the task; on a `CompletableFuture`, `whenComplete((r, ex) -> ...)` that logs |
| A consumer loop in its own thread (`while (running) { poll(); ... }`) | Ends the thread; the application keeps running without it | Catch per message; on an error the loop cannot survive, fail the health check or stop the application |
| `@KafkaListener` | Retried 9 more times, then logged and skipped: the message is lost | `DefaultErrorHandler` with a backoff and a `DeadLetterPublishingRecoverer` |

---

## Ecosystem Version Awareness

LLMs are trained on a vast corpus of older code (Java 8-11, Spring Boot 2, `javax.*` package). Default suggestions often reflect that old era. The current standard is **Java 21 + Spring Boot 3 + `jakarta.*`** — a major break from what models saw most of during training.

### Before generating any code, identify

1. **Java version** — check `<maven.compiler.source>` in `pom.xml` OR `JavaVersion` in `build.gradle` OR `.java-version` / `.sdkmanrc`
2. **Spring Boot version** — `<spring-boot.version>` or `org.springframework.boot:spring-boot-starter-parent` version
3. **Persistence package** — `import jakarta.persistence.*` (Boot 3+) or `import javax.persistence.*` (Boot 2 — legacy projects)
4. **Validation package** — `jakarta.validation.constraints.*` (Boot 3+) or `javax.validation.constraints.*` (Boot 2)
5. **Jackson version** — `com.fasterxml.jackson.*` (Boot 3.x) or `tools.jackson.*` (Boot 4.x)

### Critical pitfalls

| LLM tendency (trained on old code) | Modern reality (Boot 3+, Java 21) |
|---|---|
| `import javax.persistence.Entity` | `import jakarta.persistence.Entity` |
| `import javax.validation.constraints.NotNull` | `import jakarta.validation.constraints.NotNull` |
| `WebSecurityConfigurerAdapter` (Boot 2 only — REMOVED in Boot 3) | `SecurityFilterChain` bean |
| `@EnableGlobalMethodSecurity` (deprecated) | `@EnableMethodSecurity` |
| `MockMvcRequestBuilders.delete(...)` | Same; but Spring 6 changed some defaults |
| `LocalDateTime` for timestamps | `OffsetDateTime` / `Instant` with `timestamptz` |
| Anonymous class for runnable | Lambda |
| `for (int i = 0; i < list.size(); i++)` for iteration | Enhanced `for`, streams, or list ops |
| `String.format("%s", x)` | `"value: " + x` or text blocks |
| `if (x != null && !x.isEmpty())` | `Optional.ofNullable(x).filter(s -> !s.isEmpty())` or `StringUtils.hasText(x)` |
| `Collections.synchronizedList(...)` | `CopyOnWriteArrayList` / virtual threads change concurrency story |
| `synchronized` blocks for concurrency | Virtual threads (Java 21) often eliminate need |

### Java 17+ features expected if version permits

| Feature | Use it |
|---|---|
| `record` for immutable data | Yes — replaces Lombok `@Value` |
| `sealed interface` for union types | For closed type hierarchies |
| Pattern matching for `instanceof` | `if (obj instanceof String s)` |
| Pattern matching for `switch` (Java 21) | `switch (obj) { case Integer i -> ... }` |
| Text blocks `"""..."""` | For SQL, JSON in tests, multi-line strings |
| `var` for local variables | Where the type is obvious (`var users = ...`) |
| `Optional` chains | `Optional.ofNullable(x).map(...).orElseThrow()` |
| Virtual threads (Java 21) | For I/O-bound work — replaces `@Async` thread pools in many cases |

### Verify before generating

If unclear what version the project uses, **ASK** (per `behavioral_patterns.md` 4-Tier Decision Principle, Tier 4):
> "I see this project uses Spring Boot. Before I generate JPA code, can you confirm — Boot 2.x (`javax.*`) or 3.x (`jakarta.*`)?"

Or read `pom.xml` / `build.gradle` and state the assumption (Tier 2):
> "Working from `pom.xml`: Spring Boot 3.2, Java 21. Using `jakarta.*` packages and modern Java features."

### Why this matters

Mixed `javax.*` and `jakarta.*` imports compile but fail at runtime with confusing `ClassCastException` or "no qualifying bean of type" errors. One wrong import can cost an hour of debugging. Surface the version assumption FIRST.

---

## Import Discipline

When refactoring or moving code, imports are easy to break.

### Common mistakes

| Mistake | Result |
|---|---|
| Importing `java.awt.List` instead of `java.util.List` | Wrong type silently — only catches at usage |
| Leaving stale imports after deletion | Compile passes but `unused` warnings, occasionally bugs |
| Missing wildcard import when refactoring | Need to add specific import |
| Importing from wrong subpackage | E.g., `org.springframework.boot.web.client.RestClient` vs `org.springframework.web.client.RestClient` |
| Mixing `javax.*` and `jakarta.*` | Beans not picked up, ClassCastException at runtime |
| Wrong Jackson package (Boot 4 has `tools.jackson.*` not `com.fasterxml.jackson.*`) | Compile fails on Boot 4 upgrade |

### Rules

1. When suggesting a class name, **also state the full package** if it could be ambiguous (e.g., `org.springframework.web.client.RestClient` or `java.util.List`)
2. After moving code between packages, **verify imports** at the new location — don't assume IDE will fix
3. For Spring/Hibernate/Jackson specifically — these have version-gated packages; confirm version (Ecosystem Version Awareness above)
4. Watch for IDE auto-import suggesting wrong class (`java.awt.List`, `com.sun.media.sound.X` are classic traps)

### Java-specific failure modes (extends `behavioral_patterns.md`)

- Generating `javax.*` imports in a Spring Boot 3 project (or vice versa)
- Importing `java.awt.List` / wrong-package classes via IDE autocomplete
- Skipping pattern matching / records / virtual threads when project uses Java 21+
