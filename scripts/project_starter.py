"""Create a fresh portable project outside the shared toolkit."""
import argparse
from pathlib import Path
import subprocess

KIT = Path(__file__).resolve().parents[1]


def create(destination, name, tier):
    target = destination.absolute()
    resolved = target.resolve()
    if resolved == KIT or KIT in resolved.parents or target.is_symlink():
        raise ValueError("Choose a new path outside the toolkit")
    if not name.strip() or name.startswith("-") or len(name.splitlines()) != 1 or tier not in ("A", "B", "C"):
        raise ValueError("Invalid project name or tier")
    target.mkdir()
    (target / ".gitignore").write_text(
        "/software-workflow.json\n/.workflow-evidence/\n", encoding="utf-8")
    subprocess.run(["pwsh", "-NoProfile", "-File", KIT / "scripts/Initialize-SoftwareProject.ps1",
                    "-ProjectRoot", target, "-Name", name, "-RiskTier", tier,
                    "-PipelineProvider", "Portable", "-GitPolicy", "None"], check=True)
    with (target / "README.md").open("x", encoding="utf-8") as output:
        output.write(f"# {name}\n\nComplete records/project-charter.md and "
                     "records/WI-001/requirements.md before starting the workflow.\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("name")
    parser.add_argument("tier", choices=list("ABC"))
    args = parser.parse_args()
    create(args.destination, args.name, args.tier)
