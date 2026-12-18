*** Settings ***
Library    Process
Library    OperatingSystem
Suite Setup    Create File    .workflow-evidence/movements.csv    A,4\nB,3\nA,-3\n

*** Test Cases ***
Balance movements
    [Tags]    REQ-001
    Given File Should Exist    .workflow-evidence/movements.csv
    ${p}=    When Run Process    python    stock.py    balance    .workflow-evidence/movements.csv
    Then Should Be Equal As Integers    ${p.rc}    0
    And Should Be Equal    ${p.stdout}    {"A": 1, "B": 3}

Reorder low stock
    [Tags]    REQ-002
    Given File Should Exist    .workflow-evidence/movements.csv
    ${p}=    When Run Process    python    stock.py    reorder    .workflow-evidence/movements.csv    1
    Then Should Be Equal As Integers    ${p.rc}    0
    And Should Be Equal    ${p.stdout}    ["A"]

Refuse negative inventory
    [Tags]    REQ-003
    Given Create File    .workflow-evidence/invalid.csv    Z,-1\n
    ${p}=    When Run Process    python    stock.py    balance    .workflow-evidence/invalid.csv
    Then Should Be Equal As Integers    ${p.rc}    2
    And Should Be Empty    ${p.stdout}
