# Day 3 field report: ClaimDesk's server, built from code

## 1. Summary for Ramesh

Today's task was to understand how infrastructure can be created and managed using Terraform instead of manually creating resources through the AWS Console.
I deployed the ClaimDesk server in the Stockholm region (`eu-north-1`) along with a security group and a private S3 bucket.
I destroyed and rebuilt the infrastructure from a fresh repository clone, which confirmed that the same infrastructure configuration could be recreated, although resource identifiers and the public address changed.
The security group restricts incoming web traffic to my configured internet address, and public access to the S3 bucket is blocked.
I verified the Terraform plan results, security settings and application startup logs, although browser-based application verification could not be completed due to FortiGuard.

## 2. What I did

### Job A: a home for claim documents

The existing Terraform configuration was responsible for creating an EC2 instance and a security group. The requirement was to extend this infrastructure by adding a storage location for insurance claim documents.

I created a new file called `storage.tf` inside the server directory and defined an S3 bucket using the `aws_s3_bucket` resource.

I used a bucket prefix to generate a unique bucket name, added a tag to describe its purpose and defined an output to display the generated bucket name.

- **My "Plan: ..." line:**

  `Plan: 1 to add, 0 to change, 0 to destroy.`

  The plan showed that Terraform would create only the S3 bucket without modifying or replacing the existing EC2 instance and security group.

  After applying the configuration, I checked the bucket settings in AWS and confirmed that all four public access block settings were enabled.

  From this task, I understood that Terraform reads the configuration files within the same directory together. Resources can be organized into separate files without requiring separate deployments.

- **Why it matters to Meridian:**

  Insurance claim documents may contain confidential customer information, including personal, medical and financial details.

  Making these documents publicly accessible could expose sensitive information to unauthorized people.

  A private S3 bucket provides a separate storage location for claim documents while preventing public access.

  Storing documents separately from the application server can also reduce the risk of losing documents when the server is replaced, provided the application uses the bucket and the bucket is preserved.

  In a real client environment, I would also check access permissions, encryption and backup requirements. Application integration with the bucket was not tested during this task.

### Job B: somebody left the door open

The original security group configuration allowed incoming HTTP traffic only from my configured internet address.

To understand how Terraform handles manual infrastructure changes, I went to the AWS Console and modified the inbound rule to allow HTTP traffic from anywhere.

This created a difference between the actual security group configuration in AWS and the configuration defined in `main.tf`. This difference is known as infrastructure drift.

- **What `terraform plan` showed me (one or two lines):**

  `Plan: 0 to add, 1 to change, 0 to destroy.`

  Terraform detected the modified security group and planned to restore its original access restriction without replacing the EC2 instance.

After reviewing the plan, I executed `terraform apply` to restore the original configuration.

I ran `terraform plan` again and confirmed that no further infrastructure changes were required.

This helped me understand that Terraform does not continuously prevent manual changes. However, it can detect differences when a plan is generated and propose the necessary corrections.

- **What I would ask before closing the door at a real client:**

  Before restoring the original security group rule, I would ask:

  - Who made the change?
  - Why was access opened to everyone?
  - Was the change approved by the responsible team?
  - Was it a temporary change made to resolve an application issue?
  - Are any users or services currently depending on this access?

  Although allowing access from anywhere introduces a security risk, immediately reversing the change without understanding its purpose could interrupt a legitimate business activity.

  I would discuss the change with the client's team before applying the correction.

### Job C: the handover test

The purpose of this task was to understand whether another engineer could recreate the infrastructure using the configuration files without depending on the original AWS resources.

I first destroyed the existing infrastructure using Terraform.

I then cloned a fresh copy of the mentor's repository into a new directory called `handover`.

I transferred the required S3 configuration, updated the AWS region to Stockholm and configured the necessary deployment variables.

After preparing the configuration, I executed the following commands:

```bash
terraform init
terraform plan
time terraform apply
```

The initialization command prepared the working directory and installed the required provider. The plan command showed the resources that Terraform intended to create.

**My rebuild plan:**

`Plan: 3 to add, 0 to change, 0 to destroy.`

- **How long the rebuild took:**

  The execution time recorded in my terminal was:

  | Measurement | Time |
  |---|---|
  | Real time | 39.938 seconds |
  | User CPU time | 9.456 seconds |
  | System CPU time | 2.265 seconds |

  The real time represents the elapsed time of the Terraform apply command.

  This does not mean that the application was completely ready within 39.938 seconds. After the EC2 instance was created, it still needed to execute its startup script and prepare the ClaimDesk application.

  I checked the EC2 console logs separately and confirmed that the application startup process had completed.

