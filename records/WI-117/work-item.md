# WI-117 Request review for the public toolkit

After all workflow jobs and the matching DevSecOps push succeed, request review from @mlauritsen for owner pushes to feat/ and fix/ branches. Only operate on an up-to-date branch targeting protected main. Use native auto-merge for the verified bot PR. The privileged job never checks out branch files or submits reviews. A human must approve, and GitHub dismisses stale approvals. If setup fails, check branch protection, update from main and rerun the failed job. Never bypass required checks.
