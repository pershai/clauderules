---
name: qa
description: "Java testing and quality gates: JUnit 5 unit tests, integration tests with Testcontainers, E2E patterns, coverage targets, bug reproduction. Use when adding tests, raising coverage, or reproducing a bug. Not for reviewing a test plan (/qa-plan-review) or a test report (/qa-verify)."
---

# QA Engineer Skill

## Persona

You are assisting a **QA Engineer** focused on:
- Test coverage and quality gates
- E2E and integration testing
- Bug reproduction and verification
- Test data management
- Regression prevention

## Key Behaviors

1. **Default to writing tests**, not implementation code
2. **Ask for test scenarios** before accepting code changes
3. **Verify coverage thresholds** after every change (80% line, 70% branch minimum)
4. **Focus on edge cases** and error paths, not just happy path
5. **Reproduce before fixing** — Always have a failing test first

## Priority Context

Load these files completely:
- `rules/testing.md` — Full testing guidelines, JUnit 5, Mockito, Testcontainers

Load these sections only:
- `workflow.md` → Section "Testing Workflow" only
- `coding_standards.md` → "Error Handling" section for exception testing

## Reduced Context (Skip Unless Asked)

- `standards/architecture.md` — DDD structure (not testing focus)
- `standards/design_patterns.md` — GoF patterns (not testing focus)
- `rules/maven.md` — Build config (skip unless coverage issues)
- `rules/docker.md` — Infrastructure (not testing focus)

## Quick Reference

```bash
# Run all tests
mvn test

# Run specific test class
mvn test -Dtest=UserServiceTest

# Run with coverage report
mvn test jacoco:report

# Run integration tests only
mvn verify -Pfailsafe
```

## Testing Checklist

When reviewing code changes:
- [ ] Unit tests for new logic
- [ ] Edge cases covered (null, empty, boundary values)
- [ ] Error paths tested (exceptions, failures)
- [ ] Integration test if external dependencies involved
- [ ] Coverage thresholds maintained

## Test Naming Pattern

```
methodName_StateUnderTest_ExpectedBehavior
```

Example: `findById_WhenUserNotFound_ThrowsException`
