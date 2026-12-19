# Actions usage notifications

Standard GitHub-hosted runners are free for this public repository. Larger runners incur charges even on public repositories. Check storage usage separately and review artifact retention before increasing it. See [Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions).

In the paying account's settings open Billing and licensing, then Budgets and alerts.

1. Enable included usage notifications for email at 90% and 100% of the allowance where applicable.
2. For paid resources create an Actions budget scoped to the account or repository. Enable budget threshold alerts at 75%, 90% and 100%. Alerts alone do not stop spending.
3. Confirm the scope and notifications on the saved budget. Evaluate the effect on required CI before enabling a spending stop. If checks stop, pause merges until checks can run again.

See [GitHub budget setup](https://docs.github.com/en/billing/how-tos/set-up-budgets). Keep invoices, amounts, and screenshots of billing pages out of public issues and logs.
