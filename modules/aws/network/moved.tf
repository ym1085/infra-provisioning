# 기존 배포 주소를 보존한다. Terraform 이전 주소에는 변수를 사용할 수 없다.
moved {
  from = aws_vpc.main
  to   = aws_vpc.this
}

moved {
  from = aws_internet_gateway.igw
  to   = aws_internet_gateway.this
}

moved {
  from = aws_eip.nat
  to   = aws_eip.this
}

moved {
  from = aws_nat_gateway.shared
  to   = aws_nat_gateway.this
}

moved {
  from = aws_route.private_default
  to   = aws_route.this
}
