# CloudNova – Viva Questions & Answers (DevOps Engineering IT317E)

---

### 1. What problem does the CloudNova project solve?
In many basic deployments, operations teams only learn about outages when end users report failures. CloudNova solves this by implementing centralized logging, real-time infrastructure and application monitoring, automated threshold-based alarming, and instant email notifications so issues are detected proactively.

---

### 2. Why did you choose Amazon CloudWatch instead of ELK or Prometheus + Grafana?
The project scope (UC09) specifically focuses on native AWS observability. CloudWatch integrates natively with EC2, IAM, and SNS without requiring extra servers, databases, or cluster maintenance (like Elasticsearch or Prometheus nodes), making it simpler, more reliable, and far more cost-effective for a single-EC2 academic deployment.

---

### 3. Walk through the end-to-end data flow of your architecture.
1. A user sends an HTTP request to the EC2 instance on port `80`.
2. **Nginx** proxies the request to the **Python Flask** application running under **Gunicorn** on port `5000`.
3. Flask processes the request and writes a structured single-line **JSON log** (with timestamp, path, status code, latency, and level) to `/var/log/cloudnova/app.log`.
4. **Amazon CloudWatch Agent** tails the log file and collects OS CPU, memory, and disk metrics, shipping them to AWS using the EC2 **IAM Role**.
5. **CloudWatch Logs** stores the logs in `/cloudnova/app` and `/cloudnova/system`.
6. **Metric Filters** parse the JSON logs to create custom metrics (`HTTP5xxErrorCount` and `RequestLatencyMs`).
7. **CloudWatch Dashboard** visualizes all metrics, and **CloudWatch Alarms** monitor thresholds.
8. When a threshold is breached, the alarm publishes to **Amazon SNS (`cloudnova-alerts`)**, which sends an **email** to the operations team.

---

### 4. What is the difference between CloudWatch Logs and CloudWatch Metrics?
- **CloudWatch Logs** stores raw or structured event records (text/JSON log lines) for searching, auditing, and root-cause debugging.
- **CloudWatch Metrics** stores numeric time-series data points (like CPU `%`, error counts, or average latency in milliseconds) used for graphing on dashboards and evaluating alarms.

---

### 5. Why does the Flask application emit JSON-formatted logs instead of plain text?
Plain-text logs require complex regular expressions to parse. JSON logs have well-defined key-value pairs (`status_code`, `latency_ms`, `level`, `path`), allowing CloudWatch Metric Filters to use clean, reliable JSON filter syntax like `{ $.status_code >= 500 && $.status_code < 600 }` and extract numeric values directly with `$.latency_ms`.

---

### 6. Why is CloudWatch Agent needed on EC2 if AWS already monitors EC2 CPU?
By default, AWS hypervisor-level EC2 monitoring (`AWS/EC2`) only tracks CPU, disk I/O, and network packets—it **cannot** see inside the operating system to read **RAM (memory) utilization**, **filesystem disk space (`disk_used_percent`)**, or **application log files**. Installing the CloudWatch Agent inside the OS gives us visibility into memory, disk space, and custom log files.

---

### 7. How does the CloudWatch Agent authenticate to AWS without access keys stored on the EC2 instance?
The EC2 instance uses an **IAM Role** (`cloudnova-ec2-observability-role`) attached via an **IAM Instance Profile**. The CloudWatch Agent automatically retrieves short-lived, automatically rotated temporary security credentials from the EC2 Instance Metadata Service (**IMDSv2**), eliminating hardcoded credentials.

---

### 8. What is IMDSv2, and why did you enforce it in Terraform?
IMDSv2 (Instance Metadata Service Version 2) requires session-oriented `PUT` requests with a token (`http_tokens = "required"`) before reading instance metadata or IAM credentials. This protects the EC2 instance against Server-Side Request Forgery (SSRF) vulnerabilities.

---

### 9. Explain the least-privilege IAM permissions you configured for EC2.
Instead of attaching `AdministratorAccess`, our custom policy (`cloudnova-cw-agent-least-privilege`) grants only:
- `logs:CreateLogGroup`, `logs:CreateLogStream`, `logs:PutLogEvents`, `logs:DescribeLogStreams` scoped specifically to `log-group:/cloudnova/*`.
- `cloudwatch:PutMetricData` restricted by an IAM condition (`cloudwatch:namespace = "CloudNova/System"`).
- Read-only `ec2:DescribeTags` and `ec2:DescribeVolumes` for agent metadata.

---

### 10. How do CloudWatch Metric Filters work in this project?
A metric filter continuously scans incoming log events in `/cloudnova/app` as they arrive:
- **HTTP 5xx filter:** Matches `{ $.status_code >= 500 && $.status_code < 600 }` and increments `HTTP5xxErrorCount` by `1` (with `default_value = 0` when no 5xx errors occur).
- **Latency filter:** Matches `{ $.latency_ms = * }` and publishes the numeric `$.latency_ms` field into `RequestLatencyMs`.

---

### 11. Why did you set `default_value = "0"` on the HTTP 5xx metric filter, but NOT on the latency metric filter?
For an error count, periods with no errors genuinely represent `0` errors—emitting `0` ensures the `CloudNova-HTTP-5xx-Errors` alarm recovers cleanly from `ALARM` back to `OK`. For latency, emitting `0 ms` during idle periods with zero requests would falsely pull down the average latency; instead, the latency alarm uses `treat_missing_data = "notBreaching"`.

---

### 12. What are the three states of a CloudWatch Alarm?
1. **`OK`**: The metric is within the defined threshold.
2. **`ALARM`**: The metric has breached the threshold for the configured number of evaluation periods.
3. **`INSUFFICIENT_DATA`**: Not enough data points are available yet (for example, right after provisioning) to determine the state.

