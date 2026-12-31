#---------------------------------------
# 컨테이너 로그를 보낼 현재 리전 조회
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region
#---------------------------------------
data "aws_region" "current" {}
