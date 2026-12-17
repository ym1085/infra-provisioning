# dev network의 VPC에 관리자 보안 그룹을 만들고 프라이빗 서브넷에 클러스터와 노드를 배치한다.
data "terraform_remote_state" "network" {
  backend = "s3"

  config = {
    bucket  = "ym1085-farm-market-tfstate-apnortheast2-dev"
    key     = "dev/apnortheast2/farm-market/network/terraform.tfstate"
    region  = "ap-northeast-2"
    profile = "farm-market-dev"
  }
}
