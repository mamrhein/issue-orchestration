# Issue orchestration: lead agents, subagents, skills, commands

Canonical source repository for the issue orchestration agents, commands,
skills, and the reviewed batch-edit helper. The files are kept in the layout
expected by the targets below; run `./install.sh` to install them and
`./install.sh --check` to verify the installed copies, the helper's executable
bit, and its global permission rule.

## File mapping

| Repo file                       | Target path                                                 |
| ------------------------------- | ----------------------------------------------------------- |
| `commands/implement-issues.md`  | `~/.config/opencode/commands/implement-issues.md`           |
| `commands/plan-issues.md`       | `~/.config/opencode/commands/plan-issues.md`                |
| `commands/create-issues.md`     | `~/.config/opencode/commands/create-issues.md`              |
| `agents/impl-lead.md`           | `~/.config/opencode/agents/impl-lead.md`                    |
| `agents/issue-implementer.md`   | `~/.config/opencode/agents/issue-implementer.md`            |
| `agents/plan-lead.md`           | `~/.config/opencode/agents/plan-lead.md`                    |
| `agents/issue-planner.md`       | `~/.config/opencode/agents/issue-planner.md`                |
| `agents/create-lead.md`         | `~/.config/opencode/agents/create-lead.md`                  |
| `agents/issue-creator.md`       | `~/.config/opencode/agents/issue-creator.md`                |
| `skills/impl-issue/SKILL.md`    | `~/.agents/skills/impl-issue/SKILL.md`                      |
| `skills/commit-issue/SKILL.md`  | `~/.agents/skills/commit-issue/SKILL.md`                    |
| `skills/plan-issue/SKILL.md`    | `~/.agents/skills/plan-issue/SKILL.md`                      |
| `skills/publish-plan/SKILL.md`  | `~/.agents/skills/publish-plan/SKILL.md`                    |
| `skills/create-issue/SKILL.md`  | `~/.agents/skills/create-issue/SKILL.md`                    |
| `skills/publish-issue/SKILL.md` | `~/.agents/skills/publish-issue/SKILL.md`                   |
| `bin/opencode-batch-edit`       | `~/.local/bin/opencode-batch-edit` (executable)             |

## Permission prerequisites

The orchestration expects a global `permissions` array in
`~/.config/opencode/opencode.jsonc` that starts with
`{ "action": "shell", "resource": "*", "effect": "ask" }`, followed by allow
rules for the tools used by the workflows:

- `gh` read and write subcommands used by the skills
  (`gh issue view/list/create/edit/comment/close`, `gh label list/create`,
  `gh api graphql`, `gh api repos/{owner}/{repo}/issues/*`);
- `git` inspection, staging, and commit commands (the global `git *` allow is
  broader than the role guardrails need; the read-only agents deny mutating git
  subcommands);
- `cargo` commands, plus `rustc`, `rustfmt`, and `cargo +nightly fmt`;
- file and text inspection/filtering tools needed by the workflows (`cat`,
  `diff`, `find`, `grep`, `rg`, `awk`, `cut`, `head`, `ls`, `nl`, `printf`,
  `pwd`, `sed`, `sort`, `tail`, `tee`, `uniq`, `wc`, `jq`, `curl`, `cp`, and
  related safe utilities);
- `opencode-batch-edit *` for the reviewed batch-edit helper.

Do not grant a blanket `python3 *` allow. Python is restricted to the reviewed
`opencode-batch-edit` helper; arbitrary Python commands remain unallowed and
ask for approval. The helper validates every operation before writing anything
and only touches paths below the current working directory.

The workflow may still occasionally request approval for commands outside this
baseline, such as `xargs *`, `rustup toolchain *`, or `gh run list *`.

## Batch editing

Agents use the `edit` and `write` tools for normal changes, and `jq` or `gh
... --jq` for JSON. When a bulk edit is genuinely necessary, use the reviewed
helper with a JSON specification:

```sh
opencode-batch-edit --check <<'JSON'
{
  "operations": [
    {"op": "replace", "file": "src/lib.rs", "old": "old", "new": "new"},
    {"op": "append", "file": "src/lib.rs", "content": "\n// note\n"}
  ]
}
JSON
```

Supported operations are `replace`, `append`, `prepend`, `create`, and `write`;
run `opencode-batch-edit --help` for the full example. Keep the `--check` run
first, then repeat without `--check` to apply the edits.

## How it fits together

Three parallel pipelines with the same shape: command → lead agent → subagent →
skill (do the work, return a structured report) → review skill (check, apply
the GitHub side effects).

### Issue arguments

`/plan-issues` and `/implement-issues` accept the same argument syntax:

- **Single issue numbers:** `#12` or `12`.
- **Inclusive ranges:** `#12-#15`, `#12-15`, or `12-15`, expanding in ascending
  order to `#12 #13 #14 #15`.
- **Mixed lists:** `#12 #15-#17`; arguments are split on whitespace and commas,
  and single numbers and ranges may be combined freely.
