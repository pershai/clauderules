# Architecture Standards

## Package Structure Options

### Option 1: Standard Layered (Recommended)

Good for most applications, CRUD services, and smaller teams.

```
src/main/java/com/company/product/
├── config/              # Spring configuration
├── controller/          # REST controllers (API layer)
├── service/             # Business logic
├── repository/          # Data access
├── model/               # JPA Entities
├── dto/                 # Data transfer objects
├── exception/           # Custom exceptions
└── client/              # External API clients
```

### Option 2: Domain-Driven Design (Advanced)

Recommended for complex business logic, large teams, or microservices with rich domains.

```
src/main/java/com/company/product/
├── domain/              # Core business logic (Entities, Repositories)
├── application/         # Orchestration (Services, DTOs, Mappers)
├── api/                 # HTTP layer (Controllers)
└── infrastructure/      # Implementation details (Config, Persistence)
```

## Layer Isolation (Strict)

Regardless of the chosen structure, strict layering is mandatory:

| Component | Responsibility | Can Access |
|-----------|---------------|------------|
| **Controller** | HTTP concerns only (parsing, validation) | Service/Application Layer |
| **Service** | Business logic, orchestration | Repositories, Other Services |
| **Repository** | Data access, queries | Entities, Database |
| **Entity** | Data state, core domain logic | Other Entities (aggregates) |

### Boundary Rules

❌ **Controllers must NEVER:**
- Contain business logic
- Access repositories directly
- Return JPA entities (always DTOs)

## JPA Entity Best Practices

### Annotations

```java
@Entity
@Table(name = "users")
@Getter
@Setter
@ToString(exclude = {"orders", "profile"})  // Exclude lazy fields
@NoArgsConstructor(access = AccessLevel.PROTECTED)  // For JPA
public class User {
    
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    
    @NaturalId  // For equals/hashCode
    @Column(nullable = false, unique = true)
    private String email;
    
    @OneToMany(mappedBy = "user", fetch = FetchType.LAZY)
    private List<Order> orders = new ArrayList<>();
    
    @CreatedDate
    private Instant createdAt;
    
    @LastModifiedDate
    private Instant updatedAt;
}
```

### Strict Entity Rules

| Rule | Correct | Incorrect |
|------|---------|-----------|
| Lombok | `@Getter`, `@Setter`, `@ToString` | `@Data`, `@EqualsAndHashCode` |
| Fetch | `FetchType.LAZY` (always) | `FetchType.EAGER` |
| equals/hashCode | Business key or `@NaturalId` | Primary key (`@Id`) |
| Collections | Initialize inline | Leave null |

### equals/hashCode Implementation

```java
@Override
public boolean equals(Object o) {
    if (this == o) return true;
    if (o == null || Hibernate.getClass(this) != Hibernate.getClass(o)) return false;
    User user = (User) o;
    return email != null && email.equals(user.email);  // Business key
}

@Override
public int hashCode() {
    return Objects.hash(email);  // Same business key
}
```

## DTO Mapping with MapStruct

### Mapper Configuration

```java
@Mapper(
    componentModel = MappingConstants.ComponentModel.SPRING,
    unmappedTargetPolicy = ReportingPolicy.IGNORE
)
public interface UserMapper {
    
    UserResponse toResponse(User entity);
    
    @Mapping(target = "id", ignore = true)
    @Mapping(target = "createdAt", ignore = true)
    User toEntity(CreateUserRequest request);
    
    List<UserResponse> toResponseList(List<User> entities);
}
```

### DTO Naming Convention

| Purpose | Suffix | Example |
|---------|--------|---------|
| API Response | `Response` | `UserResponse` |
| API Request | `Request` | `CreateUserRequest` |
| Internal transfer | `Dto` | `UserDto` |

## Transaction Management

### Rules

```java
@Service
@RequiredArgsConstructor
public class UserService {
    
    // Read-only for queries (enables optimizations)
    @Transactional(readOnly = true)
    public UserResponse findById(Long id) { }
    
    // Default for writes
    @Transactional
    public UserResponse create(CreateUserRequest request) { }
    
    // With timeout for complex operations
    @Transactional(timeout = 30)
    public void processLargeDataset() { }
}
```

