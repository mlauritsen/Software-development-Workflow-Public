import unittest
from scripts import delivery_queue as queue

SHA = "a" * 40
BASE = "b" * 40


def page(*rows):
    return dict(nodes=list(rows), pageInfo=dict(hasNextPage=False))


def bot(n):
    return dict(number=n, state="OPEN", isDraft=False, baseRefName="main", baseRefOid=BASE,
                headRefName="feat/demo", headRefOid=SHA, headRepository=dict(nameWithOwner=queue.REPO),
                author={"__typename": "Bot", "login": "github-actions"}, autoMergeRequest={},
                reviewDecision="APPROVED", mergeStateStatus="BEHIND",
                latestOpinionatedReviews=page(dict(author=dict(login="mlauritsen"), state="APPROVED",
                                                  commit=dict(oid=SHA))))


class Queue(unittest.TestCase):
    def test_order_and_current(self):
        self.assertEqual(queue.select(page(bot(1), bot(2)), BASE)["number"], 1)
        for state in ("CLEAN", "BLOCKED", "UNKNOWN", "DIRTY"):
            self.assertIsNone(queue.select(page(bot(1), dict(bot(2), mergeStateStatus=state)), BASE))

    def test_exclusions(self):
        for change in [dict(isDraft=True), dict(headRepository=None), dict(author=None),
                       dict(autoMergeRequest=None), dict(reviewDecision="REVIEW_REQUIRED"),
                       dict(headRefOid=BASE), dict(baseRefName="other"), dict(baseRefOid=SHA),
                       dict(latestOpinionatedReviews=page()), dict(headRefName="main")]:
            self.assertIsNone(queue.select(page(bot(1) | change), BASE))
        with self.assertRaises(RuntimeError):
            queue.select(dict(page(bot(1)), pageInfo=dict(hasNextPage=True)), BASE)
