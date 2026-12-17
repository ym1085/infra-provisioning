# 서브넷과 라우팅 테이블을 배치할 VPC
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = var.enable_dns_hostnames
  enable_dns_support   = var.enable_dns_support

  tags = merge(var.tags, {
    Name = "${local.project_name}-vpc-${local.env}"
  })
}

# 가용 영역별 퍼블릭 서브넷
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet
resource "aws_subnet" "public_subnet" {
  count = local.az_count

  vpc_id            = aws_vpc.main.id
  cidr_block        = var.public_subnets_cidr[count.index]
  availability_zone = var.availability_zones[count.index]

  map_public_ip_on_launch = true

  tags = merge(var.tags, var.public_subnet_tags, {
    Name = format("%s-sub-pub-%s-%02d", local.project_name, local.env, count.index + 1)
  })
}

# 가용 영역별 프라이빗 서브넷
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet
resource "aws_subnet" "private_subnet" {
  count = local.az_count

  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_subnets_cidr[count.index]
  availability_zone = var.availability_zones[count.index]

  tags = merge(var.tags, var.private_subnet_tags, {
    Name = format("%s-sub-pri-%s-%02d", local.project_name, local.env, count.index + 1)
  })
}

# 인터넷 게이트웨이
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/internet_gateway
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.tags, {
    Name = "${local.project_name}-igw-${local.env}"
  })
}

# 인터넷 게이트웨이를 사용하는 퍼블릭 라우팅 테이블
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table
resource "aws_route_table" "public_route_table" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = merge(var.tags, {
    Name = "${local.project_name}-rt-pub-${local.env}"
  })
}

# 퍼블릭 서브넷과 라우팅 테이블 연결
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table_association
resource "aws_route_table_association" "public_route_table_association" {
  count = local.az_count

  subnet_id      = aws_subnet.public_subnet[count.index].id
  route_table_id = aws_route_table.public_route_table.id

  depends_on = [
    aws_route_table.public_route_table
  ]
}

# 프라이빗 서브넷이 공유하는 라우팅 테이블
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table
resource "aws_route_table" "private_route_table" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.tags, {
    Name = "${local.project_name}-rt-pri-${local.env}"
  })
}

# 프라이빗 서브넷과 라우팅 테이블 연결
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table_association
resource "aws_route_table_association" "private_route_table_association" {
  count = local.az_count

  subnet_id      = aws_subnet.private_subnet[count.index].id
  route_table_id = aws_route_table.private_route_table.id

  depends_on = [
    aws_route_table.private_route_table
  ]
}

# 단일 NAT 게이트웨이의 탄력적 IP
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eip
resource "aws_eip" "nat" {
  count = var.enable_single_nat_gateway ? 1 : 0

  domain = "vpc"

  tags = merge(var.tags, {
    Name = "${local.project_name}-nat-eip-${local.env}"
  })
}

# 첫 퍼블릭 서브넷에 배치하는 공유 NAT 게이트웨이
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/nat_gateway
resource "aws_nat_gateway" "shared" {
  count = length(aws_eip.nat)

  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public_subnet[0].id

  tags = merge(var.tags, {
    Name = "${local.project_name}-nat-${local.env}"
  })

  depends_on = [aws_internet_gateway.igw]
}

# 모든 프라이빗 서브넷에서 NAT 게이트웨이를 사용하는 인터넷 기본 경로
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route
resource "aws_route" "private_default" {
  count = length(aws_nat_gateway.shared)

  route_table_id         = aws_route_table.private_route_table.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.shared[count.index].id
}
