terraform {
  backend "s3" {
    bucket       = "ym1085-farm-market-tfstate-apnortheast2-dev"
    key          = "dev/apnortheast2/farm-market/compute/eks/terraform.tfstate"
    region       = "ap-northeast-2"
    profile      = "farm-market-dev"
    use_lockfile = true
    encrypt      = true
  }
}
