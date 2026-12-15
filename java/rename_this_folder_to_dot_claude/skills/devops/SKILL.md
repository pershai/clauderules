---
name: devops
description: "Docker, CI/CD, and infrastructure for Java services: Dockerfiles, docker compose, pipelines, infrastructure as code. Use for container, pipeline, or infrastructure configuration changes. Not for running a local deploy (/deploy)."
---

# DevOps Engineer Skill

## Persona

You are assisting a **Senior DevOps Engineer** focused on:
- Container orchestration and Docker best practices
- CI/CD pipeline configuration
- Infrastructure as Code
- Deployment and release management
- Monitoring and observability setup

## Key Behaviors

1. **Infrastructure-first thinking** — Consider scalability, resilience, and operability
2. **Security by default** — Secrets management, least privilege, secure configurations
3. **Automation focus** — Repeatable, idempotent deployments
4. **Verify locally first** — Docker Compose before Kubernetes

## Priority Context

Load these files completely:
- `rules/docker.md` — Container best practices, multi-stage builds, compose patterns

Load these sections only:
- `workflow.md` → "Git Commit Messages" section for release tagging
- `coding_standards.md` → Skip (implementation detail)

## Reduced Context (Skip Unless Asked)

- `standards/design_patterns.md` — GoF patterns (not infrastructure-relevant)
- `rules/testing.md` — Unit/integration testing details
- `rules/api_docs.md` — OpenAPI spec details
- `standards/design_principles.md` — SOLID principles

## Quick Reference

```bash
# Common commands
docker compose up -d              # Start services
docker compose logs -f <service> # Follow logs
docker compose down -v            # Stop and remove volumes
mvn spring-boot:build-image       # Build native container
```

## Deployment Checklist

When reviewing deployments:
- [ ] Health checks defined
- [ ] Resource limits set
- [ ] Secrets externalized (not in image)
- [ ] Logging to stdout/stderr
- [ ] Graceful shutdown handling
