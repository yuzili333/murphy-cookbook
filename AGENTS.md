# Murphy Cookbook repository guidance

This repository contains a React web client (`apps/frontend`), a Node/Express API (`apps/server`), and a SwiftUI iOS client (`apps/ios`). Product behavior and API contracts are described in the existing READMEs and requirements; use [the architecture index](docs/harness/architecture.md) to find the relevant source of truth.

## Working agreement

- Start by inspecting the requested area and `git status`. Preserve pre-existing tracked edits and untracked files. Do not reset, overwrite, or clean that work unless the user explicitly asks.
- Follow the user's task and the current Codex permission model. Repository guidance does not add approval gates or authorize commits, pushes, deployments, messages to others, or other external changes.
- Make the smallest coherent change and verify it against [the platform verification guide](docs/harness/verification.md). Use `pnpm harness:verify` for the Web/Server baseline; run iOS tests locally when iOS behavior changes.
- Report the result using [the task record fields](docs/harness/task-record.md): changed behavior, relevant paths, commands and outcomes, and any unverified area. A persistent record is useful for substantial work but is not required for every small edit.
- The `murphy-development` repository skill supplies the task workflow when implementing or reviewing a change. Its instructions support, rather than replace, the user's requested scope.

Do not treat product prompts in `prompts/` as coding-agent instructions. Do not expose `.env` values or local logs in task reports.
