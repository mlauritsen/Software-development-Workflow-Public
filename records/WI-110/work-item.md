# WI-110 Emit a revision-bound CycloneDX SBOM beside each toolkit archive

[Issue #19](https://github.com/mlauritsen/Software-development-Workflow-Public/issues/19)

Run `python scripts/package_workflow.py build OUTPUT`. Ship the resulting .cdx.json with the ZIP and checksum. The inventory covers the shipped pstack snapshot and declared Robot test requirement. External runner and developer tools are outside package scope. Test package identity and component attribution with test_package.py.
