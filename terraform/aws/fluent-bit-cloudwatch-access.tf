// IAM roles for the fluent-bit in the support chart.
// One to ship Kubernetes Events to CloudWatch Logs,
// and another one to ship container logs to CloudWatch Logs

locals {
  eks_oidc_provider = replace(data.aws_eks_cluster.cluster.identity[0].oidc[0].issuer, "https://", "")
}

resource "aws_cloudwatch_log_group" "fluent_bit" {
  for_each = {
    for name, cfg in var.exporter : name => cfg
    if cfg.enabled
  }
  name = "2i2c/${var.cluster_name}/k8s-${each.key}"

  retention_in_days = 7
  tags = {
    Application = "fluent-bit-${each.key}"
  }
}

resource "aws_cloudwatch_log_stream" "stream" {
  for_each = {
    for name, cfg in var.exporter : name => cfg
    if cfg.enabled
  }
  name           = each.key
  log_group_name = aws_cloudwatch_log_group.fluent_bit[each.key].name
}

resource "aws_iam_role" "exporter_fluent_bit_cloudwatch" {
  for_each = {
    for name, cfg in var.exporter : name => cfg
    if cfg.enabled
  }

  name = each.value.aws_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow",
      Action = "sts:AssumeRoleWithWebIdentity",
      Principal = {
        Federated = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:oidc-provider/${local.eks_oidc_provider}"
      },

      Condition = {
        StringEquals = {
          "${local.eks_oidc_provider}:sub" = "system:serviceaccount:support:${each.value.sa_name}"
        }
      },
    }]
  })
}

resource "aws_iam_role_policy" "exporter_fluent_bit_cloudwatch" {
  for_each = {
    for name, cfg in var.exporter : name => cfg
    if cfg.enabled
  }

  name = "k8s_${each.key}_exporter_cloudwatch"
  role = aws_iam_role.exporter_fluent_bit_cloudwatch[each.key].name

  # These are the permissions fluent-bit's cloudwatch_logs output needs given
  # we let it create the group itself and set a retention policy on it.
  # ref: https://docs.fluentbit.io/manual/data-pipeline/outputs/cloudwatch
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow",
        Action = each.key == "events" ? [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:PutRetentionPolicy",
          "logs:DescribeLogStreams"
          ] : [
          "cloudwatch:PutMetricData",
          "ec2:DescribeVolumes",
          "ec2:DescribeTags",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams",
          "logs:DescribeLogGroups",
          "logs:CreateLogStream",
          "logs:CreateLogGroup",
          "logs:PutRetentionPolicy"
        ],

        Resource = [
          "arn:${data.aws_partition.current.partition}:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:${aws_cloudwatch_log_group.fluent_bit[each.key].name}",
          "arn:${data.aws_partition.current.partition}:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:${aws_cloudwatch_log_group.fluent_bit[each.key].name}:*",
        ],
      },
    ]
  })
}

resource "aws_iam_role_policies_exclusive" "exporter_fluent_bit_cloudwatch" {
  for_each     = var.exporter
  role_name    = aws_iam_role.exporter_fluent_bit_cloudwatch[each.key].name
  policy_names = [aws_iam_role_policy.exporter_fluent_bit_cloudwatch[each.key].name]
}

output "exporter_cloudwatch_k8s_sa_annotations" {
  value = { for e, _ in var.exporter : e => "eks.amazonaws.com/role-arn: ${aws_iam_role.exporter_fluent_bit_cloudwatch[e].arn}" }
}

moved {
  from = aws_iam_role.k8s_event_exporter_cloudwatch[0]
  to   = aws_iam_role.exporter_fluent_bit_cloudwatch["event"]
}

moved {
  from = aws_iam_role_policies_exclusive.k8s_event_exporter_cloudwatch[0]
  to   = aws_iam_role_policies_exclusive.exporter_fluent_bit_cloudwatch["event"]
}

moved {
  from = aws_iam_role_policy.k8s_event_exporter_cloudwatch[0]
  to   = aws_iam_role_policy.exporter_fluent_bit_cloudwatch["event"]
}
