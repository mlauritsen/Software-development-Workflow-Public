*** Settings ***
Documentation      Real Git, isolated local repositories and a synthetic application verification gate.
Library            Process
Library            OperatingSystem
Library            String
Test Setup         Create Policy Repository
Test Teardown      Remove Policy Repository
Test Timeout       120 seconds

*** Variables ***
${POWERSHELL_EXE}    powershell
${APP}               ${EMPTY}

*** Test Cases ***
A Commit Has One Owner And Checks Staged Files
    [Tags]    integration    req:WI-016/REQ-001    req:WI-016/REQ-002
    Given The Commit Hook Is Installed
    When The Developer Attempts Mixed Or Incomplete Commits
    Then Only Verified Work Can Enter The History

CI Detects An Invalid Intermediate Commit
    [Tags]    integration    negative    req:WI-016/REQ-002
    Given A Valid Initial Commit
    When A Legacy Client Commits Without The Hook
    Then Range Verification Rejects That Commit

An Existing User Hook Is Preserved
    [Tags]    integration    negative    req:WI-016/REQ-002
    Given A Local Commit Hook Already Exists
    When Installation Is Attempted
    Then The Original Hook Remains Intact

An Inseparable Change Requires A Matching Exception
    [Tags]    integration    req:WI-016/REQ-004
    Given The Commit Hook Is Installed
    When A Second Record Is Staged
    Then The Exception Must Cover The Exact Change

Verified Commits Publish Only On The Enabled Review Branch
    [Tags]    publication    req:WI-017/REQ-001    req:WI-017/REQ-002
    Given A Tracked Review Branch
    When Automatic Publishing Is Enabled
    Then Only Verified Review Commits Reach The Remote

A Failed Push Can Be Retried Without Another Commit
    [Tags]    publication    req:WI-017/REQ-003
    Given A Tracked Review Branch
    And Automatic Publishing Is Enabled
    When The Remote Rejects A Verified Commit
    Then The Same Commit Can Be Published After Recovery

Unsafe Publication Targets Are Refused
    [Tags]    publication    negative    req:WI-017/REQ-002
    Given A Tracked Review Branch
    When The Default Branch Is Checked Out
    Then Publication Is Refused And Existing Hooks Survive

*** Keywords ***
Create Policy Repository
    ${key}=    Generate Random String    20    [LOWER][NUMBERS]
    ${name}=    Join Path    ${TEMPDIR}    workflow-commit-${key}
    Set Test Variable    ${APP}    ${name}
    Directory Should Not Exist    ${APP}
    Create Directory    ${APP}
    Git Succeeds    init    --quiet
    Git Succeeds    config    user.email    workflow@example.invalid
    Git Succeeds    config    user.name    Synthetic
    Create File    ${APP}/records/WI-111/work-item.md    Test first item
    Create File    ${APP}/check.ps1    if (Test-Path Env:GIT_DIR) { exit 8 }\nif (!(Test-Path ./ready)) { exit 7 }
    Create File    ${APP}/ready    OK
    Git Succeeds    add    records    ready    check.ps1

Remove Policy Repository
    IF    $APP != ''
        ${prefix}=    Join Path    ${TEMPDIR}    workflow-commit-
        ${resolved}=    Normalize Path    ${APP}
        Should Start With    ${resolved}    ${prefix}
        # Git stores loose objects with the Windows read-only attribute.
        IF    ${{os.name == 'nt'}}
            Evaluate    [p.chmod(0o600) for p in (pathlib.Path($resolved) / '.git').rglob('*') if p.is_file()]    modules=pathlib
        END
        Wait Until Keyword Succeeds    5x    200ms    Remove Directory    ${resolved}    recursive=True
    END

Git Succeeds
    [Arguments]    @{arguments}
    ${r}=    Run Process    git    -C    ${APP}    @{arguments}
    Should Be Equal As Integers    ${r.rc}    0    ${r.stdout}\n${r.stderr}
    RETURN    ${r.stdout}

Commit Fails
    [Arguments]    ${message}    ${error}
    ${r}=    Run Process    git    -C    ${APP}    commit    -m    ${message}
    Should Not Be Equal As Integers    ${r.rc}    0
    Should Contain    ${r.stdout}\n${r.stderr}    ${error}

Policy CLI
    [Arguments]    ${name}    @{arguments}
    ${r}=    Run Process    ${POWERSHELL_EXE}    -NoProfile    -ExecutionPolicy    Bypass
    ...    -File    ${CURDIR}/../../scripts/${name}.ps1    -ProjectRoot    ${APP}    @{arguments}
    RETURN    ${r}

