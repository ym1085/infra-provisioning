#---------------------------------------
# 서브넷과 라우팅 테이블을 배치할 VPC
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc
#---------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = var.enable_dns_hostnames
  enable_dns_support   = var.enable_dns_support

  tags = merge(var.tags, {
    Name = "${var.project_name}-vpc-${var.env}"
  })
}

#---------------------------------------
# 가용 영역별 퍼블릭 서브넷
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet
#---------------------------------------
resource "aws_subnet" "public_subnet" {
  for_each = var.subnets

  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value.public_cidr
  availability_zone = each.value.availability_zone

  map_public_ip_on_launch = true

  tags = merge(var.tags, var.public_subnet_tags, {
    Name = "${var.project_name}-sub-pub-${var.env}-${each.value.name_suffix}"
  })
}

#---------------------------------------
# 가용 영역별 프라이빗 서브넷
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet
#---------------------------------------
resource "aws_subnet" "private_subnet" {
  for_each = var.subnets

  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value.private_cidr
  availability_zone = each.value.availability_zone

  tags = merge(var.tags, var.private_subnet_tags, {
    Name = "${var.project_name}-sub-pri-${var.env}-${each.value.name_suffix}"
  })
}

#---------------------------------------
# 인터넷 게이트웨이
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/internet_gateway
#---------------------------------------
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.tags, {
    Name = "${var.project_name}-igw-${var.env}"
  })
}

#---------------------------------------
# 인터넷 게이트웨이를 사용하는 퍼블릭 라우팅 테이블
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table
#---------------------------------------
resource "aws_route_table" "public_route_table" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = merge(var.tags, {
    Name = "${var.project_name}-rt-pub-${var.env}"
  })
}

#---------------------------------------
# 퍼블릭 서브넷과 라우팅 테이블 연결
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table_association
#---------------------------------------
resource "aws_route_table_association" "public_route_table_association" {
  for_each = aws_subnet.public_subnet

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public_route_table.id
}

#---------------------------------------
# 프라이빗 서브넷이 공유하는 라우팅 테이블
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table
#---------------------------------------
resource "aws_route_table" "private_route_table" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.tags, {
    Name = "${var.project_name}-rt-pri-${var.env}"
  })
}

#---------------------------------------
# 프라이빗 서브넷과 라우팅 테이블 연결
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table_association
#---------------------------------------
resource "aws_route_table_association" "private_route_table_association" {
  for_each = aws_subnet.private_subnet

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private_route_table.id
}

#---------------------------------------
# 단일 NAT 게이트웨이의 탄력적 IP
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eip
#---------------------------------------
resource "aws_eip" "nat" {
  for_each = local.nat_gateways

  domain = "vpc"

  tags = merge(var.tags, {
    Name = "${var.project_name}-nat-eip-${var.env}"
  })
}

#---------------------------------------
# 지정한 가용 영역의 퍼블릭 서브넷에 배치하는 공유 NAT 게이트웨이
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/nat_gateway
#---------------------------------------
resource "aws_nat_gateway" "shared" {
  for_each = local.nat_gateways

  allocation_id = aws_eip.nat[each.key].id
  subnet_id     = aws_subnet.public_subnet[each.value].id

  tags = merge(var.tags, {
    Name = "${var.project_name}-nat-${var.env}"
  })

  depends_on = [aws_internet_gateway.igw]
}

#---------------------------------------
# 모든 프라이빗 서브넷에서 NAT 게이트웨이를 사용하는 인터넷 기본 경로
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route
#---------------------------------------
resource "aws_route" "private_default" {
  for_each = aws_nat_gateway.shared

  route_table_id         = aws_route_table.private_route_table.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = each.value.id
}
