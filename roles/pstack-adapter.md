# Pstack inside the eight-role workflow

Use the pinned pstack skills as execution techniques inside the assigned stage, not as another coordinator. Read the selected SKILL.md only when its `when` condition applies, then its relevant bundled dependencies. Do not load the entire library. Record applied skill names, upstream revision, evidence paths, and any adaptations in the role's normal artifact. A listed skill is not evidence that it ran.

## Precedence and ownership

User instructions, host permissions, project instructions, the assigned role, and this adapter constrain upstream recipes. Keep eight roles, fifteen stages, distinct author/test/QA contexts, fingerprints, history, and human gate authority. A skill cannot authorize extra agents, model access, a new product scope, communication, commits, PRs, merges, deployment, destructive cleanup, or risk acceptance. Perform only actions authorized for this task. A completed internal recipe returns to the role handoff, not to pstack's shipping steps.

System Engineering owns architecture decisions. Software Engineering may sketch implementation details but routes changed requirements/interfaces back for review. Test Engineering owns independent scenarios and results. QA audits rather than executing Test Engineering's work or applying product fixes. Safety and Security retain separate assessments.

## Codex host translation

- These are pinned source files, not installed Cursor commands. Read their absolute paths from the brief. Resolve sibling skills under `skillRoot`, not under a user Cursor profile. Do not run `/setup-pstack` or load `poteto-mode` as a second coordinator.
- Use the current host's available tools, active model, and authorized contexts. Ignore Cursor model slugs, reasoning defaults, `Task` tool names, Bugbot, `/deslop`, `control-ui`, and `control-cli` if unavailable. Report missing capability and use an available real driver; never claim an absent tool ran. Do not install extra plugins or change model settings implicitly.
- `arena`, `swarm`, `interrogate`, and maintenance source waves use extra contexts only when delegation is authorized and supported. Use isolated worktrees or scoped output directories; serialize shared writes. Without authorization/capability, perform the useful single-context checks and label them honestly, not as a multi-model panel or independent role review. If independent execution is a stage requirement, missing contexts block readiness.
- Use project-local `.agents/skills/verify-<app>/` for a generated Codex verification skill, unless the project already has another supported location. Put its feature map/drivers with that skill and link the project's existing map rather than creating conflicting sources. Keep shared pstack assets in the external toolkit.

## Preserve this project's stronger requirements

The upstream `tdd` skill targets cheap bug regressions and permits skipping impractical tests. It does not relax this workflow's developer red-green-refactor requirement for behavior changes. Disclose deviations under the existing exception/review policy. Keep Robot Framework Given/When/Then integration and executable validation, language-appropriate unit tooling, separate analyzer/formatter checks, and retained XML/HTML and command evidence.

`create-verification-skill` can discover and plan a driver during test design. If the application is not runnable yet, label runtime proof pending and assign it to implementation/test execution. Test Engineering reports product startup failures to Software Engineering rather than fixing product code. Never call an unexecuted driver verified. Route maintenance findings into owned project records; a maintenance recipe does not automatically open a PR or rewrite the requirement oracle.

Use `interrogate`'s run-proven standard for claims of reproduced defects. Retain untested threats, plausible hazards, missing coverage, and uncertainty in the risk/assurance records. A lack of executable reproduction is not a reason to erase a risk. Reviewers report findings to the owning role; they do not silently apply product fixes.

For Software Engineering, choose one supplied implementation playbook matching the task. Its trace/design/reproduce/verify steps operate within the baseline. Delegation follows the host rule above. Omit its automatic PR/shipping steps unless separately authorized, recording the adaptation. Benchmark only when performance is in scope. Root-cause correction changes only owned source/tests; propose cross-role changes instead of taking them over.

## Evidence and upgrades

Skill bytes and their role mapping participate in the workflow definition/package fingerprints. A hash mismatch or missing bundled file blocks coordination before state changes. Hashes establish byte identity, not upstream trust, authenticated execution, or correctness. Upgrades require a reviewed new snapshot and deliberate project/run migration. Never rewrite a project pin or historical state to make a mismatch disappear.
