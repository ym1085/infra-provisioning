# VPC별 주소 대역과 가용 영역
networks = {
  main = {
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
