# Robot Framework integration tests and validation

Use **Robot Framework with Gherkin-style Given/When/Then scenarios** for integration tests and executable validation/acceptance scenarios. This is the user's framework choice for those layers. Developer unit tests retain a framework appropriate to the implementation language and follow the [TDD procedure](04-verification.md).

Robot's [native BDD syntax](https://robotframework.org/robotframework/latest/RobotFrameworkUserGuide.html#behavior-driven-style) uses `.robot` suites, scenario-like test names, and Given/When/Then/And/But step prefixes mapped to keywords. Use that syntax; this kit does not introduce a Cucumber `.feature` parser. Keep scenarios in stakeholder language and put driver details in reusable keywords/resources or test libraries.

## Roles and acceptance

- System Engineering links scenario outcomes to stable requirement IDs and agreed stakeholder tasks, conditions, and limits.
- Test Engineering owns integration/validation suites, keyword/resources, synthetic fixtures, environment/readiness checks, assertions, cleanup, and independent execution evidence. Pin Robot, Python/runtime choice, and any application-driver libraries; record the actual versions used.
- Software Engineering implements behavior and assigned drivers, uses the scenarios alongside developer red-green-refactor work, and fixes failures without weakening the acceptance oracle.
- QA audits scenario readability, requirement/negative-case coverage, actual outcomes, candidate/environment identity, reruns, and evidence quality.
- Configuration Management baselines suite/resource/library versions and candidate/configuration identities, then preserves result artifacts under the evidence retention policy.

Run integration scenarios across actual component boundaries and validation scenarios against agreed user tasks in a representative environment. A fixture, stub, or simulated dependency must be identified; its result cannot stand in for an unexercised real boundary. Include authorization/failure/recovery cases appropriate to risk. Use deterministic synthetic fixtures, safe test endpoints, bounded waits, and cleanup. Do not execute destructive or production actions by default.

Robot results are automated evidence. Representative-user observation, accessibility/usability assessment, and other necessary validation methods still supplement them. Stakeholder acceptance and required human gate decisions remain in the canonical validation/release records; no passing suite grants them.

## Runnable kit example

The [acceptance suite](../tests/robot/workflow_acceptance.robot) exercises the real PowerShell CLI in isolated repository fixtures. Its cases cover record creation and links, duplicate protection, initial role scheduling with release authority pending, premature implementation rejection, and detection of a missing Robot dependency manifest. These validate this kit, not an application or a eight-agent engineering assessment.

The steps have this form:

```robotframework
*** Test Cases ***
A Developer Can Create Five Linked Work Records
    [Tags]    integration    req:WI-001/REQ-002
    Given An Isolated Workflow Repository
    When The Developer Creates Work Item WI-900
    Then Five Linked Records Exist For WI-900
    And The Workflow Integrity Check Passes
```

The linked suite includes the actual keyword implementations. Its `validation` case asserts the maintainer outcome and pending human decision. Copy the pattern for the target application and replace kit-specific drivers/assertions with real component and stakeholder workflows. Keep step names stable, expected outcomes explicit, and requirement tags traceable. Application scenarios must not be replaced by this kit example.

## Install and run

[requirements-robot.txt](../requirements-robot.txt) pins Robot Framework 7.5.1. Create an isolated environment using an installed compatible Python interpreter. Example Windows commands from the repository root:

```powershell
python -m venv .venv-robot
& ./.venv-robot/Scripts/python.exe -m pip install -r requirements-robot.txt
& ./.venv-robot/Scripts/python.exe -m robot --outputdir .workflow-evidence/robot-RUN_ID tests/robot
```

Replace `RUN_ID` with a fresh run identifier to preserve previous evidence. If `python` is not on PATH, use the actual interpreter's absolute path. On Linux, create the environment with the selected Python and use `.venv-robot/bin/python`; pass `--variable POWERSHELL_EXE:pwsh` for the kit CLI driver. Windows can use the same variable override to exercise PowerShell 7. The default driver executable is Windows `powershell`.

Use `--include integration` or `--include validation` for a focused layer; retain a complete relevant suite run for candidate readiness. A `--dryrun` checks suite/keyword wiring without establishing runtime behavior. Preserve Robot's normal nonzero failure status: do not use `--nostatusrc` or treat empty required selections as acceptance. See [execution and results](https://robotframework.org/robotframework/latest/RobotFrameworkUserGuide.html#return-codes).

Keep the local environment and result files out of commits. Application/library dependencies must be pinned and installed reproducibly with the project's chosen package-management approach. Do not make an unreviewed generated library or a blanket stub the test oracle.

## CI and evidence

The [workflow](../.github/workflows/workflow-checks.yml) adds Robot jobs on Windows PowerShell, Windows pwsh, and Linux pwsh, using Python 3.13 and the pinned Robot dependency. Jobs run the kit suites and retain `output.xml`, `log.html`, and `report.html` even when scenarios fail, subject to the configured 30-day diagnostic retention. Preserve any longer-lived release evidence separately. Configure hosting rules to require the Robot jobs before claiming they block merging.

The existing [PowerShell verification command](../scripts/Invoke-Verification.ps1) remains a separate structure/behavior check without a Python dependency. Run both it and Robot locally; a passing one does not imply the other ran. The checker requires Robot's maintained assets but does not execute Robot or certify scenario semantics.

For every candidate, index requirement/scenario ID, suite/resource/library revision or hashes, artifact/configuration identity, real versus simulated boundaries, environment/data, exact command and selectors, timestamp, expected/actual outcome, exit code, and output artifact paths. Logs must use synthetic data and secret references. Retain earlier failures and confirming reruns; missing drivers, tools, environments, failed scenarios, or release-critical unexecuted cases block readiness.

Use the [verification template](../templates/verification.md). Record developer TDD red/green/refactor history separately from current Robot results. For acceptance-test-driven work, agree the scenario before implementation and retain the intended red result; adding coverage to existing behavior must be labeled as such rather than presented as a retroactive TDD cycle.
