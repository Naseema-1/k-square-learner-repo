# Day 5 – Kubernetes HPA, NetworkPolicies and Cross-Region RDS Integration

## 1. Objective

The objective of this assignment is to deploy and manage the ClaimDesk application with a PostgreSQL database in a different AWS region, implement Horizontal Pod Autoscaling (HPA), and secure application communication using Kubernetes NetworkPolicies.

## 2. Environment

| Component | Details |
|---|---|
| Cloud Provider | AWS |
| Operating System | Ubuntu |
| Kubernetes Setup | kubeadm |
| Kubernetes Node | kmaster |
| Kubernetes Region | us-east-2 |
| New Database Region | us-east-1 |
| Application | ClaimDesk |
| Database | PostgreSQL |
| Infrastructure Provisioning | Terraform |
| Secret Management | AWS Secrets Manager |
| Docker Image | vilasvarghese/claim:v2 |
| Namespace | default |

## 3. Infrastructure Provisioning Using Terraform

Created a separate Terraform configuration for provisioning the database infrastructure in a new AWS region.

Working directory:

```bash
/home/ubuntu/claimdesk-aws-new-region
```

The existing Terraform configuration was reused and modified to support cross-region infrastructure.

The following commands were executed:

```bash
terraform init
terraform fmt
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

Terraform provisioned 17 resources without modifying or destroying the original infrastructure.

## 4. Cross-Region Database Setup

The Kubernetes cluster was running in `us-east-2`, while the new PostgreSQL RDS instance was created in `us-east-1`.

### Database Configuration

| Parameter | Value |
|---|---|
| Database Identifier | claimdesk-postgres |
| Region | us-east-1 |
| Database Engine | PostgreSQL |
| Instance Class | db.t3.micro |
| Storage | 20 GB |
| Storage Type | gp3 |
| Public Accessibility | Disabled |
| Database Port | 5432 |
| Deployment Type | Single-AZ RDS instance |
| Database Status | Available |

The original database was retained, and a separate writable database instance was provisioned in the new region.

## 5. Cross-Region VPC Peering

Since the Kubernetes cluster and the new database were located in different regions, VPC peering was configured to establish private communication between them.

| Network | CIDR |
|---|---|
| Existing VPC | 172.31.0.0/16 |
| New VPC | 10.100.0.0/16 |
| New Subnet 1 | 10.100.1.0/24 |
| New Subnet 2 | 10.100.2.0/24 |

The following configurations were implemented:

- Created a new VPC in us-east-1.
- Created two subnets in different Availability Zones.
- Established cross-region VPC peering.
- Configured route tables in both VPCs.
- Configured the RDS security group to allow PostgreSQL traffic from the Kubernetes master node.
- Verified connectivity to the database on TCP port 5432.

The database remained private without requiring public accessibility.

### Architecture

```text
AWS Region: us-east-2
+-----------------------------------+
| Existing VPC                      |
|                                   |
| Kubernetes Master Node            |
|        |                          |
| ClaimDesk Application Pod         |
|        |                          |
+--------|--------------------------+
         |
    VPC Peering
         |
    TCP Port 5432
         |
+--------|--------------------------+
| New VPC                           |
|        |                          |
| Private PostgreSQL RDS            |
|                                   |
+-----------------------------------+
AWS Region: us-east-1
```

## 6. AWS Secrets Manager Integration

Database credentials and the database connection URL were stored in AWS Secrets Manager.

Secret name:

```text
claimdesk/database
```

The secret was retrieved from the new AWS region and synchronized with the Kubernetes Secret.

```bash
(
  set -euo pipefail

  DATABASE_URL=$(aws secretsmanager get-secret-value \
    --region us-east-1 \
    --secret-id claimdesk/database \
    --query SecretString \
    --output text | jq -er '.DATABASE_URL')

  printf '%s' "$DATABASE_URL" | \
    kubectl create secret generic claimdesk-secret \
    --namespace default \
    --from-file=DATABASE_URL=/dev/stdin \
    --dry-run=client -o yaml | kubectl apply -f -
)
```

Verification:

```bash
kubectl get secret claimdesk-secret
kubectl describe secret claimdesk-secret
```

The Kubernetes Secret was successfully configured without hardcoding database credentials in the Deployment manifest.

## 7. ClaimDesk Application Deployment

The existing ClaimDesk Deployment was missing from the default namespace. Therefore, the Deployment was recreated using the previously used Docker image and the updated Kubernetes Secret.

### Deployment Configuration

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: claimdeploy
  namespace: default
spec:
  replicas: 1
  selector:
    matchLabels:
      app: claimdeploy
  template:
    metadata:
      labels:
        app: claimdeploy
    spec:
      containers:
        - name: claim
          image: vilasvarghese/claim:v2
          ports:
            - containerPort: 8000
          env:
            - name: DATABASE_URL
              valueFrom:
                secretKeyRef:
                  name: claimdesk-secret
                  key: DATABASE_URL
          resources:
            requests:
              cpu: "100m"
              memory: "128Mi"
```

The CPU request was configured to allow HPA to calculate CPU utilization.

### Deployment Verification

