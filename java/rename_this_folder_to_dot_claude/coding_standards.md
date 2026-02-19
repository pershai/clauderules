# Coding Standards

## General Principles

1. **Code should be readable and well-structured**
2. **Code should be easily testable** with unit and integration tests
3. **No changes without confirmation** - Always ask before implementing
4. **Follow existing patterns** - Maintain consistency with codebase
5. **Use meaningful names** - Classes, methods, and variables should be self-documenting
6. **Error handling** - Comprehensive exception handling with proper logging
7. **Logging over System.out** - Always use SLF4J/Logback, never `System.out.println()`

## Java Style

### Naming Conventions

```java
// Classes: PascalCase
public class UserService { }
public class OrderRepository { }

// Methods and variables: camelCase
public void processOrder(Order order) { }
private String userName;

// Constants: UPPER_SNAKE_CASE
public static final int MAX_RETRY_COUNT = 3;
public static final String DEFAULT_CHARSET = "UTF-8";

// Packages: lowercase
package com.example.myapp.service;
```

### Modern Java Features (17+)

```java
// Use records for DTOs (Java 16+)
public record UserDTO(Long id, String name, String email) { }

// Use var for local variables when type is obvious
var users = userRepository.findAll();
var config = new HashMap<String, Object>();

// Use text blocks for multi-line strings (Java 15+)
String json = """
    {
        "name": "example",
        "value": 123
    }
    """;

// Use pattern matching (Java 16+)
if (obj instanceof String s) {
    System.out.println(s.length());
}

// Use switch expressions (Java 14+)
String result = switch (status) {
    case ACTIVE -> "Active";
    case INACTIVE -> "Inactive";
    default -> "Unknown";
};
```

### Exception Handling

```java
// Use specific exceptions, not generic Exception
public User findById(Long id) {
    return userRepository.findById(id)
        .orElseThrow(() -> new UserNotFoundException("User not found: " + id));
}

// Always log exceptions with context
try {
    processPayment(order);
} catch (PaymentException e) {
    log.error("Payment processing failed for order {}: {}", order.getId(), e.getMessage(), e);
    throw new OrderProcessingException("Failed to process order", e);
}

// Use try-with-resources for AutoCloseable
try (var reader = new BufferedReader(new FileReader(file))) {
    return reader.lines().collect(Collectors.toList());
}
```

### Logging

```java
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

public class UserService {
    private static final Logger log = LoggerFactory.getLogger(UserService.class);
    
    // Use appropriate log levels
    log.debug("Processing user: {}", userId);
    log.info("User created successfully: {}", user.getId());
    log.warn("Retry attempt {} for operation", retryCount);
    log.error("Failed to save user: {}", e.getMessage(), e);
}
```

## Code Organization

### Package Structure

```
src/main/java/com/example/myapp/
├── config/           # Configuration classes
├── controller/       # REST controllers
├── service/          # Business logic
├── repository/       # Data access
├── model/            # Domain entities
├── dto/              # Data transfer objects
├── exception/        # Custom exceptions
├── util/             # Utility classes
└── Application.java  # Main class
```

### Class Structure Order

```java
public class UserService {
    // 1. Static fields
    private static final Logger log = LoggerFactory.getLogger(UserService.class);
    
    // 2. Instance fields
    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    
    // 3. Constructors
    public UserService(UserRepository userRepository, PasswordEncoder passwordEncoder) {
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
    }
    
    // 4. Public methods
    public User createUser(CreateUserRequest request) { }
    
    // 5. Private methods
    private void validateEmail(String email) { }
}
```

## Spring Boot Patterns

### Dependency Injection

```java
// Prefer constructor injection (immutable, testable)
@Service
public class OrderService {
    private final OrderRepository orderRepository;
    private final PaymentService paymentService;
    
    public OrderService(OrderRepository orderRepository, PaymentService paymentService) {
        this.orderRepository = orderRepository;
        this.paymentService = paymentService;
    }
}

// For many dependencies, use @RequiredArgsConstructor (Lombok)
@Service
@RequiredArgsConstructor
public class OrderService {
    private final OrderRepository orderRepository;
    private final PaymentService paymentService;
}
```

### REST Controllers

```java
@RestController
@RequestMapping("/api/v1/users")
@RequiredArgsConstructor
public class UserController {
    private final UserService userService;
    
    @GetMapping("/{id}")
    public ResponseEntity<UserDTO> getUser(@PathVariable Long id) {
        return ResponseEntity.ok(userService.findById(id));
    }
    
    @PostMapping
    public ResponseEntity<UserDTO> createUser(@Valid @RequestBody CreateUserRequest request) {
        UserDTO user = userService.create(request);
        URI location = ServletUriComponentsBuilder.fromCurrentRequest()
            .path("/{id}")
            .buildAndExpand(user.id())
            .toUri();
        return ResponseEntity.created(location).body(user);
    }
}
```

### Configuration

```java
// Use @ConfigurationProperties for type-safe config
@ConfigurationProperties(prefix = "app.payment")
public record PaymentProperties(
    String apiKey,
    String apiUrl,
    int timeoutSeconds
) { }

// Enable in main class
@SpringBootApplication
@EnableConfigurationProperties(PaymentProperties.class)
public class Application { }
```

## Constants Management

Never use magic strings or numbers:

```java
// Create constants classes
public final class CacheKeys {
    private CacheKeys() { } // Utility class
    
    public static final String USER_CACHE = "users";
    public static final String ORDER_CACHE = "orders";
}

public final class Defaults {
    private Defaults() { }
    
    public static final int PAGE_SIZE = 20;
    public static final int MAX_RETRY_ATTEMPTS = 3;
    public static final Duration CACHE_TTL = Duration.ofHours(1);
}

// Usage
@Cacheable(CacheKeys.USER_CACHE)
public User findById(Long id) { }
```

## Output Standards

### Code Quality

- No bloated abstractions
- No premature generalization
- No clever tricks without comments explaining why
- Consistent style with existing codebase
- Meaningful names (no `temp`, `data`, `result` without context)

### Communication

- Be direct about problems
- Quantify when possible ("this adds ~200ms latency" not "this might be slower")
- When stuck, say so and describe what you've tried
- Don't hide uncertainty behind confident language

## Linting & Formatting

- Use Checkstyle or SpotBugs for static analysis
- Use Google Java Format or similar formatter
- Fix all warnings before committing
- Configure IDE to format on save

## Documentation

- Update relevant docs when making changes
- Create change plans for significant modifications
- Use Javadoc for public APIs
- Keep README and docs up to date
