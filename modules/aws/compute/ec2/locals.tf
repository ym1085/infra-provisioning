locals {
  enabled_instances = {
    for key, instance in var.ec2_instance : key => instance if instance.enabled
  }

  # 서브넷 ID를 영역별로 한 번만 매핑해 인스턴스마다 위치를 검색하지 않는다.
  subnet_ids_by_type = {
    public  = length(var.public_subnet_ids) == 0 ? {} : zipmap(var.availability_zones, var.public_subnet_ids)
    private = length(var.private_subnet_ids) == 0 ? {} : zipmap(var.availability_zones, var.private_subnet_ids)
  }
}
