import unittest

from stock import balances


class Ledger(unittest.TestCase):
    def test_aggregate_shipments(self):
        self.assertEqual(balances(["A,4", "B,1", "A,-2"]), {"A": 2, "B": 1})

    def test_reject_invalid_transactions(self):
        for lines in ([], ["A,-1", "A,3"], ["A,1.2"], ["a,1"], ["A,0"], ["A,2,3"]):
            with self.assertRaises(ValueError):
                balances(lines)
