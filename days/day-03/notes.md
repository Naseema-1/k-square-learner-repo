# Day 3 – Infrastructure as Code using Terraform

**Date:** 16 December 2026
**Project:** ClaimDesk – Insurance Claims Management
**Cloud Provider:** AWS
**Region:** Stockholm (eu-north-1)

---

## 1. Objective

The objective of today's task was to understand how infrastructure can be created, managed and recreated using Terraform instead of manually configuring resources through the AWS Console.

The task mainly focused on infrastructure provisioning, secure document storage, drift detection, infrastructure reproducibility and resource replacement.

## 2. Concepts Learned

### Infrastructure as Code (IaC)

Infrastructure as Code allows us to define infrastructure requirements in configuration files. These files can be maintained using Git and reused to recreate infrastructure whenever required.

### Terraform

Terraform is an IaC tool that follows a declarative approach. We specify the infrastructure we need, and Terraform determines the operations required to achieve it.

| Concept | Understanding |
|---|---|
| Provider | Allows Terraform to communicate with platforms such as AWS. |
| Resource | Represents infrastructure created and managed by Terraform. |
| Data source | Retrieves information about an existing resource. |
| Variables | Allow configuration values to be passed dynamically. |
| Outputs | Display useful information about created resources. |
| State | Maintains information about resources managed by Terraform. |
| Infrastructure drift | Difference between actual infrastructure and the configuration defined in code. |
| User data | Startup instructions executed when an EC2 instance is launched. |

## 3. Terraform Workflow

```text
Configuration files
        |
        v
  terraform init
        |
        v
  terraform plan
        |
        v
   Review changes
        |
        v
  terraform apply
        |
        v
   AWS resources
```

### Commands Used

| Command | Purpose |
|---|---|
| terraform init | Initializes Terraform and installs required providers. |
| terraform plan | Displays proposed infrastructure changes. |
| terraform apply | Applies the planned changes. |
| terraform output | Displays configured output values. |
| terraform destroy | Removes Terraform-managed infrastructure. |
| time terraform apply | Measures infrastructure provisioning time. |

## 4. Understanding the Existing Configuration

The given Terraform configuration creates an EC2 instance and a security group.

The EC2 instance uses an Ubuntu machine image retrieved through a data source. The security group allows incoming HTTP traffic only from the configured internet address.

The `start-app.sh` script is passed through EC2 user data to automatically prepare and start ClaimDesk.

I also updated the AWS provider region to Stockholm.

```hcl
provider "aws" {
  region = "eu-north-1"
}
```

## 5. Practical Implementation

### Job A – A home for claim documents

I created a new file called `storage.tf` to provision an S3 bucket for storing insurance claim documents.

The configuration includes a bucket prefix, a purpose tag and an output to display the generated bucket name.

**Observed plan:**

```text
Plan: 1 to add, 0 to change, 0 to destroy.
```

After applying the configuration, I verified that all four public access block settings were enabled.

**Learning:** Adding a new resource does not require rebuilding the entire infrastructure. Terraform identifies the required changes and applies them.

A private S3 bucket helps protect confidential claim documents from public access. Application integration with the bucket was not tested.

### Job B – Somebody left the door open

I manually changed the security group through the AWS Console to allow HTTP access from anywhere.

After running `terraform plan`, Terraform detected that the actual security group configuration was different from the configuration defined in code.

**Observed plan:**

```text
Plan: 0 to add, 1 to change, 0 to destroy.
```

I executed `terraform apply` to restore the original access restriction. Running the plan again confirmed that no further changes were required.

**Learning:** This practical task helped me understand infrastructure drift and how Terraform detects and corrects manual infrastructure changes.

In a real production environment, I would first understand why the manual change was made before reverting it.

### Job C – The handover test

I destroyed the existing infrastructure and cloned a fresh copy of the mentor's repository into a directory called `handover`.

I added the required S3 configuration, updated the AWS region and configured the required variables.

I then executed:

```bash
terraform init
terraform plan
time terraform apply
```

**Observed plan:**

```text
Plan: 3 to add, 0 to change, 0 to destroy.
```

**Rebuild time:**

| Measurement | Time |
|---|---|
| Real time | 39.938 seconds |
| User time | 9.456 seconds |
| System time | 2.265 seconds |

The EC2 instance, security group and private S3 bucket were recreated successfully.

I checked the EC2 console logs and confirmed that the application startup process had completed. The measured Terraform apply time does not represent the complete application startup time.

**Learning:** Infrastructure can be recreated using configuration files, but the original resource identifiers and public address may change. Application data recovery must be handled separately.

### Job D – Understanding a dangerous change

I temporarily changed the application environment from `dev` to `demo` and executed `terraform plan`.

**Observed plan:**

```text
Plan: 1 to add, 0 to change, 1 to destroy.
```

Terraform planned to replace the EC2 instance because the existing configuration contains:

```hcl
user_data_replace_on_change = true
```

Changing the application environment changes the EC2 user data, which triggers server replacement.

I did not apply the replacement plan. I reverted the temporary change and confirmed that Terraform showed no further changes.

**Learning:** Even a small configuration change can cause an entire resource to be replaced. Reviewing the plan before applying changes is important to avoid unexpected downtime or data loss.

## 6. Files Created and Modified

| File | Changes |
|---|---|
| server/main.tf | Updated the AWS region to Stockholm. |
| server/storage.tf | Added S3 bucket configuration and output. |
| server/terraform.tfvars | Configured deployment variables on AWS. |
| days/day-03/report.md | Prepared the client field report. |
| days/day-03/notes.md | Documented practical work and learning. |

Actual Terraform variable values, state files and the `.terraform` directory should not be committed to GitHub.

## 7. Problems Faced

### AWS Region

The original configuration used the Mumbai region. I destroyed the initially created resources, updated the provider region to `eu-north-1` and recreated the infrastructure.

### Application Access

FortiGuard blocked the ClaimDesk URL because it was classified as an unrated website.

I checked the EC2 console logs and confirmed that the application startup process had completed. However, browser-based API verification could not be completed.

## 8. How I Used AI

I used AI to understand Terraform providers, state, infrastructure drift and resource replacement.

One useful explanation was how Terraform detects manual changes made through the AWS Console. I verified this by modifying the security group and checking the Terraform plan.

I also verified the explanation of EC2 replacement by temporarily changing the application environment and observing the resulting plan.

## 9. Definition of Done

| Task | Status |
|---|---|
| Provision EC2 and security group | Completed |
| Configure Stockholm region | Completed |
| Create private S3 bucket | Completed |
| Verify public access restrictions | Completed |
| Detect and correct infrastructure drift | Completed |
| Destroy and rebuild infrastructure | Completed |
| Record rebuild time | Completed |
| Verify application startup logs | Completed |
| Understand EC2 replacement plan | Completed |
| Revert temporary configuration change | Completed |
| Browser-based API verification | Incomplete – FortiGuard restriction |
| Application data recovery | Not verified |
| Prepare report.md and notes.md | Prepared |
| GitHub submission | Pending verification |
| Final AWS resource cleanup | Pending verification |

## 10. Key Takeaways

Today's task helped me understand that Terraform is not just a tool for creating AWS resources. It also helps manage infrastructure changes, detect manual modifications and recreate infrastructure when required.

The most important lesson I learned was to always review the Terraform plan before applying changes, especially when working with production infrastructure.

I also understood that infrastructure recreation, application startup and application data recovery are separate processes that need to be verified individually.