The Commit Hook Is Installed
    ${r}=    Policy CLI    Install-CommitPolicy    -CheckScript    check.ps1
    Should Be Equal As Integers    ${r.rc}    0    ${r.stderr}

The Developer Attempts Mixed Or Incomplete Commits
    Commit Fails    no scope    commit subject
    Commit Fails    fix(WI-111): Also WI-112    Multiple work items
    Commit Fails    fix(WI-112): Wrong item    Multiple work items
    Remove File    ${APP}/ready
    Git Succeeds    add    -u    --    ready
    Create File    ${APP}/ready    unstaged
    Commit Fails    fix(WI-111): Failing stage    exit 7
    Git Succeeds    add    ready

Only Verified Work Can Enter The History
    ${r}=    Policy CLI    Commit-WorkItem    -Id    WI-111    -Type    feat    -Summary    First change    -CheckScript    check.ps1
    Should Be Equal As Integers    ${r.rc}    0    ${r.stderr}
    ${sha}=    Git Succeeds    rev-parse    HEAD
    Should Contain    ${r.stdout}    ${sha}
    Append To File    ${APP}/ready    More
    Git Succeeds    add    ready
    Commit Fails    fix(WI-112): Unknown item    work-item.md
    Git Succeeds    commit    -m    fix(WI-111): Follow up
    ${count}=    Git Succeeds    rev-list    --count    HEAD
    Should Be Equal As Integers    ${count}    2

A Valid Initial Commit
    Git Succeeds    commit    -m    feat(WI-111): First item
    ${base}=    Git Succeeds    rev-parse    HEAD
    Set Test Variable    ${BASE}    ${base}

A Legacy Client Commits Without The Hook
    Git Succeeds    commit    --allow-empty    -m    fix(WI-112): No record yet
    ${bad}=    Git Succeeds    rev-parse    HEAD
    Set Test Variable    ${BAD}    ${bad}
    A Second Record Is Staged
    Git Succeeds    commit    -m    feat(WI-112): Add second record

Range Verification Rejects That Commit
    ${r}=    Policy CLI    Test-WorkItemCommit    -Base    ${BASE}
    Should Not Be Equal As Integers    ${r.rc}    0
    Should Contain    ${r.stderr}    ${BAD}
    ${r}=    Policy CLI    Test-WorkItemCommit    -Base    ${BAD}
    Should Be Equal As Integers    ${r.rc}    0    ${r.stderr}

A Local Commit Hook Already Exists
    Create File    ${APP}/.git/hooks/commit-msg    unrelated user hook

Installation Is Attempted
    ${r}=    Policy CLI    Install-CommitPolicy    -CheckScript    check.ps1
    Should Not Be Equal As Integers    ${r.rc}    0

The Original Hook Remains Intact
    ${text}=    Get File    ${APP}/.git/hooks/commit-msg
    Should Be Equal    ${text}    unrelated user hook

A Second Record Is Staged
    Create File    ${APP}/records/WI-112/work-item.md    Test second item
    Git Succeeds    add    records/WI-112

The Exception Must Cover The Exact Change
    ${subject}=    Set Variable    fix(WI-111): Coupled fixture
    Commit Fails    ${subject}    Multiple work items
    ${json}=    Set Variable    {"ids":["WI-111","WI-112"],"subject":"${subject}","rationale":"Synthetic linked fixture","owner":"Test owner","reviewer":"Test reviewer","expires":"2099-01-01"}
    ${expired}=    Replace String    ${json}    2099-01-01    2000-01-01
    Create File    ${APP}/records/WI-111/commit-exception.json    ${expired}
    Git Succeeds    add    records/WI-111
    Commit Fails    ${subject}    expired
    Create File    ${APP}/records/WI-111/commit-exception.json    ${json}
    Git Succeeds    add    records/WI-111
    Commit Fails    fix(WI-111): Different change    does not match
    Git Succeeds    commit    -m    ${subject}
    ${r}=    Policy CLI    Test-WorkItemCommit
    Should Be Equal As Integers    ${r.rc}    0    ${r.stderr}

A Tracked Review Branch
    A Valid Initial Commit
    Git Succeeds    branch    -M    review
    ${bare}=    Join Path    ${APP}    .git    example.git
    Set Test Variable    ${BARE}    ${bare}
    Git Succeeds    init    --quiet    --bare    ${BARE}
    Git Succeeds    remote    add    origin    ${BARE}
    Git Succeeds    push    origin    HEAD:refs/heads/trunk
    Git Succeeds    -C    ${BARE}    symbolic-ref    HEAD    refs/heads/trunk
    Git Succeeds    push    -u    origin    review

Automatic Publishing Is Enabled
    ${r}=    Policy CLI    Publish-WorkItem    -Action    Enable    -CheckScript    check.ps1
    Should Be Equal As Integers    ${r.rc}    0    ${r.stderr}

