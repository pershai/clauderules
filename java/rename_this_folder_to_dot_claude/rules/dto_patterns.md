---
paths:
  - "**/*Dto.java"
  - "**/*DTO.java"
  - "**/*Request.java"
  - "**/*Response.java"
  - "**/dto/**/*.java"
---

# DTO Patterns

Rules for designing Data Transfer Objects in Java/Spring projects. Pairs with `rules/mapper_patterns.md` (mapping) and `rules/jpa_patterns.md` (why never return entities).

DTOs are the contract between your service and the outside world. Get them wrong and you either leak the database schema or hand-build endless mappers.

---

## 1. The Variant Decision Tree

For each DTO class, pick the right kind based on context.

```
DTO needed
   │
   ├── Kotlin project?
   │       └── data class
   │
   ├── Java project with Lombok configured?
   │       └── Lombok @Data class
   │
   ├── Java 16+ AND no Lombok?
   │       └── record
   │
   └── Otherwise (Java < 16 OR mutable required)
           └── plain class with explicit getters/setters
```

### Examples

**Kotlin data class** (only if Kotlin project):
```kotlin
data class OwnerDto(
    val id: Long,
    val firstName: String,
    val lastName: String,
    val petIds: Set<Long>
)
```

**Java record** (Java 16+, no Lombok, immutable):
```java
public record OwnerDto(
    Long id,
    String firstName,
    String lastName,
    Set<Long> petIds
) {}
```

**Lombok class** (if Lombok configured in project):
```java
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class OwnerDto {
    private Long id;
    private String firstName;
    private String lastName;
    private Set<Long> petIds;
}
```

**Plain class** (no Lombok, pre-Java 16):
```java
public class OwnerDto {
    private Long id;
    private String firstName;
    private String lastName;
    private Set<Long> petIds;

    // ... getters, setters, equals, hashCode
}
```

### Rules per variant

| Variant | Mutability | Equality | Validation works? |
|---|---|---|---|
| record | Immutable | Auto from components | ✅ `@NotNull` etc. on components |
| Kotlin data class | Mutable (`var`) or immutable (`val`) | Auto from properties | ✅ |
| Lombok `@Data` | Mutable | Auto from all fields | ✅ |
| Plain class | Mutable | Manual | ✅ |

### Avoid mixing variants in the same module

If the module uses records, ALL its DTOs should be records (unless one specifically needs mutability). Mixed style confuses readers and mappers.

---

## 2. The "Flat with ID" Pattern (No Nested DTOs by Default)

For associations, prefer **flat representation** over nested DTOs.

### ❌ Bad: nested DTOs everywhere

```java
public record OwnerDto(
    Long id,
    String firstName,
    Set<PetDto> pets,           // ⛔ Nested
    AddressDto address          // ⛔ Nested
) {}
```

Problems:
- N+1 risk if backend not careful
- Cyclic refs (`PetDto.owner.pets.owner.pets...`)
- Hard to evolve (changing `PetDto` cascades into many parents)
- Over-fetching: API consumer may not need pet details to list owners

### ✅ Good: flat with IDs

```java
public record OwnerDto(
    Long id,
    String firstName,
    Set<Long> petIds,                    // ✅ Just IDs
    String addressCity,                  // ✅ Inline scalar from association
    String addressStreet                 // ✅
) {}
```

- API consumer asks for pet details separately if needed
- No cycles
- One DTO change at a time

### When nested IS appropriate

Embed a nested DTO when:
1. The relationship is composition (not just reference) — e.g., `Address` is part of `Owner`, never queried alone
2. The consumer ALWAYS needs both together — measured, not assumed
3. The nested object is small AND immutable

```java
public record OwnerDto(
    Long id,
    String firstName,
    AddressDto address          // ✅ Composition; Address only exists with Owner
) {}

public record AddressDto(String street, String city, String zip) {}
```

### Sub-DTO consistency rules