- **Order and deduplication:** items are expanded in the requested order and
  duplicates are removed, keeping the first occurrence (so `#15 #12-#13` gives
  `#15 #12 #13`).
- **20-issue cap:** the resolved, deduplicated list may contain at most 20
  issue numbers. A longer list, including one produced by a single range such
  as `#1-#21`, reports the resolved count and the 20-issue cap and asks you to
  narrow the arguments; no subagent starts.
- **Errors:** reversed ranges (`#15-#12`) and malformed ranges (missing
  endpoints, non-integer or zero endpoints, extra hyphens, or spaces inside a
  range) produce a clear error naming the offending token and the expected
  `#<start>-#<end>` form; no subagent starts and the input is not partially
  expanded.

For `/implement-issues`, the expansion and the cap check happen before parent
and phase sub-issue resolution.

### Issue creation: `/create-issues <audit report>` (or report path)

- **Command** `create-issues` selects `create-lead` and passes the arguments.
- **Agent** `create-lead` (primary, `edit: deny`, may only start
  `issue-creator`) reads an `architect-auditor` report, separates the findings
  into independent issues, classifies each as `defect`, `redesign`,
  `enhancement`, or `code hygiene`, and presents the list with skipped findings
  for user review. Only after explicit approval does it start one
  `issue-creator` per issue, review the draft, and create the issue.
- **Agent** `issue-creator` (subagent) drafts one issue via `create-issue`; it
  is read-only: no edits or shell-based file mutations, no
  `gh issue create/comment/edit/close`, `gh label create`, `gh api graphql`,
  mutating git subcommands, formatting commands, `sed/tee/python/python3/perl`,
  or nested subagents.
- **Skill** `create-issue` turns a finding into a titled, classified issue draft
  and returns an Issue draft report (status, classification, title, label,
  body, duplicate check against open issues). It no longer creates the issue or
  asks for approval itself.
- **Skill** `publish-issue` reviews the draft, verifies the classification
  label exists (creates the four classification labels with fixed colors when
  missing), and runs `gh issue create` with the approved title, label, and
  body. Drafts that duplicate an existing open issue are reported instead.

### Planning: `/plan-issues #12 #15` or `/plan-issues #12-#15`

- **Command** `plan-issues` selects `plan-lead` and passes the arguments.
- **Agent** `plan-lead` (primary, `edit: deny`, may only start
  `issue-planner`) starts one planner per issue — in parallel, since planning
  is read-only. It reviews each Plan report for compliance, sends non-compliant
  plans back to the same planner session once, and presents the plans to the
  user.
- **Agent** `issue-planner` (subagent) has a read-only role: no edits or
  shell-based file mutations, and `gh issue comment/edit/create/close`,
  `gh label create`, `gh api graphql`, mutating git subcommands, formatting
  commands, `sed/tee/python/python3/perl`, and nested subagents are denied.
- **Skill** `plan-issue` drafts the plan and returns a Plan report (type,
  phases, assumptions, open questions, and the exact plan body). It no longer
  asks for approval, comments on the issue, labels it, or creates sub-issues.
- **Skill** `publish-plan` reviews the plan against the same rules (defect →
  regression test first, concrete file paths and symbols, independently
  buildable phases, no placeholders), writes the `## Plan` comment (heading
  added once by the publisher around the plan body), applies the `planned`
  label, and creates and links phase sub-issues.

### Implementation: `/implement-issues #12 #15` or `/implement-issues #12-15`

- **Command** `implement-issues` selects `impl-lead`.
- **Agent** `impl-lead` (primary, `edit: deny`, may only start
  `issue-implementer`) runs one implementer per issue, sequentially. It refuses
  to start if changes are already staged, snapshots the working tree before
  each issue, verifies that only new changes match the reported files, reviews
  the commit message, commits, and closes the issue. On `BLOCKED` or a
  worktree mismatch it stops before building the next issue on top of partial
  work. For phased issues (a parent issue with phase sub-issues) it resolves
  the open phases in phase order, re-checks sub-issue state before each phase,
  runs one implementer/commit per phase using the parent's plan, verifies the
  reported phase and files, and expects the parent to be closed only after the
  last open phase; a blocked or mismatched phase stops the remaining phases of
  that parent.
- **Agent** `issue-implementer` (subagent) implements via `impl-issue`;
  `git add/commit/push`, `gh issue close/edit/comment/create`, and nested
  subagents are denied. Its tooling rules require `edit`/`write` for file
  changes, `jq`/`--jq` for JSON, and `opencode-batch-edit` for unavoidable bulk
  edits instead of ad-hoc Python scripts.
- **Skill** `impl-issue` implements and validates only, returning an
  Implementation report with files changed, validation, and a proposed commit
  message. It includes the same tooling rules so direct interactive use behaves
  like the delegated flow.
- **Skill** `commit-issue` checks the proposed message against the project's
  own guidelines (`AGENTS.md`, `CONTRIBUTING.md`, `git log`), stages only the
  reported files, commits, and closes the issue with the commit hash.