| Rule | Do | Don't |
|------|-----|-------|
| Location | Service layer only | Controllers, Repositories |
| Read ops | `@Transactional(readOnly = true)` | Default transaction |
| External calls | Outside transaction | Inside `@Transactional` |
| Save calls | Once per entity | Multiple times |

### Write Efficiency (Strict)

```java
// ✅ Correct: Mutate fully, save once
@Transactional
public UserResponse update(Long id, UpdateUserRequest request) {
    User user = userRepository.findById(id)
        .orElseThrow(() -> new ResourceNotFoundException("User", id));
    
    user.setName(request.name());
    user.setEmail(request.email());
    user.setStatus(request.status());
    
    return userMapper.toResponse(userRepository.save(user));  // Single save
}

// ❌ Incorrect: Multiple saves
@Transactional
public void update(Long id, UpdateUserRequest request) {
    User user = userRepository.findById(id).orElseThrow();
    user.setName(request.name());
    userRepository.save(user);  // Save 1
    user.setEmail(request.email());
    userRepository.save(user);  // Save 2 - BAD!
}
```

## Exception Handling with ProblemDetail (RFC 7807)

### Exception Hierarchy

```java
// Base business exception
public abstract class BusinessException extends RuntimeException {
    protected BusinessException(String message) {
        super(message);
    }
}

// Specific exceptions
public class ResourceNotFoundException extends BusinessException {
    public ResourceNotFoundException(String resource, Object id) {
        super("%s with id %s not found".formatted(resource, id));
    }
}

public class ValidationException extends BusinessException {
    public ValidationException(String message) {
        super(message);
    }
}
```

### Global Handler

```java
@RestControllerAdvice
@Slf4j
public class GlobalExceptionHandler {

    @ExceptionHandler(ResourceNotFoundException.class)
    public ProblemDetail handleNotFound(ResourceNotFoundException ex) {
        ProblemDetail pd = ProblemDetail.forStatusAndDetail(
            HttpStatus.NOT_FOUND, ex.getMessage());
        pd.setTitle("Resource Not Found");
        pd.setProperty("timestamp", Instant.now());
        return pd;
    }
    
    @ExceptionHandler(ValidationException.class)
    public ProblemDetail handleValidation(ValidationException ex) {
        ProblemDetail pd = ProblemDetail.forStatusAndDetail(
            HttpStatus.BAD_REQUEST, ex.getMessage());
        pd.setTitle("Validation Error");
        return pd;
    }
    
    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ProblemDetail handleMethodArgumentNotValid(MethodArgumentNotValidException ex) {
        ProblemDetail pd = ProblemDetail.forStatus(HttpStatus.BAD_REQUEST);
        pd.setTitle("Validation Failed");
        pd.setProperty("errors", ex.getBindingResult().getFieldErrors().stream()
            .map(e -> Map.of("field", e.getField(), "message", e.getDefaultMessage()))
            .toList());
        return pd;
    }
}
```

## Pagination (Strict)

**Always use `Page<DTO>` for list endpoints, never `List<DTO>`.**

### Controller

```java
@GetMapping
public ResponseEntity<Page<UserResponse>> getUsers(
        @PageableDefault(size = 20, sort = "createdAt", direction = Sort.Direction.DESC) 
        Pageable pageable) {
    return ResponseEntity.ok(userService.findAll(pageable));
}
```

### Service

```java
@Transactional(readOnly = true)
public Page<UserResponse> findAll(Pageable pageable) {
    return userRepository.findAll(pageable)
        .map(userMapper::toResponse);
}
```

### Defaults

| Parameter | Default | Max |
|-----------|---------|-----|
| Page size | 20 | 100 |
| Sort | `createdAt,desc` | - |

## Caching Strategy