If you nest a sub-DTO, follow the same variant rule:
- Outer record → inner must be record (records can't contain non-record cleanly for equals/hashCode purity)
- Outer Lombok `@Data` → inner can be `@Data` or record
- Outer plain class → anything

❌ Bad: `record OwnerDto(... @Data Class AddressDto ...)` — mixed style smells

---

## 3. Back-Reference Filtering

When generating DTOs from JPA entities with bidirectional relationships, **don't include the reverse side**.

### Example

Entities:
```java
@Entity
class Owner {
    @OneToMany(mappedBy = "owner") Set<Pet> pets;
}

@Entity
class Pet {
    @ManyToOne Owner owner;     // ← reverse reference
}
```

### ❌ Bad: include `owner` in `PetDto`

```java
public record PetDto(
    Long id,
    String name,
    OwnerDto owner      // ⛔ Reverse reference
) {}
```

Result: infinite recursion in serialization (`Owner.pets[0].owner.pets[0].owner...`).

### ✅ Good: include `ownerId` only (flat with ID)

```java
public record PetDto(
    Long id,
    String name,
    Long ownerId        // ✅ Just the ID; consumer can fetch Owner separately
) {}
```

### Detection rule

When generating a DTO from an entity:
- Walk relationships
- If a relationship is `@ManyToOne` AND the inverse side (`@OneToMany`) exists in another entity, the field is a **back-reference**
- Replace with `xxxId` (the ID) — never embed the full object

---

## 4. Validation on DTOs

Use Bean Validation (`jakarta.validation.constraints.*`) on input DTOs.

```java
public record CreateOwnerRequest(
    @NotBlank @Size(max = 100) String firstName,
    @NotBlank @Size(max = 100) String lastName,
    @Email @NotBlank String email,
    @Pattern(regexp = "\\d{10}") String phone
) {}
```

Then in controller:
```java
@PostMapping("/owners")
public OwnerDto create(@Valid @RequestBody CreateOwnerRequest req) {
    return ownerService.create(req);
}
```

### Required annotations

| Annotation | Use for |
|---|---|
| `@NotNull` | Reference type that cannot be null |
| `@NotBlank` | String that must not be null/empty/whitespace |
| `@NotEmpty` | Collection / Map that must have ≥ 1 element |
| `@Size(min/max)` | String / Collection length bounds |
| `@Min` / `@Max` | Number bounds |
| `@Pattern` | Regex |
| `@Email` | Email format |
| `@Positive` / `@PositiveOrZero` | Number > 0 / ≥ 0 |

### Cross-field validation via record compact constructor

Bean Validation handles per-field rules (`@NotNull`, `@Size`, `@Pattern`). For **cross-field invariants** (e.g., "end date must be after start date"), use the record's compact constructor:

```java
public record DateRangeRequest(
    @NotNull LocalDate startDate,
    @NotNull LocalDate endDate
) {
    public DateRangeRequest {  // compact constructor — runs after Bean Validation
        if (endDate.isBefore(startDate)) {
            throw new IllegalArgumentException("endDate must be on or after startDate");
        }
    }
}
```

For plain / Lombok classes, validate in a service method or a custom `@AssertTrue` method:
```java
public record BookingRequest(LocalDate start, LocalDate end, int guests) {

    @AssertTrue(message = "end must be after start")
    public boolean isValidRange() {
        return end != null && start != null && !end.isBefore(start);
    }
}
```

`@AssertTrue` is invoked by Bean Validation when `@Valid` is applied. Naming convention: `isValid<Thing>()`.

### Validation groups (for create vs update)

```java
public interface OnCreate {}
public interface OnUpdate {}

public record OwnerRequest(
    @Null(groups = OnCreate.class)
    @NotNull(groups = OnUpdate.class)
    Long id,

    @NotBlank(groups = {OnCreate.class, OnUpdate.class})
    String firstName
) {}

@PostMapping("/owners")
public OwnerDto create(@Validated(OnCreate.class) @RequestBody OwnerRequest req) {
    return service.create(req);
}

@PutMapping("/owners/{id}")
public OwnerDto update(@Validated(OnUpdate.class) @RequestBody OwnerRequest req) {
    return service.update(req);
}
```

---

## 5. Input vs Output DTOs

Often the same entity needs different DTOs for read vs write.

### Pattern: separate request / response DTOs

```java
// Inbound (write)
public record CreateOwnerRequest(@NotBlank String firstName, @NotBlank String lastName) {}
public record UpdateOwnerRequest(@NotBlank String firstName, @NotBlank String lastName) {}

// Outbound (read)
public record OwnerDto(Long id, String firstName, String lastName, Instant createdAt) {}
```

- Request has no `id`, `createdAt` (server-generated)
- Response includes `id`, `createdAt`
- Validation lives on request

### When to merge

If create / update / response are nearly identical AND you're confident they'll stay that way, one DTO is OK. But changing one later breaks both — start separate, merge only when proven safe.

---

## 5.1 NEVER Include Secrets in Output DTOs

The fastest way to leak secrets is to forget that "the entity has a password hash" and let a mapper blindly copy it into the response DTO.

### Forbidden fields in any outbound DTO

- `passwordHash`, `password` (even if empty)
- `apiToken`, `accessToken`, `refreshToken`, `clientSecret`
- `mfaSecret`, `totpSeed`, `recoveryCodes`
- `internalNotes`, `adminComments` (if hidden from end users)
- `auditData` containing PII not relevant to the consumer
- Private keys, signed JWTs (these go in headers, not body)
- Internal IDs that should not leak (database row IDs sometimes; UUIDs preferred for public ID)

### Enforcement: explicit mapper fields, not blind copy

❌ Bad:
```java
@Mapper
public interface UserMapper {
    UserDto toDto(User user);   // ⛔ Copies passwordHash too!
}
```

If `UserDto` has a `passwordHash` field even accidentally, MapStruct will set it.

✅ Good:
```java
public record UserDto(
    Long id,
    String email,
    String firstName,
    String lastName,
    Instant createdAt
    // NO passwordHash, NO tokens
) {}

@Mapper(unmappedTargetPolicy = ReportingPolicy.ERROR)
public interface UserMapper {
    UserDto toDto(User user);
}
```

If `User` has fields not in `UserDto`, MapStruct simply doesn't map them (source fields don't have to be exhaustive — only target fields do, when `unmappedTargetPolicy = ERROR`).

