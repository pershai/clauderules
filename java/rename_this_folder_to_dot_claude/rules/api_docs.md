---
paths:
  - "**/*Controller.java"
  - "**/*Api.java"
  - "**/openapi*.yml"
  - "**/openapi*.yaml"
  - "**/openapi*.json"
---

# API Documentation Standards

This guide covers REST API documentation using OpenAPI/Swagger with Spring Boot.

## SpringDoc OpenAPI (Recommended)

### Dependencies

```xml
<dependency>
    <groupId>org.springdoc</groupId>
    <artifactId>springdoc-openapi-starter-webmvc-ui</artifactId>
    <version>2.3.0</version>
</dependency>
```

### Controller Documentation

```java
@RestController
@RequestMapping("/api/v1/users")
@Tag(name = "Users", description = "User management operations")
@RequiredArgsConstructor
public class UserController {

    private final UserService userService;

    @Operation(
        summary = "Get user by ID",
        description = "Retrieves a user by their unique identifier"
    )
    @ApiResponses({
        @ApiResponse(
            responseCode = "200",
            description = "User found",
            content = @Content(schema = @Schema(implementation = UserDTO.class))
        ),
        @ApiResponse(
            responseCode = "404",
            description = "User not found",
            content = @Content(schema = @Schema(implementation = ErrorResponse.class))
        )
    })
    @GetMapping("/{id}")
    public ResponseEntity<UserDTO> getUser(
            @Parameter(description = "User ID", example = "123")
            @PathVariable Long id) {
        return ResponseEntity.ok(userService.findById(id));
    }

    @Operation(summary = "Create new user")
    @ApiResponse(responseCode = "201", description = "User created successfully")
    @PostMapping
    public ResponseEntity<UserDTO> createUser(
            @io.swagger.v3.oas.annotations.parameters.RequestBody(
                description = "User creation request",
                required = true,
                content = @Content(schema = @Schema(implementation = CreateUserRequest.class))
            )
            @Valid @RequestBody CreateUserRequest request) {
        UserDTO user = userService.create(request);
        return ResponseEntity.status(HttpStatus.CREATED).body(user);
    }
}
```

### DTO Documentation

```java
@Schema(description = "User data transfer object")
public record UserDTO(
    @Schema(description = "Unique user identifier", example = "123")
    Long id,
    
    @Schema(description = "User email address", example = "john@example.com")
    String email,
    
    @Schema(description = "User display name", example = "John Doe")
    String name,
    
    @Schema(description = "Account creation timestamp")
    Instant createdAt
) { }

@Schema(description = "Request to create a new user")
public record CreateUserRequest(
    @Schema(description = "User email", example = "john@example.com", requiredMode = Schema.RequiredMode.REQUIRED)
    @Email
    @NotBlank
    String email,
    
    @Schema(description = "User password (min 8 characters)", example = "secureP@ss123", minLength = 8)
    @Size(min = 8)
    @NotBlank
    String password
) { }
```

### Global Configuration

```java
@Configuration
public class OpenApiConfig {

    @Bean
    public OpenAPI customOpenAPI() {
        return new OpenAPI()
            .info(new Info()
                .title("My Application API")
                .version("1.0.0")
                .description("REST API documentation")
                .contact(new Contact()
                    .name("Development Team")
                    .email("dev@example.com")))
            .addSecurityItem(new SecurityRequirement().addList("bearerAuth"))
            .components(new Components()
                .addSecuritySchemes("bearerAuth", new SecurityScheme()
                    .type(SecurityScheme.Type.HTTP)
                    .scheme("bearer")
                    .bearerFormat("JWT")));
    }
}
```

### Application Properties

```yaml
# application.yml
springdoc:
  api-docs:
    path: /api-docs
  swagger-ui:
    path: /swagger-ui.html
    operationsSorter: method
    tagsSorter: alpha
  show-actuator: true
```

## Required Documentation Elements

Every API endpoint must have:

| Element | Annotation | Description |
|---------|------------|-------------|
| Summary | `@Operation(summary = "...")` | Short description |
| Responses | `@ApiResponse` | Response codes and schemas |
| Parameters | `@Parameter` | Path/query parameter descriptions |
| Request Body | `@RequestBody` with `@Schema` | Request payload schema |

## Documentation URLs

| URL | Purpose |
|-----|---------|
| `/api-docs` | Raw OpenAPI JSON |
| `/api-docs.yaml` | Raw OpenAPI YAML |
| `/swagger-ui.html` | Swagger UI (interactive) |

## Security Documentation

```java
// Mark endpoint as requiring authentication
@Operation(
    summary = "Get current user profile",
    security = @SecurityRequirement(name = "bearerAuth")
)
@GetMapping("/me")
public ResponseEntity<UserDTO> getCurrentUser(@AuthenticationPrincipal UserDetails user) {
    return ResponseEntity.ok(userService.findByEmail(user.getUsername()));
}

// Mark endpoint as public
@Operation(
    summary = "Health check",
    security = {}  // Empty = no auth required
)
@GetMapping("/health")
public ResponseEntity<Map<String, String>> health() {
    return ResponseEntity.ok(Map.of("status", "healthy"));
}
```

## Error Response Schema

```java
@Schema(description = "Standard error response")
public record ErrorResponse(
    @Schema(description = "HTTP status code", example = "404")
    int status,
    
    @Schema(description = "Error message", example = "User not found")
    String message,
    
    @Schema(description = "Timestamp of the error")
    Instant timestamp,
    
    @Schema(description = "Request path", example = "/api/v1/users/999")
    String path
) { }
```

## Best Practices

1. **Use meaningful tags** - Group related endpoints
2. **Write clear summaries** - Concise, action-oriented
3. **Provide examples** - For complex request/response bodies
4. **Document error responses** - 400, 401, 403, 404, 500
5. **Keep descriptions updated** - Sync with implementation
6. **Use consistent naming** - Follow REST conventions
