---
paths:
  - "**/*Mapper.java"
  - "**/mapper/**/*.java"
---

# Mapper Patterns (MapStruct)

Rules for mapping between JPA entities and DTOs using MapStruct. Pairs with `rules/dto_patterns.md` (DTO design) and `rules/jpa_patterns.md` (entity design).

MapStruct generates the boilerplate, but the **patterns** for when to use which annotation matter. This rule documents the conventions.

---

## 1. Why MapStruct (not manual mappers)

| Approach | Pros | Cons |
|---|---|---|
| **MapStruct** | Compile-time codegen, fast, no reflection, IDE-friendly | Annotation-heavy, learning curve |
| **Manual mapper** | Full control | Tedious, error-prone (forget a field → silent bug) |
| **ModelMapper / Dozer** | Less verbose | Reflection-based, slow, hidden behavior |
| **BeanUtils** | Quick | Reflection, type mismatches at runtime |

**Default**: MapStruct. The only good reason for manual mappers is unusual mapping logic that MapStruct can't express cleanly.

---

## 2. Mapper Interface Setup

```java
@Mapper(
    componentModel = MappingConstants.ComponentModel.SPRING,
    unmappedTargetPolicy = ReportingPolicy.ERROR,
    nullValuePropertyMappingStrategy = NullValuePropertyMappingStrategy.IGNORE
)
public interface OwnerMapper {
    OwnerDto toDto(Owner owner);

    Owner toEntity(CreateOwnerRequest request);

    List<OwnerDto> toDtoList(List<Owner> owners);
}
```

### Required configuration

| Setting | Value | Why |
|---|---|---|
| `componentModel` | `SPRING` | Generates a Spring `@Component` — injectable |
| `unmappedTargetPolicy` | `ERROR` | Fail compile if any target field unmapped → no silent loss |
| `nullValuePropertyMappingStrategy` | `IGNORE` | For partial update — null source doesn't overwrite target |
| `injectionStrategy` | `CONSTRUCTOR` | Constructor injection (default in newer versions) |

### Avoid `unmappedSourcePolicy`

Source fields not mapped to target are EXPECTED (DTOs are usually subset of entities). Don't enforce.

---

## 3. Field Name Matching — Default Behavior

If source and target field names match, no `@Mapping` needed.

```java
@Entity
class Owner {
    Long id;
    String firstName;
    String lastName;
    String email;
}

public record OwnerDto(Long id, String firstName, String lastName, String email) {}

// All fields auto-mapped — no explicit @Mapping required
OwnerDto toDto(Owner owner);
```

---

## 4. `@Mapping` Derivation Rules

Use `@Mapping` when source and target differ.

### Rule 4.1: Renaming

```java
@Entity
class Owner {
    String firstName;
}

public record OwnerDto(String name) {}    // ← renamed

@Mapping(source = "firstName", target = "name")
OwnerDto toDto(Owner owner);
```

### Rule 4.2: Association → ID (flat with ID pattern)

When entity has `@ManyToOne` and DTO has `someId` field:

```java
@Entity
class Pet {
    @ManyToOne Owner owner;     // entity has association
}

public record PetDto(Long id, String name, Long ownerId) {}    // DTO has just ID

@Mapping(source = "owner.id", target = "ownerId")
PetDto toDto(Pet pet);
```

Convention: `<association>.id` → `<association>Id`.

### Rule 4.3: Flat field from association (inline scalar)

When DTO embeds a scalar field from an associated entity:

```java
@Entity
class Pet {
    @ManyToOne Owner owner;
}

public record PetDto(Long id, String name, String ownerName, String ownerEmail) {}

@Mapping(source = "owner.firstName", target = "ownerName")
@Mapping(source = "owner.email", target = "ownerEmail")
PetDto toDto(Pet pet);
```

Convention: `<association>.<field>` → `<association><Field>`.

### Rule 4.4: Collection → IDs

```java
@Entity
class Owner {
    @OneToMany(mappedBy = "owner") Set<Pet> pets;
}

public record OwnerDto(Long id, String firstName, Set<Long> petIds) {}

// MapStruct doesn't auto-convert Set<Pet> → Set<Long>; need a helper
@Mapping(source = "pets", target = "petIds", qualifiedByName = "petsToPetIds")
OwnerDto toDto(Owner owner);

@Named("petsToPetIds")
default Set<Long> petsToPetIds(Set<Pet> pets) {
    if (pets == null) return Set.of();
    return pets.stream().map(Pet::getId).collect(Collectors.toSet());
}
```

