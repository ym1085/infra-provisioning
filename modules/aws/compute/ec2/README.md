# EC2 인스턴스

`ec2_instance`에서 `enabled`이 참인 항목의 인스턴스를 만든다.

- `availability_zones` 순서대로 서브넷 ID를 전달한다. 사용하지 않는 서브넷 유형에는 빈 목록을 지정한다. 미등록 가용 영역은 거부한다. SSH 키를 사용하면 `key_pair_name`에 기존 키 페어를 조회할 `ec2_key_pair` 맵의 키를 넣는다.
- 인스턴스는 `ignore_changes = all`을 사용하므로 생성 후 보안 그룹, AMI나 인스턴스 유형을 바꿔도 자동으로 반영되지 않는다. 인스턴스를 제거하기 전에 루트 볼륨의 `delete_on_termination`과 백업을 확인한다.
- 공통 보안 그룹의 `security_group_ids` 출력을 전달하고 각 항목의 `security_group_key`로 연결한다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_instance.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/instance) | resource |
| [aws_ami.amazon_ami](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ami) | data source |
| [aws_key_pair.key_pair](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/key_pair) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_availability_zones"></a> [availability\_zones](#input\_availability\_zones) | 서브넷 ID 목록과 같은 순서의 가용 영역 이름 | `list(string)` | n/a | yes |
| <a name="input_ec2_instance"></a> [ec2\_instance](#input\_ec2\_instance) | EC2 생성 정보 입력 | <pre>map(object({<br/>    enabled                     = bool<br/>    ami_type                    = string # 기존 AMI or 신규 생성 EC2 여부 지정<br/>    instance_type               = string<br/>    subnet_type                 = string<br/>    availability_zone           = string<br/>    associate_public_ip_address = bool<br/>    disable_api_termination     = bool<br/>    instance_name               = string<br/>    security_group_key          = string<br/>    env                         = string<br/>    script_file_name            = optional(string)<br/>    iam_instance_profile        = optional(string)<br/>    key_pair_name               = optional(string)<br/>    private_ip                  = optional(string)<br/><br/>    root_block_device = object({<br/>      volume_type           = optional(string)<br/>      volume_size           = optional(number)<br/>      delete_on_termination = optional(bool)<br/>      encrypted             = optional(bool)<br/>    })<br/><br/>    owners = string<br/>    filter = list(object({<br/>      name   = optional(string)<br/>      values = optional(list(string))<br/>    }))<br/>  }))</pre> | n/a | yes |
| <a name="input_iam_instance_profile"></a> [iam\_instance\_profile](#input\_iam\_instance\_profile) | EC2에 연결할 IAM 인스턴스 프로파일 | <pre>map(object({<br/>    name      = optional(string)<br/>    role_name = optional(string)<br/>  }))</pre> | n/a | yes |
| <a name="input_private_subnet_ids"></a> [private\_subnet\_ids](#input\_private\_subnet\_ids) | 프라이빗 서브넷 대역 ID([subnet-xxxxxxxx, subnet-xxxxxxxx]) | `list(string)` | n/a | yes |
| <a name="input_public_subnet_ids"></a> [public\_subnet\_ids](#input\_public\_subnet\_ids) | 퍼블릭 서브넷 대역 ID([subnet-xxxxxxxx, subnet-xxxxxxxx]) | `list(string)` | n/a | yes |
| <a name="input_security_group_ids"></a> [security\_group\_ids](#input\_security\_group\_ids) | 보안 그룹 모듈에서 전달한 그룹 키별 ID | `map(string)` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |
| <a name="input_ec2_key_pair"></a> [ec2\_key\_pair](#input\_ec2\_key\_pair) | EC2 접속에 사용할 키 페어 | <pre>map(object({<br/>    name = string<br/>    env  = string<br/>  }))</pre> | `{}` | no |

## Outputs

No outputs.
<!-- END_TF_DOCS -->