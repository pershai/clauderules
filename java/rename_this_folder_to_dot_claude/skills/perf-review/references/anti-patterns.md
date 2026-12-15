# Java / Spring Performance Anti-Patterns — Reference Catalog

Load only after `SKILL.md`'s workflow has picked the relevant category. Each entry: what the anti-pattern looks like, why it hurts, the shape of the fix.

## 1. Database & JPA

### N+1 Query

```java
// Anti: one query for orders, then one per order for items
List<Order> orders = orderRepository.findAll();
for (Order order : orders) {
    order.getItems().size();
}

// Prefer: fetch join in JPQL
@Query("SELECT o FROM Order o JOIN FETCH o.items")
List<Order> findAllWithItems();

// Or @EntityGraph on the repository method
@EntityGraph(attributePaths = {"items"})
List<Order> findAll();
```

### Unbounded Queries

```java
// Anti: return the whole table
List<User> findByStatus(Status status);

// Prefer: paginated
Page<User> findByStatus(Status status, Pageable pageable);

// Or limit at the repository
List<User> findTop100ByStatus(Status status);
```

### Missing Projections

```java
// Anti: full entity for a single column
List<User> users = userRepo.findAll();
List<String> emails = users.stream().map(User::getEmail).toList();

// Prefer: projected query
@Query("SELECT u.email FROM User u")
List<String> findAllEmails();

// Or interface projection
interface EmailProjection { String getEmail(); }
List<EmailProjection> findAllProjectedBy();
```

## 2. Memory & Allocation

### String Concatenation in a Loop

```java
// Anti: O(n²) allocations
String result = "";
for (String s : items) {
    result += s + ",";
}

// Prefer: StringBuilder
StringBuilder sb = new StringBuilder();
for (String s : items) {
    sb.append(s).append(",");
}
String result = sb.toString();

// Or Collectors.joining for streams
String result = items.stream().collect(Collectors.joining(","));
```

### Over-large Up-front Allocations

```java
// Anti: allocate a million-slot backing array without knowing it's needed
List<Item> items = new ArrayList<>(1_000_000);

// Prefer: stream with a bound
List<Item> topValid = items.stream()
    .filter(this::isValid)
    .limit(100)
    .toList();
```

### Unclosed Resources

```java
// Anti: exception path skips close()
InputStream is = new FileInputStream(file);
// ...

// Prefer: try-with-resources
try (InputStream is = new FileInputStream(file)) {
    // ...
}
```

## 3. Concurrency

### Blocking on Virtual Thread Carriers

```java
// Anti: synchronized block pins the carrier thread
@Async
public void process() {
    synchronized (lock) {
        // ...
    }
}

// Prefer: ReentrantLock — friendly to virtual threads
private final ReentrantLock lock = new ReentrantLock();

public void process() {
    lock.lock();
    try { /* ... */ } finally { lock.unlock(); }
}
```

### Thread Pool Exhaustion

```java
// Anti: fire-and-forget spawning without backpressure
for (int i = 0; i < 10_000; i++) {
    asyncService.process(items.get(i));
}

// Prefer: batch and join between batches
Lists.partition(items, 100).forEach(batch -> {
    CompletableFuture.allOf(
        batch.stream()
            .map(asyncService::process)
            .toArray(CompletableFuture[]::new)
    ).join();
});
```

## 4. Transaction Scope

### Over-broad `@Transactional`

```java
// Anti: HTTP calls inside a DB transaction
@Transactional
public void processOrder(Order order) {
    validate(order);
    enrichWithExternalData();
    save(order);
    sendNotification();
}

// Prefer: transaction narrowed to the DB write
public void processOrder(Order order) {
    validate(order);
    enrichWithExternalData();
    saveOrder(order);
    sendNotification();
}

@Transactional
public void saveOrder(Order order) {
    orderRepository.save(order);
}
```

## 5. Collections

### Wrong Collection Type

```java
// Anti: O(n·m) with .contains on a list
List<String> ids = getIds();
items.stream().filter(i -> ids.contains(i.getId()));

// Prefer: O(n) with a set
Set<String> idSet = new HashSet<>(getIds());
items.stream().filter(i -> idSet.contains(i.getId()));
```

### Unnecessary Copies

```java
// Anti: defensive copy when a view would do
return new ArrayList<>(this.items);

// Prefer: unmodifiable view (no allocation)
return Collections.unmodifiableList(items);

// Or Java 10+ immutable snapshot when the caller truly needs one
return List.copyOf(items);
```

## 6. Streams

### Double-iteration

```java
// Anti: stream traversed twice
long count = items.stream().filter(valid).count();
List<Item> list = items.stream().filter(valid).toList();

// Prefer: one pass, derive size from the list
List<Item> list = items.stream().filter(valid).toList();
int count = list.size();
```

### Stream in a Tight Inner Loop

```java
// Anti: stream setup + full traversal per iteration
for (int i = 0; i < 1_000_000; i++) {
    result = items.stream().filter(x -> x.id == i).findFirst();
}

// Prefer: build the lookup once
Map<Integer, Item> lookup = items.stream()
    .collect(Collectors.toMap(Item::getId, Function.identity()));
for (int i = 0; i < 1_000_000; i++) {
    result = Optional.ofNullable(lookup.get(i));
}
```
