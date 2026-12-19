import unittest
from scripts.delivery_status import REPO, compare


class Board(unittest.TestCase):
    def test_mismatches(self):
        issues = [dict(number=n, state=s, labels=[dict(name="work item")])
                  for n, s in enumerate(["closed", "open", "open", "closed", "open"], 1)]
        rows = [dict(content=dict(repository=REPO, type="Issue", number=n), status=s)
                for n, s in enumerate(["In Progress", "Done", "Todo", "Done"], 1)]
        rows.append(dict(content=dict(repository="other/repo", type="Issue", number=5), status="Todo"))
        self.assertEqual(set(compare(issues, dict(totalCount=5, items=rows))), {1, 2, 5})
        with self.assertRaises(ValueError):
            compare(issues, dict(totalCount=6, items=rows))
