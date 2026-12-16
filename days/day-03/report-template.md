# Day 3 field report: ClaimDesk's server, built from code

## 1. Summary for Ramesh

I created the ClaimDesk infrastructure using Terraform, which allows us to define and manage infrastructure through code instead of creating everything manually.
I successfully destroyed and rebuilt the infrastructure from a fresh copy of the repository.
The same infrastructure configuration was recreated, although the new resources received different identifiers and a new public address.
The security group allows web access only from my configured internet address, and the S3 bucket is not publicly accessible.
I verified the security settings, Terraform plan results and application startup logs, but browser-based application testing was blocked by FortiGuard.

## 2. What I did

### Job A: a home for claim documents

- **My "Plan: ..." line:**

  `Plan: 1 to add, 0 to change, 0 to destroy.`

  I created a separate file called `storage.tf` inside the server directory and defined an S3 bucket for storing claim documents.

  I used a bucket prefix to generate a unique bucket name and added an output to display the name after creation.

  The plan showed that Terraform would create the new bucket without modifying or destroying the existing server and security group.

  After applying the configuration, I checked the bucket settings in AWS and confirmed that all four public access block settings were enabled.

  From this task, I understood that Terraform reads the configuration files in the same directory together. We can organize resources into separate files without creating separate deployments.

- **Why it matters to Meridian:**

  Insurance claim documents may contain confidential customer information. If these documents are publicly accessible, unauthorized people could access sensitive information.

  A private S3 bucket provides a separate and more controlled location for storing claim documents.

  Keeping documents outside the application server can also reduce the risk of losing them when the server is replaced, provided the application is integrated with the bucket and the bucket itself is preserved.

  In a real client environment, I would also check who has permission to access the bucket and whether suitable encryption, versioning and backup policies are in place.

### Job B: somebody left the door open

- **What `terraform plan` showed me (one or two lines):**

  `Plan: 0 to add, 1 to change, 0 to destroy.`

  Terraform detected the manually modified security group and planned to restore its original access rule without replacing the server.

  I manually opened HTTP access to everyone through the AWS Console. This created a difference between the actual AWS configuration and the configuration written in Terraform. This difference is called infrastructure drift.

  After reviewing the plan, I ran `terraform apply` to restore the original security group rule. I then ran `terraform plan` again and confirmed that no further changes were required.

  This helped me understand that Terraform can detect manual infrastructure changes and bring the resources back to their expected configuration.

- **What I would ask before closing the door at a real client:**

  Before restoring the original security group rule, I would ask the client's team:

  - Who changed the security group?
  - Why was the access opened to everyone?
  - Was the change approved by the responsible team?
  - Was it a temporary change made to solve an application issue?
  - Are any users or services currently depending on this access?

  I would not immediately close the access without understanding the reason behind the change. Although opening access to everyone introduces a security risk, reversing the change without checking its purpose could also interrupt a legitimate business activity.

### Job C: the handover test

- **How long the rebuild took:**

  I destroyed the existing infrastructure and cloned a fresh copy of the mentor's repository into a new directory called `handover`.

  I added the required S3 configuration, updated the AWS region and configured the necessary deployment variables.

  I then executed:

  ```bash
  terraform init
  terraform plan
  time terraform apply
  ```

  The rebuild plan showed:

  `Plan: 3 to add, 0 to change, 0 to destroy.`

  The execution time recorded in my terminal was:

  | Measurement | Time |
  |---|---|
  | Real time | 39.938 seconds |
  | User time | 9.456 seconds |
  | System time | 2.265 seconds |

  The real time represents the total elapsed time of the Terraform apply command.

  This does not include the complete application startup time. After the infrastructure was created, the server still needed to execute its startup script and prepare the ClaimDesk application.

  I checked the EC2 console logs separately and confirmed that the application startup process had completed.

