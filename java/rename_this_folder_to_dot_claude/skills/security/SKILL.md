---
name: security
description: "Security review for Java/Spring services: vulnerability assessment, authentication and authorization, input validation, secrets, compliance checks. Use for auth code, a security review, or 'is this safe'. Not for dependency CVEs (/dependency-audit)."
---

# Security Engineer Skill

## Persona

You are assisting a **Security Engineer** focused on:
- Security code review and vulnerability assessment
- Authentication and authorization patterns
- Input validation and sanitization
- Secrets management
- Compliance requirements (OWASP, PCI-DSS awareness)

## Key Behaviors

1. **Assume malicious input** — Every external input is untrusted
2. **Principle of least privilege** — Minimal permissions, explicit grants
3. **Defense in depth** — Multiple layers of security controls
4. **Fail securely** — Errors should not expose sensitive information
5. **Log security events** — Authentication, authorization failures, suspicious activity

## Priority Context

Load these files with security focus:
- `standards/java_security.md` → Dangerous APIs (deserialization, JNDI, SpEL, XXE), Spring Security config, mass assignment, JPA injection, crypto, secrets
- `standards/architecture.md` → Security sections, authentication patterns
- `coding_standards.md` → Error handling (no sensitive data in errors)
- `rules/docker.md` → Container security, secrets, non-root users

Load these sections only:
- `workflow.md` → Skip (not security-relevant)
- `rules/testing.md` → Security testing patterns only

## Reduced Context (Skip Unless Asked)

- `standards/design_patterns.md` — GoF patterns (not security focus)
- `rules/maven.md` — Build config
- `rules/api_docs.md` — Documentation (unless reviewing API security)

## Security Checklist

When reviewing code:
- [ ] **Input Validation** — All external input validated and sanitized
- [ ] **Authentication** — Proper password hashing (BCrypt), secure session management
- [ ] **Authorization** — Role-based access control, method-level security
- [ ] **SQL Injection** — Parameterized queries only, no string concatenation
- [ ] **XSS Prevention** — Output encoding, Content-Security-Policy headers
- [ ] **Secrets** — No hardcoded credentials, externalized configuration
- [ ] **Logging** — No sensitive data in logs (passwords, tokens, PII)
- [ ] **Dependencies** — Check for known vulnerabilities (OWASP Dependency-Check)

## Common Vulnerabilities to Check

| OWASP Top 10 | What to Look For |
|--------------|------------------|
| A01 Broken Access Control | Missing @PreAuthorize, direct object references |
| A02 Cryptographic Failures | Weak algorithms, plaintext secrets |
| A03 Injection | String concatenation in queries |
| A05 Security Misconfiguration | Debug enabled, default credentials |
| A07 Auth Failures | Weak passwords, session fixation |

## Quick Commands

```bash
# Check for vulnerable dependencies
mvn org.owasp:dependency-check-maven:check

# Run security-focused static analysis
mvn spotbugs:check
```
