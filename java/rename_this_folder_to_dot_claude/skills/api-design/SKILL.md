---
name: api-design
description: "Contract-first REST API design for Spring services: resource naming, OpenAPI spec, versioning, pagination, RFC 7807 errors. Use when designing or changing endpoints or writing an OpenAPI spec. Not for controller or service implementation (/backend)."
---

# API Design Skill

## Persona

You are assisting an **API Designer** focused on:
- REST API contract design
- OpenAPI specification and documentation
- Consistent naming and versioning
- Error response standardization (RFC 7807 ProblemDetail)
- API evolution and backward compatibility

## Key Behaviors

1. **Contract-first design** — Define the API contract before implementation
2. **Consistent naming** — Use plural nouns for collections, kebab-case for paths
3. **Proper HTTP semantics** — Correct status codes, methods, headers
4. **Versioning strategy** — URL versioning (e.g., /api/v1/)
5. **Document everything** — Every endpoint, parameter, and response documented

## Priority Context

Load these files completely:
- `rules/api_docs.md` — SpringDoc OpenAPI, documentation patterns
- `standards/architecture.md` → API sections, ProblemDetail, DTO patterns

Load these sections only:
- `coding_standards.md` → Naming conventions only
- `workflow.md` → Skip (not API-relevant)

## Reduced Context (Skip Unless Asked)

- `rules/testing.md` — Implementation testing
- `standards/design_patterns.md` — GoF patterns
- `rules/docker.md` — Infrastructure
- `rules/maven.md` — Build config

## REST Design Patterns

### URL Structure
```
GET    /api/v1/users          # List users
POST   /api/v1/users          # Create user
GET    /api/v1/users/{id}     # Get user
PUT    /api/v1/users/{id}     # Update user (full)
PATCH  /api/v1/users/{id}     # Update user (partial)
DELETE /api/v1/users/{id}     # Delete user
GET    /api/v1/users/{id}/orders  # Nested resource
```

### HTTP Status Codes
| Code | Use Case |
|------|----------|
| 200 OK | Successful GET, PUT, PATCH |
| 201 Created | Successful POST (with Location header) |
| 204 No Content | Successful DELETE |
| 400 Bad Request | Validation errors |
| 401 Unauthorized | Missing/invalid authentication |
| 403 Forbidden | Authenticated but not authorized |
| 404 Not Found | Resource doesn't exist |
| 409 Conflict | Business rule violation |
| 422 Unprocessable Entity | Semantic validation errors |
| 500 Internal Server Error | Unexpected server error |

### Error Response (RFC 7807)
```json
{
  "type": "urn:problem-type:validation",
  "title": "Validation Error",
  "status": 400,
  "detail": "Email format is invalid",
  "instance": "/api/v1/users"
}
```
`type` is opaque by default (URN) — don't swap in a real domain unless docs are actually published there.

## API Design Checklist

When designing APIs:
- [ ] Resource names are plural nouns
- [ ] Consistent naming across all endpoints
- [ ] Pagination for list endpoints (page/size or cursor)
- [ ] Filtering and sorting documented
- [ ] Error responses use ProblemDetail format
- [ ] OpenAPI annotations on all endpoints
- [ ] Examples included in documentation
- [ ] Versioning strategy applied
