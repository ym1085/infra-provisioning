"""Remote state is read from a producer by an explicitly allowed consumer."""

# 스택 경로는 프로젝트, 환경, 리전을 제외한 상대 경로를 사용한다.
PRODUCERS = {
    "compute/eks": {"network"},
    "compute/ec2": {"network"},
    "compute/ecs": {"network", "elb", "ecr"},
    "elb": {"network"},
}


def reference_error(consumer, producer):
    if consumer.parts[1] != producer.parts[1]:
        return "cross-project state reference"
    if consumer.parts[2] != producer.parts[2]:
        return "cross-environment state reference"
    if consumer.parts[3] != producer.parts[3]:
        return "cross-region state reference"

    consumer_stack = "/".join(consumer.parts[4:])
    producer_stack = "/".join(producer.parts[4:])
    if producer_stack not in PRODUCERS.get(consumer_stack, set()):
        return f"state direction not allowed: {consumer_stack} reads {producer_stack}"
    return None
