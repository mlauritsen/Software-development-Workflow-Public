# Releases, operations, and retirement

## Prepare the service

Create an [operations runbook](../templates/operations-runbook.md) before production release. Define ownership, support hours, escalation, dependencies, dashboards, alerts, data classification, retention, access, backup policy, recovery point objective (RPO), and recovery time objective (RTO). Agree those objectives with stakeholders rather than copying arbitrary targets.

Define service-level indicators from meaningful user journeys, service-level objectives with a measurement window, and what happens when the error budget is exhausted. Alerts should indicate actionable user impact, identify an owner, and link to a runbook. Review noisy alerts and unobserved failure modes.

## Release procedure

1. Confirm G4 readiness and complete the [release record](../templates/release.md).
2. Build once from a known revision. Identify the immutable artifact digest, dependencies/SBOM, configuration revision, and migration revision. Verify provenance/signatures where supported and required.
3. Promote that same artifact through environments. Separate deployment permission from ordinary CI permission; use short-lived identity and least privilege.
4. Confirm backups and restoration evidence where data may change. Rehearse migration against representative data and state explicit abort conditions.
5. Deploy using staged exposure appropriate to the platform: canary, rolling, blue/green, or a controlled maintenance window.
6. Run smoke checks and observe the predefined indicators for the stated window. Compare to baseline and expected thresholds.
7. If a threshold fails, stop rollout and execute the recovery plan. Otherwise record acceptance, release notes, and active support owner.

## Recovery and database changes

Application rollback does not reverse data changes. Prefer expand/migrate/contract changes that keep old and new application versions compatible during rollout. Delay destructive schema changes until consumers and rollback windows are cleared.

Document whether recovery uses artifact rollback, flag disablement, forward repair, or data restore. State who decides, how integrity is verified, expected data loss, and stakeholder communication. Test backup restoration in an isolated environment; a successful backup job alone is not recovery evidence. Never restore over live data without an approved procedure and impact assessment.

## Incidents

Follow the [incident record](../templates/incident.md): declare severity, appoint an incident lead, stabilize service, preserve evidence, maintain a timeline, and communicate through agreed channels. Investigate privacy/security notification obligations with the responsible specialist.

After recovery, run a blameless review covering contributing conditions, detection gaps, response effectiveness, and concrete preventive actions. Assign owners and deadlines; verify actions worked. Track recovery time with a consistent definition.

## Continuing operation

- Review dependency/security advisories and supported versions on a defined cadence. Prioritize by exploitability, exposure, and impact, with remediation deadlines.
- Review access, credentials, retention/deletion, capacity, cost, certificates, backup/restore, and external dependency health.
- Exercise key failure and recovery scenarios at a frequency proportional to risk and after material changes.
- Use service health and user outcomes to balance new features with reliability work.
- Maintain version support and deprecation policies; inventory consumers before removing contracts.

## Retirement

Use the [retirement checklist](../templates/retirement.md). Treat deletion, credential revocation, infrastructure teardown, retention, and customer migration as engineered changes with verification. Close a service only when dependencies and data disposition are accounted for.
