# Day 1 — ClaimDesk Kubernetes Deployment

## 1. Objective

Deploy ClaimDesk on Amazon EKS with two application replicas and one PostgreSQL replica, verify API and database connectivity, and demonstrate Kubernetes self-healing and the effect of pod deletion on database persistence. This section documents the Kubernetes portion of the mentor's Day 1 task (Steps 3–5).

## 2. Deployment Environment

AWS was used in place of Google Cloud for the classroom lab.

| Component | Configuration |
|---|---|
| Management VM | AWS EC2 (Ubuntu) |
| Kubernetes cluster | Amazon EKS — `vilas1-cluster` |
| Region | `eu-north-1` |
| Worker nodes | 3 Ready nodes (`t3.micro`) |
| Namespace | `default` |
| Working directory | `~/fde/claims-app` |

Cluster connectivity was verified using `kubectl get nodes`. The cluster initially had one worker and was expanded to three Ready workers during the lab. The existing ClaimDesk image was available in Amazon ECR; no image rebuild was required for this deployment.

```bash
kubectl get nodes
kubectl get pods -A -o wide
```

## 3. Kubernetes Configuration

### config.yaml

Completed TODO 1 by replacing both database password placeholders. Configured the ConfigMap and Secret with the application environment, PostgreSQL password and database connection URL. The ConfigMap supplies `APP_ENV=dev`. The Secret supplies `POSTGRES_PASSWORD` to PostgreSQL and `DATABASE_URL` to ClaimDesk. Both password values were made consistent. The database hostname in the connection URL is `postgres`, the Kubernetes Service name. The modified file must not be submitted because it contains credentials.

### postgres.yaml

Used the existing PostgreSQL deployment without modification: `postgres:16-alpine`, one replica, port 5432 and `emptyDir` storage mounted at `/var/lib/postgresql/data`. The existing Service provides a stable database endpoint for both application replicas. No changes were made to this manifest.

### app.yaml

Completed TODO 2 and TODO 3 by setting two application replicas and replacing the original registry address with AWS ECR.

```yaml
replicas: 2
```

```yaml
image: 003678937492.dkr.ecr.eu-north-1.amazonaws.com/dev/claimdesk:latest
```

The existing ClusterIP Service exposes port 80 and forwards requests to container port 8000. The selector `app: claimdesk` matches the application pod labels. Application configuration is injected through ConfigMap and Secret references. The placeholder check showed only a remaining explanatory comment in `config.yaml`, not an unresolved password value.

## 4. Kubernetes Deployment

```bash
kubectl apply -f k8s/config.yaml -f k8s/postgres.yaml
kubectl apply -f k8s/app.yaml
kubectl get pods -o wide
```

| Component | Replicas | Status |
|---|---:|---|
| ClaimDesk | 2 | Running |
| PostgreSQL | 1 | Running |

The configuration and database resources were applied first, followed by the application Deployment and Service. The final observed state was three running workload pods in the `default` namespace.

## 5. Pod Scheduling Issue

One application pod initially remained Pending with the scheduling error `Too many pods`. Scaled down the unused `naseema` deployment in `default` and `vilas-nginx` deployment in `vilas`. Each of the three nodes had a four-pod limit, including system pods. Both ClaimDesk replicas eventually reached Running. This demonstrated the importance of worker-node pod capacity. The exact final capacity adjustment was not recorded.

```bash
kubectl scale deployment naseema --replicas=0 -n default
kubectl scale deployment vilas-nginx --replicas=0 -n vilas
```

An incorrectly duplicated image address also initially caused `InvalidImageName`. The image field was corrected to the ECR address shown above and the manifest reapplied. Because the rolling update had insufficient pod capacity, ClaimDesk was scaled to zero and then back to two replicas. This was a classroom troubleshooting measure, not a zero-downtime production rollout.

## 6. Port Forwarding

```bash
kubectl port-forward svc/claimdesk 8080:80
```

The forwarding process was kept running in the first EC2 terminal. A second terminal on the same EC2 instance was used to issue API requests. This provides temporary local access without exposing a public load balancer.

From a second terminal:

```bash
curl http://localhost:8080/health
```

Output:

```json
{"status":"ok"}
```

## 7. Database Seeding

The initial `GET /claims` returned `[]`, confirming that the database was empty. The existing `scripts/seed.py` was executed without modifying its source code. The first attempt failed because `httpx` was missing from the management VM. Installed virtual environment support, created an isolated Python environment and installed `httpx` to resolve the dependency error.

```bash
apt install -y python3-venv
python3 -m venv /tmp/claimdesk-venv
source /tmp/claimdesk-venv/bin/activate
pip install httpx
python scripts/seed.py http://localhost:8080
```

Output:

