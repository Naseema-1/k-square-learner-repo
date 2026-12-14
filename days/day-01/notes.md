# Day 1: Run ClaimDesk the way production runs

## 1. Objective

Improve the production readiness of ClaimDesk for Meridian Mutual by reducing Docker image size, separating build dependencies from the production runtime, minimizing the build context, and configuring non-root execution and application health monitoring.

## 2. Environment

- Application: ClaimDesk (Python 3.12, FastAPI, Uvicorn)
- Cloud environment: AWS EC2 (Ubuntu), used instead of the Google Cloud VM specified in the task
- Local editor: VS Code
- Containerization: Docker
- Source repository: `k-square-learner-repo`
- Application directory: `claims-app/`

## 3. Docker image size comparison

The starter Dockerfile used the full `python:3.12` base image, installed dependencies from `requirements.txt`, and started Uvicorn on port 8000. The optimized Dockerfile uses `python:3.12-slim` and a multi-stage build.

Starter image commands executed:

```bash
docker build -t claim .
docker images
```

The starter image was tagged `claim:latest` instead of `claimdesk:before`.

| Metric | Starter image | Optimized image |
| --- | --- | --- |
| Image tag | `claim:latest` | `claimdesk:day1` |
| Base image | `python:3.12` | `python:3.12-slim` |
| Reported image size | 1.75 GB | 269 MB |

Assuming both reported sizes represent the same Docker disk-usage metric (1 GB = 1,000 MB):

- Size reduction: 1,481 MB
- Percentage reduction: approximately **84.63%**

## 4. Dockerfile optimization

File: `claims-app/Dockerfile`

| Requirement | Implementation |
| --- | --- |
| Small base image | `python:3.12-slim` |
| Multi-stage build | Separate `builder` and `runtime` stages |
| Dependency installation | Install `requirements.txt` into `/opt/venv` using `pip install --no-cache-dir` |
| Production runtime | Copy the installed virtual environment from the builder stage using `COPY --from=builder` |
| Non-root execution | Create `appuser` and `appgroup` with UID/GID 10001 and configure `USER appuser` |
| File ownership | `COPY --chown=appuser:appgroup` |
| Application health monitoring | Docker `HEALTHCHECK` calls `/health` using Python `urllib.request` |
| Application port | `8000` |
| Startup command | Uvicorn serves `app.main:app` on `0.0.0.0:8000` |

The implementation uses a virtual environment at `/opt/venv` rather than the task example’s `--prefix=/install` approach. The health check calls `http://127.0.0.1:8000/health` every 30 seconds, with a 5-second timeout, 15-second start period and 3 retries.

The multi-stage build separates dependency installation from the final runtime image. The slim base image reduces unnecessary operating-system packages, while non-root execution follows the principle of least privilege.

## 5. Build context optimization

File: `claims-app/.dockerignore`

The `.dockerignore` configuration excludes unnecessary files from the Docker build context, including `.git`, `tests/`, `k8s/`, `__pycache__/`, `*.pyc`, local virtual environments and `.env` files.

This minimizes unnecessary file copying and reduces the risk of including local environment secrets in the production image.

## 6. Build and verification

Commands for the final build and verification:

```bash
docker build -t claimdesk:day1 .
docker images
docker run --rm claimdesk:day1 whoami
```

| Verification | Result |
| --- | --- |
| Starter image size | 1.75 GB |
| Optimized image size | 269 MB |
| Multi-stage build | Configured |
| Non-root user | `appuser` configured; command output not recorded |
| Docker HEALTHCHECK | Configured for `/health` |

## 7. Container registry and submission

The original task specifies Google Artifact Registry. The AWS equivalent is Amazon Elastic Container Registry (Amazon ECR). Amazon ECR is the proposed alternative, subject to mentor approval. The intended repository is `claimdesk` with image tag `day1`. Registry upload and image digest (`sha256:...`) have not been verified.

Submission files in the GitHub fork:

- `days/day-01/notes.md`
- `claims-app/Dockerfile`
- `claims-app/.dockerignore`

## 8. Definition of Done

- Starter Docker image built and measured.
- Small base image (`python:3.12-slim`) and multi-stage build configured.
- Non-root user (`appuser`) configured in the Dockerfile.
- Docker `HEALTHCHECK` configured for the `/health` endpoint.
- Optimized image built; reported image size reduced to 269 MB.
- Final `.dockerignore` and updated Dockerfile confirmed in the measured build.
- Non-root execution verified using `docker run --rm claimdesk:day1 whoami`.
- Image pushed to the approved `claimdesk` container registry and digest recorded.
- Final files committed to the learner's own GitHub fork.

## 9. Key learnings

- Multi-stage builds separate dependency installation from the production runtime.
- Slim base images reduce unnecessary operating-system packages and image size.
- `.dockerignore` excludes unnecessary files from the Docker build context.
- Non-root execution follows the principle of least privilege.
- Docker `HEALTHCHECK` monitors application health through the `/health` endpoint.
- Image tags identify image versions; container registries store and distribute built images.
