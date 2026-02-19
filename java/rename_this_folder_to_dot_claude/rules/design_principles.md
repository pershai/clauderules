# Design Principles

## SOLID Principles

### S - Single Responsibility Principle

Each class/module should have only one reason to change.

```java
// ✅ Correct: Separated responsibilities
@Service
public class UserService {
    // Only handles user business logic
    public User create(CreateUserRequest request) { }
}

@Service  
public class EmailService {
    // Only handles email sending
    public void sendWelcomeEmail(User user) { }
}

// ❌ Incorrect: Mixed responsibilities
@Service
public class UserService {
    public User create(CreateUserRequest request) {
        // User logic AND email sending mixed
        sendEmail(user.getEmail(), "Welcome!");
    }
}
```

### O - Open/Closed Principle

Open for extension, closed for modification.

```java
// ✅ Correct: Use interfaces/abstractions
public interface PaymentProcessor {
    PaymentResult process(Payment payment);
}

@Service
public class CreditCardProcessor implements PaymentProcessor { }

@Service
public class PayPalProcessor implements PaymentProcessor { }

// Adding new payment method = new class, no modification to existing code
```

### L - Liskov Substitution Principle

Subtypes must be substitutable for their base types.

```java
// ✅ Correct: Any NotificationSender works the same way
public interface NotificationSender {
    void send(Notification notification);
}

@Service
public class EmailNotificationSender implements NotificationSender {
    @Override
    public void send(Notification notification) {
        // Email-specific implementation
    }
}
```

### I - Interface Segregation Principle

Clients should not depend on interfaces they don't use.

```java
// ✅ Correct: Small, focused interfaces
public interface Readable {
    byte[] read();
}

public interface Writable {
    void write(byte[] data);
}

public class FileStorage implements Readable, Writable { }
public class ReadOnlyCache implements Readable { }  // Only what it needs

// ❌ Incorrect: Fat interface
public interface Storage {
    byte[] read();
    void write(byte[] data);
    void delete();
    void compress();  // Not all implementations need this
}
```

### D - Dependency Inversion Principle

Depend on abstractions, not concretions.

```java
// ✅ Correct: Depend on interface
@Service
@RequiredArgsConstructor
public class OrderService {
    private final PaymentProcessor paymentProcessor;  // Interface
    private final NotificationSender notificationSender;  // Interface
}

// ❌ Incorrect: Depend on concrete class
@Service
public class OrderService {
    private final StripePaymentProcessor paymentProcessor;  // Concrete!
}
```

---

## KISS - Keep It Simple, Stupid

Prefer simple, straightforward solutions over clever ones.

```java
// ✅ Correct: Simple and readable
public List<User> findActiveUsers(List<User> users) {
    return users.stream()
        .filter(User::isActive)
        .toList();
}

// ❌ Overcomplicated
public List<User> findActiveUsers(List<User> users) {
    return users.stream()
        .collect(Collectors.groupingBy(User::isActive))
        .entrySet().stream()
        .filter(e -> e.getKey())
        .flatMap(e -> e.getValue().stream())
        .collect(Collectors.toList());
}
```

### KISS Guidelines

| Do | Don't |
|----|-------|
| Use straightforward conditionals | Clever bitwise tricks |
| Standard library methods | Custom implementations of common operations |
| Clear variable names | Abbreviations |
| Simple inheritance | Deep inheritance hierarchies |
| Composition | Complex generic type parameters |

---

## DRY - Don't Repeat Yourself

Extract common logic, but don't over-abstract.

```java
// ✅ Correct: Reusable validation
@Component
public class EmailValidator {
    private static final Pattern EMAIL_PATTERN = 
        Pattern.compile("^[A-Za-z0-9+_.-]+@(.+)$");
    
    public void validate(String email) {
        if (!EMAIL_PATTERN.matcher(email).matches()) {
            throw new ValidationException("Invalid email: " + email);
        }
    }
}

// Use in multiple services
@Service
public class UserService {
    private final EmailValidator emailValidator;
    
    public User create(CreateUserRequest request) {
        emailValidator.validate(request.email());
        // ...
    }
}
```

### DRY Guidelines

| Extract When | Don't Extract When |
|--------------|-------------------|
| Same logic in 3+ places | Only 2 occurrences |
| Business rules | Similar but different logic |
| Validation logic | Simple one-liners |
| Configuration | Context-specific behavior |

⚠️ **Warning**: Over-applying DRY leads to unnecessary abstractions. Sometimes duplication is cheaper than the wrong abstraction.

---

## YAGNI - You Ain't Gonna Need It

Don't add functionality until it's needed.

```java
// ✅ Correct: Only what's needed now
public class User {
    private Long id;
    private String email;
    private String name;
}

// ❌ Incorrect: Speculative features
public class User {
    private Long id;
    private String email;
    private String name;
    private String futureField1;  // "We might need this"
    private Map<String, Object> extensionData;  // "Just in case"
}
```

---

## Composition Over Inheritance

Favor object composition over class inheritance.

```java
// ✅ Correct: Composition
@Service
@RequiredArgsConstructor
public class OrderService {
    private final PaymentService paymentService;
    private final InventoryService inventoryService;
    private final NotificationService notificationService;
    
    public Order process(OrderRequest request) {
        paymentService.charge(request.payment());
        inventoryService.reserve(request.items());
        notificationService.sendConfirmation(request.email());
        return createOrder(request);
    }
}

// ❌ Incorrect: Deep inheritance
public class OrderService extends BaseService 
    extends TransactionalService 
    extends LoggableService { }
```

---

## Fail Fast

Validate inputs early, throw exceptions immediately.

```java
// ✅ Correct: Validate at entry point
@PostMapping
public ResponseEntity<UserResponse> createUser(@Valid @RequestBody CreateUserRequest request) {
    // @Valid triggers validation immediately
    return ResponseEntity.ok(userService.create(request));
}

@Service
public class UserService {
    public User create(CreateUserRequest request) {
        // Additional business validation
        if (userRepository.existsByEmail(request.email())) {
            throw new DuplicateEmailException(request.email());
        }
        // Proceed with creation
    }
}
```

---

## Law of Demeter (Least Knowledge)

Only talk to immediate friends.

```java
// ✅ Correct: Direct interaction
public class OrderService {
    public Money calculateTotal(Order order) {
        return order.calculateTotal();  // Order knows how
    }
}

// ❌ Incorrect: Train wreck
public class OrderService {
    public Money calculateTotal(Order order) {
        return order.getCustomer().getAccount().getBalance().subtract(
            order.getItems().stream()
                .map(item -> item.getProduct().getPrice())
                .reduce(Money.ZERO, Money::add));
    }
}
```

---

## Summary Table

| Principle | One-Liner |
|-----------|-----------|
| **SRP** | One class, one responsibility |
| **OCP** | Extend, don't modify |
| **LSP** | Subtypes are substitutable |
| **ISP** | Small, focused interfaces |
| **DIP** | Depend on abstractions |
| **KISS** | Simple over clever |
| **DRY** | Extract when 3+ repetitions |
| **YAGNI** | Build only what's needed |
| **Composition** | Prefer has-a over is-a |
| **Fail Fast** | Validate early |
| **Demeter** | Talk only to friends |
