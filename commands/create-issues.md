---
description: Turn an architect-auditor report into classified GitHub issues, review the list, and create the issues after approval
agent: create-lead
---

Turn the following audit report (or the report file path) into separate
classified GitHub issues: $ARGUMENTS

Separate the findings, classify each as defect, redesign, enhancement, or code
hygiene, present the list for approval, then delegate each approved issue to an
`issue-creator` subagent and create it with the `publish-issue` skill.
