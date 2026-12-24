# Gateway endpoints for S3 and DynamoDB: private subnets reach these services over
# the AWS network instead of through a NAT Gateway or the internet. Gateway
# endpoints are free, and they remove this traffic from NAT data-processing
# charges. S3 and DynamoDB are the only services that offer gateway endpoints.

data "aws_region" "current" {}

locals {
  gateway_endpoint_toggles = {
    s3       = var.enable_s3_gateway_endpoint
    dynamodb = var.enable_dynamodb_gateway_endpoint
  }

  # Services to create an endpoint for. An endpoint is only useful if there are
  # private route tables to attach it to, so with no private subnets it is empty.
  gateway_endpoint_services = length(local.private_subnets) == 0 ? toset([]) : toset([
    for service, enabled in local.gateway_endpoint_toggles : service if enabled
  ])

  # One association per (service, private AZ), for example "s3/us-east-1a"
  gateway_endpoint_associations = {
    for pair in setproduct(local.gateway_endpoint_services, keys(local.private_subnets)) :
    "${pair[0]}/${pair[1]}" => { service = pair[0], az = pair[1] }
  }
}

resource "aws_vpc_endpoint" "gateway" {
  for_each = local.gateway_endpoint_services

  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.${each.key}"
  vpc_endpoint_type = "Gateway"

  tags = merge(var.tags, {
    Name = "${var.name}-${each.key}"
  })
}

# Attach endpoints with association resources (not the endpoint's inline
# route_table_ids argument) so the two styles are never mixed.
resource "aws_vpc_endpoint_route_table_association" "gateway_private" {
  for_each = local.gateway_endpoint_associations

  vpc_endpoint_id = aws_vpc_endpoint.gateway[each.value.service].id
  route_table_id  = aws_route_table.private[each.value.az].id
}
