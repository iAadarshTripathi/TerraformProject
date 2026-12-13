resource "aws_cloudwatch_log_group" "app" {
  name              = "/cloudnova/app"
  retention_in_days = var.log_retention_days

  tags = {
    Name = "cloudnova-app-logs"
  }
}

resource "aws_cloudwatch_log_group" "system" {
  name              = "/cloudnova/system"
  retention_in_days = var.log_retention_days

  tags = {
    Name = "cloudnova-system-logs"
  }
}

resource "aws_cloudwatch_log_metric_filter" "http_5xx" {
  name           = "cloudnova-http-5xx-filter"
  pattern        = "{ $.status_code >= 500 && $.status_code < 600 }"
  log_group_name = aws_cloudwatch_log_group.app.name

  metric_transformation {
    name          = "HTTP5xxErrorCount"
    namespace     = "CloudNova/Application"
    value         = "1"
    default_value = "0"
    unit          = "Count"
  }
}

resource "aws_cloudwatch_log_metric_filter" "request_latency" {
  name           = "cloudnova-request-latency-filter"
  pattern        = "{ $.latency_ms = * }"
  log_group_name = aws_cloudwatch_log_group.app.name

  metric_transformation {
    name      = "RequestLatencyMs"
    namespace = "CloudNova/Application"
    value     = "$.latency_ms"
    unit      = "Milliseconds"
  }
}

resource "aws_cloudwatch_metric_alarm" "high_cpu" {
  alarm_name          = "CloudNova-High-CPU-Utilization"
  alarm_description   = "Triggers when EC2 CPU utilization exceeds threshold"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "cpu_usage_active"
  namespace           = "CloudNova/System"
  period              = 60
  statistic           = "Average"
  threshold           = var.cpu_alarm_threshold
  treat_missing_data  = "missing"

  dimensions = {
    InstanceId = aws_instance.app.id
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "high_memory" {
  alarm_name          = "CloudNova-High-Memory-Utilization"
  alarm_description   = "Triggers when EC2 memory utilization exceeds threshold"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "mem_used_percent"
  namespace           = "CloudNova/System"
  period              = 60
  statistic           = "Average"
  threshold           = var.memory_alarm_threshold
  treat_missing_data  = "missing"

  dimensions = {
    InstanceId = aws_instance.app.id
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "http_5xx_errors" {
  alarm_name          = "CloudNova-HTTP-5xx-Errors"
  alarm_description   = "Triggers when Flask application logs HTTP 5xx errors"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = aws_cloudwatch_log_metric_filter.http_5xx.metric_transformation[0].name
  namespace           = aws_cloudwatch_log_metric_filter.http_5xx.metric_transformation[0].namespace
  period              = 60
  statistic           = "Sum"
  threshold           = var.http_5xx_alarm_threshold
  treat_missing_data  = "notBreaching"

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "high_latency" {
  alarm_name          = "CloudNova-High-Application-Latency"
  alarm_description   = "Triggers when average Flask request latency exceeds threshold"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = aws_cloudwatch_log_metric_filter.request_latency.metric_transformation[0].name
  namespace           = aws_cloudwatch_log_metric_filter.request_latency.metric_transformation[0].namespace
  period              = 60
  statistic           = "Average"
  threshold           = var.latency_alarm_threshold_ms
  treat_missing_data  = "notBreaching"

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}
