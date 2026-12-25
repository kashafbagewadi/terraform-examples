data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  azs = length(var.azs) > 0 ? var.azs : data.aws_availability_zones.available.names

  # Subnet i goes into AZ i. range(min(...)) stops the map at the number of AZs,
  # so asking for too many subnets gives the friendly precondition error on
  # aws_vpc.this instead of an "Invalid index" error here.
  public_subnets = {
    for i in range(min(length(var.public_subnet_cidrs), length(local.azs))) :
    local.azs[i] => var.public_subnet_cidrs[i]
  }
  private_subnets = {
    for i in range(min(length(var.private_subnet_cidrs), length(local.azs))) :
    local.azs[i] => var.private_subnet_cidrs[i]
  }

  # AZs that get a NAT Gateway. Empty when there is nothing to put one in.
  nat_azs = length(local.public_subnets) == 0 || var.nat_gateway_mode == "none" ? [] : (
    var.nat_gateway_mode == "single" ? [keys(local.public_subnets)[0]] : keys(local.public_subnets)
  )

  # Overlap detection across ALL subnet CIDRs (public and private).
  # Two CIDR blocks overlap exactly when they have the same network address
  # after masking both with the shorter of the two prefix lengths.
  all_subnet_cidrs = concat(var.public_subnet_cidrs, var.private_subnet_cidrs)
  cidr_prefix      = { for c in toset(local.all_subnet_cidrs) : c => tonumber(split("/", c)[1]) }
  overlapping_subnet_pairs = flatten([
    for i, a in local.all_subnet_cidrs : [
      for j, b in local.all_subnet_cidrs : "${a} and ${b}"
      if i < j &&
      cidrhost("${cidrhost(a, 0)}/${min(local.cidr_prefix[a], local.cidr_prefix[b])}", 0) ==
      cidrhost("${cidrhost(b, 0)}/${min(local.cidr_prefix[a], local.cidr_prefix[b])}", 0)
    ]
  ])
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = merge(var.tags, {
    Name = var.name
  })

  # Cross-input checks. They live here (not in variable validation) because they
  # depend on the AZ list, which may come from a data source and is unknown
  # until plan time.
  lifecycle {
    precondition {
      condition     = length(local.overlapping_subnet_pairs) == 0
      error_message = "Subnet CIDRs must not overlap or repeat. Overlapping: ${join(", ", local.overlapping_subnet_pairs)}."
    }

    precondition {
      condition     = length(var.public_subnet_cidrs) <= length(local.azs) && length(var.private_subnet_cidrs) <= length(local.azs)
      error_message = "There are more subnet CIDRs than Availability Zones (${length(local.azs)}). Provide at most one public and one private subnet per AZ."
    }

    precondition {
      condition     = var.nat_gateway_mode == "none" || length(var.public_subnet_cidrs) > 0
      error_message = "nat_gateway_mode \"${var.nat_gateway_mode}\" needs at least one public subnet to host the NAT Gateway. Add public_subnet_cidrs or set nat_gateway_mode to \"none\"."
    }

    precondition {
      condition     = var.nat_gateway_mode != "per_az" || alltrue([for az in keys(local.private_subnets) : contains(keys(local.public_subnets), az)])
      error_message = "nat_gateway_mode \"per_az\" needs a public subnet in every AZ that has a private subnet. Add public subnets or use \"single\"."
    }
  }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.this.id
  for_each                = local.public_subnets
  availability_zone       = each.key
  cidr_block              = each.value
  map_public_ip_on_launch = true
  tags = merge(var.tags, var.public_subnet_tags, {
    Name = "${var.name}-public-${each.key}",
    Tier = "public"
  })
}

resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.this.id
  for_each          = local.private_subnets
  availability_zone = each.key
  cidr_block        = each.value
  tags = merge(var.tags, var.private_subnet_tags, {
    Name = "${var.name}-private-${each.key}",
    Tier = "private"
  })
}

resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id
  tags = merge(var.tags, {
    Name = "${var.name}-default"
  })
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags = merge(var.tags, {
    Name = "${var.name}-igw"
  })
}

resource "aws_nat_gateway" "this" {
  for_each      = toset(local.nat_azs)
  subnet_id     = aws_subnet.public[each.key].id
  allocation_id = aws_eip.nat[each.key].id
  depends_on    = [aws_internet_gateway.this]
  tags = merge(var.tags, {
    Name = "${var.name}-nat-${each.key}"
  })
}

resource "aws_eip" "nat" {
  domain     = "vpc"
  depends_on = [aws_internet_gateway.this]
  for_each   = toset(local.nat_azs)
  tags = merge(var.tags, {
    Name = "${var.name}-eip-${each.key}"
  })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id
  tags = merge(var.tags, {
    Name = "${var.name}-public"
  })
}

resource "aws_route" "public" {
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
  route_table_id         = aws_route_table.public.id
}

resource "aws_route_table_association" "public" {
  for_each       = aws_subnet.public
  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  vpc_id   = aws_vpc.this.id
  for_each = local.private_subnets
  tags = merge(var.tags, {
    Name = "${var.name}-private-${each.key}"
  })
}

resource "aws_route" "private" {
  for_each               = length(local.nat_azs) == 0 ? {} : aws_route_table.private
  route_table_id         = aws_route_table.private[each.key].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[var.nat_gateway_mode == "per_az" ? each.key : local.nat_azs[0]].id
}

resource "aws_route_table_association" "private" {
  for_each       = aws_subnet.private
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private[each.key].id
}