---
name: gene
description: "Commit the current session’s work to local main; use for commit requests and the project’s required handoff."
user-invocable: true
---

# Gene — Session Commit

A short Gene-style greeting is optional; print art only if requested. Stay on `main` unless a branch or PR flow was authorized. Commit, then rebase onto the latest `origin/main` and push, so another machine can resume from the remote. Read [project settings](../_shared/project-config.md) only for settings not yet established, such as Linear.

The scripts below live in this skill's `scripts/` directory; run them by that full path from the project root. In Codex, prefix them with the `LEDGER_SESSION='<id>'` assignment from the prompt context; Claude Code supplies its session ID automatically.

## Steps

1. **See what is yours.** `scripts/mine --files` lists the Edit/Write changes recorded for this session, and `scripts/mine` shows their diff. Compare it with what you know you changed. Shell edits (sed, heredocs, scripts) are not recorded.
2. **Commit recorded edits.** `scripts/commit-mine --dry-run`, check the landing and skipped lists, then `scripts/commit-mine -m "<message>"`. It commits through a private index and runs the repository's commit hooks, then updates the shared index only for landed paths nobody staged; any it left alone are listed. A failing hook commits nothing; fix the cause rather than reaching for `--no-verify`. While other uncommitted changes are in the tree, pre-commit is not run, because it would act on them; run its checks yourself and say so in the report. If HEAD moved meanwhile, rerun it.
3. **Commit everything else by path.** For files this session changed entirely, including shell edits and new files: `git commit -m "<message>" -- <paths>`. Never sweep the shared index (`git commit` without paths, `-a`, or `git add .`).
4. **Leave out what you cannot attribute.** A file another session also edited, or a contested ledger entry, stays uncommitted and goes in the report. Never discard or rewrite someone else's changes.
5. **Rebase and push.** On `main`, run `scripts/sync-push`. It fetches, rebases onto `origin/main` (other sessions' uncommitted edits ride through via `--autostash`), and pushes `main`. Pushing publishes every unpushed commit, not just this session's; `scripts/sync-push --dry-run` lists them. On a rebase conflict it aborts and pushes nothing: report it rather than resolving another session's work. Never force-push `main`. Skip pushing only when the user asked for a local-only commit, the repository has no remote, or the work is on a branch (branches go through the PR flow).

Committing is best effort. If a commit picks up another session's hunks anyway, mention it in the report and move on: do not amend, rewrite, or rebuild the commit to split them out.

Write one cohesive commit with an imperative message. A best-effort commit may include unfinished work if the message and report say so. Reuse the session's test and review results; rerun checks only when something changed since. If Linear is opted in, update an identified ticket and mark it Done only when its acceptance criteria are met.

Report the commit hash, files and why, excluded or unfinished work, checks run, whether it was rebased, and whether it was pushed.
