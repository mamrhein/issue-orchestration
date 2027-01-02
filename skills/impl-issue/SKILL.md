---
name: impl-issue
description: >-
  Implement the resolution of a GitHub issue in the project repo using the gh CLI, following the plan written in the issue.
  Use this skill whenever a request asks to implement a GitHub issue (e.g. via /implement-issues, the
  impl-lead agent, or an explicit mention) together with an issue number (optionally prefixed with #).
---

# Implement issue

Implement a planned GitHub issue according to the plan stored in the issue and
return an implementation report. You do not commit, stage, or close anything:
the caller (the `impl-lead` agent, or the user in an interactive session)
reviews the proposed commit message and performs the commit.

## Tooling rules

- Use the `edit` and `write` tools for all file changes.
- Do not invoke `python`, `python3`, or `perl` directly, use `sed -i` or
  `tee`, or redirect shell output to create or modify files.
- Use `gh ... --jq` or `jq` to extract fields from JSON; do not use
  `python3 -c` for parsing.
- Use `read`, `grep`, `rg`, and `glob` to inspect files.
- If a bulk edit is unavoidable, use the reviewed `opencode-batch-edit` helper
  with a JSON specification (validate with `--check` first) instead of an
  ad-hoc script. It validates all operations before writing and only touches
  paths below the current working directory.

## Procedure

1. Extract the issue number from the request text: the first integer found
   (strip a leading `#`). If no number is present, report BLOCKED and say the
   issue number is missing.
2. Fetch the issue from the repo root (so `gh` targets the `origin` remote):

   ```sh
   gh issue view <number> --json state,title,body,labels
   ```

3. Check the state. If it is not `OPEN`, do not implement anything. Return a
   BLOCKED report stating that the issue is closed.
4. Check the labels. If the issue does not have the label `planned`, do not
   implement anything. Return a BLOCKED report stating that the issue is not
   planned (the user may want to run the plan-issue skill first).
5. Find the plan in the issue: it is the `## Plan` comment (or section) written
   by the plan-issue skill. If no plan exists, return a BLOCKED report.
6. Determine whether the plan is divided into several phases:
   - If it is not, implement the whole plan.
   - If it is, check which phases are already implemented. For a main issue
     with phases, the phases are tracked as sub-issues; list them with
     `gh issue view <number> --json subIssues` (fall back to searching for
     issues titled `Issue #<number>: Phase <n>:` if the sub-issue list is
     unavailable). The next phase to implement is the first sub-issue that is
     still open. If all sub-issues are closed, return a BLOCKED report stating
     that all phases are already implemented.
7. Implement the phase (or the whole plan) exactly as written in the plan:
   - Investigate the current state of the codebase before each step; the plan
     may reference file paths and symbols that have since changed.
   - If the plan's first step is a regression test, write it first and verify
     it fails before the fix.
   - Follow the project's AGENTS.md conventions while implementing.
   - Validate the work: build and run the relevant tests with
     `cargo nextest run` (see AGENTS.md); run `cargo test --doc` if doctests
     are affected.
8. Do not commit, stage, close, or edit the issue, and never push. Do not ask
   the user anything: work autonomously and return the report below. If a
   validation step fails and you cannot fix it within the scope of the plan,
   return a BLOCKED report instead of forcing a result.

## Implementation report

End your final message with exactly this structure:

```text
## Implementation report

- Issue: #<number> <title>
- Sub-issue of: #<parent-number> (only for phase issues)
- Status: DONE | BLOCKED
- Files changed:
  - <path relative to repo root>
- Summary: <what was implemented, 2-5 sentences>
- Validation: <commands run and their result>
- Proposed commit message:
  <subject line>

  <optional body>
- Blocked reason: <only when Status is BLOCKED>
```

Rules for the report:

- When you implemented a phase sub-issue, set `Issue` to that sub-issue's
  number and title, set `Sub-issue of` to the parent issue number, and make
  the summary, files changed, validation, and commit message cover only this
  phase, not the whole parent plan.
- `Files changed` lists only files that belong to this implementation, with
  paths relative to the repository root. Do not include files that were already
  modified before you started.
- The proposed commit message must follow the project's commit message style
  (check `AGENTS.md`, `CONTRIBUTING.md`, and recent `git log`). It describes
  only this issue's changes.
- When `Status` is `BLOCKED`, the other fields may be omitted except the issue
  and the blocked reason.

## Reporting

- If `gh` fails because it is not authenticated, say so in the report; do not
  retry blindly.
- Do not commit, close the issue, or ask the user for approval. The caller
  handles review, commit, and issue closure.