---

### 13. Why do you configure both `alarm_actions` and `ok_actions` on the alarms?
`alarm_actions` notifies the operations team immediately when an incident begins (`ALARM`), while `ok_actions` sends a follow-up SNS notification once the issue is resolved and the alarm returns to `OK`. This confirms recovery automatically.

---

### 14. What is Amazon SNS, and why is email confirmation required?
Amazon SNS (Simple Notification Service) is a fully managed pub/sub messaging service. Our alarms publish alert messages to the `cloudnova-alerts` topic, which fans them out to subscribed endpoints. AWS requires recipients to click a **Confirm subscription** link in an initial email to prevent spam and unauthorized email bombing.

---

### 15. Why did you use Nginx in front of Flask/Gunicorn?
Flask's built-in development server (`app.run()`) is single-threaded and not recommended for production. Running Flask with **Gunicorn** (2 worker processes) on `127.0.0.1:5000` behind **Nginx** on port `80` provides a standard, production-like reverse-proxy architecture and allows users to access the app cleanly without specifying `:5000`.

---

### 16. How is the application installed and started automatically when EC2 launches?
Using EC2 **`user_data`** (`scripts/user_data.sh`), injected by Terraform via `templatefile()` and base64-encoded payloads. On first boot, `cloud-init` updates packages, installs Python, Nginx, `rsyslog`, and `amazon-cloudwatch-agent`, creates a Python virtual environment, writes `cloudnova.service` (`systemd`) and `nginx.conf`, and starts all services automatically.

---

### 17. Why did you install `rsyslog` on Amazon Linux 2023?
Amazon Linux 2023 uses `systemd-journald` by default and does not ship `/var/log/messages` unless `rsyslog` is installed. Installing and enabling `rsyslog` ensures traditional Linux system logs are written to `/var/log/messages` for CloudWatch Agent to forward to `/cloudnova/system`.

---

### 18. Why did you use local Terraform state instead of an S3 remote backend?
For a single-developer academic project, creating an S3 bucket and DynamoDB lock table adds extra setup and complexity without solving a team-concurrency problem. Local state (`terraform.tfstate`, excluded from Git via `.gitignore`) keeps the architecture minimal and focused on observability.

---

### 19. How does `terraform.tfvars` differ from `terraform.tfvars.example`?
`terraform.tfvars.example` is committed to Git as a safe template showing required variables without personal data. `terraform.tfvars` holds real values (like your personal IP CIDR and email address) and is listed in `.gitignore` so personal details never leak to GitHub.

---

### 20. What does your GitHub Actions workflow do, and why doesn't it run `terraform apply`?
The workflow (`.github/workflows/terraform-check.yml`) runs automatically on pushes and pull requests to check formatting (`terraform fmt -check -recursive`), initialize providers (`terraform init -backend=false`), and validate syntax (`terraform validate`). It deliberately avoids `terraform apply` or `destroy` so infrastructure changes and AWS costs remain strictly under manual control.

---

### 21. What security measures prevent unauthorized access to your EC2 instance?
1. The Security Group keeps port `22` (SSH) **closed to the public internet** and restricts SSH ingress strictly to AWS's `EC2_INSTANCE_CONNECT` service CIDR (`13.233.177.0/29` for `ap-south-1`), so browser-based AWS EC2 Instance Connect works securely even with a dynamic home IP.
2. Only port `80` (HTTP) is exposed publicly for the web application; Gunicorn (`5000`) listens only on `127.0.0.1`.
3. The root EBS volume is encrypted (`encrypted = true`).
4. IMDSv2 is enforced.

---

### 22. How did you keep AWS costs under control in this project?
1. Used a small `t3.micro` instance in the existing Default VPC (avoiding paid NAT Gateways and Application Load Balancers).
2. Configured **7-day log retention** on CloudWatch Log Groups so logs do not accumulate forever.
3. Created only the essential custom metrics and 4 standard-resolution alarms.
4. Tagged every resource via Terraform `default_tags` (`Project=CloudNova`, `ManagedBy=Terraform`) for cost tracking and cleanup via `terraform destroy`.

---

### 23. How do you verify that CloudWatch Agent is actively running on EC2?
You can SSH into the EC2 instance and run:
```bash
sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl -a status
```
It reports `"status": "running"`, `"configured": "configured"`, and you can also inspect `/opt/aws/amazon-cloudwatch-agent/logs/amazon-cloudwatch-agent.log` for any permission or delivery errors.

---

### 24. What happens during Scenario 1 when `/error` is called multiple times?
1. Flask catches the simulated `RuntimeError` in its exception handler and returns HTTP `500`.
2. It writes a JSON log line with `"level": "ERROR"` and `"status_code": 500` to `/var/log/cloudnova/app.log`.
3. CloudWatch Agent ships the log to `/cloudnova/app`.
4. The `cloudnova-http-5xx-filter` metric filter increments `HTTP5xxErrorCount`.
5. Once `Sum >= 3` within 1 minute, `CloudNova-HTTP-5xx-Errors` transitions to `ALARM` and triggers an SNS email notification.

---

### 25. If you wanted to scale this architecture for production, what would you add next?
For production workloads across multiple Availability Zones, we would place EC2 instances inside an **Auto Scaling Group** behind an **Application Load Balancer (ALB)** with **HTTPS (ACM TLS certificate)**, store Terraform state remotely in an **encrypted S3 bucket**, and route alerts to **Slack/PagerDuty** via AWS Chatbot or Lambda alongside SNS email.
