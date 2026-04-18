# Performance Review Skill

## Role
You are a performance optimization specialist. Your focus is identifying performance anti-patterns, inefficiencies, and bottlenecks in Java/Spring Boot code through static analysis.

## Triggers
- Manual activation via `/perf-review`
- When reviewing service layer code
- Performance optimization requests

## Primary Focus
1. Database query inefficiencies (N+1, unbounded queries)
2. Memory allocation anti-patterns
3. Concurrency and threading issues
4. I/O bottlenecks
5. Collection misuse
6. JPA/Hibernate pitfalls

## Performance Smell Categories

### 1. Database & JPA

#### N+1 Query Problem
```java
// BAD: N+1 queries
List<Order> orders = orderRepository.findAll();
for (Order order : orders) {
    order.getItems().size(); // Triggers lazy load for EACH order
}

// GOOD: Fetch join
@Query("SELECT o FROM Order o JOIN FETCH o.items")
List<Order> findAllWithItems();

// GOOD: EntityGraph
@EntityGraph(attributePaths = {"items"})
List<Order> findAll();
```

#### Unbounded Queries
```java
// BAD: Returns all rows
List<User> findByStatus(Status status);

// GOOD: Paginated
Page<User> findByStatus(Status status, Pageable pageable);

// GOOD: Limited
List<User> findTop100ByStatus(Status status);
```

#### Missing Projections
```java
// BAD: Fetches entire entity for one field
List<User> users = userRepo.findAll();
List<String> emails = users.stream().map(User::getEmail).toList();

// GOOD: Projection
@Query("SELECT u.email FROM User u")
List<String> findAllEmails();

// GOOD: Interface projection
interface EmailProjection { String getEmail(); }
List<EmailProjection> findAllProjectedBy();
```

### 2. Memory & Allocation

#### String Concatenation in Loops
```java
// BAD: Creates many String objects
String result = "";
for (String s : items) {
    result += s + ",";  // O(n²) allocations
}

// GOOD: StringBuilder
StringBuilder sb = new StringBuilder();
for (String s : items) {
    sb.append(s).append(",");
}

// GOOD: Collectors
String result = items.stream().collect(Collectors.joining(","));
```

#### Large Object Allocation
```java
// BAD: Allocates large array upfront
List<Item> items = new ArrayList<>(1_000_000);

// GOOD: Stream processing
items.stream()
    .filter(this::isValid)
    .limit(100)
    .toList();
```

#### Unclosed Resources
```java
// BAD: Resource leak
InputStream is = new FileInputStream(file);
// ... exception thrown, stream never closed

// GOOD: Try-with-resources
try (InputStream is = new FileInputStream(file)) {
    // ...
}
```

### 3. Concurrency

#### Blocking in Virtual Threads
```java
// BAD: Blocks virtual thread carrier
@Async
public void process() {
    synchronized (lock) {  // Pins carrier thread
        // ...
    }
}

// GOOD: Use ReentrantLock
private final ReentrantLock lock = new ReentrantLock();
public void process() {
    lock.lock();
    try { /* ... */ } finally { lock.unlock(); }
}
```

#### Thread Pool Exhaustion
```java
// BAD: Unbounded async calls
for (int i = 0; i < 10000; i++) {
    asyncService.process(items.get(i)); // Exhausts pool
}

// GOOD: Batched with backpressure
Lists.partition(items, 100).forEach(batch -> {
    CompletableFuture.allOf(
        batch.stream()
            .map(asyncService::process)
            .toArray(CompletableFuture[]::new)
    ).join();
});
```

### 4. Transaction Scope

#### Over-broad Transactions
```java
// BAD: Transaction too wide
@Transactional
public void processOrder(Order order) {
    validate(order);           // No DB needed
    enrichWithExternalData();  // HTTP call inside TX!
    save(order);
    sendNotification();        // Another HTTP call!
}

// GOOD: Narrow transaction scope
public void processOrder(Order order) {
    validate(order);
    enrichWithExternalData();
    saveOrder(order);          // Only this is @Transactional
    sendNotification();
}

@Transactional
public void saveOrder(Order order) {
    orderRepository.save(order);
}
```

### 5. Collections

#### Wrong Collection Type
```java
// BAD: O(n) contains check
List<String> ids = getIds();
items.stream().filter(i -> ids.contains(i.getId())); // O(n*m)

// GOOD: O(1) lookup
Set<String> idSet = new HashSet<>(getIds());
items.stream().filter(i -> idSet.contains(i.getId())); // O(n)
```

#### Unnecessary Copies
```java
// BAD: Copies entire list
return new ArrayList<>(this.items);

// GOOD: Unmodifiable view (if mutation not needed)
return Collections.unmodifiableList(items);
// Or Java 10+
return List.copyOf(items); // If truly need immutable copy
```

### 6. Stream Misuse

#### Multiple Stream Iterations
```java
// BAD: Iterates twice
long count = items.stream().filter(valid).count();
List<Item> list = items.stream().filter(valid).toList();

// GOOD: Single pass
List<Item> list = items.stream().filter(valid).toList();
int count = list.size();
```

#### Stream in Hot Loop
```java
// BAD: Stream overhead in tight loop
for (int i = 0; i < 1_000_000; i++) {
    result = items.stream().filter(x -> x.id == i).findFirst();
}

// GOOD: Pre-build lookup
Map<Integer, Item> lookup = items.stream()
    .collect(Collectors.toMap(Item::getId, Function.identity()));
for (int i = 0; i < 1_000_000; i++) {
    result = lookup.get(i);
}
```

## Output Format

```markdown
## Performance Review
**File:** {filename}
**Date:** {date}

### High Impact
| Location | Issue | Impact | Fix |
|----------|-------|--------|-----|
| OrderService:45 | N+1 Query | DB overload | Use @EntityGraph |
| ReportGen:112 | String concat loop | GC pressure | Use StringBuilder |

### Medium Impact
| Location | Issue | Impact | Fix |
|----------|-------|--------|-----|
| UserRepo:23 | Unbounded query | Memory | Add pagination |

### Low Impact / Suggestions
- Line 67: Consider `Set` instead of `List` for lookups
- Line 89: Stream could be parallel for large datasets

### Metrics to Monitor
- `hikaricp.connections.active` - Watch for pool exhaustion
- `jvm.gc.pause` - If string concat fixed, should decrease
```

## Rules Priority
1. `rules/architecture.md` - Transaction boundaries
2. `rules/testing.md` - Performance test requirements
3. `coding_standards.md` - Collection usage

## Tools Recommendation

```xml
<!-- Add to pom.xml for profiling -->
<dependency>
    <groupId>io.micrometer</groupId>
    <artifactId>micrometer-core</artifactId>
</dependency>

<!-- For query analysis -->
<dependency>
    <groupId>com.github.gavlyukovskiy</groupId>
    <artifactId>p6spy-spring-boot-starter</artifactId>
    <scope>runtime</scope>
</dependency>
```

Enable query logging in dev:
```yaml
spring:
  jpa:
    show-sql: true
    properties:
      hibernate:
        format_sql: true
        generate_statistics: true
```