```text
created claim 1 Priya Nair
created claim 2 Arjun Mehta
created claim 3 Fatima Shaikh
created claim 4 Rahul Verma
```

```bash
curl http://localhost:8080/claims
```

The API returned four sample claims, all with status `submitted`. The script sent HTTP requests to ClaimDesk, which inserted the records into PostgreSQL. This verified the complete application-to-database path, not merely pod startup.

| ID | Customer | Claim type | Amount |
|---|---|---|---:|
| 1 | Priya Nair | Motor | 45000.00 |
| 2 | Arjun Mehta | Health | 128500.00 |
| 3 | Fatima Shaikh | Property | 76000.00 |
| 4 | Rahul Verma | Travel | 18200.00 |

## 8. Kubernetes Self-Healing

### Before application pod deletion

Recorded pod details from the available terminal observations (not a verbatim full command output):

| Pod | Status | Node |
|---|---|---|
| claimdesk-548fbbfccd-8fd6p | Running | Not recorded |
| claimdesk-548fbbfccd-8ntlp | Running | ip-192-168-63-0.eu-north-1.compute.internal |
| postgres-5b8785d7fd-8487w | Running | ip-192-168-63-0.eu-north-1.compute.internal |

```bash
kubectl delete pod claimdesk-548fbbfccd-8fd6p -n default
kubectl get pods -n default -o wide -w
```

### After application pod deletion

Recorded pod details from the watch output:

| Pod | Status | Node |
|---|---|---|
| claimdesk-548fbbfccd-sd854 | Running | ip-192-168-29-119.eu-north-1.compute.internal |
| claimdesk-548fbbfccd-8ntlp | Running | ip-192-168-63-0.eu-north-1.compute.internal |
| postgres-5b8785d7fd-8487w | Running | ip-192-168-63-0.eu-north-1.compute.internal |

The replacement pod reached Running at approximately 44 seconds of age (as observed in the watch output). Kubernetes automatically recreated the deleted pod and maintained the desired replica count of two. The original deleted pod's node was not recorded, so a change of node cannot be confirmed. The remaining application pod and PostgreSQL pod continued running. A separate claims query immediately after application pod deletion was not recorded.

## 9. PostgreSQL Pod Deletion and Data Persistence

```bash
kubectl delete pod postgres-5b8785d7fd-8487w -n default
kubectl get pods -n default -o wide -w
```

- Deleted pod: `postgres-5b8785d7fd-8487w`
- Replacement pod: `postgres-5b8785d7fd-244z5`
- Replacement reached Running at approximately 42 seconds of age.

```bash
curl http://localhost:8080/claims
```

Output:

```json
[]
```

All four previously inserted claims were lost because PostgreSQL used `emptyDir` storage, which is tied to the lifetime of the pod. Kubernetes recreated the database pod but did not restore its data. A PersistentVolume and PersistentVolumeClaim can provide storage independent of the pod lifecycle.

## 10. Key Learnings

- Deployments maintain the desired replica count and automatically replace deleted pods.
- Services provide stable network access to application pods.
- ConfigMaps and Secrets supply application configuration.
- Port forwarding provides local access to Kubernetes Services.
- Pod scheduling depends on available worker-node capacity.
- Kubernetes self-healing does not automatically restore lost database data.
- Stateful applications require persistent storage to retain data across pod replacement.

## 11. Definition of Done — Kubernetes

| Requirement | Result |
|---|---|
| Complete all three Kubernetes TODOs | Completed |
| Two ClaimDesk pods and one PostgreSQL pod Running | Completed |
| GET /claims through port-forward returns four sample claims | Verified before database pod deletion |
| Deleted application pod automatically replaced | Verified |
| PostgreSQL pod deletion and data loss documented | Verified |
| Before/after pod details documented | Completed with available observations |
| Submit updated app.yaml and notes.md to GitHub fork | Final submission not independently verified |

## 12. Submission Scope

- `claims-app/k8s/app.yaml`: updated deployment manifest.
- `days/day-01/notes.md`: append this Kubernetes section to the existing Docker documentation for the complete Day 1 submission.
- `claims-app/k8s/config.yaml`: do not commit the modified credentials.
- `claims-app/k8s/postgres.yaml` and `claims-app/scripts/seed.py`: unchanged; no new commit required for these files.

## 13. Conclusion

Successfully deployed ClaimDesk on Amazon EKS, verified application and database connectivity, seeded four sample claims and demonstrated automatic pod replacement. PostgreSQL pod deletion resulted in loss of the four claims because the deployment used `emptyDir` storage. The lab demonstrated that Kubernetes self-healing restores workloads but does not guarantee data persistence.

The modified `claims-app/k8s/config.yaml` must not be committed because it contains database credentials. Persistent storage was not implemented in this exercise.
