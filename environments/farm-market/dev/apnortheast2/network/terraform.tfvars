# 개발 VPC 대역
vpc_cidr = "10.72.0.0/16"

# 기존 서브넷 인덱스를 유지하려면 새 영역을 끝에 추가한다.
zones = ["a", "c"]
subnets = {
  public-a  = "10.72.0.0/24"
  public-c  = "10.72.1.0/24"
  private-a = "10.72.16.0/20"
  private-c = "10.72.32.0/20"
}

# 개발 노드가 이미지 다운로드와 AWS API 접근에 NAT 하나를 공유한다.
enable_single_nat_gateway = true