### CI guard: deny patterns in DTO source

Optional but powerful — a CI grep step:

```bash
# In CI, fail if a `*Dto.java` mentions known-sensitive fields
grep -rE "(passwordHash|apiToken|refreshToken|mfaSecret)" src/main/java/**/*Dto.java && exit 1
```

Or an ArchUnit rule:
```java
@ArchTest
static final ArchRule no_secrets_in_dtos = noClasses()
    .that().resideInAPackage("..dto..")
    .should().haveSimpleNameMatching(".*Dto")
    .andShould(... contain field names matching forbidden patterns ...);
```

### Special case: write-only fields (passwords on create)

`CreateUserRequest` MUST accept password but `UserDto` MUST NOT return it:

```java
public record CreateUserRequest(
    @NotBlank @Email String email,
    @NotBlank @Size(min = 12) String password    // inbound only
) {}

public record UserDto(Long id, String email, String firstName) {}   // outbound — no password
```

Separate types per direction = security boundary that compiles.

### Logging note

Same rule applies to log statements: never log a full user / token / secret object. Use PII masking (per `standards/microservice_quality_standard.md` §1.7).

---

## 6. Collection Flattening Helper

For association-as-IDs pattern (§2), name the field clearly:

| Association | Flat field | Type |
|---|---|---|
| `Set<Pet> pets` | `petIds` | `Set<Long>` |
| `List<OrderItem> items` | `itemIds` | `List<Long>` |
| `Pet pet` (single) | `petId` | `Long` |

Plural source → plural ID name. Singular → singular.

---

## 7. Class Name Collision

When generating a DTO, check the project for existing classes named the same:

```bash
# Check for existing DTO classes
grep -r "class OwnerDto" src/main/java/
grep -r "record OwnerDto" src/main/java/
```

