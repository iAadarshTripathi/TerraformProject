data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "ec2_role" {
  name               = "cloudnova-ec2-observability-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json

  tags = {
    Name = "cloudnova-ec2-observability-role"
  }
}

data "aws_iam_policy_document" "cloudwatch_agent" {
  statement {
    sid    = "CloudWatchLogsWriteScoped"
    effect = "Allow"

    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]

    resources = [
      "arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:log-group:/cloudnova/*",
      "arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:log-group:/cloudnova/*:log-stream:*"
    ]
  }

  statement {
    sid    = "CloudWatchMetricsScopedNamespace"
    effect = "Allow"

    actions = [
      "cloudwatch:PutMetricData"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "cloudwatch:namespace"
      values   = ["CloudNova/System"]
    }
  }

  statement {
    sid    = "EC2MetadataReadForAgent"
    effect = "Allow"

    actions = [
      "ec2:DescribeTags",
      "ec2:DescribeVolumes"
    ]

    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "cloudwatch_agent" {
  name   = "cloudnova-cw-agent-least-privilege"
  role   = aws_iam_role.ec2_role.id
  policy = data.aws_iam_policy_document.cloudwatch_agent.json
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "cloudnova-ec2-instance-profile"
  role = aws_iam_role.ec2_role.name

  tags = {
    Name = "cloudnova-ec2-instance-profile"
  }
}
