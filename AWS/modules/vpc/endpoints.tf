# S3 gateway endpoint: private subnets reach S3 over the AWS network instead of
# through a NAT Gateway or the internet. Gateway endpoints are free, and they
# remove S3 traffic from NAT data-processing charges.

data "aws_region" "current" {}

locals {
  # An endpoint is only useful if there are private route tables to attach it to
  create_s3_endpoint = var.enable_s3_gateway_endpoint && length(local.private_subnets) > 0
}

resource "aws_vpc_endpoint" "s3" {
  count = local.create_s3_endpoint ? 1 : 0

  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
  vpc_endpoint_type = "Gateway"

  tags = merge(var.tags, {
    Name = "${var.name}-s3"
  })
}

# Attach the endpoint with association resources (not the endpoint's inline
# route_table_ids argument) so the two styles are never mixed.
resource "aws_vpc_endpoint_route_table_association" "s3_private" {
  for_each = local.create_s3_endpoint ? aws_route_table.private : {}

  vpc_endpoint_id = aws_vpc_endpoint.s3[0].id
  route_table_id  = each.value.id
}
