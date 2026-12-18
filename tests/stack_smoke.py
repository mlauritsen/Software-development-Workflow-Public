"""Build disposable applications with the generated verification runner."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
STACKS = ("python", "node", "go", "maven", "dotnet")


def run(stack, root, reports):
    def command(*args):
        subprocess.run(args, cwd=root, check=True, timeout=300)

    def write(name, text):
        path = root / name
        path.parent.mkdir(exist_ok=True, parents=True)
        path.write_text(text, encoding="utf-8", newline="\n")

    if stack == "python":
        write("pyproject.toml", '[tool.ruff]\ninclude = ["add.py", "tests/*.py"]\n')
        write("add.py", "def add(a, b):\n    return a + b\n")
        write("tests/test_add.py", """import unittest
from add import add


class Addition(unittest.TestCase):
    def test_sum(self):
        self.assertEqual(add(2, 3), 5)
""")
        marker = "add.py"
    elif stack == "node":
        write("package.json", json.dumps(dict(name="addition", version="1.0.0", scripts={
            "lint": "node --check add.js",
            "format:check": "node format.js",
            "build": "node -e \"require('fs').copyFileSync('add.js','built.js')\"",
            "test": "node --test add.test.js",
        })))
        write("add.js", "module.exports = (a, b) => a + b;\n")
        write("format.js", r"if (/[ \t]+$/m.test(require('fs').readFileSync('add.js','utf8'))) process.exit(1);")
        write("add.test.js", "require('node:test')('sum',()=>require('node:assert/strict').equal(require('./built')(2,3),5));")
        command("npm.cmd" if os.name == "nt" else "npm", "install", "--package-lock-only", "--ignore-scripts", "--no-audit", "--no-fund")
        marker = "built.js"
    elif stack == "go":
        write("go.mod", "module example.org/sum\n\ngo 1.20\n")
        write("add.go", "package sum\n\nfunc Add(a, b int) int { return a + b }\n")
        write("add_test.go", 'package sum\n\nimport "testing"\n\nfunc TestAdd(t *testing.T) {\n\tif Add(2, 3) != 5 {\n\t\tt.Fatal("sum")\n\t}\n}\n')
        marker = "go.mod"
    elif stack == "maven":
        write("pom.xml", """<project xmlns="http://maven.apache.org/POM/4.0.0">
<modelVersion>4.0.0</modelVersion><groupId>example</groupId><artifactId>addition</artifactId><version>1</version>
<properties><maven.compiler.release>17</maven.compiler.release><project.build.sourceEncoding>UTF-8</project.build.sourceEncoding></properties>
<dependencies><dependency><groupId>junit</groupId><artifactId>junit</artifactId><version>4.13.2</version><scope>test</scope></dependency></dependencies>
<build><plugins>
<plugin><artifactId>maven-compiler-plugin</artifactId><version>3.13.0</version></plugin>
<plugin><artifactId>maven-surefire-plugin</artifactId><version>3.5.2</version></plugin>
<plugin><groupId>com.diffplug.spotless</groupId><artifactId>spotless-maven-plugin</artifactId><version>2.43.0</version>
<configuration><java><trimTrailingWhitespace/><endWithNewline/></java></configuration></plugin>
<plugin><artifactId>maven-checkstyle-plugin</artifactId><version>3.6.0</version>
<configuration><configLocation>checks.xml</configLocation></configuration></plugin>
</plugins></build></project>""")
        write("checks.xml", """<!DOCTYPE module PUBLIC "-//Checkstyle//DTD Checkstyle Configuration 1.3//EN" "https://checkstyle.org/dtds/configuration_1_3.dtd">
<module name="Checker"><module name="TreeWalker"><module name="AvoidStarImport"/><module name="EmptyStatement"/></module></module>""")
        write("src/main/java/Add.java", "public class Add { static int sum(int a, int b) { return a + b; } }\n")
        write("src/test/java/AddTest.java", "public class AddTest { @org.junit.Test public void sum() { org.junit.Assert.assertEquals(5, Add.sum(2,3)); } }\n")
        marker = "target/classes/Add.class"
    else:
        command("dotnet", "new", "xunit", "--name", "Addition", "--output", ".", "--no-restore")
        write("UnitTest1.cs", """using Xunit;

namespace Addition;

public class UnitTest1
{
    private static int Add(int a, int b) => a + b;

    [Fact]
    public void Sum() => Assert.Equal(5, Add(2, 3));
}
""")
        command("dotnet", "restore", "--use-lock-file")
        marker = "packages.lock.json"

    write("tests/robot/validation.robot", f"""*** Settings ***
Library    OperatingSystem

*** Test Cases ***
Generated {stack} project
    [Tags]    REQ-001
    Given File Should Exist    {marker}
    When File Should Exist    ci/verify.ps1
    Then File Should Exist    .github/workflows/devsecops.yml
""")
    pwsh = ("pwsh", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File")
    command(*pwsh, ROOT / "scripts/New-DevSecOpsPipeline.ps1", "-ProjectRoot", root, "-Provider", "GitHub")
    subprocess.run([*pwsh, root / "ci/verify.ps1"], cwd=root, check=True, timeout=480,
                   env=dict(os.environ, WORKFLOW_REPORT_DIRECTORY=str(reports)))
    result = json.loads((reports / "checks.json").read_text(encoding="utf-8-sig"))
    if not result["passed"] or not (result.get(stack) or result["compiled"]):
        raise RuntimeError(f"Missing stack checks for {stack}")
    # The generated runner installs Robot on CI before writing the report.
    from robot.api import ExecutionResult

    totals = ExecutionResult(str(reports / "output.xml")).statistics.total
    if not totals.passed or totals.failed or totals.skipped:
        raise RuntimeError(f"Incomplete Robot checks for {stack}")


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("stack", nargs="?", choices=STACKS)
    selected = cli.parse_args().stack
    for name in (selected,) if selected else STACKS:
        with tempfile.TemporaryDirectory() as directory:
            run(name, Path(directory).resolve(), ROOT / ".workflow-evidence/stack-smoke" / name)
