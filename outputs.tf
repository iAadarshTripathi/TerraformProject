output "instance_id" {
  description = "EC2 instance ID running the CloudNova application"
  value       = aws_instance.app.id
}

output "ec2_public_ip" {
  description = "Public IPv4 address of the CloudNova EC2 instance"
  value       = aws_instance.app.public_ip
}

output "application_url" {
  description = "HTTP URL to access the Flask sample application"
  value       = "http://${aws_instance.app.public_ip}"
}

output "health_check_url" {
  description = "HTTP URL for the application health check endpoint"
  value       = "http://${aws_instance.app.public_ip}/health"
}

output "error_simulation_url" {
  description = "HTTP URL to trigger simulated HTTP 500 errors"
  value       = "http://${aws_instance.app.public_ip}/error"
}

output "dashboard_name" {
  description = "Name of the CloudWatch observability dashboard"
  value       = aws_cloudwatch_dashboard.main.dashboard_name
}

output "dashboard_url" {
  description = "Direct AWS Console URL for the CloudWatch dashboard"
  value       = "https://${var.aws_region}.console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards/dashboard/${aws_cloudwatch_dashboard.main.dashboard_name}"
}

output "sns_topic_arn" {
  description = "ARN of the SNS topic used for alert email notifications"
  value       = aws_sns_topic.alerts.arn
}

output "log_groups" {
  description = "CloudWatch Log Groups receiving application and system logs"
  value = [
    aws_cloudwatch_log_group.app.name,
    aws_cloudwatch_log_group.system.name
  ]
}
