---
name: murphy-development
description: Implement or review code changes in the Murphy Cookbook repository using its architecture map and platform verification workflow. Use for repository development tasks, not for product recipe conversations or media production.
---

# Murphy development

Use this workflow for code changes in this repository. The user request defines the scope and permissions.

1. Read `AGENTS.md`, inspect `git status`, and use [the architecture index](../../../docs/harness/architecture.md) to locate the affected client, API, and source of truth. Distinguish existing workspace edits from your change.
2. State the intended behavior and the interfaces it touches. Inspect nearby tests and callers before editing. For a small change, a short working plan is enough.
3. Implement within the requested scope. Preserve unrelated edits and existing Web/iOS/API contracts unless the task explicitly changes them.
4. Select checks from [the verification guide](../../../docs/harness/verification.md). Run targeted checks for the changed platform and `pnpm harness:verify` when the change can affect the shared Web/Server baseline. If a check cannot run, explain why.
5. Report the outcome with [the task record fields](../../../docs/harness/task-record.md), including commands, results, and material limits. Create a persistent record only when the user requests one or the task needs a durable handoff.

Use the existing session authorization and Codex sandbox rules for edits and external actions. This skill does not require extra approval for routine authorized work.
