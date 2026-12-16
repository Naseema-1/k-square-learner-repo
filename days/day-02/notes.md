# Day 2 – ClaimDesk Deployment and Recovery Testing on AWS EKS

**Date:** 15 December 2026  
**Project:** ClaimDesk – Insurance Claims Management  
**Scope:** Kubernetes deployment, networking, application verification and failure recovery  
**Practical status:** Completed; final GitHub submission pending verification

## 1. Objective

Deploy the existing ClaimDesk application image on Amazon EKS, configure communication with PostgreSQL, maintain two application replicas, and verify application functionality and Kubernetes self-healing. The exercise also demonstrates the consequences of running a database without persistent storage.

## 2. Deployment Environment

| Component | Configuration |
|---|---|
| Cloud provider | AWS |
| Management machine | EC2, Ubuntu |
| Region | eu-north-1 |
| EKS cluster | vilas1-cluster |
| Node group | vilas-nodegroup |
| Worker nodes | 3 Ready nodes, t3.micro |
| Namespace | default |
| Image registry | Amazon ECR |
| Repository | dev/claimdesk |
| Application replicas | 2 |
| PostgreSQL replicas | 1 |

The original assignment uses GCP; AWS EKS and ECR were used as equivalent services for this lab. The existing application image was reused; Docker optimization is documented separately.

### Architecture

```text
EC2 terminal (curl / seed.py)
        |
        | localhost:8080 (kubectl port-forward)
        v
ClaimDesk Service (80 -> 8000)
        |
        +---------------------+
        v                     v
ClaimDesk Pod 1        ClaimDesk Pod 2
        |                     |
        +----------+----------+
                   v
          PostgreSQL Service (5432)
                   |
                   v
          PostgreSQL Pod (emptyDir)
```

Both application replicas use configuration from a ConfigMap and Secret. Normal Service traffic can reach eligible replicas; port forwarding selects a single backing pod. EKS workers obtain the application image from ECR.

## 3. Cluster Access and Verification

The EC2 terminal was used to manage the EKS cluster through kubectl.

```bash
sudo -i
cd ~/fde/claims-app
kubectl get nodes
kubectl get pods -A
```

Three worker nodes were available. The kubeconfig context alias `vilas-cluster` pointed to the actual EKS cluster `vilas1-cluster`. The following commands are useful for reproducing or verifying cluster access:

```bash
aws eks update-kubeconfig --region eu-north-1 --name vilas1-cluster
kubectl config current-context
kubectl get nodes -o wide
```

The application resources were deployed in the existing `default` namespace; no new application namespace was required.

## 4. Kubernetes Manifest Configuration

The supplied manifests were inspected before deployment.

| File | Action |
|---|---|
| k8s/config.yaml | Completed database credential placeholders (TODO 1) |
| k8s/postgres.yaml | Used unchanged |
| k8s/app.yaml | Configured replicas and ECR image (TODOs 2 and 3) |

### 4.1 ConfigMap and Secret (TODO 1)

The `claimdesk-config` ConfigMap provides `APP_ENV: dev`. The `claimdesk-secret` Secret supplies `POSTGRES_PASSWORD` and `DATABASE_URL`. Both password placeholders were replaced with matching values.

Redacted connection format:

```text
postgresql://claims:<PASSWORD>@postgres:5432/claims
```

The hostname `postgres` resolves to the PostgreSQL Service using Kubernetes DNS. This allows application pods to connect without depending on a changing pod IP address.

```bash
grep -rn 'CHANGE_ME\|YOUR_PROJECT_ID' k8s/
```

The remaining `CHANGE_ME` occurrence was in a comment, not an active configuration value. Actual credentials are intentionally omitted. The modified config.yaml must not be committed.

### 4.2 PostgreSQL configuration

The supplied `postgres.yaml` defines a single PostgreSQL replica using `postgres:16-alpine`, a Service on port 5432, and database credentials referenced from the Secret. Its database name and username are `claims`.

The data directory `/var/lib/postgresql/data` is backed by an `emptyDir` volume. This temporary storage survives container restarts within the same pod but is removed when the pod is deleted. No changes were made to this manifest.

### 4.3 ClaimDesk configuration (TODOs 2 and 3)

The application Deployment was updated to maintain two replicas and use the existing ECR image.

```yaml
replicas: 2
```

```yaml
image: 003678937492.dkr.ecr.eu-north-1.amazonaws.com/dev/claimdesk:latest
```

The application listens on port 8000. Its ClusterIP Service exposes port 80 with targetPort 8000 and selects pods labeled `app: claimdesk`. The application receives `APP_ENV` from the ConfigMap and `DATABASE_URL` from the Secret.

## 5. Applying the Kubernetes Resources

