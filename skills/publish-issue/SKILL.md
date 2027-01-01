---
name: publish-issue
description: >-
  Review an issue draft report against the issue rules, then create the GitHub issue with its
  classification label. Use after an issue draft report, either from the create-lead agent (after the
  user approved the issue list) or in an interactive session after the user approved the draft.
---

# Publish issue

Turn an issue draft report into a GitHub issue with the right classification
label. The caller supplies the issue draft report and the approval context.

## Procedure

1. Review the draft against these rules and classify it:
   - **PASS**: compliant and accurate.
   - **FIX**: only formal issues (e.g. title longer than ~70 characters or with
     a trailing period, missing `Location` section when a location was given,
     inconsistent heading levels). Fix them without changing the technical
     content and note what changed.
   - **REJECT**: substantive problems — classification is not one of `defect`,
     `redesign`, `enhancement`, `code hygiene` (unless the interactive flow
     explicitly has no classification), the body invents facts not present in
     the source finding, the body describes a different problem than the
     title, the issue is not self-contained, secrets or personal data are
     included, or `Status` is `BLOCKED`. Do not create; report back to the
     caller with the findings.

   Rules: imperative title of max ~70 characters without trailing punctuation;
   self-contained body with problem, location (when known), recommendation,
   and acceptance criteria; label equals the classification verbatim.
2. Re-check for an existing open issue that covers the same problem at the
   same location when the draft report did not already do so (or when its
   duplicate check is questionable):

   ```sh
   gh issue list --state open --search "<key words>" --json number,title,url --limit 10
   ```

   If the draft is a `DUPLICATE` report or a clear duplicate exists, do not
   create anything and report the existing issue number instead.
3. Approval:
   - When invoked by the `create-lead` agent, proceed only after the user has
     explicitly approved this item (or the batch containing it) at the issue
     list review. The lead is responsible for that approval and for asking
     again if classification or scope changed after approval.
   - When invoked directly by a user in an interactive session, show the final
     title, label, and body (including any fixes you made) and wait for
     explicit approval before writing anything to GitHub.
4. Ensure the classification label exists. Labels must exist before they can
   be applied; check with `gh label list --search "<label>"` and create a
   missing one with:

   ```sh
   gh label create "<label>" --color <color>
   ```

   Use these colors when the label has no project-specific color yet:
   `defect` `d73a4a`, `redesign` `5319e7`, `enhancement` `a2eeef`,
   `code hygiene` `fbca04`.

5. Create the issue from the repo root (so `gh` targets the `origin` remote).
   Use `--body-file -` with a heredoc for the multi-line body and pass the
   label when there is one:

   ```sh
   gh issue create --title "<title>" --label "<label>" --body-file - <<'EOF'
   <issue body>
   EOF
   ```

   Omit `--label` when the classification is `none`. Do not add labels or
   content that are not in the reviewed draft.

6. Return a short report: issue number and URL, final title, label applied
   (and whether the label was newly created), any fixes made during review,
   and the original title if it was changed.

## Reporting

- If `gh` fails because it is not authenticated, tell the user to run
  `gh auth login`; do not retry blindly.
- If `gh issue create` fails, do not retry blindly with different arguments;
  report the error and what was attempted.
- Never edit, close, or comment on other issues, and never commit or push.
