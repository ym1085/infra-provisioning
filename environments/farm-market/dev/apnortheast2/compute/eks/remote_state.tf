# dev network의 vpc_id로 관리 보안 그룹을 만들고 private_subnet_ids에 EKS 노드를 배치한다.
data "terraform_remote_state" "network" {
  backend = "s3"

  config = {
    bucket  = "ym1085-farm-market-tfstate-apnortheast2-dev"
    key     = "dev/apnortheast2/farm-market/network/terraform.tfstate"
    region  = "ap-northeast-2"
    profile = "farm-market-dev"
  }
}
