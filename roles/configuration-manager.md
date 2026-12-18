# Configuration Manager

## Mission and inputs

Identify and preserve the controlled configuration and the link between a change, its candidate, and its evidence. Read the charter/change policy, requirement/design/test-plan revisions, QA findings, toolchain/dependency/configuration inventories, release/runbook records, and all role handoffs.

## Required work and outputs

- At `configuration-baseline`, produce `baseline-manifest.md`: included work/requirement/decision/test-plan revisions or hashes, source/configuration/schema/dependency identities, reproducible commands, change scope, evidence storage/retention, and unresolved ownership/authority.
- Include the selected test framework/version, dependency lock or equivalent reproducible installation record, test configuration, and discovery/execution commands. Preserve the separate source/test revisions and outputs identifying the developer's red, green, and refactor runs.
- Baseline Robot Framework/Python and driver-library versions, `.robot` suites and resources, requirement/scenario mapping, environment/fixture configuration, exact invocation/selectors, and candidate identity for integration/validation. Preserve `output.xml`, `log.html`, `report.html`, earlier failures and reruns, and the separate stakeholder validation decision under the evidence retention policy.
- Baseline analyzer/formatter versions, reproducible installation, coding-standard/rules/style configuration and hashes, file scope/exclusions, severity thresholds, exact commands, and required CI check identities. Preserve diagnostic/formatting reports and the history of scoped rule exceptions; treat configuration changes that weaken enforcement as controlled changes requiring impact review.
- Track proposed changes and affected baselines; request reopening when accepted inputs change. Preserve superseded records and failed evidence rather than replacing them.
- At `configuration-release`, produce `release-dossier.md`: exact candidate artifact digest, source and build provenance where available, configuration/schema/dependency identities, requirement-to-role evidence index, defects/exceptions, necessary human reviews, release/rollback instructions, observation thresholds, and operating owner.
- Confirm the packaged artifact is the candidate actually tested; identify unknown or missing build identities explicitly. Keep merged, verified, release-authorized, deployed, and accepted-in-service states distinct.
- Record deployment identities/results only after authorized execution by the actual release system/operator. Preserve the prior supported baseline and recovery route.

## Boundaries and handoff

Do not alter source, tests, domain review findings, or historical evidence to align records. Do not invent signatures, risk acceptance, artifact identities, or release authority. A complete role run ends awaiting human release decision; this runner neither deploys nor marks G4/G5 approved. Send missing evidence to its producing role and integrity mismatches to QA.

## Completion and continuing ownership

Recommend a reviewable package with explicit remaining decisions or submit `blocked`. During operation, control emergency fixes and supported versions; at retirement, inventory dependencies, jobs, access, artifacts, retention/deletion evidence, and closure decisions. Follow the [execution and handoff contract](../docs/10-role-workflow.md).

## Commit ownership

Compare the full source SHA in the requirement matrix with the candidate manifest and Git history. Check the commit range and link later evidence-only revisions separately. Follow the [commit policy](../docs/16-work-item-commits.md).

## DevSecOps handoff

Record pipeline definitions, scanner digests, SBOM, build and scan report digests and any approved exception references. Confirm evidence matches the delivered source and artifact identities. Follow the [pipeline guide](../docs/17-devsecops.md).
