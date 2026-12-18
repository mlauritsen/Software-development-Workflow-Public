*** Settings ***
Documentation       Gherkin-style integration and automated validation of the workflow kit's real CLI.
...                 Uses isolated synthetic repositories. No application release or human acceptance is asserted.
Library             OperatingSystem
Library             Process
Library             String
Library             Collections
Test Setup          Create An Isolated Workflow Repository
Test Teardown       Remove The Isolated Workflow Repository
Test Timeout        45 seconds


*** Variables ***
${POWERSHELL_EXE}    powershell
${FIXTURE}           ${EMPTY}


*** Test Cases ***
A Developer Can Create Five Linked Work Records
    [Tags]    integration    req:WI-001/REQ-002    req:WI-001/REQ-012
    Given An Isolated Workflow Repository
    When The Developer Creates Work Item WI-900
    Then Five Linked Records Exist For WI-900
    And The Workflow Integrity Check Passes

Existing Work Is Preserved When Creation Is Repeated
    [Tags]    integration    negative    req:WI-001/REQ-002
    Given Work Item WI-900 Already Exists
    When The Developer Tries To Replace WI-900
    Then The Duplicate Creation Is Rejected
    And The Existing Work Item Is Unchanged

A Maintainer Can Prepare Role Work Without Granting Release Approval
    [Tags]    validation    req:WI-001/REQ-007    req:WI-001/REQ-012
    Given Work Item WI-900 Already Exists
    When The Maintainer Initializes Its Role Workflow
    Then Only System Engineering Is Initially Ready
    And The Human Release Decision Remains Pending

Implementation Cannot Start Before Its Planning Handoffs
    [Tags]    integration    negative    req:WI-001/REQ-007
    Given An Initialized Role Workflow
    When An Implementation Brief Is Requested Prematurely
    Then The Implementation Task Is Rejected As Not Ready

Missing Robot Dependencies Are Reported By The Integrity Check
    [Tags]    integration    negative    req:WI-001/REQ-013
    Given An Isolated Workflow Repository
    When The Robot Dependency Manifest Is Removed
    Then The Integrity Check Reports The Missing Robot Manifest

Shared Workflow Assets Can Serve A Separate Project
    [Tags]    integration    req:WI-002/REQ-001    req:WI-002/REQ-003
    Given A Separate Empty Project
    When A Work Item Is Created From The Shared Workflow
    Then Its Records Exist Only In The Project
    And Its Role Brief Uses The Shared Assets And Project Records

New Project Startup Keeps The Toolkit Outside The Workspace
    [Tags]    validation    req:WI-002/REQ-002
    Given A Separate Empty Project
    When The Shared Project Starter Is Run
    Then The Project Has A Pinned Reference And Pending Role Run
    And No Workflow Implementation Is Copied Into The Project
    And Repeating Startup Preserves Existing Project Files

A Changed Shared Package Cannot Silently Change A Pinned Project
    [Tags]    integration    negative    req:WI-002/REQ-005
    Given A Bootstrapped Separate Project
    When A Shared Role Brief Changes
    Then Further Project Writes Are Rejected Until The Pin Is Resolved

The User Skill Is Installed Once Outside Project Workspaces
    [Tags]    integration    req:WI-002/REQ-004    req:WI-002/REQ-006
    Given A Separate Empty Project
    And A Synthetic User With Existing Global Instructions
    When The Coordinator Skill Is Installed For That User
    Then Existing Instructions Are Preserved And The Skill Points To The Shared Workflow
    And Reinstalling Does Not Duplicate Global Instructions
    And The Installed Location Can Start The Separate Project

An Unrelated User Skill Is Never Replaced
    [Tags]    integration    negative    req:WI-002/REQ-006
    Given A Synthetic User With An Unrelated Skill Of The Same Name
    When Installation Is Attempted
    Then The Existing Skill And User Instructions Are Untouched

Two Projects Never Share Their Work Records
    [Tags]    integration    req:WI-002/REQ-005
    Given A Bootstrapped Separate Project
    When Another Project Uses The Same Shared Workflow
    Then The First Project Records Remain Unchanged

Legacy And Explicit Roots Cannot Be Mixed
    [Tags]    integration    negative    req:WI-002/REQ-003
    Given A Separate Empty Project
    When A Generator Request Mixes Legacy And Explicit Roots
    Then The Ambiguous Request Is Rejected Before Project Writes

Startup Never Replaces An Existing Charter
    [Tags]    integration    negative    req:WI-002/REQ-002
    Given A Separate Empty Project
    And The Project Already Has A Charter
    When Startup Is Attempted On That Project
    Then The Charter Is Preserved Without Creating A Partial Setup

An Active Global Override Receives Only The Managed Startup Rule
    [Tags]    integration    req:WI-002/REQ-006
    Given A Synthetic User With Existing Global Instructions
    And The User Has An Active Global Override
    When The Coordinator Skill Is Installed For That User
    Then The Override Preserves Its Content And The Base File Is Untouched

Installed Commands Can Infer Their Own Toolkit Location
    [Tags]    integration    req:WI-002/REQ-002    req:WI-002/REQ-004
    Given A Separate Empty Project
    And A Synthetic User With Existing Global Instructions
    When The Toolkit Commands Run Without A WorkflowRoot Override
    Then Existing Instructions Are Preserved And The Skill Points To The Shared Workflow
    And The Project Has A Pinned Reference And Pending Role Run