If exists:
- If the same shape — reuse
- If different shape — disambiguate by package (`api.dto.OwnerDto` vs `admin.dto.OwnerDto`) OR by suffix (`OwnerDto` vs `OwnerSummaryDto` vs `OwnerDetailDto`)

Naming convention: `<Entity><Purpose>Dto` (e.g., `OwnerSummaryDto`, `OwnerDetailDto`, `OwnerCreateRequest`).

---

## 8. Naming Conventions

| Suffix | Meaning |
|---|---|
| `*Dto` | Generic data transfer object |
| `*Request` | Inbound — body of POST/PUT/PATCH |
| `*Response` | Outbound — body of response (sometimes used instead of `*Dto`) |
| `*Summary` | Short version (list endpoint) |
| `*Detail` | Full version (single-resource endpoint) |
| `*Filter` / `*Criteria` | Query parameters wrapper |
| `*View` | Spring Data projection (interface) |

Pick ONE convention per project and stick to it. Common pair: `OwnerSummaryDto` (list view) + `OwnerDetailDto` (single view) + `CreateOwnerRequest` / `UpdateOwnerRequest` (writes).

---

## 9. Package Layout

```
src/main/java/com/example/owner/
├── api/
│   ├── OwnerController.java
│   └── dto/
│       ├── OwnerSummaryDto.java
│       ├── OwnerDetailDto.java
│       ├── CreateOwnerRequest.java
│       └── UpdateOwnerRequest.java
├── service/
│   ├── OwnerService.java
│   └── OwnerMapper.java
└── domain/
    └── Owner.java                 (the entity)
```

- DTOs live next to the controller that produces/consumes them
- Entities NEVER live in `api/` — strict layer separation
- Mappers in `service/` (called by service, hidden from controller)

---

## 10. Jackson Serialization Annotations

Jackson auto-serializes DTOs, but a few annotations make the API contract explicit and prevent subtle bugs.

### Class-level: omit nulls

```java
@JsonInclude(JsonInclude.Include.NON_NULL)
public record OwnerDto(
    Long id,
    String firstName,
    String middleName,    // may be null — omitted from JSON if so
    String lastName
) {}
```

Cleaner JSON for consumers. Also configurable globally in Jackson config (see `rules/rest_controllers.md` §7), but per-DTO override is fine.

### Field-level: explicit name

```java
public record PaymentDto(
    Long id,
    @JsonProperty("amount_usd") BigDecimal amount,   // JSON: "amount_usd"
    @JsonProperty("created_at") Instant createdAt    // JSON: "created_at"
) {}
```

Use when the external API contract requires snake_case but Java is camelCase. Or globally configure `PropertyNamingStrategies.SNAKE_CASE`.

### The `is*` boolean trap

Jackson defaults treat `boolean isActive` as the field name **`active`** (strips the `is` prefix on serialization), but **input** must use `active` too.

```java
// Entity / DTO
private boolean isActive;

// Serialized as:
{ "active": true }

// NOT { "isActive": true }!
```

This bites every team eventually. Two fixes:

**Option A — name it without `is` prefix**:
```java
public record UserDto(Long id, String email, boolean active) {}  // ✅ field literally "active"
```

**Option B — use `@JsonProperty` to fix it**:
```java
public record UserDto(
    Long id,
    String email,
    @JsonProperty("isActive") boolean isActive
) {}
```

Option A is cleaner. Avoid `is*` prefixed boolean field names if you can.

### Polymorphic types

For inheritance / unions in JSON:

```java
@JsonTypeInfo(use = JsonTypeInfo.Id.NAME, property = "type")
@JsonSubTypes({
    @JsonSubTypes.Type(value = EmailNotification.class, name = "email"),
    @JsonSubTypes.Type(value = SmsNotification.class, name = "sms")
})
public sealed interface NotificationRequest permits EmailNotification, SmsNotification {}

public record EmailNotification(String email, String subject, String body) implements NotificationRequest {}
public record SmsNotification(String phone, String message) implements NotificationRequest {}
```

