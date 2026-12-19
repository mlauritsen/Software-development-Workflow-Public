"""Extract same-repository issue references from reviewed work-item subjects."""
import re
import subprocess


def links(subjects):
    issues = {}
    for subject in subjects:
        match = re.fullmatch(
            r"[a-z][a-z0-9-]*\((WI-[0-9]{3,})\)!?: .+ \[(refs|done) #([1-9][0-9]{0,9})\]",
            subject,
        )
        if match:
            owner, action, number = match.groups()
            issues[number] = (owner, action)
    return [
        f"{owner} {'Closes' if action == 'done' else 'refs'} #{number}"
        for number, (owner, action) in issues.items()
    ]


if __name__ == "__main__":
    log = subprocess.check_output(
        ["git", "log", "--reverse", "--no-merges", "--format=%s", "origin/main..HEAD", "--"],
        encoding="utf-8", errors="replace",
    )
    print("links=" + ", ".join(links(log.splitlines())))
