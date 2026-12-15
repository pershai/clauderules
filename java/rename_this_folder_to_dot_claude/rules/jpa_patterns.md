---
paths:
  - "**/*Entity.java"
  - "**/*Repository.java"
  - "**/entity/**/*.java"
  - "**/entities/**/*.java"
  - "**/repository/**/*.java"
  - "**/db/migration/**"
  - "**/db/changelog/**"
---

# JPA / Hibernate Patterns

Detailed rules for Spring Data JPA entity design and Hibernate behavior. Companion to `standards/architecture.md` and `standards/microservice_quality_standard.md` §1.3 (Data Access).

Most production JPA bugs come from a small set of mistakes: wrong equals/hashCode, wrong cascade, wrong fetch strategy, wrong Lombok usage. This rule catalogs them.

---

## 1. Entity Design Fundamentals

### Field Types — primitive vs wrapper

| Type | When |
|---|---|
| Primitive (`long`, `int`, `boolean`) | Field can never be null (e.g., counter, flag with default) |
| Wrapper (`Long`, `Integer`, `Boolean`) | Field may be null OR participates in JPA equality |
| `Long` for IDs (NOT `long`) | Required — Hibernate sets `null` until persist |

```java
@Entity
public class Order {
    @Id
    @GeneratedValue(...)
    private Long id;          // ✅ Wrapper — null before persist

    private int quantity;     // ✅ Primitive — has default, never null
    private Long customerId;  // ✅ Wrapper if FK can be unset
}
```

### Don't use `@Data` on JPA entities

**Lombok `@Data` is dangerous on entities** because it generates:
- `toString()` that triggers lazy collection load → may throw `LazyInitializationException`
- `equals()` / `hashCode()` based on ALL fields → breaks identity contract (see §2)

❌ Bad:
```java
@Entity
@Data                         // ⛔ triggers lazy loads, breaks equality
public class Order {
    @Id private Long id;
    @OneToMany(...) private Set<OrderItem> items;
}
```

✅ Good:
```java
@Entity
@Getter @Setter               // ✅ explicit, narrow
@ToString(exclude = "items")  // ✅ exclude lazy collections from toString
public class Order {
    @Id private Long id;
    @OneToMany(...) private Set<OrderItem> items = new HashSet<>();

    // explicit equals/hashCode — see §2
}
```

### Use a base class

```java
@MappedSuperclass
@Getter
public abstract class BaseIdEntity {
    @Id
    @GeneratedValue(strategy = GenerationType.SEQUENCE, generator = "id_seq")
    private Long id;

    @Override
    public boolean equals(Object o) {
        if (this == o) return true;
        if (!(o instanceof BaseIdEntity)) return false;
        Class<?> oEffectiveClass = o instanceof HibernateProxy
            ? ((HibernateProxy) o).getHibernateLazyInitializer().getPersistentClass()
            : o.getClass();
        Class<?> thisEffectiveClass = this instanceof HibernateProxy
            ? ((HibernateProxy) this).getHibernateLazyInitializer().getPersistentClass()
            : this.getClass();
        if (thisEffectiveClass != oEffectiveClass) return false;
        BaseIdEntity that = (BaseIdEntity) o;
        return getId() != null && Objects.equals(getId(), that.getId());
    }

    @Override
    public int hashCode() {
        return this instanceof HibernateProxy
            ? ((HibernateProxy) this).getHibernateLazyInitializer().getPersistentClass().hashCode()
            : getClass().hashCode();
    }
}
```

All entities extend `BaseIdEntity` and get correct equality / hashing for free.

---

## 2. equals / hashCode Contract for JPA

### The HibernateProxy problem

When you load `Order` via `customerRepository.findById(...)`, Hibernate may return a proxy:
```java
order.getCustomer()  // returns HibernateProxy, not Customer
```

`proxy.getClass()` returns the proxy class (e.g., `Customer$HibernateProxy$abc123`), NOT `Customer`. So naive `getClass() == other.getClass()` fails.

### Correct pattern

Use `HibernateProxy.getHibernateLazyInitializer().getPersistentClass()` to unwrap:

```java
// equals: compare effective class (unwrap proxy if needed) + id
@Override
public boolean equals(Object o) {
    if (this == o) return true;
    if (!(o instanceof BaseIdEntity)) return false;
    Class<?> oClass = o instanceof HibernateProxy
        ? ((HibernateProxy) o).getHibernateLazyInitializer().getPersistentClass()
        : o.getClass();
    Class<?> thisClass = this instanceof HibernateProxy
        ? ((HibernateProxy) this).getHibernateLazyInitializer().getPersistentClass()
        : this.getClass();
    if (thisClass != oClass) return false;
    return getId() != null && Objects.equals(getId(), ((BaseIdEntity) o).getId());
}

// hashCode: based on class (NOT id) — because id is null pre-persist
@Override
public int hashCode() {
    return this instanceof HibernateProxy
        ? ((HibernateProxy) this).getHibernateLazyInitializer().getPersistentClass().hashCode()
        : getClass().hashCode();
}
```

### Why `hashCode()` is NOT based on `id`

If `hashCode()` uses `id`:
1. Transient entity (no id yet) — `hashCode()` based on null = always same bucket
2. Persist → `id` assigned → `hashCode()` changes
3. Entity is now in WRONG bucket in HashSet → set is broken silently

Constant `hashCode` per class is the only safe option.

### Lombok `@EqualsAndHashCode` — DANGEROUS

Don't use it on entities:
```java
@EqualsAndHashCode  // ⛔ no HibernateProxy awareness; hashCode changes when fields set
```

If you must use Lombok for equals/hashCode, use `@EqualsAndHashCode(onlyExplicitlyIncluded = true)` and only annotate the `id` field with `@EqualsAndHashCode.Include`. But you STILL need to handle the HibernateProxy case manually.

**Easier**: don't use Lombok for equals/hashCode on entities. Hand-write or inherit from `BaseIdEntity`.

---

## 3. ID Generation Strategies

### Recommended: sequence per table

```java
@Entity
@SequenceGenerator(name = "order_seq", sequenceName = "order_id_seq", allocationSize = 50)
public class Order extends BaseIdEntity {
    // id inherited; override generator
    @Override
    @Id
    @GeneratedValue(strategy = GenerationType.SEQUENCE, generator = "order_seq")
    public Long getId() { return super.getId(); }
}
```

