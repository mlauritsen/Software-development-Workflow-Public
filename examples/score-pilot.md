# Score validator reference application

The WI-013 record documents an isolated Windows PowerShell 5.1 pilot. The [CLI](score-pilot/score.ps1), [unit suite](score-pilot/tests/unit/Score.Tests.ps1), [Robot suite](score-pilot/tests/robot/Score.robot), [transport probe](score-pilot/tests/robot/Probe.ps1), [quality runner](score-pilot/tools/Check.ps1) and [example CI](score-pilot/.github/workflows/score.yml) are exported from the local pilot branch. Use synthetic inputs only. The nested CI example belongs to the standalone pilot.

From the toolkit root, follow the [Robot installation instructions](../docs/11-robot-testing.md) and use the selected virtual environment. On Windows the standalone example expects the pinned tools under the default temporary tool directory.

```powershell
./scripts/Install-QualityTools.ps1
$python = (Resolve-Path .venv-robot/Scripts/python.exe).Path
Push-Location examples/score-pilot
try {
    powershell -NoProfile -ExecutionPolicy Bypass -File score.ps1 100
    powershell -NoProfile -ExecutionPolicy Bypass -File score.ps1 101
    foreach ($check in 'Analyze', 'Format', 'Unit') {
        powershell -NoProfile -ExecutionPolicy Bypass -File tools/Check.ps1 -Check $check
        if ($LASTEXITCODE) { throw "$check failed" }
    }
    & $python -B -m robot --outputdir "../../.workflow-evidence/score-$([guid]::NewGuid())" tests/robot
    if ($LASTEXITCODE) { throw 'Robot failed' }
} finally { Pop-Location }
```

The two example commands should return VALID with exit 0 and INVALID with exit 1 respectively. Exactly one canonical unsigned ASCII decimal integer from 0 through 100 is valid. Leading zeroes, signs, extra arguments and whitespace are rejected. The script emits a single decision line without echoing the input.

The standalone branch includes project-local handoffs. The source export deliberately excludes project state and machine-local installation paths. Its eight files match the candidate manifest byte for byte.