Remote Should Point To
    [Arguments]    ${expected}
    ${actual}=    Git Succeeds    -C    ${BARE}    rev-parse    refs/heads/review
    Should Be Equal    ${actual}    ${expected}

Only Verified Review Commits Reach The Remote
    Git Succeeds    config    push.followTags    true
    Git Succeeds    tag    -a    private-tag    -m    Local only
    Append To File    ${APP}/ready    update
    Git Succeeds    add    ready
    Commit Fails    invalid    commit subject
    Remote Should Point To    ${BASE}
    Git Succeeds    commit    -m    fix(WI-111): Verified
    ${sha}=    Git Succeeds    rev-parse    HEAD
    Remote Should Point To    ${sha}
    ${tags}=    Git Succeeds    -C    ${BARE}    tag    --list
    Should Be Empty    ${tags}
    Git Succeeds    checkout    -b    private-work
    Git Succeeds    commit    --allow-empty    -m    fix(WI-111): Private
    Remote Should Point To    ${sha}
    Git Succeeds    checkout    review
    Append To File    ${APP}/ready    verified
    Git Succeeds    add    ready
    ${success}=    Policy CLI    Commit-WorkItem    -CheckScript    check.ps1    -Type    fix    -Id    WI-111    -Summary    Verified
    Should Be Equal As Integers    ${success.rc}    0    ${success.stderr}
    ${sha}=    Git Succeeds    rev-parse    HEAD
    Remote Should Point To    ${sha}
    Git Succeeds    commit    --no-verify    --allow-empty    -m    fix(WI-111): Skipped gate
    Remote Should Point To    ${sha}
    ${blocked}=    Policy CLI    Publish-WorkItem    -Action    Retry
    Should Not Be Equal As Integers    ${blocked.rc}    0
    Remote Should Point To    ${sha}
    Git Succeeds    commit    --allow-empty    -m    fix(WI-111): No implicit backlog
    Remote Should Point To    ${sha}
    ${off}=    Policy CLI    Publish-WorkItem    -Action    Disable
    Should Be Equal As Integers    ${off.rc}    0    ${off.stderr}
    Git Succeeds    commit    --allow-empty    -m    fix(WI-111): Local
    Remote Should Point To    ${sha}

The Remote Rejects A Verified Commit
    ${hook}=    Set Variable    ${BARE}/hooks/pre-receive
    Create File    ${hook}    \#!/bin/sh\nexit 1\n
    Evaluate    pathlib.Path($hook).chmod(0o755)    modules=pathlib
    Append To File    ${APP}/ready    change
    Git Succeeds    add    ready
    ${r}=    Policy CLI    Commit-WorkItem    -CheckScript    check.ps1    -Type    fix    -Id    WI-111    -Summary    Verified
    Should Not Be Equal As Integers    ${r.rc}    0
    Remote Should Point To    ${BASE}
    ${local}=    Git Succeeds    rev-parse    HEAD
    Should Not Be Equal    ${local}    ${BASE}
    Set Test Variable    ${LOCAL}    ${local}
    Remove File    ${hook}

The Same Commit Can Be Published After Recovery
    Git Succeeds    remote    set-url    origin    ${APP}/different.git
    ${changed}=    Policy CLI    Publish-WorkItem    -Action    Retry
    Should Not Be Equal As Integers    ${changed.rc}    0
    Should Contain    ${changed.stderr}    destination changed
    Git Succeeds    remote    set-url    origin    ${BARE}
    FOR    ${attempt}    IN RANGE    2
        ${r}=    Policy CLI    Publish-WorkItem    -Action    Retry
        Should Be Equal As Integers    ${r.rc}    0    ${r.stderr}
        Remote Should Point To    ${LOCAL}
    END
    ${tip}=    Git Succeeds    rev-parse    HEAD
    Should Be Equal    ${tip}    ${LOCAL}

The Default Branch Is Checked Out
    Git Succeeds    checkout    -b    trunk    --track    origin/trunk

Publication Is Refused And Existing Hooks Survive
    ${r}=    Policy CLI    Publish-WorkItem    -Action    Enable    -CheckScript    check.ps1
    Should Not Be Equal As Integers    ${r.rc}    0
    Should Contain    ${r.stderr}    default branch
    Git Succeeds    checkout    review
    Create File    ${APP}/.git/hooks/post-commit    unrelated hook
    ${r}=    Policy CLI    Publish-WorkItem    -Action    Enable    -CheckScript    check.ps1
    Should Not Be Equal As Integers    ${r.rc}    0
    ${original}=    Get File    ${APP}/.git/hooks/post-commit
    Should Be Equal    ${original}    unrelated hook