Why per-table sequence:
- Predictable, no cross-table contention
- `allocationSize = 50` lets Hibernate batch (50 inserts use 1 DB roundtrip for IDs)
- Easy to migrate / debug (each table's sequence is independent)

### `GenerationType.IDENTITY` — DON'T

`IDENTITY` makes Hibernate flush BEFORE assigning the id → kills batch insert performance.

### `GenerationType.AUTO` — DON'T

`AUTO` picks strategy per database vendor. Inconsistent across environments. Always pick explicitly.

### UUIDs — when?

Use UUID (`@GeneratedValue(strategy = UUID)`) when:
- Distributed ID generation across services
- IDs leak to clients and you want to avoid enumeration
- Cross-DB merging (no collision)

Trade-off: UUIDs are larger (16 bytes vs 8 for `Long`), slower indexes, less human-friendly. Don't default to UUID unless there's a reason.

---

## 4. Relationships and Aggregate Boundaries

Per DDD: an aggregate is a cluster of objects treated as a unit. JPA cascade/orphanRemoval mirrors aggregate ownership.

### Aggregate root owns its children

Owner→Pet → Visit example:
- **Owner** is aggregate root for pets
- **Pet** is aggregate root for visits (different aggregate)

```java
@Entity
public class Owner extends BaseIdEntity {
    // Owner OWNS its pets
    @OneToMany(mappedBy = "owner",
               cascade = CascadeType.ALL,
               orphanRemoval = true,
               fetch = FetchType.LAZY)
    private Set<Pet> pets = new HashSet<>();
}

@Entity
public class Pet extends BaseIdEntity {
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "owner_id")
    private Owner owner;

    // Pet does NOT own visits — Visit is a separate aggregate root
    // → no @OneToMany Visit collection here
    // → no cascade to Visit
}

@Entity
public class Visit extends BaseIdEntity {
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "pet_id")
    private Pet pet;
}
```

### Decision tree

```
Is the child a meaningful object on its own (queried independently, separate lifecycle)?
    │
    ├── YES → Separate aggregate root
    │   - Don't add bidirectional @OneToMany on parent
    │   - No cascade
    │   - Child has its own repository
    │
    └── NO → Part of the parent's aggregate
        - Bidirectional @OneToMany on parent + @ManyToOne on child
        - cascade = CascadeType.ALL
        - orphanRemoval = true
        - Child has NO repository (accessed via parent)
```

### `CascadeType.ALL` + `orphanRemoval = true` for owned children

Removing a Pet from `owner.getPets()` → Hibernate deletes the Pet row (orphan removal).

### Set vs List

| Collection | When | Pitfalls |
|---|---|---|
| `Set<X>` | Default — no order, no duplicates | Requires proper `equals/hashCode` |
| `List<X>` | Order matters AND `@OrderColumn` or `@OrderBy` defined | `List` + `@ManyToMany` → duplicates on join |
| `List<X>` + `@OneToMany` | OK if no `@ManyToMany` issue | Same as Set but ordered |

❌ Bad: `List<X>` with `@ManyToMany` — Hibernate generates SQL with duplicates.
✅ Good: `Set<X>` with `@ManyToMany` always.

### Bidirectional helper methods

```java
@Entity
public class Owner {
    public void addPet(Pet pet) {
        pets.add(pet);
        pet.setOwner(this);   // ✅ Sync both sides
    }

    public void removePet(Pet pet) {
        pets.remove(pet);
        pet.setOwner(null);   // ✅ Sync both sides
    }
}
```

Forgetting to sync = subtle bugs (Pet in DB still references old Owner).

---

## 5. Fetch Strategy & N+1

### Default `LAZY` for all relationships

```java
@OneToMany(fetch = FetchType.LAZY)   // ✅ default
@ManyToOne(fetch = FetchType.LAZY)   // ⚠️ JPA default is EAGER — override to LAZY
@OneToOne(fetch = FetchType.LAZY)    // ⚠️ Same
@ManyToMany(fetch = FetchType.LAZY)  // ✅ default
```

**`@ManyToOne` and `@OneToOne` default to `EAGER`** — always override explicitly to `LAZY`.

### Fetching strategy: `@EntityGraph`

When you need to load relationships, declare it at the query level:

```java
@Repository
public interface OwnerRepository extends JpaRepository<Owner, Long> {
    @EntityGraph(attributePaths = {"pets", "pets.visits"})
    Optional<Owner> findById(Long id);

    @EntityGraph(attributePaths = "pets")
    List<Owner> findByCity(String city);
}
```

OR via JPQL `JOIN FETCH`:
```java
@Query("SELECT o FROM Owner o JOIN FETCH o.pets WHERE o.id = :id")
Optional<Owner> findByIdWithPets(@Param("id") Long id);
```

### N+1 detection

In tests:
```yaml
# application-test.yml
spring:
  jpa:
    show-sql: true
    properties:
      hibernate:
        format_sql: true
```

Then count SQL statements in tests. A repository call that triggers > N+1 queries is a bug.

Tool: `Hypersistence Optimizer` or `Glowroot` detects N+1 in dev.

### Open Session in View (OSIV) — anti-pattern

Spring Boot enables OSIV by default. Disable in production:
```yaml
spring:
  jpa:
    open-in-view: false   # ✅ explicit
```

OSIV keeps the session open for the whole HTTP request → hides N+1 in services. Disabling forces you to plan fetch strategy explicitly.

---

## 6. Transactions

### `@Transactional(readOnly = true)` for queries

```java
@Service
public class OwnerService {

    @Transactional(readOnly = true)
    public OwnerDto findOwner(Long id) {
        // ✅ Read-only hint → Hibernate skips dirty checking, uses read-only flush mode
    }

    @Transactional
    public OwnerDto createOwner(CreateOwnerRequest req) {
        // ✅ Default: read-write
    }
}
```

`readOnly = true` is not just documentation — it changes Hibernate behavior:
- Skips `FlushMode.AUTO` dirty checking
- Hints to JDBC driver for read-only connection (Postgres uses this)

### Propagation

| Propagation | When |
|---|---|
| `REQUIRED` (default) | Most cases — join existing, create if none |
| `MANDATORY` | Outbox writer. The event row must commit or roll back together with the business change, so writing it outside a transaction is a bug |
| `REQUIRES_NEW` | Audit of the attempt itself (e.g. "login failed") that must survive the caller's rollback. **Never for outbox:** an event committed in its own transaction is published even when the business change rolls back (a phantom event). It also holds a second pool connection while the outer transaction waits |
| `NESTED` | Rare — savepoint |
| `NEVER` | Reading from caches outside transactions |

### Long transactions = bad

A transaction wraps EVERYTHING in the method, including external HTTP calls. Don't:

❌ Bad:
```java
@Transactional
public void processOrder(Order order) {
    order.setStatus(PROCESSED);
    paymentClient.charge(order);   // ⛔ HTTP call inside transaction!
}
```

✅ Good:
```java
public void processOrder(Order order) {
    paymentService.charge(order);  // ✅ Outside transaction

    transactionTemplate.execute(status -> {
        order.setStatus(PROCESSED);
        return null;
    });
}
```

---

## 7. Repository Patterns

### Spring Data: declarative first

```java
public interface OrderRepository extends JpaRepository<Order, Long> {
    List<Order> findByCustomerIdAndStatus(Long customerId, OrderStatus status);
    Optional<Order> findByPublicId(String publicId);
}
```

### `@Query` for complex queries

```java
@Query("SELECT o FROM Order o WHERE o.createdAt >= :since AND o.total > :amount")
List<Order> findExpensiveSince(@Param("since") Instant since, @Param("amount") BigDecimal amount);
```

### Pagination

```java
Page<Order> findByCustomerId(Long customerId, Pageable pageable);
```

Use `Pageable` — Spring handles `LIMIT/OFFSET` and total count.

### Avoid `findAll()` without paging

`orderRepository.findAll()` on a 10M-row table = OOM. Always paginate, even in admin operations.

### Native SQL — last resort

When JPA doesn't express what you need (window functions, recursive CTEs, vendor-specific):
```java
@Query(value = """
    WITH RECURSIVE ...
    """, nativeQuery = true)
List<MyResult> complexQuery();
```

Native queries lose ORM benefits — schema changes don't propagate.

### jOOQ — when?

If 30%+ of queries are complex SQL, consider jOOQ alongside JPA (or instead of). Don't introduce jOOQ for 1-2 queries.

---

## 7.1 `@ElementCollection` — Value Object Collections (not entities)

When you need a collection of simple values or value objects (not first-class entities), use `@ElementCollection`, NOT `@OneToMany`.

### When `@ElementCollection`

- Collection of primitives: `Set<String> tags`, `Set<UUID> permissionCodes`
- Collection of enums: `Set<UserRole> roles`
- Collection of small `@Embeddable` value objects: `Set<Address> addresses`
- Items have NO identity of their own — they exist only via the owning entity

### Pattern

```java
@Entity
public class User extends BaseIdEntity {

    @ElementCollection(fetch = FetchType.LAZY)
    @CollectionTable(
        name = "user_tags",
        joinColumns = @JoinColumn(name = "user_id")
    )
    @Column(name = "tag")
    private Set<String> tags = new HashSet<>();

    @ElementCollection(targetClass = UserRole.class, fetch = FetchType.LAZY)
    @CollectionTable(name = "user_roles", joinColumns = @JoinColumn(name = "user_id"))
    @Enumerated(EnumType.STRING)
    @Column(name = "role")
    private Set<UserRole> roles = new HashSet<>();
}
```

### When NOT `@ElementCollection`

If items have:
- Own ID (queried independently)
- Other relationships
- Lifecycle separate from the parent
- Multiple parents possible

→ Use `@OneToMany` with a separate entity instead.

### Decision

```
Is the item ever queried, updated, or referenced independently?
    │
    ├── YES → Separate entity + @OneToMany
    │
    └── NO  → @ElementCollection (simpler, no separate table maintenance)
```

---

## 8. Optimistic Locking with `@Version`

### Why

Multi-user systems have **concurrent writes**: two users load the same entity, edit it, both try to save. Without locking, the last write silently overwrites the first ("lost update" anomaly).

JPA `@Version` solves this:

```java
@Entity
public class Order extends BaseIdEntity {
    @Version
    private Long version;

    private OrderStatus status;
    // ...
}
```

### What happens

On every `UPDATE`, Hibernate adds `WHERE version = :loaded_version` and increments. If 0 rows updated → throws `OptimisticLockingFailureException`.

```sql
-- Hibernate generates:
UPDATE orders SET status = ?, version = ?+1 WHERE id = ? AND version = ?
```

### Required for every entity that can be concurrently edited

| Entity type | Need `@Version`? |
|---|---|
| User profile (user edits their own) | ✅ Yes |
| Order (multi-step workflow, multiple actors) | ✅ Yes |
| Counters / metrics (heavily contended) | ✅ Yes |
| Audit log (append-only) | ❌ No |
| Reference data (read-mostly, single-admin updates) | ⚠️ Optional |

### Field type

- `Long version` — sequence (default; most common)
- `Integer version` — same, smaller
- `Instant lastModified` — timestamp (rare; precision issues with concurrent writes)

Default: `Long`.

### Handling the exception

```java
@RestControllerAdvice
public class GlobalExceptionHandler {

    @ExceptionHandler(ObjectOptimisticLockingFailureException.class)
    public ProblemDetail handleConcurrentUpdate(ObjectOptimisticLockingFailureException ex) {
        ProblemDetail problem = ProblemDetail.forStatus(HttpStatus.CONFLICT);
        problem.setTitle("Concurrent modification");
        problem.setDetail("This resource was updated by another user. Reload and try again.");
        problem.setProperty("errorCode", "CONCURRENT_MODIFICATION");
        return problem;
    }
}
```

HTTP `409 Conflict` is the standard response. Frontend should: reload the data, show diff to user, let them retry.

### Pair with HTTP ETag (see `rules/rest_controllers.md` §11)

`@Version` solves DB-level race. ETag + `If-Match` extends it to HTTP layer for full optimistic concurrency.

### Pessimistic locking — when?

`PESSIMISTIC_WRITE` (`SELECT FOR UPDATE`) locks the row in DB:

```java
@Repository
public interface OrderRepository extends JpaRepository<Order, Long> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT o FROM Order o WHERE o.id = :id")
    Optional<Order> findByIdWithLock(@Param("id") Long id);
}
```

Use when:
- Hot row (very high contention — retries with optimistic would fail constantly)
- Multi-step critical section (e.g., inventory decrement + reservation)

Trade-off: locks block other transactions. Optimistic is the default; reach for pessimistic only when measured.

---

## 9. Read Models — Projections vs DTOs

For read operations, mapping `Entity → DTO` is expensive: fetch all columns, instantiate full entity, run mapper. Often you need only 3 fields.

**Spring Data Projections** let you query only what you need.

### 9.1 Interface-based projection (closed projection)

```java
public interface OwnerSummary {
    Long getId();
    String getFirstName();
    String getLastName();
    String getCity();          // matches owner.city
}

@Repository
public interface OwnerRepository extends JpaRepository<Owner, Long> {
    List<OwnerSummary> findByCity(String city);     // Spring projects directly
    Page<OwnerSummary> findAllProjectedBy(Pageable pageable);
}
```

Hibernate runs `SELECT id, first_name, last_name, city FROM owners WHERE city = ?` — no entity instantiation, no lazy proxies.

### 9.2 Class-based projection (record / DTO)

```java
public record OwnerSummaryDto(Long id, String firstName, String lastName, String city) {}

@Repository
public interface OwnerRepository extends JpaRepository<Owner, Long> {
    @Query("""
        SELECT new com.example.OwnerSummaryDto(o.id, o.firstName, o.lastName, o.city)
        FROM Owner o WHERE o.city = :city
        """)
    List<OwnerSummaryDto> findSummaryByCity(@Param("city") String city);
}
```

Or use Spring Data's class-based projection (auto-mapped by constructor params):
```java
List<OwnerSummaryDto> findAllProjectedBy();   // Spring matches constructor params to fields
```

### 9.3 Dynamic projection (one repository, multiple shapes)

```java
@Repository
public interface OwnerRepository extends JpaRepository<Owner, Long> {
    <T> List<T> findByCity(String city, Class<T> type);
}

// Usage
ownerRepository.findByCity("Riga", OwnerSummary.class);
ownerRepository.findByCity("Riga", OwnerDetail.class);
```

### Decision tree

```
Need to read but not modify?
    │
    ├── Only a few fields (5 or less)?
    │       └── Interface-based projection (simplest, fastest)
    │
    ├── Multiple shapes for the same query, decided at runtime?
    │       └── Dynamic projection (generic Class<T> param)
    │
    ├── Need nested relationships in the read model?
    │       └── Open projection with @Value or class-based with JPQL constructor expression
    │
    └── Read entity for update?
            └── Full entity load + mapper (the path we documented earlier)
```

### When NOT to use projections

- The same query result feeds BOTH a read endpoint AND an update workflow → load full entity once, map twice
- Projections with deeply nested associations get complex fast — at that point, full entity + DTO mapper is cleaner

### Anti-pattern

❌ Loading full entity, mapping to a 3-field DTO, throwing the entity away:
```java
@Transactional(readOnly = true)
public OwnerSummaryDto getSummary(Long id) {
    Owner owner = ownerRepository.findById(id).orElseThrow();    // Loads ALL fields + lazy proxies
    return new OwnerSummaryDto(owner.getId(), owner.getFirstName(), ...);   // Throws 90% away
}
```

✅ Project at the query layer:
```java
@Transactional(readOnly = true)
public OwnerSummaryDto getSummary(Long id) {
    return ownerRepository.findSummaryById(id).orElseThrow();    // SELECT only the 3 needed columns
}
```

For high-traffic list endpoints, projections can be 5-10x faster than full entity + mapper.

---

## 10. Soft Delete Pattern (with trade-offs)

Sometimes you can't physically delete a row — audit, undo, compliance constraints. Soft delete marks the row as deleted instead.

### When soft delete IS appropriate

- Audit-heavy domains (finance, healthcare, legal)
- Undo / recovery features
- Foreign keys you can't break (cascading deletes too dangerous)
- Records referenced by historical reports that should still resolve

### When soft delete is NOT appropriate

- **GDPR Right to Erasure** — soft delete violates Art. 17 (data still exists, just hidden). Use **anonymization** instead: replace PII with nulls / hashes, keep the row for FK integrity.
- High-volume operational data (e.g., session logs) — use partition + drop instead
- Simple resources without audit requirements — physical DELETE is simpler and correct

### Hibernate 6.3+ pattern

```java
@Entity
@SQLDelete(sql = "UPDATE orders SET deleted = true, deleted_at = NOW() WHERE id = ?")
@SQLRestriction("deleted = false")  // applied to all queries
public class Order extends BaseIdEntity {

    private boolean deleted = false;

    @Column(name = "deleted_at")
    private Instant deletedAt;

    // ...
}
```

| Annotation | What it does |
|---|---|
| `@SQLDelete` | Replaces the DELETE statement Hibernate generates |
| `@SQLRestriction` | (Hibernate 6.3+) Auto-adds `WHERE deleted = false` to every query |
| `@Where` | (Deprecated — use `@SQLRestriction`) |

### Migration considerations

- Adding `deleted` column = NOT NULL with DEFAULT false (backfill safe)
- Composite unique indexes need updating: `UNIQUE (email) WHERE deleted = false` (Postgres partial index)
- Application code must NEVER bypass `@SQLRestriction` (use `@Query(nativeQuery = true)` to query deleted rows for admin tools)

### Hard delete escape hatch

For admin / cleanup tools that genuinely need to remove soft-deleted rows:

```java
@Repository
public interface OrderRepository extends JpaRepository<Order, Long> {
    @Modifying
    @Query(value = "DELETE FROM orders WHERE deleted = true AND deleted_at < :before", nativeQuery = true)
    int permanentlyDeleteOlderThan(@Param("before") Instant before);
}
```

### Restoration

Add a restore method:
```java
@Modifying
@Query(value = "UPDATE orders SET deleted = false, deleted_at = NULL WHERE id = :id AND deleted = true", nativeQuery = true)
int restore(@Param("id") Long id);
```

Return the row count and check it. `0` means no such deleted order, so answer 404 and don't report success. A `void` modifying query hides that.

### Decision summary

| Scenario | Pattern |
|---|---|
| Audit / undo required | `@SQLDelete` + `@SQLRestriction` soft delete |
| GDPR erasure | Anonymize, then physical DELETE (or null PII columns) |
| Operational data, large volume | Physical DELETE + retention policy via partitioning |
| Simple CRUD with no audit | Physical DELETE |

---

## 11. DTO Mapping — Never Return Entities

### Never return entity from controller

```java
// ❌ Bad
@GetMapping("/owners/{id}")
public Owner getOwner(@PathVariable Long id) {
    return ownerRepository.findById(id).orElseThrow();
}
```

Problems:
- Lazy fields → `LazyInitializationException` after session closes
- Schema leaks (DB columns become public API)
- API can't evolve without breaking entity

```java
// ✅ Good
@GetMapping("/owners/{id}")
public OwnerDto getOwner(@PathVariable Long id) {
    return ownerService.findOwner(id);  // returns DTO
}
```

### See `rules/dto_patterns.md` and `rules/mapper_patterns.md`

For DTO design and MapStruct conventions, see the dedicated rules.

---

## 12. Common Anti-Patterns

| Antipattern | Why bad | Fix |
|---|---|---|
| `@Data` on entity | Lazy load explosion, broken equality | `@Getter @Setter` + custom equals/hashCode |
| `List<X>` with `@ManyToMany` | Duplicate rows from join | `Set<X>` |
| `@ManyToOne` without `LAZY` | Default EAGER → load entire object graph | Always `fetch = FetchType.LAZY` |
| `id`-based `hashCode()` | Set/Map breaks when id assigned post-persist | Class-based hashCode |
| `findAll()` on large table | OOM | Always paginate |
| Returning entity from controller | LazyInitException + schema leak | Return DTO |
| OSIV enabled in prod | Hides N+1, fragile lifecycle | `spring.jpa.open-in-view: false` |
| Transaction wrapping HTTP call | Connection held during slow call | Split transactional + non-transactional sections |
| `GenerationType.IDENTITY` for new entities | Kills batch insert | `SEQUENCE` with `allocationSize = 50` |
| `GenerationType.AUTO` | Vendor-dependent behavior | Pick `SEQUENCE` explicitly |
| Forgetting bidirectional sync | Pet still references old Owner in memory | Helper methods `addPet`/`removePet` |
| `@EqualsAndHashCode` Lombok on entity | No HibernateProxy awareness | Manual or `BaseIdEntity` |
| `@OneToMany` without `mappedBy` | Hibernate creates join table | Always specify `mappedBy` on inverse side |
| Lombok `@ToString` including collections | Triggers lazy load | `@ToString(exclude = "collections")` |
| No `@Version` on concurrently-edited entity | Silent lost-update anomaly | Add `@Version Long version` |
| Loading full entity to return 3 fields | Wasteful, slow, lazy-load risk | Spring Data Projection |
| Soft delete + querying without `@SQLRestriction` | Deleted rows appear in lists | Apply `@SQLRestriction("deleted = false")` |
| Using soft delete for GDPR erasure | Data still exists → violates Art. 17 | Anonymize + physical delete |
| Using `@OneToMany` for a list of strings | Unnecessary entity + table | `@ElementCollection` |
| Using `@Where` (deprecated) | Hibernate 6.3+ uses `@SQLRestriction` | Switch to `@SQLRestriction` |

---

## 13. JPA Configuration Checklist

```yaml
spring:
  jpa:
    open-in-view: false                # disable OSIV (see §5)
    hibernate:
      ddl-auto: none                   # NEVER `update`; use migrations
    properties:
      hibernate:
        jdbc:
          batch_size: 50               # batch insert/update
          time_zone: UTC               # explicit
        order_inserts: true
        order_updates: true
        query:
          in_clause_parameter_padding: true   # query cache friendliness
        format_sql: true               # dev only
        generate_statistics: true      # dev only — observe N+1
    show-sql: false                    # NEVER true in prod (perf + PII)
```

Migrations: Liquibase or Flyway (see `standards/microservice_quality_standard.md` §1.3).

---

## 14. References

- `standards/architecture.md` — broader architectural patterns
- `standards/microservice_quality_standard.md` §1.3 — Data Access scoring
- `rules/dto_patterns.md` — DTO variant design
- `rules/mapper_patterns.md` — MapStruct conventions
- [Vlad Mihalcea's blog](https://vladmihalcea.com/) — gold standard for JPA performance
- [JPA Buddy docs](https://www.jpa-buddy.com/blog/) — entity design patterns
