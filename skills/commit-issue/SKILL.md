---
name: commit-issue
description: >-
  Review a proposed commit message against the project's commit guidelines, commit only the reported files,
  and close the implemented GitHub issue. Use after an implementation report, either from the impl-lead
  agent (autonomous) or in an interactive session after the user approved the message.
---

# Commit issue

Turn an implementation report into one commit and close the corresponding issue.
The caller supplies: issue number (and parent issue for phase issues), files
changed, and the proposed commit message.

## Procedure

1. Establish the commit guidelines from the repository itself. Read
   `AGENTS.md`, `CONTRIBUTING.md`, and any referenced commit convention; if
   none exists, infer the style from the last ~15 commits
   (`git log -15 --format='%s%n%b---'`). Do not invent rules the project does
   not have. Generic baseline only as a fallback:
   - subject line in imperative mood, no trailing period, about 72 characters
     or fewer;
   - body wrapped at 72 characters and separated from the subject by a blank
     line;
   - references the issue when the project convention requires it;
   - accurate (describes only what the commit actually changes), no secrets.
2. Review the proposed message against those guidelines and classify it:
   - **PASS**: compliant and accurate.
   - **FIX**: only formatting or wording deviates. Rewrite the message to
     conform and keep a note of what changed.
   - **REJECT**: content is wrong (describes changes that are not in the
     working tree, wrong scope, missing breaking-change notice, references the
     wrong issue, leaks secrets). Do not commit; report back to the caller.
3. Check for pre-existing staged changes before staging anything:

   ```sh
   git diff --cached --name-only
   ```

   If the index is not empty, there are staged changes that may belong to the
   user or another issue. Do not stage, unstage, or commit anything; return
   REJECT with the list of already-staged files.
4. Stage only the files from the report and verify the staged set:

   ```sh
   git add -- <reported files>
   git diff --cached --name-only
   git diff --cached --stat
   ```

   The staged files must match the reported files exactly. If anything else is
   staged, or a reported file has no changes, stop and report.
5. Commit with the reviewed message. Use `git commit -m <subject>` plus
   additional `-m <paragraph>` arguments for the body. Do not use
   `--no-verify`, do not amend, do not push. If a hook fails, return REJECT
   with the hook output and do not bypass it.
6. Close the issue(s) the commit resolves, referencing the commit in the
   close comment:
   - Phase sub-issue: `gh issue close <sub-issue> --comment "Implemented in <short-hash>."`
   - Main issue without phases: `gh issue close <issue> --comment "Implemented in <short-hash>."`
   - If the closed issue was the last open sub-issue of a main issue with
     phases, also close the main issue with the same comment.
   - Never close an issue when the commit did not succeed.
7. Return a short report: commit hash, final commit message (and the original
   proposal if it was changed), issues closed, and any warnings.

## Approval

- When invoked by the `impl-lead` agent, the review in step 2 replaces user
  approval: commit if the message passes or is fixed, and report instead of
  prompting.
- When invoked directly by a user in an interactive session, first show the
  reviewed message (and any changes) and wait for explicit approval before
  committing. Revise and confirm again if the user requests changes.
- If `gh` fails because it is not authenticated, tell the user to run
  `gh auth login`; do not retry blindly.
