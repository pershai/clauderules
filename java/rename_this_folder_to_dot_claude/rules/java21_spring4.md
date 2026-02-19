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
