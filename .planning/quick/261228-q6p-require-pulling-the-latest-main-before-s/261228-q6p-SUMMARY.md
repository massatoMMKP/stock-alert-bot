---
quick_id: 261228-q6p
status: complete
date: 2026-12-28
---

# Main synchronization rule documented

## Outcome

- Updated `AGENTS.md` and its canonical `.planning/PROJECT.md` source with the same mandatory sequence.
- Every task must now begin by switching to `main` and successfully running `git pull --ff-only origin main` before its branch is created.
- The workflow must stop if the pull fails and must not branch from stale or previous-task work.

## Verification

- Workflow documentation commit: `58f384a` (`docs(workflow): require updating main before tasks`).
- Confirmed local `main` matched `origin/main` at `ed8e784` before creating this task branch.
- Confirmed both documentation files contain the same Git-delivery rule.
- `git diff --check`: passed.
- Manual testing: none required; this change only updates repository workflow instructions.
