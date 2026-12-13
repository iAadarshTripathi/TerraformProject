# CloudNova – Centralized Logging, Monitoring & Alerting (UC09)

**Course:** DevOps Engineering (IT317E) – Course Outcome CO5  
**College:** KIET Group of Institutions  
**Team:** CloudNova  
**Cloud & IaC:** AWS (`ap-south-1` Mumbai) & Terraform

---

## 1. Project Introduction

CloudNova implements an end-to-end, Infrastructure-as-Code (IaC) centralized observability platform on Amazon Web Services (AWS). It monitors both **infrastructure health** (CPU, memory, and disk utilization on EC2) and **application health** (structured JSON logs, HTTP 5xx errors, and request latency from a Python Flask service), visualizes all metrics on a unified CloudWatch dashboard, and automatically dispatches email alerts to the operations team through Amazon SNS.

---

## 2. Problem Statement

Without centralized observability, operations teams often discover application outages or resource exhaustion only after end users complain. Logs remain scattered on individual servers, failures go unnoticed, and root-cause analysis becomes slow and reactive. This project replaces reactive troubleshooting with automated log aggregation, real-time metric extraction, threshold-based alarms, and instant notifications.

---

## 3. Project Objectives

- Collect application and Linux system logs centrally using **Amazon CloudWatch Agent** and **CloudWatch Logs**.
- Extract actionable application metrics (**HTTP 5xx errors** and **request latency**) from structured JSON logs using **CloudWatch Metric Filters**.
- Monitor EC2 compute metrics (**CPU**, **Memory**, **Disk**) alongside application metrics on a single **CloudWatch Dashboard**.
- Trigger automated **CloudWatch Alarms** and notify the operations team via **Amazon SNS** email alerts.
- Provision and manage 100% of the AWS infrastructure reproducibly using **Terraform** with least-privilege **IAM** and restricted network access.

---

## 4. Real-World Use Case

In production microservices and web backends, an API server may start throwing HTTP 500 errors (for example due to a failed database connection) or experience CPU/memory saturation during traffic spikes. Automated observability detects these anomalies within minutes, alerts on-call engineers before customers are widely impacted, and preserves searchable JSON logs in CloudWatch Logs for rapid root-cause investigation.

---

## 5. Architecture Diagram

```mermaid
flowchart TD
    User["User / Browser Request (HTTP :80)"] --> SG["AWS Security Group (HTTP :80, SSH :22 EC2 Instance Connect Only)"]
    SG --> EC2["EC2 Instance (Amazon Linux 2023, Default VPC)"]
    EC2 --> Nginx["Nginx Reverse Proxy (:80)"]
    Nginx --> Flask["Python Flask App + Gunicorn (127.0.0.1:5000)"]
    Flask -->|Structured JSON Logs| AppLog["/var/log/cloudnova/app.log"]
    EC2 -->|OS & Nginx Logs| SysLog["/var/log/messages & /var/log/nginx/error.log"]
    AppLog --> CWAgent["Amazon CloudWatch Agent (IAM Instance Profile)"]
    SysLog --> CWAgent
    EC2 -->|CPU, Memory, Disk Metrics| CWAgent
    CWAgent -->|Log Streams| CWLogs["CloudWatch Logs (/cloudnova/app & /cloudnova/system)"]
    CWAgent -->|System Metrics| CWMetrics["CloudWatch Metrics (CloudNova/System & CloudNova/Application)"]
    CWLogs -->|Metric Filters: HTTP 5xx & Latency| CWMetrics
    CWMetrics --> Dashboard["CloudWatch Dashboard (CloudNova-Observability-Dashboard)"]
    CWMetrics --> Alarms["CloudWatch Alarms (CPU, Memory, HTTP 5xx, Latency)"]
    Alarms -->|ALARM / OK State Change| SNS["Amazon SNS Topic (cloudnova-alerts)"]
    SNS -->|Email Notification| Ops["Operations Team Inbox"]
```

---

## 6. Technology Stack

