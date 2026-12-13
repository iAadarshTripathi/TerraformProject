resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "CloudNova-Observability-Dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 8
        height = 6
        properties = {
          title   = "EC2 CPU Utilization (%)"
          region  = var.aws_region
          stat    = "Average"
          period  = 60
          view    = "timeSeries"
          stacked = false
          yAxis = {
            left = {
              min = 0
              max = 100
            }
          }
          metrics = [
            ["CloudNova/System", "cpu_usage_active", "InstanceId", aws_instance.app.id, { label = "CWAgent CPU Active (%)" }],
            ["AWS/EC2", "CPUUtilization", "InstanceId", aws_instance.app.id, { period = 300, label = "AWS/EC2 CPU (%)" }]
          ]
        }
      },
      {
        type   = "metric"
        x      = 8
        y      = 0
        width  = 8
        height = 6
        properties = {
          title   = "EC2 Memory Utilization (%)"
          region  = var.aws_region
          stat    = "Average"
          period  = 60
          view    = "timeSeries"
          stacked = false
          yAxis = {
            left = {
              min = 0
              max = 100
            }
          }
          metrics = [
            ["CloudNova/System", "mem_used_percent", "InstanceId", aws_instance.app.id, { label = "Memory Used (%)" }]
          ]
        }
      },
      {
        type   = "metric"
        x      = 16
        y      = 0
        width  = 8
        height = 6
        properties = {
          title   = "EC2 Root Disk Utilization (%)"
          region  = var.aws_region
          stat    = "Average"
          period  = 60
          view    = "timeSeries"
          stacked = false
          yAxis = {
            left = {
              min = 0
              max = 100
            }
          }
          metrics = [
            ["CloudNova/System", "disk_used_percent", "InstanceId", aws_instance.app.id, { label = "Disk Used (%)" }]
          ]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6
        properties = {
          title   = "Application HTTP 5xx Error Count"
          region  = var.aws_region
          stat    = "Sum"
          period  = 60
          view    = "timeSeries"
          stacked = false
          yAxis = {
            left = {
              min = 0
            }
          }
          metrics = [
            ["CloudNova/Application", "HTTP5xxErrorCount", { label = "HTTP 5xx Errors (Sum/min)", color = "#d62728" }]
          ]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 6
        width  = 12
        height = 6
        properties = {
          title   = "Application Request Latency (ms)"
          region  = var.aws_region
          period  = 60
          view    = "timeSeries"
          stacked = false
          yAxis = {
            left = {
              min = 0
            }
          }
          metrics = [
            ["CloudNova/Application", "RequestLatencyMs", { stat = "Average", label = "Avg Latency (ms)" }],
            ["CloudNova/Application", "RequestLatencyMs", { stat = "Maximum", label = "Max Latency (ms)" }]
          ]
        }
      },
      {
        type   = "alarm"
        x      = 0
        y      = 12
        width  = 24
        height = 4
        properties = {
          title = "CloudWatch Alarms Status"
          alarms = [
            aws_cloudwatch_metric_alarm.high_cpu.arn,
            aws_cloudwatch_metric_alarm.high_memory.arn,
            aws_cloudwatch_metric_alarm.http_5xx_errors.arn,
            aws_cloudwatch_metric_alarm.high_latency.arn
          ]
        }
      }
    ]
  })
}