JSON:
```json
{ "type": "email", "email": "...", "subject": "..." }
{ "type": "sms", "phone": "...", "message": "..." }
```

Java sealed interfaces + Jackson `@JsonTypeInfo` give type-safe union DTOs.

### Don't override Jackson behaviors in every DTO

Configure globally in `JacksonConfig` (per `rules/rest_controllers.md` §7) for project-wide defaults:
- `NON_NULL` inclusion
- ISO-8601 dates
- Snake case naming (if needed)

Per-DTO annotations only for **deviations from the global default**.

### Anti-patterns

| Antipattern | Why bad | Fix |
|---|---|---|
| `is<Field>` boolean naming | Jackson strips `is` on serialization → field name surprise | Name field without `is` prefix OR `@JsonProperty` |
| `@JsonInclude(NON_NULL)` on every DTO | Repetitive | Configure globally; override per-DTO only when different |
| Custom serializers in DTO | Mixing DTO + serialization logic | Put in `JacksonConfig` module |
| Snake case via `@JsonProperty` on every field | Tedious, error-prone | `PropertyNamingStrategies.SNAKE_CASE` globally |

---

## 11. Pagination Response

For list endpoints, wrap in a paginated response.

**Spring Boot 3.2+**: use `PagedModel`:
```java
@GetMapping
public PagedModel<OwnerSummaryDto> list(@PageableDefault Pageable pageable) {
    Page<OwnerSummaryDto> page = service.findAll(pageable);
    return new PagedModel<>(page);
}
```

**Spring Boot 3.0–3.1**: use `Page<OwnerSummaryDto>` directly — Spring serializes it (but format is unstable across versions).

**Older**: define your own `PageResponse<T>`:
```java
public record PageResponse<T>(
    List<T> content,
    int page,
    int size,
    long totalElements,
    int totalPages
) {}
```

See `rules/rest_controllers.md` for the controller-side conventions.

---

## 12. Anti-Patterns Checklist

| Antipattern | Why bad | Fix |
|---|---|---|
| Returning JPA entity from controller | Lazy load explosion + schema leak | Always DTO |
| `Map<String, Object>` instead of DTO | No type safety, no validation, no docs | Define a proper DTO |
| Same DTO for create / update / response | Conflicting concerns (request validation vs response shape) | Separate request / response DTOs |
| Cyclic DTOs (Owner→Pet→Owner) | Infinite serialization recursion | Back-reference filtering (§3) |
| Deeply nested DTOs (3+ levels) | Over-fetching, hard to maintain | Flat with IDs |
| Mixing record + Lombok in same module | Inconsistent style, confusion | Pick one variant per module |
| Missing `@Valid` in controller | Validation bypassed | Always `@Valid @RequestBody` |
| Mutable record-like classes via setters | Loses the "record-ness" — semantic mismatch | Use record if immutable, plain class if mutable |
| `Long ownerId` when entity is `String` | Type mismatch with DB | Match the ID type to the entity ID |
| Validation on response DTOs | Wrong direction — only validate input | Validate requests, not responses |
| `List<X>` when order doesn't matter | Inconsistent | `Set<X>` for unordered collections |
| Including `passwordHash` / `*Token` in output DTO | Security breach | Separate DTO per direction; explicit fields only |
| Cross-field validation via Bean Validation annotation | Most validators are per-field | Record compact constructor or `@AssertTrue` |
| `is<Field>` boolean field name | Jackson strips `is` → API name surprise | Name field without `is` prefix |
| `@JsonInclude(NON_NULL)` repeated on every DTO | Boilerplate | Configure globally in Jackson |

---

## 13. References

- `rules/mapper_patterns.md` — MapStruct conventions for DTO↔entity mapping
- `rules/jpa_patterns.md` — why never return entities; back-reference origins
- `rules/rest_controllers.md` — controller-side conventions
- [Jakarta Bean Validation 3.0 spec](https://jakarta.ee/specifications/bean-validation/3.0/)
- [Spring Data Pageable docs](https://docs.spring.io/spring-data/commons/reference/repositories/core-concepts.html#repositories.special-parameters)