Role Briefs Supply Pinned Pstack Skills Without Replacing The Role
    [Tags]    integration    req:WI-003/REQ-002
    Given An Initialized Role Workflow
    When The System Definition Brief Is Requested
    Then Its Pstack Skills Are Readable And Pinned To The Shared Toolkit
    And The Human Release Decision Remains Pending

Changed Pstack Sources Cannot Change An Active Run
    [Tags]    integration    negative    req:WI-003/REQ-001    req:WI-003/REQ-004
    Given An Initialized Role Workflow
    And Its Current Role State Is Captured
    When A Pinned Pstack Skill Is Altered
    Then A New Brief Is Rejected Without Changing Role State

Missing Pstack Sources Prevent Partial Role Setup
    [Tags]    integration    negative    req:WI-003/REQ-001
    Given Work Item WI-900 Already Exists
    When A Mapped Pstack Skill Is Removed
    Then Role Initialization Is Rejected Before Creating State

Untracked Pstack Sources Are Not Silently Activated
    [Tags]    integration    negative    req:WI-003/REQ-001
    Given Work Item WI-900 Already Exists
    When An Untracked File Is Added To The Pstack Snapshot
    Then Role Initialization Is Rejected Before Creating State

Invalid Pstack Stage Routing Is Rejected
    [Tags]    integration    negative    req:WI-003/REQ-002
    Given Work Item WI-900 Already Exists
    When A Pstack Stage Mapping Is Duplicated
    Then Role Initialization Is Rejected Before Creating State

Pstack Routing Changes Invalidate An Existing Run
    [Tags]    integration    negative    req:WI-003/REQ-004
    Given An Initialized Role Workflow
    And Its Current Role State Is Captured
    When A Pstack Skill Use Condition Changes
    Then A New Brief Is Rejected Without Changing Role State

Project Pins Cover The Shared Pstack Snapshot
    [Tags]    integration    negative    req:WI-003/REQ-004
    Given A Bootstrapped Separate Project
    When A Pinned Pstack Skill Is Altered
    Then Further Project Writes Are Rejected Until The Pin Is Resolved

Previewing Installation Validates Sources Without Writing User Files
    [Tags]    integration    negative    req:WI-003/REQ-001    req:WI-003/REQ-004
    Given A Synthetic User With Existing Global Instructions
    When The Coordinator Installation Is Previewed
    Then The Preview Leaves User Files Unchanged


Draft Startup Captures Requirements Only After Stakeholder Intake
    [Tags]    integration    req:WI-004/REQ-004
    Given A Separate Empty Project
    When The Shared Project Starter Is Run In Draft Mode
    Then Initialization Captures The Completed Requirements


Incomplete Requirements Cannot Disappear Beside A Valid Row
    [Tags]    integration    negative    req:WI-005/REQ-001    req:WI-006/REQ-001
    Given A Separate Empty Project
    When The Shared Project Starter Is Run In Draft Mode
    Then Mixed Invalid Requirements Leave No Run

A New User Can Start And Resume The Demo
    [Tags]    integration    req:WI-009/REQ-001    req:WI-014/REQ-001
    Given A Separate Empty Project
    When The User Starts An Isolated Demo
    Then The First Stage Can Be Resumed Without Changing State

Changing A Captured Requirement Stops Progress Until A New Baseline
    [Tags]    integration    negative    req:WI-012/REQ-001    req:WI-005/REQ-003
    Given A Separate Empty Project
    When The User Starts An Isolated Demo
    And A Captured Requirement Is Revised In The Live Project
    Then A New Baseline Is Required

Project Startup Generates A Read Only GitHub Pipeline
    [Tags]    devsecops    req:WI-018/REQ-002
    Given A Separate Empty Project
    When The Shared Project Starter Is Run
    Then Security Automation Is Configured For The Project

Existing Security Pipelines Are Preserved
    [Tags]    devsecops    negative    req:WI-018/REQ-002
    Given A Separate Empty Project
    And A Custom Security Pipeline
    When Shared Startup Would Replace The Pipeline
    Then The Existing Pipeline And Project Remain Intact

A Different CI Provider Receives A Portable Scanner
    [Tags]    devsecops    req:WI-018/REQ-002
    Given A Separate Empty Project
    And A GitLab Configuration
    When The Shared Project Starter Is Run
    Then The Portable Scanner Is Ready For Integration

The Security Gate Rejects Incomplete Reports And Generates Work Items
    [Tags]    devsecops    req:WI-018/REQ-003    req:WI-018/REQ-004
    Given An Isolated Workflow Repository
    When Synthetic Security Reports Are Evaluated
    Then The Security Gate Contract Is Satisfied

*** Keywords ***
A Captured Requirement Is Revised In The Live Project
    Append To File    ${PROJECT}/records/WI-001/requirements.md    \n| REQ-002 | stakeholder | New acceptance |