- **Cloud Provider:** AWS (`ap-south-1`)
- **Infrastructure as Code:** Terraform (`>= 1.5.0`, AWS Provider `~> 5.0`)
- **Compute & Reverse Proxy:** Amazon EC2 (`t3.micro`, Amazon Linux 2023), Nginx, systemd
- **Sample Application:** Python 3, Flask, Gunicorn
- **Observability & Alerting:** Amazon CloudWatch Agent, CloudWatch Logs, Metric Filters, CloudWatch Metrics, CloudWatch Alarms, CloudWatch Dashboard, Amazon SNS
- **Security:** AWS IAM Role & Instance Profile (least-privilege), Security Groups, IMDSv2, Encrypted EBS
- **Version Control & CI Validation:** Git, GitHub, GitHub Actions (`terraform fmt`, `init`, `validate`)

---

## 7. AWS Services and Their Responsibilities

| Service | Responsibility |
| :--- | :--- |
| **Amazon EC2** | Hosts the Python Flask application behind Nginx and runs CloudWatch Agent |
| **AWS IAM** | Grants the EC2 instance scoped, temporary credentials to push logs and metrics without hardcoded keys |
| **Amazon CloudWatch Agent** | Tails application/system logs and collects OS-level CPU, memory, and disk utilization |
| **CloudWatch Logs** | Centrally stores `/cloudnova/app` and `/cloudnova/system` logs with 7-day retention |
| **CloudWatch Metric Filters** | Parses JSON logs to generate `HTTP5xxErrorCount` and `RequestLatencyMs` metrics |
| **CloudWatch Metrics** | Stores time-series infrastructure (`CloudNova/System`) and application (`CloudNova/Application`) metrics |
| **CloudWatch Dashboard** | Visualizes CPU, memory, disk, HTTP 5xx errors, latency, and alarm states in one console view |
| **CloudWatch Alarms** | Evaluates metric thresholds and transitions between `OK` and `ALARM` states |
| **Amazon SNS** | Publishes alarm notifications to subscribed operations team email addresses |

---

## 8. Terraform Folder Structure

```text
.
├── main.tf                         # Data sources (caller identity, default VPC/subnets, AL2023 AMI)
├── provider.tf                     # AWS provider & default tags (Project=CloudNova, ManagedBy=Terraform)
├── versions.tf                     # Terraform and AWS provider version constraints
├── variables.tf                    # Input variables (region, instance type, SSH IP, email, thresholds)
├── terraform.tfvars.example        # Sample variable configuration template
├── outputs.tf                      # Useful outputs (public IP, URLs, dashboard URL, SNS ARN)
├── iam.tf                          # Least-privilege EC2 IAM role, policy, and instance profile
├── ec2.tf                          # Security group, optional key pair, and EC2 instance
├── cloudwatch.tf                   # Log groups, metric filters, and 4 CloudWatch alarms
├── sns.tf                          # SNS topic (cloudnova-alerts) and email subscription
├── dashboard.tf                    # CloudWatch dashboard (CloudNova-Observability-Dashboard)
├── scripts/
│   └── user_data.sh                # EC2 bootstrap script (Flask, Gunicorn, Nginx, rsyslog, CWAgent)
├── app/
│   ├── app.py                      # Flask sample app (/, /health, /error, /slow) with JSON logging
│   └── requirements.txt            # Flask and Gunicorn dependencies
├── config/
│   └── cloudwatch-agent.json       # CloudWatch Agent log and metric collection configuration
├── .github/
│   └── workflows/
│       └── terraform-check.yml     # CI workflow for terraform fmt, init, and validate
├── .gitignore                      # Excludes tfstate, tfvars, keys, and local artifacts
├── README.md                       # Complete project documentation
└── VIVA.md                         # 25 B.Tech Viva Questions and Answers
```

---

## 9. Prerequisites

1. **AWS Account** with an IAM user or SSO role having permissions to manage EC2, IAM, CloudWatch, and SNS.
2. **AWS CLI v2** installed and configured locally.
3. **Terraform (`>= 1.5.0`)** installed locally.
4. **Git** installed locally.
5. An active **email address** to confirm the SNS alert subscription.

---

## 10. AWS Authentication Setup

Never use root credentials or hardcode access keys in code. Configure AWS CLI authentication locally:

```powershell
aws configure
# Enter IAM Access Key ID, Secret Access Key, region: ap-south-1, output: json
```

Verify authentication before running Terraform:

