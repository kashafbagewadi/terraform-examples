output "vpc_id" {
  value       = aws_vpc.this.id
  description = "VPC ID"
}

output "vpc_cidr_block" {
  value       = aws_vpc.this.cidr_block
  description = "IPv4 CIDR block of VPC"
}

output "azs" {
  value       = local.azs
  description = "AZ list used to place subnets"
}

output "default_security_group_id" {
  value       = aws_default_security_group.this.id
  description = "ID of VPC's default Security Group"
}

output "internet_gateway_id" {
  value       = aws_internet_gateway.this.id
  description = "ID of Internet Gateway"
}

output "public_subnet_ids" {
  value       = [for s in aws_subnet.public : s.id]
  description = "IDs of the public subnets, ordered by AZ name"
}

output "private_subnet_ids" {
  value       = [for s in aws_subnet.private : s.id]
  description = "IDs of the private subnets, ordered by AZ name"
}

output "public_route_table_id" {
  value       = aws_route_table.public.id
  description = "ID of the public route table"
}

output "private_route_table_ids" {
  value       = { for az, rt in aws_route_table.private : az => rt.id }
  description = "IDs of the private route tables, keyed by AZ name"
}

output "nat_gateway_ids" {
  value       = { for az, nat in aws_nat_gateway.this : az => nat.id }
  description = "IDs of the NAT Gateways, keyed by the AZ they are in"
}

output "nat_public_ips" {
  value       = { for az, eip in aws_eip.nat : az => eip.public_ip }
  description = "Public IPs of the NAT Gateways, keyed by AZ. Useful for allow-listing outbound traffic"
}

output "s3_gateway_endpoint_id" {
  value       = try(aws_vpc_endpoint.gateway["s3"].id, null)
  description = "ID of the S3 gateway endpoint, or null when it is not created"
}

output "dynamodb_gateway_endpoint_id" {
  value       = try(aws_vpc_endpoint.gateway["dynamodb"].id, null)
  description = "ID of the DynamoDB gateway endpoint, or null when it is not created"
}
