# Verdict pilot

This Tier A example uses synthetic command-line arguments. Clone its independent Git history into a new folder outside the toolkit. From this directory run `git clone -b pilot candidate.bundle PATH` and compare `git -C PATH rev-parse HEAD` to the revision in `revision.txt`. Review the source and CI scripts before running them.

Use a disposable Python environment with Robot Framework 7.5.1 and Ruff 0.11.10. Run `pwsh -NoProfile -File ci/verify.ps1` from the new checkout. For example, `python verdict.py pass fail` prints BLOCK and exits 1. Invalid tokens take precedence over failures and exit 2.

The [hosted scan](../../.github/workflows/verdict-pilot.yml) verifies the pilot revision and scanner identity before executing the scan on an isolated runner. The pilot source SHA and the toolkit SHA are different. The bundle contains the application source and intake, excluding local machine settings and role history. See WI-055. Test evidence does not grant release authority.
