# Testing Guidelines

## General Rules

1. Use JUnit 5 (Jupiter) for all tests
2. Use Mockito for mocking dependencies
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
| Data generation | Instancio for random test objects |
| Naming | @DisplayName with human-readable descriptions |
| Isolation | @Transactional with rollback, avoid @DirtiesContext |
