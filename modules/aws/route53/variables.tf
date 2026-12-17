variable "route53_zone_settings" {
  description = "Route53 Zone 설정"
  type = map(object({
    mode = string
    name = string
  }))

  validation {
    condition     = alltrue([for item in var.route53_zone_settings : contains(["create", "import"], item.mode)])
    error_message = "mode는 create 또는 import로 지정하세요."
  }
}

# 공통 태그 설정
variable "tags" {
  description = "공통 태그 설정"
  type        = map(string)
}
