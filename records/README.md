# Project records

Create the project charter here from the [charter template](../templates/project-charter.md). Keep project architecture and decisions here or link to their canonical versioned location.

Generate a work-item bundle with:

```powershell
./scripts/New-WorkItem.ps1 -Id (Read-Host 'Unused WI number with WI- prefix') -Title 'First useful outcome'
```

The command is run from the repository root. Each bundle contains work-item, requirements, risk, verification, and release records with working relative links. Commit records alongside relevant changes. Keep sensitive evidence elsewhere under appropriate access control and link it from the record.

Templates contain placeholders; generation does not mean requirements are approved or gates are passed. See the [lifecycle](../docs/02-lifecycle.md) for the required decisions and evidence.
