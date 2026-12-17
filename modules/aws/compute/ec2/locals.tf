locals {
  enabled_instances = {
    for key, instance in var.ec2_instance : key => instance if instance.enabled
  }

  # 기존 호출의 목록은 입력 경계에서만 사용하고 인스턴스 배치는 가용 영역으로 결정한다.
  subnet_ids_by_type = {
    public  = length(var.public_subnet_ids) == 0 ? {} : zipmap(var.availability_zones, var.public_subnet_ids)
    private = length(var.private_subnet_ids) == 0 ? {} : zipmap(var.availability_zones, var.private_subnet_ids)
  }
}
