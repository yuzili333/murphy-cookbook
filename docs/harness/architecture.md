# Architecture index for repository work

| Area | Source of truth | Integration boundary |
| --- | --- | --- |
| Web client | `apps/frontend/src/App.tsx`, `apps/frontend/src/lib/api.ts`, `apps/frontend/src/types/index.ts` | Uses `/api/v1` in development and `/murphy/api/v1` in production. The `kitchen` module uses the iPhone catalog exported by `scripts/export-phone-catalog.sh`. Browser progress and offline assets stay local. |
| API | `apps/server/app.ts`, `apps/server/service.ts`, `apps/server/mastra/kitchen.ts`, `apps/server/mastra/chat.ts`, `apps/server/mastra/audio.ts` | Docker runs the Express routes. Recommendation and detail endpoints have JSON and SSE variants. |
| iOS client | `apps/ios/MurphyCore/APIClient.swift`, `apps/ios/MurphyCore/AppModel.swift`, `apps/ios/MurphyCookbook/Phone/ChatStore.swift`, `apps/ios/project.yml` | Uses the existing API and SSE contract; the checked-in Xcode project is generated from `project.yml`. |
| Product contracts | `requirements.md`, `frontend-prd.md`, `backend-api-list.md`, `stream-message-ast.md` | These describe user behavior and serialized response expectations; confirm against current code and tests before changing a contract. |

The server routes model calls through SiliconFlow and Mastra workflows in `apps/server/mastra/runtime.ts`. Browser and iOS persistence belong to their clients. The competition and video-design directories contain product and production artifacts, not coding-agent instructions. Agent instructions are defined alongside the workflows.

Start with the area named in the task, then inspect its caller across the boundary only when the behavior crosses platforms. Check `git status` before editing because this workspace may contain active iOS and media work.
