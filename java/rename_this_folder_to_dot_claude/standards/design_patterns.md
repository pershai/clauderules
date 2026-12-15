# Design Patterns (GoF)

Reference: [Refactoring.guru](https://refactoring.guru/design-patterns)

---

## Creational Patterns

### Factory Method

Creates objects without specifying exact class. Let subclasses decide.

```java
// Interface
public interface NotificationSender {
    void send(String message, String recipient);
}

// Concrete implementations
@Component("email")
public class EmailNotificationSender implements NotificationSender {
    public void send(String message, String recipient) {
        // Send email
    }
}

@Component("sms")
public class SmsNotificationSender implements NotificationSender {
    public void send(String message, String recipient) {
        // Send SMS
    }
}

// Factory
@Component
@RequiredArgsConstructor
public class NotificationFactory {
    private final Map<String, NotificationSender> senders;
    
    public NotificationSender getSender(String type) {
        return Optional.ofNullable(senders.get(type))
            .orElseThrow(() -> new IllegalArgumentException("Unknown type: " + type));
    }
}

// Usage
notificationFactory.getSender("email").send("Hello", "user@example.com");
```

**Spring Boot Usage**: Bean injection with `Map<String, Interface>` auto-collects all implementations.

---

### Abstract Factory

Creates families of related objects without specifying concrete classes.

```java
// Abstract products
public interface Button { void render(); }
public interface Checkbox { void render(); }

// Concrete products - Windows family
public class WindowsButton implements Button { }
public class WindowsCheckbox implements Checkbox { }

// Concrete products - Mac family
public class MacButton implements Button { }
public class MacCheckbox implements Checkbox { }

// Abstract factory interface
public interface UIFactory {
    Button createButton();
    Checkbox createCheckbox();
}

// Concrete factories
@Component("windows")
public class WindowsUIFactory implements UIFactory {
    public Button createButton() { return new WindowsButton(); }
    public Checkbox createCheckbox() { return new WindowsCheckbox(); }
}

@Component("mac")
public class MacUIFactory implements UIFactory {
    public Button createButton() { return new MacButton(); }
    public Checkbox createCheckbox() { return new MacCheckbox(); }
}

// Usage with Spring
@Service
@RequiredArgsConstructor
public class UIService {
    private final Map<String, UIFactory> factories;
    
    public void renderUI(String platform) {
        UIFactory factory = factories.get(platform);
        factory.createButton().render();
        factory.createCheckbox().render();
    }
}
```

**Use When**: You need to create families of related objects that must work together.

---

### Builder

Constructs complex objects step-by-step.

```java
// With Lombok (recommended)
@Builder
@Getter
public class Order {
    private Long id;
    private String customerId;
    private List<OrderItem> items;
    private Money totalAmount;
    private OrderStatus status;
    @Builder.Default
    private Instant createdAt = Instant.now();
}

// Usage
Order order = Order.builder()
    .customerId("CUST-123")
    .items(List.of(item1, item2))
    .totalAmount(Money.of(99.99))
    .status(OrderStatus.PENDING)
    .build();

// Manual Builder (when more control needed)
public class EmailBuilder {
    private String to;
    private String subject;
    private String body;
    private List<String> cc = new ArrayList<>();
    
    public EmailBuilder to(String to) { this.to = to; return this; }
    public EmailBuilder subject(String subject) { this.subject = subject; return this; }
    public EmailBuilder body(String body) { this.body = body; return this; }
    public EmailBuilder cc(String... addresses) { cc.addAll(List.of(addresses)); return this; }
    
    public Email build() {
        Objects.requireNonNull(to, "to is required");
        Objects.requireNonNull(subject, "subject is required");
        return new Email(to, subject, body, cc);
    }
}
```

**Spring Boot Usage**: `@Builder` from Lombok, `RestClient.Builder`, `UriComponentsBuilder`.

---

### Singleton

Ensures only one instance exists. **In Spring: use `@Component` (default scope).**

```java
// ❌ Don't do this manually
public class DatabaseConnection {
    private static DatabaseConnection instance;
    private DatabaseConnection() {}
    public static synchronized DatabaseConnection getInstance() {
        if (instance == null) instance = new DatabaseConnection();
        return instance;
    }
}

// ✅ Let Spring handle it
@Component  // Singleton by default
public class DatabaseConnection {
    // Spring creates and manages single instance
}

// Or for configuration
@Configuration
public class AppConfig {
    @Bean  // Singleton by default
    public RestClient restClient() {
        return RestClient.builder().build();
    }
}
```

**Rule**: Never implement Singleton manually. Use Spring's dependency injection.

---

### Prototype

Creates new objects by copying existing ones.

```java
@Component
@Scope("prototype")  // New instance each time
public class ReportGenerator {
    private final StringBuilder content = new StringBuilder();
    
    public void addSection(String section) {
        content.append(section);
    }
}

// With Cloneable (for non-Spring objects)
public class OrderTemplate implements Cloneable {
    private String templateName;
    private List<OrderItem> defaultItems;
    
    @Override
    public OrderTemplate clone() {
        try {
            OrderTemplate copy = (OrderTemplate) super.clone();
            copy.defaultItems = new ArrayList<>(this.defaultItems);
            return copy;
        } catch (CloneNotSupportedException e) {
            throw new RuntimeException(e);
        }
    }
}
```

---

## Structural Patterns

### Adapter

Converts one interface to another.

```java
// External API response (can't modify)
public class ExternalUserData {
    private String firstName;
    private String lastName;
    private String emailAddress;
}

// Our domain model
public record User(Long id, String fullName, String email) {}

// Adapter
@Component
public class ExternalUserAdapter {
    public User adapt(ExternalUserData external) {
        return new User(
            null,
            external.getFirstName() + " " + external.getLastName(),
            external.getEmailAddress()
        );
    }
}

// Usage in service
@Service
@RequiredArgsConstructor
public class UserImportService {
    private final ExternalApiClient externalApi;
    private final ExternalUserAdapter adapter;
    
    public List<User> importUsers() {
        return externalApi.fetchUsers().stream()
            .map(adapter::adapt)
            .toList();
    }
}
```

**Use When**: Integrating with external APIs or legacy systems with incompatible interfaces.

---

### Decorator

Adds behavior to objects dynamically.

```java
// Core interface
public interface DataSource {
    void writeData(String data);
    String readData();
}

// Base implementation
@Component
public class FileDataSource implements DataSource {
    public void writeData(String data) { /* write to file */ }
    public String readData() { return "file data"; }
}

// Decorators
public class EncryptionDecorator implements DataSource {
    private final DataSource wrapped;
    
    public EncryptionDecorator(DataSource source) { this.wrapped = source; }
    
    public void writeData(String data) {
        wrapped.writeData(encrypt(data));
    }
    
    public String readData() {
        return decrypt(wrapped.readData());
    }
}

public class CompressionDecorator implements DataSource {
    private final DataSource wrapped;
    // Similar wrapping with compression
}

// Usage - stack decorators
DataSource source = new CompressionDecorator(
    new EncryptionDecorator(
        new FileDataSource()
    )
);
```

**Spring Boot Usage**: Filter chains, `@Cacheable` (caching decorator via AOP).

---

### Facade

Provides simplified interface to complex subsystems.

```java
// Complex subsystems
@Service public class InventoryService { /* complex logic */ }
@Service public class PaymentService { /* complex logic */ }
@Service public class ShippingService { /* complex logic */ }
@Service public class NotificationService { /* complex logic */ }

// Facade - simplified interface
@Service
@RequiredArgsConstructor
public class OrderFacade {
    private final InventoryService inventory;
    private final PaymentService payment;
    private final ShippingService shipping;
    private final NotificationService notification;
    
    /**
     * Single method hides complex multi-step process
     */
    @Transactional
    public OrderResult placeOrder(OrderRequest request) {
        inventory.reserve(request.getItems());
        PaymentResult paymentResult = payment.charge(request.getPayment());
        ShippingLabel label = shipping.createLabel(request.getAddress());
        notification.sendConfirmation(request.getEmail());
        
        return new OrderResult(paymentResult.getTransactionId(), label.getTrackingNumber());
    }
}
```

**Use When**: Simplifying complex subsystem interactions for clients.

---

### Proxy

Controls access to another object.

```java
// Spring AOP creates proxies automatically for:
// - @Transactional
// - @Cacheable
// - @Async
// - @PreAuthorize

// Example: Logging proxy
public interface UserService {
    User findById(Long id);
}

public class UserServiceImpl implements UserService {
    public User findById(Long id) { return userRepository.findById(id).orElseThrow(); }
}

public class LoggingUserServiceProxy implements UserService {
    private final UserService delegate;
    private static final Logger log = LoggerFactory.getLogger(LoggingUserServiceProxy.class);
    
    public User findById(Long id) {
        log.info("Finding user by id: {}", id);
        User result = delegate.findById(id);
        log.info("Found user: {}", result);
        return result;
    }
}

// In Spring, use AOP instead:
@Aspect
@Component
public class LoggingAspect {
    @Around("execution(* com.example.service.*.*(..))")
    public Object logMethod(ProceedingJoinPoint joinPoint) throws Throwable {
        log.info("Calling: {}", joinPoint.getSignature());
        return joinPoint.proceed();
    }
}
```

---

## Behavioral Patterns

### Strategy

Defines family of algorithms, encapsulates each, makes them interchangeable.

```java
// Strategy interface
public interface PricingStrategy {
    Money calculatePrice(Order order);
}

// Concrete strategies
@Component("regular")
public class RegularPricing implements PricingStrategy {
    public Money calculatePrice(Order order) {
        return order.getSubtotal();
    }
}

@Component("premium")
public class PremiumPricing implements PricingStrategy {
    public Money calculatePrice(Order order) {
        return order.getSubtotal().multiply(0.9);  // 10% discount
    }
}

@Component("vip")
public class VipPricing implements PricingStrategy {
    public Money calculatePrice(Order order) {
        return order.getSubtotal().multiply(0.8);  // 20% discount
    }
}

// Context
@Service
@RequiredArgsConstructor
public class OrderService {
    private final Map<String, PricingStrategy> strategies;
    
    public Money calculateOrderPrice(Order order, String customerTier) {
        return strategies.get(customerTier).calculatePrice(order);
    }
}
```

**This is the most commonly used pattern in Spring Boot!**

---

### Observer

Notifies multiple objects about events.

```java
// Event
public record OrderCreatedEvent(Order order, Instant timestamp) {}

// Publisher
@Service
@RequiredArgsConstructor
public class OrderService {
    private final ApplicationEventPublisher eventPublisher;
    
    @Transactional
    public Order createOrder(CreateOrderRequest request) {
        Order order = orderRepository.save(mapToOrder(request));
        eventPublisher.publishEvent(new OrderCreatedEvent(order, Instant.now()));
        return order;
    }
}

// Observers (listeners)
@Component
public class OrderNotificationListener {
    // Side effect outside the DB: only after the order is really committed,
    // and off the request thread so a slow or failing SMTP can't affect the order
    @Async
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onOrderCreated(OrderCreatedEvent event) {
        // Send confirmation email
    }
}

@Component
public class InventoryListener {
    // Runs inside the order's transaction: atomic with it (a failure rolls the order back)
    @EventListener
    public void onOrderCreated(OrderCreatedEvent event) {
        // Update inventory
    }
}

@Component
public class AnalyticsListener {
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onOrderCreated(OrderCreatedEvent event) {
        // Send to analytics (only after commit)
    }
}
```

**Spring Boot**: Use `ApplicationEventPublisher`.
- `@EventListener` for work that must be atomic with the change (same transaction).
- `@TransactionalEventListener(AFTER_COMMIT)` for side effects outside the DB: email, HTTP, broker. A plain `@EventListener` sends them even when the transaction then rolls back.
- An outbox when losing the side effect is not acceptable. An `AFTER_COMMIT` listener is lost if the process dies right after the commit.

---

### Template Method

Defines algorithm skeleton, lets subclasses override specific steps.

```java
// Abstract template
public abstract class DataExporter {
    
    // Template method - defines the algorithm
    public final void export(List<Data> data) {
        openConnection();
        String formatted = formatData(data);
        writeData(formatted);
        closeConnection();
    }
    
    protected abstract void openConnection();
    protected abstract void writeData(String data);
    protected abstract void closeConnection();
    
    // Default implementation (can be overridden)
    protected String formatData(List<Data> data) {
        return data.stream()
            .map(Data::toString)
            .collect(Collectors.joining("\n"));
    }
}

// Concrete implementations
@Component
public class CsvExporter extends DataExporter {
    protected void openConnection() { /* open file */ }
    protected void writeData(String data) { /* write CSV */ }
    protected void closeConnection() { /* close file */ }
    
    @Override
    protected String formatData(List<Data> data) {
        return data.stream()
            .map(d -> d.getField1() + "," + d.getField2())
            .collect(Collectors.joining("\n"));
    }
}

@Component
public class S3Exporter extends DataExporter {
    protected void openConnection() { /* init S3 client */ }
    protected void writeData(String data) { /* upload to S3 */ }
    protected void closeConnection() { /* cleanup */ }
}
```

**Spring Boot Usage**: `JdbcTemplate`, `RestTemplate`, `TransactionTemplate`.

---

### Chain of Responsibility

Passes request along chain of handlers.

```java
// Handler interface
public interface ValidationHandler {
    void setNext(ValidationHandler next);
    void validate(Order order);
}

// Abstract base handler
public abstract class BaseValidationHandler implements ValidationHandler {
    protected ValidationHandler next;
    
    public void setNext(ValidationHandler next) { this.next = next; }
    
    protected void passToNext(Order order) {
        if (next != null) next.validate(order);
    }
}

// Concrete handlers
@Component
public class StockValidationHandler extends BaseValidationHandler {
    public void validate(Order order) {
        if (!hasStock(order)) throw new OutOfStockException();
        passToNext(order);
    }
}

@Component
public class PaymentValidationHandler extends BaseValidationHandler {
    public void validate(Order order) {
        if (!isPaymentValid(order)) throw new PaymentException();
        passToNext(order);
    }
}

// Spring Boot alternative: List injection (simpler)
@Service
@RequiredArgsConstructor
public class OrderValidationService {
    private final List<OrderValidator> validators;  // Auto-ordered by @Order
    
    public void validate(Order order) {
        validators.forEach(v -> v.validate(order));
    }
}
```

**Spring Boot Usage**: Filter chains, Spring Security filter chain.

---

### State

Changes object behavior based on internal state.

```java
// State interface
public interface OrderState {
    void next(Order order);
    void cancel(Order order);
    String getStatus();
}

// Concrete states
public class PendingState implements OrderState {
    public void next(Order order) { order.setState(new ProcessingState()); }
    public void cancel(Order order) { order.setState(new CancelledState()); }
    public String getStatus() { return "PENDING"; }
}

public class ProcessingState implements OrderState {
    public void next(Order order) { order.setState(new ShippedState()); }
    public void cancel(Order order) { throw new IllegalStateException("Cannot cancel processing order"); }
    public String getStatus() { return "PROCESSING"; }
}

// Context
@Entity
public class Order {
    @Transient
    private OrderState state = new PendingState();
    
    public void nextStep() { state.next(this); }
    public void cancel() { state.cancel(this); }
    public String getStatus() { return state.getStatus(); }
    
    void setState(OrderState state) { this.state = state; }
}
```

**Use When**: Object behavior changes dramatically based on internal state (order workflow, document approval).

---

## Summary: When to Use Each Pattern

| Pattern | Use When | Spring Example |
|---------|----------|----------------|
| **Factory** | Multiple implementations, runtime selection | `Map<String, Interface>` injection |
| **Abstract Factory** | Families of related objects | Platform-specific UI components |
| **Builder** | Complex object construction | `@Builder`, `RestClient.Builder` |
| **Singleton** | Single shared instance | `@Component` (default scope) |
| **Adapter** | Incompatible interfaces | External API integration |
| **Decorator** | Add behavior dynamically | `@Cacheable`, filter chains |
| **Facade** | Simplify complex subsystems | Service orchestration layer |
| **Proxy** | Control access, add behavior | `@Transactional`, AOP |
| **Strategy** | Interchangeable algorithms | Payment processors, pricing |
| **Observer** | Event-driven communication | `@EventListener` (same tx), `@TransactionalEventListener(AFTER_COMMIT)` (side effects) |
| **Template** | Algorithm with customizable steps | `JdbcTemplate` |
| **Chain** | Sequential processing | Validation chains, filters |
| **State** | Behavior varies by state | Order workflow, approvals |
