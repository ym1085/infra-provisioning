# moved 주소는 정적이어야 한다. 기존 개발 VPC와 가용 영역 순서(a, c)에 맞춰 최초 한 번만 이전한다.
moved {
  from = module.network
  to   = module.network["main"]
}

moved {
  from = module.network["main"].aws_subnet.public_subnet[0]
  to   = module.network["main"].aws_subnet.public_subnet["a"]
}

moved {
  from = module.network["main"].aws_subnet.public_subnet[1]
  to   = module.network["main"].aws_subnet.public_subnet["c"]
}

moved {
  from = module.network["main"].aws_subnet.private_subnet[0]
  to   = module.network["main"].aws_subnet.private_subnet["a"]
}

moved {
  from = module.network["main"].aws_subnet.private_subnet[1]
  to   = module.network["main"].aws_subnet.private_subnet["c"]
}

moved {
  from = module.network["main"].aws_route_table_association.public_route_table_association[0]
  to   = module.network["main"].aws_route_table_association.public_route_table_association["a"]
}

moved {
  from = module.network["main"].aws_route_table_association.public_route_table_association[1]
  to   = module.network["main"].aws_route_table_association.public_route_table_association["c"]
}

moved {
  from = module.network["main"].aws_route_table_association.private_route_table_association[0]
  to   = module.network["main"].aws_route_table_association.private_route_table_association["a"]
}

moved {
  from = module.network["main"].aws_route_table_association.private_route_table_association[1]
  to   = module.network["main"].aws_route_table_association.private_route_table_association["c"]
}

moved {
  from = module.network["main"].aws_eip.nat[0]
  to   = module.network["main"].aws_eip.nat["shared"]
}

moved {
  from = module.network["main"].aws_nat_gateway.shared[0]
  to   = module.network["main"].aws_nat_gateway.shared["shared"]
}

moved {
  from = module.network["main"].aws_route.private_default[0]
  to   = module.network["main"].aws_route.private_default["shared"]
}