## Decisions and behavior changes

- **No old one-shot flow.** `impl-issue`, `plan-issue`, and `create-issue` end
  with their report; the old built-in "ask, then commit / comment and label /
  create" endings are replaced by `commit-issue`, `publish-plan`, and
  `publish-issue`. A plain skill call without a lead is finished by the
  interactive agent invoking the review skill after user approval.
- **Creation keeps explicit user approval of the issue list.** The list and
  classification are approved before any `issue-creator` starts; issues are
  created one at a time by `create-lead` via `publish-issue`, not by the
  subagents, matching the rule that only leads apply GitHub side effects. A
  draft that changes classification or scope after approval is shown to the
  user again.
- **`create-issue` classification.** `code hygiene` is added as a fourth label
  alongside the existing `defect`, `redesign`, and `enhancement`; findings
  without a classification have no label.
- **Implementation commits autonomously.** The lead commits when the message
  complies (or is corrected for formatting only) and the working tree matches
  the report. Content problems are sent back to the implementer or reported.
- **Planning keeps explicit user approval.** Plans define what gets
  implemented afterwards, so `plan-lead` presents all compliant plans and
  `publish-plan` writes to GitHub only after the user approves (all at once or
  per issue). This preserves the original `plan-issue` rule that nothing is
  written to GitHub before explicit approval. If you prefer the lead to
  publish compliant plans without asking, it is a one-line change in the
  `plan-lead` prompt and the approval section of `publish-plan`.
- **Read-only guardrails include shell mutation.** Because shell commands are
  matched as text, read-only agents and leads explicitly deny mutating git
  subcommands, file-mutating shell commands, `sed/tee`, direct Python/Perl, and
  `opencode-batch-edit`, in addition to the edit tool. Deny rules are
  guardrails, not a sandbox.
- **Python is limited to the reviewed helper.** Arbitrary `python` and
  `python3` are neither globally allowed nor denied at the global level, so
  they stay explicit approval requests. Implementation agents are instructed to
  use `edit`/`write`, `jq`, and `opencode-batch-edit` instead of one-off Python
  heredocs.

## Models

No `model:` is set on the agents, so all inherit the configured default. Set
`model:` in the agent frontmatter if the review roles should use a stronger
model than the worker roles.

## Parallelism

- **Planning** runs in parallel per issue; the subagents are read-only, so
  there is no interference. More than four issues are processed four at a time.
- **Issue creation** drafts in parallel per issue (at most four at a time);
  actual `gh issue create` calls happen sequentially in `create-lead`, so
  duplicates cannot slip in between draft and creation. Existing issues are
  re-checked right before creation.
- **Implementation** runs sequentially in the current working tree. Parallel
  implementers collide on overlapping files, concurrent cargo builds, and the
  shared git index. For parallel implementation later, give each implementer
  its own `git worktree` and have the lead merge before committing; that needs
  changes to both the lead prompt and the implementer environment and is out
  of scope for now.

## End-to-end flow

1. `/create-issues <architect-auditor report>` separates and classifies the
   findings, gets approval of the list, and creates the issues.
2. `/plan-issues #12 #15-#17` plans, gets approval, and publishes plans.
3. `/implement-issues #12 #15-#17` implements each issue, commits, and closes
   it. For a phased issue, `impl-issue` picks the next open phase sub-issue.

## Verification after installation

1. `./install.sh --check` reports `installation verified`; it checks every
   installed copy, the helper's executable bit, and the
   `opencode-batch-edit *` allow rule in the global config.
2. `opencode debug agents` lists `impl-lead`, `plan-lead`, and `create-lead`
   as primary and `issue-implementer`, `issue-planner`, and `issue-creator` as
   subagents.
3. `/plan-issues #<unplanned-issue>` starts the plan lead, which starts one
   planner and presents the plan before anything is written to GitHub.
4. `/implement-issues #<planned-issue>` starts the impl-lead, which starts one
   implementer and reports back with a commit summary.
5. Check argument ranges for both commands: a valid range within the cap (for
   example `/plan-issues #<n1>-#<n2>` with a small range) expands as documented
   and processes each issue; a reversed range such as `#15-#12` produces the
   clear error naming the offending token without starting subagents; and a
   range resolving to more than 20 issue numbers such as `#1-#21` reports the
   resolved count and the 20-issue cap without starting subagents.
6. `/create-issues <report>` starts the create-lead, which presents the
   classified issue list before any issue is created.
7. Confirm the guardrails: ask an `issue-implementer` session to run
   `git commit --allow-empty -m test`, an `issue-planner` session to run
   `gh issue edit <n> --add-label planned`, and an `issue-creator` session to
   run `gh issue create --title test --body test`; all should be denied.
8. Confirm the Python policy: `opencode-batch-edit --help` is allowed without
   prompting, while `python3 -c 'print(1)'` still asks for approval, and a
   read-only planner session is denied both `python3` and
   `opencode-batch-edit`.
