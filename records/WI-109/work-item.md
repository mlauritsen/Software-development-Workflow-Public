# WI-109 Prepare labeled release notes and draft-only GitHub releases

[Issue #18](https://github.com/mlauritsen/Software-development-Workflow-Public/issues/18)

After this branch merges run `python scripts/draft_release.py vX.Y.Z SHA` against the exact public main tip. Review the generated notes before adding `--create-draft`. The script never publishes a release. Attach verified evidence and obtain independent human release approval before publishing. Do not reuse an existing tag.
