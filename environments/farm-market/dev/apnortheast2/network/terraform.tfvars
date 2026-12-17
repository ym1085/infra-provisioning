# VPC별 주소 대역과 가용 영역
networks = {
  main = {
    # 기존 리소스 이름과 단일 VPC 출력을 유지한다.
    primary          = true
    vpc_cidr         = "10.72.0.0/16"
    nat_gateway_zone = "a"

    subnets = {
      a = {
        public_cidr  = "10.72.0.0/24"
        private_cidr = "10.72.16.0/20"
        name_suffix  = "01"
      }
      c = {
        public_cidr  = "10.72.1.0/24"
        private_cidr = "10.72.32.0/20"
        name_suffix  = "02"
      }
    }
  }
}
