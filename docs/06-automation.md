# Automation and repository setup

## Working automation in this kit

The [quality and recovery guide](15-verification-and-recovery.md) lists the separate analyzer, formatter, unit suite and portability gates.

[Test-Workflow.ps1](../scripts/Test-Workflow.ps1) checks nonempty required files, parses maintained PowerShell scripts, and checks inline local Markdown link targets with exact filename casing inside the repository. It reports errors and returns a nonzero exit code on failure. It ignores web links, headings/anchors, reference-style links, and dynamically generated application behavior; it does not judge evidence quality or gate approval. It does not parse GitHub Actions YAML.

[New-WorkItem.ps1](../scripts/New-WorkItem.ps1) creates a new record bundle from templates. It validates the work-item ID and refuses to replace an existing directory.

[External project startup](12-global-workflow.md) uses [Initialize-SoftwareProject.ps1](../scripts/Initialize-SoftwareProject.ps1) with separate WorkflowRoot/ProjectRoot. The [user-level installer](../scripts/Install-WorkflowSkill.ps1) registers the coordinator outside application workspaces; version/content pins prevent silently changing a project's workflow. Legacy RepositoryRoot calls remain available for same-root use.

[Invoke-AIWorkflow.ps1](../scripts/Invoke-AIWorkflow.ps1) coordinates the eight-role/fifteen-stage [AI workflow](10-role-workflow.md). It initializes captured context, emits ready-task briefs, validates stage/actor/input/evidence handoffs, preserves attempt history, and invalidates dependent results on rework. It does not call an AI provider or authenticate identities; an agent host executes each distinct role context. The structural checker validates [role definitions and required dependencies](../roles/workflow.json), and the behavioral suite exercises orchestration failure paths.

[Test-Automation.ps1](../tests/Test-Automation.ps1) exercises valid and deliberately invalid cases in isolated synthetic repositories, including generator preservation/failure behavior and verification result handling. No package installation is required.

[Robot Framework integration/validation](11-robot-testing.md) uses the pinned [dependency](../requirements-robot.txt) and executable [Gherkin-style suite](../tests/robot/workflow_acceptance.robot). Separate `robot (...)` CI jobs install Robot, run real CLI scenarios on Windows PowerShell/Windows pwsh/Linux pwsh, and retain Robot XML/HTML reports even after failures. These jobs complement the PowerShell checks; they do not establish stakeholder acceptance or configure hosting protections. Preserve normal nonzero failure status and do not treat dry-run or empty required selections as runtime success.

[Invoke-Verification.ps1](../scripts/Invoke-Verification.ps1) is the shared entry point: it runs both checks in child processes using the active PowerShell executable, records input hashes and command outcomes, and fails if either check fails. Reports are unique by default under `.workflow-evidence/`; supplying an existing report path fails rather than replacing evidence. Use real revisions and inspect output as described in the [agent workflow](08-agent-workflow.md).

[GitHub Actions](../.github/workflows/workflow-checks.yml) runs the checker plus a Windows PowerShell / Windows pwsh / Linux pwsh verification matrix on pushes and pull requests with read-only repository permissions. Each matrix leg uploads its report even when checks fail; diagnostic artifact retention is 30 days. Required long-term evidence must be preserved separately under the project's retention policy. GitHub is an optional hosting choice; use the same commands elsewhere if preferred. No hosting settings are configured by these files.

## Configure the application pipeline

The [DevSecOps starter](17-devsecops.md) generates a project scanner and GitHub workflow or a portable runner. The toolkit runs its own [security workflow](../.github/workflows/devsecops.yml). Supply application-specific build and test commands, configure required checks and demonstrate that a failing check blocks merging before declaring application CI operational.

| Stage | Required configuration and evidence |
| --- | --- |
| Toolchain | Pinned runtime/compiler versions, lockfile, clean dependency install |
| Build | Exact reproducible command, immutable artifact, revision and digest |
| Fast checks | Pinned analyzer/linter and formatter; committed coding-standard/rules/style configuration; explicit file scope and diagnostics policy; non-mutating formatting check and blocking analysis; type/static checks and unit tests |
| Integration | Isolated services/data, contract checks, migration checks |
| Security | Secret detection, dependency vulnerabilities/licenses, static security checks; documented triage thresholds |
| Candidate checks | Critical journeys, relevant performance/resilience/accessibility checks |
| Supply chain | Dependency inventory/SBOM and provenance; sign/verify where risk requires |
| Publish | Trusted event only, protected artifact destination, least-privilege identity |
| Deploy | Protected environment, approved candidate digest, authorized release policy |
| Observe/recover | Smoke checks, rollout thresholds, observation window, recovery procedure |

Keep pull-request jobs unprivileged. Do not expose deployment secrets to forked PRs or execute untrusted PR code in a privileged `pull_request_target` job. Pin third-party actions to reviewed full commit hashes and configure updates. Avoid logging tokens; use short-lived workload identity where available.

For analyzer/formatter integration, use the same exact local/CI commands and configuration, capture reports and exit codes, and demonstrate that seeded issues and formatting drift fail. A missing tool/configuration must fail, not silently skip. The project's required-check settings must enforce these jobs before claiming merge blocking. See the [code-quality tooling procedure](04-verification.md); the kit's current checker only parses PowerShell and does not replace a dedicated analyzer/formatter.

## Repository controls to configure on the hosting service

- Protect main: pull requests, applicable review count, required checks, resolved conversations, and restrictions on force pushes/deletion.
- Require independent review for Tier B/C changes and sensitive paths. Add a real `CODEOWNERS` file with actual team identities; placeholder owners provide no protection.
- Require `workflow-integrity`, all three `automation (...)`, and all three `robot (...)` matrix checks, plus real application checks once implemented. Confirm exact check names and artifact availability after the first CI run.
- Restrict bypass privileges; document emergency access and audit its use.
- Protect release tags and deployment environments. Configure release approvers by risk tier, secret scopes, and allowed branches.
- Configure dependency update automation and private security reporting for the chosen platform.
- Set artifact/evidence retention to cover the supported lifetime and applicable obligations; CI log retention alone may be insufficient.

## Bootstrap checklist

1. Install Git and the project's chosen toolchain. Initialize a repository, review tracked content, make an initial commit, and connect the approved remote.
2. Complete the charter, role assignments, and risk tier.
3. Add stack-specific build/test commands, dependency lockfile, ignore rules, local setup instructions, and CI.
4. Configure branch/environment protections and private reporting in the hosting service.
5. Prove that a broken test prevents merging and an unauthorized branch cannot deploy.
6. Rehearse a representative release and recovery before production exposure.

Until these are complete, this is an installed workflow kit, not an operational application delivery pipeline.
