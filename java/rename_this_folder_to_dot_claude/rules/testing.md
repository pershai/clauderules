---
paths:
  - "**/src/test/**"
  - "**/*Test.java"
  - "**/*Tests.java"
  - "**/*IT.java"
---

# Testing Guidelines

## General Rules

1. Use JUnit 5 (Jupiter) for all tests
2. Use Mockito for dependencies at the system boundary: repositories, clients, publishers, the clock (§ What to Mock)
3. New services must be fully covered with tests
4. Don't test third-party libraries
5. Don't test Java language functionality
6. Test what code **does**, not what it **calls**:
   - Returns expected output
   - Throws (or doesn't throw) specific exceptions
   - Writes expected data to database
   - Sends correct payload to an API
   - Handles API responses correctly
7. Follow the Arrange-Act-Assert pattern
8. No assertion that can be skipped: none inside an `if`, an `Optional.ifPresent` or a loop over a collection that may be empty (§ Assertions That Cannot Fail)

## Test Categories

Tests are organized into two categories:
- **Unit tests** - Fast, isolated, mocked dependencies
- **Integration tests** - Real external interactions

### Decision Guide: Unit vs Integration

| If the test needs... | Put it in... |
|---------------------|--------------|
| Database connection | `src/test/.../integration/` |
| External API calls | `src/test/.../integration/` |
| Spring context loading | `src/test/.../integration/` |
| Message queue interaction | `src/test/.../integration/` |
| Only mocks, pure logic | `src/test/.../unit/` |

## Unit Tests

Fast, isolated tests with mocked dependencies.

```java
@ExtendWith(MockitoExtension.class)
class UserServiceTest {

    @Mock
    private UserRepository userRepository;
    
    @Mock
    private PasswordEncoder passwordEncoder;
    
    @InjectMocks
    private UserService userService;
    
    @Test
    void createUser_WithValidRequest_ReturnsCreatedUser() {
        // Arrange
        var request = new CreateUserRequest("john@example.com", "password123");
        var savedUser = new User(1L, "john@example.com", "encodedPassword");
        
        when(passwordEncoder.encode("password123")).thenReturn("encodedPassword");
        when(userRepository.save(any(User.class))).thenReturn(savedUser);
        
        // Act
        User result = userService.createUser(request);
        
        // Assert
        assertThat(result.getId()).isEqualTo(1L);
        assertThat(result.getEmail()).isEqualTo("john@example.com");
        verify(userRepository).save(any(User.class));
    }
    
    @Test
    void findById_WhenUserNotFound_ThrowsException() {
        // Arrange
        when(userRepository.findById(999L)).thenReturn(Optional.empty());
        
        // Act & Assert
        assertThatThrownBy(() -> userService.findById(999L))
            .isInstanceOf(UserNotFoundException.class)
            .hasMessageContaining("999");
    }
}
```

### Parameterized Tests

```java
@ParameterizedTest
@CsvSource({
    "100, 10, 10.0",
    "200, 20, 40.0",
    "50, 5, 2.5"
})
void calculateDiscount_WithVariousInputs_ReturnsExpectedResult(
        double price, int discountPercent, double expectedDiscount) {
    
    double result = calculator.calculateDiscount(price, discountPercent);
    
    assertThat(result).isEqualTo(expectedDiscount);
}

@ParameterizedTest
@MethodSource("invalidEmailProvider")
void validateEmail_WithInvalidEmail_ThrowsException(String invalidEmail) {
    assertThatThrownBy(() -> validator.validateEmail(invalidEmail))
        .isInstanceOf(ValidationException.class);
}

static Stream<String> invalidEmailProvider() {
    return Stream.of("", "notanemail", "@missing.com", "missing@", null);
}
```

## Integration Tests

Tests with real Spring context and dependencies.

```java
@SpringBootTest
@AutoConfigureMockMvc
@Testcontainers
class UserControllerIntegrationTest {

    @Container
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16");
    
    @Autowired
    private MockMvc mockMvc;
    
    @Autowired
    private UserRepository userRepository;
    
    @DynamicPropertySource
    static void configureProperties(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", postgres::getJdbcUrl);
        registry.add("spring.datasource.username", postgres::getUsername);
        registry.add("spring.datasource.password", postgres::getPassword);
    }
    
    @BeforeEach
    void setUp() {
        userRepository.deleteAll();
    }
    
    @Test
    void createUser_WithValidRequest_Returns201() throws Exception {
        String requestBody = """
            {
                "email": "test@example.com",
                "password": "password123"
            }
            """;
        
        mockMvc.perform(post("/api/v1/users")
                .contentType(MediaType.APPLICATION_JSON)
                .content(requestBody))
            .andExpect(status().isCreated())
            .andExpect(jsonPath("$.email").value("test@example.com"))
            .andExpect(jsonPath("$.id").exists());
        
        assertThat(userRepository.count()).isEqualTo(1);
    }
}
```

### Repository Tests

```java
@DataJpaTest
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Testcontainers
class UserRepositoryTest {

    @Container
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16");
    
    @Autowired
    private UserRepository userRepository;
    
    @Test
    void findByEmail_WhenUserExists_ReturnsUser() {
        // Arrange
        User user = new User(null, "test@example.com", "password");
        userRepository.save(user);
        
        // Act
        Optional<User> result = userRepository.findByEmail("test@example.com");
        
        // Assert
        assertThat(result).isPresent();
        assertThat(result.get().getEmail()).isEqualTo("test@example.com");
    }
}
```

## Test Structure

```
src/test/java/com/example/myapp/
├── unit/
│   ├── service/
│   │   └── UserServiceTest.java
│   └── util/
│       └── ValidationUtilTest.java
├── integration/
│   ├── controller/
│   │   └── UserControllerIntegrationTest.java
│   └── repository/
│       └── UserRepositoryTest.java
└── TestApplication.java
```

## Assertions

Use AssertJ for fluent assertions:

```java
// Collections
assertThat(users).hasSize(3);
assertThat(users).extracting(User::getEmail).contains("a@test.com", "b@test.com");

// Objects
assertThat(user).isNotNull();
assertThat(user.getName()).isEqualTo("John");

// Exceptions
assertThatThrownBy(() -> service.process(null))
    .isInstanceOf(IllegalArgumentException.class)
    .hasMessageContaining("cannot be null");

// Optional
assertThat(result).isPresent().hasValueSatisfying(user -> 
    assertThat(user.getEmail()).endsWith("@example.com"));
```

### Assertions That Cannot Fail

An assertion behind a condition does not run when the condition is false, and the test passes green. A missing result is exactly the regression the test should catch.

```java
// BAD - result == null => nothing is asserted => the test passes
if (result != null) {
    assertThat(result.getName()).isEqualTo("Apple Inc.");
}
found.ifPresent(user -> assertThat(user.getEmail()).isEqualTo("a@test.com")); // empty => no assertion
for (Order order : orders) {                                                   // empty list => no assertion
    assertThat(order.getStatus()).isEqualTo(PAID);
}

// GOOD - assert existence and size first
assertThat(result).isNotNull();
assertThat(result.getName()).isEqualTo("Apple Inc.");
assertThat(found).hasValueSatisfying(user -> assertThat(user.getEmail()).isEqualTo("a@test.com"));
assertThat(orders).hasSize(3).allSatisfy(order -> assertThat(order.getStatus()).isEqualTo(PAID));
```

## What to Mock

Mock the system boundary: what the unit does not own, or cannot run fast and the same way every time. Use the real thing for your own code.

| Mock in a unit test | Use the real instance |
|---|---|
| Repositories, `JdbcTemplate`, `EntityManager` | MapStruct mappers (`Mappers.getMapper(OwnerMapper.class)`), validators, converters |
| HTTP clients (`RestClient`, `WebClient`, Feign) | Domain classes, value objects and records of the same module |
| Message publishers (`KafkaTemplate`, `StreamBridge`) | Pure helper and calculation classes |
| `Clock` (inject it, `Clock.fixed(...)` in the test), UUID and random suppliers | JDK and library types: collections, `Optional`, `BigDecimal` |
| Payment, mail and SMS gateways; `PasswordEncoder` (slow by design) | |

A verified interaction is behaviour when it crosses the boundary: `verify(paymentClient).charge(orderId, amount)` says what the service did to the world, `verify(orderMapper).toDto(order)` only says how it did it. What a mocked boundary really does is covered by an integration test (Testcontainers, WireMock), not taken from the mock.

## Test Anti-Patterns

Each of these passes while the behaviour is broken, or breaks while it is fine.

| Anti-pattern | Looks like | Instead |
|---|---|---|
| Coupled to the implementation | `verify` on your own mappers or helpers, `InOrder` over internal calls, a private method called through reflection, a field read with `ReflectionTestUtils`, a `@Spy` on the class under test | Assert the return value, the saved state or the payload at the boundary. A refactor that keeps the behaviour keeps the test green |
| Tautological | The expected value computed with the code's own formula; asserting the value a mock was told to return (a stubbed mapper's output compared with itself); `isNotNull()` as the only assertion | Hard-code the expected value, worked out by hand from the requirement |
| Mock drift | A stub returns what the real dependency never does: `save` returning its argument with `id == null`, a client answering 200 where the real API answers 404, `Optional.of(...)` for a row the real query filters out as soft-deleted | Stub with what the real one returns (from an integration test or the API contract); keep one integration test on the real dependency |
| Over-specified | `verifyNoMoreInteractions`, `times(1)` on every call, the whole exception message matched word for word | Verify only the interactions that are the behaviour: the charge made once, the event published once |

