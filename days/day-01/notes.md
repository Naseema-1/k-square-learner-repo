# Day 1: Run ClaimDesk the way production runs

## 1. Objective

Optimize ClaimDesk for production using a smaller Docker image, multi-stage builds, non-root execution, health monitoring and a reduced build context.

## 2. Environment

- Application: ClaimDesk (Python 3.12, FastAPI, Uvicorn)
- Cloud: AWS EC2 (Ubuntu), instead of the specified Google Cloud VM
- Tools: Docker, VS Code, GitHub
- Repository: `k-square-learner-repo`
- Application directory: `claims-app/`

## 3. Dockerfile changes

File: `claims-app/Dockerfile`

The starter image used `python:3.12`. The optimized Dockerfile below is the exact implementation supplied by the learner.

### After optimization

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

| Change | Purpose |
| --- | --- |
| `python:3.12-slim` | Reduce base image size |
| Builder and runtime stages | Separate dependency installation from execution |
| `/opt/venv` and `COPY --from=builder` | Transfer installed dependencies into runtime |
| `--no-cache-dir` | Avoid retaining pip download cache |
| `USER appuser` (UID/GID 10001) | Avoid running as root |
| `COPY --chown` | Set application file ownership |
| `PYTHONDONTWRITEBYTECODE=1` | Prevent Python bytecode file creation |
| `PYTHONUNBUFFERED=1` | Emit Python logs without buffering |
| `HEALTHCHECK` | Monitor the `/health` endpoint |

## 4. Ignore files

### `.dockerignore` — added

File: `claims-app/.dockerignore`

```gitignore
.git
tests/
k8s/
__pycache__/
*.pyc
.env
.env.*
Dockerfile.original
```

Excludes unnecessary files, local environment secrets and the original Dockerfile backup from the Docker build context.

## 5. Image size comparison

| Metric | Before | After |
| --- | --- | --- |
| Image tag | `claim:latest` | `claimdesk:day1` |
| Base image | `python:3.12` | `python:3.12-slim` |
| Reported size | 1.75 GB | 269 MB |

- Size reduction: 1,481 MB (84.63%), assuming comparable Docker size metrics and decimal units.

## 6. Build and verification

Commands from `claims-app/`:

```bash
docker build -t claim .  # starter build, before modifications
docker images
# After modifications:
docker build -t claimdesk:day1 .
docker images
docker run --rm claimdesk:day1 whoami
```

| Verification | Status |
| --- | --- |
| Starter and optimized image sizes | Reported: 1.75 GB and 269 MB |
| Multi-stage build | Configured |
| Non-root execution | Configured; `whoami` output not recorded |
| Health check | Configured; live health status not recorded |
| Exact final files used for measured build | Not independently verified |

## 7. Registry and submission

Amazon ECR is the proposed alternative to Google Artifact Registry, subject to mentor approval. Intended image: `claimdesk:day1`. Registry push and SHA-256 digest are not verified.

GitHub fork: https://github.com/Naseema-1/k-square-learner-repo

The EC2 push to `main` succeeded at commit `5799118`. Subsequent edits and the notes upload have not been verified.

Submission files:

- `days/day-01/notes.md`
- `claims-app/Dockerfile`
- `claims-app/.dockerignore`

## 8. Definition of Done

- Starter and optimized image sizes recorded.
- Multi-stage build, slim base, non-root user and health check documented.
- Confirm the supplied Dockerfile and `.dockerignore` were used in the measured build.
- Record non-root execution and live health-check results.
- Push image to approved registry and record digest.
- Push final documentation and any subsequent edits to the learner's GitHub fork.

## 9. Key learnings

- Multi-stage builds separate dependency installation from runtime.
- Slim base images reduce image size.
- Non-root execution limits privileges.
- `.dockerignore` reduces the build context.
- `HEALTHCHECK` monitors application health.
