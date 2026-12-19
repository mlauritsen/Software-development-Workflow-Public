import unittest
from scripts.audit_repository import audit, compare


class Audit(unittest.TestCase):
    def test_unavailable(self):
        self.assertEqual(set(audit({"name": "main"}, lambda _: None).values()), {"unavailable"})

    def test_identity(self):
        plan = dict(conditions={}, target="branch", enforcement="active", bypass_actors=[],
                    rules=[dict(type="required_status_checks", parameters=dict(
                        required_status_checks=[dict(context="test", integration_id=15368)]))])
        self.assertEqual(compare(plan, plan), "pass")
        self.assertIn("bypass", compare(plan, dict(plan, bypass_actors=[1])))
        self.assertIn("required_status_checks", compare(plan, dict(plan, rules=[
            dict(type="required_status_checks", parameters=dict(
                required_status_checks=[dict(context="test", integration_id=2)]))])))
