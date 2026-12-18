*** Settings ***
Documentation    WI-001 raw score contract for Windows PowerShell 5.1.
Suite Setup      Check Argument Transport

*** Variables ***
@{SCORES}     0    7    10    99    100
@{INVALID}    ${EMPTY}    00    01    +1    -1    -Flag    101    99999999999999999999999999999
...           3.0    x    \uFF19    ${SPACE}9    9${SPACE}    9\n    5;SYNTHETIC_MARKER

*** Test Cases ***
V1 Operator Receives A Valid Decision At Both Limits And Between Them
    [Tags]    req:WI-001/REQ-001    validation    integration
    FOR    ${x}    IN    @{SCORES}
        Given The Operator Supplies    ${x}
        When The Operator Checks The Score
        Then The Only Response Is    VALID    0
    END

V2 Operator Must Supply Exactly One Score
    [Tags]    req:WI-001/REQ-002    validation    integration
    Given The Operator Supplies
    When The Operator Checks The Score
    Then The Only Response Is    INVALID    1
    Given The Operator Supplies    5    6
    When The Operator Checks The Score
    Then The Only Response Is    INVALID    1

V3 Operator Receives A Private Rejection For Each Malformed Or Out Of Range Score
    [Tags]    req:WI-001/REQ-002    validation    integration
    FOR    ${x}    IN    @{INVALID}
        Given The Operator Supplies    ${x}
        When The Operator Checks The Score
        Then The Only Response Is    INVALID    1
    END

*** Keywords ***
Check Argument Transport
    ${samples}=    Create List    @{SCORES}    5    6    @{INVALID}
    ${probe}=    Launch Script    ${CURDIR}/Probe.ps1    ${samples}
    ${expected}=    Evaluate    list(map(str.encode, $samples))
    ${observed}=    Evaluate    list(map(base64.b64decode, $probe.stdout.splitlines()))    modules=base64
    Should Be Equal    ${observed}    ${expected}
    Should Be Equal As Integers    ${probe.returncode}    0
    Should Be Empty    ${probe.stderr}

The Operator Supplies
    [Arguments]    @{arguments}
    VAR    @{entry}    @{arguments}    scope=TEST

The Operator Checks The Score
    ${run}=    Launch Script    ${CURDIR}/../../score.ps1    ${entry}
    VAR    ${result}    ${run}    scope=TEST

The Only Response Is
    [Arguments]    ${token}    ${status}
    ${actual}=    Evaluate    ($result.stdout, $result.returncode, $result.stderr)
    ${wanted}=    Evaluate    (($token + os.linesep).encode('ascii'), int($status), b'')    modules=os
    Should Be Equal    ${actual}    ${wanted}

Launch Script
    [Arguments]    ${script}    ${values}
    ${command}=    Create List    powershell.exe    -NoProfile    -ExecutionPolicy    Bypass    -File    ${script}    @{values}
    ${output}=    Evaluate    subprocess.run($command, shell=False, stdin=subprocess.DEVNULL, capture_output=True, timeout=10)    modules=subprocess
    Log    ${output}
    RETURN    ${output}