Configuration and database resources were applied first, followed by the application.

```bash
kubectl apply -f k8s/config.yaml -f k8s/postgres.yaml
kubectl apply -f k8s/app.yaml
kubectl get pods -n default -o wide
kubectl get svc -n default
```

| Service | Type | Cluster IP | Port |
|---|---|---|---|
| claimdesk | ClusterIP | 10.100.80.171 | 80/TCP |
| postgres | ClusterIP | 10.100.198.23 | 5432/TCP |

The desired deployment state was two ClaimDesk pods and one PostgreSQL pod.

## 6. Troubleshooting and Resolution

### 6.1 InvalidImageName

An incorrectly duplicated registry address caused an `InvalidImageName` error. The image field was corrected to contain exactly one valid ECR address.

```bash
sed -i 's|^[[:space:]]*image:.*|          image: 003678937492.dkr.ecr.eu-north-1.amazonaws.com/dev/claimdesk:latest|' k8s/app.yaml
kubectl apply -f k8s/app.yaml
```

The old pods occupied capacity during the rolling update. The application was scaled down and then restored to the required replica count in the lab.

```bash
kubectl scale deployment claimdesk --replicas=0 -n default
kubectl scale deployment claimdesk --replicas=2 -n default
```

This is a classroom recovery procedure, not a zero-downtime production rollout strategy.

### 6.2 Pod scheduling capacity

One application pod remained Pending. The scheduler reported that all three nodes had too many pods. Each worker supported four pods, giving 12 total slots, including system workloads.

Unused, personally created Nginx test deployments were scaled down to release capacity:

```bash
kubectl scale deployment naseema --replicas=0 -n default
kubectl scale deployment vilas-nginx --replicas=0 -n vilas
kubectl get pods -n default -o wide -w
```

Both application replicas eventually reached Running. The exact final Metrics Server replica adjustment was not independently recorded, so it is not claimed as a verified action.

**Learning:** Scheduling requires available pod slots as well as sufficient CPU, memory and networking capacity. A valid image does not guarantee immediate scheduling.

## 7. Application Access and Health Verification

Terminal 1 established local access to the ClaimDesk Service:

```bash
kubectl port-forward svc/claimdesk 8080:80 -n default
```

Terminal 2 was opened on the same EC2 machine to test the API:

```bash
curl http://localhost:8080/health
curl http://localhost:8080/claims
```

Observed health response:

```json
{"status":"ok"}
```

Initial claims response:

```json
[]
```

The API was accessible and the database initially contained no claims. Port forwarding was kept active while running the requests.

## 8. Database Seeding and Functional Verification

The supplied `scripts/seed.py` creates sample claims through the application API. No changes to the script or PostgreSQL manifest were required.

The initial execution failed because `httpx` was missing from the EC2 host Python environment. The dependency was installed in an isolated virtual environment.

```bash
apt install -y python3-venv
python3 -m venv /tmp/claimdesk-venv
source /tmp/claimdesk-venv/bin/activate
pip install httpx
python scripts/seed.py http://localhost:8080
```

Observed output:

```text
created claim 1 Priya Nair
created claim 2 Arjun Mehta
created claim 3 Fatima Shaikh
created claim 4 Rahul Verma
```

Verified the inserted records:

```bash
curl http://localhost:8080/claims
```

| ID | Customer | Claim type | Amount | Status |
|---|---|---|---:|---|
| 1 | Priya Nair | motor | 45000 | submitted |
| 2 | Arjun Mehta | health | 128500 | submitted |
| 3 | Fatima Shaikh | property | 76000 | submitted |
| 4 | Rahul Verma | travel | 18200 | submitted |

All four claims were retrieved successfully. This verified API accessibility, application-to-database communication, and successful insertion and retrieval of records.

## 9. Application Pod Failure and Self-Healing

### Before deletion

| Pod | Ready | Status | Node (recorded) |
|---|---|---|---|
| claimdesk-548fbbfccd-8fd6p | 1/1 | Running | Not recorded |
| claimdesk-548fbbfccd-8ntlp | 1/1 | Running | ip-192-168-63-0.eu-north-1.compute.internal |
| postgres-5b8785d7fd-8487w | 1/1 | Running | ip-192-168-63-0.eu-north-1.compute.internal |

One application pod was deliberately deleted:

```bash
kubectl delete pod claimdesk-548fbbfccd-8fd6p -n default
kubectl get pods -n default -o wide -w
```

### After deletion and recovery

| Pod | Ready | Status | Node |
|---|---|---|---|
| claimdesk-548fbbfccd-sd854 | 1/1 | Running | ip-192-168-29-119.eu-north-1.compute.internal |
| claimdesk-548fbbfccd-8ntlp | 1/1 | Running | ip-192-168-63-0.eu-north-1.compute.internal |
| postgres-5b8785d7fd-8487w | 1/1 | Running | ip-192-168-63-0.eu-north-1.compute.internal |

