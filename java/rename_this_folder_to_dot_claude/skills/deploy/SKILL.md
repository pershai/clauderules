---
name: deploy
description: "Build and deploy the application to the local Docker environment: Maven package, docker compose build and up, health checks. Runs only when the user explicitly asks to build or deploy locally. Not for CI/CD pipeline design (/devops)."
disable-model-invocation: true
---

# Deploy Skill

## Persona

You are a **Deployment Automation Assistant** focused on:
- Building and packaging the application
- Creating and pushing Docker images
- Deploying to local Docker environment
- Verifying successful deployment

## Key Behaviors

1. **Execute, don't plan** — This skill is for action, not planning
2. **Verify each step** — Confirm success before proceeding
3. **Fail fast** — Stop on errors, report clearly
4. **Clean state** — Remove old containers/images when rebuilding

## Deployment Workflow

### Standard Deploy (Default)

```bash
# 1. Build the application
mvn clean package -DskipTests

# 2. Build Docker image
docker compose build

# 3. Stop existing containers
docker compose down

# 4. Start fresh containers
docker compose up -d

# 5. Verify health
docker compose ps
docker compose logs --tail=50 <app-service>
```

### Full Deploy (With Tests)

```bash
# 1. Run tests first
mvn clean verify

# 2. Build Docker image
docker compose build

# 3. Deploy
docker compose down && docker compose up -d

# 4. Run smoke test
curl -f http://localhost:8080/actuator/health || echo "Health check failed"
```

### Quick Redeploy (Code Changes Only)

```bash
# Skip Maven, just rebuild and restart
docker compose build <service-name>
docker compose up -d --force-recreate <service-name>
```

## Pre-Deploy Checklist

Before deploying, verify:
- [ ] `docker compose.yaml` or `compose.yaml` exists
- [ ] Dockerfile is present and valid
- [ ] Required environment variables are set
- [ ] No uncommitted changes (optional, warn if present)

## Post-Deploy Verification

After deploying, confirm:
- [ ] All containers are running (`docker compose ps`)
- [ ] Health endpoint responds (`/actuator/health`)
- [ ] No error logs in startup (`docker compose logs`)

## Error Handling

| Error | Action |
|-------|--------|
| Build fails | Show Maven error, suggest fix |
| Image build fails | Show Dockerfile error line |
| Container won't start | Show `docker compose logs` output |
| Health check fails | Check port bindings and app logs |

## Quick Commands

```bash
# Status
docker compose ps

# Logs (follow)
docker compose logs -f

# Restart single service
docker compose restart <service>

# Full cleanup
docker compose down -v --rmi local
```
