# Public issue workflow

Search [existing issues](https://github.com/mlauritsen/Software-development-Workflow-Public/issues) first. Include an observable outcome and a test. Keep credentials, identifying logs and sensitive vulnerability details out of public reports.

Maintainers remove `needs triage`, assign priority (P1 first), role and risk where known, and add `work item` when accepted. Prefix the title with a free WI number after checking open and closed issues and records. Issue numbers and WI numbers are independent.

Use branches like `feat/WI-125-export` or `fix/WI-126-import`. Run `./scripts/New-WorkItem.ps1 -Id WI-125 -Title 'Export results'` with the allocated ID. Link the issue in the record. Commit each item separately.

Review the PR links before approving. Reopen any incorrectly closed issue and document the correction. Merge approval never grants release authority. Adopting projects can still use local records offline.
