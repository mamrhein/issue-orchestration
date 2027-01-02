---
name: plan-issue
description: >-
  Plan the resolution of a GitHub issue in the project repo using the gh CLI and return a plan report.
  Use this skill whenever a request asks to plan a GitHub issue (e.g. via /plan-issues, the plan-lead
  agent, or an explicit mention) together with an issue number (optionally prefixed with #).
---

# Plan issue

Derive an implementation plan for a GitHub issue and return it as a plan
report. You do not write anything to GitHub, do not label the issue, and do
not create sub-issues: the caller (`plan-lead` agent, or the user in an
interactive session) reviews the plan, obtains approval, and publishes it.

## Tooling rules

- Use `read`, `grep`, `rg`, and `glob` to inspect files, and `gh ... --jq` or
  `jq` to extract fields from JSON.
- Do not invoke `python`, `python3`, or `perl` directly.
- You are read-only: never create, modify, or delete files, including through
  shell commands such as `sed -i`, `tee`, output redirection, `mv`, or
  `opencode-batch-edit`.

## Procedure

1. Extract the issue number from the request text: the first integer found
   (strip a leading `#`). If no number is present, return a BLOCKED report
   saying the issue number is missing.
2. Fetch the issue from the repo root (so `gh` targets the `origin` remote):

   ```sh
   gh issue view <number> --json state,title,body,labels
   ```

3. Check the state. If it is not `OPEN`, do not plan anything. Return a
   BLOCKED report stating that the issue is closed.
4. Check the labels. If the issue already has the label `planned`, do not plan
   anything. Return a BLOCKED report stating that the issue is already planned.
5. Read the issue body carefully and determine whether it describes a defect or
   a feature/enhancement. Investigate the codebase as needed to ground the plan
   in the actual code (find the affected files, functions, and tests).
6. Draft a plan in this structure:
   - A brief summary of the proposed solution.
   - An ordered list of the steps of the solution. Reference concrete file
     paths and symbols in the codebase.
   - If there are many and/or complex steps, arrange the steps into phases,
     where each phase can be compiled and committed separately. Give each phase
     a short title; the plan text must make the phase boundaries unambiguous.
   - If the issue is a defect, the first step of the plan must be to implement
     a regression test that reproduces the defect (it must fail before the fix
     and pass after it).
7. Do not ask for approval and do not touch GitHub. If you are invoked
   directly by a user in an interactive session, you may ask clarifying
   questions while drafting; if you are delegated to by `plan-lead`, do not ask
   questions — make reasonable assumptions and list them in the report.

## Plan report

End your final message with exactly this structure:

```text
## Plan report

- Issue: #<number> <title>
- Type: defect | feature
- Status: DONE | BLOCKED
- Phases: none | <ordered list of phase titles>
- Assumptions: <assumptions you had to make, or "none">
- Open questions: <questions that need a user decision, or "none">
- Blocked reason: <only when Status is BLOCKED>

### Plan body

<summary>

1. <step>
2. <step>
...
```

Rules for the report:

- Everything under `### Plan body` is the exact Markdown that will later be
  posted as the body of the `## Plan` comment, so it must be complete and
  self-contained. Do not include a `## Plan` heading yourself; the caller adds
  it when posting.
- The plan must follow the project's `AGENTS.md` conventions and reference
  real files and symbols you verified in the repository.
- Phases must be listed in the order they are to be implemented and each phase
  must be independently compilable and committable.
- When `Status` is `BLOCKED`, the other fields may be omitted except the issue
  and the blocked reason.

## Reporting

- If `gh` fails because it is not authenticated, say so in the report; do not
  retry blindly.
- Do not comment on the issue, add labels, create sub-issues, or ask the user
  for approval. The caller handles review and publishing.
