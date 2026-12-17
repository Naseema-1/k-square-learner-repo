# Day 4 — Kubernetes Application Lifecycle Management

**Application:** ClaimDesk  
**Date:** 17 December 2026  
**Docker Hub:** [naseema12/claimdesk](https://hub.docker.com/r/naseema12/claimdesk/tags)  

## 1. Objective

Deploy ClaimDesk on Kubernetes and demonstrate image versioning, rolling updates, rollback, scaling and self-healing.

Commands and output excerpts are taken from the practical session; private credentials are omitted.

## 2. Task 1 — Build, test and publish ClaimDesk v1

**Objective:** Reuse the working Day 1 image as v1, test the original application and publish the versioned image to Docker Hub.

### Commands

On the master:

```bash
sudo -i
apt update
apt install -y docker.io git
systemctl enable --now docker
git clone https://github.com/Naseema-1/k-square-learner-repo.git
cd ~/k-square-learner-repo/claims-app
docker pull naseema12/claimdesk:day1
docker tag naseema12/claimdesk:day1 naseema12/claimdesk:v1
docker images
```

**Observed output:**

```text
IMAGE                       ID             DISK USAGE   CONTENT SIZE
naseema12/claimdesk:day1     5777d9df1614        269MB         64.6MB
naseema12/claimdesk:v1       5777d9df1614        269MB         64.6MB
```

Both tags refer to the same Day 1 image.

### Run PostgreSQL and ClaimDesk

```bash
docker network create claimdesk-net
docker run -d \
  --name postgres \
  --network claimdesk-net \
  -e POSTGRES_USER=claims \
  -e POSTGRES_PASSWORD=claims \
  -e POSTGRES_DB=claims \
  -v claimdesk-pgdata:/var/lib/postgresql/data \
  postgres:16
docker exec postgres pg_isready -U claims -d claims
docker run -d \
  --name claimdesk-v1 \
  --network claimdesk-net \
  -p 8000:8000 \
  -e DATABASE_URL=postgresql://claims:claims@postgres:5432/claims \
  naseema12/claimdesk:v1
docker ps
docker logs claimdesk-v1
curl http://localhost:8000/health
curl http://localhost:8000/ready
```

Demo credentials were used only for local Docker testing.

**Observed output:**

```text
/var/run/postgresql:5432 - accepting connections
INFO:     Application startup complete.
INFO:     Uvicorn running on http://0.0.0.0:8000
{"status":"ok"}
{"status":"ready"}
```

### Test POST and GET APIs

```bash
curl -i -X POST http://localhost:8000/claims \
  -H "Content-Type: application/json" \
  -d '{
    "policy_number": "POL-1001",
    "customer_name": "Naseema",
    "claim_type": "motor",
    "amount": 15000,
    "description": "CAR Accident Damage"
  }'
curl -s http://localhost:8000/claims | python3 -m json.tool
```

**Observed POST result:**

```text
HTTP/1.1 201 Created
```

**Observed GET response:**

```json
[
    {
        "policy_number": "POL-1001",
        "customer_name": "Naseema",
        "claim_type": "motor",
        "amount": "15000.00",
        "description": "CAR Accident Damage",
        "id": 1,
        "status": "submitted"
    }
]
```

### Publish v1

```bash
docker login -u naseema12
docker push naseema12/claimdesk:v1
```

**Observed output:**

```text
Login Succeeded
The push refers to repository [docker.io/naseema12/claimdesk]
...
v1: digest: sha256:5777d9df16140eac0ba81edfa96e8d92adc49f648e085de39c216224d5fa2563 size: 856
```

**Result:** Completed. ClaimDesk v1 was tested successfully and pushed to Docker Hub.

**Evidence:** [Combined v1/v2 verification](screenshots/task1-task2-verification.png), [Docker Hub tags](screenshots/task1-task2-dockerhub.png).

## 3. Task 2 — Modify, build, test and publish ClaimDesk v2

**Objective:** Modify only the GET `/claims` response so that the description appears in lowercase. Do not change the stored database value.

### Code change

```bash
cd ~/k-square-learner-repo/claims-app
nano app/main.py
git diff -- app/main.py
```

Original implementation:

```python
@app.get("/claims", response_model=list[Claim])
def list_claims(limit: int = 50):
    with get_conn() as conn:
        return conn.execute("SELECT * FROM claims ORDER BY id DESC LIMIT %s", (limit,)).fetchall()
```

Updated implementation:

```python
@app.get("/claims", response_model=list[Claim])
def list_claims(limit: int = 50):
    with get_conn() as conn:
        rows = conn.execute(
            "SELECT * FROM claims ORDER BY id DESC LIMIT %s",
            (limit,)
        ).fetchall()
    for row in rows:
        row["description"] = row["description"].lower()
    return rows
```

Only the GET response changes; stored data remains unchanged.

### Build and run the new image

```bash
docker build -t naseema12/claimdesk:v2 .
docker images
docker run -d \
  --name claimdesk-v2 \
  --network claimdesk-net \
  -p 8001:8000 \
  -e DATABASE_URL=postgresql://claims:claims@postgres:5432/claims \
  naseema12/claimdesk:v2
docker ps
curl -i http://localhost:8001/ready
curl -s http://localhost:8000/claims | python3 -m json.tool
curl -s http://localhost:8001/claims | python3 -m json.tool
```

**Observed images:**

```text
IMAGE                       ID             DISK USAGE   CONTENT SIZE
naseema12/claimdesk:day1     5777d9df1614        269MB         64.6MB
naseema12/claimdesk:v1       5777d9df1614        269MB         64.6MB
naseema12/claimdesk:v2       4b2d1ddc0aa5        269MB         64.6MB
```

**Observed readiness:**

```text
HTTP/1.1 200 OK
{"status":"ready"}
```

**Observed API comparison:**

| Field | v1 (port 8000) | v2 (port 8001) |
| --- | --- | --- |
| Claim ID | 1 | 1 |
| Policy number | POL-1001 | POL-1001 |
| Amount | 15000.00 | 15000.00 |
| Description | CAR Accident Damage | car accident damage |
| Status | submitted | submitted |

Both versions used the same database.

### Publish v2

```bash
docker push naseema12/claimdesk:v2
docker images
```

**Observed output:**

```text
The push refers to repository [docker.io/naseema12/claimdesk]
...
v2: digest: sha256:4b2d1ddc0aa5f5bd5cda2c293f11ba5ccd77df8559e3f76cb26ff7ecfa1ab2a8 size: 2058
```

**Result:** Completed. Both v1 and v2 were published. The v2 description appeared in lowercase while the database record remained unchanged.

**Evidence:** [Combined v1/v2 verification](screenshots/task1-task2-verification.png), [Docker Hub tags](screenshots/task1-task2-dockerhub.png).

## 4. Task 3 — Deploy ClaimDesk v1 on Kubernetes

### 4.1 Create the self-managed Kubernetes cluster

Two EC2 instances (master and worker) were configured using [kubeadm scripts](https://github.com/techiescamp/kubeadm-scripts).

**Both master and worker:**

```bash
sudo -i
apt update
apt install -y git
cd ~
git clone https://github.com/techiescamp/kubeadm-scripts
cd kubeadm-scripts/scripts
chmod +x *.sh
IFACE=$(ip route show default | awk 'NR==1 {print $5}')
```

The scripts were updated from eth1 to the actual AWS network interface.

**Master only:**

```bash
sed -i "s/eth1/$IFACE/g" common.sh control-plane.sh
sed -i 's/kubeadm init /kubeadm init --cri-socket=unix:\/\/\/run\/crio\/crio.sock /g' control-plane.sh
sed -i 's/kubeadm config images pull/kubeadm config images pull --cri-socket=unix:\/\/\/run\/crio\/crio.sock/' control-plane.sh
sudo bash common.sh
sudo bash control-plane.sh
```

CRI-O was explicitly selected because Docker was already installed on the master.

**Worker only:**

```bash
sed -i "s/eth1/$IFACE/g" common.sh
sudo bash common.sh
kubectl version --client
kubeadm version
systemctl is-active crio
cat /etc/default/kubelet
nc -vz -w 5 172.31.5.102 6443
```

**Observed output excerpt:**

```text
Client Version: v1.36.0
active
KUBELET_EXTRA_ARGS=--node-ip=172.31.13.47
Connection to 172.31.5.102 6443 port [tcp/*] succeeded!
```

On the master, kubeadm initialization reported:

```text
Your Kubernetes control-plane has initialized successfully!
```

Generate the join command on the master:

```bash
kubeadm token create --print-join-command
```

On the worker, execute the generated join command with the CRI-O socket (token and hash intentionally omitted):

```bash
kubeadm join 172.31.5.102:6443 \
  --token <GENERATED_TOKEN> \
  --discovery-token-ca-cert-hash sha256:<GENERATED_CA_HASH> \
  --cri-socket=unix:///run/crio/crio.sock
```

Join credentials are redacted; generate fresh values when recreating the cluster.

**Master — verify:**

```bash
kubectl get nodes -o wide
kubectl get pods -A
```

**Observed node status (selected columns):**

```text
NAME               STATUS   ROLES           VERSION   INTERNAL-IP    CONTAINER-RUNTIME
ip-172-31-13-47     Ready    <none>          v1.36.0   172.31.13.47   cri-o://1.36.10
ip-172-31-5-102     Ready    control-plane   v1.36.0   172.31.5.102   cri-o://1.36.10
```

Calico, CoreDNS and control-plane components were running.

### 4.2 Configure application and database

Existing files were available under `claims-app/k8s/`:

- `config.yaml` — ClaimDesk ConfigMap.
- `postgres.yaml` — PostgreSQL Deployment and Service.
- `app.yaml` — ClaimDesk Deployment and Service.

The ConfigMap provides `APP_ENV=dev`. A Kubernetes Secret named `claimdesk-secret` provides the database password and connection URL. The initial YAML contained merge conflict markers and a placeholder password; the final setup separated the Secret from the committed configuration.

The following is the credential-safe Secret creation/update command used in the troubleshooting procedure. Its values must not be printed or committed.

```bash
cd ~/k-square-learner-repo/claims-app/k8s
kubectl apply -f config.yaml
DB_PASSWORD=$(openssl rand -hex 16)
kubectl create secret generic claimdesk-secret \
  --from-literal=POSTGRES_PASSWORD="$DB_PASSWORD" \
  --from-literal=DATABASE_URL="postgresql://claims:${DB_PASSWORD}@postgres:5432/claims" \
  --dry-run=client -o yaml | kubectl apply -f -
unset DB_PASSWORD
kubectl get configmap claimdesk-config
kubectl get secret claimdesk-secret
kubectl apply --dry-run=client -f postgres.yaml
kubectl apply -f postgres.yaml
kubectl rollout status deployment/postgres --timeout=180s
```

**Observed output:**

```text
deployment.apps/postgres created (dry run)
service/postgres created (dry run)
deployment.apps/postgres created
service/postgres created
deployment "postgres" successfully rolled out
```

PostgreSQL uses temporary `emptyDir` storage; its Kubernetes database is separate from the Docker test database.

### 4.3 Deploy ClaimDesk v1 with two replicas

The application manifest was corrected to use:

- Image: `naseema12/claimdesk:v1`.
- Replicas: 2.
- Container port: 8000.
- ClusterIP Service: port 80, targetPort 8000.
- ConfigMap and Secret references.
- Readiness probe: `/ready`.
- Liveness probe: `/health`.
- `ENABLE_CRASH_ENDPOINT=true`, for the class-only recovery experiment.

```bash
kubectl apply --dry-run=client -f app.yaml
kubectl apply -f app.yaml
kubectl rollout status deployment/claimdesk --timeout=180s
```

The initial application rollout failed because the pods could not resolve the PostgreSQL hostname. The issue was fixed as explained in Section 9. The deployment was then restarted:

```bash
kubectl rollout restart deployment/claimdesk
kubectl rollout status deployment/claimdesk --timeout=180s
kubectl get deployments
kubectl get pods -o wide
kubectl get svc
```

**Observed deployment status:**

```text
NAME        READY   UP-TO-DATE   AVAILABLE
claimdesk   2/2     2            2
postgres    1/1     1            1
```

**Observed pods (selected columns):**

```text
NAME                         READY   STATUS    RESTARTS   IP              NODE
claimdesk-7cc799cbb-hp9dp     1/1     Running   0          192.168.13.70   ip-172-31-13-47
claimdesk-7cc799cbb-mlsnb     1/1     Running   0          192.168.13.71   ip-172-31-13-47
postgres-79d8484ff7-n2rtb     1/1     Running   0          192.168.13.66   ip-172-31-13-47
```

**Observed Services:**

```text
NAME         TYPE        CLUSTER-IP       EXTERNAL-IP   PORT(S)
claimdesk    ClusterIP   10.106.158.123    <none>        80/TCP
kubernetes   ClusterIP   10.96.0.1        <none>        443/TCP
postgres     ClusterIP   10.109.207.3     <none>        5432/TCP
```

### 4.4 Test POST and GET inside Kubernetes

```bash
export CLAIMDESK_URL=http://10.106.158.123
curl --max-time 10 "$CLAIMDESK_URL/health"
curl --max-time 10 "$CLAIMDESK_URL/ready"
curl --max-time 10 -X POST "$CLAIMDESK_URL/claims" \
  -H "Content-Type: application/json" \
  -d '{
    "policy_number": "POL-1001",
    "customer_name": "Naseema",
    "claim_type": "motor",
    "amount": 15000,
    "description": "CAR Accident Damage"
  }'
curl --max-time 10 "$CLAIMDESK_URL/claims" | python3 -m json.tool
```

**Observed GET response (selected fields):**

```json
{"id": 1, "description": "CAR Accident Damage", "status": "submitted"}
```

**Result:** Completed. Both ClaimDesk replicas connected to the same PostgreSQL Service and the new claim was created and retrieved through the Kubernetes Service.

**Evidence:** [Cluster](screenshots/task3-cluster.png), [Deployment](screenshots/task3-deployment.png), [API response](screenshots/task3-api-response.png), [DNS fix](screenshots/task3-dns-fixed.png).

## 5. Task 4 — Rolling update from v1 to v2

### Commands

```bash
kubectl get deployment claimdesk -o wide
kubectl set image deployment/claimdesk claimdesk=naseema12/claimdesk:v2
kubectl get pods -l app=claimdesk -w
# Press Ctrl+C after the rollout has settled.
kubectl rollout status deployment/claimdesk --timeout=180s
kubectl get deployment claimdesk -o wide
kubectl get pods -l app=claimdesk
kubectl rollout history deployment/claimdesk
curl -sS --max-time 10 http://10.106.158.123/claims | python3 -m json.tool
```

Observed transition: new v2 pods became Ready before v1 pods were removed.

```text
claimdesk-7cc799cbb-hp9dp    1/1   Running
claimdesk-7dcc8856dc-dzcjk   0/1   Running
claimdesk-7dcc8856dc-dzcjk   1/1   Running
claimdesk-7cc799cbb-hp9dp    1/1   Terminating
claimdesk-7dcc8856dc-clwbq   1/1   Running
claimdesk-7cc799cbb-mlsnb    1/1   Terminating
```

**Observed final rollout:**

```text
deployment "claimdesk" successfully rolled out
NAME        READY   UP-TO-DATE   AVAILABLE   IMAGES
claimdesk   2/2     2            2           naseema12/claimdesk:v2
NAME                         READY   STATUS    RESTARTS
claimdesk-7dcc8856dc-clwbq    1/1     Running   0
claimdesk-7dcc8856dc-dzcjk    1/1     Running   0
REVISION  CHANGE-CAUSE
1         <none>
2         <none>
3         <none>
4         <none>
```

**Observed API response (selected fields):**

```json
{"id": 1, "description": "car accident damage", "status": "submitted"}
```

**Result:** v2 deployed with 2/2 replicas; claim ID 1 was retained. Continuous availability was not separately load-tested.

**Evidence:** [Pod transition](screenshots/task4-rolling-process.png), [Rolling update verification](screenshots/task4-rolling-update.png).

## 6. Task 5 — Rollback from v2 to v1

### Commands

```bash
kubectl rollout history deployment/claimdesk
kubectl rollout history deployment/claimdesk --revision=3
kubectl rollout undo deployment/claimdesk
kubectl get pods -l app=claimdesk -w
# Press Ctrl+C after the replacement pods become Ready.
kubectl rollout status deployment/claimdesk --timeout=180s
kubectl get deployment claimdesk -o wide
curl -sS --max-time 10 http://10.106.158.123/claims | python3 -m json.tool
```

**Observed rollback pod transition (selected lines):**

```text
claimdesk-7cc799cbb-lxchn    0/1   Running
claimdesk-7cc799cbb-lxchn    1/1   Running
claimdesk-7dcc8856dc-dzcjk   1/1   Terminating
claimdesk-7cc799cbb-t4g9h    0/1   ContainerCreating
claimdesk-7cc799cbb-t4g9h    1/1   Running
claimdesk-7dcc8856dc-clwbq   1/1   Terminating
claimdesk-7dcc8856dc-clwbq   0/1   Completed
```

The original ReplicaSet returned; the next API test showed:

```json
{"id": 1, "description": "CAR Accident Damage", "status": "submitted"}
```

API excerpt from Task 6; separate rollback verification output was not supplied.

**Result:** Completed. Kubernetes replaced the v2 pods with v1 pods, and the original description was verified again without changing the stored database record.

**Evidence:** [Rollback verification](screenshots/task5-rollback.png).

## 7. Task 6 — Manual scaling

### 7.1 Scale up from 2 to 5 replicas

```bash
kubectl scale deployment claimdesk --replicas=5
kubectl rollout status deployment/claimdesk --timeout=180s
kubectl get deployment claimdesk
kubectl get pods -l app=claimdesk
curl -sS --max-time 10 http://10.106.158.123/claims | python3 -m json.tool
```

**Observed output:**

```text
deployment "claimdesk" successfully rolled out
NAME        READY   UP-TO-DATE   AVAILABLE
claimdesk   5/5     5            5
NAME                         READY   STATUS    RESTARTS
claimdesk-7cc799cbb-5wq9w     1/1     Running   0
claimdesk-7cc799cbb-775np     1/1     Running   0
claimdesk-7cc799cbb-8szn9     1/1     Running   0
claimdesk-7cc799cbb-lxchn     1/1     Running   0
claimdesk-7cc799cbb-t4g9h     1/1     Running   0
```

The original two pods remained, and three additional pods were created. The GET API returned claim ID 1 with the original description.

### 7.2 Scale down from 5 to 1 replica

```bash
kubectl scale deployment claimdesk --replicas=1
kubectl get pods -l app=claimdesk -w
```

**Observed initial scale-down:**

```text
deployment.apps/claimdesk scaled
NAME                         READY   STATUS    RESTARTS
claimdesk-7cc799cbb-775np     1/1     Running   0
```

Repeated scale-down to capture the API verification:

```bash
kubectl scale deployment claimdesk --replicas=1
kubectl rollout status deployment/claimdesk --timeout=180s
kubectl get deployments
kubectl get pods -l app=claimdesk
curl -sS --max-time 10 http://10.106.158.123/claims | python3 -m json.tool
```

**Observed final scale-down verification:**

```text
NAME        READY   UP-TO-DATE   AVAILABLE
claimdesk   1/1     1            1
postgres    1/1     1            1
NAME                         READY   STATUS    RESTARTS
claimdesk-7cc799cbb-xxzj9     1/1     Running   0
```

**Observed API response (selected fields):**

```json
{"id": 1, "description": "CAR Accident Damage", "status": "submitted"}
```

**Result:** Completed. Five replicas were created successfully, and then the deployment was reduced to one. The application and database remained functional.

**Evidence:** [Scale up](screenshots/task6-scale-up.png), [Scale down](screenshots/task6-scale-down.png).

## 8. Task 7 — Kubernetes self-healing

### 8.1 Scale back to three replicas and delete an application pod

```bash
kubectl scale deployment claimdesk --replicas=3
kubectl rollout status deployment/claimdesk --timeout=180s
kubectl get pods -l app=claimdesk
POD=$(kubectl get pods -l app=claimdesk -o jsonpath='{.items[0].metadata.name}')
kubectl delete pod "$POD"
kubectl get pods -l app=claimdesk -w
```

The observed pod replacement screenshot showed the following:

| Pod suffix | Result |
| --- | --- |
| 775np | Deleted |
| clcrl | Existing pod |
| mbq6z | Existing pod |
| xxzj9 | New replacement pod, Ready |

The ReplicaSet automatically restored the desired replica count to three.

### 8.2 Crash an application container

The demo crash endpoint was invoked inside the selected application pod.

```bash
POD=$(kubectl get pods -l app=claimdesk -o jsonpath='{.items[0].metadata.name}')
kubectl get pod "$POD"
kubectl exec "$POD" -- python -c "import urllib.request; urllib.request.urlopen(urllib.request.Request('http://127.0.0.1:8000/admin/crash', method='POST'))"
kubectl get pod "$POD" -w
```

**Observed output:**

```text
===== SELECTED POD: claimdesk-7cc799cbb-clcrl =====
NAME                         READY   STATUS    RESTARTS   AGE
claimdesk-7cc799cbb-clcrl     1/1     Running   0          64s
===== SIMULATING CONTAINER CRASH =====
command terminated with exit code 137
NAME                         READY   STATUS    RESTARTS     AGE
claimdesk-7cc799cbb-clcrl     1/1     Running   1 (7s ago)   72s
```

The same pod recovered with restart count 1. The exec process exited during the intentional crash.

| Pod deletion | Container crash |
| --- | --- |
| ReplicaSet creates a replacement pod | Kubelet restarts the container |
| Pod name changes | Pod name remains the same |
| Replacement has a fresh restart count | Restart count increases |

### 8.3 Final recovery verification

After collecting the missing Task 6 scale-down evidence, the deployment was restored to three replicas:

```bash
kubectl scale deployment claimdesk --replicas=3
kubectl rollout status deployment/claimdesk --timeout=180s
kubectl get deployments
kubectl get pods -l app=claimdesk
curl -sS http://10.106.158.123/health
curl -sS http://10.106.158.123/ready
curl -sS http://10.106.158.123/claims | python3 -m json.tool
```

**Observed final output:**

```text
===== FINAL DEPLOYMENT STATUS =====
NAME        READY   UP-TO-DATE   AVAILABLE   AGE
claimdesk   3/3     3            3           35m
postgres    1/1     1            1           41m
===== RUNNING PODS =====
NAME                         READY   STATUS    RESTARTS   AGE
claimdesk-7cc799cbb-5t9xr     1/1     Running   0          11s
claimdesk-7cc799cbb-8shkr     1/1     Running   0          11s
claimdesk-7cc799cbb-xxzj9     1/1     Running   0          3m42s
===== HEALTH CHECK =====
{"status":"ok"}
===== READINESS CHECK =====
{"status":"ready"}
```

**Observed existing claim (selected fields):**

```json
{"id": 1, "description": "CAR Accident Damage", "status": "submitted"}
```

Final restart counts are zero because the crashed pod was removed during the later scale-down.

**Result:** Completed. The ReplicaSet replaced the deleted pod, the kubelet restarted the crashed container, and the final application and database were healthy. The existing claim remained accessible.

**Evidence:** [Pod replacement](screenshots/task7-pod-replacement.png), [Container restart](screenshots/task7-container-restart.png), [Final recovery](screenshots/task7-final-recovery.png).

## 9. Troubleshooting and fixes

### 9.1 YAML errors

**Problems:**

- `config.yaml` contained unresolved Git merge conflict markers and a placeholder or exposed password.
- `postgres.yaml` had an indentation error under `secretKeyRef`.
- `app.yaml` had an indentation error under the environment variables and referenced the older ECR image.
- A complete shell heredoc was accidentally pasted inside `app.yaml`, causing additional YAML parsing errors.
- The Secret creation command initially failed because `claimdesk-secret` already existed.

**Observed errors:**

```text
error: failed to create secret secrets "claimdesk-secret" already exists
error converting YAML to JSON: yaml: line 33: mapping values are not allowed in this context
error converting YAML to JSON: yaml: line 31: did not find expected key
error converting YAML to JSON: yaml: line 6: mapping values are not allowed in this context
```

The Secret was configured separately using a random password. YAML indentation was corrected; the accidental shell lines were removed with the following command, which was specific to the inspected file's line numbers:

```bash
sed -i '1,5d;62d' app.yaml
kubectl apply --dry-run=client -f app.yaml
```

**Observed output:**

```text
deployment.apps/claimdesk created (dry run)
service/claimdesk created (dry run)
```

### 9.2 DNS and cross-node networking

After the application deployment, both ClaimDesk pods were in `CrashLoopBackOff`, while PostgreSQL was running.

```bash
kubectl get pods -o wide
kubectl logs claimdesk-69bfc45865-2f8bj --previous
kubectl describe pod claimdesk-69bfc45865-2f8bj
kubectl logs deployment/postgres --tail=30
kubectl get pods -A -o wide
kubectl logs -n kube-system -l k8s-app=kube-dns --tail=30
kubectl exec deployment/postgres -- nslookup postgres.default.svc.cluster.local
kubectl exec deployment/postgres -- nslookup postgres.default.svc.cluster.local 192.168.23.196
kubectl get ippools.crd.projectcalico.org -o yaml
```

**Observed failure:**

```text
psycopg.OperationalError: [Errno -3] Temporary failure in name resolution
ERROR: Application startup failed. Exiting.
;; connection timed out; no servers could be reached
```

The database itself was ready, but CoreDNS was on the master and the ClaimDesk/PostgreSQL pods were on the worker. Both nodes were on the same `172.31.0.0/20` subnet, and Calico's original `CrossSubnet` mode used direct routing between them. Both nodes had IPv4 forwarding enabled. Direct pod routing was suspected to be incompatible with the EC2 network setup; the exact AWS-level cause was not independently proven.

The troubleshooting steps included allowing Calico VXLAN traffic (UDP 4789 between node security groups, not open to the internet). A subsequent DNS test still timed out; the exact AWS security group configuration was not independently verified. Calico was changed to encapsulate all cross-node traffic.

**Fix on master:**

```bash
kubectl patch installation default --type=merge -p '{"spec":{"calicoNetwork":{"ipPools":[{"cidr":"192.168.0.0/16","encapsulation":"VXLAN","natOutgoing":"Enabled","nodeSelector":"all()","blockSize":26}]}}}'
sleep 30
kubectl get ippools.crd.projectcalico.org -o custom-columns=NAME:.metadata.name,VXLAN:.spec.vxlanMode
kubectl exec deployment/postgres -- nslookup postgres.default.svc.cluster.local
```

**Observed output after fix:**

```text
NAME                  VXLAN
default-ipv4-ippool   Always
Server:         10.96.0.10
Address:        10.96.0.10:53
Name:           postgres.default.svc.cluster.local
Address:        10.109.207.3
```

The ClaimDesk deployment was restarted, and both replicas became Ready:

```bash
kubectl rollout restart deployment/claimdesk
kubectl rollout status deployment/claimdesk --timeout=180s
```

```text
deployment "claimdesk" successfully rolled out
```

**Result:** DNS was restored without recreating the cluster or database.

## 10. Final results

All seven practical tasks were completed. Final deployment: ClaimDesk v1 (3/3 Ready), PostgreSQL (1/1 Ready), health and readiness checks passed, and claim ID 1 was preserved.

## 11. Learning outcomes

- Built and versioned Docker images; deployed the application using Deployments, Services and Secrets.
- Performed rolling updates, rollbacks and manual scaling.
- Verified self-healing and resolved DNS issues. PostgreSQL used temporary storage for this lab.

## 12. Submission evidence

Attach the referenced screenshots, including Docker Hub v1/v2 tags, and upload this report to GitHub. Do not include private credentials or join tokens. Screenshot files and GitHub upload must be checked before submission.
