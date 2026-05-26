# Netskope Forensics — AWS S3 Bucket Setup

Terraform configuration to provision an Amazon S3 bucket and cross-account IAM role for [Netskope Next Gen Forensics](https://docs.netskope.com/en/next-gen-forensics/). This is the Terraform equivalent of the [Netskope-provided CloudFormation template](https://ims-prod-ng.s3.eu-west-1.amazonaws.com/aws-template.yml), with the addition of S3 bucket creation and optional AWS security best practices.

Netskope Forensics stores copies of files and DLP match highlights so incident remediators have the evidence they need.

## Architecture

```
┌──────────────────────┐        sts:AssumeRole         ┌──────────────────────┐
│   Netskope Tenant    │ ─────────────────────────────► │   Your AWS Account   │
│                      │    (with External ID)          │                      │
│  Principal:          │                                │  ┌────────────────┐  │
│  arn:aws:iam::       │                                │  │   IAM Role     │  │
│  440744221188:role/  │                                │  │  <role_name>   │  │
│  netskope-forensic-  │                                │  │                │  │
│  role                │                                │  │  Inline Policy:│  │
│                      │                                │  │  ForensicsPolicy│ │
│  (fixed per tenant)  │                                │  └───────┬────────┘  │
└──────────────────────┘                                │          │           │
                                                        │          ▼           │
                                                        │  ┌────────────────┐  │
                                                        │  │   S3 Bucket    │  │
                                                        │  │  <bucket_name> │  │
                                                        │  └────────────────┘  │
                                                        └──────────────────────┘
```

The `param_awsPrincipal` in the Netskope URL (`arn:aws:iam::440744221188:role/netskope-forensic-role`) is a **fixed Netskope role ARN** — it is the same for all commercial tenants. Netskope uses this role in their AWS account to assume the cross-account role in your account.

## What This Template Creates

This Terraform configuration creates the following resources:

| Resource | Description |
|---|---|
| S3 Bucket | Dedicated bucket for Netskope forensic data |
| S3 Versioning | Protects against accidental overwrites/deletes (optional) |
| S3 Encryption | Server-side encryption with AES256 / SSE-S3 (optional) |
| S3 Public Access Block | Blocks all public access (optional) |
| IAM Role | Cross-account role Netskope assumes via `sts:AssumeRole` |
| IAM Inline Policy | S3 permissions scoped to the forensics bucket |

The IAM role and inline policy are a 1:1 equivalent of the [Netskope CloudFormation template](https://ims-prod-ng.s3.eu-west-1.amazonaws.com/aws-template.yml). The S3 bucket and security hardening are additions — the CFT assumes the bucket already exists.

## Variables

### Required

| Variable | Source | Description |
|---|---|---|
| `aws_region` | From URL parameters | AWS region to deploy to |
| `role_name` | From URL parameters | Name of the IAM role Netskope will assume |
| `external_id` | From URL parameters | 64-char hex string used in the trust policy for secure cross-account access |

### Optional

| Variable | Default | Source | Description |
|---|---|---|---|
| `forensic_bucket_name` | `<role_name>-forensics` | Optional | S3 bucket name. If not set, derived from `role_name`. Must be globally unique |
| `aws_principal` | `arn:aws:iam::440744221188:role/netskope-forensic-role` | Optional | Fixed Netskope ARN — same for all commercial tenants. Only change for China region |
| `enable_versioning` | `true` | Optional | S3 bucket versioning |
| `enable_sse` | `true` | Optional | Server-side encryption (AES256 / SSE-S3) |
| `block_public_access` | `true` | Optional | Block all public access to the bucket |
| `tags` | `Project=netskope-forensics, ManagedBy=terraform` | Optional | Tags applied to all resources |

## Prerequisites

- **AWS account** with permissions to create S3 buckets, IAM roles, and IAM policies
- **AWS credentials** configured via one of the following methods:
  - **AWS CLI profile** (recommended): `aws configure --profile <profile-name>`, then set `AWS_PROFILE=<profile-name>` when running Terraform
  - **Environment variables**: `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`
  - **IAM Identity Center (SSO)**: `aws sso login --profile <profile-name>`
  - See [Terraform AWS Provider Authentication](https://registry.terraform.io/providers/hashicorp/aws/latest/docs#authentication-and-configuration) for all supported methods
- **Terraform** >= 1.5 installed ([install guide](https://developer.hashicorp.com/terraform/install))
- **Netskope tenant** with admin access (Settings > Forensics)

## Deployment

### Step 1: Extract Terraform Parameters from Netskope

Before running Terraform, you need to extract the **Region**, **External ID**, and **Role Name** from the URL that Netskope generates:

1. Log in to your Netskope tenant
2. Navigate to **Settings > Forensics > Instances**
3. Click **Setup Forensic Instance** > **Amazon Web Services**
4. Enter your **AWS Account ID** and a **Role Name**
5. Select **Commercial** under AWS Partition
6. Click **Grant Access** — this opens a new browser tab with an AWS sign-in or CloudFormation page. The URL in the browser address bar contains all the parameters needed for Terraform. **Do not sign in or create the CloudFormation stack** — just copy the URL.

#### Extracting Parameters from the URL

The Grant Access button launches a URL that contains the Region, External ID, and Role Name as query parameters.

![AWS sign-in page with parameters in the URL bar](docs/extrac-url.jpg)

Copy the full URL from the browser address bar. The URL may appear in one of two formats depending on whether you are already signed in to AWS:

**Format 1 — AWS sign-in redirect (not signed in):**
```
https://<region>.signin.aws.amazon.com/oauth?client_id=...
  &redirect_uri=https%3A%2F%2Fconsole.aws.amazon.com%2Fcloudformation%2Fhome
  ...%2526param_externalID%253D<EXTERNAL_ID>
  ...%2526param_roleName%253D<ROLE_NAME>
```

**Format 2 — CloudFormation direct (already signed in):**
```
https://<region>.console.aws.amazon.com/cloudformation/home?region=<region>
  #/stacks/quickcreate?templateURL=...
  &param_externalID=<EXTERNAL_ID>
  &param_roleName=<ROLE_NAME>
  &param_awsPrincipal=arn:aws:iam::440744221188:role/netskope-forensic-role
```

Extract the following values from the URL:

| Parameter | URL Key | Example Value | Used For |
|---|---|---|---|
| **Region** | `region=` in the URL path or query string | `us-west-1` | `aws_region` variable |
| **External ID** | `param_externalID=` | `568e5b1c...1b2a9427` (64-char hex) | `external_id` variable |
| **Role Name** | `param_roleName=` | `ntsk-forensics1` | `role_name` variable |
| **AWS Principal** | `param_awsPrincipal=` | `arn:aws:iam::440744221188:role/netskope-forensic-role` | `aws_principal` variable (fixed, uses default) |

> **Note:** The `param_awsPrincipal` is a **fixed Netskope ARN** (`arn:aws:iam::440744221188:role/netskope-forensic-role` for commercial tenants). It is the same for all customers and is already set as the default value in `variables.tf`. You do not need to set it unless you are using a China region tenant.

The **bucket name** is not in the URL — it is your choice. Netskope recommends a bucket **dedicated exclusively** to forensic data. A common convention is to derive it from the role name (e.g., role `ntsk-forensics1` → bucket `ntsk-forensics1-bucket`), but any globally unique name will work.

**To extract the values:**

1. Copy the full URL from the address bar
2. Paste it into a text editor and search for `param_externalID`, `param_roleName`, and `region`
3. If the URL is heavily encoded (Format 1), URL-decode it first:
   ```bash
   python3 -c "import urllib.parse; print(urllib.parse.unquote(urllib.parse.unquote(input())))"
   ```
   Paste the URL and press Enter to see readable parameters.

After extracting the values, **close the tab** without signing in or creating the stack. Terraform will provision the resources instead of CloudFormation.

> **Tip:** The External ID is a long hex string (64 characters). Make sure you copy the entire value.

### Step 2: Configure Terraform Variables

Create a `terraform.tfvars` file:

```hcl
aws_region  = "us-west-1"                   # from URL: region
role_name   = "ntsk-forensics1"             # from URL: param_roleName
external_id = "568e5b1c...1b2a9427"         # from URL: param_externalID

# Optional — bucket name defaults to <role_name>-forensics if omitted
# forensic_bucket_name = "my-custom-bucket-name"

# Optional — AWS best practice settings (all default to true)
# enable_versioning   = true
# enable_sse          = true
# block_public_access = true
```

> **Important:** The three required variables (`aws_region`, `role_name`, `external_id`) must match the values extracted from the Netskope URL in Step 1. If `forensic_bucket_name` is omitted, it defaults to `<role_name>-forensics` (e.g., `ntsk-forensics1-forensics`). The bucket name must be globally unique across all AWS accounts.

### Step 3: Deploy

```bash
terraform init
terraform plan
terraform apply
```

If using a named AWS CLI profile, prefix commands with `AWS_PROFILE`:

```bash
AWS_PROFILE=my-profile terraform plan
AWS_PROFILE=my-profile terraform apply
```

Review the plan output and confirm. Terraform will create:
- An S3 bucket (with optional versioning, encryption, and public access block)
- An IAM role with a trust policy for Netskope's AWS principal
- An inline IAM policy (`ForensicsPolicy`) granting S3 read/write access to the bucket

### Step 4: Complete Netskope Configuration

> **Important:** The IAM role and S3 bucket **must** be fully provisioned in AWS before completing this step. When you click **Complete Grant**, Netskope will attempt to assume the cross-account role as a validation test. If the role does not exist or the trust policy is not correctly configured, the grant will fail.

After Terraform applies successfully:

1. Go back to the Netskope tenant **Settings > Forensics > Instances** page
2. Verify the IAM role exists in your AWS account: **IAM > Roles** > search for the role name
3. On the Netskope setup page, select the **Confirm** checkbox ("Confirm you have setup a cross-account role with the required permissions in each account") and click **Complete Grant**

![Netskope confirmation page — check the box and click Complete Grant](docs/create_grant.png)

Netskope will assume the IAM role using the External ID to verify the integration. If successful:

4. Refresh the browser — a green check icon should appear next to the instance name, confirming Netskope can access your AWS account

![Successful forensic instance setup with green checkmark](docs/completed-setup.jpg)

If the role is not in place when you click **Complete Grant**, Netskope will display the following error:

![Netskope error when IAM role is not found](docs/role-creation-error.jpg)

> *"The session is not authorized to perform: Netskope was unable to authenticate with entered AWS account and role. Please make sure the authentication setup on AWS is completed."*

If you see this error, verify that:
- The `terraform apply` completed without errors
- The IAM role name matches `param_roleName` from the URL
- The trust policy references the correct `aws_principal` with the correct External ID

### Step 5: Create a Forensic Profile

1. Navigate to **Policies > Profiles > Forensic**
2. Click **New Forensic Profile**
3. Enter:
   - **Profile Name:** e.g., `AWS S3 Forensic Profile`
   - **App:** Select **Amazon Web Services (Next Gen Forensics)**
   - **Instance Name:** Select the instance you just configured
   - **Bucket Name:** Enter the S3 bucket name (case-sensitive, must match `forensic_bucket_name` from your tfvars)
4. Click **Save**

### Step 6: Enable Forensics

1. Navigate to **Settings > Forensics**
2. Under **Configuration**, click **Edit**
3. Enable the **Forensic Status** toggle
4. Select the **Encryption** checkbox (Netskope encrypts forensic content before uploading)
5. Select the forensic profile you created in Step 5 from the drop-down
6. (Optional) Enable **Store original file** to keep copies of incident-related files
7. Click **Save**

## Verification

1. **Terraform outputs** — confirm the role ARN and bucket name:
   ```bash
   terraform output
   ```

2. **AWS Console** — verify:
   - S3 bucket exists in the correct region
   - IAM role exists with the correct trust policy and inline `ForensicsPolicy`

3. **Netskope tenant** — verify:
   - Green check icon next to the AWS forensic instance
   - Forensic profile is active
   - Trigger a test DLP policy violation and confirm forensic data appears in **Incidents > DLP**

## Cleanup

To destroy all AWS resources created by this Terraform configuration:

```bash
terraform destroy
```

> **Warning:** The S3 bucket has `force_destroy = false`. You must empty the bucket before Terraform can delete it. This is intentional to prevent accidental deletion of forensic evidence.

Before destroying, also remove the forensic instance from the Netskope tenant:
1. Disable the forensic profile in **Settings > Forensics > Configuration**
2. Delete the forensic profile in **Policies > Profiles > Forensic**
3. Delete the AWS instance in **Settings > Forensics > Instances**

## References

- [Netskope Next Gen Forensics Documentation](https://docs.netskope.com/en/next-gen-forensics/)
- [Netskope Forensics AWS FAQ](https://docs.netskope.com/en/faqs-related-to-aws-instance-setup-for-forensics/)
- [Netskope CloudFormation Template](https://ims-prod-ng.s3.eu-west-1.amazonaws.com/aws-template.yml)
- [AWS Cross-Account Access with External ID](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_create_for-user_externalid.html)
- [Terraform AWS Provider Authentication](https://registry.terraform.io/providers/hashicorp/aws/latest/docs#authentication-and-configuration)

## License

This project is licensed under the Apache License 2.0 — see the [LICENSE](LICENSE) file for details.