Helper naming convention: `<source>To<Target>` — e.g., `petsToPetIds`, `ownerToOwnerId`.

### Rule 4.5: Ignore field

When target field shouldn't be set from source (e.g., `id` on create request):

```java
@Mapping(target = "id", ignore = true)
@Mapping(target = "createdAt", ignore = true)
@Mapping(target = "pets", ignore = true)        // set separately
Owner toEntity(CreateOwnerRequest request);
```

### Rule 4.6: Constant / expression

```java
@Mapping(target = "status", constant = "ACTIVE")
@Mapping(target = "createdAt", expression = "java(java.time.Instant.now())")
Owner toEntity(CreateOwnerRequest request);
```

Prefer `expression` minimally — keep logic in mapper helper methods instead.

---

## 5. Bidirectional Mapping & `@AfterMapping`

### The reverse side problem

If entity has bidirectional `Owner ↔ Pet` and you map `OwnerDto → Owner` where `OwnerDto` contains nested `PetDto`:

```java
// Naive — Pet.owner is null after mapping!
@Mapping(target = "pets", source = "petDtos")
Owner toEntity(OwnerDto dto);
```

After mapping, `owner.pets[0].owner == null`. Hibernate won't persist the relationship correctly.

### Fix: `@AfterMapping` to set the reverse side

```java
@Mapping(target = "pets", source = "petDtos")
Owner toEntity(OwnerDto dto);

@AfterMapping
default void linkPets(@MappingTarget Owner owner) {
    if (owner.getPets() != null) {
        owner.getPets().forEach(pet -> pet.setOwner(owner));
    }
}
```

### When `@AfterMapping` is NEEDED (decision rule)

Use `@AfterMapping` when ALL of these hold:
1. Source DTO contains a nested sub-DTO (not just IDs)
2. The corresponding entity relationship is bidirectional
3. You are mapping DTO → entity (not entity → DTO)
4. The inverse side is `mappedBy` (i.e., the OTHER side is the owner)

### When NOT needed

- Entity → DTO direction (mapping for read, not persistence)
- DTO uses flat IDs (`petIds: Set<Long>`) — no nested entities to link
- Unidirectional relationship — no inverse to set

---

## 6. Partial Update / `update*` Methods

MapStruct can update an existing entity from a DTO (PATCH semantics):

```java
@BeanMapping(nullValuePropertyMappingStrategy = NullValuePropertyMappingStrategy.IGNORE)
void updateEntity(UpdateOwnerRequest request, @MappingTarget Owner target);
```

- `@MappingTarget` — the existing entity (loaded by service from repository)
- `IGNORE` strategy — null in request leaves target unchanged
- Use for PATCH endpoints

For PUT (full replace) → don't use IGNORE strategy:
```java
@BeanMapping(nullValuePropertyMappingStrategy = NullValuePropertyMappingStrategy.SET_TO_NULL)
void replaceEntity(ReplaceOwnerRequest request, @MappingTarget Owner target);
```

### partialUpdate / updateWithNull defaults

| Method type | `nullValuePropertyMappingStrategy` |
|---|---|
| `partialUpdate*` / PATCH | `IGNORE` (default) |
| `replace*` / PUT | `SET_TO_NULL` (explicit) |
| `toDto` (read) | N/A — source can't be null |
| `toEntity` (create) | N/A — target is new |

### ⚠️ `@MappingTarget` only works on MUTABLE classes

```java
// ❌ Compile error — record is immutable, can't be mutated
void updateDto(SomeRequest req, @MappingTarget OwnerDto target);   // OwnerDto is a record

// ✅ Works — Owner is a mutable entity
void updateEntity(SomeRequest req, @MappingTarget Owner target);
```

`@MappingTarget` tells MapStruct to call SETTERS on the target. Records have no setters; primary constructor only. Trying to use `@MappingTarget` on a record fails at compile time.

If you need to "update" a record, **create a new one**:
```java
// "Update" pattern for immutable records
default OwnerDto withFirstName(OwnerDto current, String newFirstName) {
    return new OwnerDto(
        current.id(),
        newFirstName,
        current.lastName(),
        current.petIds()
    );
}
```

Or use Java's record `with*` helpers (Java 24+ preview, otherwise manual).

| Target type | `@MappingTarget` works? |
|---|---|
| Mutable class (Lombok `@Data`, plain class with setters) | ✅ Yes |
| JPA `@Entity` (typically mutable) | ✅ Yes |
| `record` | ❌ No — create a new instance instead |
| Final class without setters | ❌ No |