```powershell
aws sts get-caller-identity
aws configure get region
```

---

## 11. Configuration Instructions

1. Copy the example variables file:

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars
```

2. Edit `terraform.tfvars` (excluded from Git via `.gitignore`) with your details:

```hcl
aws_region                = "ap-south-1"
project_name              = "CloudNova"
instance_type             = "t3.micro"
ec2_instance_connect_cidr = "13.233.177.0/29"
ssh_allowed_ip            = ""
ssh_public_key            = ""
notification_email        = "your-email@example.com"
log_retention_days        = 7
```

SSH port `22` is restricted by default to AWS's official `EC2_INSTANCE_CONNECT` IP range for `ap-south-1` (`13.233.177.0/29`) so it remains closed to the public internet even when your home/mobile IP changes. Leave `ssh_allowed_ip = ""` unless you explicitly want direct SSH from a static IP.

---

## 12. Terraform Deployment Steps

```powershell
terraform fmt -recursive
terraform init
terraform validate
terraform plan
```

Review the plan output carefully, then apply:

```powershell
terraform apply
```

### Confirm SNS Email Subscription (Mandatory)

Immediately after `terraform apply`, AWS sends a confirmation email from **AWS Notifications** to the address configured in `notification_email`. Open that email and click **Confirm subscription** before testing alarms. Without confirmation, SNS status remains `PendingConfirmation` and alert emails will not be delivered.

---

## 13. Application Access Instructions

Retrieve the deployed endpoints from Terraform outputs:

```powershell
terraform output
```

- **Homepage (`/`):** `http://<ec2_public_ip>/`
- **Health Check (`/health`):** `http://<ec2_public_ip>/health` (returns HTTP `200`)
- **Simulated Failure (`/error`):** `http://<ec2_public_ip>/error` (returns HTTP `500`)
- **Simulated Slow Response (`/slow`):** `http://<ec2_public_ip>/slow?ms=800` (returns HTTP `200` after delay)

---

## 14. CloudWatch Dashboard Access

Open the URL printed by `terraform output dashboard_url`, or navigate in the AWS Console to:

**CloudWatch → Dashboards → `CloudNova-Observability-Dashboard`** (`ap-south-1`)

The dashboard displays six real-time widgets:
1. **EC2 CPU Utilization (%)** (`CloudNova/System` `cpu_usage_active` & `AWS/EC2` `CPUUtilization`)
2. **EC2 Memory Utilization (%)** (`mem_used_percent`)
3. **EC2 Root Disk Utilization (%)** (`disk_used_percent`)
4. **Application HTTP 5xx Error Count** (`HTTP5xxErrorCount`)
5. **Application Request Latency (ms)** (`RequestLatencyMs` Average & Maximum)
6. **CloudWatch Alarms Status** (Live status of all 4 alarms)

---

## 15. Failure Simulation Instructions

### Scenario 1: Application Failure (HTTP 500 Errors)

1. Open `http://<ec2_public_ip>/error` in your browser or trigger 5 requests from PowerShell:

```powershell
1..5 | ForEach-Object {
  try { Invoke-WebRequest -Uri "http://<ec2_public_ip>/error" -UseBasicParsing } catch { $_.Exception.Response.StatusCode.Value__ }
}
```

2. Open **CloudWatch → Log groups → `/cloudnova/app`** and inspect the JSON log entries showing `"status_code": 500` and `"level": "ERROR"`.
3. Within 1–2 minutes, verify `HTTP5xxErrorCount` increases on the dashboard and **`CloudNova-HTTP-5xx-Errors`** transitions to `ALARM`.
4. Confirm you receive the alert email from SNS topic **`cloudnova-alerts`**.
5. **Operations Investigation Workflow:** An engineer reads the email → opens `CloudNova-Observability-Dashboard` → checks the `HTTP 5xx Error Count` spike → jumps to `/cloudnova/app` logs filtered by `{ $.status_code >= 500 }` → identifies the failing path (`/error`) and exception message.

### Scenario 2: High CPU Utilization (Controlled Stress Test)

Connect to the EC2 instance via **AWS Console → EC2 → Instances → `cloudnova-app-server` → Connect → EC2 Instance Connect** (user: `ec2-user`) and run a bounded **180-second** CPU stress test:

