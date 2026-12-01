# botsburgers domain map

Portable Claude Code and Codex instructions, skills, and hooks. Bash 3.2-compatible
shell, Git, jq, and Python 3; no build step.

| Topic | Anchor |
|---|---|
| Installation and instructions | pd:installation |
| Skills | pd:skills |
| Hooks and commits | pd:hooks |
| Validation | pd:validation |

<!-- pd:installation -->
## Installation and instructions

- `install.sh` links shared resources and merges only owned hook registrations. On
  rerun it repoints hooks whose scripts moved and unlinks entries deleted from the repo.
- `instructions/AGENTS.md` supplies global preferences to both hosts;
  `instructions/CLAUDE.md` imports the neighboring AGENTS.md for Claude.
- Root `AGENTS.md` and `CLAUDE.md` describe this repository only, avoiding a second
  copy of global preferences when working here.
- Host configuration and unrelated permission choices must survive installation.
- `README.md` documents flags, installation, hook trust, and workflow limitations.
- `codex/config.example.toml` is optional and never overwrites live model settings.

<!-- pd:skills -->
## Skills

`skills/<name>/SKILL.md` is the entrypoint in either host. References resolve relative
to that directory, including `../_shared/`.

- `bob`, `tina`, `louise`: rotating work personas with ASCII art, picked at session
  start by `hooks/session_start_persona_pick.sh` or named by the user.
- `gene`: scoped commit, then rebase onto `origin/main` and push `main`; truthful ticket state.
  Bundles the ledger tools in `skills/gene/scripts/` so they work from any project.
- `linda`: scoped Linear tickets on explicit request.
- `mr-frond`: package a recorded session delta into a PR.
- `teddy`: address actionable PR feedback and conflicts, stopping for external reviews.
- `mr-fischoeder`: scoped review with concrete failure evidence.
- `project-domain`: consult or maintain a concise map when useful.
- `rails-patterns`: conditional references for Basecamp-style Rails conventions.
- `_shared/bug-checklist.md`: universal review questions; specialized rules stay scoped.

<!-- pd:hooks -->
## Hooks and commits

- `hooks/block_branch_creation.sh`, `block_discard_changes.sh`, and
  `block_kamal_mutations.sh`: Claude action guards.
- `hooks/require_scoped_commit.sh`: advisory note for shared-index commits.
- `hooks/session_start_persona_pick.sh`: picks the session persona on startup/clear in
  both hosts; resumed and compacted sessions keep theirs.
- `hooks/session_start_domain_map.sh`: optional map location hint, never bootstrap demand.
- `hooks/ast_grep_scan.sh`: structural lint when a project has `sgconfig.yml`.
- Retired hooks (`require_persona`, `require_domain_map`, `require_dod`,
  `shell/config_status.sh`) are deleted; `install.sh`
  still removes their registrations from older configs.
- `hooks/session_ledger.sh`, `hooks/lib/ledger_capture.py`, `hooks/lib/ledger.sh`:
  reconstruct explicit edits, verify outcomes, and lock per-session state. Claude runs
  them only on Edit/Write. Shell
  mutations and unsupported patch forms are not automatically attributed. Codex
  UserPromptSubmit supplies the session ID as context for explicit ledger commands;
  PreToolUse does not change command permissions. Each `commit-mine` run prunes other
  sessions' ledgers: verified entries already in HEAD or undone (only on a branch tip with
  no merge, rebase or bisect in progress), ledgers idle 30 days with whatever they still
  hold, and emptied directories idle a day. Busy or unreadable ledgers are skipped and
  contested entries stay. Blobs are anchored by shared refs namespaced per worktree,
  `refs/agent-ledger/<main | linked git dir name>/<sid>`; `refs/worktree/*` would not
  survive a gc run from another worktree.
- `skills/gene/scripts/mine`: inspect the session record; `commit-mine`: private-index replay and
  compare-and-swap commit with the repository's commit hooks, then a locked shared-index update
  for committed paths nobody staged. `sync-push`: fetch, rebase in a throwaway worktree,
  compare-and-swap `main`, then a two-tree `read-tree -m -u` that refuses when upstream touches
  dirty or staged paths (never stash/reset); push only after that lands. Tested by
  `hooks/test/sync_push_test.sh`.
  Neither dirty filenames nor command-duration snapshots establish ownership. Unsupported or ambiguous edits must not be committed as verified.
- `hooks/lib/bash_command.sh`: shared command/path parsing for action guards.
- `shell/statusline.sh`: optional Claude display.

Preserve other writers' files and index. Serialize overlapping writes; the commit
index is private, but the working tree is shared. Hook protocols and coverage differ
between hosts, so verify real payload shapes before changing installation or recording.

<!-- pd:validation -->
## Validation

`hooks/test/*_test.sh` suites run in temporary repositories/config directories.
Run the affected suite while iterating, then `bash hooks/test/run_all.sh` for shared
infrastructure changes. Installation tests cover preservation, idempotence, and
paths requiring quoting. Ledger tests cover attribution and conservative failures.
