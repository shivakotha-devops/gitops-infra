# GitOps Infrastructure — Terraform + AWS + Jenkins

Git is the single source of truth. All infrastructure changes go through a Pull Request.
No one runs `terraform apply` manually — ever.

---

## Repository layout

```
gitops-infra/
├── Jenkinsfile                        # Main PR + deploy pipeline
├── versions.tf                        # Root provider version constraints
├── .gitignore
├── .terraform-version                 # Pinned Terraform version (tfenv)
│
├── .jenkins/
│   └── Jenkinsfile.drift              # Scheduled daily drift detection
│
├── environments/
│   └── dev/
│       ├── main.tf                    # Backend config + module calls
│       ├── variables.tf
│       ├── outputs.tf
│       └── terraform.tfvars.example   # Copy → terraform.tfvars and fill in
│
├── modules/
│   ├── vpc/                           # VPC, subnets, IGW, NAT GWs, route tables
│   ├── s3/                            # App S3 bucket (versioned + encrypted)
│   └── iam/                           # CI/CD deploy role + EC2 instance profile
│
└── scripts/
    └── bootstrap-state.sh             # One-time remote state setup
```

---

## First-time setup

### 1. Bootstrap remote state (run once)

```bash
chmod +x scripts/bootstrap-state.sh
./scripts/bootstrap-state.sh eu-west-1 my-project
```

Copy the printed bucket/table names into the `backend "s3"` block in `environments/dev/main.tf`.

### 2. Create your tfvars file

```bash
cp environments/dev/terraform.tfvars.example environments/dev/terraform.tfvars
# Edit terraform.tfvars — this file is gitignored (never commit real values)
```

### 3. Configure Jenkins

In **Jenkins → Manage Jenkins → Credentials**, add:

| Credential ID         | Type                         | Notes                           |
|-----------------------|------------------------------|---------------------------------|
| `aws-dev-credentials` | AWS credentials (key+secret) | IAM user or role with deploy perms |

The Jenkins agent node needs:
- `terraform` >= 1.7 on `PATH`
- `aws` CLI v2 on `PATH`
- Node label: `terraform`

### 4. Create Jenkins jobs

| Job name       | Jenkinsfile path             | Trigger                              |
|----------------|------------------------------|--------------------------------------|
| `infra-deploy` | `Jenkinsfile`                | Webhook / SCM poll on all branches   |
| `infra-drift`  | `.jenkins/Jenkinsfile.drift` | Cron — weekdays at ~06:00            |

Use a **Multibranch Pipeline** for `infra-deploy` so Jenkins auto-discovers branches and PRs.

### 5. Branch protection

In your Git host, protect `main`:
- Require at least 1 PR review before merge
- Require the `infra-deploy` plan stage to pass
- No direct pushes to `main`

---

## The GitOps workflow

```
1. Create a feature branch and write your Terraform change
   git checkout -b feat/add-rds-instance

2. Optional local checks
   terraform fmt -recursive
   terraform validate

3. Push and open a Pull Request
   → Jenkins: Checkout → Init → Validate → Fmt Check → Plan
   → plan-output.txt saved as build artifact
   → Team reviews the plan before approving

4. PR approved → merge to main
   → Jenkins runs the same stages, pauses at Approval Gate
   → Reviewer clicks "Apply to DEV" in Jenkins UI
   → terraform apply executes the saved plan

5. Infrastructure created / updated in AWS
```

---

## Modules

**`modules/vpc`** — VPC with DNS enabled, public + private subnets across AZs,
internet gateway, NAT gateways, and route tables for each tier.

**`modules/s3`** — App S3 bucket with versioning, AES-256 encryption, all public
access blocked, and a lifecycle rule to expire old versions after 30 days.

**`modules/iam`** — CI/CD IAM role scoped to the Terraform state bucket, DynamoDB
lock table, and EC2/VPC actions in the target region. Includes an EC2 instance
profile for attaching to the Jenkins agent.

---

## Drift detection

`infra-drift` runs `terraform plan` on a daily cron. Exit code `2` means drift was
detected — the build is marked UNSTABLE and a `drift-report.txt` artifact is saved.
Uncomment the `slackSend` block in `.jenkins/Jenkinsfile.drift` to get Slack alerts.

---

## Extending to staging / prod

```bash
cp -r environments/dev environments/staging
```

Update the backend `key` and variable defaults, run `bootstrap-state.sh` for the new
environment, and create a new Jenkins job (or add `when { branch 'staging' }` conditions
to the existing Jenkinsfile).

---

## Local development

```bash
cd environments/dev
cp terraform.tfvars.example terraform.tfvars   # fill in values
terraform init
terraform fmt -recursive
terraform validate
terraform plan -var-file=terraform.tfvars
# Never run apply locally — use the Jenkins pipeline
```

---

## Jenkins agent setup (quick reference)

```bash
# Install Terraform via tfenv
git clone https://github.com/tfutils/tfenv.git ~/.tfenv
export PATH="$HOME/.tfenv/bin:$PATH"
tfenv install 1.7.5 && tfenv use 1.7.5

# Install AWS CLI v2
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o awscliv2.zip
unzip awscliv2.zip && sudo ./aws/install
```