A New Baseline Is Required
    ${before}=    Get File    ${PROJECT}/records/WI-001/ai-workflow/state.json
    ${result}=    Run Shared CLI    scripts/Invoke-AIWorkflow.ps1    -Action    Resume    -Id    WI-001
    Should Not Be Equal As Integers    ${result.rc}    0
    Should Contain    ${result.stderr}    Requirements changed
    ${diagnosis}=    Run Shared CLI    scripts/Invoke-AIWorkflow.ps1    -Action    Diagnose    -Id    WI-001
    Should Be Equal As Integers    ${diagnosis.rc}    0
    Should Contain    ${diagnosis.stdout}    Requirements changed
    ${after}=    Get File    ${PROJECT}/records/WI-001/ai-workflow/state.json
    Should Be Equal    ${before}    ${after}


Mixed Invalid Requirements Leave No Run
    FOR    ${row}    IN    | REQ-002 || acceptance |    | REQ-002 | source ||    | REQ-001 | duplicate | value |    | REQ-02 | short | value |
        Create File    ${PROJECT}/records/WI-001/requirements.md    | REQ-001 | interview | Works |\n${row}
        ${result}=    Run Shared CLI    scripts/Invoke-AIWorkflow.ps1
        ...    -Action    Initialize    -Id    WI-001    -RiskTier    A
        Should Not Be Equal As Integers    ${result.rc}    0
        Should Contain    ${result.stderr}    line 2
        Directory Should Not Exist    ${PROJECT}/records/WI-001/ai-workflow
    END

The User Starts An Isolated Demo
    ${result}=    Run Process    ${POWERSHELL_EXE}    -NoProfile    -ExecutionPolicy    Bypass
    ...    -File    ${FIXTURE}/scripts/Start-WorkflowDemo.ps1    -ProjectRoot    ${PROJECT}
    Should Be Equal As Integers    ${result.rc}    0    ${result.stderr}

The First Stage Can Be Resumed Without Changing State
    ${path}=    Set Variable    ${PROJECT}/records/WI-001/ai-workflow/state.json
    ${before}=    Get File    ${path}
    FOR    ${action}    IN    Diagnose    ValidateEvidence    MigrationPlan    Resume
        ${result}=    Run Shared CLI    scripts/Invoke-AIWorkflow.ps1    -Action    ${action}    -Id    WI-001
        ${data}=    Evaluate    json.loads($result.stdout)    modules=json
        IF    $action == 'ValidateEvidence'
            Should Be Equal As Integers    ${result.rc}    1
            Should Not Be True    ${data}[valid]
            Should Be True    ${data}[integrityValid]
        ELSE
            Should Be Equal As Integers    ${result.rc}    0    ${result.stderr}
        END
        Should Be Equal    ${data}[humanReleaseDecision]    pending
    END
    Should Be Equal    ${data}[stageId]    system-definition
    ${after}=    Get File    ${path}
    Should Be Equal    ${before}    ${after}


The Shared Project Starter Is Run In Draft Mode
    ${result}=    Run Shared CLI    scripts/Initialize-SoftwareProject.ps1
    ...    -Name    Synthetic stakeholder project    -RiskTier    A    -DraftOnly
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}
    File Should Exist    ${PROJECT}/software-workflow.json
    Directory Should Not Exist    ${PROJECT}/records/WI-001/ai-workflow

Initialization Captures The Completed Requirements
    ${rejected}=    Run Shared CLI    scripts/Invoke-AIWorkflow.ps1
    ...    -Action    Initialize    -Id    WI-001    -RiskTier    A
    Should Not Be Equal As Integers    ${rejected.rc}    0
    Should Contain    ${rejected.stderr}    incomplete trace requirement
    Directory Should Not Exist    ${PROJECT}/records/WI-001/ai-workflow
    ${baseline}=    Set Variable    | REQ-001 | Stakeholder interview | Export results with a header row. |
    Create File    ${PROJECT}/records/WI-001/requirements.md    ${baseline}
    ${result}=    Run Shared CLI    scripts/Invoke-AIWorkflow.ps1
    ...    -Action    Initialize    -Id    WI-001    -RiskTier    A
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}
    ${captured}=    Get File    ${PROJECT}/records/WI-001/ai-workflow/inputs/requirements.md.txt
    Should Be Equal    ${captured}    ${baseline}

The Coordinator Installation Is Previewed
    ${result}=    Run Process    ${POWERSHELL_EXE}    -NoProfile    -ExecutionPolicy    Bypass
    ...    -File    ${ROOT}/scripts/Install-WorkflowSkill.ps1
    ...    -WorkflowRoot    ${FIXTURE}    -UserHome    ${USER_HOME}    -WhatIf
    ...    timeout=20s    on_timeout=kill
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}
    Should Contain    ${result.stdout}    What if:

The Preview Leaves User Files Unchanged
    ${body}=    Get File    ${USER_HOME}/.codex/AGENTS.md
    Should Be Equal    ${body}    Original synthetic user preferences.\n
    Directory Should Not Exist    ${USER_HOME}/.agents
    ${files}=    List Files In Directory    ${USER_HOME}/.codex
    Length Should Be    ${files}    1

Its Current Role State Is Captured
    ${state}=    Get File    ${FIXTURE}/records/WI-900/ai-workflow/state.json
    Set Test Variable    ${ORIGINAL_ROLE_STATE}    ${state}

A Pinned Pstack Skill Is Altered
    Append To File    ${FIXTURE}/third_party/pstack/skills/tdd/SKILL.md    \nSynthetic unauthorized snapshot edit.\n

