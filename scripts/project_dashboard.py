"""Create a private, offline project snapshot from local records and receipts."""
import argparse
from datetime import datetime, timezone
from html import escape
from pathlib import Path
import re

from workflow_status import dashboard


def risks(folder):
    register = folder / "risk-register.md"
    if register.is_symlink() or not register.is_file():
        return "No register"
    try:
        lines = register.read_text(encoding="utf-8-sig").splitlines()
    except (UnicodeError, OSError):
        return "Unreadable register"
    entries = [line.strip() for line in lines if re.match(r"^\s*(?:\||[-*])\s*\**RISK-\d+", line)]
    return "\n".join("Unassessed (template)" if "TODO" in line else line for line in entries) or "No structured risks"


def decision(row):
    if row["status"] == "recorded complete":
        return "Check human release decision"
    if row["status"] in ("incomplete records", "invalid", "legacy run"):
        return "Review records"
    if row["pendingOwners"]:
        return row["status"] + " / " + ", ".join(row["pendingOwners"])
    return "Review scope and start run"


def render(root):
    data = dashboard(root)
    rows = data["items"]
    measured = [r["reportedUnits"] for r in rows if r["reportedUnits"] is not None]
    reserved = [r["reservedUnits"] for r in rows if r["reservedUnits"] is not None]
    totals = " &middot; ".join(f"{v} {escape(k)}" for k, v in data["totals"].items())
    body = []
    for row in rows:
        fields = (row["status"], row["completed"], decision(row), row["ci"],
                  ", ".join(row["blockers"]), row["reconciliation"], row["findings"],
                  row["reservedUnits"], row["reportedUnits"], risks(root / "records" / row["item"]),
                  (row["commit"] or "")[:12], row["implementation"], row["verification"],
                  row["review"], row["release"])
        cells = "".join(f'<td>{escape(str(value)) if value not in (None, "") else "&mdash;"}</td>'
                        for value in fields)
        body.append(f'<tr><th scope="row">{escape(row["item"])}</th>{cells}</tr>')
    return f"""<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Project overview</title>
<style>
body{{font:16px/1.5 system-ui;margin:3%;color:#163344;background:#f5f8fa}}
section{{overflow:auto;max-height:65vh}}table{{border-spacing:0;background:white;width:100%;font-size:.9rem}}
th,td{{text-align:left;padding:.7rem;vertical-align:top;border-bottom:1px solid #ccdbe2;white-space:pre-line}}
td:nth-child(11){{min-width:20rem;overflow-wrap:anywhere}}tbody th{{white-space:nowrap;color:#075957}}
thead th{{position:sticky;top:0;background:#10384b;color:white}}tr:hover{{background:#e5f6f1}}
input{{font:inherit;padding:.4rem;margin:0 1em 1em 0}}
</style>
<h1>Project overview</h1>
<p>{datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")} &middot; Local snapshot &middot; <strong>Release authorization unchecked</strong></p>
<p>{len(rows)} work items &middot; {totals}</p>
<p>Reserved units {sum(reserved) if reserved else "unknown"} &middot;
Reported units {sum(measured) if measured else "unknown"} ({len(measured)} of {len(rows)} items measured).
Totals cover known values only. A dash means unavailable. CI reflects local receipts.</p>
<label>Filter items <input type="search" id="query"></label><output aria-live="polite"></output>
<section tabindex="0" aria-label="Work items"><table>
<thead><tr><th>Item</th><th>Progress</th><th>Stages done</th><th>Next review or role</th><th>CI</th>
<th>CI owner</th><th>Local sync</th><th>Findings</th><th>Reserved</th><th>Reported</th>
<th>Risk register entries</th><th>Commit</th><th>Implementation</th><th>Verification</th><th>Review snapshot</th><th>Release</th></tr></thead>
<tbody>{''.join(body)}</tbody></table></section>
<script>
const query = document.querySelector('#query');
query.addEventListener('input', () => {{
  let count = 0;
  for (const row of document.querySelectorAll('tbody tr')) {{
    row.hidden = !row.textContent.toLowerCase().includes(query.value.trim().toLowerCase());
    if (!row.hidden) count++;
  }}
  document.querySelector('output').textContent = count + ' matching items';
}});
</script></html>"""


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.suffix.lower() != ".html" or args.output.is_symlink():
        parser.error("Choose a regular HTML file")
    page = render(args.root)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(page, encoding="utf-8")