```bash
# Option A: Using stress-ng (installed by user_data if available)
stress-ng --cpu 2 --timeout 180s --metrics-brief

# Option B: Built-in Python fallback (auto-terminates after 180 seconds)
python3 -c "
import multiprocessing, time
def burn(end):
    while time.time() < end:
        _ = 12345 * 67890
end = time.time() + 180
procs = [multiprocessing.Process(target=burn, args=(end,)) for _ in range(multiprocessing.cpu_count())]
[p.start() for p in procs]
[p.join() for p in procs]
"
```

Observe `cpu_usage_active` crossing `70%` on the dashboard, **`CloudNova-High-CPU-Utilization`** transitioning to `ALARM` after 2 consecutive 1-minute periods, and SNS delivering the alert email.

### Scenario 3: Recovery Verification

1. Stop hitting `/error` (send normal requests to `/health`) and allow the 180-second CPU stress test to finish.
2. Wait 2–3 minutes as `HTTP5xxErrorCount` drops to `0` (via metric filter `default_value = 0`) and CPU returns below `70%`.
3. Verify both alarms transition back from `ALARM` to `OK`, and check your inbox for the SNS `OK` recovery notifications (`ok_actions`).

---

## 16. Alert Verification

Verify alarm states and SNS subscription status via AWS CLI:

```powershell
aws cloudwatch describe-alarms --alarm-name-prefix "CloudNova-" --query "MetricAlarms[].{Name:AlarmName,State:StateValue,Reason:StateReason}" --output table
aws sns list-subscriptions-by-topic --topic-arn $(terraform output -raw sns_topic_arn)
```

---

## 17. Security Considerations

- **No Static AWS Keys:** EC2 authenticates to CloudWatch exclusively via an IAM Instance Profile (`cloudnova-ec2-observability-role`).
- **Least-Privilege IAM:** Log writes are scoped to `log-group:/cloudnova/*` and custom metrics are restricted via condition `cloudwatch:namespace = CloudNova/System`.
- **SSH Closed to Public Internet:** Port `22` is restricted to AWS's `EC2_INSTANCE_CONNECT` CIDR (`13.233.177.0/29` in `ap-south-1`), eliminating open `0.0.0.0/0` SSH exposure and avoiding hardcoded dynamic IPs.
- **IMDSv2 Enforced:** `http_tokens = "required"` protects instance metadata from SSRF attacks.
- **Encrypted Storage:** Root EBS volume has `encrypted = true`.
- **Git Hygiene:** `.gitignore` excludes `terraform.tfvars`, `*.tfstate`, and private keys.

---

## 18. Cost Estimation (`ap-south-1` Mumbai)

| Resource | Pricing Basis | Estimated Demo Cost (2–3 Days) |
| :--- | :--- | :--- |
| **EC2 (`t3.micro`)** | ~\$0.0112/hr (~750 hrs/mo Free Tier if eligible) | \$0.00 – \$0.80 |
| **EBS (`8 GB gp3`)** | ~\$0.091/GB-month | ~\$0.07 |
| **CloudWatch Custom Metrics (~6 metrics)** | \$0.30/metric/month (after any Free Tier) | ~\$0.15 – \$0.20 |
| **CloudWatch Logs (7-day retention)** | \$0.50/GB ingested (minimal KB/MB in demo) | < \$0.05 |
| **CloudWatch Alarms (4) & Dashboard (1)** | First 10 alarms & 3 dashboards typically Free Tier | \$0.00 – \$0.05 |
| **SNS Email Notifications** | First 1,000 emails/month free | \$0.00 |

- **Resources that incur ongoing hourly/monthly charges if left running:** EC2 instance, EBS volume, and CloudWatch custom metrics.
- **Total estimated cost for demonstration:** Under **\$1–\$2 USD**, dropping to **\$0** immediately after cleanup.

---

## 19. Resource Cleanup

When your evaluation and screenshots are complete, destroy all AWS resources created by Terraform to stop all ongoing charges:

```powershell
terraform destroy
```

Type `yes` when prompted, then confirm in the AWS Console that the EC2 instance is terminated and CloudWatch resources are removed.