---

## 7. Type Conversions

### Auto-handled by MapStruct

| Source type | Target type | Note |
|---|---|---|
| `String` ↔ enum | Auto | Uses `name()` / `valueOf()` |
| `Long` ↔ `long` (autoboxing) | Auto | |
| `LocalDate` ↔ `String` | With `@Mapping(dateFormat = "yyyy-MM-dd")` | |
| `OffsetDateTime` ↔ `Instant` | Auto | |
| Collection of X ↔ Collection of Y | Auto if X→Y mapping exists | |

### Null-safe collection mapping

`null` source collection → what target?

| Strategy | Result | Risk |
|---|---|---|
| Default MapStruct | `target = null` | NPE downstream when iterating |
| `CollectionMappingStrategy.SETTER_PREFERRED` | Replaces target collection (acceptable for mutable) | Replaces existing collection in `@MappingTarget` — may break Hibernate's tracking |
| Custom default in helper method | `Set.of()` / `List.of()` (empty) | Safe — downstream code never NPEs on the collection |

Recommended default: **return empty collection, not null**:

```java
@Mapper(componentModel = SPRING)
public interface OwnerMapper {

    OwnerDto toDto(Owner owner);

    // Safe collection mapping — null source → empty target
    default Set<Long> petsToPetIds(Set<Pet> pets) {
        if (pets == null) return Set.of();
        return pets.stream().map(Pet::getId).collect(Collectors.toSet());
    }
}
```

### For `@MappingTarget` updates — preserve Hibernate-managed collections

Special case: updating a JPA entity's collection. **Don't replace** the collection (Hibernate tracks it):

```java
// ❌ Bad — replaces Hibernate-managed collection → confused state
target.setPets(newPets);

// ✅ Good — modify in place
target.getPets().clear();
target.getPets().addAll(newPets);
```

MapStruct can be configured for this:
```java
@Mapper(collectionMappingStrategy = CollectionMappingStrategy.ADDER_PREFERRED, ...)
```

But for clarity, often easier to write the update logic manually for collection fields and let MapStruct handle scalars.

### Custom conversions — helper methods

```java
@Mapper
public interface OwnerMapper {

    OwnerDto toDto(Owner owner);

    default Set<Long> petsToPetIds(Set<Pet> pets) {
        if (pets == null) return Set.of();
        return pets.stream().map(Pet::getId).collect(Collectors.toSet());
    }
}
```

For complex / domain-specific conversions, use a dedicated `@Mapper(uses = SomeConverter.class)`:

```java
@Mapper(uses = MoneyConverter.class, componentModel = SPRING)
public interface OrderMapper {
    OrderDto toDto(Order order);
}

@Component
public class MoneyConverter {
    public BigDecimal toDecimal(Money money) { ... }
    public Money toMoney(BigDecimal decimal) { ... }
}
```

---

## 8. Common Anti-Patterns

| Antipattern | Why bad | Fix |
|---|---|---|
| Returning entity from controller, manual mapping in controller | Layer violation, no MapStruct codegen | Service returns DTO; mapper in service layer |
| `unmappedTargetPolicy = WARN` | Silent loss of fields | Always `ERROR` |
| Forgetting `@AfterMapping` for bidirectional DTO→entity | Reverse side null → broken persistence | Add `@AfterMapping` (§5) |
| `componentModel = "default"` (no Spring) | Mapper not injectable | `componentModel = SPRING` |
| Mapping inline scalar without explicit `@Mapping` | Compile fails (or silent miss) | Use `source = "owner.firstName"` |
| `expression = "java(...)"` for complex logic | Hard to test, hides logic in annotation | Move to helper method |
| Generating bidirectional mapper (`Owner ↔ OwnerDto` and `Pet ↔ PetDto`) without considering cycles | StackOverflow or infinite recursion at runtime | Use IDs in DTOs (`petIds`) to break cycle |
| Using same mapper for create / update / replace | Different null semantics → bugs | Separate methods per operation |
| `ReportingPolicy.IGNORE` on source | Inconsistent — silent on errors | Default `ReportingPolicy.IGNORE` on source is OK; ERROR on target |
| Auto-generating mappers via IDE without review | May miss derived fields, custom logic | Always review generated mapper code |
| Reusing `OwnerDto` for both nested and top-level | Cycles in serialization | Separate `OwnerSummaryDto` (top-level) and `OwnerNestedDto` (without back-refs) |
| `@MappingTarget` on a record | Compile error — records are immutable | `@MappingTarget` only on mutable classes (entities, Lombok `@Data`, plain classes) |
| Returning `null` collection from mapper | NPE downstream | Default to empty collection (`Set.of()`, `List.of()`) |
| Replacing Hibernate-managed collection via setter | Confuses Hibernate tracking | `clear()` + `addAll()` instead of `setX(newCollection)` |