```bash
kubectl rollout status deployment claimdeploy
kubectl get deployments
kubectl get pods -o wide
```

Result:

```text
NAME          READY   UP-TO-DATE   AVAILABLE
claimdeploy   1/1     1            1
```

The ClaimDesk application was successfully deployed on the master node.

## 8. Kubernetes Service

The existing Kubernetes Service was reused.

| Parameter | Value |
|---|---|
| Service Name | claim-service |
| Service Type | NodePort |
| Cluster IP | 10.107.159.54 |
| Service Port | 80 |
| Container Port | 8000 |
| NodePort | 30080 |

Verification:

```bash
kubectl get svc
```

## 9. Application Testing

### POST Endpoint

A new claim was submitted to verify that the application could write data to the new PostgreSQL database.

```bash
curl -i -X POST "http://10.107.159.54/claims" \
  -H "Content-Type: application/json" \
  -d '{
    "policy_number": "POL-1001",
    "customer_name": "Test Customer",
    "claim_type": "health",
    "amount": 5000,
    "description": "Testing new region database"
  }'
```

Result:

```text
HTTP/1.1 201 Created
```

The claim was successfully created with ID 1.

### GET Endpoint

```bash
curl -s http://10.107.159.54/claims | jq
```

Output:

```json
[
  {
    "policy_number": "POL-1001",
    "customer_name": "Test Customer",
    "claim_type": "health",
    "amount": "5000.00",
    "description": "TESTING NEW REGION DATABASE",
    "id": 1,
    "status": "submitted"
  }
]
```

The successful POST and GET operations verified application-level database connectivity.

## 10. Horizontal Pod Autoscaler (HPA)

Horizontal Pod Autoscaler automatically increases or decreases the number of application pod replicas based on resource utilization.

The existing HPA was reused.

### HPA Configuration

| Parameter | Value |
|---|---|
| HPA Name | claimdeployhpa |
| Target Deployment | claimdeploy |
| Minimum Replicas | 1 |
| Maximum Replicas | 10 |
| Target CPU Utilization | 40% |
| Container CPU Request | 100m |

Verification commands:

```bash
kubectl get hpa
kubectl top pods
kubectl describe hpa claimdeployhpa
```

Initially, the HPA displayed unknown CPU utilization. After recreating the Deployment with CPU resource requests and allowing metrics to become available, HPA successfully calculated CPU utilization.

Initial output:

```text
NAME             TARGETS   MINPODS   MAXPODS   REPLICAS
claimdeployhpa   3%/40%    1         10        1
```

## 11. HPA Scale-Up Testing

Application traffic was generated from the master node using multiple concurrent requests.

```bash
for i in $(seq 1 10); do
  timeout 180 bash -c 'while true; do
    curl -s --max-time 5 http://10.107.159.54/claims > /dev/null
    sleep 0.05
  done' &
done
```

HPA and pod status were monitored using:

```bash
kubectl get hpa -w
kubectl get pods -w
```

As CPU utilization increased, HPA automatically increased the number of replicas.

Observed scaling:

```text
1 Pod → 4 Pods → 8 Pods → 10 Pods
```

HPA output during load testing:

```text
NAME             TARGETS    MINPODS   MAXPODS   REPLICAS
claimdeployhpa   61%/40%    1         10        10
```

At maximum scaling, nine pods were Running and one pod was Pending.

The HPA successfully reached its configured maximum replica count.

## 12. HPA Scale-Down Testing

The load-generation processes automatically stopped after 180 seconds.

```bash
jobs -l
```

CPU utilization gradually decreased.

```text
61% → 49% → 50% → 46% → 39% → 4% → 1%
```

Initially, HPA maintained the higher replica count due to the scale-down stabilization period.

The following condition was observed:

```text
AbleToScale: True
Reason: ScaleDownStabilized
```

After the stabilization period, HPA automatically reduced the number of replicas to one.

Final output:

```text
NAME             TARGETS   MINPODS   MAXPODS   REPLICAS
claimdeployhpa   1%/40%    1         10        1
```

Both automatic scale-up and scale-down were successfully verified without manually scaling the Deployment.

## 13. Kubernetes NetworkPolicies

NetworkPolicies were implemented to control incoming and outgoing network traffic within the default namespace.

### Configured NetworkPolicies

| NetworkPolicy | Purpose |
|---|---|
| default-deny-all | Denies ingress and egress traffic unless explicitly allowed |
| allow-claimdesk-dns | Allows ClaimDesk to communicate with CoreDNS |
| allow-claimdesk-ingress | Allows incoming application traffic on TCP port 8000 |
| allow-claimdesk-to-rds | Allows ClaimDesk to communicate with the new RDS database |
| allow-claimdesk-to-postgres-egress | Existing policy allowing traffic to internal PostgreSQL pods |
| allow-claimdesk-to-postgres-ingress | Existing policy allowing authorized traffic to internal PostgreSQL pods |

### Default-Deny NetworkPolicy

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-all
  namespace: default
spec:
  podSelector: {}
  policyTypes:
    - Ingress
    - Egress
