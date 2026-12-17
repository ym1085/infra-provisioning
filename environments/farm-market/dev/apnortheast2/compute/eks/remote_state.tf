#---------------------------------------
# network의 networks 출력에서 클러스터별 VPC와 프라이빗 서브넷을 선택한다.
# Docs: https://developer.hashicorp.com/terraform/language/state/remote-state-data
#---------------------------------------
data "terraform_remote_state" "network" {
  backend = "s3"

  # 하네스가 참조 방향을 검증할 수 있도록 bucket과 key는 network backend와 동일하게 명시한다.
  config = {
    bucket  = "ym1085-farm-market-tfstate-apnortheast2-dev"
    key     = "dev/apnortheast2/farm-market/network/terraform.tfstate"
    region  = var.aws_region
    profile = "${var.project_name}-${var.env}"
  }
}
