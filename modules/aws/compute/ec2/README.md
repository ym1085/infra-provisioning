# EC2 인스턴스

`ec2_instance`에서 `create_yn`이 참인 항목의 인스턴스를 만들고 보안 그룹과 접근 규칙을 관리한다.

- 인스턴스의 `security_group_name`은 `ec2_security_group`에 정의한 그룹 이름과 일치해야 한다. 접근 규칙의 `security_group_key`는 해당 맵의 키를 가리킨다.
- `availability_zones` 순서대로 서브넷 ID를 전달한다. 사용하지 않는 서브넷 유형에는 빈 목록을 지정한다. 미등록 가용 영역은 거부한다. SSH 키를 사용하면 `key_pair_name`에 기존 키 페어를 조회할 `ec2_key_pair` 맵의 키를 넣는다.
- 인스턴스는 `ignore_changes = all`을 사용하므로 생성 후 AMI나 인스턴스 유형을 바꿔도 자동으로 반영되지 않는다. 인스턴스를 제거하기 전에 루트 볼륨의 `delete_on_termination`과 백업을 확인한다.
- 새 규칙은 `referenced_security_group_ids = { api = module.api.security_group_id }`처럼 논리 키로 연결한다. 기존 고정 ID 목록인 `referenced_security_group_id`와 함께 쓰지 않는다. 목록에서 맵으로 바꾸면 규칙 주소가 달라지므로 이전 계획을 먼저 확인한다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_instance.ec2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/instance) | resource |
| [aws_security_group.ec2_security_group](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_vpc_security_group_egress_rule.ec2_sg_egress_rules](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.ec2_sg_ingress_rules](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |
| [aws_ami.amazon_ami](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ami) | data source |
| [aws_key_pair.key_pair](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/key_pair) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_availability_zones"></a> [availability\_zones](#input\_availability\_zones) | 서브넷 ID 목록과 같은 순서의 가용 영역 이름 | `list(string)` | n/a | yes |
| <a name="input_ec2_instance"></a> [ec2\_instance](#input\_ec2\_instance) | EC2 생성 정보 입력 | <pre>map(object({<br/>    create_yn                   = string<br/>    ami_type                    = string # 기존 AMI or 신규 생성 EC2 여부 지정<br/>    instance_type               = string<br/>    subnet_type                 = string<br/>    availability_zones          = string<br/>    associate_public_ip_address = bool<br/>    disable_api_termination     = bool<br/>    instance_name               = string<br/>    security_group_name         = string<br/>    env                         = string<br/>    script_file_name            = optional(string)<br/>    iam_instance_profile        = optional(string)<br/>    key_pair_name               = optional(string)<br/>    private_ip                  = optional(string)<br/><br/>    root_block_device = object({<br/>      volume_type           = optional(string)<br/>      volume_size           = optional(number)<br/>      delete_on_termination = optional(bool)<br/>      encrypted             = optional(bool)<br/>    })<br/><br/>    owners = string<br/>    filter = list(object({<br/>      name   = optional(string)<br/>      values = optional(list(string))<br/>    }))<br/>  }))</pre> | n/a | yes |
| <a name="input_ec2_security_group"></a> [ec2\_security\_group](#input\_ec2\_security\_group) | EC2 보안그룹 설정 | <pre>map(object({<br/>    security_group_name = string<br/>    description         = string<br/>    env                 = string<br/>  }))</pre> | n/a | yes |
| <a name="input_ec2_sg_rules"></a> [ec2\_sg\_rules](#input\_ec2\_sg\_rules) | EC2 보안그룹 규칙 | <pre>map(object({<br/>    type                          = string<br/>    description                   = string<br/>    security_group_key            = string<br/>    from_port                     = number<br/>    to_port                       = number<br/>    ip_protocol                   = string<br/>    cidr_ipv4                     = optional(list(string), [])<br/>    referenced_security_group_id  = optional(list(string))<br/>    referenced_security_group_ids = optional(map(string), {})<br/>  }))</pre> | n/a | yes |
| <a name="input_iam_instance_profile"></a> [iam\_instance\_profile](#input\_iam\_instance\_profile) | EC2에 연결할 IAM 인스턴스 프로파일 | <pre>map(object({<br/>    name      = optional(string)<br/>    role_name = optional(string)<br/>  }))</pre> | n/a | yes |
| <a name="input_private_subnet_ids"></a> [private\_subnet\_ids](#input\_private\_subnet\_ids) | 프라이빗 서브넷 대역 ID([subnet-xxxxxxxx, subnet-xxxxxxxx]) | `list(string)` | n/a | yes |
| <a name="input_public_subnet_ids"></a> [public\_subnet\_ids](#input\_public\_subnet\_ids) | 퍼블릭 서브넷 대역 ID([subnet-xxxxxxxx, subnet-xxxxxxxx]) | `list(string)` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | 보안 그룹을 생성할 VPC ID | `string` | n/a | yes |
| <a name="input_ec2_key_pair"></a> [ec2\_key\_pair](#input\_ec2\_key\_pair) | EC2 접속에 사용할 키 페어 | <pre>map(object({<br/>    name = string<br/>    env  = string<br/>  }))</pre> | `{}` | no |
| <a name="input_env"></a> [env](#input\_env) | 기존 호출과의 호환용 입력. 환경은 각 리소스의 env에서 지정한다. | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_ec2_security_group_id"></a> [ec2\_security\_group\_id](#output\_ec2\_security\_group\_id) | EC2 보안그룹 ID 목록 |
<!-- END_TF_DOCS -->