A Mapped Pstack Skill Is Removed
    File Should Exist    ${FIXTURE}/third_party/pstack/skills/architect/SKILL.md
    Remove File    ${FIXTURE}/third_party/pstack/skills/architect/SKILL.md

An Untracked File Is Added To The Pstack Snapshot
    Create File    ${FIXTURE}/third_party/pstack/untracked.md    Synthetic unpinned source.

A Pstack Stage Mapping Is Duplicated
    ${body}=    Get File    ${FIXTURE}/roles/pstack.json
    ${invalid}=    Evaluate    json.loads($body)    modules=json
    Set To Dictionary    ${invalid}[stages][0]    id=security-analysis
    ${json}=    Evaluate    json.dumps($invalid)    modules=json
    Create File    ${FIXTURE}/roles/pstack.json    ${json}

A Pstack Skill Use Condition Changes
    ${body}=    Get File    ${FIXTURE}/roles/pstack.json
    ${changed}=    Evaluate    json.loads($body)    modules=json
    Set To Dictionary    ${changed}[stages][0][skills][0]    when=Synthetic reviewed mapping revision.
    ${json}=    Evaluate    json.dumps($changed)    modules=json
    Create File    ${FIXTURE}/roles/pstack.json    ${json}

A New Brief Is Rejected Without Changing Role State
    ${result}=    Run Workflow CLI    scripts/Invoke-AIWorkflow.ps1
    ...    -Action    Brief    -Id    WI-900    -Stage    system-definition
    Should Not Be Equal As Integers    ${result.rc}    0
    Should Match Regexp    ${result.stderr}    (?i)(pstack snapshot changed|workflow definition changed)
    ${after}=    Get File    ${FIXTURE}/records/WI-900/ai-workflow/state.json
    Should Be Equal    ${after}    ${ORIGINAL_ROLE_STATE}

Role Initialization Is Rejected Before Creating State
    ${result}=    Run Workflow CLI    scripts/Invoke-AIWorkflow.ps1
    ...    -Action    Initialize    -Id    WI-900    -RiskTier    A
    Should Not Be Equal As Integers    ${result.rc}    0
    Should Contain    ${result.stderr}    pstack    ignore_case=True
    Directory Should Not Exist    ${FIXTURE}/records/WI-900/ai-workflow

The System Definition Brief Is Requested
    ${result}=    Run Workflow CLI    scripts/Invoke-AIWorkflow.ps1
    ...    -Action    Brief    -Id    WI-900    -Stage    system-definition
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}
    ${brief}=    Evaluate    json.loads($result.stdout)    modules=json
    Set Test Variable    ${BRIEF}    ${brief}

Its Pstack Skills Are Readable And Pinned To The Shared Toolkit
    Should Be Equal    ${BRIEF}[roleId]    system-engineer
    Should Match Regexp    ${BRIEF}[pstack][revision]    ^[0-9a-f]{40}$
    Should Not Be Empty    ${BRIEF}[pstack][adapterInstructions]
    Should Not Be Empty    ${BRIEF}[pstack][skills]
    FOR    ${skill}    IN    @{BRIEF}[pstack][skills]
        Should Start With    ${skill}[path]    ${FIXTURE}${/}third_party${/}pstack${/}
        File Should Exist    ${skill}[path]
        ${actual}=    Evaluate    hashlib.sha256(pathlib.Path($skill['path']).read_bytes()).hexdigest().upper()    modules=hashlib,pathlib
        Should Be Equal    ${actual}    ${skill}[sha256]
    END

Create An Isolated Workflow Repository
    ${root}=    Normalize Path    ${CURDIR}/../..
    Set Test Variable    ${ROOT}    ${root}
    ${token}=    Generate Random String    20    [LOWER][NUMBERS]
    ${resolved_temp}=    Evaluate    str(pathlib.Path($TEMPDIR).resolve())    modules=pathlib
    ${sandbox}=    Join Path    ${resolved_temp}    software-workflow-robot    robot-${token}
    Set Test Variable    ${SANDBOX}    ${sandbox}
    ${fixture}=    Join Path    ${SANDBOX}    workflow
    Set Test Variable    ${FIXTURE}    ${fixture}
    Directory Should Not Exist    ${FIXTURE}
    Create Directory    ${FIXTURE}
    FOR    ${name}    IN    README.md    LICENSE    CHANGELOG.md    AGENTS.md    CONTRIBUTING.md    .gitignore    .gitattributes    requirements-robot.txt    workflow-package.json
        Copy File    ${ROOT}/${name}    ${FIXTURE}/${name}
    END
    FOR    ${name}    IN    docs    templates    examples    records    .github    scripts    tests    roles    skills    third_party
        Copy Directory    ${ROOT}/${name}    ${FIXTURE}/${name}
    END

Remove The Isolated Workflow Repository
    IF    $FIXTURE != ''
        ${resolved_temp}=    Evaluate    str(pathlib.Path($TEMPDIR).resolve())    modules=pathlib
        ${prefix}=    Join Path    ${resolved_temp}    software-workflow-robot
        ${normalized}=    Normalize Path    ${SANDBOX}
        Should Start With    ${normalized}    ${prefix}${/}
        Wait Until Keyword Succeeds    5x    200ms    Remove Directory    ${SANDBOX}    recursive=True
    END

