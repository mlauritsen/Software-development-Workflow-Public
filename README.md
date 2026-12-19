# Software development workflow

A reusable, stack-neutral engineering workflow for taking software from a stakeholder need to a supported, retired system. Default: a solo developer or small team delivering a service or application. Increase assurance for security-sensitive, regulated, or safety-related work.

This source snapshot excludes development records, CI archives and prior Git history. Historical work item IDs describe feature origins. Start new project records using the [records guide](records/README.md).

New toolkit development takes place in [Software-development-Workflow-Public](https://github.com/mlauritsen/Software-development-Workflow-Public). Start with the [public backlog](https://github.com/mlauritsen/Software-development-Workflow-Public/issues) and [contribution guide](CONTRIBUTING.md).

## Start here

For end-to-end delivery, say **“Use $software-development-workflow to build [software]”** or **“Use $software-development-workflow to deliver [capability] in this project.”** The [hands-off delivery guide](docs/14-hands-off-delivery.md) covers stakeholder intake, automatic role dispatch, and repository handoff.

For **new application workspaces in VS Code**, keep this toolkit in its current separate folder and follow [user-level installation and external project startup](docs/12-global-workflow.md). Install the coordinator once, reload skill discovery if needed, then ask `$software-development-workflow` to start a project in the application folder. Startup creates project records, a pinned toolkit reference and [DevSecOps pipeline files](docs/17-devsecops.md). GitHub projects run checks on pushes, pull requests and a weekly schedule. The project supplies its own build and test commands.

## Try the workflow

Run this from the toolkit root in Windows PowerShell 5.1 or PowerShell 7. It creates a uniquely named temporary project, captures a sample requirement and prints a real first brief. It leaves existing records alone. The returned `projectRoot` identifies the disposable project.

```powershell
$brief = & ./scripts/Start-WorkflowDemo.ps1 | ConvertFrom-Json
$brief | Select-Object projectRoot, stageId, revision, traceRequirements
& ./scripts/Invoke-AIWorkflow.ps1 -ProjectRoot $brief.projectRoot -Id WI-001 -Action Status
```

On Windows where local policy requires it, run a reviewed script with `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/Start-WorkflowDemo.ps1` if your organization permits that process-scoped option.

For actual work, choose an unused uppercase work-item ID in the target project. Follow the [role guide](docs/10-role-workflow.md) and [candidate, trace and recovery guide](docs/15-verification-and-recovery.md). Preserve historical runs with their matching toolkit.

## Commit one work item at a time

Install the quality tools and Robot environment below, then run `./scripts/Install-CommitPolicy.ps1` once per clone. Stage only related implementation, tests, documentation and records. Use `./scripts/Commit-WorkItem.ps1 -Type feat -Id WI-016 -Summary 'Enforce work-item commits'` with your own ID and summary. The [commit policy](docs/16-work-item-commits.md) covers plain Git, staged checks, CI and external projects.

To automatically push verified commits on a synchronized review branch, run `./scripts/Publish-WorkItem.ps1 -Action Enable` once. See [publication and recovery](docs/16-work-item-commits.md) for branch restrictions, retry and disable commands.

## Verify the toolkit

```powershell
./scripts/Invoke-Verification.ps1
./tests/Test-Portability.ps1
./scripts/Install-QualityTools.ps1
./scripts/Invoke-Quality.ps1 -Check Analyze
./scripts/Invoke-Quality.ps1 -Check Format
./scripts/Invoke-Quality.ps1 -Check Unit
```

The [full AI role workflow](docs/10-role-workflow.md) separates **System Engineer, Safety Engineer, Security Engineer, DevSecOps Engineer, Software Engineer, Quality Assurance, Test Engineer, and Configuration Manager** across fifteen planning/implementation/review stages. Assign a separate agent context to each role, execute its brief, and submit its handoff. The local coordinator enforces dependencies and evidence contracts; the agent host provides model execution and access controls. Final release authority remains with the accountable human.

To use the workflow from Lauren Tan's talk, follow the [agent development loop](docs/08-agent-workflow.md) and [feature map](docs/09-feature-map.md): convert recurring mistakes into enforced controls, exercise the real feature, and review the resulting evidence. The verification command runs structural and behavioral checks and writes a new JSON report under `.workflow-evidence/`.

Integration tests and executable validation use **Robot Framework with Gherkin-style Given/When/Then scenarios**. Follow the [Robot setup/run guide](docs/11-robot-testing.md) and run the [working kit suite](tests/robot/workflow_acceptance.robot) in addition to the PowerShell verification command. Unit-test tooling remains appropriate to the implementation language; passing Robot scenarios does not supply stakeholder acceptance.

## See a completed pilot

The [score validator example](examples/score-pilot.md) includes the CLI, unit and Robot scenarios, and its quality runner. The WI-013 pilot record covers the deliberately faulty boundary, recovery and candidate identity. The 0.5 implementation record maps the ten work items to their checks.

## What is included

The workflow now uses [pinned pstack skills inside the existing roles](docs/13-pstack-integration.md), including architecture, TDD, real application verification, reproduced adversarial review, and task-specific implementation playbooks. The eight-role coordinator, Robot integration/validation, evidence guards, and human release boundary remain in control. The library stays in this external toolkit, not in every application workspace.

| Area | Entry point |
| --- | --- |
| Responsibilities, risk tailoring, working agreements | [Operating model](docs/01-operating-model.md) |
| Discovery through retirement, entry/exit criteria | [Lifecycle](docs/02-lifecycle.md) |
| Branches, reviews, change control, AI assistance | [Delivery](docs/03-delivery.md) |
| Test design, traceability, validation, evidence | [Verification](docs/04-verification.md) |
| Release, rollback, observability, incidents, recovery | [Operations](docs/05-operations.md) |
| CI/CD integration and repository controls | [Automation](docs/06-automation.md) |
| Enforced controls, runtime verification, and agent feedback loop | [Agent workflow](docs/08-agent-workflow.md) |
| CLI features, drivers, expected behavior, and regression cases | [Feature map](docs/09-feature-map.md) |
| Eight AI roles, task graph, handoffs, rework, and release boundary | [Role workflow](docs/10-role-workflow.md), [role definitions](roles/workflow.json) |
| Robot Framework Gherkin integration/validation and XML/HTML evidence | [Robot guide](docs/11-robot-testing.md), [acceptance suite](tests/robot/workflow_acceptance.robot) |
| External toolkit, global coordinator, new VS Code project startup | [Global setup](docs/12-global-workflow.md), [coordinator skill](skills/software-development-workflow/SKILL.md) |
| Pinned pstack skills, stage routing, and Codex host/role translation | [Integration guide](docs/13-pstack-integration.md), [routing](roles/pstack.json), [adapter](roles/pstack-adapter.md) |
| Worked requirement-to-release chain | [Example](examples/search-export.md) |
| Standards informing the workflow | [References](docs/07-references.md) |
| Contributor and agent expectations | [Contributing](CONTRIBUTING.md), [agent instructions](AGENTS.md) |

## Scope and current status

This repository contains a process starter kit, templates, a record generator, a structure/link/PowerShell syntax checker, automation regression tests, a shared verification/evidence command, and Robot Framework Gherkin integration/validation scenarios for the kit. GitHub Actions is configured for Windows PowerShell 5.1 and PowerShell 7 on Windows/Linux, plus separate Robot jobs with Python 3.13 and retained XML/HTML reports. Generated application checks run in adopting projects. Server enforcement requires an eligible repository plan and an administrator. Delivery is limited to a marked local test directory. Production changes and compliance decisions remain with the accountable organization.

Use small increments and short feedback cycles. Gates are recorded decisions, not mandatory meetings. A short linked record is better than a large document that nobody maintains.

## Adoption sequence

- **First increment:** charter, context, risk tier, one measurable requirement, one end-to-end test, reproducible build, reviewed change, and a rehearsed recovery path.
- **Next increments:** automate recurring checks, establish service objectives and ownership, test backup restoration, and close the largest risks.
- **Monthly:** inspect delivery and reliability trends, stale assumptions, escaped defects, dependencies, and evidence gaps. Improve one constraint at a time.

For an existing product, baseline the current system and prioritize missing controls by risk. Do not halt useful development to backfill every historical document.

## Operational checks

Run `python -B scripts/workflow_status.py .` to list work items, commit IDs and outstanding roles. The hosted workflow includes this summary. A recorded completion still needs evidence validation and the accountable human decision.

See [automation](docs/06-automation.md), [branch protection](docs/18-branch-protection.md), [security checks](docs/17-devsecops.md) and [verification and recovery](docs/15-verification-and-recovery.md).

### Local project dashboard

Run `python -B scripts/project_dashboard.py . --output .workflow-evidence/project-dashboard.html`. Open the private snapshot locally and filter by item, role, risk or CI state. Regenerate after refreshing receipts. Risk entries come from Markdown table rows and bullets beginning with a risk ID. Review the full registers for context. Measured units exclude items missing attempt data. The dashboard cannot authorize release.

The implementation column identifies a scoped Git commit, including documentation changes. Verification shows matching local tree evidence. Hosted CI is separate. For a review snapshot, run the following from an open review branch in PowerShell 7 with authenticated GitHub CLI.

```powershell
$review = ./scripts/Invoke-ReviewCycle.ps1 -Action Status | ConvertFrom-Json
if ($review.revision -and $review.revision -ceq (git rev-parse HEAD)) {
    $null = New-Item -ItemType Directory -Force .workflow-evidence/reviews
    $review | ConvertTo-Json -Depth 5 | Set-Content ".workflow-evidence/reviews/$($review.revision).json" -Encoding utf8
}
```

Snapshots cover only the item's latest matching commit and can become outdated. Recheck current review and protection directly before merging. Release remains unchecked or pending even after approval. No local report grants authorization.

## License

The workflow toolkit is available under the [MIT License](LICENSE).

The bundled [pstack snapshot](docs/13-pstack-integration.md) is copyright (c) 2026 Lauren Tan and retains its [own MIT license](third_party/pstack/LICENSE). Keep both notices when redistributing the complete toolkit.
