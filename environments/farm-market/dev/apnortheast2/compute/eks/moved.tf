# 기존 주소는 Terraform이 초기화 전에 해석해야 하므로 이전 대상 키를 명시한다.
moved {
  from = module.eks
  to   = module.eks["main"]
}

moved {
  from = module.eks["main"].aws_eks_node_group.workers
  to   = module.eks["main"].aws_eks_node_group.workers["workers"]
}
