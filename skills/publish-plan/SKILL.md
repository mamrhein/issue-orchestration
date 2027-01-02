---
name: publish-plan
description: >-
  Review a proposed implementation plan against the planning rules, then write it to the GitHub issue as
  a Plan comment, apply the planned label, and create linked sub-issues for phases. Use after a plan
  report, either from the plan-lead agent (autonomous after user approval) or in an interactive session.
---

# Publish plan

Turn a plan report into GitHub state: one `## Plan` comment, the `planned`
label, and one linked sub-issue per phase. The caller supplies the issue
number, the plan report, and (when invoked directly by a user) the user's
approval.

## Procedure

1. Review the plan against the planning rules and classify it:
   - **PASS**: complete and compliant.
   - **FIX**: only minor formal gaps (e.g. a missing summary line or an
     unnumbered step). Complete them without changing the technical content
     and note what changed.
   - **REJECT**: substantive problems — missing regression test as the first
     step for a defect, steps without concrete file paths or symbols,
     placeholder steps ("TBD", "etc."), phases that cannot be built
     independently, or a plan that does not address the issue. Do not publish;
     report back to the caller with the specific findings.

   The rules are those of the `plan-issue` skill: summary, ordered steps with
   concrete files and symbols, phases only when the work is large or complex
   (each phase independently compilable and committable), and for a defect a
   regression test as the first step that fails before the fix.
2. Re-check the issue before writing anything:

   ```sh
   gh issue view <number> --json state,labels,title
   ```

   Do not publish if the issue is closed or already labeled `planned`; report
   the conflict instead.
3. Approval:
   - When invoked by the `plan-lead` agent, only proceed after the user has
     explicitly approved this plan. The lead is responsible for obtaining that
     approval before calling this skill.
   - When invoked directly by a user in an interactive session, show the final
     plan (and any changes you made) and wait for explicit approval before
     writing anything to GitHub.
4. Write the plan as a comment; do not replace the original body. Use the plan
   body from the report (without its own `## Plan` heading) and add the
   heading once:

   ```sh
   gh issue comment <number> --body-file - <<'EOF'
   ## Plan

   <plan body>
   EOF
   ```

5. Apply the `planned` label. Labels must exist before they can be applied;
   check with `gh label list --search planned` and create a missing one with
   `gh label create planned --color 0e8a16`. Then:

   ```sh
   gh issue edit <number> --add-label planned
   ```

6. If the plan is divided into phases, create one sub-issue per phase (issue
   numbers must strictly follow the order of phase numbers), after step 5:
   a. For each phase, create an issue whose title is the phase title, prefixed
      with `Issue #<number>:` (the parent issue number) and `Phase <n>:`, e.g.
      `Issue #2: Phase 1: Add regression test`, so the title shows to which main
      issue the sub-issue belongs. Its body is that phase's steps, plus a link
      back to the parent issue (`Part of #<number>`).
   b. Link each new issue as a sub-issue of the parent using the GraphQL
      `addSubIssue` mutation:

      ```sh
      gh api graphql -f query='
        mutation($parent: ID!, $child: ID!) {
          addSubIssue(input: { issueId: $parent, subIssueId: $child }) {
            issue { url }
          }
        }' -f parent=<parent-node-id> -f child=<child-node-id>
      ```

      Obtain the node IDs with
      `gh issue view <number> --json id --jq .id` (or from the output of
      `gh issue create`, which returns the new issue's URL; convert it to an ID
      via `gh api graphql` if needed).
   c. If sub-issue linking fails (e.g. the feature is unavailable), do not
      retry blindly. The `Part of #<number>` line in the body is the fallback
      linkage; report the failure and the created issue URLs.

   If creating a sub-issue fails midway, stop, do not create further
   sub-issues, and report exactly which ones exist so the caller can decide how
   to continue.

## Reporting

Return a short summary: issue number and URL, the plan comment URL, whether
the `planned` label was applied, and the URLs of all sub-issues created (or
the conflict/REJECT findings). If `gh` fails because it is not authenticated,
tell the user to run `gh auth login`; do not retry blindly.