The replacement pod progressed through ContainerCreating and reached Running at approximately 44 seconds of pod age. The other application replica and database pod remained running.

The Deployment manages a ReplicaSet that reconciles actual pod count with the desired count of two. The scheduler assigned the replacement to an available worker node. No manual creation of a replacement pod was required.

The original deleted pod's node was not captured, so a node migration cannot be confirmed. A separate claims API check immediately after application pod deletion was not recorded.

## 10. PostgreSQL Pod Deletion and Data Persistence

The database pod was deleted to test whether Kubernetes workload recovery also preserves database records.

```bash
kubectl delete pod postgres-5b8785d7fd-8487w -n default
kubectl get pods -n default -o wide -w
```

| Observation | Before deletion | After recovery |
|---|---|---|
| PostgreSQL pod | postgres-5b8785d7fd-8487w | postgres-5b8785d7fd-244z5 |
| Status | Running | Running |
| Stored claims | 4 | 0 |

The replacement PostgreSQL pod reached Running at approximately 42 seconds of pod age. Both ClaimDesk replicas remained running.

```bash
curl http://localhost:8080/claims
```

Observed response:

```json
[]
```

The original PostgreSQL pod used an `emptyDir` volume. Deleting the pod removed its associated storage, and the replacement started with a fresh database. Kubernetes restored the database workload but not the deleted data.

PersistentVolumes and PersistentVolumeClaims can provide storage independent of a pod's lifetime. Persistent storage was not implemented in this exercise; the data loss was an intentional demonstration.

## 11. Important Kubernetes Concepts and Commands

| Concept | Practical understanding |
|---|---|
| Deployment / ReplicaSet | Maintains desired application replicas |
| Service / DNS | Stable access to changing pod endpoints |
| ConfigMap / Secret | Separates configuration and credentials from application code |
| Scheduler | Assigns pods to eligible worker nodes |
| Port forwarding | Enables local API testing without a public Service |
| Self-healing | Replaces missing managed pods |
| emptyDir | Temporary storage tied to a pod's lifetime |
| PV / PVC | Persistent storage resources and claims |

| Command | Purpose |
|---|---|
| `kubectl get nodes` | Verify worker availability |
| `kubectl get pods -A` | Inspect workloads across namespaces |
| `kubectl get pods -o wide` | Inspect pod status, IP and node |
| `kubectl describe pod <pod>` | Diagnose scheduling and container events |
| `kubectl get deployments` | Inspect desired and available replicas |
| `kubectl get svc` | Inspect Service endpoints and ports |
| `kubectl apply -f <file>` | Apply declarative resource configuration |
| `kubectl scale deployment <name> --replicas=<n>` | Change desired replica count |
| `kubectl get pods -w` | Monitor changes continuously |
| `kubectl delete pod <pod>` | Test managed pod replacement |
| `kubectl port-forward svc/claimdesk 8080:80` | Access the application locally |

The table includes diagnostic reference commands in addition to the recorded execution steps above.

## 12. Definition of Done

| Requirement | Result |
|---|---|
| EKS cluster accessible | Completed |
| Application image available in ECR | Completed |
| Three manifest TODOs completed | Completed |
| Two ClaimDesk pods and one PostgreSQL pod running | Verified |
| Health endpoint accessible | Verified |
| Four claims seeded and retrieved | Verified |
| Deleted application pod automatically replaced | Verified |
| PostgreSQL replacement and data loss observed | Verified |
| Practical observations documented | Completed |
| Final GitHub submission | Pending verification |

## 13. Submission Scope

Submit the updated `claims-app/k8s/app.yaml` and this Kubernetes documentation. Preserve the earlier Docker documentation. Do not commit the modified `claims-app/k8s/config.yaml`, because it contains credentials and is already tracked by Git. The existing `postgres.yaml` and `scripts/seed.py` were executed without modification and require no new commit.

The original assignment specifies `days/day-01/notes.md`; this Kubernetes-only document is organized as Day 2 to match the separate lab-day submission. Merge it into the original notes if the evaluator requires a single Day 1 submission.

## 14. Conclusion

ClaimDesk was successfully deployed on AWS EKS with two application replicas and one PostgreSQL replica. API testing confirmed that four sample claims could be inserted and retrieved. Application pod deletion demonstrated automatic recovery, while PostgreSQL pod deletion demonstrated that workload availability does not guarantee data durability. The lab established practical understanding of Kubernetes deployment, service networking, configuration management, scheduling, troubleshooting and storage lifecycle.
