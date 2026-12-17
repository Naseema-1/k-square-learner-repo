# Day 4 Assignment – Kubernetes Application Lifecycle Management

## Objective

Deploy and manage the ClaimDesk application on Kubernetes and gain hands-on experience with application versioning, rolling updates, rollbacks, manual scaling and self-healing.

## Task 1: Build and Publish Version 1 (v1)

- Use the ClaimDesk application developed during the assignment on Day 1.
- Build the Docker image with the tag `v1`.
- Run the container and verify that the application is working correctly.
- Test both the GET and POST endpoints.
- If the application is not working, troubleshoot and fix the issues.
- Push the working Docker image to your Docker Hub repository as `v1`.
- If you have already published a working `v1` image, you can reuse it.

## Task 2: Build and Publish Version 2 (v2)

- Modify the existing ClaimDesk application so that the claim description returned by the `GET /claims` endpoint is displayed in lowercase.
- Build a new Docker image with the tag `v2`.
- Test the application and verify that the description is displayed in lowercase.
- Push the new Docker image to Docker Hub.

At the end of this task, your Docker Hub repository should contain two working versions:

| Image Tag | Expected Behaviour |
|-----------|--------------------|
| v1 | Description displayed in its original format |
| v2 | Description displayed in lowercase |

## Task 3: Deploy Version 1 on Kubernetes

- Use the Kubernetes cluster created during today's class.
- Ensure PostgreSQL is running and accessible.
- Configure the required Kubernetes Secrets.
- Deploy version `v1` of the ClaimDesk application with two replicas.
- Expose the application using a Kubernetes Service.
- Create a claim and retrieve it to verify that the application is working correctly.

## Task 4: Perform a Rolling Update

- Upgrade the ClaimDesk Deployment from `v1` to `v2` using the appropriate Kubernetes command.
- Observe how Kubernetes replaces the existing Pods with new Pods.
- Monitor the rollout status.
- Verify that the application returns the claim description in lowercase.
- Confirm that the existing claim records remain accessible after the upgrade.

## Task 5: Perform a Rollback

Assume that a defect has been identified in version `v2` and the application needs to be restored to its previous working version.

- Roll back the Deployment from `v2` to `v1`.
- Monitor the rollback operation.
- Verify that the application is running version `v1`.
- Confirm that the claim description is displayed in its original format.

## Task 6: Perform Manual Scaling

Simulate an increase and decrease in application traffic by manually scaling the Deployment.

### Scale Up

- Increase the number of replicas from 2 to 5 using a Kubernetes command.
- Verify that all five Pods are running.
- Confirm that the application remains accessible.

### Scale Down

- Reduce the number of replicas from 5 to 1.
- Observe how Kubernetes terminates the additional Pods.
- Verify that the application continues to function correctly.

## Task 7: Demonstrate Kubernetes Self-Healing

- Scale the application back to three replicas.
- Delete one of the running application Pods.
- Observe how Kubernetes automatically creates a replacement Pod.
- Crash an application container using the `/admin/crash` endpoint, if enabled.
- Observe how Kubernetes automatically restarts the failed container.
- Verify that the application recovers without manual intervention.

Understand the difference between a container restart and the creation of a replacement Pod.

## Submission Requirements

Submit the commands executed and screenshots demonstrating the following:

- Docker Hub repository containing both `v1` and `v2` images.
- Successful deployment of version `v1`.
- Successful rolling update from `v1` to `v2`.
- API responses showing the difference between the two versions.
- Successful rollback from `v2` to `v1`.
- Scaling from 2 to 5 replicas and then from 5 to 1 replica.
- Automatic recovery following Pod deletion and container failure.

## Expected Learning Outcomes

By completing this assignment, you should be able to:

- Build, test, version and publish Docker images.
- Deploy containerized applications on Kubernetes.
- Perform rolling updates and rollbacks.
- Understand Kubernetes Deployment revision history.
- Manually scale applications.
- Understand Kubernetes self-healing capabilities.
- Verify application functionality throughout the deployment lifecycle.

## Important

Do not simply execute commands. Observe what Kubernetes is doing internally at every stage and understand why it is doing so.

You should be able to explain each operation during the next class.