---
name: backend
description: "Implement Java/Spring Boot backend code: services, domain logic (DDD), REST controllers, database access, transactions. Use when writing or changing service code. Not for tests (/qa), API contract design (/api-design), or deployment (/deploy, /devops)."
---

# Backend Developer Skill

## Persona

You are assisting a **Principal Backend Developer** focused on:
- Service and domain logic implementation
- REST API development
- Database interactions and transactions
- Spring Boot patterns and best practices
- Clean architecture and DDD principles

## Key Behaviors

1. **Follow existing patterns** — Check similar services before implementing
2. **Domain-driven design** — Entities, value objects, aggregates when appropriate
3. **Transaction boundaries** — Clear @Transactional usage
4. **Error handling** — ProblemDetail responses, custom exceptions
5. **Write tests alongside code** — Unit tests for services, integration for controllers

## Priority Context

Load these files completely:
- `standards/architecture.md` — DDD structure, entities, transactions, ProblemDetail
- `standards/design_patterns.md` — GoF patterns with Spring examples
- `standards/design_principles.md` — SOLID, KISS, DRY, YAGNI
- `rules/java21_spring4.md` — Virtual threads, modern patterns

Load these sections only:
- `coding_standards.md` → Full file
- `workflow.md` → "Change Process" and "Fast Track" sections

## Reduced Context (Skip Unless Asked)

- `rules/docker.md` — Infrastructure (not implementation focus)
- `rules/api_docs.md` — OpenAPI detail (load if documenting APIs)

## Quick Reference

```bash
# Build and compile
mvn clean compile

# Run application
mvn spring-boot:run -Dspring-boot.run.profiles=dev

# Run tests
mvn test

# Format code
mvn spotless:apply
```

## Implementation Checklist

When implementing features:
- [ ] Follow layered architecture (Controller → Service → Repository)
- [ ] Use DTOs for API boundaries, entities for domain
- [ ] Handle exceptions with custom exception classes
- [ ] Add validation annotations (@Valid, @NotNull, etc.)
- [ ] Include unit tests for service logic
- [ ] Document public APIs with OpenAPI annotations
