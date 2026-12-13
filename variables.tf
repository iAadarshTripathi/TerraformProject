variable "aws_region" {
  description = "AWS region where CloudNova infrastructure will be provisioned"
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Project identifier applied to resource names and tags"
  type        = string
  default     = "CloudNova"
}

variable "instance_type" {
  description = "EC2 instance type for hosting the sample Flask application"
  type        = string
  default     = "t3.micro"
}

variable "ec2_instance_connect_cidr" {
  description = "Official AWS EC2 Instance Connect service CIDR for the target region (ap-south-1)"
  type        = string
  default     = "13.233.177.0/29"
}

variable "ssh_allowed_ip" {
  description = "Optional administrator public IP CIDR for direct SSH (e.g. 203.0.113.10/32); leave empty to allow only EC2 Instance Connect"
  type        = string
  default     = ""
}

variable "ssh_public_key" {
  description = "Optional SSH public key material for EC2 key pair creation; leave empty to use EC2 Instance Connect"
  type        = string
  default     = ""
}

variable "notification_email" {
  description = "Operations team email address for SNS CloudWatch alert notifications"
  type        = string
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention period in days to control storage costs"
  type        = number
  default     = 7
}

variable "cpu_alarm_threshold" {
  description = "CPU utilization percentage threshold to trigger the high CPU alarm"
  type        = number
  default     = 70
}

variable "memory_alarm_threshold" {
  description = "Memory utilization percentage threshold to trigger the high memory alarm"
  type        = number
  default     = 75
}

variable "http_5xx_alarm_threshold" {
  description = "Minimum HTTP 5xx error count per minute to trigger the application error alarm"
  type        = number
  default     = 3
}

variable "latency_alarm_threshold_ms" {
  description = "Average request latency threshold in milliseconds to trigger the latency alarm"
  type        = number
  default     = 500
}