```java
@Service
@RequiredArgsConstructor
public class UserService {

    @Cacheable(value = "users", key = "#id")
    @Transactional(readOnly = true)
    public UserResponse findById(Long id) { }
    
    @CacheEvict(value = "users", key = "#id")
    @Transactional
    public UserResponse update(Long id, UpdateUserRequest request) { }
    
    @CacheEvict(value = "users", allEntries = true)
    @Transactional
    public void deleteAll() { }
}
```

## Resilience (External Calls)

Every external call gets a timeout and a circuit breaker. **Retry only a call that is safe to repeat:** GET/PUT/DELETE, or a POST/PATCH carrying an idempotency key that the other side honours. Retrying a plain POST can charge twice or create a duplicate.

```java
@Service
@RequiredArgsConstructor
public class ExternalApiClient {

    private final RestClient externalRestClient;   // timeouts live on its request factory (below)
    private final RatesCache ratesCache;

    // Read: safe to retry; a degraded answer is acceptable
    @CircuitBreaker(name = "externalApi", fallbackMethod = "lastKnownRates")
    @Retry(name = "externalApi")
    public RatesResponse getRates(String currency) {
        return externalRestClient.get()
            .uri("/api/rates/{currency}", currency)
            .retrieve()
            .body(RatesResponse.class);
    }

    private RatesResponse lastKnownRates(String currency, Throwable t) {
        log.warn("Rates unavailable, serving last known: {}", t.toString());
        return ratesCache.lastKnown(currency);      // stale but real data, never an empty "success"
    }

    // Write: retried only because the key makes a repeat harmless.
    // No fallback: turning a failed charge into a response reports a success that did not happen.
    @CircuitBreaker(name = "externalApi")
    @Retry(name = "externalApi")
    public ChargeResponse charge(ChargeRequest request) {
        return externalRestClient.post()
            .uri("/api/charges")
            .header("Idempotency-Key", request.idempotencyKey())  // created once per business operation, stored with it
            .body(request)
            .retrieve()
            .body(ChargeResponse.class);
    }
}
```

- **No fallback that fakes success.** A fallback may serve stale or default data for a read. For a write, let the exception propagate (→ 503) or record the operation as pending.
- **A timeout is an unknown outcome, not a failure.** The other side may have done the work. For a money movement or any non-idempotent write: store the operation as `PENDING`, then resolve it by querying its status (same idempotency key) or by reconciliation. Never cancel, refund or re-send without the key just because the call timed out.
- **`@TimeLimiter` works only on methods returning `CompletionStage`.** On a synchronous method it throws. A blocking `RestClient` call is bounded by the client's connect/read timeouts.
- **Timeout budget.** `attempts × (connect + read timeout) + backoff` must fit inside the caller's own deadline: the inbound request timeout, the gateway/nginx proxy timeout. Otherwise the client gets a 504 while you are still retrying, and its own retry comes on top of yours.

### Configuration

```java
@Bean
RestClient externalRestClient(RestClient.Builder builder, @Value("${external.base-url}") String baseUrl) {
    var factory = new JdkClientHttpRequestFactory(
        HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(2)).build());
    factory.setReadTimeout(Duration.ofSeconds(5));    // per attempt; see the budget rule above
    return builder.baseUrl(baseUrl).requestFactory(factory).build();
}
```

```yaml
resilience4j:
  circuitbreaker:
    instances:
      externalApi:
        failure-rate-threshold: 50
        wait-duration-in-open-state: 60s
        sliding-window-size: 100
        ignore-exceptions:
          - org.springframework.web.client.HttpClientErrorException  # a 4xx is an answer, not an outage
  retry:
    instances:
      externalApi:
        max-attempts: 3
        wait-duration: 200ms
        enable-exponential-backoff: true    # without it the multiplier is ignored
        exponential-backoff-multiplier: 2
        retry-exceptions:                   # transient only; the default retries every exception
          - org.springframework.web.client.ResourceAccessException    # I/O error, timeout
          - org.springframework.web.client.HttpServerErrorException    # 5xx
```

Worst case for this config: 3 × (2 s connect + 5 s read) + 0.2 s + 0.4 s backoff ≈ 21.6 s. That fits a 30 s proxy timeout with room for the rest of the request.