---

## 9. Service-Layer Pattern

```java
@Service
@RequiredArgsConstructor
public class OwnerService {

    private final OwnerRepository repository;
    private final OwnerMapper mapper;

    @Transactional(readOnly = true)
    public OwnerDto findById(Long id) {
        Owner owner = repository.findById(id)
            .orElseThrow(() -> new OwnerNotFoundException(id));
        return mapper.toDto(owner);
    }

    @Transactional
    public OwnerDto create(CreateOwnerRequest request) {
        Owner owner = mapper.toEntity(request);
        Owner saved = repository.save(owner);
        return mapper.toDto(saved);
    }

    @Transactional
    public OwnerDto update(Long id, UpdateOwnerRequest request) {
        Owner owner = repository.findById(id)
            .orElseThrow(() -> new OwnerNotFoundException(id));
        mapper.updateEntity(request, owner);
        return mapper.toDto(owner);  // owner is dirty, will flush on tx commit
    }
}
```

### Rules
- Controller calls service, never the mapper directly
- Service holds the mapper as a dependency
- Mapper is stateless, can be `@Component` (Spring injects automatically)
- Mapper does pure transformation — no business logic, no validation, no DB access

---

## 10. Testing Mappers

```java
class OwnerMapperTest {

    private final OwnerMapper mapper = Mappers.getMapper(OwnerMapper.class);

    @Test
    void toDto_mapsAllFields() {
        Owner owner = new Owner();
        owner.setId(1L);
        owner.setFirstName("Alice");
        owner.setEmail("alice@example.com");

        OwnerDto dto = mapper.toDto(owner);

        assertThat(dto.id()).isEqualTo(1L);
        assertThat(dto.firstName()).isEqualTo("Alice");
        assertThat(dto.email()).isEqualTo("alice@example.com");
    }

    @Test
    void toEntity_setsBidirectionalRelationship() {
        OwnerDto dto = new OwnerDto(1L, "Alice", Set.of(new PetDto(...)));

        Owner owner = mapper.toEntity(dto);

        assertThat(owner.getPets()).allSatisfy(pet ->
            assertThat(pet.getOwner()).isSameAs(owner)
        );
    }
}
```

- Use `Mappers.getMapper(...)` for unit tests (no Spring context)
- Test edge cases: null inputs, empty collections, nested objects
- Test `@AfterMapping` produced correct bidirectional links

---

## 11. Build Setup (Maven)

```xml
<dependencies>
    <dependency>
        <groupId>org.mapstruct</groupId>
        <artifactId>mapstruct</artifactId>
        <version>${mapstruct.version}</version>
    </dependency>
</dependencies>

<build>
    <plugins>
        <plugin>
            <groupId>org.apache.maven.plugins</groupId>
            <artifactId>maven-compiler-plugin</artifactId>
            <configuration>
                <annotationProcessorPaths>
                    <path>
                        <groupId>org.mapstruct</groupId>
                        <artifactId>mapstruct-processor</artifactId>
                        <version>${mapstruct.version}</version>
                    </path>
                    <!-- MUST come AFTER Lombok if both used -->
                    <path>
                        <groupId>org.projectlombok</groupId>
                        <artifactId>lombok-mapstruct-binding</artifactId>
                        <version>0.2.0</version>
                    </path>
                </annotationProcessorPaths>
            </configuration>
        </plugin>
    </plugins>
</build>
```

### Lombok + MapStruct order matters

If both used, order is:
1. `lombok` (generates getters/setters)
2. `lombok-mapstruct-binding`
3. `mapstruct-processor` (sees Lombok-generated accessors)

Wrong order → MapStruct can't find getters/setters → silent error.

---

## 12. References

- `rules/dto_patterns.md` — DTO design (the input/output)
- `rules/jpa_patterns.md` — entity design (the entity side)
- [MapStruct docs](https://mapstruct.org/documentation/stable/reference/html/)
- [MapStruct + Lombok](https://mapstruct.org/documentation/stable/reference/html/#lombok)