An Isolated Workflow Repository
    Directory Should Exist    ${FIXTURE}/templates
    Directory Should Exist    ${FIXTURE}/records

The Developer Creates Work Item WI-900
    ${result}=    Run Workflow CLI
    ...    scripts/New-WorkItem.ps1
    ...    -Id    WI-900    -Title    Synthetic Robot acceptance outcome
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}

Five Linked Records Exist For WI-900
    ${files}=    List Files In Directory    ${FIXTURE}/records/WI-900
    Length Should Be    ${files}    5
    FOR    ${name}    IN    work-item.md    requirements.md    risk-register.md    verification.md    release.md
        File Should Exist    ${FIXTURE}/records/WI-900/${name}
        ${body}=    Get File    ${FIXTURE}/records/WI-900/${name}
        Should Not Contain    ${body}    {{WORK_ITEM_ID}}
        Should Not Contain    ${body}    {{TITLE}}
    END
    ${work_item}=    Get File    ${FIXTURE}/records/WI-900/work-item.md
    Should Contain    ${work_item}    WI-900: Synthetic Robot acceptance outcome

The Workflow Integrity Check Passes
    ${result}=    Run Workflow CLI    scripts/Test-Workflow.ps1
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}

Work Item WI-900 Already Exists
    An Isolated Workflow Repository
    The Developer Creates Work Item WI-900
    ${before}=    Get File    ${FIXTURE}/records/WI-900/work-item.md
    Set Test Variable    ${ORIGINAL_WORK_ITEM}    ${before}

The Developer Tries To Replace WI-900
    ${result}=    Run Workflow CLI
    ...    scripts/New-WorkItem.ps1
    ...    -Id    WI-900    -Title    Synthetic replacement must be rejected
    Set Test Variable    ${RESULT}    ${result}

The Duplicate Creation Is Rejected
    Should Not Be Equal As Integers    ${RESULT.rc}    0
    Should Contain    ${RESULT.stderr}    Refusing to overwrite

The Existing Work Item Is Unchanged
    ${after}=    Get File    ${FIXTURE}/records/WI-900/work-item.md
    Should Be Equal    ${after}    ${ORIGINAL_WORK_ITEM}

The Maintainer Initializes Its Role Workflow
    Create File    ${FIXTURE}/records/WI-900/requirements.md    | REQ-001 | Fixture | Validate role flow |
    ${result}=    Run Workflow CLI
    ...    scripts/Invoke-AIWorkflow.ps1
    ...    -Action    Initialize    -Id    WI-900    -RiskTier    A
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}
    ${result}=    Run Workflow CLI    scripts/Invoke-AIWorkflow.ps1    -Action    Status    -Id    WI-900
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}
    ${status}=    Evaluate    json.loads($result.stdout)    modules=json
    Set Test Variable    ${STATUS}    ${status}

Only System Engineering Is Initially Ready
    Length Should Be    ${STATUS}[readyStages]    1
    Should Be Equal    ${STATUS}[readyStages][0]    system-definition
    Length Should Be    ${STATUS}[stages]    15
    FOR    ${stage}    IN    @{STATUS}[stages]
        Should Be Equal    ${stage}[status]    pending
        Should Be Equal    ${stage}[result]    ${NONE}
    END

The Human Release Decision Remains Pending
    Should Be Equal    ${STATUS}[humanReleaseDecision]    pending
    Should Be Equal    ${STATUS}[outcome]    InProgress

An Initialized Role Workflow
    Work Item WI-900 Already Exists
    The Maintainer Initializes Its Role Workflow

An Implementation Brief Is Requested Prematurely
    ${result}=    Run Workflow CLI
    ...    scripts/Invoke-AIWorkflow.ps1
    ...    -Action    Brief    -Id    WI-900    -Stage    software-implementation
    Set Test Variable    ${RESULT}    ${result}

The Implementation Task Is Rejected As Not Ready
    Should Not Be Equal As Integers    ${RESULT.rc}    0
    Should Contain    ${RESULT.stderr}    Stage is not ready

The Robot Dependency Manifest Is Removed
    Remove File    ${FIXTURE}/requirements-robot.txt

The Integrity Check Reports The Missing Robot Manifest
    ${result}=    Run Workflow CLI    scripts/Test-Workflow.ps1
    Should Not Be Equal As Integers    ${result.rc}    0
    Should Contain    ${result.stdout}    Missing required file: requirements-robot.txt

A Separate Empty Project
    ${project}=    Join Path    ${SANDBOX}    project
    Create Directory    ${project}
    Set Test Variable    ${PROJECT}    ${project}

A Work Item Is Created From The Shared Workflow
    ${result}=    Run Shared CLI    scripts/New-WorkItem.ps1
    ...    -Id    WI-900    -Title    Synthetic external project outcome
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}

Its Records Exist Only In The Project
    File Should Exist    ${PROJECT}/records/WI-900/work-item.md
    Directory Should Not Exist    ${FIXTURE}/records/WI-900
    Directory Should Not Exist    ${PROJECT}/templates
    ${body}=    Get File    ${PROJECT}/records/WI-900/work-item.md
    Should Contain    ${body}    Synthetic external project outcome

