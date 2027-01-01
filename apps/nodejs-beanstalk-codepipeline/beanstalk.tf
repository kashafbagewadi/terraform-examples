data "aws_elastic_beanstalk_solution_stack" "node" {
  most_recent = true
  name_regex  = "^64bit Amazon Linux 2023 v[0-9.]+ running Node[.]js ${var.node_major_version}$"
}

resource "aws_elastic_beanstalk_application" "this" {
  name        = var.name
  description = "A simple web application."
  tags        = var.tags
}

resource "aws_elastic_beanstalk_environment" "this" {
  name                = "${var.name}-dev"
  application         = aws_elastic_beanstalk_application.this.name
  solution_stack_name = data.aws_elastic_beanstalk_solution_stack.node.name
  setting {
    name      = "EnvironmentType"
    namespace = "aws:elasticbeanstalk:environment"
    value     = "SingleInstance"
  }
  setting {
    name      = "ServiceRole"
    namespace = "aws:elasticbeanstalk:environment"
    value     = aws_iam_role.service_role.name
  }
  setting {
    name      = "IamInstanceProfile"
    namespace = "aws:autoscaling:launchconfiguration"
    value     = aws_iam_instance_profile.eb.name
  }
  setting {
    name      = "InstanceTypes"
    namespace = "aws:ec2:instances"
    value     = var.instance_type
  }
  setting {
    name      = "SystemType"
    namespace = "aws:elasticbeanstalk:healthreporting:system"
    value     = "enhanced"
  }
  depends_on = [aws_iam_role_policy_attachment.eb, aws_iam_role_policy_attachment.service_health]
  lifecycle {
    ignore_changes = [version_label]
  }
  tags = var.tags
}