```

### DNS NetworkPolicy

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-claimdesk-dns
  namespace: default
spec:
  podSelector:
    matchLabels:
      app: claimdeploy
  policyTypes:
    - Egress
  egress:
    - to:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: kube-system
          podSelector:
            matchLabels:
              k8s-app: kube-dns
      ports:
        - protocol: UDP
          port: 53
        - protocol: TCP
          port: 53
```

### Application Ingress NetworkPolicy

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-claimdesk-ingress
  namespace: default
spec:
  podSelector:
    matchLabels:
      app: claimdeploy
  policyTypes:
    - Ingress
  ingress:
    - ports:
        - protocol: TCP
          port: 8000
```

### RDS Egress NetworkPolicy

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-claimdesk-to-rds
  namespace: default
spec:
  podSelector:
    matchLabels:
      app: claimdeploy
  policyTypes:
    - Egress
  egress:
    - to:
        - ipBlock:
            cidr: 10.100.1.0/24
        - ipBlock:
            cidr: 10.100.2.0/24
      ports:
        - protocol: TCP
          port: 5432
```

This policy permits ClaimDesk pods to communicate with the new RDS subnets on PostgreSQL port 5432.

## 14. NetworkPolicy Verification

### Authorized Application Access

The ClaimDesk application was tested after configuring the NetworkPolicies.

```bash
curl -i --max-time 10 http://10.107.159.54/claims
```

Result:

```text
HTTP/1.1 200 OK
```

The application successfully retrieved the stored claim.

### Unauthorized Pod Access

A temporary BusyBox pod was created without the ClaimDesk application label.

```bash
kubectl run network-test \
  --image=busybox:1.36 \
  --restart=Never \
  --command -- sleep 600
```

An attempt was made to connect directly to the RDS database.

```bash
kubectl exec network-test -- nc -w 5 10.100.1.114 5432
```

Result:

```text
command terminated with exit code 1
```

The unauthorized pod failed to establish a database connection. This result was consistent with the configured default-deny and RDS egress policies, although the exit code alone does not independently establish the cause of the failure.

## 15. Data Persistence Verification

After HPA completed automatic scale-up and scale-down, the GET endpoint was tested again.

```bash
curl -s http://10.107.159.54/claims | jq
```

The previously created claim with ID 1 was successfully retrieved.

This demonstrated that application replica changes did not affect the data stored in the external PostgreSQL database.

## 16. Challenges Faced and Resolutions

| Challenge | Resolution |
|---|---|
| ClaimDesk Deployment was missing | Recreated the Deployment using the existing image and Kubernetes Secret |
| HPA displayed unknown CPU utilization | Configured CPU resource requests and verified metrics availability |
| Application ingress policy had an incorrect label | Corrected the selector to app=claimdeploy |
| Database located in a different AWS region | Configured cross-region VPC peering, routes and security group rules |
| Curl could not resolve endpoint hostnames | Used the actual Kubernetes Service ClusterIP |
| HPA did not immediately scale down | Waited for the scale-down stabilization period |
| One pod remained Pending during maximum scaling | Allowed HPA to automatically scale down without manually deleting pods |

## 17. Key Learnings

- Understood how Terraform provisions AWS infrastructure.
- Learned how to establish private communication between different AWS regions using VPC peering.
- Understood how AWS Secrets Manager integrates with Kubernetes Secrets.
- Learned how to connect Kubernetes applications to an external PostgreSQL database.
- Understood the importance of CPU resource requests for HPA.
- Observed automatic application scaling based on CPU utilization.
- Understood the HPA scale-down stabilization mechanism.
- Learned how default-deny, ingress, DNS and egress NetworkPolicies control pod communication.
- Understood how external databases maintain data independently of application pod replicas.

## 18. Definition of Done

| Task | Status |
|---|---|
| Provision new PostgreSQL RDS in us-east-1 | Completed |
| Configure cross-region VPC peering | Completed |
| Configure private database connectivity | Completed |
| Configure AWS Secrets Manager | Completed |
| Synchronize Kubernetes Secret | Completed |
| Deploy ClaimDesk application | Completed |
| Verify POST endpoint | Completed |
| Verify GET endpoint | Completed |
| Implement HPA | Completed |
| Verify automatic scale-up from 1 to 10 replicas | Completed |
| Verify automatic scale-down from 10 to 1 replica | Completed |
| Implement NetworkPolicies | Completed |
| Verify authorized application access | Completed |
| Test unauthorized database connectivity | Connection failed as expected |
| Verify data persistence during scaling | Completed |

## 19. Conclusion

Successfully deployed the ClaimDesk application on Kubernetes and connected it to a private PostgreSQL RDS instance in a different AWS region using cross-region VPC peering.

Horizontal Pod Autoscaler was implemented and verified by automatically scaling the application from one replica to ten replicas and back to one replica.

Kubernetes NetworkPolicies were configured to restrict network communication while allowing the application to access DNS, receive application requests and connect to the external database.

The application successfully performed database read and write operations, and the stored data remained available after automatic scaling.

The Day 5 implementation objectives were achieved using a standalone Single-AZ RDS PostgreSQL instance.