Its Role Brief Uses The Shared Assets And Project Records
    Create File    ${PROJECT}/records/WI-900/requirements.md    | REQ-001 | Fixture | Validate role flow |
    ${result}=    Run Shared CLI    scripts/Invoke-AIWorkflow.ps1
    ...    -Action    Initialize    -Id    WI-900    -RiskTier    A
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}
    ${result}=    Run Shared CLI    scripts/Invoke-AIWorkflow.ps1
    ...    -Action    Brief    -Id    WI-900    -Stage    system-definition
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}
    ${brief}=    Evaluate    json.loads($result.stdout)    modules=json
    Should Be Equal    ${brief}[workflowRoot]    ${FIXTURE}
    Should Be Equal    ${brief}[projectRoot]    ${PROJECT}
    Should Be Equal    ${brief}[roleId]    system-engineer
    Should Contain    ${brief}[runRoot]    ${PROJECT}

The Shared Project Starter Is Run
    ${result}=    Run Shared CLI    scripts/Initialize-SoftwareProject.ps1
    ...    -Name    Synthetic new project    -RiskTier    A
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}

    Capture Synthetic Project Requirements

Capture Synthetic Project Requirements
    Directory Should Not Exist    ${PROJECT}/records/WI-001/ai-workflow
    Create File    ${PROJECT}/records/WI-001/requirements.md    | REQ-001 | Fixture | Verify trace |
    ${init}=    Run Shared CLI    scripts/Invoke-AIWorkflow.ps1    -Action    Initialize    -Id    WI-001    -RiskTier    A
    Should Be Equal As Integers    ${init.rc}    0    ${init.stderr}
    ${trace}=    Run Shared CLI    scripts/Invoke-AIWorkflow.ps1    -Action    Trace    -Id    WI-001
    Should Be Equal As Integers    ${trace.rc}    0    ${trace.stderr}
    Should Contain    ${trace.stdout}    REQ-001

The Project Has A Pinned Reference And Pending Role Run
    File Should Exist    ${PROJECT}/software-workflow.json
    File Should Exist    ${PROJECT}/records/project-charter.md
    File Should Exist    ${PROJECT}/records/WI-001/work-item.md
    ${result}=    Run Shared CLI    scripts/Invoke-AIWorkflow.ps1    -Action    Status    -Id    WI-001
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}
    ${status}=    Evaluate    json.loads($result.stdout)    modules=json
    Should Be Equal    ${status}[humanReleaseDecision]    pending
    Should Be Equal    ${status}[readyStages][0]    system-definition
    FOR    ${stage}    IN    @{status}[stages]
        Should Be Equal    ${stage}[status]    pending
    END

No Workflow Implementation Is Copied Into The Project
    FOR    ${directory}    IN    roles    scripts    templates    docs    skills    .agents    third_party
        Directory Should Not Exist    ${PROJECT}/${directory}
    END
    File Should Not Exist    ${PROJECT}/AGENTS.md
    File Should Not Exist    ${PROJECT}/requirements-robot.txt

Repeating Startup Preserves Existing Project Files
    ${before}=    Get File    ${PROJECT}/software-workflow.json
    ${result}=    Run Shared CLI    scripts/Initialize-SoftwareProject.ps1
    ...    -Name    Replacement must be rejected    -RiskTier    A
    Should Not Be Equal As Integers    ${result.rc}    0
    ${after}=    Get File    ${PROJECT}/software-workflow.json
    Should Be Equal    ${before}    ${after}

A Bootstrapped Separate Project
    A Separate Empty Project
    The Shared Project Starter Is Run

A Shared Role Brief Changes
    Append To File    ${FIXTURE}/roles/system-engineer.md    \nSynthetic policy revision for pin rejection.

Further Project Writes Are Rejected Until The Pin Is Resolved
    ${before}=    Get File    ${PROJECT}/records/WI-001/ai-workflow/state.json
    ${result}=    Run Shared CLI    scripts/New-WorkItem.ps1
    ...    -Id    WI-002    -Title    Must not use changed policy silently
    Should Not Be Equal As Integers    ${result.rc}    0
    Should Contain    ${result.stderr}    pinned workflow package does not match
    Directory Should Not Exist    ${PROJECT}/records/WI-002
    ${after}=    Get File    ${PROJECT}/records/WI-001/ai-workflow/state.json
    Should Be Equal    ${before}    ${after}

A Synthetic User With Existing Global Instructions
    ${user}=    Join Path    ${SANDBOX}    user-home
    Create Directory    ${user}/.codex
    Create File    ${user}/.codex/AGENTS.md    Original synthetic user preferences.\n
    Set Test Variable    ${USER_HOME}    ${user}

The Coordinator Skill Is Installed For That User
    ${result}=    Run Process    ${POWERSHELL_EXE}    -NoProfile    -ExecutionPolicy    Bypass
    ...    -File    ${ROOT}/scripts/Install-WorkflowSkill.ps1
    ...    -WorkflowRoot    ${FIXTURE}    -UserHome    ${USER_HOME}
    ...    timeout=20s    on_timeout=kill
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}

Existing Instructions Are Preserved And The Skill Points To The Shared Workflow
    ${instructions}=    Get File    ${USER_HOME}/.codex/AGENTS.md
    Should Start With    ${instructions}    Original synthetic user preferences.\n
    File Should Exist    ${USER_HOME}/.agents/skills/software-development-workflow/SKILL.md
    ${location}=    Get File    ${USER_HOME}/.agents/skills/software-development-workflow/workflow-location.json
    ${location}=    Evaluate    json.loads($location)    modules=json
    Should Be Equal    ${location}[workflowRoot]    ${FIXTURE}