- **What came back, and what did not:**

  **What came back:**

  - The EC2 instance was recreated.
  - The security group was recreated with the required access restrictions.
  - The private S3 bucket was recreated.
  - The ClaimDesk startup script was executed.
  - Terraform displayed the outputs for the newly created resources.

  **What did not come back:**

  - The original public address of the server.
  - The original AWS resource identifiers.

  I did not verify whether previously stored application data could be recovered. I was also unable to complete browser-based application testing because FortiGuard blocked access to the application URL.

  This task helped me understand that rebuilding infrastructure and recovering application data are different things.

  Terraform can recreate the infrastructure configuration, but it does not automatically restore the data that was stored inside the previous resources.

  For a successful handover, the next engineer should have the required Terraform files, deployment instructions, configuration variables and appropriate AWS permissions.

### Job D: understanding a dangerous change (optional task)

I temporarily changed the application environment from `dev` to `demo` and executed `terraform plan`.

The plan showed:

`Plan: 1 to add, 0 to change, 1 to destroy.`

Instead of updating the existing server, Terraform planned to replace it.

I checked the Terraform configuration and found the following setting:

```hcl
user_data_replace_on_change = true
```

The application environment is passed to the server through its startup configuration, which AWS calls user data. Changing the environment changes the user data, and the above setting tells Terraform to replace the server when that happens.

I did not apply this plan because it would have replaced the existing server unnecessarily.

I removed the temporary change and executed `terraform plan` again. Terraform confirmed that no further infrastructure changes were required.

This task helped me understand why reviewing a Terraform plan is important before applying any changes. A small configuration change does not always result in a small infrastructure change.

## 3. One risk I see

One risk I noticed in this setup is unexpected server replacement.

During Job D, changing the application environment caused Terraform to plan the replacement of the entire EC2 instance.

If this happened in a real client environment, users could temporarily lose access to the application. Important claim data could also be lost if it was stored only on the existing server without a backup.

Before applying such a change, the first thing I would check is the Terraform plan to identify whether any resources are marked for destruction or replacement.

I would then check where the application data is stored, whether backups are available and whether the replacement would affect active users.

I would also discuss the change with the responsible team before applying it.

The main lesson I learned is that creating infrastructure through code makes changes easier to manage, but engineers still need to understand the impact of those changes before executing them.

## 4. How I used AI

- **The most useful question I asked, and what I learned:**

  One of the most useful questions I asked was how Terraform identifies a resource that someone has manually changed through the AWS Console.

  I learned that Terraform checks the actual infrastructure and compares it with the configuration written in the Terraform files.

  If there is a difference, Terraform prepares a plan showing the changes required to reach the expected configuration.

  This helped me understand infrastructure drift and the importance of maintaining infrastructure configuration in code.

- **One thing the AI told me that I checked in my own terminal, and what I found:**

  AI explained that Terraform could detect and correct a manually modified security group.

  I verified this by opening HTTP access to everyone through the AWS Console and then executing `terraform plan`.

  The plan showed:

  `Plan: 0 to add, 1 to change, 0 to destroy.`

  After applying the configuration, I checked the security group and found that the original access restriction had been restored.

  I ran the plan command again and confirmed that no further changes were required.

  I also used AI to understand why changing the application environment caused server replacement. I verified that explanation using the actual replacement plan generated during Job D.

  These practical checks helped me understand the concepts instead of simply accepting the explanations provided by AI.

## 5. One problem I hit

One problem I faced was that the original Terraform configuration used the Mumbai region, while I wanted to deploy the infrastructure in the Stockholm region.

I initially created the resources using the original configuration. After identifying the region difference, I destroyed those resources, updated the AWS provider region to `eu-north-1` and recreated the infrastructure.

This helped me understand that the provider configuration determines the AWS region in which Terraform creates and manages resources.

Another problem I faced was accessing the ClaimDesk application through the browser. FortiGuard blocked the application URL because it was classified as an unrated website.

To investigate whether the application had started correctly, I checked the EC2 console logs. The logs confirmed that the ClaimDesk startup process had completed.

However, the browser restriction remained unresolved, so I could not independently verify the application endpoints.

From this experience, I understood that successful infrastructure creation, successful application startup and successful application access are separate things that need to be verified.