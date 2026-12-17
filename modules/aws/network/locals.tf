locals {
  # 공유 NAT를 다른 영역으로 옮겨도 탄력적 IP는 같은 키를 유지한다.
  nat_gateways = {
    for zone in keys(var.subnets) : "shared" => zone
    if zone == var.nat_gateway_zone
  }
}