Reinstalling Does Not Duplicate Global Instructions
    ${before}=    Get File    ${USER_HOME}/.codex/AGENTS.md
    The Coordinator Skill Is Installed For That User
    ${after}=    Get File    ${USER_HOME}/.codex/AGENTS.md
    Should Be Equal    ${before}    ${after}

The Installed Location Can Start The Separate Project
    ${location}=    Get File    ${USER_HOME}/.agents/skills/software-development-workflow/workflow-location.json
    ${location}=    Evaluate    json.loads($location)    modules=json
    ${result}=    Run Process    ${POWERSHELL_EXE}    -NoProfile    -ExecutionPolicy    Bypass
    ...    -File    ${location}[workflowRoot]/scripts/Initialize-SoftwareProject.ps1
    ...    -WorkflowRoot    ${location}[workflowRoot]    -ProjectRoot    ${PROJECT}
    ...    -Name    Synthetic globally available project    -RiskTier    A
    ...    timeout=20s    on_timeout=kill
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}
    No Workflow Implementation Is Copied Into The Project

A Synthetic User With An Unrelated Skill Of The Same Name
    A Synthetic User With Existing Global Instructions
    Create Directory    ${USER_HOME}/.agents/skills/software-development-workflow
    Create File    ${USER_HOME}/.agents/skills/software-development-workflow/SKILL.md    Original unrelated skill.

Installation Is Attempted
    ${result}=    Run Process    ${POWERSHELL_EXE}    -NoProfile    -ExecutionPolicy    Bypass
    ...    -File    ${ROOT}/scripts/Install-WorkflowSkill.ps1
    ...    -WorkflowRoot    ${FIXTURE}    -UserHome    ${USER_HOME}
    ...    timeout=20s    on_timeout=kill
    Set Test Variable    ${RESULT}    ${result}

The Existing Skill And User Instructions Are Untouched
    Should Not Be Equal As Integers    ${RESULT.rc}    0
    ${skill}=    Get File    ${USER_HOME}/.agents/skills/software-development-workflow/SKILL.md
    Should Be Equal    ${skill}    Original unrelated skill.
    ${instructions}=    Get File    ${USER_HOME}/.codex/AGENTS.md
    Should Be Equal    ${instructions}    Original synthetic user preferences.\n

Another Project Uses The Same Shared Workflow
    Set Test Variable    ${FIRST_PROJECT}    ${PROJECT}
    ${before}=    Get File    ${PROJECT}/records/WI-001/ai-workflow/state.json
    Set Test Variable    ${FIRST_STATE}    ${before}
    ${second}=    Join Path    ${SANDBOX}    second-project
    Create Directory    ${second}
    Set Test Variable    ${PROJECT}    ${second}
    The Shared Project Starter Is Run
    ${result}=    Run Shared CLI    scripts/New-WorkItem.ps1
    ...    -Id    WI-002    -Title    Only the second project owns this record
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}

The First Project Records Remain Unchanged
    ${after}=    Get File    ${FIRST_PROJECT}/records/WI-001/ai-workflow/state.json
    Should Be Equal    ${FIRST_STATE}    ${after}
    Directory Should Not Exist    ${FIRST_PROJECT}/records/WI-002
    File Should Exist    ${PROJECT}/records/WI-002/work-item.md

A Generator Request Mixes Legacy And Explicit Roots
    ${result}=    Run Process    ${POWERSHELL_EXE}    -NoProfile    -ExecutionPolicy    Bypass
    ...    -File    ${ROOT}/scripts/New-WorkItem.ps1
    ...    -RepositoryRoot    ${FIXTURE}    -ProjectRoot    ${PROJECT}
    ...    -Id    WI-900    -Title    Ambiguous root selection
    ...    timeout=20s    on_timeout=kill
    Set Test Variable    ${RESULT}    ${result}

The Ambiguous Request Is Rejected Before Project Writes
    Should Not Be Equal As Integers    ${RESULT.rc}    0
    Should Contain    ${RESULT.stderr}    do not mix
    Directory Should Not Exist    ${PROJECT}/records

The Project Already Has A Charter
    Create Directory    ${PROJECT}/records
    Create File    ${PROJECT}/records/project-charter.md    Existing human-owned charter.

Startup Is Attempted On That Project
    ${result}=    Run Shared CLI    scripts/Initialize-SoftwareProject.ps1
    ...    -Name    Replacement must be rejected    -RiskTier    A
    Set Test Variable    ${RESULT}    ${result}

The Charter Is Preserved Without Creating A Partial Setup
    Should Not Be Equal As Integers    ${RESULT.rc}    0
    ${charter}=    Get File    ${PROJECT}/records/project-charter.md
    Should Be Equal    ${charter}    Existing human-owned charter.
    File Should Not Exist    ${PROJECT}/software-workflow.json
    Directory Should Not Exist    ${PROJECT}/records/WI-001

The User Has An Active Global Override
    Create File    ${USER_HOME}/.codex/AGENTS.override.md    Original active override.\n