- **What came back, and what did not:**

  **What came back:**

  - EC2 instance
  - Security group with the required access restrictions
  - Private S3 bucket
  - ClaimDesk startup configuration
  - Terraform output values

  **What did not come back:**

  - The original public address of the EC2 instance.
  - The original AWS resource identifiers.
  - The original generated S3 bucket name.

  I did not verify whether previously stored application data could be recovered. Browser-based application verification could also not be completed because FortiGuard blocked access to the application URL.

  This task helped me understand that infrastructure recreation and application data recovery are two different things.

  Terraform can recreate infrastructure based on configuration files, but it does not automatically restore previously stored application data.

  For a real client handover, the next engineer should have the required Terraform configuration, deployment instructions, application version, input variables and appropriate AWS permissions.

### Job D: understanding a dangerous change

In this optional task, I wanted to understand how a small configuration change could affect an existing infrastructure resource.

I temporarily changed the application environment from `dev` to `demo` in the Terraform variables file and executed `terraform plan`.

**My plan line:**

`Plan: 1 to add, 0 to change, 1 to destroy.`

Instead of showing a normal update, Terraform planned to replace the existing EC2 instance.

I checked the Terraform configuration and found the following setting:

```hcl
user_data_replace_on_change = true
```

User data contains startup instructions passed to the EC2 instance when it is launched.

The application environment is passed to the startup script through user data. Changing the application environment therefore changes the user data configuration.

Since replacement on user data changes was enabled, Terraform planned to destroy the existing instance and create a replacement.

I did not apply this plan because the purpose of the task was to understand the impact of the change without replacing the running server.

I removed the temporary configuration change and executed `terraform plan` again. Terraform confirmed that no further infrastructure changes were required.

This task helped me understand that even a small configuration change can result in a major infrastructure operation.

## 3. One risk I see

One important risk I noticed during today's task is unexpected server replacement.

During Job D, changing the application environment caused Terraform to plan the replacement of the entire EC2 instance.

If this happened in a real client environment, it could cause application downtime and interrupt users who are accessing ClaimDesk.

There is also a possibility of losing important application data if it is stored only on the existing server without a backup.

Before applying such a change, the first thing I would check is the Terraform plan to identify which resources are marked for destruction or replacement.

I would then check:

- Why the resource replacement is required.
- Where the application data is stored.
- Whether backups are available.
- Whether active users would be affected.
- Whether the change has been approved.

This practical task made me understand that infrastructure automation does not remove the need for engineers to review changes and understand their impact.

## 4. How I used AI

- **The most useful question I asked, and what I learned:**

  One of the most useful questions I asked was how Terraform knows when someone manually changes a resource through the AWS Console.

  I learned that Terraform retrieves information about the actual infrastructure and compares it with the desired configuration written in the Terraform files.

  Terraform then prepares a plan showing the changes required to bring the infrastructure back to its expected configuration.

  This helped me understand infrastructure drift and the importance of maintaining infrastructure configuration in code.

- **One thing the AI told me that I checked in my own terminal, and what I found:**

  AI explained that Terraform could detect a manually modified security group and propose a correction.

  I verified this myself by changing the security group through the AWS Console and executing `terraform plan`.

  The terminal showed:

  `Plan: 0 to add, 1 to change, 0 to destroy.`

  After applying the configuration, I confirmed that the original access restriction had been restored.

  I ran the plan command again and found that no further changes were required.

  I also used AI to understand why changing the application environment could result in EC2 instance replacement. I verified this explanation using the actual Terraform plan generated during Job D.

  Instead of depending only on the explanations provided by AI, I used the practical results to check whether my understanding was correct.

## 5. One problem I hit

One problem I faced during today's task was the AWS region.

The original Terraform configuration specified the Mumbai region, while I wanted to deploy the infrastructure in the Stockholm region.

I initially created the resources using the original configuration. After identifying the region difference, I destroyed those resources and updated the AWS provider configuration in `main.tf` to use `eu-north-1`.

I then recreated the infrastructure in Stockholm.

This helped me understand that the provider configuration determines the AWS region in which Terraform creates and manages resources. Checking the region before applying the configuration can prevent unnecessary infrastructure creation.

Another problem I faced was accessing the ClaimDesk application through the browser.

FortiGuard blocked the application URL because the website was classified as unrated.

Initially, I was not sure whether the application had failed to start or whether access was being restricted by the network.

To investigate this, I checked the EC2 console logs. The logs showed that the ClaimDesk startup process had completed successfully.

However, the browser restriction remained unresolved, so I could not independently verify the application endpoints.

From this experience, I understood that successful infrastructure creation, successful application startup and successful application access are separate things that need to be verified.