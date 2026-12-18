# Worked example: permission-safe export

**Illustrative only. No application has been implemented or tested. All identities, decisions, and results below are hypothetical planning examples.**

## Need and boundary

NEED-001: A support operator needs to export permitted search results for case follow-up without exposing another tenant's records. The system comprises a browser, export API, identity provider, and tenant-partitioned database. Personal data makes this a Tier B increment.

## Requirements and planned traceability

| ID | Requirement | Design | Planned verification | Actual evidence |
| --- | --- | --- | --- | --- |
| REQ-001 | An authenticated operator exporting a query shall receive only records belonging to their authorized tenant, including when the request supplies a different tenant ID. | Server derives tenant scope from verified identity; client tenant parameters cannot widen scope. | TEST-001: two tenants with distinct fixtures; verify permitted rows and exclusion of other-tenant rows under tampered requests. | Not run |
| REQ-002 | An unauthenticated export request shall return HTTP 401 with no exported records. | Authorization before query execution. | TEST-002: missing, invalid, and expired credentials. | Not run |
| REQ-003 | With the agreed 100,000-record synthetic tenant dataset, 20 concurrent export users, and a 1,000-row cap per export, p95 response time shall be at most 2 seconds over a 10-minute run in the named staging configuration. | Indexed tenant/query keys and bounded result size. | TEST-003: load run with environment configuration and latency distribution recorded. | Not run |

These limits are example requirements, not universal recommended targets. A real team must validate them against user need, infrastructure, and data sensitivity.

## Decision and risk

ADR-001 would compare synchronous bounded export with asynchronous export. A small bounded synchronous result may minimize operational complexity; large exports would reopen the decision.

RISK-001: accepting tenant scope from the client could disclose another tenant's records. Mitigation: trusted server-side scope plus authorization and cross-tenant tests. Acceptance remains pending until the actual implementation and evidence are reviewed.

## Change and release chain

WI-001 -> REQ-001/002/003 -> ADR-001 -> implementation PR (pending) -> TEST-001/002/003 (not run) -> candidate digest (pending) -> release (not authorized).

A real release record would identify a staged exposure plan, error/latency thresholds, an observation window, and a feature-disable recovery procedure. Logs would avoid exported personal data. User validation would confirm that representative operators can complete the follow-up task with the permitted output.

The example stops at planned evidence deliberately: a complete trace chain must distinguish what is intended from what has been demonstrated.