## Test-First Changes

For a bug fix, and for each truth of a change plan (`templates/change-plan.md` § Must Be True When Done):

1. **Red for the right reason.** Write the test, run it, and see it fail on its assertion: not on a compile error, a missing bean or a broken fixture. A test never seen red may test nothing.
2. **One behaviour at a time.** Test, code, green, then the next behaviour. Not all the tests first and all the code after (horizontal slicing): tests written far ahead test an imagined design, and a batch of red tests hides which one a change turned green.
3. **Agree on the seams first.** For a new component, settle the public method the tests call and the boundary that is mocked (§ What to Mock) with the user or in the change plan, before writing the tests. Tests written against a seam that later moves are rewritten with it.
4. **Refactor only on green**, and leave the tests unchanged while refactoring. A test that has to change during a refactor was coupled to the implementation.

## Test Naming with @DisplayName

```java
@Test
@DisplayName("Should return user when valid ID is provided")
void findById_WithValidId_ReturnsUser() { }

@Test
@DisplayName("Should throw ResourceNotFoundException when user does not exist")
void findById_WithInvalidId_ThrowsException() { }
```

## Test Data Generation with Instancio

Use Instancio to generate random test objects instead of manually setting fields:

```java
// Generate a complete random entity
User user = Instancio.create(User.class);

// Customize specific fields
User user = Instancio.of(User.class)
    .set(field(User::getEmail), "test@example.com")
    .ignore(field(User::getId))
    .create();

// Generate a list
List<User> users = Instancio.ofList(User.class).size(10).create();

// With a model for reuse
Model<User> userModel = Instancio.of(User.class)
    .set(field(User::getStatus), Status.ACTIVE)
    .toModel();

User user1 = Instancio.create(userModel);
User user2 = Instancio.create(userModel);
```

