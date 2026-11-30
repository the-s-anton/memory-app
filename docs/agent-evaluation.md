# Agent workflow evaluation

Evaluate onboarding when setup or workflows change, not on every ordinary edit.
Use a clean temporary clone of the candidate revision and an independent disposable
app/database name. No production services or credentials are needed.

## Rehearsal

1. Record revision, OS, Ruby and whether dependencies are warm/cached. Read AGENTS.md
   and choose only the relevant skill; do not preload every document.
2. Run `bin/doctor`, fix its reported prerequisites, rename the disposable clone,
   then run `bin/setup --skip-server` and `bin/doctor --browser` for UI work.
3. Run a representative task: for example change a homepage interaction with an
   observable acceptance criterion, using a failing regression before implementation.
   Keep the trial change in the disposable clone; do not pollute the template.
4. Run its focused check and `bin/ci`, inspect the actual browser outcome, then
   prepare a handoff and resume from it without relying on chat history.

Record elapsed time to first useful check, setup failures, wrong workflow choices,
unnecessary whole-repo reads, human corrections, evidence quality and remaining
limitations. Compare equivalent tasks/environments; one warm local rehearsal does
not establish a general token or speed improvement.

## Improvements

When a failure recurs, prefer fixing the command, boundary or focused regression.
Add a narrow instruction only when automation cannot express it. Remove stale or
duplicated guidance. Do not grow the root contract into a catalog of every incident.
Skill validators prove packaging only; a real task establishes behavioral evidence.
Keep evaluation results in the relevant acceptance note, not permanent prompt logs.
