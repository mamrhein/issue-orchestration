---
name: create-issue
description: >-
  Draft a GitHub issue from a finding or request and return an issue draft report. Use this skill
  whenever a request asks to create, file, or report a GitHub issue (e.g. via /create-issues, the
  create-lead or issue-creator agent, or an explicit mention), even if the request does not say the
  words "issue" or "GitHub".
---

# Create issue

Turn a finding or request into a ready-to-file GitHub issue and return it as an
issue draft report. You do not write anything to GitHub, do not create labels,
and do not ask for approval: the caller (`create-lead` agent, or the user in an
interactive session) reviews the draft and files the issue.

## Tooling rules

- Use `read`, `grep`, `rg`, and `glob` to inspect files, and `gh ... --jq` or
  `jq` to extract fields from JSON.
- Do not invoke `python`, `python3`, or `perl` directly.
- You are read-only: never create, modify, or delete files, including through
  shell commands such as `sed -i`, `tee`, output redirection, `mv`, or
  `opencode-batch-edit`.

## Procedure

1. Take the request text that accompanies the skill reference. Strip the skill
   invocation itself (e.g. `/create-issue`, `/create-issues`) from the text.
   In the delegated flow the text starts with the classification on its own
   line, followed by the finding (title, location, problem, recommendation)
   and the approved issue title.
2. Check the first line of the text (after trimming whitespace). If it is
   `defect`, `redesign`, `enhancement`, or `code hygiene` (case-insensitive,
   whole line only), that line is the classification and the label to apply.
   Use the remaining text as the source material for the body. If the first
   line is none of these keywords, there is no classification (`none`) and no
   label; the whole text is the source material.
3. Check the source material for conflicting, unclear, or missing information.
   Do not ask the user; if the material is too thin to draft a meaningful issue,
   return a BLOCKED report stating what is missing. Otherwise note any
   assumptions or open questions in the report.
4. Before drafting, look for an obvious existing duplicate among open issues:

   ```sh
   gh issue list --state open --search "<key words from the finding>" --json number,title,url --limit 10
   ```

   Only treat it as a duplicate when an existing issue clearly covers the same
   problem at the same location. In that case return a DUPLICATE report with
   the existing issue number and do not draft.
5. Derive a short title from the finding:
   - capture the essence of the problem or request in imperative mood, max ~70
     characters, no trailing punctuation;
   - use the approved title from the task text when one was given and it fits;
   - do not invent facts that are not in the source material.
6. Write the issue body. It must be self-contained and must not invent facts
   beyond the source material. Use this structure where the material supports
   it:

   ```markdown
   ## Problem

   <what is wrong or requested, and why it matters>

   ## Location

   - `src/path/file.rs:line` (and further locations)

   ## Recommendation

   <concrete remediation from the finding>

   ## Acceptance criteria

   - <verifiable criterion derived from the recommendation>
   ```

   For a short defect or enhancement the section headings may be simplified,
   but Problem and Location (when a location is known) must be present.
   Never include secrets, tokens, or personal data.

## Issue draft report

End your final message with exactly this structure:

```text
## Issue draft report

- Status: DRAFT | DUPLICATE | BLOCKED
- Classification: defect | redesign | enhancement | code hygiene | none
- Title: <derived title>
- Label: <classification, or "none">
- Duplicate of: #<number> (only for DUPLICATE)
- Open questions: <assumptions or questions, or "none">
- Blocked reason: <only when Status is BLOCKED>

### Issue body

<body Markdown; omit for DUPLICATE and BLOCKED>
```

Rules for the report:

- Everything under `### Issue body` is the exact Markdown to post as the issue
  body. Do not include a title or label line in the body.
- Label names are the classification names verbatim: `defect`, `redesign`,
  `enhancement`, `code hygiene`.
- When `Status` is `BLOCKED`, only the issue's source information, the
  classification, and the blocked reason are required.

## Reporting

- If `gh` fails because it is not authenticated, say so in the report; do not
  retry blindly.
- Do not create issues, labels, comments, or edits on GitHub, and do not ask
  the user for approval. The caller handles review and creation.
