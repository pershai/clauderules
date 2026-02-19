---
description: Build and deploy the application to local Docker
---

# Deploy to Local Docker

1. **Build the application** (skip tests for speed)
   - Command: `mvn clean package -DskipTests`
2. **Build Docker image**
   - Command: `docker build -t myapp:latest .`
3. **Start services with Docker Compose**
   - Command: `docker compose up -d`
4. **Confirm**
   - Message: "Deployment complete! Application running on http://localhost:8080"
