# Use pstack skills inside this workflow

The eight-role workflow remains the coordinator. Pstack supplies techniques inside its stages: architecture sketches, regression-first fixes, real application drivers, reproduced adversarial findings, performance checks, and readable evidence. It does not replace requirements, role ownership, Robot integration/validation, or human release decisions.

## What is installed

This toolkit includes a selected, unmodified source snapshot from [Lauren Tan's official pstack](https://github.com/cursor/plugins/tree/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack), revision `aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb`. The [lock](../third_party/pstack.lock.json) records upstream origin, archive hash, and SHA-256 for every included file. The [MIT license](../third_party/pstack/LICENSE) retains the author's notice. Selected skill folders include their references, supporting principles, and agent briefs; this is not the complete upstream plugin or a claim of upstream endorsement.

Source lives under the shared toolkit's `third_party/pstack/`. It is not copied into application workspaces or installed as dozens of globally active skills. Runtime use is offline: the coordinator validates the local snapshot, then points each role to its selected files. No additional plugin, model subscription, Cursor installation, or network fetch is required for reading those files. Individual techniques still need the actual application drivers and authorized tools they use.

The [.gitattributes rule](../.gitattributes) disables line-ending conversion for upstream snapshot files. Keep it when distributing the toolkit through Git; automatic newline conversion would invalidate the recorded upstream bytes. A local archive hash is recorded for provenance, not used as a signed upstream attestation.

## Run a role

Use the existing `Status`, `Brief`, and `Submit` procedure in the [role execution guide](10-role-workflow.md). `Brief` now includes a `pstack` object containing the source revision, absolute skill paths, hashes, conditions for use, and the full [host/role adapter](../roles/pstack-adapter.md). Software Engineering also receives four implementation playbook paths.

1. Read the assigned role and captured inputs first.
2. Read `pstack.adapterInstructions` before any upstream skill.
3. Select skills whose `when` condition applies; read their actual `SKILL.md` and relevant bundled references. Choose one matching implementation playbook when implementing a feature, bug fix, performance change, or refactor.
4. Execute only the in-scope steps using the current host's tools. Keep role ownership and authorized delegation. Record unavailable tools and adaptations.
5. In the normal stage artifact, record applied skill names, upstream revision, commands/results, retained evidence, and remaining gaps. Submit through the existing handoff contract.

The machine-readable [routing map](../roles/pstack.json) is authoritative:

| Stage | Selected pstack techniques |
| --- | --- |
| System definition | `how`, `why`, `architect` |
| Safety analysis | Domain modeling and boundary discipline; domain hazard analysis remains mandatory |
| Security analysis | `how` and boundary discipline; threat modeling remains mandatory |
| Test design | `create-verification-skill`, behavior-based test design |
| DevSecOps design | `architect` |
| Quality plan | Real-surface proof criteria and technical writing |
| Configuration baseline | Decision/evidence trail and technical writing |
| DevSecOps implementation | `tdd` |
| Software implementation | `architect`, `tdd`, `correct`, conditional benchmark review; feature/bug/performance/refactor playbooks |
| Test execution | Driver maintenance, `interrogate`, conditional benchmark review |
| DevSecOps verification | `principle-prove-it-works` |
| Safety review | Candidate-specific proof assessment, retaining unproven hazards |
| Security review | `interrogate`, retaining untested threats separately |
| Quality review | Evidence audit and technical writing, not independent test execution |
| Configuration release | Evidence trail and readable release dossier, not automatic shipping |

## Important adaptations

- Codex reads the bundled source; Cursor slash commands and model names are not assumed to exist. Keep the active model unless the user authorizes a different arrangement.
- The assigned workflow role remains responsible. Upstream calls for fan-out do not themselves grant delegation permission or justify self-review. A single-context adaptation must not be labeled a multi-model or independent role assessment.
- Generated application verification skills belong in the project's `.agents/skills/verify-<app>/`, unless it already uses another supported location. Their drivers support Robot scenarios rather than replacing the required integration/validation framework.
- During test design, an application may not yet run. Driver design can be ready for implementation while runtime proof remains explicitly pending; final execution requires the real candidate. Test Engineering routes product fixes to Software Engineering.
- Preserve developer red-green-refactor, analyzer/formatter checks, and actual command evidence even where upstream permits cheaper alternatives. Disclose deviations under the existing review policy.
- A run proves a reproduced defect. It does not exhaust plausible hazards, security threats, or missing coverage. Keep those risks visible even without a reproduction.
- Opening PRs, communicating externally, merging, deploying, modifying model configuration, or performing destructive cleanup requires the existing task authorization. No pstack completion step overrides it.

## Pinning, migration, and recovery

Package version `0.2.0` adds the snapshot, routing, and adapter to the package identity. The role definition hash also includes the lock, routing map, and adapter. Missing/tampered snapshot files and unmapped stages fail validation before role state changes. The verifier records the included source hashes. These checks establish content identity, not signed provenance or semantic correctness.

Existing project pins and role runs from the earlier workflow are not silently upgraded. Keep their original toolkit package to continue them, or review a new work item/run against the changed process while preserving old state, captured inputs, and history. Do not rewrite their stored fingerprints. This integration does not reset existing runs or invent new role verdicts.

For an upstream upgrade, obtain a specific official commit, inspect the changed skills and adapter assumptions, retain the license, and regenerate the lock from that reviewed snapshot. Change the package version, rerun the checks, and explicitly plan migration of affected projects. Do not fetch `main` automatically at runtime or merely update hashes to hide local edits.

The existing [user-level installer](12-global-workflow.md) refreshes the thin coordinator skill after verification. Shared pstack assets stay in this toolkit. To stop using this integration for an existing pinned project, restore its matching earlier toolkit package; do not remove files from an active package and pretend its pin still matches.

## Preview an upstream change

Run `python scripts/review_pstack.py` with GitHub CLI to compare the last upstream pstack commit with the pin. For a changed SHA, inspect the upstream diff and obtain the GitHub source ZIP at `https://github.com/cursor/plugins/archive/SHA.zip`. Verify its digest independently before running `python scripts/review_pstack.py --archive candidate.zip --sha256 DIGEST` with Python 3.11+ and pwsh.

The proposed lock covers the existing selection only. The trusted adapter checks both snapshots, including mapped skills, playbooks and hashes. Any license change stops the proposal. Review additions, nested license notices and changed instructions separately. Apply a reviewed candidate on a branch and run the full suites below before merging. The preview neither updates the installation nor executes upstream scripts.

## Verification scope

The [Robot suite](../tests/robot/workflow_acceptance.robot) exercises readable/hash-matched brief references, source-tampering and missing-file rejection, mapping validation, package/run invalidation, and external-root isolation. The [PowerShell regressions](../tests/Test-Automation.ps1) continue to exercise role boundaries, stale handoffs, and pending human release. These are integration tests of the adapter, not proof of eight actual engineering assessments or a measured improvement in application quality.