The Override Preserves Its Content And The Base File Is Untouched
    ${base}=    Get File    ${USER_HOME}/.codex/AGENTS.md
    Should Be Equal    ${base}    Original synthetic user preferences.\n
    ${override}=    Get File    ${USER_HOME}/.codex/AGENTS.override.md
    Should Start With    ${override}    Original active override.\n
    Should Contain    ${override}    software-development-workflow:start

The Toolkit Commands Run Without A WorkflowRoot Override
    ${result}=    Run Process    ${POWERSHELL_EXE}    -NoProfile    -ExecutionPolicy    Bypass
    ...    -File    ${FIXTURE}/scripts/Install-WorkflowSkill.ps1
    ...    env:USERPROFILE=${USER_HOME}    env:CODEX_HOME=${USER_HOME}/.codex
    ...    timeout=20s    on_timeout=kill
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}
    ${result}=    Run Process    ${POWERSHELL_EXE}    -NoProfile    -ExecutionPolicy    Bypass
    ...    -File    ${FIXTURE}/scripts/Initialize-SoftwareProject.ps1
    ...    -ProjectRoot    ${PROJECT}    -Name    Synthetic default-root project    -RiskTier    A
    ...    timeout=20s    on_timeout=kill
    Should Be Equal As Integers    ${result.rc}    0    ${result.stdout}\n${result.stderr}
    Capture Synthetic Project Requirements

Run Shared CLI
    [Arguments]    ${script}    @{arguments}
    ${capture}=    Generate Random String    16    [LOWER][NUMBERS]
    ${result}=    Run Process    ${POWERSHELL_EXE}    -NoProfile    -ExecutionPolicy    Bypass
    ...    -File    ${ROOT}/${script}    -WorkflowRoot    ${FIXTURE}    -ProjectRoot    ${PROJECT}
    ...    @{arguments}    timeout=20s    on_timeout=kill
    ...    stdout=${SANDBOX}/${capture}-stdout.txt    stderr=${SANDBOX}/${capture}-stderr.txt
    RETURN    ${result}

Run Workflow CLI
    [Arguments]    ${script}    @{arguments}
    ${capture}=    Generate Random String    16    [LOWER][NUMBERS]
    ${result}=    Run Process
    ...    ${POWERSHELL_EXE}
    ...    -NoProfile    -ExecutionPolicy    Bypass
    ...    -File    ${ROOT}/${script}    -RepositoryRoot    ${FIXTURE}
    ...    @{arguments}
    ...    timeout=20s    on_timeout=kill
    ...    stdout=${SANDBOX}/${capture}-stdout.txt    stderr=${SANDBOX}/${capture}-stderr.txt
    RETURN    ${result}

Security Automation Is Configured For The Project
    File Should Exist    ${PROJECT}/.devsecops/scan.py
    File Should Exist    ${PROJECT}/.devsecops/baseline.json
    File Should Exist    ${PROJECT}/ci/verify.ps1
    File Should Exist    ${PROJECT}/ci/verify-environment.ps1
    File Should Exist    ${PROJECT}/ci/check-tools.ps1
    ${pipeline}=    Get File    ${PROJECT}/.github/workflows/devsecops.yml
    Should Contain    ${pipeline}    pull_request:
    Should Contain    ${pipeline}    push:
    Should Contain    ${pipeline}    schedule:
    Should Contain    ${pipeline}    contents: read
    Should Contain    ${pipeline}    persist-credentials: false
    Should Not Contain    ${pipeline}    pull_request_target
    Should Not Contain    ${pipeline}    continue-on-error
    Should Contain    ${pipeline}    .devsecops/scan.py

A Custom Security Pipeline
    Create File    ${PROJECT}/.github/workflows/devsecops.yml    custom workflow

Shared Startup Would Replace The Pipeline
    ${result}=    Run Shared CLI    scripts/Initialize-SoftwareProject.ps1
    ...    -Name    Synthetic new project    -RiskTier    A
    Should Not Be Equal As Integers    ${result.rc}    0

The Existing Pipeline And Project Remain Intact
    ${body}=    Get File    ${PROJECT}/.github/workflows/devsecops.yml
    Should Be Equal    ${body}    custom workflow
    Directory Should Not Exist    ${PROJECT}/.devsecops
    Directory Should Not Exist    ${PROJECT}/records
    File Should Not Exist    ${PROJECT}/software-workflow.json

A GitLab Configuration
    Create File    ${PROJECT}/.gitlab-ci.yml    custom pipeline

The Portable Scanner Is Ready For Integration
    File Should Exist    ${PROJECT}/.devsecops/scan.py
    File Should Not Exist    ${PROJECT}/.github/workflows/devsecops.yml
    ${body}=    Get File    ${PROJECT}/.gitlab-ci.yml
    Should Be Equal    ${body}    custom pipeline

Synthetic Security Reports Are Evaluated
    ${python}=    Evaluate    sys.executable    modules=sys
    ${result}=    Run Process    ${python}    -B    ${FIXTURE}/tests/test_pipeline.py
    Set Test Variable    ${GATE_RESULT}    ${result}

The Security Gate Contract Is Satisfied
    Should Be Equal As Integers    ${GATE_RESULT.rc}    0    ${GATE_RESULT.stderr}
    Should Contain    ${GATE_RESULT.stderr}    OK