Add dependency:
```xml
<dependency>
    <groupId>org.instancio</groupId>
    <artifactId>instancio-junit</artifactId>
    <version>${instancio.version}</version>
    <scope>test</scope>
</dependency>
```

## Coverage Requirements

| Metric | Minimum | Target |
|--------|---------|--------|
| Line coverage | 80% | 90% |
| Branch coverage | 70% | 80% |
| Services | 80% | 95% |

Enforce via JaCoCo in Maven build (see `rules/maven.md`).

## Running Tests

```bash
# Run all tests
mvn test

# Run specific test class
mvn test -Dtest=UserServiceTest

# Run single test method
mvn test -Dtest=UserServiceTest#findById_WithValidId_ReturnsUser

# Run integration tests only
mvn verify -Pfailsafe

# Run with coverage report
mvn test jacoco:report

# Check coverage thresholds
mvn verify
```

## Test Rules Summary

| Rule | Description |
|------|-------------|
| Stack | JUnit 5, AssertJ, Mockito |
| Integration DB | Testcontainers only (no H2) |
| Assertions | AssertJ only (prevents argument order mistakes) |
| Assertions that cannot fail | None inside `if` / `ifPresent` / a loop: assert existence and size first |
| Mocks | Only at the system boundary (repositories, clients, publishers, `Clock`); your own classes are real |
| Test-first | A new test is seen red on its assertion before the code that turns it green |
| Data generation | Instancio for random test objects |
| Naming | @DisplayName with human-readable descriptions |
| Isolation | @Transactional with rollback, avoid @DirtiesContext |
