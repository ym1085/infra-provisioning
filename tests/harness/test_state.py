from pathlib import Path
from unittest import TestCase

from scripts.harness.check import check_state_graph


def stack(name, env="dev", project="farm-market"):
    return Path("environments", project, env, "apnortheast2", name)


def address(owner):
    _, project, env, region, *name = owner.parts
    return f"test-{env}", str(Path(env, region, project, *name, "terraform.tfstate"))


def edge(consumer, owner):
    bucket, key = address(owner)
    reference = {"backend": "s3", "config": {"bucket": bucket, "key": key}}
    return consumer / "remote_state.tf", owner.name, reference


class StateGraphTests(TestCase):
    def setUp(self):
        self.network = stack("network")
        self.alb = stack("elb")
        self.ecs = stack("compute/ecs")
        self.prod = stack("network", "prod")
        self.stage = stack("network", "stg")
        self.states = {
            address(owner): owner / "backend.tf"
            for owner in (self.network, self.alb, self.ecs, self.prod, self.stage)
        }

    def test_shared_dependency(self):
        refs = [
            edge(self.ecs, self.network),
            edge(self.ecs, self.alb),
            edge(self.alb, self.network),
        ]
        self.assertEqual(check_state_graph(self.states, refs), [])

    def test_cross_environment(self):
        for consumer in (self.network, self.stage, self.prod):
            for owner in (self.network, self.stage, self.prod):
                if owner == consumer:
                    continue
                with self.subTest(consumer=consumer, owner=owner):
                    result = check_state_graph(self.states, [edge(consumer, owner)])
                    self.assertIn("cross-environment", result[0])

    def test_self_reference(self):
        result = check_state_graph(self.states, [edge(self.network, self.network)])
        self.assertIn("self reference", result[0])

    def test_direct_cycle(self):
        refs = [edge(self.ecs, self.alb), edge(self.alb, self.ecs)]
        self.assertIn("state cycle", check_state_graph(self.states, refs)[0])

    def test_indirect_cycle(self):
        refs = [
            edge(self.ecs, self.alb),
            edge(self.alb, self.network),
            edge(self.network, self.ecs),
        ]
        self.assertIn("state cycle", check_state_graph(self.states, refs)[0])

    def test_unresolved_address(self):
        ref = edge(self.ecs, self.network)
        ref[2]["config"]["key"] = "${local.unknown}"
        self.assertIn("cannot verify", check_state_graph(self.states, [ref])[0])

    def test_unknown_owner(self):
        refs = [edge(self.ecs, stack("unregistered"))]
        self.assertIn("unknown state owner", check_state_graph(self.states, refs)[0])

    def test_mismatched_backend(self):
        states = {address(self.prod): self.network / "backend.tf"}
        self.assertIn("backend does not match", check_state_graph(states, [])[0])

    def test_multiple_backends_in_one_stack(self):
        _, key = address(self.network)
        self.states[("another-bucket", key)] = self.network / "additional.tf"
        issues = check_state_graph(self.states, [])
        self.assertIn("multiple backend declarations", issues[0])

    def test_nondefault_remote_workspace(self):
        ref = edge(self.ecs, self.network)
        ref[2]["workspace"] = "prod"
        self.assertIn("cannot verify", check_state_graph(self.states, [ref])[0])

    def test_reject_dynamic_backend(self):
        ref = edge(self.alb, self.network)
        ref[2]["config"]["bucket"] = "${var.bucket}"
        self.assertIn("cannot verify", check_state_graph(self.states, [ref])[0])

    def test_eks_can_read_network_but_network_cannot_read_eks(self):
        eks = stack("compute/eks")
        self.states[address(eks)] = eks / "backend.tf"
        self.assertFalse(check_state_graph(self.states, [edge(eks, self.network)]))
        errors = check_state_graph(self.states, [edge(self.network, eks)])
        self.assertIn("direction not allowed", errors[0])

    def test_new_consumer_must_register_its_dependencies(self):
        new_stack = stack("new")
        self.states[address(new_stack)] = new_stack / "backend.tf"
        errors = check_state_graph(self.states, [edge(new_stack, self.network)])
        self.assertIn("direction not allowed", errors[0])

    def test_wrong_project_or_region(self):
        for target, reason in (
            (stack("network", project="other"), "cross-project"),
            (Path("environments/farm-market/dev/useast1/network"), "cross-region"),
        ):
            with self.subTest(target=target):
                self.states[address(target)] = target / "backend.tf"
                errors = check_state_graph(self.states, [edge(self.ecs, target)])
                self.assertIn(reason, errors[0])
