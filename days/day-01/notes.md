
# Day 1: Run ClaimDesk the way production runs

## 1. Objective

Improve the production readiness of ClaimDesk by reducing Docker image size, implementing multi-stage builds, minimizing the build context, configuring non-root execution, and adding application health monitoring.

## 2. Environment

- Application: ClaimDesk
- Technology: Python 3.12, FastAPI, Uvicorn
- Cloud environment: AWS EC2 (Ubuntu)
- Editor: VS Code
- Containerization: Docker
- Repository: k-square-learner-repo
- Application directory: claims-app/

## 3. Docker Image Size Comparison

The original Dockerfile used the full python:3.12 base image. The optimized Dockerfile uses python:3.12-slim with a multi-stage build.

| Metric | Before | After |
| --- | --- | --- |
| Image tag | claim:latest | claimdesk:day1 |
| Base image | python:3.12 | python:3.12-slim |
| Image size | 1.75 GB | 269 MB |
| Multi-stage build | No | Yes |
| Non-root execution | No | Configured |
| Health check | No | Configured |

- Image size reduction: 1,481 MB
- Percentage reduction: approximately 84.63%

## 4. Dockerfile Optimization

File: `claims-app/Dockerfile`

### Updated Dockerfile

```dockerfile
# Stage 1: Build dependencies
FROM python:3.12-slim AS builder

WORKDIR /app

ENV PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

RUN python -m venv /opt/venv

ENV PATH="/opt/venv/bin:$PATH"

COPY requirements.txt .

RUN pip install --no-cache-dir -r requirements.txt


# Stage 2: Production runtime
FROM python:3.12-slim AS runtime

WORKDIR /app

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH="/opt/venv/bin:$PATH"

# Create a non-root user
RUN groupadd --gid 10001 appgroup && \
    useradd --uid 10001 --gid appgroup \
    --no-create-home appuser

# Copy installed dependencies
COPY --from=builder /opt/venv /opt/venv

# Copy application code
COPY --chown=appuser:appgroup . .

USER appuser

EXPOSE 8000

# Application health check
HEALTHCHECK --interval=30s --timeout=5s \
    --start-period=15s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=3)" || exit 1

# Start application
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
```

### Changes Implemented

| Change | Purpose |
| --- | --- |
| python:3.12-slim | Reduces base image size |
| Multi-stage build | Separates dependency installation from runtime |
| Virtual environment | Stores dependencies in /opt/venv |
| --no-cache-dir | Prevents unnecessary pip cache storage |
| COPY --from=builder | Copies installed dependencies into the runtime image |
| PYTHONDONTWRITEBYTECODE | Prevents Python bytecode file generation |
| PYTHONUNBUFFERED | Enables immediate application log output |
| appuser and appgroup | Creates a non-root user and group |
| COPY --chown | Assigns application file ownership |
| USER appuser | Runs the application without root privileges |
| HEALTHCHECK | Monitors application health |
| EXPOSE 8000 | Documents the application port |

### Health Check Configuration

- Endpoint: http://127.0.0.1:8000/health
- Interval: 30 seconds
- Timeout: 5 seconds
- Start period: 15 seconds
- Retries: 3

## 5. Build Context Optimization

File: `claims-app/.dockerignore`

```text
.git
tests/
k8s/
__pycache__/
*.pyc
.env
.env.*
Dockerfile.original
```

### Purpose of Excluded Files

| File or Directory | Reason |
| --- | --- |
| .git | Excludes Git repository metadata |
| tests/ | Excludes test files |
| k8s/ | Excludes Kubernetes configuration files |
| __pycache__/ | Excludes Python cache directories |
| *.pyc | Excludes compiled Python bytecode |
| .env | Prevents local environment secrets from entering the build context |
| .env.* | Excludes additional environment files |
| Dockerfile.original | Excludes the backup Dockerfile |

The .dockerignore file reduces the Docker build context and prevents unnecessary files from being copied into the production image.

## 6. Build and Verification

### Build the Original Image

```bash
docker build -t claim .
docker images
```

Reported image size: 1.75 GB.

### Build the Optimized Image

```bash
docker build -t claimdesk:day1 .
docker images
```

Reported image size: 269 MB.

### Verify Non-root Execution

```bash
docker run --rm claimdesk:day1 whoami
```

Expected output:

```text
appuser
```

### Run the Application

```bash
docker run -d --name claimdesk -p 8000:8000 claimdesk:day1
```

### Verify Application Health

```bash
curl http://localhost:8000/health
```

### Verify Container Status

```bash
docker ps
```

## 7. Container Registry and Submission

The original task specifies Google Artifact Registry. Since AWS EC2 was used instead of Google Cloud VM, Amazon Elastic Container Registry (ECR) is the proposed alternative, subject to mentor approval.

- Registry: Amazon ECR (proposed)
- Repository name: claimdesk
- Image tag: day1
- Image digest: Pending verification

Registry upload has not been verified.

### Submission Files

```text
k-square-learner-repo/
├── claims-app/
│   ├── Dockerfile
│   └── .dockerignore
└── days/
    └── day-01/
        └── notes.md
```

## 8. Definition of Done

- Build and measure the original Docker image.
- Replace the full Python base image with python:3.12-slim.
- Implement a multi-stage Docker build.
- Separate dependency installation from production runtime.
- Configure non-root application execution.
- Configure application health monitoring.
- Add .dockerignore to minimize the build context.
- Build and measure the optimized Docker image.
- Verify non-root execution and container health.
- Push the image to the approved container registry.
- Record the image digest.
- Commit and push the modified files to the forked GitHub repository.

## 9. Key Learnings

- Multi-stage builds separate build-time activities from the production runtime.
- Slim base images reduce unnecessary operating-system packages.
- Virtual environments help organize application dependencies.
- Non-root execution improves container security.
- .dockerignore minimizes the Docker build context.
- HEALTHCHECK monitors application availability.
- Container registries store and distribute Docker images.
- Docker image optimization reduced the reported image size by approximately 84.63%.
